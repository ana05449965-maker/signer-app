//
//  SignerBridge.mm
//  Objective-C++ wrapper around the zsign engine (https://github.com/zhlynn/zsign, MIT).
//

#import "SignerBridge.h"
#import <Foundation/Foundation.h>

#include <cstdio>
#include <cstring>
#include <ctime>
#include <string>
#include <vector>

#include "common.h"
#include "bundle.h"
#include "openssl.h"
#include "archive.h"

#include <openssl/pkcs12.h>
#include <openssl/x509.h>
#include <openssl/evp.h>
#include <openssl/bio.h>
#include <openssl/err.h>

using namespace std;

namespace {

void setMessage(char *buffer, int length, const string &message) {
    if (!buffer || length <= 0) return;
    snprintf(buffer, (size_t)length, "%s", message.c_str());
    buffer[length - 1] = '\0';
}

void copyOut(char *buffer, int length, const string &value) {
    if (!buffer || length <= 0) return;
    snprintf(buffer, (size_t)length, "%s", value.c_str());
    buffer[length - 1] = '\0';
}

/// Reads a string value from an Info.plist (XML or binary) using Foundation.
bool readPlistString(const string &plistPath, NSString *key, string &out) {
    @autoreleasepool {
        NSString *path = [NSString stringWithUTF8String:plistPath.c_str()];
        if (!path) return false;
        NSData *data = [NSData dataWithContentsOfFile:path];
        if (!data) return false;
        id plist = [NSPropertyListSerialization propertyListWithData:data
                                                             options:NSPropertyListImmutable
                                                              format:NULL
                                                               error:NULL];
        if (![plist isKindOfClass:[NSDictionary class]]) return false;
        id value = ((NSDictionary *)plist)[key];
        if (![value isKindOfClass:[NSString class]]) return false;
        const char *utf8 = [(NSString *)value UTF8String];
        if (!utf8) return false;
        out = utf8;
        return true;
    }
}

} // namespace

extern "C" int snr_sign_ipa(const char *ipaPath,
                            const char *p12Path,
                            const char *password,
                            const char *profilePath,
                            const char *bundleIdOverride,
                            const char *outputPath,
                            const char *tempDir,
                            char *message, int messageLen,
                            char *bundleId, int bundleIdLen,
                            char *version, int versionLen,
                            char *displayName, int displayNameLen) {
    @autoreleasepool {
        const string ipa = ipaPath ? ipaPath : "";
        const string p12 = p12Path ? p12Path : "";
        const string prov = profilePath ? profilePath : "";
        const string out = outputPath ? outputPath : "";
        const string tmp = tempDir ? tempDir : "";
        const string bundleIdNew = bundleIdOverride ? bundleIdOverride : "";
        const string pass = password ? password : "";

        if (ipa.empty() || !ZFile::IsFileExists(ipa.c_str())) {
            setMessage(message, messageLen, "ملف IPA غير موجود.");
            return 1;
        }
        if (p12.empty() || !ZFile::IsFileExists(p12.c_str())) {
            setMessage(message, messageLen, "ملف الشهادة (p12) غير موجود.");
            return 2;
        }
        if (prov.empty() || !ZFile::IsFileExists(prov.c_str())) {
            setMessage(message, messageLen, "ملف البروفايل (mobileprovision) غير موجود.");
            return 3;
        }
        if (out.empty()) {
            setMessage(message, messageLen, "مسار الملف الناتج غير محدد.");
            return 4;
        }
        if (tmp.empty() || !ZFile::IsFolder(tmp.c_str())) {
            setMessage(message, messageLen, "مجلد العمل المؤقت غير صالح.");
            return 5;
        }
        if (!ZFile::IsZipFile(ipa.c_str())) {
            setMessage(message, messageLen, "الملف المختار ليس ملف IPA صالحًا.");
            return 6;
        }

        // 1. Load certificate + profile (zsign extracts the profile's entitlements).
        ZSignAsset asset;
        if (!asset.Init("", p12, prov, "", pass, false, true, false)) {
            setMessage(message, messageLen, "فشل تحميل الشهادة أو البروفايل. تحقق من كلمة المرور وأن البروفايل يطابق الشهادة.");
            return 10;
        }

        // 2. Extract the IPA into a scratch folder.
        const string folder = ZFile::GetRealPathV("%s/ipa_%llu", tmp.c_str(), ZUtil::GetMicroSecond());
        if (!Zip::Extract(ipa.c_str(), folder.c_str())) {
            setMessage(message, messageLen, "فشل فك ضغط ملف IPA.");
            return 11;
        }

        // 3. Re-sign every Mach-O and seal resources inside the extracted bundle.
        ZBundle bundle;
        bundle.m_bEnableDocuments = false;
        bundle.m_bRemoveExtensions = false;
        bundle.m_bRemoveWatchApp = false;
        bundle.m_bRemoveUISupportedDevices = false;
        bundle.m_bInjectExtensions = false;

        vector<string> dylibs;
        vector<string> removeDylibs;
        const bool signedOK = bundle.SignFolder(&asset, folder, bundleIdNew, "", "", dylibs, removeDylibs,
                                                true,  // force re-sign
                                                false, // weak inject
                                                false, // cache
                                                false  // keep embedded provision
        );
        if (!signedOK) {
            ZFile::RemoveFolder(folder.c_str());
            setMessage(message, messageLen, "فشل توقيع التطبيق. تأكد أن البروفايل يشمل معرّف الحزمة وصلاحيات التطبيق.");
            return 12;
        }

        // 4. Package the signed bundle back into an IPA (root folder that contains Payload/).
        const size_t pos = bundle.m_strAppFolder.rfind("/Payload/");
        if (pos == string::npos || pos == 0) {
            ZFile::RemoveFolder(folder.c_str());
            setMessage(message, messageLen, "لم يتم العثور على مجلد Payload بعد التوقيع.");
            return 13;
        }
        const string baseFolder = bundle.m_strAppFolder.substr(0, pos);
        if (!Zip::Archive(baseFolder, out, 0)) {
            ZFile::RemoveFolder(folder.c_str());
            setMessage(message, messageLen, "فشل إنشاء ملف IPA الموقّع.");
            return 14;
        }

        // 5. Report metadata of the signed app (used by the install manifest).
        const string infoPlist = bundle.m_strAppFolder + "/Info.plist";
        string resolvedBundleId, resolvedVersion, resolvedName;
        readPlistString(infoPlist, @"CFBundleIdentifier", resolvedBundleId);
        if (!readPlistString(infoPlist, @"CFBundleShortVersionString", resolvedVersion)) {
            readPlistString(infoPlist, @"CFBundleVersion", resolvedVersion);
        }
        if (!readPlistString(infoPlist, @"CFBundleDisplayName", resolvedName)) {
            if (!readPlistString(infoPlist, @"CFBundleName", resolvedName)) {
                resolvedName = resolvedBundleId;
            }
        }
        copyOut(bundleId, bundleIdLen, resolvedBundleId);
        copyOut(version, versionLen, resolvedVersion);
        copyOut(displayName, displayNameLen, resolvedName);

        ZFile::RemoveFolder(folder.c_str());
        setMessage(message, messageLen, "تم التوقيع بنجاح.");
        return 0;
    }
}

extern "C" int snr_p12_info(const char *p12Path,
                            const char *password,
                            char *commonName, int commonNameLen,
                            long long *notAfterEpoch,
                            char *message, int messageLen) {
    @autoreleasepool {
        const string path = p12Path ? p12Path : "";
        if (path.empty() || !ZFile::IsFileExists(path.c_str())) {
            setMessage(message, messageLen, "ملف الشهادة (p12) غير موجود.");
            return 1;
        }

        BIO *bio = BIO_new_file(path.c_str(), "rb");
        if (!bio) {
            setMessage(message, messageLen, "تعذّر فتح ملف الشهادة.");
            return 2;
        }
        PKCS12 *p12 = d2i_PKCS12_bio(bio, NULL);
        BIO_free(bio);
        if (!p12) {
            ERR_clear_error();
            setMessage(message, messageLen, "ملف p12 غير صالح.");
            return 3;
        }

        EVP_PKEY *pkey = NULL;
        X509 *cert = NULL;
        STACK_OF(X509) *ca = NULL;
        const int parsed = PKCS12_parse(p12, password ? password : "", &pkey, &cert, &ca);
        PKCS12_free(p12);

        if (!parsed || !cert) {
            if (ca) sk_X509_pop_free(ca, X509_free);
            if (pkey) EVP_PKEY_free(pkey);
            if (cert) X509_free(cert);
            ERR_clear_error();
            setMessage(message, messageLen, "تعذّر فتح الشهادة: كلمة المرور غير صحيحة أو الملف تالف.");
            return 4;
        }

        char cn[512] = {0};
        X509_NAME_get_text_by_NID(X509_get_subject_name(cert), NID_commonName, cn, sizeof(cn));
        copyOut(commonName, commonNameLen, cn);

        if (notAfterEpoch) {
            *notAfterEpoch = 0;
            const ASN1_TIME *notAfter = X509_get0_notAfter(cert);
            if (notAfter) {
                // Format with OpenSSL ("Dec 22 12:00:00 2027 GMT") and parse with Foundation.
                BIO *mem = BIO_new(BIO_s_mem());
                if (mem) {
                    if (ASN1_TIME_print(mem, notAfter) == 1) {
                        char *data = NULL;
                        const long len = BIO_get_mem_data(mem, &data);
                        if (data && len > 0) {
                            NSString *text = [[NSString alloc] initWithBytes:data length:(NSUInteger)len encoding:NSASCIIStringEncoding];
                            NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
                            formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
                            formatter.timeZone = [NSTimeZone timeZoneWithAbbreviation:@"GMT"];
                            formatter.dateFormat = @"MMM d HH:mm:ss yyyy Z";
                            NSDate *date = text ? [formatter dateFromString:text] : nil;
                            if (date) {
                                *notAfterEpoch = (long long)[date timeIntervalSince1970];
                            }
                        }
                    }
                    BIO_free(mem);
                }
            }
        }

        if (ca) sk_X509_pop_free(ca, X509_free);
        EVP_PKEY_free(pkey);
        X509_free(cert);
        setMessage(message, messageLen, "OK");
        return 0;
    }
}
