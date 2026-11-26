// Design tokens adapted from InDraft (https://github.com/addison-w/InDraft), MIT License, Copyright (c) addison-w.

import AppKit
import SwiftUI

enum Theme {
    private static func adaptive(light: UInt32, lightAlpha: CGFloat = 1, dark: UInt32, darkAlpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .vibrantDark]) != nil
            let hex = isDark ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: isDark ? darkAlpha : lightAlpha
            )
        })
    }

    enum Colors {
        static let background = adaptive(light: 0xFAF9F6, dark: 0x111311)
        static let cardBackground = adaptive(light: 0xFFFFFF, dark: 0x1A1C1A)
        static let cardBorder = adaptive(light: 0xAFB3AE, lightAlpha: 0.15, dark: 0x4A4D4A, darkAlpha: 0.4)
        static let textPrimary = adaptive(light: 0x2F3430, dark: 0xE8E8E4)
        static let textSecondary = adaptive(light: 0x5C605C, dark: 0x9EA29E)
        static let textTertiary = adaptive(light: 0x777C77, dark: 0x6E726E)
        static let accent = adaptive(light: 0x51616B, dark: 0x8AACB8)
        static let accentContainer = adaptive(light: 0xD3E5F0, dark: 0x1A2A32)
        static let error = adaptive(light: 0x9F403D, dark: 0xD4645F)
        static let statusGood = adaptive(light: 0x346538, dark: 0x5AAF66)
        static let surfaceContainerHigh = adaptive(light: 0xE6E9E4, dark: 0x2A2C2A)
        static let surfaceContainerLow = adaptive(light: 0xF4F4F0, dark: 0x222422)
        static let primary = adaptive(light: 0x5A5F62, dark: 0x6A7074)
        static let onPrimary = adaptive(light: 0xF4F8FC, dark: 0xF4F8FC)
        static let diffInsertedBg = adaptive(light: 0xD4EDDA, dark: 0x1A2E1A)
        static let diffInsertedText = adaptive(light: 0x1B5E20, dark: 0x5AAF66)
        static let diffRemovedText = adaptive(light: 0x9F2F2D, dark: 0xD4645F)
    }

    enum Typography {
        static func sectionTitle(_ size: CGFloat = 16) -> Font { .system(size: size, design: .rounded).weight(.light) }
        static func body(_ size: CGFloat = 13) -> Font { .system(size: size, design: .rounded) }
        static func label(_ size: CGFloat = 11) -> Font { .system(size: size, design: .rounded).weight(.medium) }
        static func mono(_ size: CGFloat = 11) -> Font { .system(size: size, design: .monospaced) }
        static func caption(_ size: CGFloat = 10) -> Font { .system(size: size, design: .rounded).weight(.light) }
        static func allCaps(_ size: CGFloat = 10) -> Font { .system(size: size, design: .rounded).weight(.medium) }
        static func brand(_ size: CGFloat = 15) -> Font { .system(size: size, design: .rounded).weight(.semibold) }
    }

    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
    }

    enum Radius {
        static let sm: CGFloat = 4
        static let md: CGFloat = 8
        static let lg: CGFloat = 12
    }

    enum Motion {
        static let quick: Animation = .easeOut(duration: 0.12)
        static let standard: Animation = .easeOut(duration: 0.2)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Typography.label(12))
            .foregroundColor(Theme.Colors.onPrimary)
            .padding(.horizontal, Theme.Spacing.lg)
            .padding(.vertical, Theme.Spacing.sm)
            .background(Theme.Colors.primary)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md))
            .opacity(configuration.isPressed ? 0.8 : 1.0)
    }
}

struct OutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.Typography.label(12))
            .foregroundColor(Theme.Colors.textPrimary)
            .padding(.horizontal, Theme.Spacing.lg)
            .padding(.vertical, Theme.Spacing.sm)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.md)
                    .stroke(Theme.Colors.cardBorder, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1.0)
    }
}

extension View {
    /// The input "trough" from InDraft: a tonal well with a ghost border only while focused.
    func trough(focused: Bool) -> some View {
        background(
            RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                .fill(Theme.Colors.surfaceContainerLow)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                .strokeBorder(Theme.Colors.primary.opacity(focused ? 0.4 : 0), lineWidth: 1)
        )
        .animation(Theme.Motion.quick, value: focused)
    }

    func card() -> some View {
        background(
            RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                .fill(Theme.Colors.cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous)
                .strokeBorder(Theme.Colors.cardBorder, lineWidth: 1)
        )
    }
}

enum PromptIcon {
    /// Picks an SF Symbol from the prompt's name, the way InDraft matches icons to action names.
    static func symbol(for name: String) -> String {
        let name = name.lowercased()
        let table: [([String], String)] = [
            (["translate", "english", "japanese", "jp-en", "en-jp", "翻訳", "英訳", "和訳"], "globe"),
            (["grammar", "fix", "typo", "proofread", "添削", "校正"], "text.badge.checkmark"),
            (["business", "formal", "professional", "polite", "丁寧", "敬語"], "briefcase"),
            (["casual", "friendly", "chat", "カジュアル"], "bubble.left.and.bubble.right"),
            (["short", "concise", "summar", "tl;dr", "要約", "短く"], "text.append"),
            (["expand", "elaborate", "longer", "詳しく"], "arrow.up.left.and.arrow.down.right"),
            (["rewrite", "rephrase", "improve", "clarity", "書き直"], "pencil.line"),
            (["simple", "eli5", "easy", "やさし"], "lightbulb"),
            (["code", "commit", "pr ", "review"], "chevron.left.forwardslash.chevron.right"),
            (["mail", "email", "slack", "reply", "返信"], "envelope"),
        ]
        return table.first { keys, _ in keys.contains { name.contains($0) } }?.1 ?? "sparkle"
    }
}
