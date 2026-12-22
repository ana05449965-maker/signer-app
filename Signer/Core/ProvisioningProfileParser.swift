import Foundation

enum ProfileParserError: LocalizedError {
    case plistNotFound
    case invalidPlist
    case missingField(String)

    var errorDescription: String? {
        switch self {
        case .plistNotFound:
            return "ملف البروفايل لا يحتوي على plist صالح."
        case .invalidPlist:
            return "تعذّر قراءة بيانات البروفايل."
        case .missingField(let field):
            return "حقل مفقود في البروفايل: \(field)"
        }
    }
}

/// Parses an Apple provisioning profile (.mobileprovision).
///
/// A .mobileprovision is a CMS-signed blob that embeds an XML plist. We locate the
/// embedded plist and decode it with PropertyListSerialization.
enum ProvisioningProfileParser {

    static func parse(data: Data) throws -> ProvisioningInfo {
        let plistData = try extractPlist(from: data)
        guard let plist = try PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any] else {
            throw ProfileParserError.invalidPlist
        }
        guard let name = plist["Name"] as? String, !name.isEmpty else {
            throw ProfileParserError.missingField("Name")
        }
        guard let uuid = plist["UUID"] as? String else {
            throw ProfileParserError.missingField("UUID")
        }
        guard let teamId = (plist["TeamIdentifier"] as? [String])?.first else {
            throw ProfileParserError.missingField("TeamIdentifier")
        }
        guard let expiresAt = plist["ExpirationDate"] as? Date else {
            throw ProfileParserError.missingField("ExpirationDate")
        }

        let entitlements = plist["Entitlements"] as? [String: Any] ?? [:]
        return ProvisioningInfo(
            name: name,
            uuid: uuid,
            teamId: teamId,
            applicationId: entitlements["application-identifier"] as? String,
            expiresAt: expiresAt,
            creationDate: plist["CreationDate"] as? Date,
            devices: plist["ProvisionedDevices"] as? [String],
            getTaskAllow: entitlements["get-task-allow"] as? Bool ?? false
        )
    }

    static func parse(fileURL: URL) throws -> ProvisioningInfo {
        try parse(data: try Data(contentsOf: fileURL))
    }

    /// Extracts the XML plist embedded in the CMS envelope.
    private static func extractPlist(from data: Data) throws -> Data {
        let openTag = Data("<?xml".utf8)
        let closeTag = Data("</plist>".utf8)
        if let start = data.range(of: openTag)?.lowerBound,
           let end = data.range(of: closeTag, options: [], in: start..<data.endIndex) {
            return data.subdata(in: start..<end.upperBound)
        }
        if data.starts(with: Data("bplist".utf8)) {
            return data
        }
        throw ProfileParserError.plistNotFound
    }
}
