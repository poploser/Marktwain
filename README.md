# Marktwain

### What is it? 
Marktwain is a markdown editor for long projects, like novels. It lets you edit project files in markdown and uses metadata stored in each file to track summaries, tasks, notes and file status. At any time, you can export a new markdown file of the project's outline or manuscript. 

### Vibe Alert
I'm not a developer and I don't know about I feel about LLMs, but I did want to see what it was capable of. If you hate it and hate that I made it, I get it. It's an experiment. I kind of hate it too. 

### Credit
I do have to credit [Cheese Paper](https://codeberg.org/ByteOfBrie/cheese-paper) for most of the ideas underpinning Marktwain. 

### How It Works
Pick a folder (or make a new one). That's your Project. It's made up entirely of the markdown files contained inside. 

### Shortcuts
| Shortcut | What It Does |
|:--|:--|
| ⌘+N | New File |
| ⌘+O | Open a Different Project |
| ⌘+E | Export Outline or Manuscript |
| ⌘+F | Fullscreen Mode On/Off |
| ⌘+L | Toggle Light/Dark |
| ⌘+(+/-) | Make the Editor Text Bigger/Smaller |
| ⌘+B | Insert Bold Markdown Syntax |
| ⌘+I | Insert Italic Markdown Syntax | 

### Other Usage Notes
- If you set the status of a file to "Note", the file will not compile and export as part of an outline or manuscript.
- Exporting to a Manuscript compiles all of the content and none of the metadata. You can choose to include filenames as titles in the compile. 
- Exporting to an Outline compiles all of the filenames as titles and summaries for each file. 
