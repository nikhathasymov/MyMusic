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
    func importFiles(from urls: [URL]) async -> [TrackData] {
        var importedTracks: [TrackData] = []
        
        for url in urls {
            // 1. Security check for 'Sandbox' files
            guard url.startAccessingSecurityScopedResource() else { continue }
            
            defer { url.stopAccessingSecurityScopedResource() }
            
            // 2. Copy the file to the App's permanent documents folder
            if let savedFileName = saveFileToDocuments(url: url) {
                // 3. Extract the pretty info (Title, Cover, etc.)
                if let trackData = await extractMetadata(for: url, fileName: savedFileName) {
                    importedTracks.append(trackData)
                }
            }
        }
        return importedTracks
    }
    
    private func saveFileToDocuments(url: URL) -> String? {
        let fileManager = FileManager.default
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        
        // Create a unique filename to avoid overwriting
        let uniqueName = "\(UUID().uuidString).\(url.pathExtension)"
        let destinationURL = docs.appendingPathComponent(uniqueName)
        
        do {
            try fileManager.copyItem(at: url, to: destinationURL)
            return uniqueName
        } catch {
            print("Failed to save file: \(error)")
            return nil
        }
    }
    
    private func extractMetadata(for url: URL, fileName: String) async -> TrackData? {
            let asset = AVAsset(url: url)
            let isVideo = url.pathExtension.lowercased() == "mp4" || url.pathExtension.lowercased() == "mov"
            
            do {
                // Load metadata and duration asynchronously
                let (metadata, duration) = try await asset.load(.metadata, .duration)
                
                var title = url.deletingPathExtension().lastPathComponent
                var artist: String? = nil
                var album: String? = nil
                var artworkData: Data? = nil
                
                for item in metadata {
                    guard let commonKey = item.commonKey else { continue }
                    
                    switch commonKey {
                    case .commonKeyTitle:
                        // FIX: Unwrapping the optional String
                        if let fetchedTitle = try? await item.load(.stringValue) {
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
                
                return TrackData(
                    title: title,
                    artist: artist,
                    album: album,
                    fileName: fileName,
                    duration: duration.seconds,
                    artworkData: artworkData,
                    isVideo: isVideo
                )
            } catch {
                return TrackData(
                    title: url.deletingPathExtension().lastPathComponent,
                    artist: "Unknown",
                    album: nil,
                    fileName: fileName,
                    duration: 0,
                    artworkData: nil,
                    isVideo: isVideo
                )
            }
        }
}
