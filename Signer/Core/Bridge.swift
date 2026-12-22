import Foundation

enum BridgeError: LocalizedError {
    case failed(String)

    var errorDescription: String? {
        switch self {
        case .failed(let message):
            return message
        }
    }
}

struct BridgeP12Info {
    let commonName: String
    let notAfter: Date?
}

struct BridgeSignResult {
    let bundleId: String
    let version: String
    let displayName: String
}

/// Swift-friendly wrapper around the C bridge in `SignerBridge.h`.
enum Bridge {

    // MARK: - p12 inspection

    static func p12Info(p12Path: String, password: String) throws -> BridgeP12Info {
        var commonName = [CChar](repeating: 0, count: 512)
        var message = [CChar](repeating: 0, count: 1024)
        var epoch: Int64 = 0

        let rc = withCStrings([p12Path, password]) { p in
            snr_p12_info(p[0], p[1], &commonName, Int32(commonName.count), &epoch, &message, Int32(message.count))
        }
        guard rc == 0 else {
            throw BridgeError.failed(Self.string(from: message))
        }
        return BridgeP12Info(
            commonName: Self.string(from: commonName),
            notAfter: epoch > 0 ? Date(timeIntervalSince1970: TimeInterval(epoch)) : nil
        )
    }

    // MARK: - Signing

    static func sign(ipaPath: String,
                     p12Path: String,
                     password: String,
                     profilePath: String,
                     bundleIdOverride: String,
                     outputPath: String,
                     tempDir: String) throws -> BridgeSignResult {
        var message = [CChar](repeating: 0, count: 2048)
        var bundleId = [CChar](repeating: 0, count: 512)
        var version = [CChar](repeating: 0, count: 256)
        var displayName = [CChar](repeating: 0, count: 512)

        let rc = withCStrings([ipaPath, p12Path, password, profilePath, bundleIdOverride, outputPath, tempDir]) { p in
            snr_sign_ipa(p[0], p[1], p[2], p[3], p[4], p[5], p[6],
                         &message, Int32(message.count),
                         &bundleId, Int32(bundleId.count),
                         &version, Int32(version.count),
                         &displayName, Int32(displayName.count))
        }
        guard rc == 0 else {
            throw BridgeError.failed(Self.string(from: message))
        }
        return BridgeSignResult(
            bundleId: Self.string(from: bundleId),
            version: Self.string(from: version),
            displayName: Self.string(from: displayName)
        )
    }

    // MARK: - Helpers

    /// Keeps all C string pointers alive for the duration of `body`.
    private static func withCStrings<R>(_ strings: [String], _ body: ([UnsafePointer<CChar>]) -> R) -> R {
        func recurse(_ index: Int, _ pointers: [UnsafePointer<CChar>]) -> R {
            if index == strings.count { return body(pointers) }
            return strings[index].withCString { pointer in
                recurse(index + 1, pointers + [pointer])
            }
        }
        return recurse(0, [])
    }

    private static func string(from buffer: [CChar]) -> String {
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }
}
