# Marktwain

A native macOS Markdown editor built with SwiftUI with [Kagi Assistant](https://assistant.kagi.com/). 

<img width="1470" height="956" alt="Marktwain interface" src="https://github.com/user-attachments/assets/87544c53-5e86-4a6b-9e96-1a6a26e8a0e3" />

## What is it? 
Marktwain is a markdown editor for long projects, like novels. It lets you edit project files in markdown and uses metadata stored in each file to track summaries, tasks, notes and file status. At any time, you can export a new markdown file of the project's outline or manuscript. 

## Vibe Alert
I'm not a developer and I don't know about I feel about LLMs, but I did want to see what it was capable of. If you hate it and hate that I made it, I get it. It's an experiment. I kind of hate it too. 

## Credit
I do have to credit [Cheese Paper](https://codeberg.org/ByteOfBrie/cheese-paper) for most of the ideas underpinning Marktwain. Cheese Paper is brilliant and might be more to your tastes. (Or at least achieves most of what Marktwain does without the stink of being AI coded.) 

## How It Works
Pick a folder (or make a new one). That's your Project. It's made up entirely of the markdown files contained inside. 

<img width="500" height="391" alt="Markdown files in a folder" src="https://github.com/user-attachments/assets/8477fcbe-8c2d-4180-8c11-429481bb9ef5" /><img width="754" height="594" alt="Metadata stored inside the markdown file" src="https://github.com/user-attachments/assets/3b65714b-05a5-4721-b3ff-af3a8ae15ac9" />

### Shortcuts
| Shortcut | What It Does |
|:--|:--|
| ⌘+N | New File |
| ⌘+O | Open a Different Project |
| ⌘+E | Export Outline or Manuscript |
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


