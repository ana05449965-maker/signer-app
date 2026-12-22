import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var installer: LocalInstallServer
    @Environment(\.openURL) private var openURL

    @AppStorage("manifestProxyBase") private var manifestProxyBase = ""
    @State private var installingID: UUID?

    var body: some View {
        NavigationStack {
            Group {
                if state.library.isEmpty {
                    emptyState
                } else {
                    List {
                        Section {
                            ForEach(state.library) { app in
                                LibraryRow(app: app, isInstalling: installingID == app.id) {
                                    Task { await install(app) }
                                }
                            }
                            .onDelete { indexSet in
                                let apps = indexSet.compactMap { index in
                                    index < state.library.count ? state.library[index] : nil
                                }
                                for app in apps {
                                    state.deleteLibraryItem(app)
                                }
                            }
                        }

                        Section {
                            DisclosureGroup("إعدادات التثبيت") {
                                TextField("https://signer-manifest.<sub>.workers.dev", text: $manifestProxyBase)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .keyboardType(.URL)
                                Text("iOS يتطلب أن يكون رابط الـ manifest عبر HTTPS موثوق. انشر الـ Worker الموجود في manifest-proxy/ والصق رابطه هنا. بدونه سيُستخدم manifest محلي عبر HTTP وقد يرفضه iOS.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("المكتبة")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "square.stack.3d.up")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("لا توجد تطبيقات موقّعة")
                .font(.headline)
            Text("وقّع ملف IPA من تبويب «التوقيع» وسيظهر هنا جاهزًا للتثبيت أو المشاركة.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
    }

    private func install(_ app: SignedApp) async {
        installingID = app.id
        defer { installingID = nil }
        await AppInstaller.install(app,
                                   state: state,
                                   installer: installer,
                                   manifestBase: manifestProxyBase,
                                   openURL: openURL)
    }
}

private struct LibraryRow: View {
    @EnvironmentObject private var state: AppState
    let app: SignedApp
    let isInstalling: Bool
    let onInstall: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(app.name)
                    .font(.headline)
                Spacer()
                Text(app.version)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(app.bundleId)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text("الشهادة: \(app.certificateName) • \(app.sizeBytes.fileSizeText) • \(app.signedAt.dayText)")
                .font(.caption2)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Button(action: onInstall) {
                    if isInstalling {
                        ProgressView()
                    } else {
                        Label("تثبيت على الجهاز", systemImage: "arrow.down.app")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(isInstalling)

                ShareLink(item: state.libraryFile(for: app)) {
                    Label("مشاركة", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.top, 2)
        }
        .padding(.vertical, 4)
    }
}
