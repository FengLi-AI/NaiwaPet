import AppKit

/// Background notices stay out of the keyboard focus. Only an explicit menu
/// command can activate the app. Return never authorizes an installation.
@MainActor final class UpdatePanel: NSPanel, NSWindowDelegate {
    struct Action {
        let title: String
        let invoke: () -> Void
        init(_ title: String, _ invoke: @escaping () -> Void) {
            self.title = title
            self.invoke = invoke
        }
    }

    let headline = NSTextField(labelWithString: "")
    let summary = NSTextField(labelWithString: "")
    let detail = NSTextField(wrappingLabelWithString: "")
    let progress = NSProgressIndicator()
    let primary = NSButton()
    let cancel = NSButton()
    let skip = NSButton()
    private var handlers = [NSButton: () -> Void]()
    private var escape: NSButton?
    private var placed = false

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 422, height: 200),
                   styleMask: [.titled, .closable, .nonactivatingPanel, .fullSizeContentView],
                   backing: .buffered, defer: false)
        title = "奶蛙桌宠更新"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        level = .floating
        collectionBehavior = [.moveToActiveSpace, .fullScreenNone]
        delegate = self
        for control in [NSWindow.ButtonType.miniaturizeButton, .zoomButton] {
            standardWindowButton(control)?.isHidden = true
        }
        let icon = NSImageView(frame: NSRect(x: 17, y: 96, width: 72, height: 72))
        icon.image = NSApp.applicationIconImage
        icon.imageScaling = .scaleProportionallyUpOrDown
        headline.font = .systemFont(ofSize: 18, weight: .semibold)
        headline.frame = NSRect(x: 102, y: 143, width: 300, height: 27)
        summary.font = .systemFont(ofSize: 12)
        summary.textColor = .secondaryLabelColor
        summary.frame = NSRect(x: 102, y: 121, width: 300, height: 20)
        detail.font = .systemFont(ofSize: 13)
        detail.maximumNumberOfLines = 3
        detail.lineBreakMode = .byTruncatingTail
        detail.frame = NSRect(x: 102, y: 58, width: 298, height: 55)
        progress.style = .bar
        progress.minValue = 0
        progress.maxValue = 1
        progress.frame = NSRect(x: 103, y: 70, width: 293, height: 14)
        for view in [icon, headline, summary, detail, progress, primary, cancel, skip] {
            contentView?.addSubview(view)
        }
        for button in [primary, cancel, skip] {
            button.bezelStyle = .rounded
            button.target = self
            button.action = #selector(choose(_:))
        }
        primary.bezelColor = .controlAccentColor
        skip.isBordered = false
        skip.font = .systemFont(ofSize: 12)
        skip.contentTintColor = .secondaryLabelColor
        skip.frame = NSRect(x: 18, y: 17, width: 84, height: 27)
        primary.frame = NSRect(x: 280, y: 13, width: 128, height: 34)
        cancel.frame = NSRect(x: 170, y: 13, width: 100, height: 34)
    }

    func configure(_ title: String, summary: String, detail: String, busy: Bool = false,
                   primary: Action? = nil, cancel: Action? = nil, skip: Action? = nil) {
        clearActions()
        headline.stringValue = title
        self.summary.stringValue = summary
        self.detail.stringValue = detail
        progress.isHidden = !busy
        progress.isIndeterminate = true
        progress.doubleValue = 0
        if busy { progress.startAnimation(nil) } else { progress.stopAnimation(nil) }
        for (button, action) in [(self.primary, primary), (self.cancel, cancel), (self.skip, skip)] {
            button.isHidden = action == nil
            if let action {
                button.title = action.title
                button.isEnabled = true
                handlers[button] = action.invoke
            }
        }
        self.cancel.setFrameOrigin(NSPoint(x: primary == nil ? 308 : 170, y: 13))
        escape = cancel != nil ? self.cancel : (busy || primary == nil ? nil : self.primary)
        standardWindowButton(.closeButton)?.isEnabled = escape != nil
    }

    func setProgress(_ fraction: Double) {
        progress.isIndeterminate = false
        progress.doubleValue = min(1, max(0, fraction))
    }

    func present(activate: Bool, on screen: NSScreen?) {
        if let frame = (screen ?? NSScreen.main)?.visibleFrame {
            if !placed || !frame.intersects(self.frame) {
                let x = activate ? frame.midX - self.frame.width / 2 : frame.maxX - self.frame.width - 16
                let y = activate ? frame.midY - self.frame.height / 2 : frame.maxY - self.frame.height - 16
                setFrameOrigin(NSPoint(x: max(frame.minX, x), y: max(frame.minY, y)))
                placed = true
            }
        }
        if activate {
            NSApp.activate()
            makeKeyAndOrderFront(nil)
        } else if !isVisible {
            orderFrontRegardless()
        }
    }

    private func clearActions() {
        handlers.removeAll()
        escape = nil
        for button in [primary, cancel, skip] { button.isEnabled = false }
        standardWindowButton(.closeButton)?.isEnabled = false
    }

    @objc private func choose(_ sender: NSButton) {
        guard let handler = handlers[sender] else { return }
        clearActions() // Sparkle replies can synchronously start the next step.
        handler()
    }

    override func cancelOperation(_ sender: Any?) {
        if let button = escape { choose(button) }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        cancelOperation(nil)
        return false
    }

    func dismiss() {
        clearActions()
        progress.stopAnimation(nil)
        orderOut(nil)
        placed = false
    }
}
