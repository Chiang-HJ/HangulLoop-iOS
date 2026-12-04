import SwiftUI
import UIKit

enum AppThemeKind: String, CaseIterable, Identifiable, Codable {
    case hanjiCream = "韓紙米白"
    case seoulMidnight = "深夜低藍光"
    case cleanDaylight = "清爽日間"

    var id: String { rawValue }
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
            return AppThemePalette(
                kind: .hanjiCream,
                background: Color(red: 0xF7/255.0, green: 0xF1/255.0, blue: 0xE5/255.0),
                card: Color(red: 0xFF/255.0, green: 0xFD/255.0, blue: 0xF8/255.0),
                cardAlt: Color(red: 0xEF/255.0, green: 0xE6/255.0, blue: 0xD5/255.0),
                border: Color(red: 0xE4/255.0, green: 0xD8/255.0, blue: 0xC1/255.0),
                textPrimary: Color(red: 0x23/255.0, green: 0x20/255.0, blue: 0x1C/255.0),
                textSecondary: Color(red: 0x7B/255.0, green: 0x71/255.0, blue: 0x63/255.0),
                primary: Color(red: 0x1E/255.0, green: 0x5F/255.0, blue: 0x74/255.0),
                accent: Color(red: 0xC8/255.0, green: 0x4B/255.0, blue: 0x31/255.0),
                chipBackground: Color(red: 0xEA/255.0, green: 0xE0/255.0, blue: 0xCE/255.0),
                success: Color(red: 0x2E/255.0, green: 0x7D/255.0, blue: 0x5B/255.0),
                warning: Color(red: 0xC8/255.0, green: 0x7A/255.0, blue: 0x19/255.0),
                danger: Color(red: 0xB8/255.0, green: 0x3A/255.0, blue: 0x3A/255.0),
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
