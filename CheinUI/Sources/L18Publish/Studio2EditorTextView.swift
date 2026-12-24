#if canImport(UIKit)
import CheinDesign
import CheinRoute
import SwiftUI
import UIKit

// studio2-editor · the text between blocks. A UITextView (TextKit 2) so selection, dictation, autocorrect,
// Chinese input with marked text and the system edit menu all behave as in Notes. The model is the source of
// truth for structure and styles; typing flows back into it after each change that has no marked text.

extension NSAttributedString.Key {
    /// Bit set of a run's marks (see `Studio2EditorAttributed.Mark`).
    static let studio2EditorMarks = NSAttributedString.Key("studio2Editor.marks")
}

/// A place chip: the black capsule inside a sentence. Tapping it opens studio2-place.
final class Studio2EditorChip: NSTextAttachment {
    var name = ""
}

enum Studio2EditorAttributed {
    struct Mark: OptionSet {
        let rawValue: Int
        static let bold = Mark(rawValue: 1)
        static let italic = Mark(rawValue: 2)
        static let underline = Mark(rawValue: 4)
        static let strikethrough = Mark(rawValue: 8)

        init(rawValue: Int) { self.rawValue = rawValue }

        init(_ run: Studio2Run) {
            var mark: Mark = []
            if run.bold { mark.insert(.bold) }
            if run.italic { mark.insert(.italic) }
            if run.underline { mark.insert(.underline) }
            if run.strikethrough { mark.insert(.strikethrough) }
            self = mark
        }
    }

    static func baseFont(_ style: Studio2Paragraph.Style, traits: UITraitCollection) -> UIFont {
        switch style {
        case .heading:
            return withTraits(UIFont.preferredFont(forTextStyle: .title1, compatibleWith: traits), .traitBold)
        case .subheading:
            return withTraits(UIFont.preferredFont(forTextStyle: .title3, compatibleWith: traits), .traitBold)
        case .body, .narration:
            return UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits)
        case .letter:
            let body = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits)
            guard let serif = body.fontDescriptor.withDesign(.serif) else { return body }
            return UIFont(descriptor: serif, size: 0)
        }
    }

    static func withTraits(_ font: UIFont, _ extra: UIFontDescriptor.SymbolicTraits) -> UIFont {
        let traits = font.fontDescriptor.symbolicTraits.union(extra)
        guard let descriptor = font.fontDescriptor.withSymbolicTraits(traits) else { return font }
        return UIFont(descriptor: descriptor, size: 0)
    }

    static func paragraphStyle(_ style: Studio2Paragraph.Style) -> NSParagraphStyle {
        let paragraph = NSMutableParagraphStyle()
        paragraph.paragraphSpacing = UIFontMetrics.default.scaledValue(for: 11)
        paragraph.lineHeightMultiple = 1.18
        switch style {
        case .narration, .letter:
            let indent = UIFontMetrics.default.scaledValue(for: 14)
            paragraph.firstLineHeadIndent = indent
            paragraph.headIndent = indent
        case .heading, .subheading:
            paragraph.lineHeightMultiple = 1.05
        case .body:
            break
        }
        return paragraph
    }

    /// Attributes for text in `style` with `mark`.
    static func attributes(_ style: Studio2Paragraph.Style, mark: Mark, traits: UITraitCollection) -> [NSAttributedString.Key: Any] {
        var font = baseFont(style, traits: traits)
        if mark.contains(.bold) { font = withTraits(font, .traitBold) }
        if mark.contains(.italic) { font = withTraits(font, .traitItalic) }
        var attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: style == .narration ? UIColor.secondaryLabel : UIColor.label,
            .paragraphStyle: paragraphStyle(style),
            .studio2EditorMarks: mark.rawValue,
        ]
        // Chinese faces have no italic: slant the glyphs instead.
        if mark.contains(.italic), !font.fontDescriptor.symbolicTraits.contains(.traitItalic) { attributes[.obliqueness] = 0.18 }
        if mark.contains(.underline) { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        if mark.contains(.strikethrough) { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        return attributes
    }

    static func chip(_ name: String, style: Studio2Paragraph.Style, traits: UITraitCollection, lang: CheinLang) -> NSAttributedString {
        let attachment = Studio2EditorChip()
        attachment.name = name
        let font = withTraits(UIFont.preferredFont(forTextStyle: .subheadline, compatibleWith: traits), .traitBold)
        let image = chipImage(name, font: font, traits: traits)
        attachment.image = image
        attachment.bounds = CGRect(x: 0, y: (font.capHeight - image.size.height) / 2, width: image.size.width, height: image.size.height)
        attachment.accessibilityLabel = (lang == .en ? "Place: " : "地点：") + name
        let text = NSMutableAttributedString(attributedString: NSAttributedString(attachment: attachment))
        text.addAttributes(attributes(style, mark: [], traits: traits), range: NSRange(location: 0, length: text.length))
        return text
    }

    /// The black capsule with a pin and the name, drawn at the current text size.
    static func chipImage(_ name: String, font: UIFont, traits: UITraitCollection) -> UIImage {
        let ink = UIColor.label.resolvedColor(with: traits)
        let paper = UIColor.systemBackground.resolvedColor(with: traits)
        let pin = UIImage(systemName: "mappin.and.ellipse", withConfiguration: UIImage.SymbolConfiguration(font: font, scale: .small))?
            .withTintColor(paper, renderingMode: .alwaysOriginal)
        let label = NSAttributedString(string: name, attributes: [.font: font, .foregroundColor: paper])
        let textSize = label.size()
        let pinSize = pin?.size ?? .zero
        let height = ceil(max(textSize.height, pinSize.height) + font.pointSize * 0.3)
        let gap = font.pointSize * 0.25
        let width = ceil(font.pointSize * 0.55 + pinSize.width + gap + textSize.width + font.pointSize * 0.7)
        let format = UIGraphicsImageRendererFormat(for: traits)
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { _ in
            ink.setFill()
            UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: width, height: height), cornerRadius: height / 2).fill()
            var x = font.pointSize * 0.55
            pin?.draw(at: CGPoint(x: x, y: (height - pinSize.height) / 2))
            x += pinSize.width + gap
            label.draw(at: CGPoint(x: x, y: (height - textSize.height) / 2))
        }
    }

    static func render(_ paragraphs: [Studio2Paragraph], traits: UITraitCollection, lang: CheinLang) -> NSAttributedString {
        let out = NSMutableAttributedString()
        for (index, paragraph) in paragraphs.enumerated() {
            for run in paragraph.runs {
                if run.isPlace {
                    out.append(chip(run.text, style: paragraph.style, traits: traits, lang: lang))
                } else {
                    out.append(NSAttributedString(string: run.text, attributes: attributes(paragraph.style, mark: Mark(run), traits: traits)))
                }
            }
            if index < paragraphs.count - 1 {
                out.append(NSAttributedString(string: "\n", attributes: attributes(paragraph.style, mark: [], traits: traits)))
            }
        }
        return out
    }

    /// Re-applies fonts and paragraph styles in place (characters, selection and the system undo stay).
    static func restyle(_ storage: NSTextStorage, styles: [Studio2Paragraph.Style], traits: UITraitCollection) {
        let text = storage.string as NSString
        storage.beginEditing()
        var start = 0
        var index = 0
        while start <= text.length {
            let newline = text.range(of: "\n", options: [], range: NSRange(location: start, length: text.length - start))
            let end = newline.location == NSNotFound ? text.length : newline.location + 1
            let style = index < styles.count ? styles[index] : .body
            let range = NSRange(location: start, length: end - start)
            if range.length > 0 {
                storage.enumerateAttribute(.studio2EditorMarks, in: range) { value, sub, _ in
                    let mark = Mark(rawValue: (value as? Int) ?? 0)
                    var attributes = Self.attributes(style, mark: mark, traits: traits)
                    if storage.attribute(.attachment, at: sub.location, effectiveRange: nil) != nil {
                        attributes[.font] = nil
                    }
                    storage.removeAttribute(.obliqueness, range: sub)
                    storage.removeAttribute(.underlineStyle, range: sub)
                    storage.removeAttribute(.strikethroughStyle, range: sub)
                    storage.addAttributes(attributes, range: sub)
                }
            }
            if newline.location == NSNotFound { break }
            start = end
            index += 1
        }
        storage.endEditing()
    }

    /// The text view's paragraphs. `styles` is the per-paragraph style list the coordinator keeps in step with edits.
    static func parse(_ text: NSAttributedString, styles: [Studio2Paragraph.Style]) -> [Studio2Paragraph] {
        let string = text.string as NSString
        var paragraphs: [Studio2Paragraph] = []
        var start = 0
        while true {
            let newline = string.range(of: "\n", options: [], range: NSRange(location: start, length: string.length - start))
            let end = newline.location == NSNotFound ? string.length : newline.location
            var runs: [Studio2Run] = []
            if end > start {
                text.enumerateAttributes(in: NSRange(location: start, length: end - start)) { attributes, range, _ in
                    if let chip = attributes[.attachment] as? Studio2EditorChip {
                        for _ in 0..<range.length {
                            var run = Studio2Run(chip.name)
                            run.isPlace = true
                            runs.append(run)
                        }
                        return
                    }
                    let mark = Mark(rawValue: (attributes[.studio2EditorMarks] as? Int) ?? 0)
                    var run = Studio2Run(string.substring(with: range).replacingOccurrences(of: "\u{FFFC}", with: ""))
                    run.bold = mark.contains(.bold)
                    run.italic = mark.contains(.italic)
                    run.underline = mark.contains(.underline)
                    run.strikethrough = mark.contains(.strikethrough)
                    runs.append(run)
                }
            }
            let style = paragraphs.count < styles.count ? styles[paragraphs.count] : .body
            paragraphs.append(Studio2Paragraph(style: style, runs: Studio2EditorRuns.normalize(runs)))
            if newline.location == NSNotFound { break }
            start = end + 1
        }
        return paragraphs
    }
}

/// Arrow keys, Return and Esc drive the slash menu from a hardware keyboard.
final class Studio2EditorUITextView: UITextView {
    var menuOpen = false
    var onMenuKey: ((String) -> Void)?

    override var keyCommands: [UIKeyCommand]? {
        guard menuOpen else { return super.keyCommands }
        let keys: [UIKeyCommand] = [UIKeyCommand.inputUpArrow, UIKeyCommand.inputDownArrow, UIKeyCommand.inputEscape].map { input in
            let command = UIKeyCommand(input: input, modifierFlags: [], action: #selector(menuKey(_:)))
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
        return (super.keyCommands ?? []) + keys
    }

    @objc private func menuKey(_ command: UIKeyCommand) {
        onMenuKey?(command.input ?? "")
    }
}

/// One run of paragraphs between blocks.
struct Studio2EditorTextView: UIViewRepresentable {
    @ObservedObject var store: Studio2EditorStore
    /// The segment's block range in the chapter when this view was built.
    var range: Range<Int>
    var paragraphs: [Studio2Paragraph]
    var revision: Int
    var lang: CheinLang
    var onCaretRect: (CGRect) -> Void
    var onPlace: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> Studio2EditorUITextView {
        let view = Studio2EditorUITextView(usingTextLayoutManager: true)
        view.delegate = context.coordinator
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.allowsEditingTextAttributes = false
        view.autocorrectionType = .default
        view.smartInsertDeleteType = .default
        view.tintColor = .label
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.accessibilityLabel = lang == .en ? "Story text" : "正文"
        view.onMenuKey = { [weak coordinator = context.coordinator] key in coordinator?.menuKey(key) }
        context.coordinator.apply(paragraphs, to: view, keepSelection: false)
        return view
    }

    func updateUIView(_ view: Studio2EditorUITextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        let menuHere = store.slash?.segment == range.lowerBound
        view.menuOpen = menuHere
        // Never restyle or replace text while the input method has marked text.
        if view.markedTextRange == nil, paragraphs != coordinator.rendered || revision != coordinator.revision {
            coordinator.revision = revision
            coordinator.apply(paragraphs, to: view, keepSelection: true)
        }
        coordinator.syncFormatPanel(view)
        if menuHere, let item = store.pendingSlashCommit {
            let store = store
            Task { @MainActor in
                guard store.pendingSlashCommit == item else { return }
                store.pendingSlashCommit = nil
                coordinator.commit(item, in: view)
            }
        }
        if let focus = store.textFocus, range.contains(focus.block) {
            Task { @MainActor in
                coordinator.take(focus, in: view)
            }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Studio2EditorUITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? uiView.bounds.width
        guard width > 0, width.isFinite else { return nil }
        let size = uiView.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: ceil(size.height))
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: Studio2EditorTextView
        var rendered: [Studio2Paragraph] = []
        var styles: [Studio2Paragraph.Style] = []
        var revision = -1
        /// True while the model is being written into the view: its selection callbacks are not edits.
        private var applying = false
        private var panelHost: UIHostingController<AnyView>?
        private var panelView: UIInputView?

        init(_ parent: Studio2EditorTextView) {
            self.parent = parent
        }

        var store: Studio2EditorStore { parent.store }

        func apply(_ paragraphs: [Studio2Paragraph], to view: UITextView, keepSelection: Bool) {
            let selected = view.selectedRange
            applying = true
            defer { applying = false }
            rendered = paragraphs
            styles = paragraphs.map(\.style)
            view.attributedText = Studio2EditorAttributed.render(paragraphs, traits: view.traitCollection, lang: parent.lang)
            view.typingAttributes = Studio2EditorAttributed.attributes(paragraphs.last?.style ?? .body, mark: [], traits: view.traitCollection)
            if keepSelection, view.isFirstResponder {
                let length = (view.text as NSString).length
                view.selectedRange = NSRange(location: min(selected.location, length), length: min(selected.length, max(0, length - selected.location)))
            }
            view.accessibilityCustomActions = chipActions(paragraphs)
            view.invalidateIntrinsicContentSize()
        }

        /// VoiceOver path to each chip (the tap is a gesture inside the text).
        private func chipActions(_ paragraphs: [Studio2Paragraph]) -> [UIAccessibilityCustomAction] {
            let names = paragraphs.flatMap { $0.runs.filter(\.isPlace).map(\.text) }
            return Array(Set(names)).sorted().map { name in
                UIAccessibilityCustomAction(name: (parent.lang == .en ? "Open place " : "打开地点 ") + name) { [weak self] _ in
                    self?.parent.onPlace(name)
                    return true
                }
            }
        }

        func take(_ focus: Studio2EditorCaret, in view: UITextView) {
            guard store.textFocus == focus else { return }
            store.textFocus = nil
            let select = store.textFocusLength
            store.textFocusLength = 0
            let paragraph = focus.block - parent.range.lowerBound
            let location = Studio2EditorDocument.location(rendered, paragraph: paragraph, offset: focus.offset)
            if !view.isFirstResponder { view.becomeFirstResponder() }
            let total = (view.text as NSString).length
            let start = min(location, total)
            view.selectedRange = NSRange(location: start, length: min(select, total - start))
            reveal(view)
        }

        // MARK: editing

        func textViewDidBeginEditing(_ textView: UITextView) {
            store.editing = true
            report(textView)
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            store.editing = false
            if store.slash?.segment == parent.range.lowerBound { store.slash = nil }
        }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            let marked = textView.markedTextRange != nil
            if !marked, text == "\n", store.slash?.segment == parent.range.lowerBound, let choice = store.slashChoice {
                commit(choice, in: textView)
                return false
            }
            if !marked, text.isEmpty, range.location == 0, range.length == 0 {
                store.backspace(atSegmentStart: parent.range.lowerBound)
                return false
            }
            // Keep the per-paragraph styles in step with the newlines this edit removes and adds.
            let string = textView.text as NSString
            let start = Studio2EditorDocument.locate(rendered, location: range.location).paragraph
            let removed = range.length > 0 ? string.substring(with: range).filter { $0 == "\n" }.count : 0
            let added = text.filter { $0 == "\n" }.count
            if removed > 0 || added > 0, styles.indices.contains(start) {
                let current = styles[start]
                let next: Studio2Paragraph.Style = (current == .heading || current == .subheading) ? .body : current
                styles.removeSubrange((start + 1)..<min(styles.count, start + 1 + removed))
                styles.insert(contentsOf: Array(repeating: next, count: added), at: start + 1)
                if added > 0, !marked {
                    // The new line starts in its own style, not the heading's.
                    textView.typingAttributes = Studio2EditorAttributed.attributes(next, mark: [], traits: textView.traitCollection)
                }
            }
            return true
        }

        func textViewDidChange(_ textView: UITextView) {
            // Marked text (pinyin being composed) is not text yet: no sync, no restyle, no slash filtering.
            guard !applying, textView.markedTextRange == nil else { return }
            Studio2EditorAttributed.restyle(textView.textStorage, styles: styles, traits: textView.traitCollection)
            let paragraphs = Studio2EditorAttributed.parse(textView.attributedText, styles: styles)
            rendered = paragraphs
            styles = paragraphs.map(\.style)
            store.replaceText(parent.range, with: paragraphs)
            report(textView)
            updateSlash(textView)
            reveal(textView)
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !applying, textView.markedTextRange == nil, textView.isFirstResponder else { return }
            report(textView)
            if store.slash?.segment == parent.range.lowerBound, store.slash?.fromButton != true { updateSlash(textView) }
            reveal(textView)
        }

        @available(iOS 17.0, *)
        func textView(_ textView: UITextView, primaryActionFor textItem: UITextItem, defaultAction: UIAction) -> UIAction? {
            if case .textAttachment(let attachment) = textItem.content, let chip = attachment as? Studio2EditorChip {
                let name = chip.name
                return UIAction(title: parent.lang == .en ? "Open place" : "打开地点", image: UIImage(systemName: "mappin.and.ellipse")) { [weak self] _ in
                    self?.parent.onPlace(name)
                }
            }
            return defaultAction
        }

        /// Selection → the store's carets (block index + display offset) and the caret rect for the menu.
        private func report(_ textView: UITextView) {
            let selected = textView.selectedRange
            let a = Studio2EditorDocument.locate(rendered, location: selected.location)
            let b = Studio2EditorDocument.locate(rendered, location: selected.location + selected.length)
            let base = parent.range.lowerBound
            store.selection = Studio2EditorStore.Selection(
                start: Studio2EditorCaret(block: base + a.paragraph, offset: a.offset),
                end: Studio2EditorCaret(block: base + b.paragraph, offset: b.offset)
            )
            if let end = textView.selectedTextRange?.end {
                parent.onCaretRect(textView.caretRect(for: end))
            }
        }

        private func textBeforeCaret(_ textView: UITextView) -> String? {
            let selected = textView.selectedRange
            guard selected.length == 0 else { return nil }
            let string = textView.text as NSString
            let head = string.substring(to: min(selected.location, string.length))
            let lineStart = (head as NSString).range(of: "\n", options: .backwards)
            return lineStart.location == NSNotFound ? head : (head as NSString).substring(from: lineStart.location + 1)
        }

        private func updateSlash(_ textView: UITextView) {
            let query = textBeforeCaret(textView).flatMap(Studio2EditorSlash.query(beforeCaret:))
            store.updateSlash(segment: parent.range.lowerBound, query: query)
        }

        /// Return in the menu: remove `/query`, then insert the item at that spot.
        func commit(_ choice: Studio2EditorInsert, in textView: UITextView) {
            if store.slash?.fromButton != true, let before = textBeforeCaret(textView),
               let length = Studio2EditorSlash.typedLength(beforeCaret: before) {
                let caret = textView.selectedRange.location
                let range = NSRange(location: caret - length, length: length)
                textView.textStorage.replaceCharacters(in: range, with: "")
                textView.selectedRange = NSRange(location: range.location, length: 0)
                let paragraphs = Studio2EditorAttributed.parse(textView.attributedText, styles: styles)
                rendered = paragraphs
                store.replaceText(parent.range, with: paragraphs)
                report(textView)
            }
            store.insert(choice)
        }

        func menuKey(_ key: String) {
            switch key {
            case UIKeyCommand.inputUpArrow: store.moveSlashSelection(-1)
            case UIKeyCommand.inputDownArrow: store.moveSlashSelection(1)
            case UIKeyCommand.inputEscape: store.slash = nil
            default: break
            }
        }

        /// Keeps the caret line in view, above the floating toolbar.
        func reveal(_ textView: UITextView) {
            guard let end = textView.selectedTextRange?.end else { return }
            var view: UIView? = textView.superview
            while let current = view, !(current is UIScrollView) { view = current.superview }
            guard let scroll = view as? UIScrollView else { return }
            let caret = textView.convert(textView.caretRect(for: end), to: scroll)
            let room = UIFontMetrics.default.scaledValue(for: 72)
            scroll.scrollRectToVisible(CGRect(x: caret.minX, y: caret.minY - 24, width: max(1, caret.width), height: caret.height + 24 + room),
                                       animated: !UIAccessibility.isReduceMotionEnabled)
        }

        // MARK: format panel (replaces the keyboard)

        func syncFormatPanel(_ view: UITextView) {
            let want = store.formatting && view.isFirstResponder
            guard want != (view.inputView != nil) else { return }
            view.inputView = want ? panel() : nil
            view.reloadInputViews()
        }

        private func panel() -> UIView {
            if let panelView { return panelView }
            let host = UIHostingController(rootView: AnyView(
                Studio2EditorFormatPanel()
                    .environmentObject(store)
                    .environment(\.cheinLang, parent.lang)
                    // Its own hosting root: the author palette does not reach it from the page.
                    .environment(\.cheinPalette, .merchant)
            ))
            host.sizingOptions = .intrinsicContentSize
            host.view.backgroundColor = .clear
            host.view.translatesAutoresizingMaskIntoConstraints = false
            let input = UIInputView(frame: CGRect(x: 0, y: 0, width: 0, height: 280), inputViewStyle: .keyboard)
            input.allowsSelfSizing = true
            input.addSubview(host.view)
            NSLayoutConstraint.activate([
                host.view.leadingAnchor.constraint(equalTo: input.leadingAnchor),
                host.view.trailingAnchor.constraint(equalTo: input.trailingAnchor),
                host.view.topAnchor.constraint(equalTo: input.topAnchor),
                host.view.bottomAnchor.constraint(equalTo: input.safeAreaLayoutGuide.bottomAnchor),
            ])
            panelHost = host
            panelView = input
            return input
        }
    }
}
#endif
