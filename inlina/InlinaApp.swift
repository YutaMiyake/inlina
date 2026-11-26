import SwiftUI
import KeyboardShortcuts
import ApplicationServices

@main
struct InlinaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            SettingsView()
        }
        
        MenuBarExtra {
            MenuBarView()
        } label: {
            Image(systemName: "sparkles")
        }
    }
}

struct MenuBarView: View {
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Button("Open Inlina") {
            if let appDelegate = NSApp.delegate as? AppDelegate {
                appDelegate.activateInlina()
            }
        }

        Button("Settings...") {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            openSettings()
        }

        Divider()
        
        Button("Quit") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Don't restore windows (e.g. Settings) from the previous run.
        UserDefaults.standard.register(defaults: ["NSQuitAlwaysKeepsWindows": false])
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApplication.shared.setActivationPolicy(.accessory)

        // Close any window the system restored from the previous session.
        DispatchQueue.main.async {
            for window in NSApp.windows where window.styleMask.contains(.titled) {
                window.close()
            }
        }

        setupStatusItem()
        setupKeyboardShortcut()
        logAccessibilityStatus()
    }

    // MARK: - Status Item

    private func setupStatusItem() {
        // Status item is now handled by MenuBarExtra in SwiftUI
        // This method is kept for backward compatibility if needed
    }

    // MARK: - Keyboard Shortcut

    private func setupKeyboardShortcut() {
        KeyboardShortcuts.onKeyUp(for: .activateInlina) { [weak self] in
            self?.activateInlina()
        }
    }

    // MARK: - Accessibility

    private func logAccessibilityStatus() {
        // No prompt at launch — use Settings > General > Request Permission instead.
        if !AXIsProcessTrusted() {
            print("inlina: Accessibility permission not yet granted. Please enable it in System Settings > Privacy & Security > Accessibility.")
        }
    }

    // MARK: - Actions

    private var currentPanel: FloatingPanel?
    private var sourceApp: NSRunningApplication?
    private var sourceElement: AXUIElement?

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // The menu bar icon can be hidden behind the notch, so relaunching the app is the fallback way in.
        activateInlina()
        return false
    }

    @objc func activateInlina() {
        sourceApp = NSWorkspace.shared.frontmostApplication

        // Capture before showing any UI, while the source app still has focus and selection.
        let selection = TextBridge.captureSelection()
        sourceElement = selection.element

        currentPanel?.orderOut(nil)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self else { return }
            let panel = FloatingPanel(selectedText: selection.text)
            panel.onResult = { [weak self] result in
                self?.replaceSelectedText(with: result)
            }
            panel.show()
            self.currentPanel = panel
        }
    }

    func replaceSelectedText(with newText: String) {
        // Hide without animation so the panel releases focus before the source app takes it back.
        currentPanel?.orderOut(nil)
        currentPanel = nil

        let app = sourceApp
        TextBridge.replace(
            with: newText,
            in: sourceElement,
            activate: {
                NSApp.hide(nil)
                app?.activate()
            },
            completion: { [weak self] _ in
                self?.sourceElement = nil
            }
        )
    }
}
