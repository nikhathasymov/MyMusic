# Review of the old music app code (step 0)

Based on reading music_app_old_code.txt only. Nothing was compiled or run, so every item is "likely", not confirmed. Verify by building in Xcode.

## What exists (good base)
SwiftUI + SwiftData + AVPlayer. Import from Files (copied into Documents), metadata/artwork extraction, library with search, mini player and full player, video via AVKit, shuffle/repeat, artwork editing, basic lock-screen info. About 10 files, all pasted into one text file.

## Blockers (project does not exist yet)
1. **No Xcode project.** The txt is only pasted source with label lines ("audiotrack", "library view"...) and a duplicate `import Foundation`. It must be split into one .swift file per type inside a new iOS App project (SwiftUI, SwiftData).
2. **Background audio is not configured in code.** Needs the "Audio, AirPlay, and Picture in Picture" background mode (UIBackgroundModes = audio) in the project settings. Cannot be seen from the code, so check it.

## Bugs and missing pieces (priority order)
1. **Lock-screen buttons do not work.** There is no MPRemoteCommandCenter setup (play, pause, next, previous, seek). Now Playing info also lacks duration, elapsed time and playback rate, and `togglePlayback()` never updates it.
2. **Play state can go out of sync.** `isPlaying` is flipped by hand, not read from the player. No handling for audio interruptions (calls, Siri) or headphones being unplugged.
3. **Deleting a track leaves the file behind.** Only the database row is removed; the copied media file in Documents stays, so storage leaks.
4. **Notification observer leak.** A new `AVPlayerItemDidPlayToEndTime` observer is added on every `play()` and never removed; the closure also captures `self` strongly.
5. **Possible compile problem in sorting.** `SortDescriptor(\AudioTrack.artist)` uses an optional String key path, which often does not compile. Also no "date added" sort (the model has no dateAdded field).
6. **Search predicate may fail.** `?? false` inside `#Predicate` is risky in SwiftData depending on the OS version. Test it.
7. **Empty library shows the wrong screen.** `ContentUnavailableView.search` appears when the library is empty, not only when a search has no results.
8. **Video handling is incomplete.** Only .mp4 and .mov count as video (not .m4v and others), no audio-only mode for videos, no thumbnail for videos, and video playback will pause in the background unless handled.
9. **Playback logic gaps.** Shuffle can pick the same track again, previous ignores shuffle/history, repeat is repeat-one only, and deleting the playing track is not handled.
10. **Slider behaviour.** Seeking on every drag change fights with the 0.5 s time observer updates, so the slider may jitter.
11. **Deprecated or strict-concurrency issues.** `AVAsset(url:)` is deprecated (use `AVURLAsset`). AudioEngine is not `@MainActor`, which will produce warnings under Swift 6 settings.
12. **Unused code.** `PlayerViewModel.progress` is not used by the view, and `TrackRowView` has no tap target besides the gesture in the list.

## Missing vs the spec (MUSIC_APP_SPEC.md)
Sort by date added, playlists, favorites, sleep timer, settings screen, resume position, README with screenshots.

## Suggested order
1. Create the Xcode project, split the files, get a clean build in the simulator.
2. Fix items 3, 5, 6, 7 (data and library) and verify import + search.
3. Fix playback core: items 2, 4, 9, 10.
4. Background audio plus lock-screen controls: blocker 2 and item 1 (test on the real iPhone).
5. Video: item 8.
6. Then the nice-to-haves.
