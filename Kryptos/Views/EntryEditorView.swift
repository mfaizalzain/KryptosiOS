import SwiftUI
import SwiftData

struct EntryEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \VaultEntryRecord.updatedAt, order: .reverse) private var allRecords: [VaultEntryRecord]

    let record: VaultEntryRecord?
    let ownerId: String
    let initialQRPayload: String?

    @State private var title: String
    @State private var template: VaultTemplate
    @State private var fields: [VaultField]
    @State private var attachment: Data?
    @State private var activeScan: ScanMode?
    @State private var duplicate: VaultEntryRecord?
    @State private var saveError: String?
    @State private var didApplyInitialQR = false
    @State private var isLoading = false
    @FocusState private var focusedFieldID: UUID?
    @FocusState private var titleFocused: Bool

    init(
        record: VaultEntryRecord?,
        ownerId: String,
        initialTemplate: VaultTemplate = .idCard,
        initialQRPayload: String? = nil
    ) {
        self.record = record
        self.ownerId = ownerId
        self.initialQRPayload = initialQRPayload

        let resolvedTemplate = record?.template ?? initialTemplate
        _title = State(initialValue: record?.title ?? "")
        _template = State(initialValue: resolvedTemplate)

        if record == nil {
            _fields = State(initialValue: resolvedTemplate.defaultFields.map { VaultField(name: $0, value: "") })
            _isLoading = State(initialValue: false)
        } else {
            _fields = State(initialValue: [])
            _isLoading = State(initialValue: true)
        }
        _attachment = State(initialValue: nil)
    }

    private var canSave: Bool {
        !isLoading && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if isLoading {
                    VStack(spacing: Theme.space3) {
                        ProgressView()
                            .tint(Theme.accent)
                        Text("Decrypting securely…")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    editorScrollContent
                }
            }
            .vaultBackground(accentGlow: template.accentColor)
            .navigationTitle(record == nil ? "New Entry" : "Edit Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.background.opacity(0.92), for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textSecondary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Haptics.success()
                        save()
                    }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        titleFocused = false
                        focusedFieldID = nil
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                    .fontWeight(.semibold)
                }
            }
            .task {
                if let record = record, fields.isEmpty && attachment == nil {
                    isLoading = true
                    let encryptedFields = record.encryptedFields
                    let encryptedAttachment = record.encryptedAttachment
                    do {
                        let decryptedFields = try await Task.detached(priority: .userInitiated) {
                            try VaultCrypto.shared.decodeFields(encryptedFields)
                        }.value

                        let decryptedAttachment = try await Task.detached(priority: .userInitiated) {
                            try encryptedAttachment.map { try VaultCrypto.shared.open($0) }
                        }.value

                        await MainActor.run {
                            self.fields = decryptedFields
                            self.attachment = decryptedAttachment
                            self.isLoading = false
                        }
                    } catch {
                        await MainActor.run {
                            self.isLoading = false
                        }
                    }
                } else {
                    isLoading = false
                }

                if !didApplyInitialQR, let payload = initialQRPayload {
                    didApplyInitialQR = true
                    applyQR(payload)
                }
            }
            .sheet(item: $activeScan) { mode in
                switch mode {
                case .document:
                    DocumentScanView(template: template) { parsed, rawText, imageData in
                        applyParsedFields(parsed, fallbackText: rawText)
                        if let imageData { attachment = imageData }
                        activeScan = nil
                    }
                case .qr:
                    NavigationStack {
                        QRScannerView { value in
                            applyQR(value)
                            activeScan = nil
                        }
                        .navigationTitle("Scan QR")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) {
                                Button("Cancel") { activeScan = nil }
                            }
                        }
                    }
                }
            }
            .alert("Potential duplicate", isPresented: Binding(get: { duplicate != nil }, set: { if !$0 { duplicate = nil } })) {
                Button("Save anyway") {
                    let ignored = duplicate
                    duplicate = nil
                    save(skipDuplicate: ignored)
                }
                Button("Cancel", role: .cancel) { duplicate = nil }
            } message: {
                Text("An entry with similar details already exists (\(duplicate?.title ?? "Untitled")). Save this anyway?")
            }
            .alert("Could not save", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(saveError ?? "")
            }
        }
        .presentationBackground(Theme.background)
    }

    // MARK: - Main Editor Layout

    private var editorScrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.space5) {
                // Live compact hero card preview
                VaultHeroCard(
                    template: template,
                    title: title,
                    fields: template == .qrCode ? QRPayloadBuilder.fieldsWithGeneratedData(fields) : fields,
                    attachment: attachment,
                    compact: true
                )
                .shadow(color: template.accentColor.opacity(0.2), radius: 18, y: 8)

                // Template selector strip
                templateSelectorSection

                // Quick camera & QR autofill actions
                scanActionsSection

                // Title section
                titleSection

                // QR content format picker
                if template == .qrCode {
                    qrTypeSection
                }

                // Fields card
                fieldsSection

                // Scanned attachment
                if let attachment, let image = UIImage(data: attachment) {
                    attachmentSection(image)
                }
            }
            .padding(.horizontal, Theme.space4)
            .padding(.top, Theme.space3)
            .padding(.bottom, Theme.space8)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    // MARK: - Sections

    private var templateSelectorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("CATEGORY")
                .font(Theme.captionSmall)
                .tracking(0.8)
                .foregroundStyle(Theme.textTertiary)
                .padding(.horizontal, 4)

            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(VaultTemplate.allCases) { item in
                            let selected = item == template
                            Button {
                                Haptics.selection()
                                withAnimation(Theme.snappy) {
                                    template = item
                                    if fields.allSatisfy({ $0.value.isEmpty }) {
                                        fields = item.defaultFields.map { VaultField(name: $0, value: "") }
                                    }
                                }
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: item.symbol)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(selected ? .white : item.accentColor)
                                    Text(item.title)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(selected ? .white : Theme.textSecondary)
                                }
                                .padding(.horizontal, 13)
                                .frame(height: 38)
                                .background(
                                    Capsule().fill(
                                        selected ? AnyShapeStyle(item.accentColor) : AnyShapeStyle(Theme.surface)
                                    )
                                )
                                .overlay(
                                    Capsule().stroke(selected ? item.accentColor.opacity(0.6) : Theme.stroke, lineWidth: 1)
                                )
                            }
                            .buttonStyle(PressableButtonStyle(amount: 0.94))
                            .id(item)
                            .accessibilityAddTraits(selected ? [.isSelected] : [])
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                .onAppear {
                    proxy.scrollTo(template, anchor: .center)
                }
            }
        }
    }

    private var scanActionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if template.supportsCameraScan {
                    Button {
                        Haptics.light()
                        activeScan = .document
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "doc.viewfinder")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(template.accentColor)
                                .frame(width: 34, height: 34)
                                .background(template.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                            VStack(alignment: .leading, spacing: 1) {
                                Text("Scan Document")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                Text("Auto-fill via OCR")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.textTertiary)
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(11)
                        .background(
                            RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                                .fill(Theme.surfaceGradient)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                                .stroke(Theme.specularStroke, lineWidth: 1)
                        )
                    }
                    .buttonStyle(PressableButtonStyle(amount: 0.97))
                }

                Button {
                    Haptics.light()
                    activeScan = .qr
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "qrcode.viewfinder")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                            .frame(width: 34, height: 34)
                            .background(Theme.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 1) {
                            Text(template == .qrCode ? "Scan QR" : "Import QR")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Text(template == .qrCode ? "Capture payload" : "From Kryptos")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.textTertiary)
                        }

                        Spacer(minLength: 0)
                    }
                    .padding(11)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                            .fill(Theme.surfaceGradient)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                            .stroke(Theme.specularStroke, lineWidth: 1)
                    )
                }
                .buttonStyle(PressableButtonStyle(amount: 0.97))
            }

            Text(scanFooter)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textTertiary)
                .padding(.horizontal, 4)
        }
    }

    private var titleSection: some View {
        VaultCard(padding: Theme.space4) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("TITLE")
                        .font(Theme.captionSmall)
                        .tracking(0.6)
                        .foregroundStyle(template.accentColor)
                    Spacer()
                    if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("Required")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.warning)
                    }
                }

                VaultInputField(isFocused: titleFocused) {
                    TextField("e.g. \(titlePlaceholder)", text: $title)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .focused($titleFocused)
                        .textInputAutocapitalization(.words)
                }
            }
        }
    }

    private var titlePlaceholder: String {
        switch template {
        case .passport: "Malaysian Passport"
        case .paymentCard: "Platinum Visa"
        case .idCard: "National ID"
        case .driversLicense: "Driver's License"
        case .birthCertificate: "Birth Certificate"
        case .bankAccount: "Main Savings Account"
        case .taxNumber: "Personal Tax ID"
        case .apiKey: "OpenAI Production Key"
        case .note: "Recovery Codes"
        case .qrCode: "Home Wi-Fi"
        }
    }

    private var qrTypeSection: some View {
        VaultCard(padding: Theme.space4) {
            VStack(alignment: .leading, spacing: 10) {
                VaultSectionHeader(title: "QR Content Type", symbol: "qrcode", tint: template.accentColor)

                QRTypePicker(selected: QRPayloadBuilder.selectedType(from: fields)) { type in
                    Haptics.selection()
                    withAnimation(Theme.snappy) {
                        fields = QRPayloadBuilder.defaultFields(for: type)
                        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            title = type.defaultTitle
                        }
                    }
                }

                Text("Standard formats let any phone camera open Wi-Fi, contacts, maps, events, or payments directly.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }

    private var fieldsSection: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            VaultSectionHeader(
                title: "Fields",
                symbol: "list.bullet.rectangle",
                tint: template.accentColor,
                trailingText: "\(fields.count)"
            )

            VaultCard(padding: Theme.space4) {
                VStack(spacing: Theme.space4) {
                    ForEach($fields) { $field in
                        let isDefault = template.defaultFields.contains {
                            $0.localizedCaseInsensitiveCompare(field.name) == .orderedSame
                        }
                        let fieldID = field.id

                        FieldEditorRow(
                            template: template,
                            field: $field,
                            isDefault: isDefault,
                            nameFieldFocus: $focusedFieldID,
                            onDelete: fields.count > 1 ? {
                                Haptics.light()
                                withAnimation(Theme.snappy) {
                                    fields.removeAll { $0.id == fieldID }
                                }
                            } : nil
                        )

                        if field.id != fields.last?.id {
                            VaultDivider()
                        }
                    }

                    Button {
                        Haptics.light()
                        withAnimation(Theme.snappy) {
                            addCustomField()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 15, weight: .semibold))
                            Text("Add Custom Field")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .foregroundStyle(Theme.accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Theme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                                .stroke(Theme.accent.opacity(0.26), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        )
                    }
                    .buttonStyle(PressableButtonStyle(amount: 0.97))
                }
            }

            reminderHint
                .padding(.horizontal, 4)
        }
    }

    private func attachmentSection(_ image: UIImage) -> some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            VaultSectionHeader(title: "Attachment", symbol: "paperclip", tint: template.accentColor)

            VaultCard(padding: Theme.space3) {
                VStack(spacing: Theme.space3) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous))

                    Button(role: .destructive) {
                        Haptics.light()
                        withAnimation(Theme.snappy) {
                            self.attachment = nil
                        }
                    } label: {
                        Label("Remove Attachment", systemImage: "trash")
                    }
                    .buttonStyle(DestructiveButtonStyle(height: 44))
                }
            }
        }
    }

    @ViewBuilder
    private var reminderHint: some View {
        if let expiry = ExpiryReminderService.shared.expiryDate(forFields: fields, template: template) {
            HStack(spacing: 8) {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.accent)
                Text("Reminders scheduled 30, 7, and 1 day before \(expiry.formatted(date: .abbreviated, time: .omitted)).")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
        } else {
            Text("Tip: Include an “Expiry” field with a date (e.g. 12/2028) to receive automatic renewal reminders.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private var scanFooter: String {
        switch template {
        case .passport:
            "Scan the photo page to prefill passport details via on-device OCR."
        case .paymentCard:
            "Camera scan extracts visible card text locally — you can review every field."
        case .qrCode:
            "Point the camera at any QR code to store and regenerate it anytime."
        case .apiKey, .note:
            "Scan a QR shared from another Kryptos device to import instantly."
        default:
            "Scans run 100% on-device. Review or edit any field before saving."
        }
    }

    // MARK: - Persistence & Helpers

    private func save(skipDuplicate: VaultEntryRecord? = nil) {
        if let duplicate = findDuplicate(), duplicate.id != skipDuplicate?.id {
            self.duplicate = duplicate
            return
        }

        do {
            let savableFields = template == .qrCode ? QRPayloadBuilder.fieldsWithGeneratedData(fields) : fields
            let encryptedFields = try VaultCrypto.shared.encodeFields(savableFields)
            let encryptedAttachment = try attachment.map { try VaultCrypto.shared.seal($0) }
            let saved: VaultEntryRecord
            if let record {
                record.template = template
                record.title = title
                record.encryptedFields = encryptedFields
                record.encryptedAttachment = encryptedAttachment
                record.updatedAt = .now
                saved = record
            } else {
                let inserted = VaultEntryRecord(
                    ownerId: ownerId,
                    template: template,
                    title: title,
                    encryptedFields: encryptedFields,
                    encryptedAttachment: encryptedAttachment
                )
                modelContext.insert(inserted)
                saved = inserted
            }
            try modelContext.save()
            Task { await ExpiryReminderService.shared.scheduleReminders(for: saved) }
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }

    private func findDuplicate() -> VaultEntryRecord? {
        let titleKey = title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let identifiers = duplicateKeys(for: template).compactMap { key in
            fields.first { $0.name.localizedCaseInsensitiveCompare(key) == .orderedSame }?.value.normalizedIdentifier
        }.filter { !$0.isEmpty }

        return allRecords.first { existing in
            guard existing.ownerId == ownerId, existing.id != record?.id else { return false }
            if !titleKey.isEmpty && existing.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == titleKey {
                return true
            }
            guard existing.template == template, !identifiers.isEmpty else { return false }
            let existingFields = (try? VaultCrypto.shared.decodeFields(existing.encryptedFields)) ?? []
            return duplicateKeys(for: template).contains { key in
                guard let value = existingFields.first(where: { $0.name.localizedCaseInsensitiveCompare(key) == .orderedSame })?.value.normalizedIdentifier else {
                    return false
                }
                return identifiers.contains(value)
            }
        }
    }

    private func duplicateKeys(for template: VaultTemplate) -> [String] {
        switch template {
        case .idCard: ["ID number"]
        case .passport: ["Passport number"]
        case .driversLicense: ["License number"]
        case .birthCertificate: ["Registration number"]
        case .paymentCard: ["Number"]
        case .bankAccount: ["Account number", "IBAN"]
        case .taxNumber: ["Tax number"]
        case .apiKey: ["Key"]
        case .note: []
        case .qrCode: ["Data"]
        }
    }

    private func applyParsedFields(_ parsed: [VaultField], fallbackText: String?) {
        if parsed.isEmpty, let fallbackText, !fallbackText.isEmpty {
            mergeField(name: template == .qrCode ? "Data" : "Scanned text", value: fallbackText)
            return
        }
        parsed.forEach { mergeField(name: $0.name, value: $0.value) }
    }

    private func applyQR(_ value: String) {
        if
            let data = value.data(using: .utf8),
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        {
            if
                object["kryptos"] != nil,
                let fieldDict = object["fields"] as? [String: Any]
            {
                if
                    let templateRaw = object["template"] as? String,
                    let incoming = VaultTemplate(rawValue: templateRaw),
                    incoming != template
                {
                    template = incoming
                    fields = incoming.defaultFields.map { VaultField(name: $0, value: "") }
                }
                if
                    let incomingTitle = object["title"] as? String,
                    !incomingTitle.isEmpty
                {
                    title = incomingTitle
                }
                fieldDict.keys.sorted().forEach { key in
                    mergeField(name: key, value: "\(fieldDict[key] ?? "")")
                }
            } else {
                object.keys.sorted().forEach { key in
                    mergeField(name: key, value: "\(object[key] ?? "")")
                }
            }
        } else {
            mergeField(name: template == .qrCode ? "Data" : "Scanned text", value: value)
        }
    }

    private func addCustomField() {
        let base = "Custom field"
        var candidate = base
        var suffix = 2
        while fields.contains(where: { $0.name.localizedCaseInsensitiveCompare(candidate) == .orderedSame }) {
            candidate = "\(base) \(suffix)"
            suffix += 1
        }
        let field = VaultField(name: candidate, value: "")
        fields.append(field)
        focusedFieldID = field.id
    }

    private func mergeField(name: String, value: String) {
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if let index = fields.firstIndex(where: { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }) {
            fields[index].value = sanitized(value: value, fieldName: fields[index].name)
        } else {
            fields.append(VaultField(name: name, value: sanitized(value: value, fieldName: name)))
        }
    }

    private func sanitized(value: String, fieldName: String) -> String {
        FieldInputRules.sanitize(value, for: template, fieldName: fieldName)
    }
}

private enum ScanMode: Identifiable {
    case document
    case qr

    var id: String {
        switch self {
        case .document: "document"
        case .qr: "qr"
        }
    }
}
