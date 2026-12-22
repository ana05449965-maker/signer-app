//
//  SignerBridge.h
//  C interface between Swift and the zsign C++ engine.
//

#ifndef SignerBridge_h
#define SignerBridge_h

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Re-signs an IPA with a certificate (.p12) and a provisioning profile.
///
/// - Parameters:
///   - ipaPath: path to the input .ipa
///   - p12Path: path to the certificate .p12 (contains cert + private key)
///   - password: password of the .p12
///   - profilePath: path to the .mobileprovision
///   - bundleIdOverride: new bundle id, or an empty string to keep the original
///   - outputPath: path of the signed .ipa to create
///   - tempDir: writable scratch directory
///   - message / messageLen: receives a human readable message (UTF-8)
///   - bundleId / version / displayName (+ lengths): receive metadata of the signed app
/// - Returns: 0 on success, non-zero on failure.
int snr_sign_ipa(const char *ipaPath,
                 const char *p12Path,
                 const char *password,
                 const char *profilePath,
                 const char *bundleIdOverride,
                 const char *outputPath,
                 const char *tempDir,
                 char *message, int messageLen,
                 char *bundleId, int bundleIdLen,
                 char *version, int versionLen,
                 char *displayName, int displayNameLen);

/// Reads the leaf certificate's common name and expiry (Unix epoch seconds) from a .p12.
///
/// - Returns: 0 on success (wrong password / corrupt file returns non-zero).
int snr_p12_info(const char *p12Path,
                 const char *password,
                 char *commonName, int commonNameLen,
                 long long *notAfterEpoch,
                 char *message, int messageLen);

#ifdef __cplusplus
}
#endif

#endif /* SignerBridge_h */
