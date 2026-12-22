import SwiftUI
import UniformTypeIdentifiers

struct SignView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var installer: LocalInstallServer
    @Environment(\.openURL) private var openURL
    @AppStorage("manifestProxyBase") private var manifestProxyBase = ""

    @State private var ipaURL: URL?
    @State private var ipaName = ""
    @State private var ipaSize = ""
    @State private var showImporter = false

    @State private var selectedCertificateID: UUID?
    @State private var bundleIdOverride = ""

    @State private var signedApp: SignedApp?
    @State private var showSuccess = false

    private var selectedCertificate: CertificateRecord? {
        state.certificate(withID: selectedCertificateID)
    }

    private var canSign: Bool {
        ipaURL != nil && selectedCertificate != nil && !state.isWorking
    }

    private var allowedTypes: [UTType] {
        if let ipa = UTType(filenameExtension: "ipa") {
            return [ipa, .data]
        }
        return [.data]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("ملف التطبيق (IPA)") {
                    Button {
                        showImporter = true
                    } label: {
                        Label(ipaURL == nil ? "اختر ملف IPA" : "تغيير الملف", systemImage: "doc.badge.plus")
                    }
                    if let ipaURL {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ipaName.isEmpty ? ipaURL.lastPathComponent : ipaName)
                                .font(.headline)
                            Text(ipaSize)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("الشهادة") {
                    if state.certificates.isEmpty {
                        Text("لا توجد شهادات. أضف شهادة من تبويب «الشهادات».")
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("الشهادة", selection: $selectedCertificateID) {
                            ForEach(state.certificates) { cert in
                                Text(cert.name).tag(Optional(cert.id))
                            }
                        }
                        if let cert = selectedCertificate {
                            CertificateSummaryView(record: cert)
                        }
                    }
                }

                Section {
                    TextField("مثال: com.example.app", text: $bundleIdOverride)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .disabled(state.isWorking)
                } header: {
                    Text("معرّف الحزمة الجديد (اختياري)")
                } footer: {
                    Text("اتركه فارغًا للإبقاء على المعرّف الأصلي. يجب أن يتوافق المعرّف الجديد مع صلاحيات البروفايل.")
                }

                Section {
                    Button {
                        Task { await sign() }
                    } label: {
                        HStack {
                            Spacer()
                            if state.isWorking {
                                ProgressView().padding(.trailing, 6)
                            }
                            Text(state.isWorking ? "جارٍ التوقيع..." : "وقّع التطبيق").bold()
                            Spacer()
                        }
                    }
                    .disabled(!canSign)

                    if let status = state.statusMessage {
                        Text(status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("وقّع فقط التطبيقات التي تملك حق توقيعها وتوزيعها.")
                }

                if !state.logLines.isEmpty {
                    Section("السجل") {
                        let lines = Array(state.logLines.prefix(8))
                        ForEach(lines.indices, id: \.self) { index in
                            Text(lines[index])
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("التوقيع")
            .fileImporter(isPresented: $showImporter, allowedContentTypes: allowedTypes) { result in
                if case .success(let url) = result {
                    handlePickedIPA(url)
                }
            }
            .onAppear {
                if selectedCertificateID == nil {
                    selectedCertificateID = state.certificates.first(where: { !state.isExpired($0) })?.id
                        ?? state.certificates.first?.id
                }
            }
            .alert("تم التوقيع", isPresented: $showSuccess, presenting: signedApp) { app in
                Button("تثبيت الآن") {
                    Task { await installNow(app) }
                }
                Button("لاحقًا", role: .cancel) {}
            } message: { app in
                Text("\(app.name) أصبح جاهزًا في المكتبة. يمكنك تثبيته على الجهاز الآن أو لاحقًا من تبويب «المكتبة».")
            }
        }
    }

    private func handlePickedIPA(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        let sizeText = values?.fileSize.map { Int64($0).fileSizeText } ?? ""

        ipaURL = url
        ipaName = url.lastPathComponent
        ipaSize = sizeText
    }

    private func sign() async {
        guard let ipaURL, let cert = selectedCertificate else { return }
        if let result = await state.sign(ipaURL: ipaURL, certificate: cert, bundleIdOverride: bundleIdOverride) {
            signedApp = result
            showSuccess = true
        }
    }

    /// One-tap install right after signing, using the same loopback + manifest flow as the Library.
    private func installNow(_ app: SignedApp) async {
        await AppInstaller.install(app,
                                   state: state,
                                   installer: installer,
                                   manifestBase: manifestProxyBase,
                                   openURL: openURL)
    }
}
