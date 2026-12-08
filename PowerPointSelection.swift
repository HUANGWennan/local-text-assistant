import AppKit
import ApplicationServices

/// PowerPoint does not always expose selected characters through Accessibility.
final class PowerPointSelection {
    private struct Context {
        let focus: AXUIElement
        let window: AXUIElement
        let isNotes: Bool

        func matches(_ other: Context) -> Bool {
            CFEqual(focus, other.focus) && CFEqual(window, other.window) && isNotes == other.isNotes
        }
    }

    private let copyEventMarker: Int64 = 0x4C544850
    private var mouseDown: CGPoint?
    private var dragged = false
    private var generation = 0
    private var copying = false
    private var cached: (TextSelection, Context)?

    func selection() -> TextSelection? {
        guard let (selection, previousContext) = cached,
              let app = frontmostPowerPoint(), app.processIdentifier == selection.pid,
              let current = context(for: app), current.matches(previousContext) else {
            cached = nil
            return nil
        }
        return selection
    }

    func invalidate() {
        generation += 1
        cached = nil
        mouseDown = nil
        dragged = false
    }

    func handle(_ event: NSEvent) {
        guard event.cgEvent?.getIntegerValueField(.eventSourceUserData) != copyEventMarker else { return }
        guard let app = frontmostPowerPoint() else { invalidate(); return }
        let point = event.cgEvent?.location
        let keyboard = event.type == .keyDown
        switch event.type {
        case .leftMouseDown:
            invalidate()
            mouseDown = point
            return
        case .leftMouseDragged:
            dragged = mouseDown != nil
            return
        case .leftMouseUp:
            guard let start = mouseDown, let point else { return }
            mouseDown = nil
            guard dragged || event.clickCount >= 2 || event.modifierFlags.contains(.shift)
                    || hypot(point.x - start.x, point.y - start.y) >= 4 else { return }
        case .keyDown:
            invalidate()
            let selectAll = event.modifierFlags.contains(.command) && event.keyCode == 0
            let extendSelection = event.modifierFlags.contains(.shift)
                && [115, 116, 119, 121, 123, 124, 125, 126].contains(event.keyCode)
            guard selectAll || extendSelection else { return }
        default:
            return
        }

        let request = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            guard let self, self.generation == request, !self.copying,
                  self.frontmostPowerPoint()?.processIdentifier == app.processIdentifier,
                  TextSelection.read() == nil, let context = self.context(for: app) else { return }
            if !context.isNotes && !keyboard {
                guard let point, self.hitBelongsToCanvas(point, pid: app.processIdentifier, canvas: context.focus)
                else { return }
            }
            self.copySelection(pid: app.processIdentifier, context: context, request: request)
        }
    }

    private func frontmostPowerPoint() -> NSRunningApplication? {
        guard AXIsProcessTrusted(), let app = NSWorkspace.shared.frontmostApplication,
              app.bundleIdentifier?.lowercased() == "com.microsoft.powerpoint" else { return nil }
        return app
    }

    private func context(for app: NSRunningApplication) -> Context? {
        let root = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 0.12)
        guard let focus = element(root, kAXFocusedUIElementAttribute),
              let window = element(root, kAXFocusedWindowAttribute) else { return nil }
        let children = TextSelection.attribute(focus, kAXChildrenAttribute) as? [AXUIElement] ?? []
        let isScrollArea = TextSelection.attribute(focus, kAXRoleAttribute) as? String == "AXScrollArea"
        let notes = ancestors(of: focus).first(where: isNotesPane)
            ?? (isScrollArea ? children.first(where: isNotesPane) : nil)
        if let notes { return Context(focus: notes, window: window, isNotes: true) }

        let isCanvas: (AXUIElement) -> Bool = {
            TextSelection.attribute($0, kAXRoleAttribute) as? String == "AXLayoutArea"
        }
        let canvas = isCanvas(focus) ? focus : (isScrollArea ? children.first(where: isCanvas) : nil)
        return canvas.map { Context(focus: $0, window: window, isNotes: false) }
    }

    private func isNotesPane(_ element: AXUIElement) -> Bool {
        let names = ["notes pane", "注释窗格", "备注窗格"]
        return [kAXDescriptionAttribute, kAXTitleAttribute].contains { key in
            guard let label = TextSelection.attribute(element, key) as? String else { return false }
            return names.contains(label.lowercased())
        }
    }

    private func element(_ root: AXUIElement, _ key: String) -> AXUIElement? {
        guard let value = TextSelection.attribute(root, key), CFGetTypeID(value) == AXUIElementGetTypeID()
        else { return nil }
        return (value as! AXUIElement)
    }

    private func ancestors(of start: AXUIElement) -> [AXUIElement] {
        var current = start
        var elements = [start]
        for _ in 0..<8 {
            guard let parent = element(current, kAXParentAttribute) else { break }
            elements.append(parent)
            current = parent
        }
        return elements
    }

    private func hitBelongsToCanvas(_ point: CGPoint, pid: pid_t, canvas: AXUIElement) -> Bool {
        let root = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(root, 0.12)
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(root, Float(point.x), Float(point.y), &hit) == .success,
              let hit else { return false }
        return ancestors(of: hit).contains { CFEqual($0, canvas) }
    }

    private func copySelection(pid: pid_t, context: Context, request: Int) {
        let clipboard = NSPasteboard.general
        let originalCount = clipboard.changeCount
        var saved: [[NSPasteboard.PasteboardType: Data]] = []
        for item in clipboard.pasteboardItems ?? [] {
            var values: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                guard let data = item.data(forType: type) else { return }
                values[type] = data
            }
            saved.append(values)
        }
        guard clipboard.changeCount == originalCount, generation == request,
              frontmostPowerPoint()?.processIdentifier == pid else { return }
        copying = true
        for down in [true, false] {
            let key = CGEvent(keyboardEventSource: nil, virtualKey: 8, keyDown: down)
            key?.flags = .maskCommand
            key?.setIntegerValueField(.eventSourceUserData, value: copyEventMarker)
            key?.postToPid(pid)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { [weak self] in
            defer { self?.copying = false }
            let copiedCount = clipboard.changeCount
            guard copiedCount == originalCount + 1 else { return }
            let isCharacterSelection = clipboard.types?.contains(.init("com.microsoft.Art--Text-ClipFormat")) == true
            let text = clipboard.string(forType: .string)
            guard clipboard.changeCount == copiedCount else { return }
            clipboard.clearContents()
            let restored = saved.map { values in
                let item = NSPasteboardItem()
                for (type, data) in values { item.setData(data, forType: type) }
                return item
            }
            if !restored.isEmpty { clipboard.writeObjects(restored) }

            guard let self, self.generation == request, let app = self.frontmostPowerPoint(),
                  app.processIdentifier == pid, let current = self.context(for: app), current.matches(context),
                  isCharacterSelection || context.isNotes, let text, text.count <= 24000,
                  !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
            self.cached = (TextSelection(pid: pid, element: context.focus, text: text), context)
        }
    }
}
