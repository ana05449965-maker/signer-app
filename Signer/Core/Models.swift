import Foundation

// MARK: - Certificate

/// A certificate bundle the user imported: .p12 (cert + key) + .mobileprovision.
/// The .p12 password is stored separately in the Keychain, keyed by `id`.
struct CertificateRecord: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var certificateCommonName: String
    var teamId: String

    var p12FileName: String
    var profileFileName: String

    var profileName: String
    var profileUUID: String
    var applicationId: String?

    var certificateExpiresAt: Date?
    var profileExpiresAt: Date?

    var deviceCount: Int?
    var provisionedDevices: [String]?

    var createdAt: Date
}

// MARK: - Signed app

struct SignedApp: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var bundleId: String
    var version: String
    var fileName: String
    var sizeBytes: Int64
    var signedAt: Date
    var certificateName: String
}

// MARK: - Provisioning profile (parsed)

struct ProvisioningInfo: Hashable {
    var name: String
    var uuid: String
    var teamId: String
    var applicationId: String?
    var expiresAt: Date
    var creationDate: Date?
    /// `nil` means the profile has no device restriction (e.g. Enterprise In-House).
    var devices: [String]?
    var getTaskAllow: Bool
}

// MARK: - Catalog

enum CatalogKind: String, Codable {
    case openSource
    case official
}

struct CatalogItem: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let kind: CatalogKind
    let license: String?
    let url: URL
    let symbol: String
}

// MARK: - Formatting helpers

extension Int64 {
    var fileSizeText: String {
        ByteCountFormatter.string(fromByteCount: self, countStyle: .file)
    }
}

extension Date {
    var dayText: String {
        DateFormatter.signingDay.string(from: self)
    }

    var dateTimeText: String {
        DateFormatter.signingDateTime.string(from: self)
    }
}

extension DateFormatter {
    static let signingDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy/MM/dd"
        return formatter
    }()

    static let signingDateTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy/MM/dd HH:mm"
        return formatter
    }()
}
