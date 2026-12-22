/**
 * Signer manifest proxy (Cloudflare Worker).
 *
 * iOS installs OTA manifests only from a trusted HTTPS URL, while the IPA itself can be
 * fetched from the device's loopback server (http://127.0.0.1:<port>/app.ipa).
 *
 * Deploy this Worker (free plan is enough), then paste its URL into the app under
 * Library -> "إعدادات التثبيت" -> "رابط Manifest عبر HTTPS".
 *
 * Example request from the app:
 *   https://signer-manifest.<your-subdomain>.workers.dev/?ipa=http%3A%2F%2F127.0.0.1%3A51234%2Fapp.ipa&bundleId=com.example.app&version=1.0&title=My%20App
 */

const escapeXML = (value) =>
  String(value).replace(/[<>&"']/g, (c) => ({
    "<": "&lt;",
    ">": "&gt;",
    "&": "&amp;",
    '"': "&quot;",
    "'": "&apos;",
  }[c]));

export default {
  async fetch(request) {
    const url = new URL(request.url);
    const ipa = url.searchParams.get("ipa") || "";
    const bundleId = url.searchParams.get("bundleId") || "";
    const version = url.searchParams.get("version") || "1.0";
    const title = url.searchParams.get("title") || "Signed App";

    // The package URL is restricted to the device's own loopback server.
    if (!/^http:\/\/127\.0\.0\.1:\d{1,5}\/app\.ipa$/.test(ipa)) {
      return new Response("invalid ipa url", { status: 400 });
    }
    if (!/^[A-Za-z0-9._-]{1,155}$/.test(bundleId)) {
      return new Response("invalid bundle id", { status: 400 });
    }

    const plist = `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>items</key>
  <array>
    <dict>
      <key>assets</key>
      <array>
        <dict>
          <key>kind</key>
          <string>software-package</string>
          <key>url</key>
          <string>${escapeXML(ipa)}</string>
        </dict>
      </array>
      <key>metadata</key>
      <dict>
        <key>bundle-identifier</key>
        <string>${escapeXML(bundleId)}</string>
        <key>bundle-version</key>
        <string>${escapeXML(version)}</string>
        <key>kind</key>
        <string>software</string>
        <key>title</key>
        <string>${escapeXML(title)}</string>
      </dict>
    </dict>
  </array>
</dict>
</plist>
`;

    return new Response(plist, {
      headers: {
        "Content-Type": "text/xml; charset=utf-8",
        "Cache-Control": "no-store",
      },
    });
  },
};
