# Music app: spec and instructions for Claude Code (draft v1)

## Goal
An offline iPhone app that imports audio and video files and plays them like a music app, with background playback.

## Step 0 (before any rewriting)
Read music_app_old_code.txt (SwiftUI, SwiftData, AVFoundation, MediaPlayer). List what is broken or missing. Wait for my approval before rewriting anything.

## Must-have features
1. Import audio and video files from the Files app (copy them into the app's storage).
2. Library with search, sorted by title and date added.
3. Playback: play, pause, seek, next, previous, shuffle, repeat.
4. Video files play with video, and can also play as audio only.
5. Background playback, plus lock-screen and control-center controls (title, artwork, progress).
6. Edit title, artist and artwork.

## Nice-to-have (only after the above works)
Playlists, favorites, sleep timer, simple settings screen.

## Milestones (commit to git after each one)
1. App builds and runs in the simulator.
2. Import files and show the library.
3. Audio playback with seek and next/previous.
4. Background playback and lock-screen controls.
5. Video playback and audio-only mode.
6. Editing, polish, and a README with screenshots.

## Rules for Claude Code
- Use Swift, SwiftUI and SwiftData. Build with Xcode on my MacBook Air M4 and read the compiler errors yourself.
- Small steps. After each milestone, tell me in plain language what changed and how to test it on my iPhone.
- Ask before deleting files, changing project settings, or touching signing and Apple ID settings.
- Never commit secrets or large media files to git.
- Explain anything I might be asked about in an interview.

## Notes
- Apps installed with a free Apple ID usually expire after about 7 days and need reinstalling. [Verify before relying on this.]
- This is a learning and portfolio project, built with AI assistance. Say so in the README.
