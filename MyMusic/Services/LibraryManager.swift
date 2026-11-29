import Foundation
import AVFoundation
import UIKit
import SwiftData

class LibraryManager {
    static let shared = LibraryManager()

    // Removes a track completely: from the player, the database and the app's storage
    func delete(_ track: AudioTrack, from context: ModelContext) {
        // Read the file name first, while the track still exists
        let fileName = track.fileName
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]

        AudioEngine.shared.remove(track)
        context.delete(track)

        do {
            // Save before touching the file. If saving fails we keep the file,
            // so the library can never point at a file that is gone.
            try context.save()
            // An empty name would point at the whole Documents folder
            if !fileName.isEmpty {
                try FileManager.default.removeItem(at: docs.appendingPathComponent(fileName))
            }
        } catch {
            print("Failed to delete track: \(error)")
        }
    }

    // Main function to handle multiple files
    func importFiles(from urls: [URL]) async -> ImportResult {
        var result = ImportResult()

        for url in urls {
            // 1. Security check for 'Sandbox' files
            guard url.startAccessingSecurityScopedResource() else {
                result.failedNames.append(url.lastPathComponent)
                continue
            }

            defer { url.stopAccessingSecurityScopedResource() }

            // 2. Copy the file to the App's permanent documents folder
            guard let savedFileName = saveFileToDocuments(url: url) else {
                result.failedNames.append(url.lastPathComponent)
                continue
            }

            // 3. Extract the pretty info (Title, Cover, etc.)
            let originalName = url.deletingPathExtension().lastPathComponent
            if let trackData = await extractMetadata(fileName: savedFileName, originalName: originalName) {
                result.tracks.append(trackData)
            } else {
                // iOS cannot play this file, so don't keep a useless copy of it
                try? FileManager.default.removeItem(at: fileURL(for: savedFileName))
                result.failedNames.append(url.lastPathComponent)
            }
        }
        return result
    }

    /// Older versions of the app only treated .mp4 and .mov as video and made no thumbnails.
    /// This fixes tracks that are already in the library. It runs once.
    @MainActor
    func repairVideos(in context: ModelContext) async {
        let doneKey = "didRepairVideos"
        guard !UserDefaults.standard.bool(forKey: doneKey),
              let tracks = try? context.fetch(FetchDescriptor<AudioTrack>()) else { return }

        for track in tracks {
            // The user may have deleted it while we were reading an earlier file
            guard !track.isDeleted else { continue }
            let asset = AVURLAsset(url: fileURL(for: track.fileName))
            // Leave the track alone if its file cannot be read
            guard let videoTracks = try? await asset.loadTracks(withMediaType: .video) else { continue }
            let picture = videoTracks.isEmpty ? nil : await thumbnail(of: asset)

            guard !track.isDeleted else { continue }
            track.isVideo = !videoTracks.isEmpty
            if track.artworkData == nil { track.artworkData = picture }
        }

        do {
            try context.save()
            UserDefaults.standard.set(true, forKey: doneKey)
        } catch {
            print("Failed to repair videos: \(error)")
        }
    }

    private func saveFileToDocuments(url: URL) -> String? {
        // Create a unique filename to avoid overwriting
        let uniqueName = "\(UUID().uuidString).\(url.pathExtension)"

        do {
            try FileManager.default.copyItem(at: url, to: fileURL(for: uniqueName))
            return uniqueName
        } catch {
            print("Failed to save file: \(error)")
            return nil
        }
    }

    /// Reads the saved copy. Returns nil if iOS cannot play it.
    private func extractMetadata(fileName: String, originalName: String) async -> TrackData? {
        let asset = AVURLAsset(url: fileURL(for: fileName))
        guard (try? await asset.load(.isPlayable)) == true else { return nil }

        // Look inside the file: the extension alone does not say whether there is a picture
        let isVideo = (try? await asset.loadTracks(withMediaType: .video))?.isEmpty == false
        let duration = (try? await asset.load(.duration))?.seconds ?? 0

        var title = originalName
        var artist: String? = nil
        var album: String? = nil
        var artworkData: Data? = nil

        for item in (try? await asset.load(.metadata)) ?? [] {
            guard let commonKey = item.commonKey else { continue }

            switch commonKey {
            case .commonKeyTitle:
                // Keep the file name if the title tag is empty
                if let fetchedTitle = try? await item.load(.stringValue), !fetchedTitle.isEmpty {
                    title = fetchedTitle
                }
            case .commonKeyArtist:
                artist = try? await item.load(.stringValue)
            case .commonKeyAlbumName:
                album = try? await item.load(.stringValue)
            case .commonKeyArtwork:
                artworkData = try? await item.load(.dataValue)
            default:
                break
            }
        }

        // A video without its own cover gets a frame from the video
        if isVideo && artworkData == nil {
            artworkData = await thumbnail(of: asset)
        }

        return TrackData(
            title: title,
            artist: artist,
            album: album,
            fileName: fileName,
            duration: duration.isFinite ? duration : 0,
            artworkData: artworkData,
            isVideo: isVideo
        )
    }

    /// A still picture from a video, as JPEG data.
    private func thumbnail(of asset: AVURLAsset) async -> Data? {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true   // keeps portrait videos upright
        generator.maximumSize = CGSize(width: 1000, height: 1000)

        // A little way in, because the very first frame is often black
        let seconds = (try? await asset.load(.duration))?.seconds ?? 0
        let time = CMTime(seconds: seconds.isFinite ? seconds * 0.1 : 0, preferredTimescale: 600)

        guard let image = try? await generator.image(at: time).image else { return nil }
        return UIImage(cgImage: image).jpegData(compressionQuality: 0.8)
    }

    private func fileURL(for fileName: String) -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(fileName)
    }
}
