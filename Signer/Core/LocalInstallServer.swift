import Combine
import Foundation
import Network

private struct HTTPResponse {
    let header: Data
    let body: Data
}

/// Tiny loopback HTTP server used to install a signed IPA on this device.
///
/// Endpoints (bound to 127.0.0.1 only):
///   GET /manifest.plist  -> OTA manifest pointing at http://127.0.0.1:<port>/app.ipa
///   GET /app.ipa         -> the signed IPA
///
/// Note: iOS requires the *manifest* URL to be HTTPS with a trusted certificate.
/// Either configure an HTTPS manifest proxy (see manifest-proxy/worker.js) or test
/// the plain-HTTP manifest with tools that accept it.
@MainActor
final class LocalInstallServer: ObservableObject {

    @Published private(set) var isRunning = false
    @Published private(set) var port: UInt16 = 0
    @Published private(set) var servingTitle: String?

    private struct Payload {
        let title: String
        let bundleId: String
        let version: String
        let ipaFileURL: URL
    }

    private var listener: NWListener?
    private var payload: Payload?
    private let queue = DispatchQueue(label: "com.example.signer.localinstall")

    // MARK: - Lifecycle

    func start(for app: SignedApp, ipaFileURL: URL) {
        stop()
        payload = Payload(title: app.name, bundleId: app.bundleId, version: app.version, ipaFileURL: ipaFileURL)
        servingTitle = app.name

        do {
            let params = NWParameters.tcp
            params.allowLocalEndpointReuse = true
            params.requiredLocalEndpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: .any)

            let listener = try NWListener(using: params)
            listener.newConnectionHandler = { [weak self] connection in
                Task { @MainActor in self?.accept(connection) }
            }
            listener.stateUpdateHandler = { [weak self, weak listener] state in
                Task { @MainActor in
                    guard let self else { return }
                    switch state {
                    case .ready:
                        self.port = listener?.port?.rawValue ?? 0
                        self.isRunning = self.port != 0
                    case .failed, .cancelled:
                        self.isRunning = false
                    default:
                        break
                    }
                }
            }
            self.listener = listener
            listener.start(queue: queue)
        } catch {
            payload = nil
            servingTitle = nil
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        isRunning = false
        port = 0
        servingTitle = nil
        payload = nil
    }

    // MARK: - Install URL

    /// Builds the `itms-services://` URL for the currently served app.
    ///
    /// - Parameter manifestBase: optional HTTPS endpoint (e.g. the Cloudflare Worker) that
    ///   returns a manifest for the query parameters `ipa`, `bundleId`, `version`, `title`.
    ///   When `nil`/empty, the local `http://127.0.0.1:<port>/manifest.plist` is used.
    func itmsURL(manifestBase: String?) -> URL? {
        guard isRunning, port != 0, let payload else { return nil }

        let manifestURL: String
        let trimmedBase = (manifestBase ?? "").trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedBase.isEmpty {
            manifestURL = "http://127.0.0.1:\(port)/manifest.plist"
        } else {
            guard var components = URLComponents(string: trimmedBase) else { return nil }
            var items = components.queryItems ?? []
            items.append(contentsOf: [
                URLQueryItem(name: "ipa", value: "http://127.0.0.1:\(port)/app.ipa"),
                URLQueryItem(name: "bundleId", value: payload.bundleId),
                URLQueryItem(name: "version", value: payload.version),
                URLQueryItem(name: "title", value: payload.title)
            ])
            components.queryItems = items
            guard let built = components.url else { return nil }
            manifestURL = built.absoluteString
        }

        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        guard let encoded = manifestURL.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "itms-services://?action=download-manifest&url=\(encoded)")
    }

    // MARK: - Connections

    private func accept(_ connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16 * 1024) { [weak self] data, _, _, error in
            guard error == nil,
                  let data,
                  let text = String(data: data, encoding: .utf8),
                  let requestLine = text.components(separatedBy: "\r\n").first else {
                connection.cancel()
                return
            }
            Task { @MainActor in
                guard let self else {
                    connection.cancel()
                    return
                }
                let response = self.makeResponse(forRequestLine: requestLine)
                self.send(response, on: connection)
            }
        }
    }

    private func makeResponse(forRequestLine requestLine: String) -> HTTPResponse {
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else {
            return Self.response(status: "400 Bad Request", contentType: "text/plain; charset=utf-8", body: Data("Bad Request".utf8))
        }
        let path = String(parts[1])

        guard let payload else {
            return Self.response(status: "404 Not Found", contentType: "text/plain; charset=utf-8", body: Data("Not Found".utf8))
        }

        switch path {
        case "/app.ipa":
            guard let data = try? Data(contentsOf: payload.ipaFileURL) else {
                return Self.response(status: "404 Not Found", contentType: "text/plain; charset=utf-8", body: Data("IPA not found".utf8))
            }
            return Self.response(status: "200 OK", contentType: "application/octet-stream", body: data)

        case "/manifest.plist":
            let ipaURL = "http://127.0.0.1:\(port)/app.ipa"
            guard let plist = Self.makeManifest(title: payload.title,
                                                bundleId: payload.bundleId,
                                                version: payload.version,
                                                ipaURL: ipaURL) else {
                return Self.response(status: "500 Internal Server Error", contentType: "text/plain; charset=utf-8", body: Data("Manifest error".utf8))
            }
            return Self.response(status: "200 OK", contentType: "application/xml", body: plist)

        default:
            return Self.response(status: "404 Not Found", contentType: "text/plain; charset=utf-8", body: Data("Not Found".utf8))
        }
    }

    // MARK: - Sending

    private nonisolated func send(_ response: HTTPResponse, on connection: NWConnection) {
        connection.send(content: response.header, completion: .contentProcessed { error in
            guard error == nil, !response.body.isEmpty else {
                connection.cancel()
                return
            }
            Self.sendBody(response.body, on: connection)
        })
    }

    private nonisolated static func sendBody(_ body: Data, on connection: NWConnection) {
        let chunkSize = 256 * 1024
        var offset = 0

        func sendNext() {
            let end = min(offset + chunkSize, body.count)
            let chunk = body.subdata(in: offset..<end)
            let isLast = end >= body.count
            connection.send(content: chunk,
                            contentContext: .defaultMessage,
                            isComplete: isLast,
                            completion: .contentProcessed { error in
                if error != nil {
                    connection.cancel()
                    return
                }
                if isLast {
                    connection.cancel()
                    return
                }
                offset = end
                sendNext()
            })
        }
        sendNext()
    }

    // MARK: - Manifest

    private nonisolated static func makeManifest(title: String, bundleId: String, version: String, ipaURL: String) -> Data? {
        let manifest: [String: Any] = [
            "items": [
                [
                    "assets": [
                        [
                            "kind": "software-package",
                            "url": ipaURL
                        ]
                    ],
                    "metadata": [
                        "bundle-identifier": bundleId,
                        "bundle-version": version,
                        "kind": "software",
                        "title": title
                    ]
                ]
            ]
        ]
        return try? PropertyListSerialization.data(fromPropertyList: manifest, format: .xml, options: 0)
    }

    private nonisolated static func response(status: String, contentType: String, body: Data) -> HTTPResponse {
        let head = "HTTP/1.1 \(status)\r\n"
            + "Content-Type: \(contentType)\r\n"
            + "Content-Length: \(body.count)\r\n"
            + "Connection: close\r\n"
            + "Cache-Control: no-store\r\n"
            + "\r\n"
        return HTTPResponse(header: Data(head.utf8), body: body)
    }
}
