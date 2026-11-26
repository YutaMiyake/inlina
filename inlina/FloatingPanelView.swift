import SwiftUI

struct FloatingPanelView: View {
    let selectedText: String?
    let onResult: (String) -> Void
    let onDismiss: () -> Void

    @State private var query: String = ""
    @State private var sourceText: String
    @State private var isLoading = false
    @State private var result: String?
    @State private var errorMessage: String?
    @State private var runningPrompt: CustomPrompt?
    @State private var highlighted = 0
    @State private var hovered: CustomPrompt.ID?
    @State private var showsChanges = true
    @FocusState private var focus: Field?
    @ObservedObject private var settings = SettingsStore.shared
    @Environment(\.openSettings) private var openSettings

    private enum Field {
        case source
        case search
    }

    private static let width: CGFloat = 520
    private static let rowHeight: CGFloat = 34
    private static let maxVisibleRows = 7

    init(selectedText: String?, onResult: @escaping (String) -> Void, onDismiss: @escaping () -> Void) {
        self.selectedText = selectedText
        self.onResult = onResult
        self.onDismiss = onDismiss
        _sourceText = State(initialValue: selectedText ?? "")
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            Group {
                if let result {
                    resultSection(result)
                } else if isLoading {
                    loadingSection
                } else {
                    composeSection
                }
            }
            .padding(.horizontal, Theme.Spacing.lg)
            .padding(.bottom, Theme.Spacing.lg)
        }
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.Colors.background)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous)
                .strokeBorder(Theme.Colors.cardBorder, lineWidth: 1)
        )
        .onExitCommand { onDismiss() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Theme.Spacing.md) {
            Text("inlina")
                .font(Theme.Typography.brand(14))
                .tracking(0.5)
                .foregroundColor(Theme.Colors.textPrimary)

            Spacer()

            iconButton("gearshape", help: "Settings") { openSettingsWindow() }
            iconButton("xmark", help: "Close (esc)") { onDismiss() }
        }
        .padding(.horizontal, Theme.Spacing.lg)
        .padding(.top, Theme.Spacing.md)
        .padding(.bottom, Theme.Spacing.sm)
    }

    private func iconButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.Colors.textTertiary)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(Theme.Typography.allCaps())
            .tracking(1.2)
            .foregroundColor(Theme.Colors.textTertiary)
    }

    // MARK: - Compose

    private var composeSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                sectionLabel("TEXT")
                sourceEditor
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                sectionLabel("PROMPT")
                searchField
                promptList
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                focus = sourceText.isEmpty ? .source : .search
            }
        }
    }

    private var sourceEditor: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $sourceText)
                .font(Theme.Typography.body())
                .foregroundColor(Theme.Colors.textPrimary)
                .scrollContentBackground(.hidden)
                .focused($focus, equals: .source)
                .padding(.horizontal, Theme.Spacing.xs)
                .padding(.vertical, Theme.Spacing.xs)

            if sourceText.isEmpty {
                Text("Type or paste the text to process")
                    .font(Theme.Typography.body())
                    .foregroundColor(Theme.Colors.textTertiary)
                    .padding(.horizontal, Theme.Spacing.sm + 1)
                    .padding(.vertical, Theme.Spacing.xs + 1)
                    .allowsHitTesting(false)
            }
        }
        .frame(height: 76)
        .trough(focused: focus == .source)
    }

    private var searchField: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.Colors.textTertiary)

            TextField("Search prompts", text: $query)
                .textFieldStyle(.plain)
                .font(Theme.Typography.body())
                .foregroundColor(Theme.Colors.textPrimary)
                .focused($focus, equals: .search)
                .onSubmit { runHighlighted() }
                .onKeyPress(.downArrow) { moveHighlight(by: 1) }
                .onKeyPress(.upArrow) { moveHighlight(by: -1) }
                .onChange(of: query) { highlighted = 0 }
        }
        .padding(.horizontal, Theme.Spacing.md)
        .padding(.vertical, Theme.Spacing.sm)
        .trough(focused: focus == .search)
    }

    @ViewBuilder
    private var promptList: some View {
        if settings.customPrompts.isEmpty {
            emptyState(message: "No prompts yet") {
                Button("Add prompts in Settings") { openSettingsWindow() }
                    .buttonStyle(OutlineButtonStyle())
            }
        } else if filteredPrompts.isEmpty {
            emptyState(message: "No matching prompts") { EmptyView() }
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(Array(filteredPrompts.enumerated()), id: \.element.id) { index, prompt in
                            promptRow(prompt, isHighlighted: index == highlighted)
                                .id(prompt.id)
                        }
                    }
                }
                .frame(height: listHeight)
                .onChange(of: highlighted) {
                    if filteredPrompts.indices.contains(highlighted) {
                        proxy.scrollTo(filteredPrompts[highlighted].id)
                    }
                }
            }
        }
    }

    private var listHeight: CGFloat {
        let rows = min(filteredPrompts.count, Self.maxVisibleRows)
        return CGFloat(rows) * Self.rowHeight + CGFloat(max(rows - 1, 0)) * 2
    }

    private func promptRow(_ prompt: CustomPrompt, isHighlighted: Bool) -> some View {
        Button {
            run(prompt)
        } label: {
            HStack(spacing: Theme.Spacing.md) {
                Image(systemName: PromptIcon.symbol(for: prompt.name))
                    .font(.system(size: 13))
                    .foregroundColor(isHighlighted ? Theme.Colors.accent : Theme.Colors.textSecondary)
                    .frame(width: 18)

                Text(prompt.name.isEmpty ? "Untitled" : prompt.name)
                    .font(Theme.Typography.body())
                    .foregroundColor(Theme.Colors.textPrimary)
                    .lineLimit(1)

                Spacer()

                if isHighlighted {
                    Text("↩")
                        .font(Theme.Typography.mono())
                        .foregroundColor(Theme.Colors.textTertiary)
                }
            }
            .padding(.horizontal, Theme.Spacing.md)
            .frame(height: Self.rowHeight)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .fill(rowBackground(prompt, isHighlighted: isHighlighted))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 ? prompt.id : (hovered == prompt.id ? nil : hovered) }
    }

    private func rowBackground(_ prompt: CustomPrompt, isHighlighted: Bool) -> Color {
        if isHighlighted { return Theme.Colors.accentContainer }
        if hovered == prompt.id { return Theme.Colors.surfaceContainerHigh }
        return .clear
    }

    private func emptyState<Accessory: View>(message: String, @ViewBuilder accessory: () -> Accessory) -> some View {
        VStack(spacing: Theme.Spacing.md) {
            Text(message)
                .font(Theme.Typography.body(12))
                .foregroundColor(Theme.Colors.textTertiary)
            accessory()
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.xl)
    }

    // MARK: - Loading

    private var loadingSection: some View {
        VStack(spacing: Theme.Spacing.md) {
            ProgressView()
                .controlSize(.small)
            Text(runningPrompt.map { "Running \($0.name)" } ?? "Running")
                .font(Theme.Typography.body(12))
                .foregroundColor(Theme.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.xl * 2)
        .transition(.opacity)
    }

    // MARK: - Result

    private func resultSection(_ text: String) -> some View {
        let segments = WordDiff.diff(sourceText, text)
        let canShowChanges = Self.isEdit(segments)

        return VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            HStack(spacing: Theme.Spacing.sm) {
                sectionLabel("RESULT")
                if let runningPrompt {
                    Text(runningPrompt.name)
                        .font(Theme.Typography.label())
                        .foregroundColor(Theme.Colors.accent)
                        .padding(.horizontal, Theme.Spacing.sm)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.Colors.accentContainer))
                }
                Spacer()
                if canShowChanges {
                    viewToggle
                }
            }

            ScrollView {
                Group {
                    if canShowChanges && showsChanges {
                        Text(Self.attributedDiff(segments))
                    } else {
                        Text(text)
                    }
                }
                .font(Theme.Typography.body())
                .foregroundColor(Theme.Colors.textPrimary)
                .lineSpacing(3)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Spacing.md)
            }
            .frame(minHeight: 60, maxHeight: 240)
            .fixedSize(horizontal: false, vertical: true)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .fill(Theme.Colors.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                    .strokeBorder(Theme.Colors.cardBorder, lineWidth: 1)
            )

            HStack(spacing: Theme.Spacing.sm) {
                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .font(Theme.Typography.body(11))
                        .foregroundColor(Theme.Colors.error)
                        .lineLimit(2)
                }

                Spacer()

                Button("Back") { resetState() }
                    .buttonStyle(OutlineButtonStyle())

                Button("Copy") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
                .buttonStyle(OutlineButtonStyle())

                if errorMessage == nil {
                    Button {
                        onResult(text)
                    } label: {
                        HStack(spacing: Theme.Spacing.xs) {
                            Text("Replace")
                            Text("⌘↩").font(Theme.Typography.mono(10)).opacity(0.7)
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .keyboardShortcut(.return, modifiers: .command)
                }
            }
        }
        .transition(.opacity)
    }

    private var viewToggle: some View {
        HStack(spacing: 2) {
            toggleButton("Changes", isOn: showsChanges) { showsChanges = true }
            toggleButton("Result", isOn: !showsChanges) { showsChanges = false }
        }
        .padding(2)
        .background(Capsule().fill(Theme.Colors.surfaceContainerLow))
    }

    private func toggleButton(_ title: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.Typography.label())
                .foregroundColor(isOn ? Theme.Colors.textPrimary : Theme.Colors.textTertiary)
                .padding(.horizontal, Theme.Spacing.sm)
                .padding(.vertical, 3)
                .background(Capsule().fill(isOn ? Theme.Colors.cardBackground : .clear))
        }
        .buttonStyle(.plain)
    }

    /// A diff only reads well when most of the text survived; a translation is mostly removals and insertions.
    static func isEdit(_ segments: [DiffSegment]) -> Bool {
        let kept = segments.filter { $0.kind == .unchanged }.reduce(0) { $0 + $1.text.count }
        let total = segments.reduce(0) { $0 + $1.text.count }
        return total > 0 && kept < total && Double(kept) / Double(total) >= 0.4
    }

    private static func attributedDiff(_ segments: [DiffSegment]) -> AttributedString {
        segments.reduce(into: AttributedString()) { output, segment in
            var piece = AttributedString(segment.text)
            switch segment.kind {
            case .unchanged:
                break
            case .removed:
                piece.foregroundColor = Theme.Colors.diffRemovedText
                piece.strikethroughStyle = .single
            case .inserted:
                piece.foregroundColor = Theme.Colors.diffInsertedText
                piece.backgroundColor = Theme.Colors.diffInsertedBg
            }
            output.append(piece)
        }
    }

    // MARK: - Actions

    private var filteredPrompts: [CustomPrompt] {
        let trimmed = query.trimmingCharacters(in: .whitespaces).lowercased()
        let needle = trimmed.hasPrefix("/") ? String(trimmed.dropFirst()) : trimmed
        guard !needle.isEmpty else { return settings.customPrompts }
        return settings.customPrompts.filter { $0.name.lowercased().contains(needle) }
    }

    private func moveHighlight(by delta: Int) -> KeyPress.Result {
        guard !filteredPrompts.isEmpty else { return .ignored }
        highlighted = min(max(highlighted + delta, 0), filteredPrompts.count - 1)
        return .handled
    }

    private func runHighlighted() {
        if filteredPrompts.indices.contains(highlighted) {
            run(filteredPrompts[highlighted])
        }
    }

    private func openSettingsWindow() {
        onDismiss()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        openSettings()
    }

    private func run(_ prompt: CustomPrompt) {
        let text = sourceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            focus = .source
            return
        }

        withAnimation(Theme.Motion.standard) {
            runningPrompt = prompt
            isLoading = true
            errorMessage = nil
            result = nil
            showsChanges = true
        }

        Task {
            do {
                let output = try await AIService.shared.process(text: text, action: .custom(prompt.prompt))
                withAnimation(Theme.Motion.standard) {
                    result = output
                    isLoading = false
                }
            } catch {
                withAnimation(Theme.Motion.standard) {
                    errorMessage = error.localizedDescription
                    result = ""
                    isLoading = false
                }
            }
        }
    }

    private func resetState() {
        withAnimation(Theme.Motion.standard) {
            result = nil
            errorMessage = nil
            runningPrompt = nil
            isLoading = false
        }
        focus = .search
    }
}
