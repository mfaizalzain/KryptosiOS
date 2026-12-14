import SwiftData
import SwiftUI

struct EntryDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let record: VaultEntryRecord
    @State private var showingEditor = false
    @State private var showingAttachmentViewer = false
    @State private var confirmingDelete = false
    @State private var revealedFields = Set<UUID>()
    @State private var copiedFieldID: UUID?
    @State private var qrPayload: QRPayload?

    @State private var fields: [VaultField] = []
    @State private var attachment: Data? = nil
    @State private var isLoading = true
    @State private var decryptError: String? = nil
    @State private var toastMessage: String? = nil
    @State private var toastSubtitle: String? = nil
    @State private var toastTask: Task<Void, Never>? = nil

    var body: some View {
        ZStack {
            if isLoading {
                loadingState
            } else if let decryptError {
                ContentUnavailableView(
                    "Unable to decrypt",
                    systemImage: "exclamationmark.lock",
                    description: Text(decryptError)
                )
            } else {
                detailContent
            }

            toastOverlay
        }
        .vaultBackground(accentGlow: record.template.accentColor)
        .navigationTitle(record.title.ifBlank(record.template.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background.opacity(0.9), for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Edit") {
                    Haptics.light()
                    showingEditor = true
                }
                .fontWeight(.semibold)

                Menu {
                    Button {
                        shareEntry()
                    } label: {
                        Label("Share via Kryptos QR", systemImage: "qrcode")
                    }

                    if record.template == .qrCode, let rawValue = originalQRValue, !rawValue.isEmpty {
                        Button {
                            qrPayload = QRPayload(
                                value: rawValue,
                                title: record.title,
                                subtitle: "Scannable by any standard QR reader"
                            )
                        } label: {
                            Label("Show original QR", systemImage: "viewfinder")
                        }
                    }

                    if let primary = record.template.primaryCopyField(from: populatedFields) {
                        Button {
                            copy(primary)
                        } label: {
                            Label("Copy \(primary.name)", systemImage: "doc.on.doc")
                        }
                    }

                    Divider()

                    Button(role: .destructive) {
                        confirmingDelete = true
                    } label: {
                        Label("Delete Entry", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 17, weight: .semibold))
                }
                .accessibilityLabel("More actions")
            }
        }
        .sheet(isPresented: $showingEditor) {
            EntryEditorView(record: record, ownerId: record.ownerId)
        }
        .sheet(item: $qrPayload) { payload in
            QRShareView(payload: payload)
        }
        .fullScreenCover(isPresented: $showingAttachmentViewer) {
            if let attachment, let image = UIImage(data: attachment) {
                AttachmentLightboxView(
                    image: image,
                    title: record.title.ifBlank(record.template.title)
                )
            }
        }
        .alert("Delete this entry?", isPresented: $confirmingDelete) {
            Button("Delete", role: .destructive) {
                let id = record.id
                dismiss()
                modelContext.delete(record)
                try? modelContext.save()
                ExpiryReminderService.shared.cancelReminders(for: id)
                Haptics.success()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently removes \(record.title.ifBlank("this entry")) from your vault.")
        }
        .task { decryptRecord() }
        .onChange(of: record.updatedAt) { _, _ in decryptRecord() }
        .onDisappear { toastTask?.cancel() }
    }

    // MARK: - States

    private var loadingState: some View {
        VStack(spacing: Theme.space3) {
            ProgressView()
                .tint(Theme.accent)
            Text("Decrypting securely…")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var detailContent: some View {
        ScrollView {
            VStack(spacing: Theme.space5) {
                heroSection
                quickActionBar

                if let status = ExpiryStatus(date: expiryDate) {
                    expiryBanner(status)
                }

                if !populatedFields.isEmpty {
                    valuesSection
                }

                if let attachment, !heroShowsAttachment, let image = UIImage(data: attachment) {
                    attachmentSection(image)
                }

                metadataFooter
            }
            .padding(.horizontal, Theme.space4)
            .padding(.top, Theme.space3)
            .padding(.bottom, Theme.space8)
        }
        .scrollIndicators(.hidden)
    }

    private var heroSection: some View {
        Group {
            if heroShowsAttachment {
                Button {
                    Haptics.light()
                    showingAttachmentViewer = true
                } label: {
                    VaultHeroCard(template: record.template, title: record.title, fields: fields, attachment: attachment)
                }
                .buttonStyle(PressableButtonStyle(amount: 0.985))
                .accessibilityHint("Double tap to view full screen")
            } else {
                VaultHeroCard(template: record.template, title: record.title, fields: fields, attachment: attachment)
            }
        }
        .frame(maxWidth: 380)
        .frame(maxWidth: .infinity)
        .shadow(color: record.template.accentColor.opacity(0.18), radius: 24, y: 10)
    }

    // MARK: - Quick Actions Strip

    private var quickActionBar: some View {
        HStack(spacing: 10) {
            if let primary = record.template.primaryCopyField(from: populatedFields) {
                QuickActionPill(
                    title: "Copy",
                    icon: copiedFieldID == primary.id ? "checkmark" : "doc.on.doc",
                    tint: copiedFieldID == primary.id ? Theme.success : Theme.accent
                ) {
                    copy(primary)
                }
            }

            if !sensitiveFields.isEmpty {
                let allRevealed = sensitiveFields.allSatisfy { revealedFields.contains($0.id) }
                QuickActionPill(
                    title: allRevealed ? "Hide" : "Reveal",
                    icon: allRevealed ? "eye.slash" : "eye",
                    tint: Theme.textPrimary
                ) {
                    Haptics.selection()
                    withAnimation(Theme.snappy) {
                        if allRevealed {
                            revealedFields.removeAll()
                        } else {
                            sensitiveFields.forEach { revealedFields.insert($0.id) }
                        }
                    }
                }
            }

            QuickActionPill(
                title: "Share QR",
                icon: "qrcode",
                tint: Theme.textPrimary
            ) {
                Haptics.light()
                shareEntry()
            }

            if record.template == .qrCode, let rawValue = originalQRValue, !rawValue.isEmpty {
                QuickActionPill(
                    title: "Original",
                    icon: "viewfinder",
                    tint: record.template.accentColor
                ) {
                    Haptics.light()
                    qrPayload = QRPayload(
                        value: rawValue,
                        title: record.title,
                        subtitle: "Scannable by any standard QR reader"
                    )
                }
            }
        }
    }

    private func expiryBanner(_ status: ExpiryStatus) -> some View {
        HStack(spacing: Theme.space3) {
            ZStack {
                Circle()
                    .fill(status.tint.opacity(0.16))
                    .frame(width: 36, height: 36)
                Image(systemName: status.symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(status.tint)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(status.label)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                if let reminderText {
                    Text(reminderText)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                .fill(status.tint.opacity(0.09))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                .stroke(status.tint.opacity(0.28), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private var valuesSection: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            VaultSectionHeader(
                title: "Details",
                symbol: "list.bullet.rectangle.portrait",
                tint: record.template.accentColor,
                trailingText: "\(populatedFields.count)"
            )

            VaultCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(populatedFields.enumerated()), id: \.element.id) { index, field in
                        if index > 0 { VaultDivider(leadingInset: Theme.space4) }
                        FieldRow(
                            template: record.template,
                            field: field,
                            sensitive: isSensitive(field),
                            revealed: !isSensitive(field) || revealedFields.contains(field.id),
                            isCopied: copiedFieldID == field.id,
                            onToggle: { toggleReveal(field) },
                            onValueTap: {
                                if isSensitive(field) {
                                    withAnimation(Theme.snappy) {
                                        _ = revealedFields.insert(field.id)
                                    }
                                }
                                copy(field)
                            },
                            onCopy: { copy(field) }
                        )
                    }
                }
            }
        }
    }

    private func attachmentSection(_ image: UIImage) -> some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            VaultSectionHeader(title: "Scanned Document", symbol: "doc.viewfinder", tint: record.template.accentColor)

            Button {
                Haptics.light()
                showingAttachmentViewer = true
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
                                .stroke(Theme.specularStroke, lineWidth: 1)
                        )

                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 11, weight: .bold))
                        Text("Expand")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(.black.opacity(0.62), in: Capsule())
                    .padding(12)
                }
            }
            .buttonStyle(PressableButtonStyle(amount: 0.985))
            .accessibilityLabel("View scanned attachment full screen")
        }
    }

    private var metadataFooter: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 10, weight: .semibold))
                Text("AES-256-GCM · Updated \(record.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(Theme.textTertiary)

            Text("Tap any value to copy. Clipboard clears automatically after 30 seconds.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textTertiary.opacity(0.8))
                .multilineTextAlignment(.center)
        }
        .padding(.top, Theme.space2)
        .padding(.horizontal, Theme.space4)
    }

    @ViewBuilder
    private var toastOverlay: some View {
        VStack {
            Spacer()
            if let toastMessage {
                VaultToast(message: toastMessage, subtitle: toastSubtitle)
                    .padding(.bottom, Theme.space6)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(Theme.springSoft, value: toastMessage)
        .allowsHitTesting(false)
    }

    // MARK: - Derived data

    private var populatedFields: [VaultField] {
        fields.filter { !$0.value.isEmpty }
    }

    private var sensitiveFields: [VaultField] {
        populatedFields.filter { isSensitive($0) }
    }

    private var expiryDate: Date? {
        ExpiryReminderService.shared.expiryDate(forFields: fields, template: record.template)
    }

    private var reminderText: String? {
        guard ExpiryReminderService.shared.isEnabled, let expiry = expiryDate else { return nil }
        let formatted = expiry.formatted(date: .abbreviated, time: .omitted)
        if expiry < .now {
            return "Expired on \(formatted). Update the Expiry field to reschedule reminders."
        }
        return "Reminders scheduled 30, 7, and 1 day before \(formatted)."
    }

    private var heroShowsAttachment: Bool {
        guard attachment != nil else { return false }
        switch record.template {
        case .idCard, .driversLicense, .paymentCard, .passport, .birthCertificate:
            return true
        case .bankAccount, .taxNumber, .apiKey, .note, .qrCode:
            return false
        }
    }

    private var originalQRValue: String? {
        fields.first { $0.name.localizedCaseInsensitiveCompare("Data") == .orderedSame }?.value
            ?? fields.first?.value
    }

    // MARK: - Actions

    private func decryptRecord() {
        isLoading = true
        decryptError = nil
        let encryptedFields = record.encryptedFields
        let encryptedAttachment = record.encryptedAttachment

        Task {
            do {
                let decryptedFields = try await Task.detached(priority: .userInitiated) {
                    try VaultCrypto.shared.decodeFields(encryptedFields)
                }.value

                let decryptedAttachment = try await Task.detached(priority: .userInitiated) {
                    try encryptedAttachment.map { try VaultCrypto.shared.open($0) }
                }.value

                self.fields = decryptedFields
                self.attachment = decryptedAttachment
                self.isLoading = false
            } catch {
                self.isLoading = false
                self.decryptError = "This entry's data could not be decrypted. It may be corrupted or encrypted with a different key."
            }
        }
    }

    private func toggleReveal(_ field: VaultField) {
        Haptics.selection()
        withAnimation(Theme.snappy) {
            if revealedFields.contains(field.id) {
                revealedFields.remove(field.id)
            } else {
                revealedFields.insert(field.id)
            }
        }
    }

    private func copy(_ field: VaultField) {
        SecureClipboard.copy(value: field.value)
        Haptics.light()

        withAnimation(Theme.snappy) { copiedFieldID = field.id }
        triggerToast(message: "Copied \(field.name)", subtitle: "Clears clipboard in 30s")

        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if copiedFieldID == field.id {
                withAnimation(Theme.snappy) { copiedFieldID = nil }
            }
        }
    }

    private func shareEntry() {
        let value = QRPayloadBuilder.shareEnvelope(
            template: record.template,
            title: record.title,
            fields: fields
        )
        qrPayload = QRPayload(
            value: value,
            title: record.title,
            subtitle: "Scan from another Kryptos app (iOS or Android) to import offline."
        )
    }

    private func triggerToast(message: String, subtitle: String?) {
        toastTask?.cancel()
        withAnimation(Theme.springSoft) {
            toastMessage = message
            toastSubtitle = subtitle
        }

        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            withAnimation(Theme.springSoft) {
                toastMessage = nil
                toastSubtitle = nil
            }
        }
    }

    private func isSensitive(_ field: VaultField) -> Bool {
        let fieldName = field.name.lowercased()
        if fieldName.looksSecretFieldName {
            return true
        }
        if record.template == .paymentCard {
            return fieldName == "number" || fieldName.contains("card number")
        }
        return false
    }
}

private struct QuickActionPill: View {
    let title: String
    let icon: String
    var tint: Color = Theme.textPrimary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
                    .contentTransition(.symbolEffect(.replace))
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                    .fill(Theme.surfaceGradient)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                    .stroke(Theme.specularStroke, lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle(amount: 0.95))
    }
}

// MARK: - Previews

#Preview("Entry Detail", traits: .sizeThatFitsLayout) {
    NavigationStack {
        EntryDetailView(
            record: VaultEntryRecord(
                ownerId: "preview",
                template: .paymentCard,
                title: "Platinum Rewards",
                encryptedFields: (try? VaultCrypto.shared.encodeFields([
                    VaultField(name: "Issuer", value: "Kryptos Bank"),
                    VaultField(name: "Cardholder", value: "Faizal Zain"),
                    VaultField(name: "Number", value: "4539123456789012"),
                    VaultField(name: "Expiry", value: "0928")
                ])) ?? Data()
            )
        )
    }
    .preferredColorScheme(.dark)
}
