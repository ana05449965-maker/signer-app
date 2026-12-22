import Foundation

/// Central place for the app's on-disk layout (inside the app's sandbox container).
enum AppPaths {
    private static let fm = FileManager.default

    static var support: URL {
        let url = try! fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        return url
    }

    /// Imported certificate files (.p12).
    static var certificates: URL { ensure(support.appendingPathComponent("Certificates", isDirectory: true)) }
    /// Imported provisioning profiles (.mobileprovision).
    static var profiles: URL { ensure(support.appendingPathComponent("Profiles", isDirectory: true)) }
    /// Signed IPAs.
    static var library: URL { ensure(support.appendingPathComponent("Library", isDirectory: true)) }
    /// Scratch space for unpacking/repacking while signing.
    static var work: URL { ensure(fm.temporaryDirectory.appendingPathComponent("SignerWork", isDirectory: true)) }

    static var certificatesIndex: URL { support.appendingPathComponent("certificates.json") }
    static var libraryIndex: URL { support.appendingPathComponent("library.json") }

    static func makeWorkFolder() -> URL {
        let url = work.appendingPathComponent("work-\(UUID().uuidString)", isDirectory: true)
        try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @discardableResult
    private static func ensure(_ url: URL) -> URL {
        if !fm.fileExists(atPath: url.path) {
            try? fm.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }
}
