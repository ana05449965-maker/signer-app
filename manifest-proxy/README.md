# Manifest Proxy (Cloudflare Worker)

## لماذا نحتاجه؟

عند التثبيت عبر OTA، يفتح التطبيق رابطًا مثل:

```
itms-services://?action=download-manifest&url=<MANIFEST_URL>
```

نظام iOS يشترط أن يكون **رابط الـ manifest عبر HTTPS موثوق**، بينما ملف الـ IPA يمكن أن يُقدَّم من خادم loopback المحلي في الجهاز:

```
http://127.0.0.1:<port>/app.ipa
```

هذا الـ Worker الصغير يرجع `manifest.plist` عبر HTTPS، ويضع رابط الـ IPA المحلي داخله.

## النشر (مرة واحدة)

1. أنشئ حساب Cloudflare مجاني (يكفي).
2. ثبّت Wrangler: `npm install -g wrangler`
3. من داخل هذا المجلد:
   ```bash
   wrangler deploy worker.js --name signer-manifest --compatibility-date 2026-01-01
   ```
   أو من لوحة Cloudflare: Workers & Pages → Create Worker → الصق محتوى `worker.js` → Deploy.
4. ستحصل على رابط مثل:
   ```
   https://signer-manifest.<your-subdomain>.workers.dev
   ```
5. افتح تطبيق Signer → تبويب "المكتبة" → "إعدادات التثبيت" → الصق الرابط في حقل **رابط Manifest عبر HTTPS**.

## ملاحظات أمنية

- الـ Worker يتحقق أن رابط الـ IPA يبدأ بـ `http://127.0.0.1:` فقط، ولا يخزّن أي شيء.
- الطلب لا يحتوي على الشهادة ولا على محتوى التطبيق؛ فقط المعرّف والإصدار والاسم.
- إذا لم تضبط الرابط، سيحاول التطبيق استخدام manifest محلي عبر HTTP، وهذا **غالبًا سيرفضه iOS** عند التثبيت الفعلي.
