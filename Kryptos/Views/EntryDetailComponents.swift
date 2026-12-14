import SwiftUI

/// One name/value pair inside the detail screen's Details card.
/// Sensitive values stay masked until revealed; tapping copies with instant feedback.
struct FieldRow: View {
    let template: VaultTemplate
    let field: VaultField
    let sensitive: Bool
    let revealed: Bool
    var isCopied: Bool = false
    let onToggle: () -> Void
    let onValueTap: () -> Void
    let onCopy: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onValueTap) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Text(field.name.uppercased())
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(0.5)
                            .foregroundStyle(Theme.textTertiary)
                            .lineLimit(1)

                        if sensitive {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Theme.textTertiary.opacity(0.8))
                                .accessibilityHidden(true)
                        }
                    }

                    Text(displayedValue)
                        .font(usesMonospace ? Theme.mono : Theme.bodyMedium)
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentTransition(.opacity)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(field.name)
            .accessibilityValue(revealed ? field.value : "Hidden")
            .accessibilityHint("Double tap to copy")

            if sensitive {
                Button(action: onToggle) {
                    Image(systemName: revealed ? "eye.slash" : "eye")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 36, height: 36)
                        .background(Theme.surfaceRaised, in: Circle())
                }
                .buttonStyle(PressableButtonStyle(amount: 0.9))
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel(revealed ? "Hide \(field.name)" : "Reveal \(field.name)")
            }

            Button(action: onCopy) {
                Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isCopied ? Theme.success : Theme.accent)
                    .frame(width: 36, height: 36)
                    .background(
                        (isCopied ? Theme.success : Theme.accent).opacity(0.14),
                        in: Circle()
                    )
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableButtonStyle(amount: 0.9))
            .frame(minWidth: 44, minHeight: 44)
            .accessibilityLabel("Copy \(field.name)")
        }
        .padding(.leading, Theme.space4)
        .padding(.trailing, Theme.space2)
        .padding(.vertical, 10)
    }

    private var usesMonospace: Bool {
        if !revealed { return true }
        let lower = field.name.lowercased()
        return lower.contains("number") || lower.contains("iban") || lower.contains("swift")
            || lower.contains("key") || lower.contains("secret") || lower.contains("pin")
            || lower.contains("cvv") || lower.contains("cvc")
    }

    private var displayedValue: String {
        guard revealed else {
            return String(repeating: "•", count: min(max(field.value.count, 4), 16))
        }
        return FieldInputRules.displayString(field.value, for: template, fieldName: field.name)
    }
}

struct QRPayload: Identifiable {
    let id: String
    let value: String
    let title: String
    let subtitle: String

    init(
        value: String,
        title: String,
        subtitle: String = "Scan from another Kryptos app (iOS or Android) to import offline."
    ) {
        self.value = value
        self.title = title
        self.subtitle = subtitle
        self.id = UUID().uuidString
    }
}

struct QRShareView: View {
    @Environment(\.dismiss) private var dismiss
    let payload: QRPayload
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.backgroundGradient.ignoresSafeArea()

                if let image = QRCode.makeImage(from: payload.value) {
                    VStack(spacing: Theme.space5) {
                        VStack(spacing: 6) {
                            VaultChip(text: "OFFLINE TRANSFER", icon: "wifi.slash", tint: Theme.accent)

                            Text(payload.subtitle)
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.textSecondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, Theme.space3)
                        }

                        Image(uiImage: image)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 230, maxHeight: 230)
                            .padding(18)
                            .background(
                                .white,
                                in: RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
                            )
                            .shadow(color: Theme.accent.opacity(0.22), radius: 24, y: 10)
                            .accessibilityLabel("QR code for \(payload.title.ifBlank("this entry"))")

                        VStack(spacing: 10) {
                            ShareLink(
                                item: payload.value,
                                preview: SharePreview(payload.title.ifBlank("Kryptos QR"), image: Image(uiImage: image))
                            ) {
                                Label("Share QR Code", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(PrimaryButtonStyle())

                            Button {
                                SecureClipboard.copy(value: payload.value)
                                Haptics.light()
                                withAnimation(Theme.snappy) { copied = true }
                                Task {
                                    try? await Task.sleep(for: .seconds(1.8))
                                    withAnimation(Theme.snappy) { copied = false }
                                }
                            } label: {
                                Label(
                                    copied ? "Copied (clears in 30s)" : "Copy QR Payload",
                                    systemImage: copied ? "checkmark" : "doc.on.doc"
                                )
                            }
                            .buttonStyle(SecondaryButtonStyle(tint: copied ? Theme.success : Theme.textPrimary, height: Theme.controlHeightCompact))
                        }
                    }
                    .padding(Theme.space5)
                } else {
                    ContentUnavailableView("No QR data", systemImage: "qrcode")
                }
            }
            .navigationTitle(payload.title.ifBlank("Share Entry"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.height(540)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Theme.background)
    }
}

/// Full-screen interactive attachment lightbox with pinch-to-zoom and double-tap zoom.
struct AttachmentLightboxView: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage
    let title: String

    @State private var scale: CGFloat = 1
    @State private var steadyScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var steadyOffset: CGSize = .zero

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                scale = max(1, min(4, steadyScale * value.magnification))
                            }
                            .onEnded { _ in
                                steadyScale = scale
                                if scale <= 1.02 {
                                    withAnimation(Theme.springFast) {
                                        scale = 1
                                        steadyScale = 1
                                        offset = .zero
                                        steadyOffset = .zero
                                    }
                                }
                            }
                    )
                    .simultaneousGesture(
                        DragGesture()
                            .onChanged { value in
                                guard scale > 1.02 else { return }
                                offset = CGSize(
                                    width: steadyOffset.width + value.translation.width,
                                    height: steadyOffset.height + value.translation.height
                                )
                            }
                            .onEnded { _ in
                                steadyOffset = offset
                            }
                    )
                    .onTapGesture(count: 2) {
                        withAnimation(Theme.springFast) {
                            if scale > 1.1 {
                                scale = 1
                                steadyScale = 1
                                offset = .zero
                                steadyOffset = .zero
                            } else {
                                scale = 2.4
                                steadyScale = 2.4
                            }
                        }
                    }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.black.opacity(0.85), for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Previews

#Preview("Field rows", traits: .sizeThatFitsLayout) {
    VaultCard(padding: 0) {
        VStack(spacing: 0) {
            FieldRow(
                template: .paymentCard,
                field: VaultField(name: "Cardholder", value: "Faizal Zain"),
                sensitive: false,
                revealed: true,
                onToggle: {}, onValueTap: {}, onCopy: {}
            )
            VaultDivider(leadingInset: Theme.space4)
            FieldRow(
                template: .paymentCard,
                field: VaultField(name: "Number", value: "4539123456789012"),
                sensitive: true,
                revealed: false,
                onToggle: {}, onValueTap: {}, onCopy: {}
            )
        }
    }
    .padding()
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
