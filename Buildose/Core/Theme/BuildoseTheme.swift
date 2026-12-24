import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Buildose Design System — Architectural Stone & Terracotta Orange
/// Calibrated for iOS Human Interface Guidelines with automatic Light/Dark adaptation
/// and SF Pro / tabular numerals for crisp Dynamic Type support.
enum BuildoseColor {
    // Brand & Accent
    static let terracotta = Color(hex: 0xF26323)
    static let signalOrange = Color.dynamic(light: 0xAB3505, dark: 0xF26323)
    static let signalOrangeHover = Color.dynamic(light: 0xF26323, dark: 0xFF7A3F)
    static let accentSoft = Color.dynamic(light: 0xFFDBD0, dark: 0x5B1D05)
    static let accentText = Color.dynamic(light: 0x390B00, dark: 0xFFDBD0)

    // Surfaces (Apple semantic grouped/system surfaces prioritized for HIG & Increase Contrast)
    static let paper = Color.dynamic(light: 0xFAF9F7, dark: 0x000000)
    static let cardSurface = Color.dynamic(light: 0xFFFFFF, dark: 0x1C1C1E)
    static let surfaceLow = Color.dynamic(light: 0xF4F2EE, dark: 0x2C2C2E)
    static let stone = Color.dynamic(light: 0xECEAE4, dark: 0x2C2C2E)
    static let surfaceHigh = Color.dynamic(light: 0xE4E0D8, dark: 0x3A3A3C)
    static let hairline = Color.dynamic(light: 0xC6C2BA, dark: 0x38383A)
    static let borderControl = Color.dynamic(light: 0x7D7874, dark: 0x636366)

    // Ink (high-contrast WCAG AA+ with pure white on dark backgrounds)
    static let ink = Color.dynamic(light: 0x141416, dark: 0xFFFFFF)
    static let inkSecondary = Color.dynamic(light: 0x3C3A37, dark: 0xE5E5EA)
    static let inkMuted = Color.dynamic(light: 0x56524F, dark: 0xAEAEB2)

    // Technical Spec Accent
    static let blueprintTeal = Color.dynamic(light: 0x0F766E, dark: 0x5EEAD4)
    static let blueprintTealSoft = Color.dynamic(light: 0xCCFBF1, dark: 0x115E59)

    // Semantic Status Feedback
    static let successContainer = Color.dynamic(light: 0xDCFCE7, dark: 0x14532D)
    static let onSuccessContainer = Color.dynamic(light: 0x166534, dark: 0xDCFCE7)
    static let warningContainer = Color.dynamic(light: 0xFEF9C3, dark: 0x713F12)
    static let onWarningContainer = Color.dynamic(light: 0x854D0E, dark: 0xFEF9C3)
    static let danger = Color.dynamic(light: 0xBA1A1A, dark: 0xF87171)
    static let dangerContainer = Color.dynamic(light: 0xFEE2E2, dark: 0x7F1D1D)
    static let onDangerContainer = Color.dynamic(light: 0x991B1B, dark: 0xFEE2E2)
    static let infoContainer = Color.dynamic(light: 0xE0F2FE, dark: 0x0C4A6E)
    static let onInfoContainer = Color.dynamic(light: 0x075985, dark: 0xE0F2FE)

    // Hero & Dark Band
    static let obsidian = Color(hex: 0x0E0E11)
    static let bandSurface = Color(hex: 0x1A1A1E)
    static let bandInk = Color(hex: 0xF4F4F5)
    static let bandMute = Color(hex: 0xA1A1AA)
}

enum BuildoseRadius {
    static let xs: CGFloat = 6
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 22
}

enum BuildoseSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }

    init?(hexString: String?) {
        guard let raw = hexString?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        let cleaned = raw.hasPrefix("#") ? String(raw.dropFirst()) : raw
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            return nil
        }
        self.init(hex: value)
    }

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        #if canImport(UIKit)
        return Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: 1.0
            )
        })
        #else
        return Color(hex: light)
        #endif
    }
}

enum BuildoseHaptics {
    static func selection() {
        #if canImport(UIKit)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: style).impactOccurred()
        #endif
    }

    static func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(type)
        #endif
    }
}
