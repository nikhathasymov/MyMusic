# MusicApp: instructions for Claude Code

Owner: Nikhat (student, first iOS project; built earlier with Gemini's help). Explain changes in plain language so he can explain them in an interview.

Read first: MUSIC_APP_SPEC.md (goal, milestones, rules), then REVIEW.md (known problems), then music_app_old_code.txt (old source, all files pasted together).

Rules
- Swift, SwiftUI, SwiftData. Build with Xcode on this MacBook Air M4 (xcodebuild) and run in the iOS Simulator. Read compiler errors and fix them yourself.
- Work in small milestones. Commit to git after each one. Stop at the end of each milestone, summarize in a few lines, and tell me how to test on my iPhone.
- Ask before deleting files, changing signing or Apple ID settings, or installing tools.
- Never commit media files, secrets or build folders. Add a .gitignore.
- Background audio and lock-screen controls can only be fully tested on the real iPhone. Say so instead of claiming they work.
- Be honest about what is verified (built, run in simulator) and what is only expected to work.

First task: create a new iOS App project (SwiftUI, SwiftData) in this folder, split music_app_old_code.txt into one .swift file per type, and get a clean build. Do not change behaviour yet. Report what broke.
