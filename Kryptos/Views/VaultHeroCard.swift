import SwiftUI

struct VaultHeroCard: View {
    let template: VaultTemplate
    let title: String
    let fields: [VaultField]
    let attachment: Data?
    var compact = false

    var body: some View {
        if compact {
            card
                .foregroundStyle(.white)
                .frame(height: 164)
        } else {
            card
                .foregroundStyle(.white)
                .aspectRatio(template == .note ? 1.42 : 1.586, contentMode: .fit)
        }
    }

    private var card: some View {
        ZStack {
            if showsScannedPreview, let scannedImage {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Theme.surfaceSunken)

                Image(uiImage: scannedImage)
                    .resizable()
                    .scaledToFit()
                    .padding(8)
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 3)

                scannedPreviewBadge
            } else {
                // Base dark-luxe gradient
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(template.heroGradient)

                // Soft luminous radial highlight top-left
                RadialGradient(
                    colors: [template.accentColor.opacity(0.32), .clear],
                    center: .topLeading,
                    startRadius: 4,
                    endRadius: compact ? 190 : 260
                )
                .blendMode(.screen)

                // Template-specific subtle security watermark
                cardPattern

                // Top specular glass gloss
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.white.opacity(0.14), .white.opacity(0.02), .clear],
                            startPoint: .topLeading,
                            endPoint: .center
                        )
                    )
                    .blendMode(.overlay)

                // Slow diagonal metallic shine
                ShineSweep(cornerRadius: cornerRadius)

                // Main content
                content
                    .padding(compact ? 16 : 20)
            }

            // Specular metallic hairline edge
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [.white.opacity(compact ? 0.22 : 0.28), .white.opacity(0.06), .white.opacity(0.02)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    // MARK: - Decorative Watermarks

    @ViewBuilder
    private var cardPattern: some View {
        switch template {
        case .passport, .idCard, .driversLicense, .birthCertificate:
            SecurityRingsPattern()
        case .apiKey:
            DotGridPattern()
        case .paymentCard:
            PaymentCardArcPattern()
        default:
            EmptyView()
        }
    }

    // MARK: - Top Header Bar (type badge + optional expiry pill — zero overlap!)

    private var visibleExpiryStatus: ExpiryStatus? {
        guard template.supportsExpiryBadge,
              !showsScannedPreview,
              let status = ExpiryStatus(date: expiryDate),
              !compact || status.isUrgent
        else { return nil }
        return status
    }

    private func cardTopRail(label: String, icon: String) -> some View {
        HStack(spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                Text(label.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
            }
            .foregroundStyle(.white.opacity(0.85))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(.white.opacity(0.12), in: Capsule())

            Spacer(minLength: 4)

            if let status = visibleExpiryStatus {
                expiryBadge(status)
            } else if template == .paymentCard {
                Image(systemName: "wave.3.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.55))
                    .accessibilityHidden(true)
            }
        }
    }

    private func expiryBadge(_ status: ExpiryStatus) -> some View {
        HStack(spacing: 4) {
            Image(systemName: status.symbol)
                .font(.system(size: 10, weight: .bold))
            Text(status.label)
                .font(.system(size: 10, weight: .bold))
                .lineLimit(1)
        }
        .foregroundStyle(status.tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.black.opacity(0.42), in: Capsule())
        .overlay(Capsule().stroke(status.tint.opacity(0.35), lineWidth: 0.75))
    }

    private var expiryDate: Date? {
        ExpiryReminderService.shared.expiryDate(forFields: fields, template: template)
    }

    private var cornerRadius: CGFloat {
        compact ? 18 : 22
    }

    private var showsScannedPreview: Bool {
        !compact && scannedImage != nil && template.usesScannedPreviewOnMainPage
    }

    private var scannedImage: UIImage? {
        attachment.flatMap { ImageCache.shared.image(for: $0) }
    }

    private var scannedPreviewBadge: some View {
        VStack {
            HStack(spacing: 6) {
                Image(systemName: template.symbol)
                    .font(.system(size: 11, weight: .semibold))
                Text(title.ifBlank(template.title))
                    .font(.system(size: 11, weight: .bold))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.75))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.black.opacity(0.62), in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 0.75))
            .padding(10)

            Spacer()
        }
    }

    // MARK: - Template Layouts

    @ViewBuilder
    private var content: some View {
        switch template {
        case .paymentCard:
            paymentCard
        case .passport, .idCard, .driversLicense:
            identityCard
        case .apiKey:
            apiKeyCard
        case .qrCode:
            qrCard
        case .note:
            noteCard
        default:
            documentCard
        }
    }

    private var identityCard: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 14) {
            cardTopRail(label: template.title, icon: template.symbol)

            HStack(alignment: .center, spacing: compact ? 12 : 16) {
                if let attachment, let image = ImageCache.shared.image(for: attachment) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: compact ? 50 : 68, height: compact ? 62 : 84)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(.white.opacity(0.22), lineWidth: 1)
                        )
                }

                VStack(alignment: .leading, spacing: compact ? 6 : 10) {
                    Text(title.ifBlank(template.title))
                        .font(.system(size: compact ? 17 : 20, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(maskIdentifier(fields.firstValue("Passport number", "ID number", "License number")))
                        .font(.system(size: compact ? 13 : 15, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }

            Spacer(minLength: 0)

            HStack(alignment: .bottom, spacing: 16) {
                CardMetaField(
                    label: "Holder",
                    value: fields.firstValue("Full name", "Surname", "Given names")
                )
                if !compact {
                    let dob = fields.value("Date of birth")
                    if !dob.isEmpty {
                        CardMetaField(label: "DOB", value: dob)
                    }
                }
                Spacer(minLength: 4)
                let exp = fields.value("Expiry")
                if !exp.isEmpty {
                    CardMetaField(label: "Expires", value: exp, alignment: .trailing)
                } else {
                    let nat = fields.firstValue("Nationality", "Country/State")
                    if !nat.isEmpty {
                        CardMetaField(label: template == .driversLicense ? "Region" : "Nationality", value: nat, alignment: .trailing)
                    }
                }
            }
        }
    }

    private var paymentCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            cardTopRail(
                label: fields.value("Issuer").ifBlank("Payment Card"),
                icon: "creditcard.fill"
            )

            Spacer(minLength: compact ? 6 : 10)

            HStack(spacing: 12) {
                emvChip
                VStack(alignment: .leading, spacing: 2) {
                    if !title.isEmpty && title.localizedCaseInsensitiveCompare(fields.value("Issuer")) != .orderedSame {
                        Text(title)
                            .font(.system(size: compact ? 13 : 15, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }

            Spacer(minLength: compact ? 8 : 12)

            Text(maskCard(fields.firstValue("Number", "Card number")))
                .font(.system(size: compact ? 16 : 21, weight: .semibold, design: .monospaced))
                .tracking(compact ? 1.0 : 1.6)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Spacer(minLength: compact ? 8 : 12)

            HStack(alignment: .bottom) {
                CardMetaField(label: "Cardholder", value: fields.value("Cardholder"))
                Spacer(minLength: Theme.space3)
                CardMetaField(label: "Expires", value: formattedExpiry(fields.value("Expiry")), alignment: .trailing)
            }
        }
    }

    private var emvChip: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.94, green: 0.84, blue: 0.58),
                            Color(red: 0.72, green: 0.58, blue: 0.30)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            VStack(spacing: 4) {
                Rectangle().fill(.black.opacity(0.22)).frame(height: 0.75)
                Rectangle().fill(.black.opacity(0.22)).frame(height: 0.75)
            }
            .padding(.horizontal, 4)
            HStack(spacing: 8) {
                Rectangle().fill(.black.opacity(0.22)).frame(width: 0.75)
                Rectangle().fill(.black.opacity(0.22)).frame(width: 0.75)
            }
            .padding(.vertical, 3)
        }
        .frame(width: compact ? 30 : 38, height: compact ? 22 : 28)
        .overlay(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .stroke(.white.opacity(0.35), lineWidth: 0.6)
        )
        .accessibilityHidden(true)
    }

    private var documentCard: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 14) {
            cardTopRail(label: template.title, icon: template.symbol)

            Text(title.ifBlank(template.title))
                .font(.system(size: compact ? 17 : 20, weight: .bold))
                .lineLimit(1)

            Spacer(minLength: 0)

            let previewFields = fields.filter { !$0.value.isEmpty }.prefix(compact ? 2 : 3)
            if !previewFields.isEmpty {
                HStack(alignment: .bottom, spacing: 16) {
                    ForEach(Array(previewFields)) { field in
                        CardMetaField(label: field.name, value: displayValue(field))
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private var apiKeyCard: some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 14) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text("API KEY")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.8)
                }
                .foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.white.opacity(0.12), in: Capsule())

                Spacer(minLength: 4)

                let env = fields.value("Environment")
                if !env.isEmpty {
                    Text(env.uppercased())
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(envColor(env))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(envColor(env).opacity(0.18), in: Capsule())
                }
            }

            Text(fields.value("Service").ifBlank(title.ifBlank("API Key")))
                .font(.system(size: compact ? 17 : 20, weight: .bold))
                .lineLimit(1)

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Image(systemName: "terminal.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(template.accentColor)
                Text(maskSecret(fields.firstValue("Key", "Secret")))
                    .font(.system(size: compact ? 13 : 15, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(.white.opacity(0.1), lineWidth: 0.75)
            )
        }
    }

    private func envColor(_ env: String) -> Color {
        let lower = env.lowercased()
        if lower.contains("prod") { return Theme.danger }
        if lower.contains("stag") { return Theme.warning }
        return Theme.success
    }

    private var noteCard: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 12) {
            cardTopRail(label: "Secure Note", icon: "note.text")

            Text(title.ifBlank("Secure Note"))
                .font(.system(size: compact ? 17 : 20, weight: .bold))
                .foregroundStyle(Color(red: 1.0, green: 0.95, blue: 0.82))
                .lineLimit(1)

            Text(fields.value("Content").ifBlank("No content yet"))
                .font(.system(size: compact ? 13 : 14))
                .foregroundStyle(.white.opacity(0.78))
                .lineSpacing(3)
                .lineLimit(compact ? 3 : 7)

            Spacer(minLength: 0)
        }
    }

    private var qrCard: some View {
        HStack(spacing: compact ? 14 : 18) {
            if let image = QRCode.makeImage(from: fields.value("Data")) {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .padding(compact ? 7 : 10)
                    .background(.white, in: RoundedRectangle(cornerRadius: compact ? 12 : 14, style: .continuous))
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 3)
                    .frame(width: compact ? 92 : 132, height: compact ? 92 : 132)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(.white.opacity(0.12))
                    Image(systemName: "qrcode")
                        .font(.system(size: compact ? 36 : 52))
                        .foregroundStyle(.white.opacity(0.75))
                }
                .frame(width: compact ? 92 : 132, height: compact ? 92 : 132)
            }

            VStack(alignment: .leading, spacing: 8) {
                let qrType = fields.value("QR type").ifBlank("QR Code")
                Text(qrType.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.14), in: Capsule())

                Text(title.ifBlank("QR Code"))
                    .font(.system(size: compact ? 16 : 19, weight: .bold))
                    .lineLimit(2)

                Text(fields.value("Data").ifBlank("Scannable code"))
                    .font(.system(size: compact ? 11 : 12, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(compact ? 2 : 3)

                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - Masking helpers

    private func maskCard(_ number: String) -> String {
        let digits = number.digitsOnly
        guard digits.count > 4 else { return number.ifBlank("•••• •••• •••• ••••") }
        return "•••• •••• •••• \(digits.suffix(4))"
    }

    private func maskSecret(_ value: String) -> String {
        guard !value.isEmpty else { return "••••••••••••••••" }
        return String(repeating: "•", count: min(value.count, 18))
    }

    private func maskIdentifier(_ value: String) -> String {
        let significant = value.filter { !$0.isWhitespace }
        guard significant.count > 4 else { return maskSecret(value) }
        return "•••• \(significant.suffix(4))"
    }

    private func displayValue(_ field: VaultField) -> String {
        if field.name.looksSecretFieldName {
            return maskSecret(field.value)
        }
        if template == .paymentCard,
           field.name.localizedCaseInsensitiveCompare("Number") == .orderedSame ||
           field.name.lowercased().contains("card number") {
            return maskCard(field.value)
        }
        return field.value
    }

    private func formattedExpiry(_ value: String) -> String {
        let digits = value.digitsOnly
        guard digits.count == 4 else { return value }
        return "\(digits.prefix(2))/\(digits.suffix(2))"
    }
}

private struct CardMetaField: View {
    let label: String
    let value: String
    var alignment: HorizontalAlignment = .leading

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.white.opacity(0.58))
                .lineLimit(1)
            Text(value.ifBlank("—"))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.95))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }
}

// MARK: - Subtle Security Watermarks

private struct SecurityRingsPattern: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .stroke(.white.opacity(0.05), lineWidth: 1)
                        .frame(width: CGFloat(90 + i * 44), height: CGFloat(90 + i * 44))
                }
            }
            .position(x: proxy.size.width * 0.88, y: proxy.size.height * 0.22)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct PaymentCardArcPattern: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Circle()
                    .fill(.white.opacity(0.04))
                    .frame(width: proxy.size.width * 0.9, height: proxy.size.width * 0.9)
                    .offset(x: proxy.size.width * 0.36, y: -proxy.size.height * 0.38)
                Circle()
                    .stroke(.white.opacity(0.06), lineWidth: 1)
                    .frame(width: proxy.size.width * 0.65, height: proxy.size.width * 0.65)
                    .offset(x: proxy.size.width * 0.42, y: proxy.size.height * 0.32)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct DotGridPattern: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 18
            for x in stride(from: step / 2, to: size.width, by: step) {
                for y in stride(from: step / 2, to: size.height, by: step) {
                    let rect = CGRect(x: x, y: y, width: 1.5, height: 1.5)
                    context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(0.06)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Slow diagonal highlight drifting across hero cards.
private struct ShineSweep: View {
    let cornerRadius: CGFloat

    @Environment(\.ambientMotionEnabled) private var ambientMotionEnabled
    @State private var offset: CGFloat = -1.4

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            .white.opacity(0.0),
                            .white.opacity(0.08),
                            .white.opacity(0.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: width * 0.5)
                .rotationEffect(.degrees(24))
                .offset(x: offset * width, y: -height * 0.35)
                .blendMode(.overlay)
                .onAppear {
                    guard ambientMotionEnabled else { return }
                    withAnimation(.easeInOut(duration: 7.5).repeatForever(autoreverses: false)) {
                        offset = 1.4
                    }
                }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

@MainActor
final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSData, UIImage>()
    private init() {}

    func image(for data: Data) -> UIImage? {
        let nsData = data as NSData
        if let cached = cache.object(forKey: nsData) {
            return cached
        }
        if let image = UIImage(data: data) {
            cache.setObject(image, forKey: nsData)
            return image
        }
        return nil
    }
}

private extension VaultTemplate {
    var usesScannedPreviewOnMainPage: Bool {
        switch self {
        case .idCard, .driversLicense, .paymentCard, .passport, .birthCertificate:
            true
        case .bankAccount, .taxNumber, .apiKey, .note, .qrCode:
            false
        }
    }
}

// MARK: - Previews

#Preview("Hero Card — Payment", traits: .sizeThatFitsLayout) {
    VaultHeroCard(
        template: .paymentCard,
        title: "Platinum Rewards",
        fields: [
            VaultField(name: "Issuer", value: "Kryptos Bank"),
            VaultField(name: "Cardholder", value: "Faizal Zain"),
            VaultField(name: "Number", value: "4539 1234 5678 9012"),
            VaultField(name: "Expiry", value: "09/28")
        ],
        attachment: nil
    )
    .padding()
    .background(Theme.background)
    .preferredColorScheme(.dark)
}

#Preview("Hero Card — Passport", traits: .sizeThatFitsLayout) {
    VaultHeroCard(
        template: .passport,
        title: "Malaysian Passport",
        fields: [
            VaultField(name: "Passport number", value: "A12345678"),
            VaultField(name: "Full name", value: "Faizal Zain"),
            VaultField(name: "Nationality", value: "MYS"),
            VaultField(name: "Date of birth", value: "1990-01-01"),
            VaultField(name: "Expiry", value: "2031-04-12")
        ],
        attachment: nil
    )
    .padding()
    .background(Theme.background)
    .preferredColorScheme(.dark)
}
