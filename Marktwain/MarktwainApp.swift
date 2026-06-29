import SwiftUI

@main
struct MarktwainApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .onAppear {
                    DispatchQueue.main.async {
                        if let window = NSApp.keyWindow {
                            window.titlebarAppearsTransparent = true
                            window.backgroundColor = .white
                        }
                    }
                }
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1000, height: 650)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Folder…") {
                    NotificationCenter.default.post(name: Notification.Name("openFolder"), object: nil)
                }
                .keyboardShortcut("o", modifiers: .command)
            }

            CommandMenu("Editor") {
                Button("Export…") {
                    NotificationCenter.default.post(name: Notification.Name("exportFile"), object: nil)
                }
                .keyboardShortcut("e", modifiers: .command)

                Button("Make Font Bigger") {
                    NotificationCenter.default.post(name: Notification.Name("fontSizeBigger"), object: nil)
                }
                .keyboardShortcut("+", modifiers: .command)

                Button("Make Font Smaller") {
                    NotificationCenter.default.post(name: Notification.Name("fontSizeSmaller"), object: nil)
                }
                .keyboardShortcut("-", modifiers: .command)

                Button("Enter Full Screen") {
                    NotificationCenter.default.post(name: Notification.Name("toggleFullscreen"), object: nil)
                }
                .keyboardShortcut("f", modifiers: .command)

                Button("New File") {
                    NotificationCenter.default.post(name: Notification.Name("newFile"), object: nil)
                }
                .keyboardShortcut("n", modifiers: .command)

                Button("Bold") {
                    NotificationCenter.default.post(name: Notification.Name("insertBold"), object: nil)
                }
                .keyboardShortcut("b", modifiers: .command)

                Button("Italic") {
                    NotificationCenter.default.post(name: Notification.Name("insertItalic"), object: nil)
                }
                .keyboardShortcut("i", modifiers: .command)

                Button("Toggle Light/Dark Mode") {
                    NotificationCenter.default.post(name: Notification.Name("toggleDarkMode"), object: nil)
                }
                .keyboardShortcut("l", modifiers: .command)
                
                Button("Typewriter Mode") {
                    NotificationCenter.default.post(name:
Notification.Name("toggleTypewriter"), object: nil)
                }
                .keyboardShortcut("t", modifiers: .command)

            }
        }
    }
}

