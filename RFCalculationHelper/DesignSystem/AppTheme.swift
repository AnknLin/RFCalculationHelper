import SwiftUI
import UIKit

enum AppearancePreference: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "跟随系统"
        case .light: "浅色"
        case .dark: "深色"
        }
    }

    var icon: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon.stars"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum AppTheme {
    static let background = adaptive(
        light: rgb(255, 255, 255),
        dark: rgb(19, 15, 18)
    )

    static let surface = adaptive(
        light: rgb(255, 255, 255),
        dark: rgb(34, 26, 31)
    )

    static let elevatedSurface = adaptive(
        light: rgb(252, 240, 245),
        dark: rgb(45, 34, 40)
    )

    static let textPrimary = adaptive(
        light: rgb(43, 29, 37),
        dark: rgb(255, 247, 251)
    )

    static let textSecondary = adaptive(
        light: rgb(119, 99, 109),
        dark: rgb(196, 171, 183)
    )

    static let divider = adaptive(
        light: rgb(238, 221, 228),
        dark: rgb(67, 52, 59)
    )

    static let accent = adaptive(
        light: rgb(210, 55, 125),
        dark: rgb(255, 121, 177)
    )

    static let accentSoft = adaptive(
        light: rgb(252, 231, 240),
        dark: rgb(66, 34, 48)
    )

    static let accentPink = adaptive(
        light: rgb(224, 66, 142),
        dark: rgb(255, 137, 188)
    )

    static let accentPinkSoft = adaptive(
        light: rgb(255, 237, 245),
        dark: rgb(72, 32, 50)
    )

    static let violet = adaptive(
        light: rgb(139, 93, 153),
        dark: rgb(211, 157, 215)
    )

    static let uplink = adaptive(
        light: rgb(62, 106, 196),
        dark: rgb(126, 166, 255)
    )

    static let uplinkSoft = adaptive(
        light: rgb(233, 241, 255),
        dark: rgb(34, 44, 69)
    )

    static let downlink = adaptive(
        light: rgb(208, 55, 125),
        dark: rgb(255, 122, 178)
    )

    static let downlinkSoft = adaptive(
        light: rgb(255, 233, 242),
        dark: rgb(68, 33, 49)
    )

    static let warning = adaptive(
        light: rgb(160, 102, 24),
        dark: rgb(241, 190, 116)
    )

    static let warningSoft = adaptive(
        light: rgb(255, 246, 226),
        dark: rgb(59, 45, 30)
    )

    static let danger = adaptive(
        light: rgb(184, 46, 72),
        dark: rgb(255, 124, 146)
    )

    static let dangerSoft = adaptive(
        light: rgb(255, 235, 239),
        dark: rgb(65, 28, 37)
    )

    static let signalLine = adaptive(
        light: rgb(199, 139, 165),
        dark: rgb(120, 79, 98)
    )

    static let cornerRadius: CGFloat = 18

    static var heroGradient: LinearGradient {
        LinearGradient(
            colors: [accent, accentPink],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accent, accentPink],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    private static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> UIColor {
        UIColor(red: red / 255, green: green / 255, blue: blue / 255, alpha: 1)
    }
}

struct AppCardModifier: ViewModifier {
    let padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous)
                    .stroke(AppTheme.divider.opacity(0.9), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.035), radius: 12, y: 5)
    }
}

extension View {
    func appCard(padding: CGFloat = 18) -> some View {
        modifier(AppCardModifier(padding: padding))
    }
}

struct ReviewStatusBadge: View {
    let status: ReviewStatus

    var body: some View {
        Label(status.title, systemImage: icon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(background)
            .clipShape(Capsule())
    }

    private var icon: String {
        switch status {
        case .draft: "exclamationmark.triangle.fill"
        case .reviewed: "checkmark.seal.fill"
        case .published: "checkmark.circle.fill"
        }
    }

    private var foreground: Color {
        switch status {
        case .draft: AppTheme.warning
        case .reviewed: AppTheme.accent
        case .published: AppTheme.downlink
        }
    }

    private var background: Color {
        switch status {
        case .draft: AppTheme.warningSoft
        case .reviewed: AppTheme.accentSoft
        case .published: AppTheme.downlinkSoft
        }
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(AppTheme.heroGradient)
            Text(title)
                .font(.headline)
                .foregroundStyle(AppTheme.textPrimary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(AppTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }
}

struct SignalBackdrop: View {
    var body: some View {
        AppTheme.background
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

extension View {
    func signalBackground() -> some View {
        background(SignalBackdrop())
    }
}

