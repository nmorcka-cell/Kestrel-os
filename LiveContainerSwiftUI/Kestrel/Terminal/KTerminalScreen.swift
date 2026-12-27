//
//  KTerminalScreen.swift
//  Kestrel OS
//
//  The terminal itself: SwiftTerm's view (MIT, by Miguel de Icaza) joined to a
//  program in Linux. This file doesn't use SwiftUI, because SwiftTerm has a
//  `Color` of its own.
//

import UIKit
import SwiftTerm

/// One terminal on screen and the program in it. Not tied to Linux: anything
/// that can hand over bytes can use `feed` and `onType`.
@MainActor
final class KTerminalScreen: NSObject, TerminalViewDelegate {
    let view: KTerminalView

    /// What the person typed, to send to the program.
    var onType: ((ArraySlice<UInt8>) -> Void)?
    var onResize: ((Int, Int) -> Void)?
    var onTitle: ((String) -> Void)?
    var onOpenLink: ((String) -> Void)?
    /// Pinching asks for a new font size.
    var onZoom: ((CGFloat) -> Void)?

    private var pinchStart: CGFloat = 13

    override init() {
        var options = TerminalOptions.default
        options.scrollback = 5000
        view = KTerminalView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), font: nil, options: options)
        super.init()
        view.terminalDelegate = self
        view.addGestureRecognizer(UIPinchGestureRecognizer(target: self, action: #selector(pinched)))
        view.keyboardAppearance = .dark
        view.alwaysBounceVertical = false
    }

    var columns: Int { view.terminalDimensions.cols }
    var rows: Int { view.terminalDimensions.rows }

    /// Shows bytes a program printed. Safe from any thread.
    nonisolated func feed(_ bytes: [UInt8]) { view.feed(byteArray: bytes[...]) }
    nonisolated func feed(_ text: String) { view.feed(byteArray: Array(text.utf8)[...]) }

    func apply(_ look: KTerminalLook) {
        view.font = look.font
        view.installColors(look.ansi.map(Self.color))
        view.nativeBackgroundColor = Self.uiColor(look.background)
        view.nativeForegroundColor = Self.uiColor(look.foreground)
        view.backgroundColor = Self.uiColor(look.background)
        view.caretColor = Self.uiColor(look.cursor)
        view.setCursorStyle(look.cursorStyle)
        view.optionAsMetaKey = look.optionIsMeta
        view.showsKeyRow = look.keyRow
    }

    func focus() { _ = view.becomeFirstResponder() }
    func paste(_ text: String) { onType?(Array(text.utf8)[...]) }

    @objc private func pinched(_ pinch: UIPinchGestureRecognizer) {
        if pinch.state == .began { pinchStart = view.font.pointSize }
        if pinch.state == .changed || pinch.state == .ended {
            onZoom?(min(32, max(7, (pinchStart * pinch.scale).rounded())))
        }
    }

    // MARK: TerminalViewDelegate

    func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) { onResize?(newCols, newRows) }
    func setTerminalTitle(source: TerminalView, title: String) { onTitle?(title) }
    func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}
    func send(source: TerminalView, data: ArraySlice<UInt8>) { onType?(data) }
    func scrolled(source: TerminalView, position: Double) {}
    func rangeChanged(source: TerminalView, startY: Int, endY: Int) {}
    func requestOpenLink(source: TerminalView, request: TerminalLinkRequest) { onOpenLink?(request.link) }
    func bell(source: TerminalView) { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    func clipboardCopy(source: TerminalView, content: Data) {
        // Programs may fill the clipboard, as in other terminals, but not read it.
        UIPasteboard.general.string = String(decoding: content, as: UTF8.self)
    }
    func clipboardRead(source: TerminalView) -> Data? { nil }
    func iTermContent(source: TerminalView, content: ArraySlice<UInt8>) {}

    private static func color(_ hex: UInt32) -> Color {
        Color(red8: UInt16(hex >> 16 & 255), green8: UInt16(hex >> 8 & 255), blue8: UInt16(hex & 255))
    }
    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
}

/// SwiftTerm's view, with a switch for the row of extra keys.
final class KTerminalView: TerminalView {
    private var keyRow: UIView?
    var showsKeyRow = true {
        didSet {
            guard oldValue != showsKeyRow else { return }
            if !showsKeyRow { keyRow = inputAccessoryView ?? keyRow }
            inputAccessoryView = showsKeyRow ? keyRow : nil
            if isFirstResponder { reloadInputViews() }
        }
    }
}

/// How a terminal looks. Built from the person's settings.
struct KTerminalLook: Equatable {
    var font: UIFont
    var ansi: [UInt32]
    var background: UInt32
    var foreground: UInt32
    var cursor: UInt32
    var cursorShape: Int
    var blink: Bool
    var optionIsMeta: Bool
    var keyRow: Bool

    fileprivate var cursorStyle: CursorStyle {
        switch cursorShape {
        case 1: return blink ? .blinkBar : .steadyBar
        case 2: return blink ? .blinkUnderline : .steadyUnderline
        default: return blink ? .blinkBlock : .steadyBlock
        }
    }
}
