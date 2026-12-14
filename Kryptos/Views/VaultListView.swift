import SwiftData
import SwiftUI

struct VaultListView: View {
    private final class DecryptedFieldCache {
        var store: [UUID: (updatedAt: Date, fields: [VaultField])] = [:]
    }

    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var auth: GoogleAuthService
    @EnvironmentObject private var billing: BillingService
    @EnvironmentObject private var gate: BiometricGate
    @Query(sort: \VaultEntryRecord.updatedAt, order: .reverse) private var allRecords: [VaultEntryRecord]

    @State private var searchText = ""
    @FocusState private var searchFocused: Bool
    @State private var selectedTemplate: VaultTemplate?
    @State private var editorDraftTemplate: VaultTemplate?
    @State private var showingEditor = false
    @State private var showingSettings = false
    @State private var showingQRScanner = false
    @State private var importedQRPayload: String?
    @State private var quickSharePayload: QRPayload?
    @State private var pendingDelete: VaultEntryRecord?
    @State private var copiedRecordID: UUID?
    @State private var toastMessage: String?
    @State private var toastSubtitle: String?
    @State private var toastTask: Task<Void, Never>?
    @State private var fieldCache = DecryptedFieldCache()

    private var ownerId: String { auth.account?.id ?? "local" }
    private var records: [VaultEntryRecord] { allRecords.filter { $0.ownerId == ownerId } }
    private var reachedLimit: Bool { !billing.isPremium && records.count >= BillingService.freeEntryLimit }

    private var isFiltering: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || selectedTemplate != nil
    }

    private var totalFilteredCount: Int {
        filteredGroups.reduce(0) { $0 + $1.records.count }
    }

    var body: some View {
        NavigationStack {
            content
        }
        .task { await ExpiryReminderService.shared.sync(records: records) }
        .onChange(of: records.map(\.updatedAt)) { _, _ in
            Task { await ExpiryReminderService.shared.sync(records: records) }
        }
        .onDisappear { toastTask?.cancel() }
    }

    @ViewBuilder
    private var content: some View {
        ZStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.space6) {
                    header

                    if records.isEmpty {
                        emptyState
                    } else if filteredGroups.isEmpty {
                        noResultsState
                    } else {
                        featuredSection
                        categorySections
                    }
                }
                .padding(.horizontal, Theme.space4)
                .padding(.top, Theme.space2)
                .padding(.bottom, records.isEmpty ? Theme.space6 : 112)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .vaultBackground()

            toastOverlay
        }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .bottom) {
            if !records.isEmpty {
                floatingActionDock
            }
        }
        .navigationDestination(for: UUID.self) { id in
            if let record = allRecords.first(where: { $0.id == id }) {
                EntryDetailView(record: record)
            } else {
                ContentUnavailableView("Entry not found", systemImage: "questionmark.folder")
                    .vaultBackground()
            }
        }
        .sheet(isPresented: $showingEditor, onDismiss: { editorDraftTemplate = nil }) {
            EntryEditorView(
                record: nil,
                ownerId: ownerId,
                initialTemplate: editorDraftTemplate ?? selectedTemplate ?? .idCard
            )
        }
        .sheet(isPresented: $showingSettings) {
            AccountSettingsView()
        }
        .sheet(item: $quickSharePayload) { payload in
            QRShareView(payload: payload)
        }
        .sheet(isPresented: $showingQRScanner) {
            NavigationStack {
                QRScannerView { value in
                    showingQRScanner = false
                    importedQRPayload = value
                }
                .navigationTitle("Scan QR")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Cancel") { showingQRScanner = false }
                    }
                }
            }
        }
        .sheet(item: Binding(get: { importedQRPayload.map { ImportedPayload(value: $0) } }, set: { if $0 == nil { importedQRPayload = nil } })) { payload in
            EntryEditorView(record: nil, ownerId: ownerId, initialQRPayload: payload.value)
        }
        .confirmationDialog(
            "Delete this entry?",
            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let pendingDelete { delete(pendingDelete) }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("This permanently removes \(pendingDelete?.title.ifBlank("this entry") ?? "this entry") from your vault.")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.space4) {
            HStack(alignment: .center, spacing: 12) {
                Image("BrandMark")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 36, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Theme.specularStroke, lineWidth: 1)
                    )
                    .shadow(color: Theme.accent.opacity(0.25), radius: 10, y: 4)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("My Vault")
                        .font(.system(size: 26, weight: .bold))
                        .tracking(-0.4)
                        .foregroundStyle(Theme.textPrimary)

                    headerSubtitle
                }

                Spacer(minLength: 8)

                // Quick manual lock button
                Button {
                    Haptics.medium()
                    gate.lock()
                } label: {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 38, height: 38)
                        .background(Theme.surface, in: Circle())
                        .overlay(Circle().stroke(Theme.specularStroke, lineWidth: 1))
                }
                .buttonStyle(PressableButtonStyle(amount: 0.92))
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("Lock vault")

                // Account & Settings avatar button
                Button {
                    Haptics.light()
                    showingSettings = true
                } label: {
                    Group {
                        if let photoURL = auth.account?.photoURL {
                            AsyncImage(url: photoURL) { image in
                                image.resizable().scaledToFill()
                            } placeholder: {
                                avatarFallback
                            }
                        } else {
                            avatarFallback
                        }
                    }
                    .frame(width: 38, height: 38)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(
                                billing.isPremium ? Theme.proGold.opacity(0.75) : Theme.strokeStrong,
                                lineWidth: billing.isPremium ? 1.5 : 1
                            )
                    )
                }
                .buttonStyle(PressableButtonStyle(amount: 0.92))
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("Account settings")
            }

            if !records.isEmpty {
                searchField
                filterChips
            }
        }
        .padding(.top, Theme.space1)
    }

    private var avatarFallback: some View {
        ZStack {
            Circle().fill(Theme.surfaceRaised)
            Image(systemName: "person.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
        }
    }

    private var headerSubtitle: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.success)

            Text("\(records.count) \(records.count == 1 ? "item" : "items")")
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Theme.textSecondary)

            if hasExpiringSoon {
                Text("·")
                    .foregroundStyle(Theme.textTertiary)
                Text("\(expiringSoonRecords.count) expiring")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.warning)
            } else if !billing.isPremium && records.count >= BillingService.freeEntryLimit - 3 {
                Text("·")
                    .foregroundStyle(Theme.textTertiary)
                Text("\(records.count)/\(BillingService.freeEntryLimit) free")
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(reachedLimit ? Theme.warning : Theme.textTertiary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(searchFocused || !searchText.isEmpty ? Theme.accent : Theme.textTertiary)

            TextField("Search titles, numbers, notes…", text: $searchText)
                .font(Theme.body)
                .foregroundStyle(Theme.textPrimary)
                .focused($searchFocused)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)

            if isFiltering {
                Text("\(totalFilteredCount)")
                    .font(Theme.captionSmall)
                    .monospacedDigit()
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Theme.surfaceRaised, in: Capsule())
            }

            if !searchText.isEmpty {
                Button {
                    withAnimation(Theme.snappy) { searchText = "" }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .frame(height: Theme.controlHeightCompact)
        .background(
            RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                .fill(Theme.surfaceSunken)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                .stroke(
                    searchFocused || !searchText.isEmpty ? Theme.accent.opacity(0.6) : Theme.stroke,
                    lineWidth: 1
                )
        )
        .animation(Theme.snappy, value: searchFocused)
    }

    // MARK: - Category filter chips

    private var filterChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Theme.space2) {
                FilterChip(
                    title: "All",
                    symbol: "square.grid.2x2.fill",
                    count: records.count,
                    selected: selectedTemplate == nil,
                    tint: Theme.accent
                ) {
                    Haptics.selection()
                    withAnimation(Theme.snappy) { selectedTemplate = nil }
                }

                ForEach(VaultTemplate.allCases) { template in
                    let count = records.filter { $0.template == template }.count
                    if count > 0 {
                        FilterChip(
                            title: template.pluralTitle,
                            symbol: template.symbol,
                            count: count,
                            selected: selectedTemplate == template,
                            tint: template.accentColor
                        ) {
                            Haptics.selection()
                            withAnimation(Theme.snappy) {
                                selectedTemplate = selectedTemplate == template ? nil : template
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Featured carousel

    @ViewBuilder
    private var featuredSection: some View {
        if !isFiltering {
            let featured = featuredRecords
            if !featured.isEmpty {
                VStack(alignment: .leading, spacing: Theme.space3) {
                    VaultSectionHeader(
                        title: hasExpiringSoon ? "Needs Attention" : "Quick Access",
                        subtitle: hasExpiringSoon ? "Expiring within 90 days" : "Recently updated",
                        symbol: hasExpiringSoon ? "exclamationmark.triangle.fill" : "sparkles",
                        tint: hasExpiringSoon ? Theme.warning : Theme.accent
                    )
                    FeaturedCarousel(
                        records: featured,
                        fieldsProvider: { decryptedFields(for: $0) }
                    )
                }
            }
        }
    }

    private var hasExpiringSoon: Bool {
        !expiringSoonRecords.isEmpty
    }

    private var expiringSoonRecords: [VaultEntryRecord] {
        let now = Date()
        guard let soon = Calendar.current.date(byAdding: .day, value: 90, to: now) else { return [] }
        return records.filter { record in
            guard let expiry = expiryDate(for: record) else { return false }
            return expiry < soon
        }
    }

    private var featuredRecords: [VaultEntryRecord] {
        var seen = Set<UUID>()
        var featured: [VaultEntryRecord] = []

        for record in expiringSoonRecords where seen.insert(record.id).inserted {
            featured.append(record)
            if featured.count >= 5 { return featured }
        }
        for record in records where seen.insert(record.id).inserted {
            featured.append(record)
            if featured.count >= 5 { break }
        }
        return featured
    }

    private func expiryDate(for record: VaultEntryRecord) -> Date? {
        ExpiryReminderService.shared.expiryDate(forFields: decryptedFields(for: record), template: record.template)
    }

    // MARK: - Category sections

    private var categorySections: some View {
        let groups = filteredGroups
        return VStack(alignment: .leading, spacing: Theme.space6) {
            ForEach(groups, id: \.template) { group in
                VStack(alignment: .leading, spacing: Theme.space3) {
                    VaultSectionHeader(
                        title: group.template.pluralTitle,
                        symbol: group.template.symbol,
                        tint: group.template.accentColor,
                        trailingText: "\(group.records.count)"
                    )

                    VStack(spacing: 10) {
                        ForEach(group.records) { record in
                            let fields = decryptedFields(for: record)
                            let copyField = record.template.primaryCopyField(from: fields)

                            EntryRowCard(
                                record: record,
                                fields: fields,
                                isCopied: copiedRecordID == record.id,
                                canQuickCopy: copyField != nil,
                                onQuickCopy: {
                                    copyPrimaryValue(of: record)
                                }
                            )
                            .contextMenu {
                                if copyField != nil {
                                    Button {
                                        copyPrimaryValue(of: record)
                                    } label: {
                                        Label("Copy \(copyField?.name ?? "main value")", systemImage: "doc.on.doc")
                                    }
                                }
                                Button {
                                    shareQuickQR(for: record)
                                } label: {
                                    Label("Share via QR", systemImage: "qrcode")
                                }
                                Divider()
                                Button(role: .destructive) {
                                    pendingDelete = record
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Empty & no-result states

    private let starterTemplates: [VaultTemplate] = [
        .passport, .paymentCard, .idCard, .bankAccount, .apiKey, .qrCode
    ]

    private var emptyState: some View {
        VStack(spacing: Theme.space6) {
            VStack(spacing: Theme.space4) {
                ZStack {
                    Circle()
                        .fill(Theme.accent.opacity(0.10))
                        .frame(width: 96, height: 96)
                    Circle()
                        .stroke(Theme.accent.opacity(0.25), lineWidth: 1)
                        .frame(width: 96, height: 96)
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(Theme.accentGradient)
                }
                .accessibilityHidden(true)

                VStack(spacing: 6) {
                    Text("Your vault is ready")
                        .font(Theme.titleMedium)
                        .foregroundStyle(Theme.textPrimary)
                    Text("Store passports, payment cards, IDs, and secrets.\nEncrypted locally with zero-knowledge keys.")
                        .font(Theme.body)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.top, Theme.space5)

            // Quick-start template grid
            VStack(alignment: .leading, spacing: Theme.space3) {
                Text("QUICK START")
                    .font(Theme.captionSmall)
                    .tracking(0.8)
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.horizontal, 4)

                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    spacing: 10
                ) {
                    ForEach(starterTemplates) { template in
                        Button {
                            Haptics.light()
                            startNewEntry(template: template)
                        } label: {
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(template.accentColor.opacity(0.16))
                                    Image(systemName: template.symbol)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(template.accentColor)
                                }
                                .frame(width: 36, height: 36)

                                Text(template.title)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                    .lineLimit(1)

                                Spacer(minLength: 0)

                                Image(systemName: "plus")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Theme.textTertiary)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                                    .fill(Theme.surfaceGradient)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                                    .stroke(Theme.specularStroke, lineWidth: 1)
                            )
                        }
                        .buttonStyle(PressableButtonStyle(amount: 0.96))
                    }
                }
            }

            VStack(spacing: Theme.space3) {
                Button {
                    Haptics.light()
                    startNewEntry()
                } label: {
                    Label("Add custom entry", systemImage: "plus")
                }
                .buttonStyle(PrimaryButtonStyle())

                Button {
                    Haptics.light()
                    showingQRScanner = true
                } label: {
                    Label("Scan QR to import", systemImage: "qrcode.viewfinder")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var noResultsState: some View {
        VaultCard(padding: Theme.space6) {
            VStack(spacing: Theme.space4) {
                ZStack {
                    Circle()
                        .fill(Theme.surfaceRaised)
                        .frame(width: 58, height: 58)
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(Theme.textTertiary)
                }
                .accessibilityHidden(true)

                VStack(spacing: 6) {
                    Text("No matching entries")
                        .font(Theme.headline)
                        .foregroundStyle(Theme.textPrimary)
                    Text(noResultsDescription)
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }

                Button {
                    Haptics.light()
                    withAnimation(Theme.snappy) {
                        searchText = ""
                        selectedTemplate = nil
                    }
                } label: {
                    Label("Clear filters", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(SecondaryButtonStyle(height: Theme.controlHeightCompact))
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var noResultsDescription: String {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let selectedTemplate, !query.isEmpty {
            return "Nothing in \(selectedTemplate.pluralTitle) matches “\(query)”."
        }
        if let selectedTemplate {
            return "Nothing in \(selectedTemplate.pluralTitle) yet."
        }
        return "Nothing in your vault matches “\(query)”."
    }

    // MARK: - Floating glassmorphic action dock

    private var floatingActionDock: some View {
        HStack(spacing: 10) {
            Button {
                Haptics.light()
                showingQRScanner = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 17, weight: .semibold))
                    Text("Scan")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, 16)
                .frame(height: 46)
                .background(Theme.surfaceRaised.opacity(0.92), in: Capsule())
                .overlay(Capsule().stroke(Theme.stroke, lineWidth: 1))
            }
            .buttonStyle(PressableButtonStyle(amount: 0.95))
            .accessibilityLabel("Scan a QR code")

            Button {
                Haptics.light()
                startNewEntry()
            } label: {
                Label(
                    reachedLimit ? "Unlock Pro" : "New Entry",
                    systemImage: reachedLimit ? "crown.fill" : "plus"
                )
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(reachedLimit ? Color(red: 0.12, green: 0.08, blue: 0.02) : .white)
                .padding(.horizontal, 20)
                .frame(height: 46)
                .background(
                    Capsule().fill(
                        reachedLimit
                            ? AnyShapeStyle(LinearGradient(colors: [Theme.proGold, Theme.proAmber], startPoint: .topLeading, endPoint: .bottomTrailing))
                            : AnyShapeStyle(Theme.accentGradient)
                    )
                )
                .shadow(
                    color: (reachedLimit ? Theme.proAmber : Theme.accentDeep).opacity(0.4),
                    radius: 12,
                    y: 4
                )
            }
            .buttonStyle(PressableButtonStyle(amount: 0.96))
            .accessibilityHint(reachedLimit ? "Free vaults are limited to \(BillingService.freeEntryLimit) entries" : "")
        }
        .padding(7)
        .background(
            Capsule()
                .fill(Theme.surface.opacity(0.92))
                .shadow(color: .black.opacity(0.5), radius: 22, y: 10)
        )
        .overlay(Capsule().stroke(Theme.specularStroke, lineWidth: 1))
        .padding(.bottom, Theme.space2)
    }

    // MARK: - Toast overlay

    @ViewBuilder
    private var toastOverlay: some View {
        VStack {
            Spacer()
            if let toastMessage {
                VaultToast(message: toastMessage, subtitle: toastSubtitle)
                    .padding(.bottom, records.isEmpty ? Theme.space6 : 86)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(Theme.springSoft, value: toastMessage)
        .allowsHitTesting(false)
    }

    // MARK: - Actions

    private func startNewEntry(template: VaultTemplate? = nil) {
        if reachedLimit {
            showingSettings = true
        } else {
            editorDraftTemplate = template
            showingEditor = true
        }
    }

    private func delete(_ record: VaultEntryRecord) {
        let id = record.id
        fieldCache.store[id] = nil
        modelContext.delete(record)
        try? modelContext.save()
        ExpiryReminderService.shared.cancelReminders(for: id)
        Haptics.success()
        triggerToast(message: "Entry deleted", subtitle: nil)
    }

    private func copyPrimaryValue(of record: VaultEntryRecord) {
        let fields = decryptedFields(for: record)
        guard let field = record.template.primaryCopyField(from: fields) else { return }
        SecureClipboard.copy(value: field.value)
        Haptics.light()

        withAnimation(Theme.snappy) {
            copiedRecordID = record.id
        }
        triggerToast(message: "Copied \(field.name)", subtitle: "Clears clipboard in 30s")

        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if copiedRecordID == record.id {
                withAnimation(Theme.snappy) { copiedRecordID = nil }
            }
        }
    }

    private func shareQuickQR(for record: VaultEntryRecord) {
        let fields = decryptedFields(for: record)
        let value = QRPayloadBuilder.shareEnvelope(
            template: record.template,
            title: record.title,
            fields: fields
        )
        quickSharePayload = QRPayload(value: value, title: record.title)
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

    // MARK: - Derived data

    private var filteredGroups: [(template: VaultTemplate, records: [VaultEntryRecord])] {
        let filtered = records.filter(matchesSearch)
        return VaultTemplate.allCases.compactMap { template in
            if let selectedTemplate, template != selectedTemplate { return nil }
            let items = filtered.filter { $0.template == template }
            return items.isEmpty ? nil : (template, items)
        }
    }

    private func matchesSearch(_ record: VaultEntryRecord) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return true }
        if record.title.lowercased().contains(query) { return true }
        if record.template.pluralTitle.lowercased().contains(query) { return true }
        let fields = decryptedFields(for: record)
        return fields.contains { $0.name.lowercased().contains(query) || $0.value.lowercased().contains(query) }
    }

    private func decryptedFields(for record: VaultEntryRecord) -> [VaultField] {
        if let cached = fieldCache.store[record.id], cached.updatedAt == record.updatedAt {
            return cached.fields
        }
        if fieldCache.store.count > 200 {
            fieldCache.store.removeAll()
        }
        let fields = (try? VaultCrypto.shared.decodeFields(record.encryptedFields)) ?? []
        fieldCache.store[record.id] = (record.updatedAt, fields)
        return fields
    }
}

// MARK: - Filter chip

private struct FilterChip: View {
    let title: String
    let symbol: String
    let count: Int
    let selected: Bool
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(selected ? .white : tint)

                Text(title)
                    .font(.system(size: 13, weight: .semibold))

                Text("\(count)")
                    .font(.system(size: 11, weight: .bold))
                    .monospacedDigit()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(selected ? Color.white.opacity(0.22) : Theme.surfaceRaised, in: Capsule())
            }
            .foregroundStyle(selected ? .white : Theme.textSecondary)
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(
                Capsule().fill(
                    selected
                        ? AnyShapeStyle(tint.opacity(0.9))
                        : AnyShapeStyle(Theme.surface)
                )
            )
            .overlay(
                Capsule().stroke(selected ? tint.opacity(0.5) : Theme.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(PressableButtonStyle(amount: 0.94))
        .accessibilityLabel("\(title), \(count) items")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

// MARK: - Featured carousel

private struct FeaturedCarousel: View {
    let records: [VaultEntryRecord]
    let fieldsProvider: (VaultEntryRecord) -> [VaultField]
    @State private var visibleRecordID: UUID?

    var body: some View {
        VStack(spacing: 12) {
            GeometryReader { proxy in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 14) {
                        ForEach(records) { record in
                            NavigationLink(value: record.id) {
                                HeroCardTile(
                                    record: record,
                                    fields: fieldsProvider(record)
                                )
                                .frame(width: cardWidth(in: proxy.size.width))
                            }
                            .buttonStyle(PressableButtonStyle(amount: 0.98))
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.viewAligned)
                .scrollPosition(id: $visibleRecordID)
                .onAppear {
                    visibleRecordID = visibleRecordID ?? records.first?.id
                }
                .onChange(of: records.map(\.id)) { _, ids in
                    if visibleRecordID.map({ ids.contains($0) }) != true {
                        visibleRecordID = ids.first
                    }
                }
            }

            if records.count > 1 {
                CarouselIndicator(count: records.count, currentIndex: currentIndex)
            }
        }
        .frame(height: records.count > 1 ? 186 : 168)
    }

    private func cardWidth(in availableWidth: CGFloat) -> CGFloat {
        records.count == 1 ? availableWidth : max(284, availableWidth * 0.85)
    }

    private var currentIndex: Int {
        guard
            let visibleRecordID,
            let index = records.firstIndex(where: { $0.id == visibleRecordID })
        else { return 0 }
        return index
    }
}

private struct CarouselIndicator: View {
    let count: Int
    let currentIndex: Int

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == currentIndex ? Theme.accent : Theme.textTertiary.opacity(0.32))
                    .frame(width: index == currentIndex ? 20 : 6, height: 5)
                    .animation(.snappy(duration: 0.2), value: currentIndex)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Card \(currentIndex + 1) of \(count)")
    }
}

private struct HeroCardTile: View {
    let record: VaultEntryRecord
    let fields: [VaultField]

    var body: some View {
        let attachment = record.encryptedAttachment.flatMap { try? VaultCrypto.shared.open($0) }
        VaultHeroCard(
            template: record.template,
            title: record.title,
            fields: fields,
            attachment: attachment,
            compact: true
        )
        .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
    }
}

// MARK: - Vertical entry row card

private struct EntryRowCard: View {
    let record: VaultEntryRecord
    let fields: [VaultField]
    let isCopied: Bool
    let canQuickCopy: Bool
    let onQuickCopy: () -> Void

    private var expiry: Date? {
        guard record.template.supportsExpiryBadge else { return nil }
        return ExpiryReminderService.shared.expiryDate(forFields: fields, template: record.template)
    }

    private var previewSubtitle: String {
        record.template.rowPreview(from: fields)
    }

    var body: some View {
        HStack(spacing: 0) {
            NavigationLink(value: record.id) {
                HStack(spacing: 13) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(record.template.accentColor.opacity(0.14))
                            .overlay(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .stroke(record.template.accentColor.opacity(0.22), lineWidth: 0.75)
                            )
                        Image(systemName: record.template.symbol)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(record.template.accentColor)
                    }
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(record.title.ifBlank(record.template.title))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)

                        HStack(spacing: 6) {
                            Text(previewSubtitle)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(1)

                            if let expiry, let status = ExpiryStatus(date: expiry) {
                                Circle()
                                    .fill(status.tint)
                                    .frame(width: 4, height: 4)
                                Text(status.label)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(status.tint)
                                    .lineLimit(1)
                            }
                        }
                    }

                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if canQuickCopy {
                Button(action: onQuickCopy) {
                    Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isCopied ? Theme.success : Theme.textSecondary)
                        .frame(width: 36, height: 36)
                        .background(
                            (isCopied ? Theme.success.opacity(0.16) : Theme.surfaceRaised.opacity(0.8)),
                            in: Circle()
                        )
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(PressableButtonStyle(amount: 0.88))
                .frame(minWidth: 44, minHeight: 44)
                .accessibilityLabel("Copy primary value")
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary.opacity(0.7))
                    .padding(.trailing, 4)
                    .accessibilityHidden(true)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                .fill(Theme.surfaceGradient)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusMedium, style: .continuous)
                .stroke(Theme.specularStroke, lineWidth: 1)
        )
    }
}

private struct ImportedPayload: Identifiable {
    let value: String
    var id: String { value }
}

// MARK: - Previews

#Preview("Vault Home (dark)", traits: .sizeThatFitsLayout) {
    VaultListView()
        .environmentObject(GoogleAuthService())
        .environmentObject(BillingService())
        .environmentObject(BiometricGate())
        .preferredColorScheme(.dark)
}
