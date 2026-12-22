import SwiftUI

/// Quick-start help: what files are needed and how to find the device UDID.
struct HelpSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("ماذا أحتاج؟") {
                    Label("ملف الشهادة: cert.p12 مع كلمة مرورها", systemImage: "key.horizontal")
                    Label("ملف البروفايل: profile.mobileprovision المطابق لنفس الشهادة", systemImage: "doc.text")
                    Label("أن يكون UDID جهازك مسجّلًا في البروفايل", systemImage: "iphone")
                }

                Section("كيف أحصل على UDID جهازي؟") {
                    Text("1. وصّل الآيفون بالكمبيوتر (Mac أو Windows).")
                    Text("2. افتح Finder (على Mac) أو iTunes / تطبيق Apple Devices (على Windows).")
                    Text("3. اختر جهازك، ثم انقر على نص UDID الظاهر تحت الاسم أو السعة ليُنسخ.")
                    Text("4. أرسل UDID إلى مزوّد الشهادة ليضيفه إلى البروفايل.")
                }

                Section("نصائح") {
                    Text("• إذا رفض التطبيق الشهادة: تأكد أن كلمة المرور صحيحة وأن البروفايل والشهادة من نفس الحساب.")
                    Text("• إذا ظهرت «منتهية»: اطلب من المزوّد تجديد الشهادة أو البروفايل.")
                    Text("• البروفايل يسمح بعدد محدود من الأجهزة (عادة 100 جهاز/سنة) — أضف UDID قبل التوقيع.")
                    Text("• تثبيت التطبيق الموقّع على جهاز آخر يتطلب أن يكون UDID ذلك الجهاز مسجّلًا في نفس البروفايل.")
                }
            }
            .navigationTitle("مساعدة سريعة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("تم") { dismiss() }
                }
            }
        }
    }
}
