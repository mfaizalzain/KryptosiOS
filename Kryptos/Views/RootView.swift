import AuthenticationServices
import LocalAuthentication
import SwiftData
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var auth: GoogleAuthService
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var gate = BiometricGate()

    var body: some View {
        ZStack {
            Group {
                if auth.account == nil || !gate.unlocked {
                    LockView()
                        .environmentObject(gate)
                        .transition(.opacity)
                } else {
                    VaultListView()
                        .environmentObject(gate)
                        .transition(.opacity)
                }
            }
            .animation(Theme.springSoft, value: gate.unlocked)
            .animation(Theme.springSoft, value: auth.account != nil)
            .tint(Theme.accent)

            if scenePhase != .active {
                PrivacyRedactionView()
                    .transition(.opacity)
            }
        }
    }
}

private struct PrivacyRedactionView: View {
    var body: some View {
        ZStack {
            Theme.backgroundGradient
                .ignoresSafeArea()

            RadialGradient(
                colors: [Theme.accent.opacity(0.18), .clear],
                center: .center,
                startRadius: 10,
                endRadius: 240
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(Theme.accent.opacity(0.25), lineWidth: 1)
                        .frame(width: 96, height: 96)
                    Image("BrandMark")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 68, height: 68)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Theme.specularStroke, lineWidth: 1)
                        )
                }

                VStack(spacing: 6) {
                    Text("Kryptos Locked")
                        .font(Theme.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text("Your vault is shielded while inactive.")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(28)
        }
    }
}

struct LockView: View {
    @EnvironmentObject private var auth: GoogleAuthService
    @EnvironmentObject private var gate: BiometricGate
    @Environment(\.ambientMotionEnabled) private var ambientMotionEnabled
    @State private var pulseRing = false

    private var biometricLabel: (title: String, icon: String) {
        let context = LAContext()
        var error: NSError?
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
        switch context.biometryType {
        case .faceID:
            return ("Unlock with Face ID", "faceid")
        case .touchID:
            return ("Unlock with Touch ID", "touchid")
        case .opticID:
            return ("Unlock with Optic ID", "opticid")
        default:
            return ("Unlock Vault", "lock.open.fill")
        }
    }

    var body: some View {
        ZStack {
            Theme.backgroundGradient
                .ignoresSafeArea()

            AuroraField()

            VStack(spacing: 0) {
                Spacer(minLength: Theme.space4)

                // Brand hero
                VStack(spacing: 20) {
                    ZStack {
                        Circle()
                            .stroke(Theme.accent.opacity(0.18), lineWidth: 1)
                            .frame(width: 144, height: 144)
                            .scaleEffect(pulseRing ? 1.08 : 0.96)
                            .opacity(pulseRing ? 0.25 : 0.7)

                        Circle()
                            .stroke(Theme.accent.opacity(0.28), lineWidth: 1)
                            .frame(width: 116, height: 116)

                        Image("BrandMark")
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: 88, height: 88)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .stroke(Theme.specularStroke, lineWidth: 1)
                            )
                            .shadow(color: Theme.accent.opacity(0.45), radius: 28, y: 12)
                    }

                    VStack(spacing: 8) {
                        Text("Kryptos")
                            .font(.system(size: 38, weight: .bold))
                            .tracking(-0.6)
                            .foregroundStyle(Theme.textPrimary)

                        VaultChip(
                            text: "ZERO-KNOWLEDGE VAULT",
                            icon: "lock.shield.fill",
                            tint: Theme.accent
                        )
                    }
                }

                Spacer(minLength: Theme.space5)

                // Middle credential or trust panel
                if let account = auth.account {
                    SignedInIdentityCard(account: account)
                } else {
                    SecurityHighlightsCard()
                }

                Spacer(minLength: Theme.space5)

                // Bottom CTA stack
                VStack(spacing: 12) {
                    if auth.account == nil {
                        Button {
                            Haptics.light()
                            Task { _ = await auth.signInWithApple() }
                        } label: {
                            HStack(spacing: 10) {
                                if auth.isWorking {
                                    ProgressView().tint(.black)
                                } else {
                                    Image(systemName: "apple.logo")
                                        .font(.system(size: 18, weight: .semibold))
                                }
                                Text(auth.isWorking ? "Signing in…" : "Continue with Apple")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity, minHeight: Theme.controlHeight)
                            .background(Color.white, in: Capsule())
                            .shadow(color: .white.opacity(0.12), radius: 12, y: 4)
                            .opacity(auth.isWorking ? 0.65 : 1)
                        }
                        .buttonStyle(PressableButtonStyle(amount: 0.97))
                        .disabled(auth.isWorking)

                        Button {
                            Haptics.light()
                            Task { _ = await auth.signIn() }
                        } label: {
                            HStack(spacing: 12) {
                                GoogleGLogo()
                                    .frame(width: 18, height: 18)
                                Text(auth.isWorking ? "Signing in…" : "Continue with Google")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(Theme.textPrimary)
                            }
                            .frame(maxWidth: .infinity, minHeight: Theme.controlHeight)
                            .background(Theme.surface, in: Capsule())
                            .overlay(Capsule().stroke(Theme.specularStroke, lineWidth: 1))
                            .opacity(auth.isWorking ? 0.65 : 1)
                        }
                        .buttonStyle(PressableButtonStyle(amount: 0.97))
                        .disabled(auth.isWorking)
                    } else {
                        let bio = biometricLabel
                        Button {
                            Haptics.medium()
                            gate.unlock()
                        } label: {
                            Label(bio.title, systemImage: bio.icon)
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }

                    if let message = auth.errorMessage ?? gate.message {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Theme.danger)
                            Text(message)
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(Theme.danger)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.danger.opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                                .stroke(Theme.danger.opacity(0.28), lineWidth: 1)
                        )
                        .accessibilityAddTraits(.isStaticText)
                    }

                    HStack(spacing: 16) {
                        Link("Privacy Policy", destination: URL(string: "https://kryptos.faizalmzain.com/privacy")!)
                        Text("·").foregroundStyle(Theme.textTertiary)
                        Link("Terms & FAQ", destination: URL(string: "https://kryptos.faizalmzain.com/faq")!)
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.top, 8)
                }
            }
            .padding(.horizontal, Theme.space6)
            .padding(.vertical, Theme.space5)
        }
        .onAppear {
            if ambientMotionEnabled {
                withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) {
                    pulseRing = true
                }
            }
            if auth.account != nil && !gate.unlocked {
                gate.unlock()
            }
        }
    }
}

private struct SecurityHighlightsCard: View {
    var body: some View {
        VaultCard(padding: 0, cornerRadius: Theme.radiusLarge) {
            VStack(spacing: 0) {
                SecurityHighlightRow(
                    icon: "cpu",
                    tint: Theme.accent,
                    title: "On-device AES-256 encryption",
                    subtitle: "Keys stay inside your device Keychain."
                )
                VaultDivider(leadingInset: 58)
                SecurityHighlightRow(
                    icon: "faceid",
                    tint: Theme.success,
                    title: "Biometric vault lock",
                    subtitle: "Instant Face ID, Touch ID, or passcode gate."
                )
                VaultDivider(leadingInset: 58)
                SecurityHighlightRow(
                    icon: "icloud.and.arrow.up",
                    tint: Color(red: 186/255, green: 138/255, blue: 255/255),
                    title: "Encrypted cloud backups",
                    subtitle: "Optional iCloud & Drive sync, zero plaintext."
                )
            }
        }
    }
}

private struct SecurityHighlightRow: View {
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.space4)
        .padding(.vertical, 13)
    }
}

private struct SignedInIdentityCard: View {
    let account: GoogleAccount

    var body: some View {
        VaultCard(padding: Theme.space4, cornerRadius: Theme.radiusLarge) {
            HStack(spacing: 14) {
                AsyncImage(url: account.photoURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ZStack {
                        Circle().fill(Theme.surfaceRaised)
                        Image(systemName: "person.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(Circle())
                .overlay(Circle().stroke(Theme.accent.opacity(0.45), lineWidth: 1.5))

                VStack(alignment: .leading, spacing: 3) {
                    Text(account.displayName ?? account.email ?? "Signed in")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)

                    if let email = account.email, email != account.displayName {
                        Text(email)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }

                    HStack(spacing: 5) {
                        Circle()
                            .fill(Theme.success)
                            .frame(width: 6, height: 6)
                        Text("Signed in with \(account.provider.label)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: "lock.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 34, height: 34)
                    .background(Theme.accent.opacity(0.14), in: Circle())
            }
        }
    }
}

/// Restrained drifting ambient aurora behind the lock screen.
private struct AuroraField: View {
    @Environment(\.ambientMotionEnabled) private var ambientMotionEnabled
    @State private var phase: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let size = max(proxy.size.width, proxy.size.height)
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.18))
                    .frame(width: size * 0.8)
                    .blur(radius: 100)
                    .offset(x: -size * 0.24 + phase * 24, y: -size * 0.36 + phase * 18)

                Circle()
                    .fill(Color(red: 0.38, green: 0.22, blue: 0.78).opacity(0.13))
                    .frame(width: size * 0.82)
                    .blur(radius: 120)
                    .offset(x: size * 0.30 - phase * 22, y: size * 0.36 - phase * 16)

                Circle()
                    .fill(Color(red: 0.16, green: 0.72, blue: 0.88).opacity(0.07))
                    .frame(width: size * 0.55)
                    .blur(radius: 90)
                    .offset(x: -phase * 16, y: phase * 12)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .onAppear {
                guard ambientMotionEnabled else { return }
                withAnimation(.easeInOut(duration: 10).repeatForever(autoreverses: true)) {
                    phase = 1
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct GoogleGLogo: View {
    private let blue = Color(red: 0.259, green: 0.522, blue: 0.957)
    private let red = Color(red: 0.918, green: 0.263, blue: 0.208)
    private let yellow = Color(red: 0.984, green: 0.737, blue: 0.020)
    private let green = Color(red: 0.204, green: 0.659, blue: 0.325)

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let lineWidth = size * 0.22
            let radius = (size - lineWidth) / 2
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)

            ZStack {
                arc(center: center, radius: radius, start: -20, end: -110)
                    .stroke(blue, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                arc(center: center, radius: radius, start: -110, end: -200)
                    .stroke(red, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                arc(center: center, radius: radius, start: -200, end: -290)
                    .stroke(yellow, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))
                arc(center: center, radius: radius, start: -290, end: -340)
                    .stroke(green, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt))

                Rectangle()
                    .fill(blue)
                    .frame(width: size * 0.38, height: lineWidth)
                    .offset(x: size * 0.20, y: 0)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func arc(center: CGPoint, radius: CGFloat, start: Double, end: Double) -> Path {
        Path { path in
            path.addArc(
                center: center,
                radius: radius,
                startAngle: .degrees(start),
                endAngle: .degrees(end),
                clockwise: true
            )
        }
    }
}
