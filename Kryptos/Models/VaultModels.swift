import Foundation
import SwiftData
import SwiftUI

enum VaultTemplate: String, Codable, CaseIterable, Identifiable {
    case idCard
    case passport
    case driversLicense
    case birthCertificate
    case paymentCard
    case bankAccount
    case taxNumber
    case apiKey
    case note
    case qrCode

    var id: String { rawValue }

    var title: String {
        switch self {
        case .idCard: "ID card"
        case .passport: "Passport"
        case .driversLicense: "Driver's license"
        case .birthCertificate: "Birth certificate"
        case .paymentCard: "Payment card"
        case .bankAccount: "Bank"
        case .taxNumber: "Tax number"
        case .apiKey: "API key"
        case .note: "Note"
        case .qrCode: "QR code"
        }
    }

    var pluralTitle: String {
        switch self {
        case .idCard: "ID Cards"
        case .passport: "Passports"
        case .driversLicense: "Licenses"
        case .birthCertificate: "Certificates"
        case .paymentCard: "Payment Cards"
        case .bankAccount: "Bank Accounts"
        case .taxNumber: "Tax Numbers"
        case .apiKey: "API Keys"
        case .note: "Notes"
        case .qrCode: "QR Codes"
        }
    }

    var symbol: String {
        switch self {
        case .idCard: "person.text.rectangle"
        case .passport: "airplane.departure"
        case .driversLicense: "car"
        case .birthCertificate: "doc.text"
        case .paymentCard: "creditcard"
        case .bankAccount: "building.columns"
        case .taxNumber: "number.square"
        case .apiKey: "key"
        case .note: "note.text"
        case .qrCode: "qrcode"
        }
    }

    var defaultFields: [String] {
        switch self {
        case .idCard: ["Full name", "ID number", "Date of birth", "Nationality"]
        case .passport: ["Surname", "Given names", "Passport number", "Nationality", "Date of birth", "Sex", "Expiry"]
        case .driversLicense: ["Full name", "License number", "Class", "Date of birth", "Expiry", "Country/State"]
        case .birthCertificate: ["Full name", "Date of birth", "Place of birth", "Father's name", "Mother's name", "Registration number", "Date of issue"]
        case .paymentCard: ["Issuer", "Cardholder", "Number", "Expiry"]
        case .bankAccount: ["Bank", "Account holder", "Account number", "IBAN", "SWIFT/BIC", "PIN"]
        case .taxNumber: ["Full name", "Tax number", "Country"]
        case .apiKey: ["Service", "Environment", "Key", "Secret"]
        case .note: ["Content"]
        case .qrCode: ["QR type", "Data"]
        }
    }

    var supportsCameraScan: Bool {
        switch self {
        case .idCard, .passport, .driversLicense, .birthCertificate, .paymentCard, .bankAccount, .taxNumber:
            true
        case .apiKey, .note, .qrCode:
            false
        }
    }

    var heroFieldKeys: Set<String> {
        switch self {
        case .idCard: ["full name", "id number", "date of birth", "nationality"]
        case .passport: ["surname", "given names", "passport number", "nationality", "date of birth", "sex", "expiry"]
        case .driversLicense: ["full name", "license number", "class", "date of birth", "expiry", "country/state"]
        case .birthCertificate: ["full name", "date of birth", "place of birth", "father's name", "mother's name", "registration number", "date of issue"]
        case .paymentCard: ["issuer", "cardholder", "number", "card number", "card no", "card no.", "expiry", "cvv", "cvc", "security code"]
        case .bankAccount: ["bank", "account holder", "account number", "iban", "swift/bic", "pin"]
        case .taxNumber: ["full name", "tax number", "country"]
        case .apiKey: ["service", "environment", "key", "secret"]
        case .note: ["content"]
        case .qrCode: ["data"]
        }
    }

    /// Accent tint used for icons, chips, and highlights of this template.
    var accentColor: Color {
        switch self {
        case .idCard: Color(red: 96/255, green: 158/255, blue: 255/255)
        case .passport: Color(red: 120/255, green: 146/255, blue: 255/255)
        case .driversLicense: Color(red: 64/255, green: 206/255, blue: 212/255)
        case .birthCertificate: Color(red: 72/255, green: 208/255, blue: 158/255)
        case .paymentCard: Color(red: 186/255, green: 138/255, blue: 255/255)
        case .bankAccount: Color(red: 74/255, green: 188/255, blue: 235/255)
        case .taxNumber: Color(red: 255/255, green: 162/255, blue: 96/255)
        case .apiKey: Color(red: 142/255, green: 172/255, blue: 212/255)
        case .note: Color(red: 247/255, green: 196/255, blue: 88/255)
        case .qrCode: Color(red: 88/255, green: 186/255, blue: 255/255)
        }
    }

    /// Rich dark-luxe gradient drawn behind hero cards for this template.
    var heroGradient: LinearGradient {
        switch self {
        case .idCard:
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.22, blue: 0.56), Color(red: 0.04, green: 0.13, blue: 0.34)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .passport:
            LinearGradient(
                colors: [Color(red: 0.11, green: 0.16, blue: 0.36), Color(red: 0.05, green: 0.08, blue: 0.20)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .driversLicense:
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.34, blue: 0.44), Color(red: 0.04, green: 0.17, blue: 0.28)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .birthCertificate:
            LinearGradient(
                colors: [Color(red: 0.06, green: 0.34, blue: 0.28), Color(red: 0.04, green: 0.16, blue: 0.17)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .paymentCard:
            LinearGradient(
                colors: [Color(red: 0.16, green: 0.11, blue: 0.34), Color(red: 0.09, green: 0.08, blue: 0.18), Color(red: 0.26, green: 0.10, blue: 0.34)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .bankAccount:
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.28, blue: 0.40), Color(red: 0.04, green: 0.14, blue: 0.24)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .taxNumber:
            LinearGradient(
                colors: [Color(red: 0.42, green: 0.20, blue: 0.10), Color(red: 0.20, green: 0.10, blue: 0.08)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .apiKey:
            LinearGradient(
                colors: [Color(red: 0.11, green: 0.15, blue: 0.24), Color(red: 0.06, green: 0.08, blue: 0.14)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .note:
            LinearGradient(
                colors: [Color(red: 0.30, green: 0.23, blue: 0.08), Color(red: 0.17, green: 0.13, blue: 0.06)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .qrCode:
            LinearGradient(
                colors: [Color(red: 0.06, green: 0.28, blue: 0.50), Color(red: 0.04, green: 0.15, blue: 0.30)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
    }

    /// Concise masked preview shown under an entry's title in list rows so
    /// rows carry useful context instead of repeating the section header.
    func rowPreview(from fields: [VaultField]) -> String {
        switch self {
        case .paymentCard:
            let digits = fields.firstValue("Number", "Card number").digitsOnly
            let issuer = fields.value("Issuer")
            let masked = digits.count >= 4 ? "•••• \(digits.suffix(4))" : ""
            if !issuer.isEmpty && !masked.isEmpty { return "\(issuer) · \(masked)" }
            return !masked.isEmpty ? masked : issuer.ifBlank(title)
        case .passport:
            let number = fields.value("Passport number").filter { !$0.isWhitespace }
            let nationality = fields.value("Nationality")
            let masked = number.count > 4 ? "•••• \(number.suffix(4))" : ""
            if !nationality.isEmpty && !masked.isEmpty { return "\(nationality) · \(masked)" }
            return !masked.isEmpty ? masked : nationality.ifBlank(title)
        case .idCard:
            let number = fields.value("ID number").filter { !$0.isWhitespace }
            let name = fields.value("Full name")
            let masked = number.count > 4 ? "•••• \(number.suffix(4))" : ""
            if !masked.isEmpty { return masked }
            return name.ifBlank(title)
        case .driversLicense:
            let number = fields.value("License number").filter { !$0.isWhitespace }
            let licenseClass = fields.value("Class")
            let masked = number.count > 4 ? "•••• \(number.suffix(4))" : ""
            if !licenseClass.isEmpty && !masked.isEmpty { return "Class \(licenseClass) · \(masked)" }
            return !masked.isEmpty ? masked : licenseClass.ifBlank(title)
        case .bankAccount:
            let bank = fields.value("Bank")
            let acct = fields.firstValue("Account number", "IBAN").filter { !$0.isWhitespace }
            let masked = acct.count > 4 ? "•••• \(acct.suffix(4))" : ""
            if !bank.isEmpty && !masked.isEmpty { return "\(bank) · \(masked)" }
            return !masked.isEmpty ? masked : bank.ifBlank(title)
        case .apiKey:
            let service = fields.value("Service")
            let env = fields.value("Environment")
            if !service.isEmpty && !env.isEmpty { return "\(service) · \(env)" }
            return !env.isEmpty ? env : service.ifBlank("Encrypted credential")
        case .taxNumber:
            let country = fields.value("Country")
            let num = fields.value("Tax number").filter { !$0.isWhitespace }
            let masked = num.count > 4 ? "•••• \(num.suffix(4))" : ""
            if !country.isEmpty && !masked.isEmpty { return "\(country) · \(masked)" }
            return !masked.isEmpty ? masked : country.ifBlank(title)
        case .note:
            let firstLine = fields.value("Content")
                .split(whereSeparator: \.isNewline)
                .map(String.init)
                .first { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? ""
            return firstLine.ifBlank("Encrypted note")
        case .qrCode:
            let qrType = fields.value("QR type")
            return qrType.isEmpty ? "Scannable QR code" : "\(qrType) QR"
        case .birthCertificate:
            let dob = fields.value("Date of birth")
            return dob.ifBlank(fields.value("Full name").ifBlank(title))
        }
    }

    /// Picks the most useful value for quick one-tap copy from the vault list.
    func primaryCopyField(from fields: [VaultField]) -> VaultField? {
        let priority: [String]
        switch self {
        case .paymentCard: priority = ["Number", "Card number", "Cardholder"]
        case .passport: priority = ["Passport number", "Full name", "Surname"]
        case .idCard: priority = ["ID number", "Full name"]
        case .driversLicense: priority = ["License number", "Full name"]
        case .bankAccount: priority = ["Account number", "IBAN", "SWIFT/BIC"]
        case .taxNumber: priority = ["Tax number", "Full name"]
        case .apiKey: priority = ["Key", "Secret", "Service"]
        case .note: priority = ["Content"]
        case .qrCode: priority = ["Data"]
        case .birthCertificate: priority = ["Registration number", "Full name"]
        }

        for key in priority {
            if let match = fields.first(where: { $0.name.localizedCaseInsensitiveCompare(key) == .orderedSame && !$0.value.isEmpty }) {
                return match
            }
        }
        return fields.first(where: { !$0.value.isEmpty })
    }

    /// Whether this template's hero card should show an expiry badge.
    var supportsExpiryBadge: Bool {
        switch self {
        case .idCard, .passport, .driversLicense, .paymentCard:
            true
        case .birthCertificate, .bankAccount, .taxNumber, .apiKey, .note, .qrCode:
            false
        }
    }
}

struct VaultField: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var value: String
}

@Model
final class VaultEntryRecord {
    @Attribute(.unique) var id: UUID
    var ownerId: String
    var templateRaw: String
    var title: String
    @Attribute(.externalStorage) var encryptedFields: Data
    @Attribute(.externalStorage) var encryptedAttachment: Data?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        ownerId: String,
        template: VaultTemplate,
        title: String,
        encryptedFields: Data,
        encryptedAttachment: Data? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.ownerId = ownerId
        self.templateRaw = template.rawValue
        self.title = title
        self.encryptedFields = encryptedFields
        self.encryptedAttachment = encryptedAttachment
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var template: VaultTemplate {
        get { VaultTemplate(rawValue: templateRaw) ?? .idCard }
        set { templateRaw = newValue.rawValue }
    }
}

struct VaultEntryDraft: Identifiable, Hashable {
    var id: UUID?
    var template: VaultTemplate
    var title: String
    var fields: [VaultField]
    var attachment: Data?

    var stableId: UUID { id ?? UUID() }

    init(record: VaultEntryRecord? = nil, crypto: VaultCrypto) {
        if let record {
            self.id = record.id
            self.template = record.template
            self.title = record.title
            self.fields = (try? crypto.decodeFields(record.encryptedFields)) ?? []
            self.attachment = record.encryptedAttachment.flatMap { try? crypto.open($0) }
        } else {
            self.id = nil
            self.template = .idCard
            self.title = ""
            self.fields = VaultTemplate.idCard.defaultFields.map { VaultField(name: $0, value: "") }
            self.attachment = nil
        }
    }
}

extension Array where Element == VaultField {
    func value(_ name: String) -> String {
        first { $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }?.value ?? ""
    }

    func firstValue(_ names: String...) -> String {
        for name in names {
            let candidate = value(name)
            if !candidate.isEmpty { return candidate }
        }
        return ""
    }
}

/// The single source of truth for how an expiry date is described and tinted.
/// Rows, hero cards, and detail screens all render from this so they can never
/// disagree about what "expiring soon" means.
enum ExpiryStatus {
    case expired
    case soon(days: Int)
    case valid(Date)

    /// `nil` when there is no date to describe.
    init?(date: Date?, referenceDate: Date = .now) {
        guard let date else { return nil }
        if date < referenceDate {
            self = .expired
            return
        }
        let days = Calendar.current.dateComponents([.day], from: referenceDate, to: date).day ?? 0
        self = days <= 30 ? .soon(days: days) : .valid(date)
    }

    var label: String {
        switch self {
        case .expired: "Expired"
        case .soon: "Expires soon"
        case .valid(let date): date.formatted(.dateTime.month(.abbreviated).year())
        }
    }

    var tint: Color {
        switch self {
        case .expired: Theme.danger
        case .soon: Theme.warning
        case .valid: Theme.success
        }
    }

    var symbol: String {
        switch self {
        case .expired: "xmark.circle.fill"
        case .soon: "exclamationmark.circle.fill"
        case .valid: "checkmark.circle.fill"
        }
    }

    /// Compact hero cards only have room for a badge when it's actually urgent.
    var isUrgent: Bool {
        switch self {
        case .expired, .soon: true
        case .valid: false
        }
    }
}

extension String {
    /// The receiver, or `fallback` when it is empty or only whitespace.
    func ifBlank(_ fallback: String) -> String {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallback : self
    }

    var normalizedIdentifier: String {
        String(lowercased().filter { $0.isLetter || $0.isNumber })
    }

    var digitsOnly: String {
        String(filter { $0.isNumber })
    }

    var looksSecretFieldName: Bool {
        let value = lowercased()
        return [
            "password", "pin", "cvv", "cvc", "secret", "token", "key", "code", "ssn",
            "account number", "account no", "iban", "tax number", "tax id"
        ].contains { value.contains($0) }
    }
}
