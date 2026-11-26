import AppKit
import ApplicationServices

/// Holds every type on every pasteboard item so images and rich text survive a round trip.
struct PasteboardSnapshot {
    private let items: [[NSPasteboard.PasteboardType: Data]]

    init(of pasteboard: NSPasteboard) {
        items = (pasteboard.pasteboardItems ?? []).map { item in
            var types: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                if let data = item.data(forType: type) {
                    types[type] = data
                }
            }
            return types
        }
    }

    func restore(to pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        let restored = items.map { types -> NSPasteboardItem in
            let item = NSPasteboardItem()
            for (type, data) in types {
                item.setData(data, forType: type)
            }
            return item
        }
        if !restored.isEmpty {
            pasteboard.writeObjects(restored)
        }
    }
}

struct CapturedSelection {
    let text: String?
    /// The element the text came from, so Replace can write back to it without relying on focus.
    let element: AXUIElement?
}

enum TextBridge {
    // MARK: - Capture

    static func captureSelection() -> CapturedSelection {
        let element = focusedElement()
        if let element, let text = string(element, kAXSelectedTextAttribute), !text.isEmpty {
            return CapturedSelection(text: text, element: element)
        }
        return CapturedSelection(text: copySelectionViaClipboard(), element: element)
    }

    private static func copySelectionViaClipboard() -> String? {
        let pasteboard = NSPasteboard.general
        let snapshot = PasteboardSnapshot(of: pasteboard)
        let before = pasteboard.changeCount

        postKey(0x08, flags: .maskCommand) // Cmd+C
        usleep(100_000)

        defer { snapshot.restore(to: pasteboard) }
        guard pasteboard.changeCount != before,
              let text = pasteboard.string(forType: .string), !text.isEmpty else {
            return nil
        }
        return text
    }

    // MARK: - Replace

    enum ReplaceMethod {
        case accessibility
        case paste
    }

    /// Writes through the Accessibility API when the app honours it; otherwise pastes after `activate` has run.
    static func replace(
        with text: String,
        in element: AXUIElement?,
        activate: () -> Void,
        completion: @escaping (ReplaceMethod) -> Void
    ) {
        activate()
        if let element, replaceViaAccessibility(text, in: element) {
            completion(.accessibility)
            return
        }

        let pasteboard = NSPasteboard.general
        let snapshot = PasteboardSnapshot(of: pasteboard)
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            postKey(0x09, flags: .maskCommand) // Cmd+V
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                snapshot.restore(to: pasteboard)
                completion(.paste)
            }
        }
    }

    private static func replaceViaAccessibility(_ text: String, in element: AXUIElement) -> Bool {
        let before = string(element, kAXValueAttribute)
        let status = AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString, text as CFTypeRef)
        let after = string(element, kAXValueAttribute)
        return accessibilityWriteTookEffect(status: status, valueBefore: before, valueAfter: after)
    }

    /// Electron and web views often report success without changing anything, so a readable value must change.
    static func accessibilityWriteTookEffect(status: AXError, valueBefore: String?, valueAfter: String?) -> Bool {
        guard status == .success else { return false }
        guard let valueBefore, let valueAfter else { return false }
        return valueBefore != valueAfter
    }

    // MARK: - Helpers

    private static func focusedElement() -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return (value as! AXUIElement)
    }

    private static func string(_ element: AXUIElement, _ attribute: String) -> String? {
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
            return nil
        }
        return value as? String
    }

    private static func postKey(_ keyCode: CGKeyCode, flags: CGEventFlags) {
        let source = CGEventSource(stateID: .hidSystemState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        down?.flags = flags
        up?.flags = flags
        down?.post(tap: .cghidEventTap)
        usleep(10_000)
        up?.post(tap: .cghidEventTap)
    }
}
