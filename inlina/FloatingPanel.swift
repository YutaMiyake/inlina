import AppKit
import SwiftUI

final class FloatingPanel: NSPanel {
    let selectedText: String?
    var onResult: ((String) -> Void)?
    private var escapeMonitor: Any?

    init(selectedText: String?) {
        self.selectedText = selectedText

        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 380),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        level = .floating
        isFloatingPanel = true
        isMovableByWindowBackground = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true

        // Text is captured before panel shows, so we can safely take focus.
        becomesKeyOnlyIfNeeded = false
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let panelView = FloatingPanelView(
            selectedText: selectedText,
            onResult: { [weak self] result in
                self?.onResult?(result)
            },
            onDismiss: { [weak self] in
                self?.dismiss()
            }
        )

        let hostingController = NSHostingController(rootView: panelView)
        hostingController.sizingOptions = [.preferredContentSize]
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.cornerRadius = Theme.Radius.lg
        hostingController.view.layer?.cornerCurve = .continuous
        hostingController.view.layer?.masksToBounds = true
        contentViewController = hostingController
        setContentSize(hostingController.view.fittingSize)
    }

    /// Content-driven resizes keep the top edge in place so the panel grows away from the cursor, not over it.
    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        var rect = frameRect
        if isVisible, rect.origin == frame.origin, rect.height != frame.height {
            rect.origin.y = frame.maxY - rect.height
            if let visible = screen?.visibleFrame, rect.minY < visible.minY {
                rect.origin.y = visible.minY
            }
        }
        super.setFrame(rect, display: flag)
    }

    // MARK: - Presentation

    func show() {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(origin: .zero, size: frame.size)
        setFrameOrigin(Self.origin(near: mouseLocation, size: frame.size, in: visible))

        // Text is already captured, so it's safe to activate and take focus
        // for keyboard input in the text field.
        NSApp.activate(ignoringOtherApps: true)
        makeKeyAndOrderFront(nil)
        alphaValue = 0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animator().alphaValue = 1
        }

        // Monitor Escape key (panel is now key window)
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.dismiss()
                return nil
            }
            return event
        }
    }

    /// Below the cursor by default; flips above when there's no room below, then clamps into `visible`.
    static func origin(near mouse: NSPoint, size: NSSize, in visible: NSRect, gap: CGFloat = 8) -> NSPoint {
        var y = mouse.y - size.height - gap
        if y < visible.minY {
            y = mouse.y + gap
        }
        let x = min(max(mouse.x - size.width / 2, visible.minX), visible.maxX - size.width)
        y = min(max(y, visible.minY), visible.maxY - size.height)
        return NSPoint(x: x, y: y)
    }

    func dismiss() {
        cleanupMonitor()

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.orderOut(nil)
        })
    }

    override func orderOut(_ sender: Any?) {
        cleanupMonitor()
        super.orderOut(sender)
    }

    private func cleanupMonitor() {
        if let monitor = escapeMonitor {
            NSEvent.removeMonitor(monitor)
            escapeMonitor = nil
        }
    }

    // MARK: - Key Handling

    override func cancelOperation(_ sender: Any?) {
        dismiss()
    }

    override var canBecomeKey: Bool { true }
}
