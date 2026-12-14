import SwiftData
import SwiftUI

struct AccountSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var auth: GoogleAuthService
    @EnvironmentObject private var billing: BillingService
    @Query(sort: \VaultEntryRecord.updatedAt, order: .reverse) private var allRecords: [VaultEntryRecord]

    @StateObject private var backup = DriveBackupService()
    @ObservedObject private var reminders = ExpiryReminderService.shared
    @State private var confirmingDeleteAll = false
    @State private var confirmingDriveRestore = false
    @State private var confirmingICloudRestore = false
    @State private var showingPassphraseSheet = false
    @State private var showingRestorePassphrasePrompt = false
    @State private var passphraseDraft = ""
    @State private var passphraseConfirm = ""
    @State private var passphraseError: String?
    @State private var restorePassphrase = ""
    @State private var pendingRestoreKind: RestoreKind?

    private enum RestoreKind {
        case drive
        case iCloud
    }

    private var ownerId: String { auth.account?.id ?? "local" }
    private var records: [VaultEntryRecord] { allRecords.filter { $0.ownerId == ownerId } }

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "v\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.space5) {
                    accountCard
                    proCard
                    passphraseCard
                    backupCard
                    remindersCard
                    aboutCard
                    dangerCard
                }
                .padding(.horizontal, Theme.space4)
                .padding(.top, Theme.space3)
                .padding(.bottom, Theme.space8)
            }
            .scrollIndicators(.hidden)
            .vaultBackground()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.background.opacity(0.92), for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .alert("Delete account and all data?", isPresented: $confirmingDeleteAll) {
                Button("Delete Account", role: .destructive) { deleteAllData() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This permanently removes your Kryptos account from this device along with every vault entry, the encryption key, and all expiry reminders. You will be signed out and this cannot be undone. If you've previously backed up to iCloud or Google Drive, delete those backups separately to remove all copies.")
            }
            .alert("Restore from Google Drive?", isPresented: $confirmingDriveRestore) {
                Button("Restore") {
                    pendingRestoreKind = .drive
                    Task { await restoreFromDrive() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This replaces the current local vault with the latest Google Drive backup.")
            }
            .alert("Restore from iCloud?", isPresented: $confirmingICloudRestore) {
                Button("Restore") {
                    pendingRestoreKind = .iCloud
                    Task { await restoreFromICloud() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This replaces the current local vault with the latest iCloud backup.")
            }
            .sheet(isPresented: $showingPassphraseSheet) {
                passphraseSheet
            }
            .sheet(isPresented: $showingRestorePassphrasePrompt) {
                restorePassphrasePrompt
            }
            .onChange(of: backup.restorePassphraseRequired) { _, required in
                if required {
                    showingRestorePassphrasePrompt = true
                }
            }
        }
        .presentationBackground(Theme.background)
    }

    // MARK: - Profile & Capacity Card

    private var accountCard: some View {
        VaultCard(padding: Theme.space4) {
            VStack(alignment: .leading, spacing: Theme.space4) {
                if let account = auth.account {
                    HStack(spacing: 14) {
                        AsyncImage(url: account.photoURL) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            ZStack {
                                Circle().fill(Theme.surfaceRaised)
                                Image(systemName: "person.fill")
                                    .font(.system(size: 24, weight: .semibold))
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                        .frame(width: 58, height: 58)
                        .clipShape(Circle())
                        .overlay(
                            Circle()
                                .stroke(
                                    billing.isPremium ? Theme.proGold.opacity(0.75) : Theme.accent.opacity(0.45),
                                    lineWidth: 1.5
                                )
                        )

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                Text(account.displayName ?? account.email ?? "Signed in")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                    .lineLimit(1)

                                if billing.isPremium {
                                    VaultChip(text: "PRO", icon: "crown.fill", tint: Theme.proGold)
                                }
                            }

                            if let email = account.email, email != account.displayName {
                                Text(email)
                                    .font(.system(size: 13))
                                    .foregroundStyle(Theme.textSecondary)
                                    .lineLimit(1)
                            }

                            Text("Signed in with \(account.provider.label)")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)
                        }

                        Spacer(minLength: 0)
                    }

                    // Vault usage meter for free tier
                    if !billing.isPremium {
                        let ratio = min(1.0, Double(records.count) / Double(BillingService.freeEntryLimit))
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("Vault capacity")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Theme.textSecondary)
                                Spacer()
                                Text("\(records.count) / \(BillingService.freeEntryLimit) entries")
                                    .font(.system(size: 12, weight: .semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(ratio >= 1 ? Theme.warning : Theme.textSecondary)
                            }

                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Theme.surfaceSunken)
                                    Capsule()
                                        .fill(ratio >= 1 ? Theme.warning : Theme.accent)
                                        .frame(width: max(8, proxy.size.width * ratio))
                                }
                            }
                            .frame(height: 6)
                        }
                        .padding(12)
                        .background(Theme.surfaceSunken.opacity(0.7), in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
                    }

                    VaultDivider()

                    Button {
                        Haptics.light()
                        auth.signOut()
                        dismiss()
                    } label: {
                        HStack {
                            Label("Sign out", systemImage: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.textSecondary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.textTertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    VStack(spacing: 10) {
                        Button {
                            Task { _ = await auth.signInWithApple() }
                        } label: {
                            Label("Sign in with Apple", systemImage: "apple.logo")
                        }
                        .buttonStyle(PrimaryButtonStyle(height: Theme.controlHeightCompact))

                        Button {
                            Task { _ = await auth.signIn() }
                        } label: {
                            Label("Sign in with Google", systemImage: "lock.shield")
                        }
                        .buttonStyle(SecondaryButtonStyle(height: Theme.controlHeightCompact))
                    }
                }
            }
        }
    }

    // MARK: - Pro Upgrade Card

    private var proCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Theme.proGold.opacity(0.16))
                    Image(systemName: "crown.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Theme.proGold)
                }
                .frame(width: 42, height: 42)

                VStack(alignment: .leading, spacing: 2) {
                    Text(billing.isPremium ? "Kryptos Pro Active" : "Upgrade to Kryptos Pro")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(billing.isPremium ? "Unlimited entries & Drive folder backup unlocked." : "One-time unlock · No subscription")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.proGold.opacity(0.9))
                }

                Spacer(minLength: 0)
            }

            if !billing.isPremium {
                VStack(alignment: .leading, spacing: 8) {
                    ProPerkRow(text: "Unlimited vault entries (removes \(BillingService.freeEntryLimit)-entry limit)")
                    ProPerkRow(text: "Visible “KryptosBackups” folder in Google Drive")
                    ProPerkRow(text: "One-time purchase · Support indie development")
                }

                Button {
                    Haptics.medium()
                    Task { await billing.purchasePremium() }
                } label: {
                    Label("Unlock Pro (One-time)", systemImage: "crown.fill")
                        .font(Theme.headline)
                        .foregroundStyle(Color(red: 0.14, green: 0.09, blue: 0.02))
                        .frame(maxWidth: .infinity, minHeight: Theme.controlHeightCompact)
                        .background(
                            LinearGradient(colors: [Theme.proGold, Theme.proAmber], startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: Capsule()
                        )
                        .shadow(color: Theme.proAmber.opacity(0.32), radius: 12, y: 5)
                }
                .buttonStyle(PressableButtonStyle(amount: 0.97))
            }

            HStack {
                Button {
                    Haptics.light()
                    Task { await billing.restorePurchases() }
                } label: {
                    Label("Restore Purchases", systemImage: "arrow.clockwise")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                .buttonStyle(.plain)

                Spacer()
            }

            if let message = billing.message {
                Text(message)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(Theme.space4)
        .background(
            RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
                .fill(Theme.proGradient)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
                .stroke(Theme.proGold.opacity(0.28), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
    }

    // MARK: - Backup Passphrase Card

    private var passphraseCard: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            VaultSectionHeader(
                title: "Backup Security",
                symbol: "key.shield.fill",
                tint: backup.hasBackupPassphrase ? Theme.success : Theme.warning
            )

            VaultCard(padding: Theme.space4) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        Image(systemName: backup.hasBackupPassphrase ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(backup.hasBackupPassphrase ? Theme.success : Theme.warning)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(backup.hasBackupPassphrase ? "Zero-Knowledge Protected" : "Passphrase Recommended")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Text(
                                backup.hasBackupPassphrase
                                    ? "Your vault key is wrapped with your passphrase before cloud upload."
                                    : "Backups currently include the raw encryption key alongside your vault."
                            )
                            .font(.system(size: 12))
                            .foregroundStyle(backup.hasBackupPassphrase ? Theme.textSecondary : Theme.warning.opacity(0.95))
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if backup.hasBackupPassphrase {
                        HStack(spacing: 10) {
                            Button {
                                Haptics.light()
                                openPassphraseEditor()
                            } label: {
                                Text("Change")
                            }
                            .buttonStyle(SecondaryButtonStyle(height: 44))

                            Button(role: .destructive) {
                                Haptics.warning()
                                backup.removeBackupPassphrase()
                            } label: {
                                Text("Remove")
                            }
                            .buttonStyle(DestructiveButtonStyle(height: 44))
                        }
                    } else {
                        Button {
                            Haptics.light()
                            openPassphraseEditor()
                        } label: {
                            Label("Set Backup Passphrase", systemImage: "key.shield")
                        }
                        .buttonStyle(PrimaryButtonStyle(height: Theme.controlHeightCompact))
                    }

                    Text("You'll need this passphrase to restore on a new device. Kryptos never stores it online.")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
    }

    // MARK: - Cloud Backup Card

    private var backupCard: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            VaultSectionHeader(
                title: "Cloud Backup",
                subtitle: "Encrypted snapshots",
                symbol: "icloud.and.arrow.up",
                tint: Theme.accent
            )

            VaultCard(padding: Theme.space4) {
                VStack(alignment: .leading, spacing: Theme.space4) {
                    if let working = backup.workingMessage {
                        HStack(spacing: 10) {
                            ProgressView().tint(Theme.accent)
                            Text(working)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
                    }

                    if let feedback = backup.feedback {
                        HStack(spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(Theme.accent)
                            Text(feedback)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.textSecondary)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.surfaceSunken, in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
                    }

                    // iCloud row
                    BackupProviderBlock(
                        title: "iCloud",
                        icon: "icloud.fill",
                        tint: Color(red: 88/255, green: 186/255, blue: 255/255),
                        statusText: backup.lastICloudBackupAt.map { "Last backup: \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "No iCloud backup yet",
                        backupLabel: "Back Up",
                        disabled: auth.account == nil || backup.workingMessage != nil,
                        onBackup: {
                            Haptics.light()
                            Task { await runICloudBackup() }
                        },
                        onRestore: {
                            Haptics.light()
                            confirmingICloudRestore = true
                        }
                    )

                    VaultDivider()

                    // Google Drive row
                    BackupProviderBlock(
                        title: billing.isPremium ? "Google Drive · My Drive" : "Google Drive",
                        icon: "externaldrive.badge.icloud",
                        tint: Theme.success,
                        statusText: driveBackupTimestampLabel,
                        backupLabel: "Back Up",
                        disabled: auth.account == nil || backup.workingMessage != nil,
                        onBackup: {
                            Haptics.light()
                            Task { await runDriveBackup(toMyDrive: billing.isPremium) }
                        },
                        onRestore: {
                            Haptics.light()
                            confirmingDriveRestore = true
                        }
                    )

                    Text(backupFooterText)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var backupFooterText: String {
        if billing.isPremium {
            return "Backups save to your private iCloud database or a visible “KryptosBackups” folder in Google Drive. Restore automatically selects the newest snapshot."
        }
        return "Google Drive backups save to a private hidden app folder. Upgrade to Pro to save to a visible “KryptosBackups” folder."
    }

    private var driveBackupTimestampLabel: String {
        if billing.isPremium {
            if let myDrive = backup.lastMyDriveBackupAt {
                var line = "Last backup: \(myDrive.formatted(date: .abbreviated, time: .shortened))"
                if let appData = backup.lastAppDataBackupAt, appData > myDrive {
                    line += " · Newer hidden: \(appData.formatted(date: .abbreviated, time: .shortened))"
                }
                return line
            }
            if let appData = backup.lastAppDataBackupAt {
                return "Last hidden backup: \(appData.formatted(date: .abbreviated, time: .shortened))"
            }
            return "No Google Drive backup yet"
        }
        if let appData = backup.lastAppDataBackupAt {
            return "Last backup: \(appData.formatted(date: .abbreviated, time: .shortened))"
        }
        return "No Google Drive backup yet"
    }

    // MARK: - Reminders Card

    private var remindersCard: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            VaultSectionHeader(
                title: "Expiry Reminders",
                symbol: "bell.badge.fill",
                tint: Theme.accent
            )

            VaultCard(padding: Theme.space4) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(isOn: Binding(
                        get: { reminders.isEnabled },
                        set: { newValue in
                            Haptics.selection()
                            reminders.isEnabled = newValue
                            Task {
                                if newValue {
                                    _ = await reminders.requestAuthorization()
                                }
                                await reminders.sync(records: records)
                            }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Renewal alerts")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                            Text("Local alerts 30, 7, and 1 day before expiry")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .tint(Theme.accent)

                    if reminders.isEnabled, reminders.authorizationStatus == .denied {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Theme.warning)
                            Text("Notifications are off in iOS Settings.")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.warning)
                            Spacer()
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                Link("Enable", destination: url)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .padding(11)
                        .background(Theme.warning.opacity(0.1), in: RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous))
                    }
                }
            }
        }
    }

    // MARK: - About Card

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            VaultSectionHeader(title: "About", symbol: "info.circle", tint: Theme.textSecondary)

            VaultCard(padding: 0) {
                VStack(spacing: 0) {
                    Link(destination: URL(string: "https://kryptos.faizalmzain.com/privacy")!) {
                        SettingsLinkRow(title: "Privacy Policy", icon: "hand.raised.fill")
                    }
                    VaultDivider(leadingInset: 50)
                    Link(destination: URL(string: "https://kryptos.faizalmzain.com/faq")!) {
                        SettingsLinkRow(title: "Terms & FAQ", icon: "doc.text.fill")
                    }
                    VaultDivider(leadingInset: 50)
                    HStack(spacing: 12) {
                        Image(systemName: "lock.shield")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.textTertiary)
                            .frame(width: 24)
                        Text("Kryptos iOS")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Text(appVersion)
                            .font(Theme.monoCaption)
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(.horizontal, Theme.space4)
                    .padding(.vertical, 14)
                }
            }
        }
    }

    // MARK: - Danger Zone Card

    private var dangerCard: some View {
        VStack(alignment: .leading, spacing: Theme.space3) {
            VaultSectionHeader(title: "Danger Zone", symbol: "exclamationmark.triangle.fill", tint: Theme.danger)

            VStack(alignment: .leading, spacing: 14) {
                Text("Permanently removes your account, every local vault entry, encryption key, and reminder from this device. Cloud backups in iCloud or Drive are not automatically deleted.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Button(role: .destructive) {
                    Haptics.warning()
                    confirmingDeleteAll = true
                } label: {
                    Label("Delete Account & All Data", systemImage: "person.crop.circle.badge.xmark")
                }
                .buttonStyle(DestructiveButtonStyle(height: Theme.controlHeightCompact))
            }
            .padding(Theme.space4)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
                    .fill(Theme.danger.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
                    .stroke(Theme.danger.opacity(0.24), lineWidth: 1)
            )
        }
    }

    // MARK: - Passphrase Sheets

    private var passphraseSheet: some View {
        let minLengthOK = passphraseDraft.count >= BackupKeyEnvelope.minimumPassphraseLength
        let matchesOK = !passphraseDraft.isEmpty && passphraseDraft == passphraseConfirm

        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.space4) {
                    VaultCard(padding: Theme.space4) {
                        VStack(alignment: .leading, spacing: Theme.space4) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("PASSPHRASE")
                                    .font(Theme.captionSmall)
                                    .tracking(0.6)
                                    .foregroundStyle(Theme.textTertiary)
                                VaultInputField {
                                    SecureField("At least 6 characters", text: $passphraseDraft)
                                        .textContentType(.newPassword)
                                        .foregroundStyle(Theme.textPrimary)
                                }
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("CONFIRM PASSPHRASE")
                                    .font(Theme.captionSmall)
                                    .tracking(0.6)
                                    .foregroundStyle(Theme.textTertiary)
                                VaultInputField {
                                    SecureField("Re-enter passphrase", text: $passphraseConfirm)
                                        .textContentType(.newPassword)
                                        .foregroundStyle(Theme.textPrimary)
                                }
                            }

                            HStack(spacing: 14) {
                                PassphraseCheckPill(label: "6+ chars", satisfied: minLengthOK)
                                PassphraseCheckPill(label: "Matches", satisfied: matchesOK)
                            }
                        }
                    }

                    if let passphraseError {
                        Text(passphraseError)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.danger)
                            .padding(.horizontal, 4)
                    }

                    Text("You'll need this passphrase to restore on a new device. Kryptos never stores it online — if forgotten, cloud backups cannot be recovered.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, 4)
                }
                .padding(Theme.space4)
            }
            .vaultBackground()
            .navigationTitle(backup.hasBackupPassphrase ? "Change Passphrase" : "Set Passphrase")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { resetPassphraseSheet() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            guard passphraseDraft == passphraseConfirm else {
                                passphraseError = "Passphrases don't match."
                                return
                            }
                            try backup.setBackupPassphrase(passphraseDraft)
                            Haptics.success()
                            resetPassphraseSheet()
                        } catch {
                            passphraseError = error.localizedDescription
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(passphraseDraft.isEmpty || passphraseConfirm.isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Theme.background)
    }

    private var restorePassphrasePrompt: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.space4) {
                    VaultCard(padding: Theme.space4) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("BACKUP PASSPHRASE")
                                .font(Theme.captionSmall)
                                .tracking(0.6)
                                .foregroundStyle(Theme.textTertiary)
                            VaultInputField {
                                SecureField("Enter backup passphrase", text: $restorePassphrase)
                                    .textContentType(.password)
                                    .foregroundStyle(Theme.textPrimary)
                            }
                        }
                    }

                    Text("This backup is protected by a passphrase. It is only used on this device to unwrap your vault key and is never sent anywhere.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, 4)
                }
                .padding(Theme.space4)
            }
            .vaultBackground()
            .navigationTitle("Unlock Backup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.background, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        restorePassphrase = ""
                        showingRestorePassphrasePrompt = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Restore") {
                        let kind = pendingRestoreKind
                        pendingRestoreKind = nil
                        let passphrase = restorePassphrase
                        restorePassphrase = ""
                        showingRestorePassphrasePrompt = false
                        Task {
                            switch kind {
                            case .drive:
                                await restoreFromDrive(providedPassphrase: passphrase)
                            case .iCloud:
                                await restoreFromICloud(providedPassphrase: passphrase)
                            case nil:
                                break
                            }
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(restorePassphrase.isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(Theme.background)
    }

    // MARK: - Actions

    private func openPassphraseEditor() {
        passphraseDraft = ""
        passphraseConfirm = ""
        passphraseError = nil
        showingPassphraseSheet = true
    }

    private func resetPassphraseSheet() {
        passphraseDraft = ""
        passphraseConfirm = ""
        passphraseError = nil
        showingPassphraseSheet = false
    }

    private func runICloudBackup() async {
        await backup.backupToICloud(records: records)
    }

    private func restoreFromICloud(providedPassphrase: String? = nil) async {
        await backup.restoreFromICloud(modelContext: modelContext, ownerId: ownerId, providedPassphrase: providedPassphrase)
        await reminders.sync(records: records)
    }

    private func runDriveBackup(toMyDrive: Bool) async {
        let scope = toMyDrive ? GoogleAuthService.driveFileScope : GoogleAuthService.appDataScope
        guard let token = await auth.accessToken(requiring: scope) else { return }
        await backup.backup(records: records, accessToken: token, toMyDrive: toMyDrive, refresh: driveTokenRefresher(scope: scope))
    }

    private func restoreFromDrive(providedPassphrase: String? = nil) async {
        let appDataToken = await auth.accessToken(requiring: GoogleAuthService.appDataScope)
        let myDriveToken: String?
        if billing.isPremium {
            myDriveToken = await auth.accessToken(requiring: GoogleAuthService.driveFileScope)
        } else if auth.account?.grantedScopes.contains(GoogleAuthService.driveFileScope) == true {
            myDriveToken = auth.account?.accessToken
        } else {
            myDriveToken = nil
        }
        let refresher = driveTokenRefresher(scope: billing.isPremium ? GoogleAuthService.driveFileScope : GoogleAuthService.appDataScope)
        await backup.restore(appDataToken: appDataToken, myDriveToken: myDriveToken, modelContext: modelContext, ownerId: ownerId, refresh: refresher, providedPassphrase: providedPassphrase)
        await reminders.sync(records: records)
    }

    private func driveTokenRefresher(scope: String) -> DriveBackupService.TokenRefresher {
        { [auth] in
            if let token = await auth.refreshAccessToken() {
                return token
            }
            return await auth.signIn(scopes: [scope])?.accessToken
        }
    }

    private func deleteAllData() {
        allRecords.forEach { modelContext.delete($0) }
        try? modelContext.save()
        VaultCrypto.shared.destroyLocalKey()
        Task { await reminders.cancelAll() }
        auth.signOut()
        dismiss()
    }
}

// MARK: - Supporting Views

private struct ProPerkRow: View {
    let text: String

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.proGold)
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textPrimary.opacity(0.92))
        }
    }
}

private struct BackupProviderBlock: View {
    let title: String
    let icon: String
    let tint: Color
    let statusText: String
    let backupLabel: String
    let disabled: Bool
    let onBackup: () -> Void
    let onRestore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(tint.opacity(0.14))
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(statusText)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                Button(action: onBackup) {
                    Label(backupLabel, systemImage: "arrow.up.circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                }
                .buttonStyle(PrimaryButtonStyle(height: 44))
                .disabled(disabled)

                Button(action: onRestore) {
                    Label("Restore", systemImage: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                }
                .buttonStyle(SecondaryButtonStyle(height: 44))
                .disabled(disabled)
            }
        }
    }
}

private struct SettingsLinkRow: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 24)
            Text(title)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            Image(systemName: "arrow.up.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, Theme.space4)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

private struct PassphraseCheckPill: View {
    let label: String
    let satisfied: Bool

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: satisfied ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 12, weight: .semibold))
            Text(label)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(satisfied ? Theme.success : Theme.textTertiary)
    }
}
