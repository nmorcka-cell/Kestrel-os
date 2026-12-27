//
//  KCodeEditor.swift
//  Kestrel OS
//
//  The text view in Codepad: line numbers, colors, matching indents and the
//  system's own find and replace.
//
import SwiftUI
import UIKit

@available(iOS 26.0, *)
@MainActor
final class KCodeTextView: UITextView, UITextViewDelegate, NSTextStorageDelegate {
    var onChange: ((String) -> Void)?
    var onCursor: ((Int, Int) -> Void)?
    private var colorer = KCodeColorer(.plain)
    private let numbers = KLineNumbers()
    private var recolor: DispatchWorkItem?
    var fontSize: CGFloat = 15 { didSet { if fontSize != oldValue { applyFont() } } }
    var wraps = true { didSet { if wraps != oldValue { applyWrap() } } }

    init() {
        // TextKit 1, because the line numbers read its layout.
        let storage = NSTextStorage(), layout = NSLayoutManager(), box = NSTextContainer(size: CGSize(width: 100, height: CGFloat.greatestFiniteMagnitude))
        layout.allowsNonContiguousLayout = true
        storage.addLayoutManager(layout)
        layout.addTextContainer(box)
        super.init(frame: .zero, textContainer: box)
        delegate = self
        backgroundColor = .clear
        autocorrectionType = .no
        autocapitalizationType = .none
        spellCheckingType = .no
        smartQuotesType = .no
        smartDashesType = .no
        smartInsertDeleteType = .no
        keyboardDismissMode = .interactive
        alwaysBounceVertical = true
        isFindInteractionEnabled = true
        numbers.owner = self
        numbers.isUserInteractionEnabled = false
        numbers.backgroundColor = .clear
        numbers.contentMode = .redraw
        addSubview(numbers)
        textContainerInset = UIEdgeInsets(top: 12, left: 52, bottom: 60, right: 10)
        inputAccessoryView = makeKeys()
        applyFont()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Made in code only") }

    func show(_ text: String, as language: KCodeLanguage) {
        colorer = KCodeColorer(language)
        self.text = text
        applyFont()
        colorAll()
        undoManager?.removeAllActions()
        setContentOffset(.zero, animated: false)
        numbers.setNeedsDisplay()
    }

    func use(_ language: KCodeLanguage) {
        guard colorer.language != language else { return }
        colorer = KCodeColorer(language)
        colorAll()
    }

    private func applyFont() {
        let font = UIFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        self.font = font
        typingAttributes = [.font: font, .foregroundColor: UIColor.label]
        colorAll()
        numbers.setNeedsDisplay()
    }

    private func applyWrap() {
        textContainer.widthTracksTextView = wraps
        if !wraps { textContainer.size = CGSize(width: 6000, height: CGFloat.greatestFiniteMagnitude) }
        showsHorizontalScrollIndicator = !wraps
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let frame = CGRect(x: contentOffset.x, y: contentOffset.y, width: 46, height: bounds.height)
        if numbers.frame != frame {
            numbers.frame = frame
            numbers.setNeedsDisplay()
        }
    }

    // MARK: Colors

    private func colorAll() {
        // Coloring a very long file at once would hang; color what shows.
        colorer.color(textStorage, in: NSRange(location: 0, length: min(textStorage.length, 120_000)))
    }

    private func colorNear() {
        let text = textStorage.string as NSString
        let middle = min(selectedRange.location, text.length)
        let from = max(0, middle - 6_000), to = min(text.length, middle + 6_000)
        // Short files are done whole, so a new block comment shows everywhere.
        let range = text.length < 30_000 ? NSRange(location: 0, length: text.length) : text.lineRange(for: NSRange(location: from, length: to - from))
        colorer.color(textStorage, in: range)
    }

    func textViewDidChange(_ textView: UITextView) {
        numbers.setNeedsDisplay()
        onChange?(text)
        recolor?.cancel()
        // Not in the middle of typing with an input method.
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.markedTextRange == nil else { return }
            self.colorNear()
        }
        recolor = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        let text = self.text as NSString
        let place = min(selectedRange.location, text.length)
        let before = text.substring(to: place)
        let line = before.reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        let column = before.reversed().prefix { $0 != "\n" }.count + 1
        onCursor?(line, column)
    }

    // MARK: Typing

    /// Return keeps the indent, and Tab puts in spaces.
    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText new: String) -> Bool {
        if new == "\t" { insert("    "); return false }
        guard new == "\n" else { return true }
        let text = self.text as NSString
        let line = text.substring(with: text.lineRange(for: NSRange(location: range.location, length: 0)))
        let typed = text.substring(with: NSRange(location: text.lineRange(for: NSRange(location: range.location, length: 0)).location,
                                                 length: range.location - text.lineRange(for: NSRange(location: range.location, length: 0)).location))
        var indent = String(line.prefix { $0 == " " || $0 == "\t" }.prefix(typed.count))
        if let last = typed.trimmingCharacters(in: .whitespaces).last, "{[(:".contains(last) { indent += "    " }
        guard !indent.isEmpty else { return true }
        insert("\n" + indent)
        return false
    }

    private func insert(_ new: String) {
        if let range = selectedTextRange { replace(range, withText: new) }
    }

    func jump(to line: Int) {
        let text = self.text as NSString
        var place = 0, at = 1
        while at < line, place < text.length {
            place = NSMaxRange(text.lineRange(for: NSRange(location: place, length: 0)))
            at += 1
        }
        selectedRange = NSRange(location: min(place, text.length), length: 0)
        scrollRangeToVisible(selectedRange)
        becomeFirstResponder()
    }

    override var keyCommands: [UIKeyCommand]? {
        let comment = UIKeyCommand(title: "Comment Lines", action: #selector(toggleComment), input: "/", modifierFlags: .command)
        return (super.keyCommands ?? []) + [comment]
    }

    /// Puts the comment sign in front of the chosen lines, or takes it away.
    @objc func toggleComment() {
        guard let sign = colorer.language.lineComment else { return }
        let text = self.text as NSString
        let range = text.lineRange(for: selectedRange)
        var lines = text.substring(with: range).components(separatedBy: "\n")
        let isLastEmpty = lines.last?.isEmpty ?? false
        let count = isLastEmpty && lines.count > 1 ? lines.count - 1 : lines.count
        let all = lines[0..<count].allSatisfy { $0.trimmingCharacters(in: .whitespaces).hasPrefix(sign) || $0.trimmingCharacters(in: .whitespaces).isEmpty }
        for i in 0..<count where !lines[i].trimmingCharacters(in: .whitespaces).isEmpty {
            if all, let found = lines[i].range(of: sign + " ") ?? lines[i].range(of: sign) {
                lines[i].removeSubrange(found)
            } else {
                lines[i] = sign + " " + lines[i]
            }
        }
        guard let start = position(from: beginningOfDocument, offset: range.location),
              let end = position(from: start, offset: range.length), let place = textRange(from: start, to: end) else { return }
        replace(place, withText: lines.joined(separator: "\n"))
    }

    /// The signs that take two taps on the iPad's keyboard.
    private func makeKeys() -> UIView {
        let bar = UIInputView(frame: CGRect(x: 0, y: 0, width: 320, height: 46), inputViewStyle: .keyboard)
        bar.allowsSelfSizing = false
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        let row = UIStackView()
        row.spacing = 6
        let signs = ["⇥", "{", "}", "(", ")", "[", "]", "<", ">", "\"", "'", "`", "=", ":", ";", "/", "\\", "|", "&", "!", "#", "$", "_", "-", "+", "*", "%"]
        for sign in signs {
            var look = UIButton.Configuration.gray()
            look.title = sign
            look.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 13, bottom: 6, trailing: 13)
            let button = UIButton(configuration: look, primaryAction: UIAction { [weak self] _ in self?.insert(sign == "⇥" ? "    " : sign) })
            button.accessibilityLabel = sign == "⇥" ? "Tab" : sign
            row.addArrangedSubview(button)
        }
        for view in [scroll, row] as [UIView] { view.translatesAutoresizingMaskIntoConstraints = false }
        bar.addSubview(scroll)
        scroll.addSubview(row)
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 8), scroll.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -8),
            scroll.topAnchor.constraint(equalTo: bar.topAnchor), scroll.bottomAnchor.constraint(equalTo: bar.bottomAnchor),
            row.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor), row.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            row.centerYAnchor.constraint(equalTo: scroll.frameLayoutGuide.centerYAnchor), scroll.contentLayoutGuide.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
        ])
        return bar
    }
}

/// The numbers down the side, drawn for the lines that show.
@available(iOS 26.0, *)
private final class KLineNumbers: UIView {
    weak var owner: UITextView?

    override func draw(_ rect: CGRect) {
        guard let owner else { return }
        let text = owner.text as NSString, layout = owner.layoutManager
        let shown = CGRect(x: 0, y: owner.contentOffset.y - owner.textContainerInset.top, width: owner.bounds.width, height: owner.bounds.height)
        let glyphs = layout.glyphRange(forBoundingRect: shown, in: owner.textContainer)
        let first = layout.characterIndexForGlyph(at: glyphs.location)
        var number = 1
        text.substring(to: min(first, text.length)).utf16.forEach { if $0 == 10 { number += 1 } }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.monospacedDigitSystemFont(ofSize: max(9, (owner.font?.pointSize ?? 14) * 0.76), weight: .regular),
            .foregroundColor: UIColor.tertiaryLabel
        ]
        func put(_ number: Int, _ line: CGRect) {
            let label = "\(number)" as NSString
            let size = label.size(withAttributes: attributes)
            label.draw(at: CGPoint(x: bounds.width - size.width - 4,
                                   y: line.minY + owner.textContainerInset.top - owner.contentOffset.y + (line.height - size.height) / 2), withAttributes: attributes)
        }
        var place = text.length == 0 ? 0 : text.lineRange(for: NSRange(location: min(first, text.length), length: 0)).location
        while place < text.length {
            let glyph = layout.glyphIndexForCharacter(at: place)
            let line = layout.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            if line.minY > shown.maxY { return }
            put(number, line)
            place = NSMaxRange(text.lineRange(for: NSRange(location: place, length: 0)))
            number += 1
        }
        if text.length == 0 || text.character(at: text.length - 1) == 10 {
            let last = layout.extraLineFragmentRect
            put(number, last.height > 0 ? last : CGRect(x: 0, y: 0, width: 10, height: owner.font?.lineHeight ?? 18))
        }
    }
}

@available(iOS 26.0, *)
struct KCodeEditor: UIViewRepresentable {
    @ObservedObject var file: KCodeFile
    var fontSize: Double
    var wraps: Bool
    /// The window's editor, for find, comment and going to a line.
    let handle: KCodeHandle

    func makeUIView(context: Context) -> KCodeTextView {
        let view = KCodeTextView()
        view.fontSize = fontSize
        view.wraps = wraps
        view.show(file.text, as: file.language)
        view.onChange = { [weak file] in file?.typed($0) }
        view.onCursor = { [weak handle] line, column in handle?.place = "Line \(line), Column \(column)" }
        handle.view = view
        return view
    }

    func updateUIView(_ view: KCodeTextView, context: Context) {
        handle.view = view
        view.fontSize = fontSize
        view.wraps = wraps
        view.use(file.language)
        // Changed from outside, like by a program in Linux.
        if view.text != file.text { view.show(file.text, as: file.language) }
    }
}

@available(iOS 26.0, *)
@MainActor
final class KCodeHandle: ObservableObject {
    weak var view: KCodeTextView?
    @Published var place = "Line 1, Column 1"
}
