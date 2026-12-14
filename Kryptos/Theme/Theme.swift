import SwiftUI
import UIKit

// MARK: - Brand identity
//
// Kryptos 3.0 "Obsidian Glass" design system.
// Crafted dark-first: deep obsidian canvases, luminous hairline specular edges,
// tactile glass surfaces, crisp geometric typography, and disciplined semantic
// accents so sensitive documents feel engineered and trustworthy.

enum Theme {
    // MARK: Surfaces

    /// Deep obsidian app canvas.
    static let background = Color(red: 7/255, green: 10/255, blue: 18/255)
    /// Subtle midnight depth stop for vertical background gradients.
    static let backgroundElevated = Color(red: 12/255, green: 16/255, blue: 29/255)
    /// Primary elevated card/container surface.
    static let surface = Color(red: 18/255, green: 23/255, blue: 38/255)
    /// Raised surface for interactive pills, secondary chips, and nested panels.
    static let surfaceRaised = Color(red: 27/255, green: 34/255, blue: 54/255)
    /// Recessed surface for text inputs inside elevated cards.
    static let surfaceSunken = Color(red: 11/255, green: 15/255, blue: 26/255)
    /// Hairline border for containers.
    static let stroke = Color.white.opacity(0.08)
    /// Crisp border for focused inputs and active states.
    static let strokeStrong = Color.white.opacity(0.18)

    /// Top-lit specular border gradient that gives dark cards subtle physical thickness.
    static let specularStroke = LinearGradient(
        colors: [
            Color.white.opacity(0.18),
            Color.white.opacity(0.06),
            Color.white.opacity(0.02)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Subtle inner surface sheen for elevated cards.
    static let surfaceGradient = LinearGradient(
        colors: [
            Color(red: 22/255, green: 28/255, blue: 46/255),
            Color(red: 16/255, green: 21/255, blue: 35/255)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: Text

    static let textPrimary = Color(red: 242/255, green: 245/255, blue: 252/255)
    static let textSecondary = Color(red: 158/255, green: 169/255, blue: 194/255)
    static let textTertiary = Color(red: 104/255, green: 115/255, blue: 142/255)

    // MARK: Accent & Brand

    /// Electric cobalt primary accent matching the Kryptos BrandMark.
    static let accent = Color(red: 82/255, green: 148/255, blue: 255/255)
    static let accentDeep = Color(red: 30/255, green: 94/255, blue: 235/255)
    static let accentGlow = Color(red: 64/255, green: 132/255, blue: 255/255)
    static let proGold = Color(red: 247/255, green: 195/255, blue: 92/255)
    static let proAmber = Color(red: 224/255, green: 146/255, blue: 48/255)

    static let accentGradient = LinearGradient(
        colors: [accent, accentDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let proGradient = LinearGradient(
        colors: [
            Color(red: 46/255, green: 36/255, blue: 22/255),
            Color(red: 27/255, green: 24/255, blue: 38/255)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Full-bleed app background gradient used behind scroll content.
    static let backgroundGradient = LinearGradient(
        colors: [background, backgroundElevated, background],
        startPoint: .top,
        endPoint: .bottom
    )

    // MARK: Semantic colors

    static let success = Color(red: 56/255, green: 211/255, blue: 148/255)
    static let warning = Color(red: 255/255, green: 184/255, blue: 68/255)
    static let danger = Color(red: 255/255, green: 98/255, blue: 112/255)

    // MARK: Spacing scale

    static let space1: CGFloat = 4
    static let space2: CGFloat = 8
    static let space3: CGFloat = 12
    static let space4: CGFloat = 16
    static let space5: CGFloat = 20
    static let space6: CGFloat = 24
    static let space8: CGFloat = 32

    // MARK: Radii

    static let radiusSmall: CGFloat = 12
    static let radiusMedium: CGFloat = 16
    static let radiusLarge: CGFloat = 22
    static let radiusXL: CGFloat = 26
    static let radiusPill: CGFloat = 999

    // MARK: Control metrics

    /// Primary button height — comfortably above the 44pt hit-target floor.
    static let controlHeight: CGFloat = 54
    /// Height of compact controls: search fields, inline buttons.
    static let controlHeightCompact: CGFloat = 48

    // MARK: Type ramp
    //
    // Clean SF Pro geometric hierarchy (no overly soft rounded fonts on headings)
    // paired with monospaced figures for numbers, counts, and sensitive values.

    static let display = Font.system(size: 34, weight: .bold, design: .default)
    static let titleLarge = Font.system(size: 30, weight: .bold, design: .default)
    static let titleMedium = Font.system(size: 22, weight: .bold, design: .default)
    static let headline = Font.system(size: 16, weight: .semibold, design: .default)
    static let body = Font.system(size: 15, weight: .regular, design: .default)
    static let bodyMedium = Font.system(size: 15, weight: .medium, design: .default)
    static let caption = Font.system(size: 13, weight: .medium, design: .default)
    static let captionSmall = Font.system(size: 11, weight: .semibold, design: .default)
    static let mono = Font.system(size: 15, weight: .medium, design: .monospaced)
    static let monoCaption = Font.system(size: 12, weight: .medium, design: .monospaced)

    // MARK: Motion

    static let springFast = Animation.spring(response: 0.28, dampingFraction: 0.76)
    static let springSoft = Animation.spring(response: 0.42, dampingFraction: 0.84)
    static let snappy = Animation.snappy(duration: 0.24)
}

// MARK: - Haptics

@MainActor
enum Haptics {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func medium() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    static func selection() {
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}

// MARK: - Motion accessibility

struct AmbientMotionKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// `false` when the user enabled Reduce Motion; decorative loops must not run.
    var ambientMotionEnabled: Bool {
        get { self[AmbientMotionKey.self] }
        set { self[AmbientMotionKey.self] = newValue }
    }
}

// MARK: - Shared view modifiers

/// Obsidian canvas with a soft cobalt zenith glow so scroll screens feel dimensional.
struct VaultBackground: ViewModifier {
    var accentGlow: Color = Theme.accent

    func body(content: Content) -> some View {
        content
            .background {
                ZStack(alignment: .top) {
                    Theme.backgroundGradient
                    RadialGradient(
                        colors: [accentGlow.opacity(0.14), accentGlow.opacity(0.03), .clear],
                        center: .top,
                        startRadius: 10,
                        endRadius: 380
                    )
                    .frame(height: 360)
                    .allowsHitTesting(false)
                }
                .ignoresSafeArea()
            }
    }
}

/// Applies the vault look to a `List` or `Form` where still used.
struct VaultFormChrome: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .background(Theme.backgroundGradient.ignoresSafeArea())
            .listRowBackground(Theme.surface)
            .tint(Theme.accent)
    }
}

extension View {
    func vaultBackground(accentGlow: Color = Theme.accent) -> some View {
        modifier(VaultBackground(accentGlow: accentGlow))
    }

    func vaultFormChrome() -> some View {
        modifier(VaultFormChrome())
    }

    func pressScale(_ isPressed: Bool, amount: CGFloat = 0.97) -> some View {
        scaleEffect(isPressed ? amount : 1)
            .animation(Theme.springFast, value: isPressed)
    }
}

/// Hairline divider with optional leading inset.
struct VaultDivider: View {
    var leadingInset: CGFloat = 0

    var body: some View {
        Rectangle()
            .fill(Theme.stroke)
            .frame(height: 1)
            .padding(.leading, leadingInset)
    }
}

// MARK: - Button styles

/// Filled cobalt call-to-action pill with specular top highlight and ambient glow.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var fullWidth = true
    var height: CGFloat = Theme.controlHeight

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: height)
            .padding(.horizontal, fullWidth ? Theme.space4 : Theme.space5)
            .background(
                Capsule()
                    .fill(Theme.accentGradient)
            )
            .overlay(
                Capsule()
                    .stroke(
                        LinearGradient(
                            colors: [.white.opacity(0.32), .white.opacity(0.04)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            )
            .opacity(isEnabled ? 1 : 0.42)
            .shadow(color: Theme.accentDeep.opacity(isEnabled ? 0.42 : 0), radius: 16, y: 8)
            .pressScale(configuration.isPressed, amount: 0.97)
    }
}

/// Elevated dark-glass secondary action pill.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var fullWidth = true
    var tint: Color = Theme.textPrimary
    var height: CGFloat = Theme.controlHeight

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headline)
            .foregroundStyle(tint)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: height)
            .padding(.horizontal, fullWidth ? Theme.space4 : Theme.space5)
            .background(
                Capsule()
                    .fill(configuration.isPressed ? Theme.surfaceRaised : Theme.surface)
            )
            .overlay(Capsule().stroke(Theme.specularStroke, lineWidth: 1))
            .opacity(isEnabled ? 1 : 0.42)
            .pressScale(configuration.isPressed, amount: 0.97)
    }
}

/// Destructive outlined pill button for dangerous actions.
struct DestructiveButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    var fullWidth = true
    var height: CGFloat = Theme.controlHeightCompact

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.headline)
            .foregroundStyle(Theme.danger)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: height)
            .padding(.horizontal, Theme.space4)
            .background(
                Capsule()
                    .fill(Theme.danger.opacity(configuration.isPressed ? 0.2 : 0.12))
            )
            .overlay(
                Capsule()
                    .stroke(Theme.danger.opacity(0.3), lineWidth: 1)
            )
            .opacity(isEnabled ? 1 : 0.42)
            .pressScale(configuration.isPressed, amount: 0.97)
    }
}

/// Press feedback with no chrome of its own — for cards and custom interactive tiles.
struct PressableButtonStyle: ButtonStyle {
    var amount: CGFloat = 0.975

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.92 : 1)
            .pressScale(configuration.isPressed, amount: amount)
    }
}

// MARK: - Card container

/// Elevated obsidian card with subtle gradient fill and top-lit specular border.
struct VaultCard<Content: View>: View {
    var padding: CGFloat = Theme.space4
    var cornerRadius: CGFloat = Theme.radiusLarge
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.surfaceGradient)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Theme.specularStroke, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
    }
}

// MARK: - Reusable small components

/// Compact status pill used on headers, cards, and settings rows.
struct VaultChip: View {
    let text: String
    var icon: String? = nil
    var tint: Color = Theme.accent

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
            }
            Text(text)
                .font(Theme.captionSmall)
                .monospacedDigit()
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(tint.opacity(0.14), in: Capsule())
        .overlay(Capsule().stroke(tint.opacity(0.24), lineWidth: 0.75))
    }
}

/// Clean section heading with optional icon badge and trailing count/badge.
struct VaultSectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var symbol: String? = nil
    var tint: Color = Theme.accent
    var trailingText: String? = nil

    var body: some View {
        HStack(spacing: 10) {
            if let symbol {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(tint.opacity(0.14))
                        .overlay(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(tint.opacity(0.22), lineWidth: 0.75)
                        )
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 28, height: 28)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            Spacer(minLength: 0)

            if let trailingText {
                Text(trailingText)
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.surfaceRaised.opacity(0.7), in: Capsule())
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Recessed input container used on custom-styled editor & passphrase forms.
struct VaultInputField<Content: View>: View {
    var isFocused: Bool = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .fill(Theme.surfaceSunken)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .stroke(isFocused ? Theme.accent.opacity(0.65) : Theme.stroke, lineWidth: 1)
            )
    }
}

/// Floating confirmation toast with optional subtitle (e.g. clipboard auto-clear hint).
struct VaultToast: View {
    let message: String
    var subtitle: String? = nil
    var symbol: String = "checkmark.circle.fill"
    var tint: Color = Theme.success

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: 1) {
                Text(message)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(
            Capsule()
                .fill(Theme.surfaceRaised.opacity(0.96))
                .shadow(color: .black.opacity(0.45), radius: 18, y: 8)
        )
        .overlay(Capsule().stroke(Theme.specularStroke, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}
