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
        light: rgb(255, 248, 251),
        dark: rgb(10, 8, 11)
    )

    static let backgroundTop = adaptive(
        light: rgb(255, 250, 252),
        dark: rgb(23, 19, 24)
    )

    static let surface = adaptive(
        light: rgb(255, 255, 255),
        dark: rgb(33, 27, 31)
    )

    static let elevatedSurface = adaptive(
        light: rgb(255, 241, 247),
        dark: rgb(48, 36, 43)
    )

    static let textPrimary = adaptive(
        light: rgb(48, 38, 44),
        dark: rgb(249, 245, 247)
    )

    static let textSecondary = adaptive(
        light: rgb(116, 100, 108),
        dark: rgb(190, 182, 186)
    )

    static let divider = adaptive(
        light: rgb(245, 222, 232),
        dark: rgb(80, 61, 70)
    )

    static let accent = adaptive(
        light: rgb(185, 65, 112),
        dark: rgb(255, 160, 195)
    )

    static let accentSoft = adaptive(
        light: rgb(255, 234, 243),
        dark: rgb(74, 40, 55)
    )

    static let accentPink = adaptive(
        light: rgb(194, 74, 121),
        dark: rgb(244, 176, 202)
    )

    static let accentPinkSoft = adaptive(
        light: rgb(255, 240, 246),
        dark: rgb(78, 43, 58)
    )

    static let violet = adaptive(
        light: rgb(124, 106, 166),
        dark: rgb(199, 183, 245)
    )

    static let uplink = adaptive(
        light: rgb(73, 113, 198),
        dark: rgb(138, 180, 255)
    )

    static let uplinkSoft = adaptive(
        light: rgb(238, 243, 255),
        dark: rgb(23, 36, 60)
    )

    static let downlink = adaptive(
        light: rgb(68, 130, 110),
        dark: rgb(115, 214, 189)
    )

    static let downlinkSoft = adaptive(
        light: rgb(234, 247, 242),
        dark: rgb(20, 48, 39)
    )

    static let warning = adaptive(
        light: rgb(148, 104, 31),
        dark: rgb(243, 199, 125)
    )

    static let warningSoft = adaptive(
        light: rgb(255, 247, 229),
        dark: rgb(44, 36, 23)
    )

    static let danger = adaptive(
        light: rgb(178, 72, 91),
        dark: rgb(255, 154, 168)
    )

    static let dangerSoft = adaptive(
        light: rgb(253, 238, 241),
        dark: rgb(47, 23, 28)
    )

    static let signalLine = adaptive(
        light: rgb(231, 184, 202),
        dark: rgb(141, 99, 117)
    )

    static let onAccent = adaptive(
        light: rgb(255, 255, 255),
        dark: rgb(20, 18, 20)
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
    @Environment(\.colorScheme) private var colorScheme

    let padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius, style: .continuous)
                    .stroke(
                        AppTheme.divider.opacity(colorScheme == .dark ? 1 : 0.9),
                        lineWidth: 1
                    )
            }
            .shadow(
                color: .black.opacity(colorScheme == .dark ? 0.55 : 0.04),
                radius: colorScheme == .dark ? 16 : 12,
                y: 5
            )
    }
}

extension View {
    func appCard(padding: CGFloat = 18) -> some View {
        modifier(AppCardModifier(padding: padding))
    }
}

struct RATSelectionGrid: View {
    let selected: RadioAccessTechnology
    let onSelect: (RadioAccessTechnology) -> Void

    var body: some View {
        LazyVGrid(
            columns: Array(
                repeating: GridItem(.flexible(), spacing: 8),
                count: 3
            ),
            spacing: 8
        ) {
            ForEach(RadioAccessTechnology.allCases) { rat in
                let isSelected = selected == rat
                Button {
                    onSelect(rat)
                } label: {
                    VStack(spacing: 2) {
                        Text(rat.shortTitle)
                            .font(.caption.weight(.black))
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                        Text(rat.familyTitle)
                            .font(.system(size: 9, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .opacity(0.82)
                    }
                    .foregroundStyle(
                        isSelected ? AppTheme.onAccent : AppTheme.textSecondary
                    )
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                isSelected
                                    ? AnyShapeStyle(AppTheme.accentGradient)
                                    : AnyShapeStyle(AppTheme.elevatedSurface)
                            )
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(rat.title)制式")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            AppTheme.background

            if colorScheme == .light {
                LinearGradient(
                    colors: [
                        AppTheme.accentPinkSoft,
                        AppTheme.background.opacity(0.35),
                        AppTheme.background
                    ],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
                .opacity(0.75)
            } else {
                LinearGradient(
                    colors: [
                        AppTheme.backgroundTop,
                        AppTheme.background
                    ],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

extension View {
    func signalBackground() -> some View {
        background(SignalBackdrop())
    }
}

