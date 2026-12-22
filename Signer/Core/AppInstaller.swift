import SwiftUI

/// Shared "install this signed IPA on the current device" flow:
/// starts the loopback server, waits until it is ready, then opens the itms-services URL.
@MainActor
enum AppInstaller {

    @discardableResult
    static func install(_ app: SignedApp,
                        state: AppState,
                        installer: LocalInstallServer,
                        manifestBase: String,
                        openURL: OpenURLAction) async -> Bool {
        let file = state.libraryFile(for: app)
        guard FileManager.default.fileExists(atPath: file.path) else {
            state.errorMessage = "ملف IPA غير موجود."
            return false
        }

        installer.start(for: app, ipaFileURL: file)
        for _ in 0..<40 {
            if installer.isRunning { break }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }

        guard installer.isRunning, let url = installer.itmsURL(manifestBase: manifestBase) else {
            state.errorMessage = "تعذّر تشغيل خادم التثبيت المحلي."
            return false
        }

        let accepted = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            openURL(url) { accepted in
                continuation.resume(returning: accepted)
            }
        }

        if !accepted {
            state.errorMessage = "لم يستطع النظام فتح رابط التثبيت. تأكد من إعداد رابط HTTPS للـ manifest من «إعدادات التثبيت» في المكتبة."
        }
        return accepted
    }
}
