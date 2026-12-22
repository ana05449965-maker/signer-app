import Foundation
import SwiftUI

enum CertificateImportError: LocalizedError {
    case expiredProfile
    case expiredCertificate
    case passwordSaveFailed

    var errorDescription: String? {
        switch self {
        case .expiredProfile:
            return "البروفايل منتهي الصلاحية. استخدم بروفايلًا جديدًا."
        case .expiredCertificate:
            return "الشهادة منتهية الصلاحية. استخدم شهادة جديدة."
        case .passwordSaveFailed:
            return "تعذّر حفظ كلمة مرور الشهادة في Keychain."
        }
    }
}

/// Main app state: certificates, signed-app library, and the signing workflow.
@MainActor
final class AppState: ObservableObject {

    @Published private(set) var certificates: [CertificateRecord] = []
    @Published private(set) var library: [SignedApp] = []

    @Published var isWorking = false
    @Published var statusMessage: String?
    @Published var errorMessage: String?
    @Published private(set) var logLines: [String] = []

    private let fm = FileManager.default

    // MARK: - Lifecycle

    func bootstrap() async {
        certificates = load([CertificateRecord].self, from: AppPaths.certificatesIndex) ?? []
        library = load([SignedApp].self, from: AppPaths.libraryIndex) ?? []

        // Drop library entries whose IPA file no longer exists.
        let before = library.count
        library.removeAll { !fm.fileExists(atPath: libraryFile(for: $0).path) }
        if library.count != before { persistLibrary() }
    }

    // MARK: - Certificates

    @discardableResult
    func addCertificate(p12URL: URL, profileURL: URL, password: String, displayName: String?) async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        errorMessage = nil
        defer { isWorking = false }

        do {
            let record = try await Task.detached(priority: .userInitiated) {
                try Self.importCertificate(p12URL: p12URL, profileURL: profileURL, password: password, displayName: displayName)
            }.value
            certificates.append(record)
            persistCertificates()
            statusMessage = "تمت إضافة الشهادة: \(record.name)"
            log("أُضيفت شهادة: \(record.name) (\(record.teamId))")
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func deleteCertificate(_ record: CertificateRecord) {
        certificates.removeAll { $0.id == record.id }
        KeychainStore.delete(record.id.uuidString)
        try? fm.removeItem(at: p12URL(for: record))
        try? fm.removeItem(at: profileURL(for: record))
        persistCertificates()
    }

    func certificate(withID id: UUID?) -> CertificateRecord? {
        guard let id else { return nil }
        return certificates.first { $0.id == id }
    }

    func password(for record: CertificateRecord) -> String? {
        KeychainStore.get(record.id.uuidString)
    }

    func p12URL(for record: CertificateRecord) -> URL {
        AppPaths.certificates.appendingPathComponent(record.p12FileName)
    }

    func profileURL(for record: CertificateRecord) -> URL {
        AppPaths.profiles.appendingPathComponent(record.profileFileName)
    }

    func isExpired(_ record: CertificateRecord) -> Bool {
        let now = Date()
        if let expiry = record.certificateExpiresAt, expiry < now { return true }
        if let expiry = record.profileExpiresAt, expiry < now { return true }
        return false
    }

    // MARK: - Signing

    /// Signs an IPA with the given certificate. On success the result is added to the library.
    func sign(ipaURL: URL, certificate: CertificateRecord, bundleIdOverride: String = "") async -> SignedApp? {
        guard !isWorking else { return nil }
        guard let password = password(for: certificate) else {
            errorMessage = "لم يتم العثور على كلمة مرور هذه الشهادة. احذف الشهادة وأضفها من جديد."
            return nil
        }

        isWorking = true
        errorMessage = nil
        statusMessage = "جارٍ تجهيز ملف IPA..."
        defer { isWorking = false }

        let p12Path = p12URL(for: certificate).path
        let profilePath = profileURL(for: certificate).path
        let trimmedBundleId = bundleIdOverride.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            let signed = try await Task.detached(priority: .userInitiated) { () -> SignedApp in
                let fm = FileManager.default
                let work = AppPaths.makeWorkFolder()
                defer { try? fm.removeItem(at: work) }

                let scoped = ipaURL.startAccessingSecurityScopedResource()
                defer { if scoped { ipaURL.stopAccessingSecurityScopedResource() } }

                let input = work.appendingPathComponent("input.ipa")
                try fm.copyItem(at: ipaURL, to: input)

                let output = work.appendingPathComponent("output.ipa")
                let bridgeResult = try Bridge.sign(
                    ipaPath: input.path,
                    p12Path: p12Path,
                    password: password,
                    profilePath: profilePath,
                    bundleIdOverride: trimmedBundleId,
                    outputPath: output.path,
                    tempDir: work.path
                )

                let appID = UUID()
                let fileName = "\(appID.uuidString).ipa"
                let destination = AppPaths.library.appendingPathComponent(fileName)
                if fm.fileExists(atPath: destination.path) {
                    try fm.removeItem(at: destination)
                }
                try fm.moveItem(at: output, to: destination)

                let attributes = try? fm.attributesOfItem(atPath: destination.path)
                let size = (attributes?[.size] as? NSNumber)?.int64Value ?? 0
                let name = bridgeResult.displayName.isEmpty
                    ? (bridgeResult.bundleId.isEmpty ? "تطبيق" : bridgeResult.bundleId)
                    : bridgeResult.displayName

                return SignedApp(
                    id: appID,
                    name: name,
                    bundleId: bridgeResult.bundleId,
                    version: bridgeResult.version,
                    fileName: fileName,
                    sizeBytes: size,
                    signedAt: Date(),
                    certificateName: certificate.name
                )
            }.value

            library.insert(signed, at: 0)
            persistLibrary()
            statusMessage = "تم توقيع \(signed.name) بنجاح. تجده الآن في المكتبة."
            log("تم التوقيع: \(signed.bundleId) — إصدار \(signed.version)")
            return signed
        } catch {
            errorMessage = error.localizedDescription
            statusMessage = nil
            log("فشل التوقيع: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: - Library

    func libraryFile(for app: SignedApp) -> URL {
        AppPaths.library.appendingPathComponent(app.fileName)
    }

    func deleteLibraryItem(_ app: SignedApp) {
        library.removeAll { $0.id == app.id }
        try? fm.removeItem(at: libraryFile(for: app))
        persistLibrary()
    }

    // MARK: - Logging

    func log(_ line: String) {
        let stamp = DateFormatter.signingTime.string(from: Date())
        logLines.insert("[\(stamp)] \(line)", at: 0)
        if logLines.count > 100 {
            logLines.removeLast(logLines.count - 100)
        }
    }

    // MARK: - Persistence

    private func persistCertificates() {
        save(certificates, to: AppPaths.certificatesIndex)
    }

    private func persistLibrary() {
        save(library, to: AppPaths.libraryIndex)
    }

    private func save<T: Encodable>(_ value: T, to url: URL) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        do {
            let data = try encoder.encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            log("تعذّر حفظ البيانات: \(error.localizedDescription)")
        }
    }

    private func load<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(type, from: data)
    }

    // MARK: - Certificate import (runs off the main actor)

    private nonisolated static func importCertificate(p12URL: URL,
                                                      profileURL: URL,
                                                      password: String,
                                                      displayName: String?) throws -> CertificateRecord {
        let fm = FileManager.default

        var scopedURLs: [URL] = []
        if p12URL.startAccessingSecurityScopedResource() { scopedURLs.append(p12URL) }
        if profileURL.startAccessingSecurityScopedResource() { scopedURLs.append(profileURL) }
        defer { scopedURLs.forEach { $0.stopAccessingSecurityScopedResource() } }

        let p12Data = try Data(contentsOf: p12URL)
        let profileData = try Data(contentsOf: profileURL)

        let id = UUID()
        let p12FileName = "\(id.uuidString).p12"
        let profileFileName = "\(id.uuidString).mobileprovision"
        let p12Destination = AppPaths.certificates.appendingPathComponent(p12FileName)
        let profileDestination = AppPaths.profiles.appendingPathComponent(profileFileName)

        try p12Data.write(to: p12Destination, options: .atomic)
        try profileData.write(to: profileDestination, options: .atomic)

        do {
            let info = try Bridge.p12Info(p12Path: p12Destination.path, password: password)
            let profile = try ProvisioningProfileParser.parse(data: profileData)

            if profile.expiresAt < Date() {
                throw CertificateImportError.expiredProfile
            }
            if let certExpiry = info.notAfter, certExpiry < Date() {
                throw CertificateImportError.expiredCertificate
            }

            guard KeychainStore.set(password, for: id.uuidString) else {
                throw CertificateImportError.passwordSaveFailed
            }

            let trimmedName = displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return CertificateRecord(
                id: id,
                name: trimmedName.isEmpty ? profile.name : trimmedName,
                certificateCommonName: info.commonName,
                teamId: profile.teamId,
                p12FileName: p12FileName,
                profileFileName: profileFileName,
                profileName: profile.name,
                profileUUID: profile.uuid,
                applicationId: profile.applicationId,
                certificateExpiresAt: info.notAfter,
                profileExpiresAt: profile.expiresAt,
                deviceCount: profile.devices?.count,
                provisionedDevices: profile.devices,
                createdAt: Date()
            )
        } catch {
            try? fm.removeItem(at: p12Destination)
            try? fm.removeItem(at: profileDestination)
            throw error
        }
    }
}

extension DateFormatter {
    static let signingTime: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
}
