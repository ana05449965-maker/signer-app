# Signer — تطبيق توقيع IPA على الجهاز (iOS)

هيكل مشروع كامل (Starter) لتطبيق SwiftUI يعمل على الآيفون نفسه:

- يستورد **شهادة توقيع** جاهزة: `cert.p12` + كلمة المرور + `profile.mobileprovision`
- **يوقّع ملفات IPA** محليًا باستخدام محرك [zsign](https://github.com/zhlynn/zsign) (MIT) بدون كمبيوتر
- يحفظ التطبيقات الموقّعة في **مكتبة** داخل الجهاز مع مشاركتها أو تثبيتها
- **متجر/دليل** بالتطبيقات مفتوحة المصدر وروابط App Store الرسمية

> ⚠️ **نطاق الاستخدام:** هذا المشروع لتوقيع التطبيقات التي **تملك حق توقيعها وتوزيعها** (تطبيقاتك، تطبيقات فريقك، مشاريع مرخّصة لك).
> لا يتضمن ولا ينبغي استخدامه لتوزيع نسخ معدّلة أو مقرصنة من تطبيقات الغير (مثل نسخ «بلس» من تطبيقات التواصل) — ذلك مخالف لحقوق النشر وشروط Apple، ويُعرّض حسابات المستخدمين للحظر.

---

## أسهل طريقة للبدء

### الخيار أ — بدون Mac (Codemagic — مجاني ويشتغل مع الحسابات الجديدة)
1. سجّل في [Codemagic](https://codemagic.io/signup) بحساب GitHub (Authorize).
2. Add application → اختر مستودع GitHub: `ana05449965-maker/signer-app`.
3. اختر **iOS App** ثم **codemagic.yaml** (المشروع يحتوي `codemagic.yaml` جاهزًا).
4. اختر الـ Workflow: **Signer unsigned IPA** → **Start new build**.
5. بعد 5–10 دقائق نزّل الـ Artifact: **`Signer-unsigned.ipa`**.
6. وقّع هذا الملف بشهادتك (عبر مزوّد الشهادة أو أداة التوقيع لديك) ثم ثبّته على جهازك، وبعدها يستطيع التطبيق توقيع بقية ملفات IPA بنفسه.

> Codemagic يعطي 500 دقيقة macOS مجانية شهريًا. البناء لا يحتاج حساب مطوّر Apple (`CODE_SIGNING_ALLOWED=NO`).

### الخيار أ-بديل — GitHub Actions (قد يتأخر على الحسابات الجديدة)
نفس المشروع يحتوي `.github/workflows/build-unsigned-ipa.yml`: ارفعه على GitHub → Actions → **Build unsigned IPA** → Run workflow. ملاحظة: macOS runners على الحسابات الجديدة قد تبقى في الطابور طويلًا (هذا ما حدث مع حساب أُنشئ حديثًا)، بينما Ubuntu يعمل فورًا.

### الخيار ب — على Mac بأمر واحد
```bash
cd signer-app
chmod +x scripts/*.sh
./scripts/setup.sh
```
السكربت يثبّت XcodeGen إن لزم، يجلب zsign و OpenSSL، يولّد `Signer.xcodeproj` ويفتحه في Xcode. بعدها اختر Team و Bundle ID فريد واضغط ⌘R.

---

## المكوّنات

| المكوّن | الدور |
|---|---|
| `Signer/App` | نقطة الدخول `SignerApp` + `RootView` بتبويبات: التوقيع، المكتبة، الشهادات، المتجر |
| `Signer/Views` | شاشات SwiftUI: `SignView`، `CertificatesView` (+ `AddCertificateSheet`)، `LibraryView`، `CatalogView`، `HelpSheet` |
| `Signer/Core/AppState` | إدارة الحالة: الشهادات، المكتبة، دالة التوقيع، السجل، الحفظ على القرص |
| `Signer/Core/AppInstaller` | مسار التثبيت المشترك (تشغيل الخادم المحلي ثم فتح `itms-services`) — يُستخدم من التوقيع والمكتبة |
| `Signer/Core/Bridge` | غلاف Swift حول جسر C |
| `Signer/Core/ProvisioningProfileParser` | قراءة `mobileprovision`: الاسم، UUID، الفريق، تاريخ الانتهاء، الأجهزة المسموحة (UDIDs)، الصلاحيات |
| `Signer/Core/KeychainStore` | حفظ كلمة مرور الـ p12 في Keychain |
| `Signer/Core/LocalInstallServer` | خادم HTTP محلي على `127.0.0.1` لتقديم الـ IPA و manifest التثبيت (OTA) |
| `Signer/Bridge/SignerBridge.h/.mm` | جسر Objective-C++ يستدعي zsign: `snr_sign_ipa` و `snr_p12_info` |
| `Signer/Catalog/CatalogData` | بيانات المتجر (مشاريع مفتوحة المصدر + روابط رسمية) |
| `Signer/Resources` | `Info.plist` + `Assets.xcassets` (أيقونة التطبيق واللون) |
| `vendor/` | يُجلب تلقائيًا عبر `scripts/bootstrap.sh`: zsign + OpenSSL.xcframework |
| `manifest-proxy/` | Cloudflare Worker صغير لخدمة manifest عبر HTTPS (مطلوب لتثبيت OTA الفعلي على iOS) |
| `scripts/` | `setup.sh` (أمر واحد على Mac)، `bootstrap.sh` (جلب الاعتماديات)، `generate.sh` (توليد مشروع Xcode) |
| `.github/workflows/` | بناء تلقائي لـ IPA غير موقّع على GitHub بدون Mac |
| `codemagic.yaml` | إعداد بناء غير موقّع على Codemagic (الخيار الموصى به للحسابات الجديدة) |
| `project.yml` | تعريف مشروع XcodeGen |

---

## المتطلبات

- **Mac** + **Xcode 15 أو أحدث** (لا يمكن بناء تطبيقات iOS على Windows)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- **حساب مطوّر Apple** (مجاني أو مدفوع) لبناء التطبيق وتشغيله على جهازك — أو شهادة توقيع تشمل UDID جهازك
- شهادة جاهزة للاستخدام داخل التطبيق: `p12` + كلمة المرور + `mobileprovision` (بروفايل Development أو Ad Hoc يشمل جهازك، أو Enterprise)

---

## خطوات البناء (يدويًا)

> الطريقة المختصرة على Mac هي `./scripts/setup.sh` (في الأعلى). هذه الخطوات إن أردت التحكم بكل مرحلة:

```bash
# 1. ادخل مجلد المشروع
cd signer-app

# 2. اجلب الاعتماديات (zsign + OpenSSL.xcframework) وولّد مشروع Xcode
chmod +x scripts/*.sh
./scripts/generate.sh

# 3. افتح المشروع
open Signer.xcodeproj
```

داخل Xcode:

1. اختر target **Signer** → تبويب **Signing & Capabilities**:
   - حدّد **Team** الخاص بك
   - غيّر **Bundle Identifier** إلى معرّف فريد (مثل `com.yourname.signer`)
2. وصّل جهاز الآيفون (يُفضّل جهاز مسجّل UDID في بروفايل الشهادة) واختره كـ Run Destination
3. اضغط **Run** (⌘R)

> إذا لم يتعرّف XcodeGen على `OpenSSL.xcframework` كاعتمادية: من `Signer` → General → Frameworks, Libraries, and Embedded Content → أضف `vendor/openssl/OpenSSL.xcframework` يدويًا واختر **Embed & Sign**.

> **بدون XcodeGen؟** يمكنك إنشاء مشروع iOS App فارغ في Xcode، ثم إضافة ملفات `Signer/` و`vendor/zsign/src` (مع استثناء `zsign.cpp` وملفات `iowin32` و`mztools`)، وضبط Header Search Paths و Swift Bridging Header كما في `project.yml`.

---

## طريقة الاستخدام

### 1) إضافة شهادة (تبويب «الشهادات» → +)
- اضغط «اختر ملفي الشهادة معًا» وحدّد `p12` + `mobileprovision` (يتم التعرف عليهما تلقائيًا؛ ويمكن الاختيار على دفعتين)
- أدخل كلمة مرور الـ p12
- عند الحفظ يتحقق التطبيق من:
  - صحة فك الشهادة (عبر OpenSSL) وقراءة اسمها وتاريخ انتهائها
  - قراءة البروفايل: الفريق، الصلاحيات، الأجهزة، تاريخ الانتهاء
  - رفض البروفايل/الشهادة المنتهية
- يُخزَّن الملفان داخل حاوية التطبيق، وكلمة المرور في **Keychain**.
- زر **؟** أعلى الشاشة يعرض مساعدة سريعة (ما تحتاجه + كيف تجيب UDID من Finder/iTunes).

### 2) توقيع تطبيق (تبويب «التوقيع»)
- اختر ملف `.ipa`
- اختر الشهادة
- (اختياري) غيّر Bundle ID — يجب أن يكون متوافقًا مع صلاحيات البروفايل
- اضغط «وقّع التطبيق» → يعمل zsign على خيط خلفي (فك الضغط، إعادة توقيع كل الملفات التنفيذية، توليد CodeResources، إعادة التغليف)
- عند النجاح يظهر خيار **«تثبيت الآن»** مباشرة، أو «لاحقًا» ليظهر التطبيق في «المكتبة»

### 3) التثبيت / المشاركة (تبويب «المكتبة»)
- **مشاركة**: يفتح Share Sheet (حفظ في الملفات، AirDrop، إرسال لجهاز آخر…) — أبسط طريقة لتثبيت الـ IPA على جهاز آخر مسموح في البروفايل.
- **تثبيت على الجهاز (OTA)**: يشغّل خادم loopback على `127.0.0.1` ويقدّم:
  - `/app.ipa` → الملف الموقّع
  - `/manifest.plist` → manifest التثبيت
  ثم يفتح `itms-services://?action=download-manifest&url=...`.

#### مهم: manifest عبر HTTPS
نظام iOS يشترط أن يكون **رابط الـ manifest** عبر HTTPS موثوق، بينما يقبل أن يكون رابط الـ IPA من `127.0.0.1`.

1. انشر الـ Worker الموجود في `manifest-proxy/worker.js` على Cloudflare (التفاصيل في `manifest-proxy/README.md`)
2. في التطبيق: تبويب «المكتبة» → «إعدادات التثبيت» → الصق رابط الـ Worker
3. عند الضغط على «تثبيت»، يُرسل التطبيق للـ Worker معاملات `ipa` و`bundleId` و`version` و`title`، والـ Worker يرجع manifest عبر HTTPS يشير إلى الـ IPA المحلي.

بدون رابط الـ Worker سيُستخدم `http://127.0.0.1:<port>/manifest.plist` وهو غالبًا **سيرفضه iOS** عند التثبيت الفعلي.

---

## كيف يعمل التوقيع داخليًا؟

```
IPA
 └─ Payload/App.app
     ├─ App (Mach-O)        ← يُوقَّع بـ CMS + CodeDirectory (SHA-256)
     ├─ Info.plist          ← يُحدَّث عند تغيير Bundle ID
     ├─ embedded.mobileprovision ← يُزرع بروفايل الشهادة
     └─ _CodeSignature/CodeResources ← يُعاد توليده
```

1. `ZSignAsset::Init("", p12, profile, "", password, false, true, false)` يحمّل الشهادة والمفتاح من الـ p12 ويستخرج صلاحيات البروفايل.
2. `Zip::Extract` يفك ضغط الـ IPA إلى مجلد مؤقت.
3. `ZBundle::SignFolder` يوقّع كل الملفات التنفيذية (التطبيق + الإمتدادات إن وُجدت ولها بروفايل مناسب) ويولّد `CodeResources`.
4. `Zip::Archive` يعيد التغليف إلى IPA جديد.
5. تُقرأ بيانات `Info.plist` النهائية (Bundle ID، الإصدار، الاسم) وتُعاد إلى Swift.

---

## القيود المعروفة (النسخة الحالية)

- **الإمتدادات (Extensions / Watch App)**: التوقيع يستخدم بروفايلًا واحدًا للتطبيق. التطبيقات التي تحتوي إمتدادات تحتاج بروفايلات منفصلة لكل إمتداد (غير مدعوم في هذا الهيكل بعد).
- **عدد الأجهزة**: التثبيت لا يعمل إلا على الأجهزة المسجّلة (UDID) في البروفايل المستورد — هذا قيد Apple وليس قيد التطبيق. (بروفايل Enterprise لا يقيّد الأجهزة لكنه للمؤسسة الداخلية فقط.)
- **قراءة UDID الجهاز الحالي**: غير مضمّنة (تتطلب pairing file/idevice)؛ التطبيق يعرض أجهزة البروفايل فقط.
- **OTA**: يعتمد على manifest خارجي عبر HTTPS كما شُرح أعلاه.
- **الأداء**: الـ IPA يُقرأ كاملًا في الذاكرة عند تقديمه عبر الخادم المحلي — مناسب للتطبيقات العادية، ويمكن تحويله إلى streaming لاحقًا.
- لم يُختبر البناء على Xcode بعد (كُتب هذا الهيكل على Windows) — توقّع تعديلات بسيطة عند أول Build.

## خارطة الطريق المقترحة

1. البناء والتحقق على جهاز حقيقي + إصلاح أي أخطاء ترجمة
2. استيراد/عرض UDID والقدرة على نسخه لمشاركته مع مزوّد الشهادة
3. دعم بروفايلات متعددة للإمتدادات (App/Extensions/Watch)
4. التثبيت المباشر عبر `idevice` / `installd` (مثل SideStore) بدل OTA
5. تنزيل التطبيقات من روابط IPA مباشرة + إعادة التوقيع التلقائي
6. تنبيهات انتهاء الشهادة/البروفايل + تجديد تلقائي
7. دعم certificates مولّدة عبر Apple Developer API (BYOC: المستخدم يجيب حسابه الخاص)

---

## حل المشكلات

| المشكلة | السبب المحتمل / الحل |
|---|---|
| `fatal error: 'openssl/...' file not found` | شغّل `./scripts/bootstrap.sh` وتأكد من وجود `vendor/openssl/OpenSSL.xcframework` |
| أخطاء ربط `_PKCS12_parse` أو رموز OpenSSL | أضف `OpenSSL.xcframework` إلى Target → Frameworks مع **Embed & Sign** |
| «تعذّر فتح الشهادة: كلمة المرور غير صحيحة» | تحقق من كلمة مرور p12 (حساسة لحالة الأحرف) |
| «فشل توقيع التطبيق» | البروفايل لا يطابق الشهادة، أو لا يسمح بمعرّف الحزمة/الصلاحيات، أو انتهت صلاحيته |
| التثبيت OTA لا يبدأ | لم يُضبط رابط HTTPS للـ manifest، أو الخادم المحلي لم يبدأ |
| التطبيق الموقّع لا يفتح على الجهاز | UDID الجهاز غير مسجّل في البروفايل، أو الشهادة/البروفايل منتهيان |

---

## التراخيص والاعتمادات

- [zsign](https://github.com/zhlynn/zsign) — MIT License (© zhlynn)
- [OpenSSL](https://github.com/krzyzanowskim/OpenSSL) — OpenSSL License / Apache 2.0 (binary xcframework من krzyzanowskim/OpenSSL)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) — MIT (أداة توليد المشروع)
- Feather / SideStore / ForgeSign — مشاريع مرجعية مفيدة في نفس المجال (رخص GPL/AGPL لبعضها؛ لم يُنسخ منها كود هنا)
