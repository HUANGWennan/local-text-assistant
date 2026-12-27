import AppKit

protocol ResultSpeechReading: AnyObject {
    var isSpeaking: Bool { get }
    var finished: (() -> Void)? { get set }
    func start(_ text: String)
    func stop()
}
extension SelectionSpeechReader: ResultSpeechReading {}

private final class TextResultEditorCard: NSView {
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateStyle()
    }

    func updateStyle() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.textBackgroundColor.cgColor
            layer?.borderColor = NSColor.separatorColor.cgColor
        }
    }
}

final class TextResultContent: NSObject {
    private static let initialSize = NSSize(width: 670, height: 445)
    private let footer: NSStackView
    private(set) var copyButton: NSButton!
    private(set) var replaceButton: NSButton?
    private let hint: NSTextField
    let textView: NSTextView
    private let speechReader: ResultSpeechReading?
    private(set) var speechButton: NSButton?
    private var closeObserver: NSObjectProtocol?
    private var changeObserver: NSObjectProtocol?

    init(window: NSWindow, title: String, text: String, copyTarget: AnyObject, copyAction: Selector,
         allowsSpeech: Bool = false, makeReader: () -> ResultSpeechReading = { SelectionSpeechReader() }) {
        speechReader = allowsSpeech ? makeReader() : nil
        window.styleMask = [.titled, .closable, .resizable]
        window.title = title
        window.titlebarSeparatorStyle = .none
        window.contentMinSize = NSSize(width: 440, height: 280)
        window.setContentSize(Self.initialSize)
        let content = NSVisualEffectView(frame: NSRect(origin: .zero, size: Self.initialSize))
        content.material = .windowBackground
        content.blendingMode = .withinWindow
        content.state = .followsWindowActiveState
        window.contentView = content

        let headerLabel = NSTextField(labelWithString: "处理结果")
        headerLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        headerLabel.textColor = .labelColor
        let headerIcon = NSImageView(image: NSImage(systemSymbolName: "text.alignleft", accessibilityDescription: nil) ?? NSImage())
        headerIcon.symbolConfiguration = .init(pointSize: 13, weight: .semibold)
        headerIcon.contentTintColor = .secondaryLabelColor
        let header = NSStackView(views: [headerIcon, headerLabel])
        header.spacing = 7
        header.setHuggingPriority(.required, for: .vertical)

        let card = TextResultEditorCard()
        card.wantsLayer = true
        card.layer?.cornerRadius = 12
        card.layer?.masksToBounds = true
        card.layer?.borderWidth = 1
        card.updateStyle()
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 620, height: 320))

        footer = NSStackView()
        footer.spacing = 8
        footer.setHuggingPriority(.required, for: .vertical)
        hint = NSTextField(labelWithString: "可直接编辑，复制或朗读当前内容。")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.lineBreakMode = .byTruncatingTail
        hint.setContentHuggingPriority(.defaultLow, for: .horizontal)
        hint.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        super.init()

        textView.string = text
        textView.isEditable = true
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainerInset = NSSize(width: 15, height: 14)
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.font = .systemFont(ofSize: 15)
        textView.textColor = .labelColor
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4
        textView.defaultParagraphStyle = paragraph
        if !text.isEmpty { textView.textStorage?.addAttribute(.paragraphStyle, value: paragraph, range: NSRange(location: 0, length: (text as NSString).length)) }
        scroll.documentView = textView

        for (child, parent) in [(header, content), (card, content), (scroll, card), (hint, content), (footer, content)] as [(NSView, NSView)] {
            child.translatesAutoresizingMaskIntoConstraints = false
            parent.addSubview(child)
        }
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: content.topAnchor, constant: 16),
            header.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 22),
            card.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 11),
            card.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            card.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            card.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -12),
            scroll.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 1),
            scroll.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -1),
            scroll.topAnchor.constraint(equalTo: card.topAnchor, constant: 1),
            scroll.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -1),
            hint.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 2),
            hint.centerYAnchor.constraint(equalTo: footer.centerYAnchor),
            hint.trailingAnchor.constraint(lessThanOrEqualTo: footer.leadingAnchor, constant: -12),
            footer.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            footer.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -14)
        ])

        let copy = Self.action("复制结果", symbol: "doc.on.doc", target: copyTarget, selector: copyAction)
        copy.identifier = NSUserInterfaceItemIdentifier("local-text-result-copy")
        copy.bezelColor = .controlAccentColor
        copyButton = copy
        footer.addArrangedSubview(copy)

        if let speechReader {
            let speak = Self.action("朗读", symbol: "speaker.wave.2", target: self, selector: #selector(toggleSpeech))
            speak.identifier = NSUserInterfaceItemIdentifier("local-text-result-speech")
            speak.toolTip = "用系统语音朗读当前结果；再次点击停止。"
            speak.widthAnchor.constraint(greaterThanOrEqualToConstant: 102).isActive = true
            footer.insertArrangedSubview(speak, at: 0)
            speechButton = speak
            speechReader.finished = { [weak self] in self?.refreshSpeechButton() }
            closeObserver = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification,
                object: window, queue: .main) { [weak self] _ in self?.speechReader?.stop() }
            changeObserver = NotificationCenter.default.addObserver(forName: NSText.didChangeNotification,
                object: textView, queue: .main) { [weak self] _ in self?.refreshSpeechButton() }
            refreshSpeechButton()
        }
    }

    private static func action(_ title: String, symbol: String, target: AnyObject, selector: Selector) -> NSButton {
        let button = NSButton(title: title, target: target, action: selector)
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 12, weight: .medium))
        button.imagePosition = .imageLeft
        button.imageHugsTitle = true
        button.controlSize = .large
        button.bezelStyle = .rounded
        button.setContentHuggingPriority(.required, for: .horizontal)
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        return button
    }

    func setReplaceAction(target: AnyObject, action: Selector, writable: Bool) {
        let button = Self.action("替换所选文字", symbol: "arrow.left.arrow.right", target: target, selector: action)
        button.identifier = NSUserInterfaceItemIdentifier("local-text-result-replace")
        button.isEnabled = writable
        footer.insertArrangedSubview(button, at: footer.arrangedSubviews.count - 1)
        replaceButton = button
        let helper = writable ? "可直接编辑；原文尚未改动。" : "可复制；替换需可编辑的原文和辅助功能权限。"
        hint.stringValue = helper
        hint.toolTip = helper
        hint.setAccessibilityLabel(helper)
    }

    private func refreshSpeechButton() {
        let playing = speechReader?.isSpeaking == true
        speechButton?.title = playing ? "停止朗读" : "朗读"
        speechButton?.image = NSImage(systemSymbolName: playing ? "stop.fill" : "speaker.wave.2", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 12, weight: .medium))
        speechButton?.isEnabled = playing || !textView.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    @objc func toggleSpeech() {
        guard let speechReader else { return }
        if speechReader.isSpeaking { speechReader.stop() }
        else {
            let text = textView.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return }
            speechReader.start(text)
        }
        refreshSpeechButton()
    }

    deinit {
        if let closeObserver { NotificationCenter.default.removeObserver(closeObserver) }
        if let changeObserver { NotificationCenter.default.removeObserver(changeObserver) }
        speechReader?.finished = nil
        speechReader?.stop()
    }

    @discardableResult
    static func copy(_ text: String) -> Bool {
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(text, forType: .string)
    }
}
