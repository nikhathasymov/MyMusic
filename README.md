<img src="docs/icon.png" width="96" alt="MyMusic app icon: red music notes on black">

# MyMusic

An offline music and video player for iPhone. You import files from the Files app, and MyMusic plays them like a music app. No account, streaming or internet connection is needed.

Built with Swift, SwiftUI, SwiftData, AVFoundation and MediaPlayer. It uses no third-party libraries.

> This is a learning and portfolio project, **built with AI assistance**. An earlier version was written with help from Google Gemini. It was then turned into a working Xcode project, fixed and extended with Claude Code.

## My part

- Set the goal: an offline player to replace the app I had been using
- Chose the features, including folders, audio extraction from videos, a sleep timer, pinning, selecting several items and saving videos to Photos
- Asked for design changes, such as the app icon and hiding the player controls with a tap
- Tried the app on my own iPhone and reported what to change

## Screenshots

| Library | Select | Audio | Video | Edit info |
|---|---|---|---|---|
| <img src="docs/screenshots/library.png" width="180" alt="Library with a pinned folder, a pinned track and a mini player"> | <img src="docs/screenshots/select.png" width="180" alt="Two tracks ticked, with buttons to pin, move or delete them"> | <img src="docs/screenshots/player.png" width="180" alt="Player showing cover art and playback controls"> | <img src="docs/screenshots/video.png" width="180" alt="Player showing a video in its own shape"> | <img src="docs/screenshots/edit.png" width="180" alt="Screen for editing cover, title and artist"> |

Taken in the iOS Simulator with invented songs and artwork. The volume slider only appears on a real iPhone.

## Features

**Library**
- Import audio and video files from the Files app, several at a time
- Reads title, artist, album and cover art from each file, and makes a thumbnail for videos without a cover
- Search by title or artist; sort by title, artist or date added
- Edit the title, artist and cover
- Folders: create, rename and delete them, and move tracks in and out. Deleting a folder keeps its tracks
- Extract the sound of a video as a separate audio track (long-press the video)
- Save a copy of a video to the Photos app (long-press the video). The app asks only for permission to add, not to see your photos
- Delete with a swipe or a long press
- Pin folders and tracks (long-press) so they stay at the top of their list
- **Select** several items at once to pin, move or delete them, with Select All
- Files that iOS cannot play are reported and not imported

**Player**
- Play, pause, seek, next, previous, and skip 10 seconds back or forward
- Shuffle (each track once, and Previous retraces your steps)
- Repeat off, all or one
- Playback speed from 0.5× to 2×
- Sleep timer: 5 to 60 minutes, or the end of the current track
- Queue list and volume slider
- Mini player in the library; tapping the track that is playing reopens it without restarting
- Tap the picture to hide or show the controls
- Close with the button or by swiping down on the picture

**Video**
- Shown in its own shape, wide or tall
- Fills the screen when the phone is turned sideways

**Background audio** (see [Testing status](#testing-status))
- Keeps playing when the app is in the background
- Title, artist, cover and progress on the lock screen and in Control Center, with playback controls
- Pauses for calls and when headphones are disconnected

## Running it

You need a Mac with Xcode (developed with Xcode 27.2). The app targets iOS 17 or later and is designed for iPhone.

1. Clone or download this repository, then open `MyMusic.xcodeproj`.
2. To use a real iPhone, select the **MyMusic** target, open **Signing & Capabilities**, choose your own team and change the bundle identifier to one of your own.
3. Pick an iPhone or a simulator at the top of the window and press **⌘R**.
4. On a real iPhone you may also need to turn on **Developer Mode** (Settings → Privacy & Security) and trust your developer profile (Settings → General → VPN & Device Management).

With a free Apple ID, the installed app stops opening after 7 days. Run it from Xcode again to renew it.

**Your media lives inside the app.** Deleting MyMusic from the phone also deletes the files you imported, so keep your originals.

## How it works

```
MyMusic/
├── App/            App start-up: audio session and database
├── Models/         Data and rules (track, folder, play queue, sorting, repeat, sleep timer)
├── Services/
│   ├── AudioEngine.swift      Playback, background audio, lock screen
│   └── LibraryManager.swift   Import, delete, metadata, thumbnails, audio extraction
├── ViewModels/     State shared by the screens
└── Views/          SwiftUI screens
MyMusic-Info.plist  Background audio setting and the Photos permission message
```

Design decisions:

- **Imported files are copied into the app's own storage.** Moving or deleting the original cannot break the library. Deleting a track removes the database entry first and the file only if that was saved.
- **One audio player for the whole app.** Screens only show its state, so closing the player screen does not interrupt playback.
- **Play and pause state is read from the player, never set by hand.** That keeps the buttons correct when something else pauses playback, such as a call.
- **The play queue is plain Swift with no audio code**, so shuffle and repeat rules can be tested on their own.
- **A folder is only a database record.** Moving a track changes which folder it points to; the file itself stays where it is.
- **Extracted audio is saved as M4A**, not MP3, because Apple's frameworks can play MP3 but cannot create it.
- **Search and sort happen in Swift.** The title on screen may be one the user typed, worked out in code, which the database cannot search.
- **Video is drawn on a player layer that is detached in the background**, so that the sound can carry on.

## Testing status

**Checked in the iOS Simulator (iOS 27):** importing, search and sorting, editing titles and covers, deleting, playback controls, shuffle and repeat, video, sideways layout, speed, sleep timer, queue, hiding the controls, closing (button and swipe) and reopening the player, folders, audio extraction, saving a video to Photos (allowed and refused), selecting several items, pinning, keeping changes after the app is force-stopped, and upgrading a library saved before folders existed.

**Tried on a real iPhone (15 Pro Max):** the author used most of the app, reports that it runs smoothly, and found no problems with the points below. This was an informal check, not a step-by-step test.
- Playback with the screen locked, including video
- Lock screen, Control Center and headphone buttons
- Behaviour during calls and when headphones are disconnected
- The volume slider
- Saving a video to Photos
- Pinning and selecting several items

Versions of iOS earlier than 27 have not been systematically tested.

## Known limitations

- No playlists, favorites or settings screen
- A track can be in only one folder, and folders cannot contain other folders
- No progress indicator while large files are importing
- No equalizer
- Audio tracks cannot be exported back out of the app; only videos can be saved, to Photos
- Shuffle, repeat, speed and playback position are not remembered after the app is closed
- Opening the app may pause audio from other apps

## Licence

Released under the [MIT License](LICENSE).
