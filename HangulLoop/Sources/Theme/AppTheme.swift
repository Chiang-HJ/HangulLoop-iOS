import SwiftUI
import UIKit

enum AppThemeKind: String, CaseIterable, Identifiable, Codable {
    case hanjiCream = "韓紙米白"
    case seoulMidnight = "深夜低藍光"
    case cleanDaylight = "清爽日間"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .hanjiCream: return "韓紙米白 · 首爾刊物風"
        case .seoulMidnight: return "深夜低藍光"
        case .cleanDaylight: return "清爽日間"
        }
    }
}

struct AppThemePalette {
    let kind: AppThemeKind
    let background: Color
    let card: Color
    let cardAlt: Color
    let border: Color
    let textPrimary: Color
    let textSecondary: Color
    let primary: Color
    let accent: Color
    let chipBackground: Color
    let success: Color
    let warning: Color
    let danger: Color
    let preferredColorScheme: ColorScheme

    var uiBackground: UIColor { UIColor(background) }
    var uiCard: UIColor { UIColor(card) }
    var uiPrimary: UIColor { UIColor(primary) }
    var uiTextSecondary: UIColor { UIColor(textSecondary) }
    var uiBorder: UIColor { UIColor(border) }

    func levelColor(for level: String) -> Color {
        switch level {
        case "入門精選":
            return success
        case "初級":
            return primary
        case "中級":
            return warning
        case "高級":
            return accent
        case "自訂單字":
            return Color(red: 0.48, green: 0.36, blue: 0.62)
        default:
            return primary
        }
    }

    static func palette(for kind: AppThemeKind) -> AppThemePalette {
        switch kind {
        case .hanjiCream:
            // Option B — 首爾獨立刊物排版風 (Seoul Editorial)
            return AppThemePalette(
                kind: .hanjiCream,
                background: Color(red: 0xF4/255.0, green: 0xEF/255.0, blue: 0xE6/255.0),
                card: Color(red: 0xFB/255.0, green: 0xF8/255.0, blue: 0xF2/255.0),
                cardAlt: Color(red: 0xED/255.0, green: 0xE6/255.0, blue: 0xD8/255.0),
                border: Color(red: 0xD6/255.0, green: 0xCD/255.0, blue: 0xBE/255.0),
                textPrimary: Color(red: 0x1E/255.0, green: 0x1B/255.0, blue: 0x18/255.0),
                textSecondary: Color(red: 0x72/255.0, green: 0x6A/255.0, blue: 0x5E/255.0),
                primary: Color(red: 0xC2/255.0, green: 0x41/255.0, blue: 0x2D/255.0),
                accent: Color(red: 0x1E/255.0, green: 0x4D/255.0, blue: 0x5C/255.0),
                chipBackground: Color(red: 0xEA/255.0, green: 0xE2/255.0, blue: 0xD3/255.0),
                success: Color(red: 0x2D/255.0, green: 0x6A/255.0, blue: 0x4F/255.0),
                warning: Color(red: 0xB4/255.0, green: 0x53/255.0, blue: 0x09/255.0),
                danger: Color(red: 0x99/255.0, green: 0x1B/255.0, blue: 0x1B/255.0),
                preferredColorScheme: .light
            )

        case .seoulMidnight:
            return AppThemePalette(
                kind: .seoulMidnight,
                background: Color(red: 0x10/255.0, green: 0x14/255.0, blue: 0x1D/255.0),
                card: Color(red: 0x1A/255.0, green: 0x20/255.0, blue: 0x2E/255.0),
                cardAlt: Color(red: 0x24/255.0, green: 0x2C/255.0, blue: 0x3D/255.0),
                border: Color(red: 0x2E/255.0, green: 0x38/255.0, blue: 0x4D/255.0),
                textPrimary: Color(red: 0xF3/255.0, green: 0xF4/255.0, blue: 0xF6/255.0),
                textSecondary: Color(red: 0x9A/255.0, green: 0xA5/255.0, blue: 0xB8/255.0),
                primary: Color(red: 0x8B/255.0, green: 0x7B/255.0, blue: 0xFF/255.0),
                accent: Color(red: 0xF5/255.0, green: 0x9E/255.0, blue: 0x0B/255.0),
                chipBackground: Color(red: 0x27/255.0, green: 0x30/255.0, blue: 0x43/255.0),
                success: Color(red: 0x34/255.0, green: 0xD3/255.0, blue: 0x99/255.0),
                warning: Color(red: 0xF5/255.0, green: 0x9E/255.0, blue: 0x0B/255.0),
                danger: Color(red: 0xEF/255.0, green: 0x44/255.0, blue: 0x44/255.0),
                preferredColorScheme: .dark
            )

        case .cleanDaylight:
            return AppThemePalette(
                kind: .cleanDaylight,
                background: Color(red: 0xF4/255.0, green: 0xF7/255.0, blue: 0xFB/255.0),
                card: Color.white,
                cardAlt: Color(red: 0xEB/255.0, green: 0xF2/255.0, blue: 0xFA/255.0),
                border: Color(red: 0xDC/255.0, green: 0xE5/255.0, blue: 0xF2/255.0),
                textPrimary: Color(red: 0x19/255.0, green: 0x21/255.0, blue: 0x31/255.0),
                textSecondary: Color(red: 0x64/255.0, green: 0x74/255.0, blue: 0x8B/255.0),
                primary: Color(red: 0x0E/255.0, green: 0xA5/255.0, blue: 0xE9/255.0),
                accent: Color(red: 0xF9/255.0, green: 0x73/255.0, blue: 0x16/255.0),
                chipBackground: Color(red: 0xE2/255.0, green: 0xEC/255.0, blue: 0xF8/255.0),
                success: Color(red: 0x16/255.0, green: 0xA3/255.0, blue: 0x4A/255.0),
                warning: Color(red: 0xEA/255.0, green: 0x8A/255.0, blue: 0x15/255.0),
                danger: Color(red: 0xDC/255.0, green: 0x26/255.0, blue: 0x26/255.0),
                preferredColorScheme: .light
            )
        }
    }
}

// MARK: - Seoul Editorial Design System Helpers

extension AppThemePalette {
    var isEditorial: Bool { kind == .hanjiCream }

    var inkBorder: Color {
        isEditorial ? Color(red: 0x2A/255.0, green: 0x25/255.0, blue: 0x20/255.0) : border
    }

    var subtleRule: Color {
        isEditorial ? Color(red: 0x2A/255.0, green: 0x25/255.0, blue: 0x20/255.0).opacity(0.18) : border
    }

    var editorialShadowColor: Color {
        if isEditorial {
            return Color(red: 0x2A/255.0, green: 0x25/255.0, blue: 0x20/255.0)
        }
        return Color.black.opacity(preferredColorScheme == .dark ? 0.24 : 0.06)
    }

    var accentSoft: Color {
        isEditorial
            ? Color(red: 0xF9/255.0, green: 0xE4/255.0, blue: 0xDF/255.0)
            : primary.opacity(0.13)
    }

    var slateSoft: Color {
        isEditorial
            ? Color(red: 0xE4/255.0, green: 0xED/255.0, blue: 0xEF/255.0)
            : accent.opacity(0.13)
    }

    var successSoft: Color {
        isEditorial
            ? Color(red: 0xE1/255.0, green: 0xF0/255.0, blue: 0xE8/255.0)
            : success.opacity(0.14)
    }

    var warningSoft: Color {
        isEditorial
            ? Color(red: 0xFB/255.0, green: 0xEF/255.0, blue: 0xDB/255.0)
            : warning.opacity(0.14)
    }

    var cardLineWidth: CGFloat { isEditorial ? 1.5 : 1.0 }
    var tileLineWidth: CGFloat { isEditorial ? 1.25 : 1.0 }
    var heroCornerRadius: CGFloat { isEditorial ? 14 : 22 }
    var cardCornerRadius: CGFloat { isEditorial ? 12 : 16 }
    var tileRadius: CGFloat { isEditorial ? 10 : 12 }
    var controlCornerRadius: CGFloat { isEditorial ? 10 : 12 }

    func editorialHeadingFont(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: isEditorial ? .serif : .default)
    }

    func indexTagFont(size: CGFloat = 11, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

struct EditorialCardModifier: ViewModifier {
    let theme: AppThemePalette
    var cornerRadius: CGFloat? = nil
    var backgroundColor: Color? = nil
    var borderColor: Color? = nil
    var elevated: Bool = true

    func body(content: Content) -> some View {
        let radius = cornerRadius ?? theme.cardCornerRadius
        let bg = backgroundColor ?? theme.card
        let stroke = borderColor ?? theme.inkBorder
        let lineW = elevated ? theme.cardLineWidth : theme.tileLineWidth
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)

        return content
            .background(
                shape
                    .fill(bg)
                    .shadow(
                        color: elevated
                            ? theme.editorialShadowColor
                            : (theme.isEditorial ? Color.clear : theme.editorialShadowColor.opacity(0.6)),
                        radius: theme.isEditorial ? 0 : (elevated ? 8 : 2),
                        x: (theme.isEditorial && elevated) ? 3 : 0,
                        y: (theme.isEditorial && elevated) ? 3 : (elevated ? 3 : 1)
                    )
            )
            .overlay(shape.stroke(stroke, lineWidth: lineW))
    }
}

struct EditorialStampSurfaceModifier: ViewModifier {
    let theme: AppThemePalette
    var background: Color
    var foreground: Color = .white
    var cornerRadius: CGFloat = 12
    var showShadow: Bool = true

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return content
            .foregroundColor(foreground)
            .background(
                shape
                    .fill(background)
                    .shadow(
                        color: (theme.isEditorial && showShadow) ? theme.editorialShadowColor : Color.clear,
                        radius: 0,
                        x: (theme.isEditorial && showShadow) ? 2 : 0,
                        y: (theme.isEditorial && showShadow) ? 2 : 0
                    )
            )
            .overlay(
                shape.stroke(
                    theme.isEditorial ? theme.inkBorder : Color.clear,
                    lineWidth: theme.isEditorial ? 1.5 : 0
                )
            )
    }
}

struct EditorialTactileButtonStyle: ButtonStyle {
    var enabled: Bool = true
    var pressOffset: CGFloat = 1.5

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(
                x: (enabled && configuration.isPressed) ? pressOffset : 0,
                y: (enabled && configuration.isPressed) ? pressOffset : 0
            )
            .scaleEffect((!enabled && configuration.isPressed) ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

struct EditorialRuleDivider: View {
    let theme: AppThemePalette

    var body: some View {
        Rectangle()
            .fill(theme.subtleRule)
            .frame(height: 1)
    }
}

struct EditorialIssueBadge: View {
    let text: String
    let theme: AppThemePalette
    var tint: Color? = nil
    var softFill: Color? = nil

    var body: some View {
        let fg = tint ?? theme.primary
        let bg = softFill ?? theme.accentSoft
        return Text(text)
            .font(theme.indexTagFont(size: 11, weight: .bold))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(bg)
            )
            .foregroundColor(fg)
            .overlay(
                Capsule()
                    .stroke(theme.isEditorial ? fg.opacity(0.42) : Color.clear, lineWidth: 1)
            )
    }
}

extension View {
    func editorialCard(
        theme: AppThemePalette,
        cornerRadius: CGFloat? = nil,
        backgroundColor: Color? = nil,
        borderColor: Color? = nil,
        elevated: Bool = true
    ) -> some View {
        modifier(EditorialCardModifier(
            theme: theme,
            cornerRadius: cornerRadius,
            backgroundColor: backgroundColor,
            borderColor: borderColor,
            elevated: elevated
        ))
    }

    func editorialStampSurface(
        theme: AppThemePalette,
        background: Color,
        foreground: Color = .white,
        cornerRadius: CGFloat = 12,
        showShadow: Bool = true
    ) -> some View {
        modifier(EditorialStampSurfaceModifier(
            theme: theme,
            background: background,
            foreground: foreground,
            cornerRadius: cornerRadius,
            showShadow: showShadow
        ))
    }
}

// MARK: - Bundled Google Material Icons Vector Components

struct GoogleIcon: View {
    let name: String
    var size: CGFloat = 18
    var color: Color? = nil

    var body: some View {
        Image(name)
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundColor(color)
    }
}

struct GoogleIconLabel: View {
    let title: String
    let icon: String
    var size: CGFloat = 16
    var spacing: CGFloat = 6

    var body: some View {
        HStack(spacing: spacing) {
            GoogleIcon(name: icon, size: size)
            Text(title)
        }
    }
}

// MARK: - Tactile Haptics Helper

enum AppHaptics {
    static func lightTap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }
}
