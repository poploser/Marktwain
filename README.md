# Marktwain

A native macOS Markdown editor built with SwiftUI.

| ⌘+F | Fullscreen Mode On/Off |
| ⌘+T | Typewriter Mode On/Off |
| ⌘+L | Toggle Light/Dark |
| ⌘+(+/-) | Make the Editor Text Bigger/Smaller |
| ⌘+B | Insert Bold Markdown Syntax |
| ⌘+I | Insert Italic Markdown Syntax |

### Other Usage Notes
- If you set the status of a file to "Note", the file will not compile and export as part of an outline or manuscript.
- Exporting to a Manuscript compiles all of the content and none of the metadata. You can choose to include filenames as titles in the compile.
- Exporting to an Outline compiles all of the filenames as titles and summaries for each file. <img width="436" height="359" alt="Export to a new markdown file" src="https://github.com/user-attachments/assets/fb82b2fb-4fc7-48a1-821d-bb8f3e0f4bfd" />

---

## Requirements

- macOS Sequoia (15.0+)
- Xcode 16+

## Build

1. Clone the repo
2. Open `Marktwain.xcodeproj` in Xcode
3. Select the **My Mac** scheme
4. Build & Run (⌘R)

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for version history.
