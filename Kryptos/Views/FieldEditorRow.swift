import SwiftUI
import SwiftData

struct FieldEditorRow: View {
    let template: VaultTemplate
    @Binding var field: VaultField
    let isDefault: Bool
    var nameFieldFocus: FocusState<UUID?>.Binding?
    var onDelete: (() -> Void)? = nil

    @FocusState private var valueFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if isDefault {
                    Text(field.name.uppercased())
                        .font(Theme.captionSmall)
                        .tracking(0.5)
                        .foregroundStyle(template.accentColor)
                } else {
                    nameField
                }

                Spacer(minLength: 4)

                if let generator {
                    Button {
                        Haptics.light()
                        field.value = generator()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "wand.and.stars")
                                .font(.system(size: 11, weight: .semibold))
                            Text("Generate")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(Theme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Theme.accent.opacity(0.14), in: Capsule())
                        .overlay(Capsule().stroke(Theme.accent.opacity(0.25), lineWidth: 0.75))
                    }
                    .buttonStyle(PressableButtonStyle(amount: 0.94))
                    .accessibilityLabel("Generate secure value for \(field.name)")
                }

                if !isDefault, let onDelete {
                    Button(action: onDelete) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove \(field.name)")
                }
            }

            switch inputKind {
            case .multiline:
                TextEditor(text: $field.value)
                    .font(Theme.body)
                    .foregroundStyle(Theme.textPrimary)
                    .frame(minHeight: 132)
                    .padding(10)
                    .scrollContentBackground(.hidden)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                            .fill(Theme.surfaceSunken)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                            .stroke(Theme.stroke, lineWidth: 1)
                    )

            case .date:
                dateEditorControl

            case .paymentExpiry, .integer, .text:
                VaultInputField(isFocused: valueFocused) {
                    TextField(placeholderText, text: Binding(
                        get: { displayedValue },
                        set: { field.value = FieldInputRules.sanitize($0, for: template, fieldName: field.name) }
                    ), axis: .vertical)
                    .font(usesMonospaceInput ? Theme.mono : Theme.body)
                    .foregroundStyle(Theme.textPrimary)
                    .focused($valueFocused)
                    .keyboardType(keyboardType)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder
    private var dateEditorControl: some View {
        if FieldInputRules.date(from: field.value) != nil {
            HStack(spacing: 10) {
                DatePicker(
                    field.name,
                    selection: dateBinding,
                    displayedComponents: .date
                )
                .labelsHidden()
                .tint(Theme.accent)

                Spacer(minLength: 0)

                Button {
                    Haptics.light()
                    withAnimation(Theme.snappy) {
                        field.value = ""
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(Theme.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear \(field.name)")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .fill(Theme.surfaceSunken)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            )
        } else {
            Button {
                Haptics.light()
                withAnimation(Theme.snappy) {
                    field.value = FieldInputRules.dateString(from: defaultInitialDate)
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    Text("Set \(field.name.lowercased())")
                        .font(Theme.body)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                        .fill(Theme.surfaceSunken)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var defaultInitialDate: Date {
        if field.name.lowercased().contains("expiry") {
            return Calendar.current.date(byAdding: .year, value: 3, to: .now) ?? .now
        }
        return .now
    }

    @ViewBuilder
    private var nameField: some View {
        let textField = TextField("Field name", text: $field.name)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Theme.textSecondary)
            .textInputAutocapitalization(.words)
        if let nameFieldFocus {
            textField.focused(nameFieldFocus, equals: field.id)
        } else {
            textField
        }
    }

    private var placeholderText: String {
        switch inputKind {
        case .paymentExpiry:
            return "MM/YY"
        case .integer:
            return "Digits only"
        default:
            return "Enter \(field.name.lowercased())"
        }
    }

    private var usesMonospaceInput: Bool {
        switch inputKind {
        case .paymentExpiry, .integer:
            return true
        default:
            return field.name.looksSecretFieldName || field.name.lowercased().contains("iban") || field.name.lowercased().contains("swift")
        }
    }

    private var generator: (() -> String)? {
        let name = field.name.lowercased()
        if name.contains("pin") {
            return { CredentialGenerator.pin() }
        }
        if template == .apiKey && (name == "key" || name.contains("secret")) {
            return { CredentialGenerator.apiKey() }
        }
        if ["password", "secret", "token", "passphrase", "passcode", "key", "code"].contains(where: { name.contains($0) }) {
            return { CredentialGenerator.password() }
        }
        return nil
    }

    private var displayedValue: String {
        FieldInputRules.displayString(field.value, for: template, fieldName: field.name)
    }

    private var inputKind: FieldInputRules.Kind {
        FieldInputRules.kind(for: template, fieldName: field.name)
    }

    private var keyboardType: UIKeyboardType {
        switch inputKind {
        case .integer, .paymentExpiry:
            return .numberPad
        case .date, .text, .multiline:
            return .default
        }
    }

    private var dateBinding: Binding<Date> {
        Binding(
            get: { FieldInputRules.date(from: field.value) ?? Date() },
            set: { field.value = FieldInputRules.dateString(from: $0) }
        )
    }
}

enum FieldInputRules {
    enum Kind {
        case text
        case multiline
        case integer(maxDigits: Int?)
        case paymentExpiry
        case date
    }

    static func kind(for template: VaultTemplate, fieldName: String) -> Kind {
        let name = fieldName.lowercased()

        if template == .note && name == "content" {
            return .multiline
        }

        if template == .paymentCard && (name.contains("expiry") || name.contains("expires")) {
            return .paymentExpiry
        }

        if isDateField(template: template, fieldName: name) {
            return .date
        }

        if let maxDigits = integerMaxDigits(template: template, fieldName: name) {
            return .integer(maxDigits: maxDigits)
        }

        return .text
    }

    /// How a stored value should be shown to the user. Payment-card expiries
    /// are stored as four digits but always read as MM/YY, in the editor and on
    /// the detail screen alike.
    static func displayString(_ value: String, for template: VaultTemplate, fieldName: String) -> String {
        guard case .paymentExpiry = kind(for: template, fieldName: fieldName) else { return value }
        let digits = value.digitsOnly
        guard digits.count > 2 else { return digits }
        return "\(digits.prefix(2))/\(digits.dropFirst(2))"
    }

    static func sanitize(_ value: String, for template: VaultTemplate, fieldName: String) -> String {
        switch kind(for: template, fieldName: fieldName) {
        case .integer(let maxDigits):
            let digits = value.digitsOnly
            if let maxDigits {
                return String(digits.prefix(maxDigits))
            }
            return digits
        case .paymentExpiry:
            return String(value.digitsOnly.prefix(4))
        case .date:
            return normalizedDateString(from: value)
        case .text, .multiline:
            return value
        }
    }

    static func date(from value: String) -> Date? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        for formatter in inputDateFormatters {
            if let date = formatter.date(from: trimmed) {
                return date
            }
        }
        return nil
    }

    static func dateString(from date: Date) -> String {
        storageDateFormatter.string(from: date)
    }

    private static func isDateField(template: VaultTemplate, fieldName name: String) -> Bool {
        if name.contains("date") {
            return true
        }
        if template != .paymentCard && (name == "expiry" || name.contains("expiration") || name.contains("expires")) {
            return true
        }
        return false
    }

    private static func integerMaxDigits(template: VaultTemplate, fieldName name: String) -> Int?? {
        if name.contains("cvv") || name.contains("cvc") || name.contains("security code") {
            return .some(4)
        }
        if name.contains("pin") {
            return .some(nil)
        }
        if template == .paymentCard && (name == "number" || name.contains("card number")) {
            return .some(19)
        }
        if template == .bankAccount && name == "account number" {
            return .some(nil)
        }
        return nil
    }

    private static func normalizedDateString(from value: String) -> String {
        if let date = date(from: value) {
            return dateString(from: date)
        }
        let digits = value.digitsOnly
        if digits.count == 8 {
            let dayFirst = "\(digits.prefix(2))/\(digits.dropFirst(2).prefix(2))/\(digits.suffix(4))"
            if let date = date(from: dayFirst) {
                return dateString(from: date)
            }
            let yearFirst = "\(digits.prefix(4))-\(digits.dropFirst(4).prefix(2))-\(digits.suffix(2))"
            if let date = date(from: yearFirst) {
                return dateString(from: date)
            }
        }
        return value
    }

    private static let storageDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let inputDateFormatters: [DateFormatter] = {
        ["yyyy-MM-dd", "dd/MM/yyyy", "MM/dd/yyyy", "dd-MM-yyyy", "MM-dd-yyyy", "dd/MM/yy", "MM/dd/yy"].map { format in
            let formatter = DateFormatter()
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            return formatter
        }
    }()
}
