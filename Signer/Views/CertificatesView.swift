import SwiftUI
import UniformTypeIdentifiers

struct CertificatesView: View {
    @EnvironmentObject private var state: AppState
    @State private var showAddSheet = false
    @State private var showHelp = false

    var body: some View {
        NavigationStack {
            Group {
                if state.certificates.isEmpty {
                    emptyState
                } else {
                    List {
                        ForEach(state.certificates) { cert in
                            CertificateSummaryView(record: cert)
                                .padding(.vertical, 4)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        state.deleteCertificate(cert)
                                    } label: {
                                        Label("حذف", systemImage: "trash")
                                    }
                                }
                        }
                    }
                }
            }
            .navigationTitle("الشهادات")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showHelp = true
                    } label: {
                        Image(systemName: "questionmark.circle")
                    }
                    .accessibilityLabel("مساعدة")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Label("إضافة شهادة", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddCertificateSheet()
            }
            .sheet(isPresented: $showHelp) {
                HelpSheet()
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.seal")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text("لا توجد شهادات")
                .font(.headline)
            Text("أضف ملف الشهادة (p12) مع البروفايل (mobileprovision) وكلمة المرور.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("إضافة شهادة") {
                showAddSheet = true
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(32)
    }
}

/// Compact summary of a certificate bundle, reused in several screens.
struct CertificateSummaryView: View {
    @EnvironmentObject private var state: AppState
    let record: CertificateRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(record.name)
                    .font(.headline)
                Spacer()
                if state.isExpired(record) {
                    badge("منتهية", color: .red)
                } else {
                    badge("صالحة", color: .green)
                }
            }

            Text(record.profileName)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if let appId = record.applicationId {
                Text("المعرّف: \(appId)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            HStack(spacing: 12) {
                if let expires = record.profileExpiresAt {
                    Label("البروفايل: \(expires.dayText)", systemImage: "calendar")
                }
                if let expires = record.certificateExpiresAt {
                    Label("الشهادة: \(expires.dayText)", systemImage: "hourglass")
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)

            if let count = record.deviceCount {
                Text("الأجهزة المسموحة في البروفايل: \(count)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("بدون قيد أجهزة (Enterprise)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func badge(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.caption2)
            .bold()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}

struct AddCertificateSheet: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var p12URL: URL?
    @State private var profileURL: URL?
    @State private var password = ""
    @State private var displayName = ""
    @State private var showPicker = false
    @State private var localError: String?

    private var canSave: Bool {
        p12URL != nil && profileURL != nil && !password.isEmpty && !state.isWorking
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button {
                        showPicker = true
                    } label: {
                        Label("اختر ملفي الشهادة معًا", systemImage: "folder.badge.plus")
                    }
                    fileRow(title: "الشهادة (.p12)", value: p12URL, placeholder: "لم يُختر بعد", systemImage: "key.horizontal")
                    fileRow(title: "البروفايل (.mobileprovision)", value: profileURL, placeholder: "لم يُختر بعد", systemImage: "doc.text")
                } header: {
                    Text("ملفات الشهادة")
                } footer: {
                    Text("اختر الملفين معًا من تطبيق «الملفات» وسيتم التعرف عليهما تلقائيًا. إن اخترت ملفًا واحدًا فقط، اضغط الزر مرة أخرى لاختيار الملف الآخر.")
                }

                Section("كلمة مرور الشهادة") {
                    SecureField("كلمة المرور", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("اسم للعرض (اختياري)") {
                    TextField("مثال: شهادة فريق التطوير", text: $displayName)
                }

                if let localError {
                    Section {
                        Text(localError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task { await save() }
                    } label: {
                        HStack {
                            Spacer()
                            if state.isWorking {
                                ProgressView().padding(.trailing, 6)
                            }
                            Text("حفظ الشهادة").bold()
                            Spacer()
                        }
                    }
                    .disabled(!canSave)
                } footer: {
                    Text("تُخزَّن الشهادة وكلمة مرورها داخل هذا الجهاز فقط (كلمة المرور في Keychain).")
                }
            }
            .navigationTitle("إضافة شهادة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("إلغاء") { dismiss() }
                }
            }
            .fileImporter(isPresented: $showPicker,
                          allowedContentTypes: [.data],
                          allowsMultipleSelection: true) { result in
                if case .success(let urls) = result {
                    classify(urls)
                }
            }
        }
    }

    private func fileRow(title: String, value: URL?, placeholder: String, systemImage: String) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
            Spacer()
            if let value {
                Text(value.lastPathComponent)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Text(placeholder)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Detects which picked file is the .p12 and which is the .mobileprovision.
    private func classify(_ urls: [URL]) {
        localError = nil
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }

            let ext = url.pathExtension.lowercased()
            if ext == "p12" || ext == "pfx" {
                p12URL = url
            } else if ext == "mobileprovision" || ext == "provisionprofile" {
                profileURL = url
            } else if let data = try? Data(contentsOf: url) {
                // Unknown extension: profiles embed an XML plist, while p12 is DER (starts with 0x30).
                if data.range(of: Data("<?xml".utf8)) != nil, data.range(of: Data("plist".utf8)) != nil {
                    profileURL = url
                } else if data.first == 0x30 {
                    p12URL = url
                }
            }
        }

        if p12URL == nil && profileURL == nil {
            localError = "لم يتم التعرف على أي ملف p12 أو mobileprovision في الاختيار."
        } else if p12URL == nil {
            localError = "تم التعرف على البروفايل. اختر الآن ملف الشهادة (.p12)."
        } else if profileURL == nil {
            localError = "تم التعرف على الشهادة. اختر الآن ملف البروفايل (.mobileprovision)."
        }
    }

    private func save() async {
        guard let p12URL, let profileURL else { return }
        localError = nil
        let ok = await state.addCertificate(p12URL: p12URL,
                                            profileURL: profileURL,
                                            password: password,
                                            displayName: displayName)
        if ok {
            dismiss()
        } else {
            localError = state.errorMessage
            // The error is shown inside this sheet; clear it so RootView's alert doesn't fire.
            state.errorMessage = nil
        }
    }
}
