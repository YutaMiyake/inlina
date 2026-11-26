import SwiftUI
import KeyboardShortcuts
import ApplicationServices
import ServiceManagement

private enum SettingsTab: String, CaseIterable, Identifiable {
    case general = "General"
    case shortcuts = "Shortcuts"
    case prompts = "Prompts"
    case about = "About"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .general: return "gearshape"
        case .shortcuts: return "command"
        case .prompts: return "text.bubble"
        case .about: return "info.circle"
        }
    }
}

struct SettingsView: View {
    @State private var selectedTab: SettingsTab = .general
    @State private var hoveredTab: SettingsTab?

    var body: some View {
        HStack(spacing: 0) {
            sidebar

            Rectangle()
                .fill(Theme.Colors.cardBorder)
                .frame(width: 1)

            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: 720, height: 520)
        .background(Theme.Colors.background)
        .background(WindowChromeFixer())
        .onDisappear {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Text("inlina")
                    .font(Theme.Typography.brand(15))
                    .tracking(0.5)
                    .foregroundColor(Theme.Colors.textPrimary)
                Text("SETTINGS")
                    .font(Theme.Typography.allCaps(9))
                    .tracking(1)
                    .foregroundColor(Theme.Colors.textTertiary)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.top, Theme.Spacing.lg)
            .padding(.bottom, Theme.Spacing.xl)

            VStack(spacing: 2) {
                ForEach(SettingsTab.allCases) { tab in
                    sidebarItem(tab)
                }
            }

            Spacer()

            Text("v\(AppInfo.version)")
                .font(Theme.Typography.mono(9))
                .foregroundColor(Theme.Colors.textTertiary)
                .padding(.horizontal, Theme.Spacing.xl)
                .padding(.bottom, Theme.Spacing.md)
        }
        .frame(width: 190)
    }

    private func sidebarItem(_ tab: SettingsTab) -> some View {
        let isSelected = selectedTab == tab
        return Button {
            selectedTab = tab
        } label: {
            HStack(spacing: Theme.Spacing.md) {
                Image(systemName: tab.symbol)
                    .font(.system(size: 12))
                    .foregroundColor(isSelected ? Theme.Colors.textPrimary : Theme.Colors.textTertiary)
                    .frame(width: 16)
                Text(tab.rawValue)
                    .font(Theme.Typography.body())
                    .fontWeight(isSelected ? .medium : .regular)
                    .foregroundColor(isSelected ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
            }
            .padding(.horizontal, Theme.Spacing.lg)
            .padding(.vertical, Theme.Spacing.sm + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.sm)
                    .fill(isSelected
                        ? Theme.Colors.surfaceContainerLow
                        : hoveredTab == tab ? Theme.Colors.surfaceContainerLow.opacity(0.5) : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered in
            withAnimation(Theme.Motion.quick) {
                hoveredTab = isHovered ? tab : (hoveredTab == tab ? nil : hoveredTab)
            }
        }
        .padding(.horizontal, Theme.Spacing.md)
    }

    @ViewBuilder
    private var detail: some View {
        switch selectedTab {
        case .general: GeneralSettingsTab()
        case .shortcuts: ShortcutsSettingsTab()
        case .prompts: PromptsSettingsTab()
        case .about: AboutSettingsTab()
        }
    }
}

/// SwiftUI gives the Settings window a full-size content view, which puts the sidebar over the traffic lights.
private struct WindowChromeFixer: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            window.styleMask.remove(.fullSizeContentView)
            window.titlebarAppearsTransparent = true
            window.backgroundColor = NSColor(Theme.Colors.background)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

private enum AppInfo {
    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
    }
}

// MARK: - Building blocks

private struct PageTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 22, design: .rounded).weight(.light))
            .foregroundColor(Theme.Colors.textPrimary)
    }
}

private struct SectionHeader: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Theme.Typography.allCaps())
            .tracking(1)
            .foregroundColor(Theme.Colors.textTertiary)
            .padding(.top, Theme.Spacing.sm)
    }
}

private struct SettingsRow<Accessory: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder let accessory: () -> Accessory

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Spacing.lg) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(title)
                    .font(Theme.Typography.body(13))
                    .foregroundColor(Theme.Colors.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(Theme.Typography.caption(11))
                        .foregroundColor(Theme.Colors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: Theme.Spacing.lg)
            accessory()
        }
        .padding(.horizontal, Theme.Spacing.lg)
        .padding(.vertical, Theme.Spacing.md)
    }
}

private struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.Colors.cardBorder)
            .frame(height: 1)
            .padding(.horizontal, Theme.Spacing.lg)
    }
}

private struct StatusBadge: View {
    let text: String
    let isGood: Bool

    var body: some View {
        Text(text)
            .font(Theme.Typography.mono(10))
            .foregroundColor(isGood ? Theme.Colors.statusGood : Theme.Colors.error)
    }
}

/// A plain text field sitting in a trough, sized for the right-hand side of a settings row.
private struct TroughField: View {
    let placeholder: String
    @Binding var text: String
    var isSecure = false
    @FocusState private var isFocused: Bool

    var body: some View {
        Group {
            if isSecure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
                    .disableAutocorrection(true)
            }
        }
        .textFieldStyle(.plain)
        .font(Theme.Typography.body(12))
        .foregroundColor(Theme.Colors.textPrimary)
        .focused($isFocused)
        .padding(.horizontal, Theme.Spacing.sm + 2)
        .padding(.vertical, Theme.Spacing.xs + 2)
        .frame(width: 280)
        .trough(focused: isFocused)
    }
}

private struct SettingsPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                PageTitle(text: title)
                    .padding(.bottom, Theme.Spacing.sm)
                content()
            }
            .padding(Theme.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: - General Tab

private struct GeneralSettingsTab: View {
    @ObservedObject private var settings = SettingsStore.shared

    @State private var connectionTestResult: ConnectionTestResult?
    @State private var isTesting = false
    @State private var isAccessibilityTrusted = AXIsProcessTrusted()
    @State private var isLaunchAtLoginEnabled = SMAppService.mainApp.status == .enabled
    @State private var launchAtLoginError: String?

    private enum ConnectionTestResult {
        case success
        case failure(String)
    }

    var body: some View {
        SettingsPage(title: "General") {
            SectionHeader(text: "AI PROVIDER")
            VStack(spacing: 0) {
                SettingsRow(title: "Provider") {
                    Picker("", selection: $settings.provider) {
                        ForEach(AIProvider.allCases) { provider in
                            Text(provider.displayName).tag(provider)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 280, alignment: .trailing)
                }
                RowDivider()
                SettingsRow(title: "API key", subtitle: "Stored in the Keychain") {
                    TroughField(placeholder: "sk-…", text: $settings.apiKey, isSecure: true)
                }
                RowDivider()
                SettingsRow(title: "Model") {
                    TroughField(placeholder: settings.provider.defaultModel, text: $settings.model)
                }
                RowDivider()
                SettingsRow(title: "Base URL", subtitle: "Empty uses the default. Set it for LiteLLM, Azure OpenAI or a local LLM.") {
                    TroughField(placeholder: settings.provider.defaultBaseURL, text: $settings.baseURL)
                }
                RowDivider()
                SettingsRow(title: "Connection", subtitle: connectionSubtitle) {
                    HStack(spacing: Theme.Spacing.sm) {
                        if isTesting {
                            ProgressView().controlSize(.small)
                        } else if let connectionTestResult {
                            switch connectionTestResult {
                            case .success: StatusBadge(text: "ok", isGood: true)
                            case .failure: StatusBadge(text: "failed", isGood: false)
                            }
                        }
                        Button("Test", action: testConnection)
                            .buttonStyle(OutlineButtonStyle())
                            .disabled(settings.apiKey.isEmpty || isTesting)
                    }
                }
            }
            .card()

            SectionHeader(text: "SYSTEM")
            VStack(spacing: 0) {
                SettingsRow(title: "Launch at login", subtitle: launchAtLoginError) {
                    Toggle("", isOn: launchAtLoginBinding)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
                RowDivider()
                SettingsRow(
                    title: "Accessibility",
                    subtitle: "Reads the selected text and writes the result back."
                ) {
                    HStack(spacing: Theme.Spacing.md) {
                        if !isAccessibilityTrusted {
                            Button("Request", action: requestAccessibilityPermission)
                                .buttonStyle(OutlineButtonStyle())
                            Button("Open System Settings", action: openAccessibilitySettings)
                                .buttonStyle(.plain)
                                .font(Theme.Typography.label())
                                .foregroundColor(Theme.Colors.textSecondary)
                        }
                        StatusBadge(text: isAccessibilityTrusted ? "granted" : "not granted", isGood: isAccessibilityTrusted)
                    }
                }
            }
            .card()
        }
        .task {
            // Poll while the tab is visible; the view re-renders on change.
            while !Task.isCancelled {
                isAccessibilityTrusted = AXIsProcessTrusted()
                isLaunchAtLoginEnabled = SMAppService.mainApp.status == .enabled
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private var connectionSubtitle: String {
        if case .failure(let message) = connectionTestResult {
            return message
        }
        return "Sends a one-token request with the settings above."
    }

    // The system owns this state (it can also be changed in System Settings > Login Items),
    // so read it from SMAppService instead of persisting our own copy.
    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { isLaunchAtLoginEnabled },
            set: { newValue in
                do {
                    if newValue {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                    launchAtLoginError = nil
                } catch {
                    launchAtLoginError = error.localizedDescription
                }
                isLaunchAtLoginEnabled = SMAppService.mainApp.status == .enabled
            }
        )
    }

    private func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeRetainedValue() as String: true] as CFDictionary
        isAccessibilityTrusted = AXIsProcessTrustedWithOptions(options)
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    private func testConnection() {
        isTesting = true
        connectionTestResult = nil

        let baseURL = settings.effectiveBaseURL
        let apiKey = settings.apiKey
        let provider = settings.provider
        let model = settings.model

        Task {
            do {
                let result = try await performConnectionTest(
                    provider: provider,
                    baseURL: baseURL,
                    apiKey: apiKey,
                    model: model
                )
                await MainActor.run {
                    connectionTestResult = result
                    isTesting = false
                }
            } catch {
                await MainActor.run {
                    connectionTestResult = .failure(error.localizedDescription)
                    isTesting = false
                }
            }
        }
    }

    private func performConnectionTest(
        provider: AIProvider,
        baseURL: String,
        apiKey: String,
        model: String
    ) async throws -> ConnectionTestResult {
        let url: URL
        let request: URLRequest

        switch provider {
        case .openai:
            guard let endpoint = URL(string: "\(baseURL)/chat/completions") else {
                return .failure("Invalid base URL")
            }
            url = endpoint
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            let body: [String: Any] = [
                "model": model,
                "messages": [["role": "user", "content": "Hi"]],
                "max_tokens": 1
            ]
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            request = req

        case .anthropic:
            guard let endpoint = URL(string: "\(baseURL)/messages") else {
                return .failure("Invalid base URL")
            }
            url = endpoint
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            let body: [String: Any] = [
                "model": model,
                "messages": [["role": "user", "content": "Hi"]],
                "max_tokens": 1
            ]
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            request = req

        case .gemini:
            let urlString = "\(baseURL)/models/\(model):generateContent?key=\(apiKey)"
            guard let endpoint = URL(string: urlString) else {
                return .failure("Invalid base URL")
            }
            url = endpoint
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let body: [String: Any] = [
                "contents": [["parts": [["text": "Hi"]]]]
            ]
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
            request = req
        }

        let (_, response) = try await URLSession.shared.data(for: request)

        if let httpResponse = response as? HTTPURLResponse {
            if (200...299).contains(httpResponse.statusCode) {
                return .success
            } else {
                return .failure("HTTP \(httpResponse.statusCode)")
            }
        }

        return .failure("Unexpected response")
    }
}

// MARK: - Shortcuts Tab

private struct ShortcutsSettingsTab: View {
    var body: some View {
        SettingsPage(title: "Shortcuts") {
            VStack(spacing: 0) {
                SettingsRow(
                    title: "Open inlina",
                    subtitle: "Select text in any app, then press this to open the panel."
                ) {
                    KeyboardShortcuts.Recorder(for: .activateInlina)
                }
            }
            .card()

            SectionHeader(text: "IN THE PANEL")
            VStack(spacing: 0) {
                keyRow("Choose a prompt", keys: "↑ ↓")
                RowDivider()
                keyRow("Run the highlighted prompt", keys: "↩")
                RowDivider()
                keyRow("Replace the selection with the result", keys: "⌘ ↩")
                RowDivider()
                keyRow("Close", keys: "esc")
            }
            .card()
        }
    }

    private func keyRow(_ title: String, keys: String) -> some View {
        SettingsRow(title: title) {
            Text(keys)
                .font(Theme.Typography.mono(11))
                .foregroundColor(Theme.Colors.textSecondary)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: Theme.Radius.sm)
                        .fill(Theme.Colors.surfaceContainerLow)
                )
        }
    }
}

// MARK: - Prompts Tab

private struct PromptsSettingsTab: View {
    @ObservedObject private var settings = SettingsStore.shared
    @State private var selectedPromptID: UUID?
    @State private var hoveredPromptID: UUID?
    @FocusState private var focusedField: Field?

    private enum Field {
        case name
        case instructions
    }

    var body: some View {
        HStack(spacing: 0) {
            promptList
                .frame(width: 210)

            Rectangle()
                .fill(Theme.Colors.cardBorder)
                .frame(width: 1)

            editor
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .onAppear {
            if selectedPromptID == nil {
                selectedPromptID = settings.customPrompts.first?.id
            }
        }
    }

    private var promptList: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                PageTitle(text: "Prompts")
                Spacer()
                Button(action: addPrompt) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Theme.Colors.textSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Add prompt")
            }
            .padding(.horizontal, Theme.Spacing.lg)
            .padding(.top, Theme.Spacing.xl)
            .padding(.bottom, Theme.Spacing.md)

            if settings.customPrompts.isEmpty {
                Text("No prompts yet")
                    .font(Theme.Typography.body(12))
                    .foregroundColor(Theme.Colors.textTertiary)
                    .padding(.horizontal, Theme.Spacing.lg)
            }

            ScrollView {
                VStack(spacing: 2) {
                    ForEach(settings.customPrompts) { prompt in
                        promptRow(prompt)
                    }
                }
                .padding(.horizontal, Theme.Spacing.sm)
            }
        }
    }

    private func promptRow(_ prompt: CustomPrompt) -> some View {
        let isSelected = selectedPromptID == prompt.id
        return Button {
            selectedPromptID = prompt.id
        } label: {
            HStack(spacing: Theme.Spacing.sm) {
                Image(systemName: PromptIcon.symbol(for: prompt.name))
                    .font(.system(size: 12))
                    .foregroundColor(isSelected ? Theme.Colors.accent : Theme.Colors.textTertiary)
                    .frame(width: 16)
                Text(prompt.name.isEmpty ? "Untitled" : prompt.name)
                    .font(Theme.Typography.body())
                    .foregroundColor(prompt.name.isEmpty ? Theme.Colors.textTertiary : Theme.Colors.textPrimary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, Theme.Spacing.sm)
            .padding(.vertical, Theme.Spacing.sm)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.sm)
                    .fill(isSelected
                        ? Theme.Colors.accentContainer
                        : hoveredPromptID == prompt.id ? Theme.Colors.surfaceContainerLow : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hoveredPromptID = $0 ? prompt.id : (hoveredPromptID == prompt.id ? nil : hoveredPromptID) }
    }

    @ViewBuilder
    private var editor: some View {
        if let selectedID = selectedPromptID,
           let index = settings.customPrompts.firstIndex(where: { $0.id == selectedID }) {
            VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                SectionHeader(text: "NAME")
                TextField("e.g. Fix my English", text: $settings.customPrompts[index].name)
                    .textFieldStyle(.plain)
                    .font(Theme.Typography.body())
                    .foregroundColor(Theme.Colors.textPrimary)
                    .focused($focusedField, equals: .name)
                    .padding(.horizontal, Theme.Spacing.sm + 2)
                    .padding(.vertical, Theme.Spacing.sm)
                    .trough(focused: focusedField == .name)

                SectionHeader(text: "INSTRUCTIONS")
                TextEditor(text: $settings.customPrompts[index].prompt)
                    .font(Theme.Typography.body())
                    .foregroundColor(Theme.Colors.textPrimary)
                    .scrollContentBackground(.hidden)
                    .focused($focusedField, equals: .instructions)
                    .padding(Theme.Spacing.sm)
                    .frame(maxHeight: .infinity)
                    .trough(focused: focusedField == .instructions)

                HStack {
                    Text("Sent as the instruction, after inlina's rules for returning only the transformed text.")
                        .font(Theme.Typography.caption(11))
                        .foregroundColor(Theme.Colors.textSecondary)
                    Spacer()
                    Button("Delete") { removePrompt(selectedID) }
                        .buttonStyle(.plain)
                        .font(Theme.Typography.label())
                        .foregroundColor(Theme.Colors.error)
                }
            }
            .padding(Theme.Spacing.xl)
        } else {
            VStack(spacing: Theme.Spacing.md) {
                Text("Select a prompt or add a new one")
                    .font(Theme.Typography.body(12))
                    .foregroundColor(Theme.Colors.textTertiary)
                Button("Add prompt", action: addPrompt)
                    .buttonStyle(OutlineButtonStyle())
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func addPrompt() {
        let newPrompt = CustomPrompt(name: "", prompt: "")
        settings.customPrompts.append(newPrompt)
        selectedPromptID = newPrompt.id
        focusedField = .name
    }

    private func removePrompt(_ id: UUID) {
        guard let index = settings.customPrompts.firstIndex(where: { $0.id == id }) else { return }
        settings.customPrompts.remove(at: index)
        let next = min(index, settings.customPrompts.count - 1)
        selectedPromptID = settings.customPrompts.indices.contains(next) ? settings.customPrompts[next].id : nil
    }
}

// MARK: - About Tab

private struct AboutSettingsTab: View {
    var body: some View {
        VStack(spacing: Theme.Spacing.md) {
            Spacer()
            Image(systemName: "sparkles")
                .font(.system(size: 36, weight: .light))
                .foregroundColor(Theme.Colors.accent)
            Text("inlina")
                .font(.system(size: 28, design: .rounded).weight(.light))
                .tracking(1)
                .foregroundColor(Theme.Colors.textPrimary)
            Text("v\(AppInfo.version)")
                .font(Theme.Typography.mono(11))
                .foregroundColor(Theme.Colors.textTertiary)
            Text("AI text transforms, right where you type.")
                .font(Theme.Typography.body())
                .foregroundColor(Theme.Colors.textSecondary)
            Spacer()
            Text("Design tokens adapted from InDraft (MIT).")
                .font(Theme.Typography.caption(10))
                .foregroundColor(Theme.Colors.textTertiary)
                .padding(.bottom, Theme.Spacing.lg)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
