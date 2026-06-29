import SwiftUI
import UniformTypeIdentifiers

// MARK: - View Extensions

extension View {
    func onWidthChange(_ action: @escaping (CGFloat) -> Void) -> some View {
        self.background(
            GeometryReader { reader in
                Color.clear
                    .onChange(of: reader.frame(in: .global).width) { _, newWidth in
                        action(newWidth)
                    }
            }
        )
    }

    func cursor(_ cursor: NSCursor) -> some View {
        self.onHover { hovering in
            if hovering {
                cursor.push()
            } else {
                NSCursor.pop()
            }
        }
    }
}

// MARK: - Data Models

struct FileItem: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    let name: String
    let sortPrefix: String
    let isDirectory: Bool
    let status: String

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: FileItem, rhs: FileItem) -> Bool {
        lhs.id == rhs.id
    }
}

// MARK: - TOML Metadata

struct FileMetadata {
    var summary: String
    var todo: String
    var notes: String
    var status: String

    static let empty = FileMetadata(summary: "", todo: "", notes: "", status: "")

    func toTOML() -> String {
        var lines: [String] = []
        lines.append("+++")
        lines.append("summary = \"\(escapeTOML(summary))\"")
        lines.append("todo = \"\(escapeTOML(todo))\"")
        lines.append("notes = \"\(escapeTOML(notes))\"")
        lines.append("status = \"\(escapeTOML(status))\"")
        lines.append("+++")
        return lines.joined(separator: "\n")
    }

    private func escapeTOML(_ value: String) -> String {
        return value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
    }
}

// MARK: - File Content (Front Matter + Body)

struct FileContent {
    var metadata: FileMetadata
    var body: String

    var fullText: String {
        if metadata.summary.isEmpty && metadata.todo.isEmpty && metadata.notes.isEmpty && metadata.status.isEmpty {
            return body
        }
        return metadata.toTOML() + "\n\n" + body
    }

    static func parse(_ text: String) -> FileContent {
        guard text.hasPrefix("+++") else {
            return FileContent(metadata: .empty, body: text)
        }

        let lines = text.components(separatedBy: "\n")
        guard let closingIndex = lines.dropFirst().firstIndex(of: "+++") else {
            return FileContent(metadata: .empty, body: text)
        }

        var meta = FileMetadata.empty
        for i in 1..<closingIndex {
            let line = lines[i].trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("summary") {
                meta.summary = extractTOMLValue(from: line)
            } else if line.hasPrefix("todo") {
                meta.todo = extractTOMLValue(from: line)
            } else if line.hasPrefix("notes") {
                meta.notes = extractTOMLValue(from: line)
            } else if line.hasPrefix("status") {
                meta.status = extractTOMLValue(from: line)
            }
        }

        let bodyStart = closingIndex + 1
        let bodyLines = Array(lines[bodyStart...])
        let body = bodyLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)

        return FileContent(metadata: meta, body: body)
    }

    private static func extractTOMLValue(from line: String) -> String {
        guard let eqRange = line.range(of: "=") else { return "" }
        var value = line[eqRange.upperBound...].trimmingCharacters(in: .whitespaces)
        if value.hasPrefix("\"") { value = String(value.dropFirst()) }
        if value.hasSuffix("\"") { value = String(value.dropLast()) }
        return value
            .replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\\"", with: "\"")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }
}

// MARK: - Filename Prefix Helpers

struct PrefixHelper {
    static func parsePrefix(from filename: String) -> (prefix: String, cleanName: String) {
        let pattern = "^\\d{3} "
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return ("", filename)
        }
        let range = NSRange(filename.startIndex..., in: filename)
        if let match = regex.firstMatch(in: filename, range: range) {
            let prefixRange = Range(match.range(at: 0), in: filename)!
            let prefix = String(filename[prefixRange]).trimmingCharacters(in: .whitespaces)
            let cleanName = String(filename[Range(match.range(at: 0), in: filename)!.upperBound...])
            return (prefix, cleanName)
        }
        return ("", filename)
    }

    static func formatPrefix(_ index: Int) -> String {
        return String(format: "%03d", index + 1)
    }

    static func buildFilename(index: Int, baseName: String) -> String {
        let prefix = formatPrefix(index)
        let name = baseName.hasSuffix(".md") ? baseName : "\(baseName).md"
        return "\(prefix) \(name)"
    }

    static func displayName(from filename: String) -> String {
        let (_, clean) = parsePrefix(from: filename)
        if clean.hasSuffix(".md") {
            return String(clean.dropLast(3))
        }
        return clean
    }
}

// MARK: - FontChangeObserver

struct FontChangeObserver: NSViewRepresentable {
    @Binding var fontName: String
    @Binding var fontSize: Double

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        NSFontManager.shared.target = context.coordinator
        NSFontManager.shared.action = #selector(Coordinator.changeFont(_:))
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(fontName: $fontName, fontSize: $fontSize)
    }

    class Coordinator: NSObject {
        var fontName: Binding<String>
        var fontSize: Binding<Double>

        init(fontName: Binding<String>, fontSize: Binding<Double>) {
            self.fontName = fontName
            self.fontSize = fontSize
            super.init()
        }

        @objc func changeFont(_ sender: Any?) {
            let manager = NSFontManager.shared
            let currentFont = NSFont(name: fontName.wrappedValue, size: fontSize.wrappedValue)
                ?? NSFont.monospacedSystemFont(ofSize: fontSize.wrappedValue, weight: .regular)
            let newFont = manager.convert(currentFont)
            fontName.wrappedValue = newFont.fontName
            fontSize.wrappedValue = Double(newFont.pointSize)
        }
    }
}

// MARK: - Todo List View

struct TodoListView: View {
    @Binding var todo: String
    @State private var tasks: [TodoItem] = []
    @State private var newTaskText: String = ""
    @State private var editingIndex: Int?
    @State private var editingText: String = ""
    @State private var hoveredIndex: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            List {
                ForEach(Array(tasks.enumerated()), id: \.offset) { index, task in
                    HStack(spacing: 6) {
                        Button {
                            toggleTask(at: index)
                        } label: {
                            Image(systemName: task.done ? "checkmark.square.fill" : "square")
                                .font(.system(size: 14))
                                .foregroundStyle(task.done ? .secondary : .primary)
                        }
                        .buttonStyle(.plain)

                        if editingIndex == index {
                            TextField("Edit task", text: $editingText)
                                .font(.system(size: 13))
                                .textFieldStyle(.plain)
                                .onSubmit { commitEdit() }
                                .onExitCommand { cancelEdit() }
                        } else {
                            Text(task.text)
                                .font(.system(size: 13))
                                .foregroundStyle(task.done ? .secondary : .primary)
                                .strikethrough(task.done)
                                .lineLimit(hoveredIndex == index ? nil : 2)
                                .onHover { hovering in
                                    hoveredIndex = hovering ? index : (hoveredIndex == index ? nil : hoveredIndex)
                                }
                        }

                        Spacer()

                        Image(systemName: "line.3.horizontal")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.quaternary)
                    }
                    .contextMenu {
                        Button("Edit Task") {
                            startEdit(at: index)
                        }
                        Button("Delete Task", role: .destructive) {
                            deleteTask(at: index)
                        }
                    }
                }
                .onMove { from, to in
                    tasks.move(fromOffsets: from, toOffset: to)
                    syncToTodo()
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color(nsColor: .controlBackgroundColor))
            .frame(maxHeight: .infinity)
            .scrollIndicators(.visible)

            HStack(spacing: 6) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)

                TextField("Add task…", text: $newTaskText)
                    .font(.system(size: 13))
                    .textFieldStyle(.plain)
                    .onSubmit {
                        addTask()
                    }
            }
        }
        .onAppear {
            tasks = TodoItem.parse(from: todo)
        }
        .onChange(of: todo) {
            tasks = TodoItem.parse(from: todo)
        }
    }

    private func addTask() {
        let trimmed = newTaskText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        tasks.append(TodoItem(text: trimmed, done: false))
        sortTasks()
        syncToTodo()
        newTaskText = ""
    }

    private func toggleTask(at index: Int) {
        guard index < tasks.count else { return }
        tasks[index].done.toggle()
        sortTasks()
        syncToTodo()
    }

    private func sortTasks() {
        tasks.sort { a, b in
            if a.done != b.done { return !a.done }
            return false
        }
    }

    private func deleteTask(at index: Int) {
        guard index < tasks.count else { return }
        tasks.remove(at: index)
        syncToTodo()
    }
    
    private func startEdit(at index: Int) {
        guard index < tasks.count else { return }
        editingIndex = index
        editingText = tasks[index].text
    }

    private func commitEdit() {
        guard let idx = editingIndex else { return }
        let trimmed = editingText.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty {
            tasks[idx].text = trimmed
            syncToTodo()
        }
        editingIndex = nil
        editingText = ""
    }

    private func cancelEdit() {
        editingIndex = nil
        editingText = ""
    }


    private func syncToTodo() {
        todo = TodoItem.serialize(tasks)
    }
}

struct TodoItem {
    var text: String
    var done: Bool

    static func parse(from markdown: String) -> [TodoItem] {
        var items: [TodoItem] = []
        for line in markdown.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("- [x] ") || trimmed.hasPrefix("- [X] ") {
                let text = trimmed.dropFirst(6).trimmingCharacters(in: .whitespaces)
                items.append(TodoItem(text: String(text), done: true))
            } else if trimmed.hasPrefix("- [ ] ") {
                let text = trimmed.dropFirst(6).trimmingCharacters(in: .whitespaces)
                items.append(TodoItem(text: String(text), done: false))
            }
        }
        return items
    }

    static func serialize(_ tasks: [TodoItem]) -> String {
        tasks.map { task in
            task.done ? "- [x] \(task.text)" : "- [ ] \(task.text)"
        }.joined(separator: "\n")
    }
}

// MARK: - Syntax-Dimming Editor

struct SyntaxEditor: NSViewRepresentable {
    @Binding var text: String
    var font: NSFont
    var lineHeightMultiple: CGFloat
    var isDarkMode: Bool
    var typewriterMode: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, lineHeightMultiple: lineHeightMultiple, font:
font, isDarkMode: isDarkMode, typewriterMode: typewriterMode)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }

        textView.delegate = context.coordinator
        textView.layoutManager?.delegate = context.coordinator
        textView.isRichText = false
        textView.font = font
        textView.textColor = isDarkMode ? NSColor.white : NSColor.black
        textView.backgroundColor = isDarkMode ? NSColor.black : NSColor.white
        textView.drawsBackground = true
        textView.isEditable = true
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isContinuousSpellCheckingEnabled = true
        textView.insertionPointColor = isDarkMode ? NSColor.white : NSColor.black
        textView.textContainerInset = NSSize(width: 0, height: 4)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true

        textView.string = ""

        context.coordinator.textView = textView

        scrollView.borderType = .noBorder
        scrollView.drawsBackground = false
        scrollView.backgroundColor = isDarkMode ? NSColor.black : NSColor.white

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        guard !context.coordinator.isUpdating else { return }

        if textView.string != text {
            textView.string = text
            if let ts = textView.textStorage {
                let fullRange = NSRange(location: 0, length: ts.length)
                ts.beginEditing()
                SyntaxEditor.dimMarkdown(in: ts, fullRange: fullRange, isDarkMode: isDarkMode)
                ts.endEditing()
            }
        }
        if textView.font != font {
            textView.font = font
            context.coordinator.font = font
        }

        let needsColorUpdate = context.coordinator.isDarkMode != isDarkMode
        if needsColorUpdate {
            context.coordinator.isDarkMode = isDarkMode
            textView.textColor = isDarkMode ? NSColor.white : NSColor.black
            textView.backgroundColor = isDarkMode ? NSColor.black : NSColor.white
            textView.insertionPointColor = isDarkMode ? NSColor.white : NSColor.black
            scrollView.backgroundColor = isDarkMode ? NSColor.black : NSColor.white
            if let ts = textView.textStorage {
                let fullRange = NSRange(location: 0, length: ts.length)
                ts.beginEditing()
                SyntaxEditor.dimMarkdown(in: ts, fullRange: fullRange, isDarkMode: isDarkMode)
                ts.endEditing()
            }
        }

        if context.coordinator.typewriterMode != typewriterMode {
            context.coordinator.typewriterMode = typewriterMode
            if typewriterMode {
                let coordinator = context.coordinator
                DispatchQueue.main.async {
                    coordinator.centerCursor()
                }
            }
        }
        
        if context.coordinator.lineHeightMultiple != lineHeightMultiple {
            context.coordinator.lineHeightMultiple = lineHeightMultiple
            textView.textStorage?.invalidateAttributes(in: NSRange(location: 0, length: textView.textStorage?.length ?? 0))
            textView.layoutManager?.invalidateLayout(forCharacterRange: NSRange(location: 0, length: textView.textStorage?.length ?? 0), actualCharacterRange: nil)
        }
    }

    static func dimMarkdown(in storage: NSTextStorage, fullRange: NSRange, isDarkMode: Bool = false) {
        let baseColor: NSColor = isDarkMode ? .white : .black
        let dimColor: NSColor = isDarkMode ? .darkGray : .lightGray

        storage.addAttribute(.foregroundColor, value: baseColor, range: fullRange)

        let text = storage.string as NSString

        applyPattern("^(#{1,6})\\s.*$", in: text, storage: storage, options: .anchorsMatchLines) { matchRange in
            let sub = text.substring(with: matchRange)
            let hashCount = sub.prefix(while: { $0 == "#" }).count
            storage.addAttribute(.foregroundColor, value: dimColor, range: NSRange(location: matchRange.location, length: hashCount))
        }

        applyPattern("(\\*\\*|__)(?=\\S)(.*?\\S)(\\*\\*|__)", in: text, storage: storage) { matchRange in
            storage.addAttribute(.foregroundColor, value: dimColor, range: NSRange(location: matchRange.location, length: 2))
            storage.addAttribute(.foregroundColor, value: dimColor, range: NSRange(location: matchRange.upperBound - 2, length: 2))
        }

        applyPattern("(?<!\\*)\\*(?!\\*)(.+?)(?<!\\*)\\*(?!\\*)", in: text, storage: storage) { matchRange in
            storage.addAttribute(.foregroundColor, value: dimColor, range: NSRange(location: matchRange.location, length: 1))
            storage.addAttribute(.foregroundColor, value: dimColor, range: NSRange(location: matchRange.upperBound - 1, length: 1))
        }

        applyPattern("\\[([^\\]]+)\\]\\(([^\\)]+)\\)", in: text, storage: storage) { matchRange in
            let sub = text.substring(with: matchRange)
            if let openBracket = sub.range(of: "[") {
                let nsOB = NSRange(openBracket, in: sub)
                storage.addAttribute(.foregroundColor, value: dimColor, range: NSRange(location: matchRange.location + nsOB.location, length: 1))
            }
            if let closeBracket = sub.range(of: "](") {
                let nsCB = NSRange(closeBracket, in: sub)
                storage.addAttribute(.foregroundColor, value: dimColor, range: NSRange(location: matchRange.location + nsCB.location, length: nsCB.length))
            }
            if let closeParen = sub.range(of: ")", options: .backwards) {
                let nsCP = NSRange(closeParen, in: sub)
                storage.addAttribute(.foregroundColor, value: dimColor, range: NSRange(location: matchRange.location + nsCP.location, length: 1))
            }
        }

        applyPattern("^[-*_]{3,}\\s*$", in: text, storage: storage, options: .anchorsMatchLines) { matchRange in
            storage.addAttribute(.foregroundColor, value: dimColor, range: matchRange)
        }

        applyPattern("^[\\s]*([-*+]\\s|\\d+\\.\\s)", in: text, storage: storage, options: .anchorsMatchLines) { matchRange in
            storage.addAttribute(.foregroundColor, value: dimColor, range: matchRange)
        }

        applyPattern("`[^`]+`", in: text, storage: storage) { matchRange in
            storage.addAttribute(.foregroundColor, value: dimColor, range: NSRange(location: matchRange.location, length: 1))
            storage.addAttribute(.foregroundColor, value: dimColor, range: NSRange(location: matchRange.upperBound - 1, length: 1))
        }

        applyPattern("^>\\s?", in: text, storage: storage, options: .anchorsMatchLines) { matchRange in
            storage.addAttribute(.foregroundColor, value: dimColor, range: matchRange)
        }
    }

    static func applyPattern(_ pattern: String, in text: NSString, storage: NSTextStorage, options: NSRegularExpression.Options = [], handler: (NSRange) -> Void) {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else { return }
        let matches = regex.matches(in: text as String, options: [], range: NSRange(location: 0, length: text.length))
        for match in matches {
            handler(match.range)
        }
    }

    class Coordinator: NSObject, NSTextViewDelegate, NSLayoutManagerDelegate {
        var text: Binding<String>
        weak var textView: NSTextView?
        var isUpdating: Bool = false
        var lineHeightMultiple: CGFloat
        var font: NSFont
        var isDarkMode: Bool
        var typewriterMode: Bool

        private var boldObserver: Any?
        private var italicObserver: Any?

        init(text: Binding<String>, lineHeightMultiple: CGFloat, font: NSFont,
isDarkMode: Bool, typewriterMode: Bool) {
            self.text = text
            self.lineHeightMultiple = lineHeightMultiple
            self.font = font
            self.isDarkMode = isDarkMode
            self.typewriterMode = typewriterMode
            super.init()
            setupObservers()
        }

        deinit {
            if let obs = boldObserver { NotificationCenter.default.removeObserver(obs) }
            if let obs = italicObserver { NotificationCenter.default.removeObserver(obs) }
        }

        private func setupObservers() {
            boldObserver = NotificationCenter.default.addObserver(forName: Notification.Name("insertBold"), object: nil, queue: .main) { [weak self] _ in
                self?.wrapSelection(prefix: "**", suffix: "**")
            }
            italicObserver = NotificationCenter.default.addObserver(forName: Notification.Name("insertItalic"), object: nil, queue: .main) { [weak self] _ in
                self?.wrapSelection(prefix: "*", suffix: "*")
            }
        }

        private func wrapSelection(prefix: String, suffix: String) {
            guard let tv = textView, let ts = tv.textStorage else { return }
            let selectedRange = tv.selectedRange()

            if selectedRange.length == 0 {
                let insertText = prefix + suffix
                if tv.shouldChangeText(in: selectedRange, replacementString: insertText) {
                    ts.beginEditing()
                    ts.replaceCharacters(in: selectedRange, with: insertText)
                    ts.endEditing()
                    tv.didChangeText()
                    tv.setSelectedRange(NSRange(location: selectedRange.location + prefix.count, length: 0))
                }
            } else {
                let selectedText = ts.attributedSubstring(from: selectedRange).string
                let newText = prefix + selectedText + suffix
                if tv.shouldChangeText(in: selectedRange, replacementString: newText) {
                    ts.beginEditing()
                    ts.replaceCharacters(in: selectedRange, with: newText)
                    SyntaxEditor.dimMarkdown(in: ts, fullRange: NSRange(location: 0, length: ts.length), isDarkMode: isDarkMode)
                    ts.endEditing()
                    tv.didChangeText()
                    tv.setSelectedRange(NSRange(location: selectedRange.location, length: newText.count))
                }
            }

            isUpdating = true
            text.wrappedValue = ts.string
            isUpdating = false
        }

        func textDidChange(_ notification: Notification) {
            guard let tv = textView, let ts = tv.textStorage else { return }
            isUpdating = true
            text.wrappedValue = ts.string
            isUpdating = false
            let fullRange = NSRange(location: 0, length: ts.length)
            ts.beginEditing()
            SyntaxEditor.dimMarkdown(in: ts, fullRange: fullRange, isDarkMode:
isDarkMode)
            ts.endEditing()
            centerCursor()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            centerCursor()
        }

        func centerCursor() {
            guard typewriterMode, let tv = textView,
                  let scrollView = tv.enclosingScrollView else { return }
            let selectedRange = tv.selectedRange()
            let glyphRange = tv.layoutManager?.glyphRange(forCharacterRange:
selectedRange, actualCharacterRange: nil) ?? NSRange(location: 0, length: 0)
            let glyphIndex = glyphRange.location
            let lineRect = tv.layoutManager?.lineFragmentRect(forGlyphAt:
glyphIndex, effectiveRange: nil) ?? .zero
            let visibleRect = scrollView.contentView.bounds
            let targetOrigin = NSPoint(
                x: 0,
                y: lineRect.midY - visibleRect.height / 2
            )
            let docHeight = tv.bounds.height
            let clampedY = max(0, min(targetOrigin.y, max(0, docHeight -
visibleRect.height)))
            scrollView.contentView.bounds.origin = NSPoint(x: 0, y: clampedY)
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }

        func layoutManager(
            _ layoutManager: NSLayoutManager,
            shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<NSRect>,
            lineFragmentUsedRect: UnsafeMutablePointer<NSRect>,
            baselineOffset: UnsafeMutablePointer<CGFloat>,
            in textContainer: NSTextContainer,
            forGlyphRange glyphRange: NSRange
        ) -> Bool {
            let fontLineHeight = layoutManager.defaultLineHeight(for: font)
            let lineHeight = fontLineHeight * lineHeightMultiple
            let baselineNudge = (lineHeight - fontLineHeight) * 0.6

            var rect = lineFragmentRect.pointee
            rect.size.height = lineHeight

            var usedRect = lineFragmentUsedRect.pointee
            usedRect.size.height = max(lineHeight, usedRect.size.height)

            lineFragmentRect.pointee = rect
            lineFragmentUsedRect.pointee = usedRect
            baselineOffset.pointee = baselineOffset.pointee + baselineNudge

            return true
        }
    }
}

// MARK: - Export

enum ExportMode: String, CaseIterable {
    case manuscript = "Manuscript"
    case outline = "Outline"
}

struct ExportSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var mode: ExportMode
    @Binding var authorName: String
    var includeFilenames: Bool
    var onToggleFilenames: () -> Void
    let filename: String
    let text: String

    var body: some View {
        VStack(spacing: 16) {
            Text("Export")
                .font(.headline)

            HStack(spacing: 12) {
                ForEach(ExportMode.allCases, id: \.self) { m in
                    VStack(spacing: 6) {
                        Image(systemName: m == .manuscript ? "doc.text.fill" : "list.bullet.indent")
                            .font(.system(size: 24))
                        Text(m.rawValue)
                            .font(.system(size: 13, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(mode == m ? Color.accentColor.opacity(0.15) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(mode == m ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: 1))
                    .contentShape(Rectangle())
                    .onTapGesture { mode = m }
                }
            }

            Toggle("Include filenames", isOn: Binding(
                get: { mode == .outline ? true : includeFilenames },
                set: { _ in onToggleFilenames() }
            ))
            .font(.system(size: 13))
            .disabled(mode == .outline)

            HStack {
                Label("Author", systemImage: "person")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            TextField("Author name", text: $authorName)
                .textFieldStyle(.roundedBorder)

            Divider()

            Text(filename)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Copy to Clipboard") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    dismiss()
                }
                .keyboardShortcut("c", modifiers: .command)

                Button("Save As…") {
                    let panel = NSSavePanel()
                    panel.allowedContentTypes = [UTType(importedAs: "net.daringfireball.markdown")]
                    panel.nameFieldStringValue = filename
                    panel.begin { response in
                        if response == .OK, let url = panel.url {
                            do { try text.write(to: url, atomically: true, encoding: .utf8) }
                            catch { print("Export save error: \(error)") }
                        }
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .frame(width: 360)
        .padding(20)
        .background(Color(nsColor: .controlBackgroundColor))
    }
}

// MARK: - Main View

struct ContentView: View {
    @State private var rootURL: URL? {
        didSet {
            oldValue?.stopAccessingSecurityScopedResource()
        }
    }
    @State private var files: [FileItem] = []
    @State private var selectedFileURL: URL?
    @State private var editorText: String = ""
    @State private var showFileImporter = false

    @State private var metadata = FileMetadata.empty

    @State private var showNewFileSheet = false
    @State private var newItemName = ""
    @State private var newItemParentURL: URL?

    @State private var isAddingFile = false
    @State private var inlineFileName = ""
    @FocusState private var inlineNameFocused: Bool

    @AppStorage("editorFontName") private var editorFontName: String = "Menlo-Regular"
    @AppStorage("editorFontSize") private var editorFontSize: Double = 14
    @AppStorage("sidebarWidth") private var sidebarWidth: Double = 200
    @AppStorage("metadataWidth") private var metadataWidth: Double = 200
    @AppStorage("editorMargin") private var editorMargin: Double = 8
    @AppStorage("editorLineSpacing") private var editorLineSpacing: Double = 1.0
    @AppStorage("isDarkMode") private var isDarkMode: Bool = false
    @AppStorage("typewriterMode") private var typewriterMode: Bool = false
    @State private var columnVisibility: NavigationSplitViewVisibility = .automatic

    @State private var showExportSheet = false
    @State private var exportMode: ExportMode = .manuscript
    @AppStorage("authorName") private var authorName: String = ""
    @AppStorage("includeFilenames") private var includeFilenames: Bool = true

    private var editorNSFont: NSFont {
        NSFont(name: editorFontName, size: editorFontSize)
            ?? NSFont.monospacedSystemFont(ofSize: editorFontSize, weight: .regular)
    }

    private var appBackground: Color {
        isDarkMode ? Color.black : Color.white
    }

    private var effectiveMargin: CGFloat {
        if isFullscreen {
            return (NSApplication.shared.keyWindow?.frame.width ?? 800) / 4
        }
        return editorMargin
    }

    private var isFullscreen: Bool {
        columnVisibility == .detailOnly
    }

    private var wordCount: Int {
        let trimmed = editorText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        return trimmed.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.count
    }

    private var styledTitle: AttributedString {
        var attrTitle = AttributedString("Marktwain / ")
        attrTitle.font = .system(size: 13, weight: .bold)
        var projectName = AttributedString(rootURL?.lastPathComponent ?? "")
        projectName.font = .system(size: 13, weight: .regular)
        attrTitle.append(projectName)
        return attrTitle
    }

    private var displayFilename: String {
        guard let url = selectedFileURL else { return "" }
        return PrefixHelper.displayName(from: url.lastPathComponent)
    }

    private var exportFilename: String {
        let project = rootURL?.lastPathComponent ?? "Untitled"
        return exportMode == .manuscript ? "\(project) Manuscript.md" : "\(project) Outline.md"
    }

    private var exportText: String {
        guard let root = rootURL else { return "" }
        let sorted = files.filter { !$0.isDirectory }.filter { item in
            let raw = (try? String(contentsOf: item.url, encoding: .utf8)) ?? ""
            let parsed = FileContent.parse(raw)
            return parsed.metadata.status != "Note"
        }

        if exportMode == .outline {
            var lines: [String] = []
            lines.append("## \(root.lastPathComponent) Outline")
            if !authorName.isEmpty {
                lines.append("By \(authorName)")
            }
            lines.append("")
            lines.append("---")
            lines.append("")
            for item in sorted {
                let raw = (try? String(contentsOf: item.url, encoding: .utf8)) ?? ""
                let parsed = FileContent.parse(raw)
                let fileName = PrefixHelper.displayName(from: item.url.lastPathComponent)
                lines.append("### \(fileName)")
                if !parsed.metadata.summary.isEmpty {
                    lines.append(parsed.metadata.summary)
                }
                lines.append("")
            }
            return lines.joined(separator: "\n")
        } else {
            var lines: [String] = []
            lines.append("## \(root.lastPathComponent)")
            if !authorName.isEmpty {
                lines.append("By \(authorName)")
            }
            lines.append("")
            lines.append("---")
            lines.append("")
            for item in sorted {
                let raw = (try? String(contentsOf: item.url, encoding: .utf8)) ?? ""
                let parsed = FileContent.parse(raw)
                if includeFilenames {
                    let fileName = PrefixHelper.displayName(from: item.url.lastPathComponent)
                    lines.append("### \(fileName)")
                    lines.append("")
                }
                lines.append(parsed.body)
                lines.append("")
            }
            return lines.joined(separator: "\n")
        }
    }

    var body: some View {
        mainContent
            .preferredColorScheme(isDarkMode ? .dark : .light)
    }

    private var mainContent: some View {
        navigationSplitView
            .onAppear {
                listenForNotifications()
                if let window = NSApp.keyWindow {
                    window.titlebarAppearsTransparent = true
                    window.backgroundColor = isDarkMode ? .black : .white
                }
            }
            .onChange(of: isDarkMode) {
                if let window = NSApp.keyWindow {
                    window.backgroundColor = isDarkMode ? .black : .white
                    window.invalidateShadow()
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [UTType.folder],
                allowsMultipleSelection: false
            ) { result in handleFolderResult(result) }
            .sheet(isPresented: $showExportSheet) {
                ExportSheet(
                    mode: $exportMode,
                    authorName: $authorName,
                    includeFilenames: includeFilenames,
                    onToggleFilenames: { includeFilenames.toggle() },
                    filename: exportFilename,
                    text: exportText
                )
            }
            .sheet(isPresented: $showNewFileSheet) {
                newFileSheet
            }
            .background(
                FontChangeObserver(fontName: $editorFontName, fontSize: $editorFontSize)
            )
    }

    private var navigationSplitView: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebarContent
        } detail: {
            detailContent
        }
        .navigationTitle("")
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Text(styledTitle)
            }
        }
    }

    private var sidebarContent: some View {
        Group {
            if rootURL == nil {
                VStack(spacing: 8) {
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 32))
                        .foregroundStyle(.secondary)
                    Text("No folder open")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    Button("Open Folder…") {
                        showFileImporter = true
                    }
                    .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(appBackground)
            } else {
                VStack(spacing: 0) {
                    SortableFileList(
                        files: $files,
                        selectedFileURL: $selectedFileURL,
                        rootURL: rootURL,
                        onFileSelect: { url in loadFile(at: url) },
                        onRefresh: { refreshFileTree() },
                        onApplyLiveSort: { applySortOrder() },
                        onRequestNewFile: { parentURL in
                            newItemParentURL = parentURL
                            newItemName = ""
                            showNewFileSheet = true
                        }
                    )

                    if isAddingFile {
                        HStack(spacing: 6) {
                            Image(systemName: "doc.text")
                                .foregroundStyle(.secondary)
                                .font(.system(size: 14))

                            TextField("filename", text: $inlineFileName)
                                .font(.system(size: 13))
                                .textFieldStyle(.plain)
                                .focused($inlineNameFocused)
                                .onSubmit {
                                    commitInlineNewFile()
                                }
                                .onChange(of: inlineNameFocused) {
                                    if !inlineNameFocused { cancelInlineNewFile() }
                                }
                        }
                        .padding(.vertical, 3)
                        .padding(.horizontal, 12)
                    }

                    HStack(spacing: 16) {
                        Button {
                            startInlineNewFile()
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 14))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.primary)
                        .disabled(rootURL == nil)
                        .help("New File")

                        Spacer()

                        Button {
                            showExportSheet = true
                        } label: {
                            Image(systemName: "arrow.up.doc.fill")
                                .font(.system(size: 14))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .help("Export")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(appBackground)
                }
                .background(appBackground)
                .navigationSplitViewColumnWidth(min: 150, ideal: sidebarWidth)
                .onWidthChange { newWidth in sidebarWidth = newWidth }
            }
        }
    }

    private var detailContent: some View {
        Group {
            if selectedFileURL != nil {
                VStack(spacing: 0) {
                    if isFullscreen {
                        ZStack {
                            appBackground
                                .ignoresSafeArea()

                            SyntaxEditor(text: $editorText, font: editorNSFont,
lineHeightMultiple: editorLineSpacing, isDarkMode: isDarkMode, typewriterMode:
typewriterMode)
                                .padding(EdgeInsets(top: 4, leading: effectiveMargin, bottom: 4, trailing: effectiveMargin))
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .onChange(of: editorText) { autoSave() }
                        }
                    } else {
                        HStack(spacing: 0) {
                            SyntaxEditor(text: $editorText, font: editorNSFont,
lineHeightMultiple: editorLineSpacing, isDarkMode: isDarkMode, typewriterMode:
typewriterMode)
                                .padding(EdgeInsets(top: 4, leading: editorMargin, bottom: 4, trailing: editorMargin))
                                .frame(minWidth: 300)
                                .onChange(of: editorText) { autoSave() }
                                .onChange(of: metadata.summary) { autoSave() }
                                .onChange(of: metadata.todo) { autoSave() }
                                .onChange(of: metadata.notes) { autoSave() }
                                .onChange(of: metadata.status) {
                                    autoSave()
                                    refreshFileTree()
                                }

                            Rectangle()
                                .fill(Color(nsColor: .separatorColor))
                                .frame(width: 1)
                                .overlay(
                                    Rectangle()
                                        .fill(Color.clear)
                                        .frame(width: 8)
                                        .contentShape(Rectangle())
                                        .cursor(.resizeLeftRight)
                                        .gesture(
                                            DragGesture(minimumDistance: 1)
                                                .onChanged { value in
                                                    let newWidth = metadataWidth - value.translation.width
                                                    metadataWidth = max(150, min(500, newWidth))
                                                }
                                        )
                                )

                            VStack(spacing: 0) {
                                Rectangle()
                                    .fill(Color(nsColor: .separatorColor))
                                    .frame(height: 1)

                                MetadataPanel(
                                    metadata: $metadata,
                                    filename: displayFilename,
                                    onFilenameChange: { newName in renameCurrentFile(to: newName) }
                                )

                                Rectangle()
                                    .fill(Color(nsColor: .separatorColor))
                                    .frame(height: 1)
                            }
                            .frame(width: metadataWidth)
                        }
                    }

                    SettingsBar(
                        editorFontName: $editorFontName,
                        editorFontSize: $editorFontSize,
                        editorMargin: $editorMargin,
                        editorLineSpacing: $editorLineSpacing,
                        isDarkMode: $isDarkMode,
                        typewriterMode: $typewriterMode,
                        isFullscreen: isFullscreen,
                        wordCount: wordCount,
                        onToggleFullscreen: {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                columnVisibility = isFullscreen ? .automatic : .detailOnly
                            }
                        }
                    )
                }
                .background(appBackground)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    Text("Select a markdown file to edit")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(appBackground)
            }
        }
    }

    private var newFileSheet: some View {
        VStack(spacing: 16) {
            Text("New Markdown File")
                .font(.headline)
            TextField("filename", text: $newItemName)
                .textFieldStyle(.roundedBorder)
                .onSubmit {
                    let trimmed = newItemName.trimmingCharacters(in: .whitespaces)
                    guard !trimmed.isEmpty else { return }
                    createNewFile(named: trimmed, in: newItemParentURL)
                    showNewFileSheet = false
                }
            HStack {
                Button("Cancel") { showNewFileSheet = false }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Create") {
                    let trimmed = newItemName.trimmingCharacters(in: .whitespaces)
                    guard !trimmed.isEmpty else { return }
                    createNewFile(named: trimmed, in: newItemParentURL)
                    showNewFileSheet = false
                }
                .keyboardShortcut(.defaultAction)
                .disabled(newItemName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .frame(width: 300)
        .padding(20)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    // MARK: - Functions

    private func listenForNotifications() {
        NotificationCenter.default.addObserver(forName: Notification.Name("openFolder"), object: nil, queue: .main) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                showFileImporter = true
            }
        }

        NotificationCenter.default.addObserver(forName: Notification.Name("exportFile"), object: nil, queue: .main) { _ in
            showExportSheet = true
        }

        NotificationCenter.default.addObserver(forName: Notification.Name("fontSizeBigger"), object: nil, queue: .main) { _ in
            editorFontSize = min(72, editorFontSize + 1)
        }

        NotificationCenter.default.addObserver(forName: Notification.Name("fontSizeSmaller"), object: nil, queue: .main) { _ in
            editorFontSize = max(8, editorFontSize - 1)
        }

        NotificationCenter.default.addObserver(forName: Notification.Name("toggleFullscreen"), object: nil, queue: .main) { _ in
            withAnimation(.easeInOut(duration: 0.25)) {
                columnVisibility = isFullscreen ? .automatic : .detailOnly
            }
        }

        NotificationCenter.default.addObserver(forName: Notification.Name("newFile"), object: nil, queue: .main) { _ in
            startInlineNewFile()
        }

        NotificationCenter.default.addObserver(forName: Notification.Name("toggleDarkMode"), object: nil, queue: .main) { _ in
            isDarkMode.toggle()
        }
        
        NotificationCenter.default.addObserver(forName:
Notification.Name("toggleTypewriter"), object: nil, queue: .main) { _ in
            typewriterMode.toggle()
        }

        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { notification in
            if let window = notification.object as? NSWindow {
                window.titlebarAppearsTransparent = true
                window.backgroundColor = isDarkMode ? .black : .white
                window.isOpaque = true
                window.invalidateShadow()
            }
        }
    }

    private func handleFolderResult(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            if let folderURL = urls.first {
                guard folderURL.startAccessingSecurityScopedResource() else {
                    print("Failed to start accessing security-scoped resource")
                    return
                }
                rootURL = folderURL
                files = loadContents(of: folderURL)

                if let firstFile = files.first(where: { !$0.isDirectory }) {
                    loadFile(at: firstFile.url)
                } else {
                    createNewFile(named: "Chapter 1", in: folderURL)
                }
            }
        case .failure(let error):
            print("Import error: \(error)")
        }
    }

    private func refreshFileTree() {
        guard let root = rootURL else { return }
        files = loadContents(of: root)
    }

    private func loadContents(of url: URL) -> [FileItem] {
        let fm = FileManager.default
        var items: [FileItem] = []

        guard let filenames = try? fm.contentsOfDirectory(atPath: url.path) else { return [] }

        for filename in filenames {
            guard filename.hasSuffix(".md") else { continue }

            let itemURL = url.appending(path: filename, directoryHint: .notDirectory)
            let isDir = (try? itemURL.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
            if isDir { continue }

            let (prefix, _) = PrefixHelper.parsePrefix(from: filename)
            let displayName = PrefixHelper.displayName(from: filename)

            let raw = (try? String(contentsOf: itemURL, encoding: .utf8)) ?? ""
            let parsed = FileContent.parse(raw)

            items.append(FileItem(
                url: itemURL, name: displayName, sortPrefix: prefix, isDirectory: false, status: parsed.metadata.status
            ))
        }

        items.sort { a, b in
            if a.sortPrefix.isEmpty != b.sortPrefix.isEmpty { return !a.sortPrefix.isEmpty }
            if !a.sortPrefix.isEmpty && !b.sortPrefix.isEmpty && a.sortPrefix != b.sortPrefix { return a.sortPrefix < b.sortPrefix }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
        return items
    }

    private func loadFile(at url: URL) {
        guard url.pathExtension == "md" else { return }
        selectedFileURL = url
        let rawText = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let parsed = FileContent.parse(rawText)
        metadata = parsed.metadata
        editorText = parsed.body

        if !rawText.hasPrefix("+++") {
            let content = FileContent(metadata: metadata, body: editorText)
            do { try content.fullText.write(to: url, atomically: true, encoding: .utf8) }
            catch { print("Front matter injection error: \(error)") }
        }
    }

    private func autoSave() {
        guard let url = selectedFileURL else { return }
        let content = FileContent(metadata: metadata, body: editorText)
        do { try content.fullText.write(to: url, atomically: true, encoding: .utf8) }
        catch { print("Auto-save error: \(error)") }
    }

    private func startInlineNewFile() {
        guard rootURL != nil else { return }
        isAddingFile = true
        inlineFileName = ""
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            inlineNameFocused = true
        }
    }

    private func commitInlineNewFile() {
        let trimmed = inlineFileName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, let folder = rootURL else {
            cancelInlineNewFile()
            return
        }
        createNewFile(named: trimmed, in: folder)
        isAddingFile = false
        inlineFileName = ""
    }

    private func cancelInlineNewFile() {
        isAddingFile = false
        inlineFileName = ""
    }

    private func createNewFile(named name: String, in folder: URL?) {
        guard let folder = folder else { return }
        let safeName = name.hasSuffix(".md") ? name : "\(name).md"
        let nextIndex = loadContents(of: folder).count
        let prefixedName = PrefixHelper.buildFilename(index: nextIndex, baseName: safeName)
        let fileURL = folder.appendingPathComponent(prefixedName)
        guard !FileManager.default.fileExists(atPath: fileURL.path) else { return }

        let titleName = safeName.dropLast(3)
        let newMeta = FileMetadata(summary: "", todo: "", notes: "", status: "To Do")
        let content = FileContent(metadata: newMeta, body: "# \(titleName)")
        do {
            try content.fullText.write(to: fileURL, atomically: true, encoding: .utf8)
            refreshFileTree()
            selectedFileURL = fileURL
            metadata = newMeta
            editorText = "# \(titleName)"
        } catch { print("Create file error: \(error)") }
    }

    private func renameCurrentFile(to newName: String) {
        guard let currentURL = selectedFileURL,
              let folder = rootURL else { return }

        let trimmed = newName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        let oldFilename = currentURL.lastPathComponent
        let (_, _) = PrefixHelper.parsePrefix(from: oldFilename)

        let newCleanWithExt = trimmed.hasSuffix(".md") ? trimmed : "\(trimmed).md"
        let currentPrefix = PrefixHelper.parsePrefix(from: oldFilename).prefix
        let newFilename = currentPrefix.isEmpty
            ? newCleanWithExt
            : "\(currentPrefix) \(newCleanWithExt)"

        guard newFilename != oldFilename else { return }

        let newURL = folder.appendingPathComponent(newFilename)
        do {
            try FileManager.default.moveItem(at: currentURL, to: newURL)
            selectedFileURL = newURL
            refreshFileTree()
        } catch {
            print("Rename error: \(oldFilename) → \(newFilename): \(error)")
        }
    }

    private func applySortOrder() {
        guard let folder = rootURL else { return }
        let fm = FileManager.default

        var fileItems: [FileItem] = []
        for item in files {
            if !item.isDirectory { fileItems.append(item) }
        }

        var oldCleanNameForSelected: String?
        if let currentURL = selectedFileURL {
            oldCleanNameForSelected = PrefixHelper.parsePrefix(from: currentURL.lastPathComponent).cleanName
        }

        for (index, item) in fileItems.enumerated() {
            let newPrefix = PrefixHelper.formatPrefix(index)
            let oldName = item.url.lastPathComponent
            let (_, cleanName) = PrefixHelper.parsePrefix(from: oldName)
            let newName = "\(newPrefix) \(cleanName)"

            if oldName != newName {
                let newURL = folder.appendingPathComponent(newName)
                do {
                    try fm.moveItem(at: item.url, to: newURL)
                    if oldCleanNameForSelected == cleanName {
                        selectedFileURL = newURL
                    }
                } catch {
                    print("Rename error: \(oldName) → \(newName): \(error)")
                }
            }
        }

        refreshFileTree()
    }
}

// MARK: - Settings Bar

struct SettingsBar: View {
    @Binding var editorFontName: String
    @Binding var editorFontSize: Double
    @Binding var editorMargin: Double
    @Binding var editorLineSpacing: Double
    @Binding var isDarkMode: Bool
    @Binding var typewriterMode: Bool
    let isFullscreen: Bool
    let wordCount: Int
    let onToggleFullscreen: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Button {
                let currentFont = NSFont(name: editorFontName, size: editorFontSize)
                    ?? NSFont.monospacedSystemFont(ofSize: editorFontSize, weight: .regular)
                NSFontManager.shared.setSelectedFont(currentFont, isMultiple: false)
                NSFontManager.shared.orderFrontFontPanel(nil)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "textformat")
                        .font(.system(size: 11))
                    Text(friendlyFontName)
                        .font(.system(size: 11))
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.primary)

            Divider()
                .frame(height: 12)

            HStack(spacing: 6) {
                Image(systemName: "textformat.size")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)

                Stepper("", value: $editorFontSize, in: 8...72, step: 1)
                    .labelsHidden()

                Text("\(Int(editorFontSize))pt")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(width: 36)
            }

            Divider()
                .frame(height: 12)

            HStack(spacing: 6) {
                Image(systemName: "arrow.left.and.right.square")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)

                Stepper("", value: $editorMargin, in: 0...120, step: 4)
                    .labelsHidden()

                Text("\(Int(editorMargin))px")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(width: 36)
            }

            Divider()
                .frame(height: 12)

            HStack(spacing: 6) {
                Image(systemName: "arrow.up.and.down")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)

                Stepper("", value: $editorLineSpacing, in: 0.8...2.0, step: 0.1)
                    .labelsHidden()

                Text(String(format: "%.1fx", editorLineSpacing))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .frame(width: 36)
            }

            Spacer()

            Text("\(wordCount) words")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Button {
                isDarkMode.toggle()
            } label: {
                Image(systemName: isDarkMode ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: 12))
            }
            .buttonStyle(.plain)
            .foregroundStyle(isDarkMode ? Color.accentColor : Color.secondary)
            .help(isDarkMode ? "Switch to Light Mode" : "Switch to Dark Mode")
            
            Button {
                typewriterMode.toggle()
            } label: {
                Image(systemName: "paragraph")
                    .font(.system(size: 12))
            }
            .buttonStyle(.plain)
            .foregroundStyle(typewriterMode ? Color.accentColor : Color.secondary)
            .help("Typewriter Mode")

            Button {
                onToggleFullscreen()
            } label: {
                Image(systemName: isFullscreen ? "rectangle.compress.vertical" : "rectangle.expand.vertical")
                    .font(.system(size: 12))
            }
            .buttonStyle(.plain)
            .foregroundStyle(isFullscreen ? Color.accentColor : Color.secondary)
            .help(isFullscreen ? "Exit Fullscreen" : "Enter Fullscreen")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(isDarkMode ? Color.black : Color.white)
    }

    private var friendlyFontName: String {
        let components = editorFontName.components(separatedBy: "-")
        return components.first ?? editorFontName
    }
}

// MARK: - Sortable File List

struct SortableFileList: View {
    @Binding var files: [FileItem]
    @Binding var selectedFileURL: URL?
    let rootURL: URL?
    let onFileSelect: (URL) -> Void
    let onRefresh: () -> Void
    let onApplyLiveSort: () -> Void
    let onRequestNewFile: (URL) -> Void

    var body: some View {
        List(selection: $selectedFileURL) {
            ForEach(files) { item in
                SortableRow(
                    item: item,
                    selectedFileURL: $selectedFileURL,
                    onRefresh: onRefresh
                )
            }
            .onMove { from, to in
                files.move(fromOffsets: from, toOffset: to)
                onApplyLiveSort()
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background(Color(nsColor: .controlBackgroundColor))
        .onChange(of: selectedFileURL) {
            if let url = selectedFileURL {
                onFileSelect(url)
            }
        }
    }
}

// MARK: - Sortable Row

struct SortableRow: View {
    let item: FileItem
    @Binding var selectedFileURL: URL?
    let onRefresh: () -> Void

    private var iconColor: Color {
        switch item.status {
        case "To Do": return .black
        case "Rough": return .red
        case "Edited": return .blue
        case "Final": return .green
        case "Note": return .yellow
        default: return .secondary
        }
    }

    private var iconName: String {
        item.status == "Note" ? "text.bubble.fill" : "doc.text.fill"
    }

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: iconName)
                .foregroundStyle(iconColor)
                .font(.system(size: 14))

            Text(item.name)
                .font(.system(size: 13))
                .lineLimit(1)

            Spacer()

            Image(systemName: "line.3.horizontal")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.quaternary)
                .frame(width: 20)
        }
        .padding(.vertical, 3)
        .tag(item.url)
        .contextMenu {
            Button("Move to Trash", role: .destructive) { moveToTrash(item.url) }
        }
    }

    private func moveToTrash(_ url: URL) {
        do {
            var resultingURL: NSURL?
            try FileManager.default.trashItem(at: url, resultingItemURL: &resultingURL)
            if selectedFileURL == url { selectedFileURL = nil }
            onRefresh()
        } catch { print("Trash error: \(error)") }
    }
}

// MARK: - Metadata Panel

struct MetadataPanel: View {
    @Binding var metadata: FileMetadata
    let filename: String
    let onFilenameChange: (String) -> Void

    @State private var editingName: String = ""
    @State private var isEditingName: Bool = false
    @FocusState private var nameFieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isEditingName {
                TextField("Filename", text: $editingName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16, weight: .semibold))
                    .focused($nameFieldFocused)
                    .onSubmit { commitFilenameEdit() }
                    .onChange(of: nameFieldFocused) {
                        if !nameFieldFocused { commitFilenameEdit() }
                    }
            } else {
                Text(filename)
                    .font(.system(size: 16, weight: .semibold))
                    .lineLimit(1)
                    .onTapGesture {
                        editingName = filename
                        isEditingName = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                            nameFieldFocused = true
                        }
                    }
            }

            VStack(alignment: .leading, spacing: 4) {
                Label("Status", systemImage: "flag")
                    .font(.caption).foregroundStyle(.secondary)
                Picker("", selection: $metadata.status) {
                    Text("To Do").tag("To Do")
                    Text("Note").tag("Note")
                    Text("Rough").tag("Rough")
                    Text("Edited").tag("Edited")
                    Text("Final").tag("Final")
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity)
            }

            VStack(alignment: .leading, spacing: 4) {
                Label("Summary", systemImage: "text.alignleft")
                    .font(.caption).foregroundStyle(.secondary)
                TextEditor(text: $metadata.summary)
                    .font(.system(size: 13))
                    .frame(minHeight: 60, maxHeight: 100)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor), lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 4) {
                Label("To Do", systemImage: "checklist")
                    .font(.caption).foregroundStyle(.secondary)
                TodoListView(todo: $metadata.todo)
                    .frame(minHeight: 80, maxHeight: 140, alignment: .topLeading)
                    .padding(6)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor), lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 4) {
                Label("Notes", systemImage: "note.text")
                    .font(.caption).foregroundStyle(.secondary)
                TextEditor(text: $metadata.notes)
                    .font(.system(size: 13))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(RoundedRectangle(cornerRadius:
6).stroke(Color(nsColor: .separatorColor), lineWidth: 1))
            }

        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
        .onChange(of: filename) {
            isEditingName = false
            editingName = filename
        }
    }

    private func commitFilenameEdit() {
        let trimmed = editingName.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty && trimmed != filename {
            onFilenameChange(trimmed)
        }
        isEditingName = false
    }
}
