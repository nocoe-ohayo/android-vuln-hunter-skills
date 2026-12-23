# MASVS / CWE map

45 skills, mapped to OWASP MASVS v2 (2.1.0) control groups
and CWE numbers. so a report can cite the standard name
instead of only my skill name.

honest note: MASVS controls are broad, one skill often
touches two groups. CWE is even messier, some findings
have no exact CWE. rows marked `approximate` are my best
fit, not an official mapping. don't quote those as exact.

| skill | MASVS v2 | CWE |
|---|---|---|
| [android-audit](../skills/android-audit/SKILL.md) | all groups (orchestrator) | — |
| [exported-components](../skills/exported-components/SKILL.md) | MASVS-PLATFORM-1 | CWE-926 improper export of Android components, CWE-925 improper verification of intent by broadcast receiver |
| [content-provider](../skills/content-provider/SKILL.md) | MASVS-PLATFORM-1 | CWE-89 SQL injection, CWE-22 path traversal (openFile), CWE-862 missing authorization (approximate) |
| [pending-intent](../skills/pending-intent/SKILL.md) | MASVS-PLATFORM-1 | CWE-441 unintended proxy / confused deputy (approximate), CWE-927 improper use of implicit intent (approximate) |
| [ipc-binder](../skills/ipc-binder/SKILL.md) | MASVS-PLATFORM-1 | CWE-862 missing authorization, CWE-863 incorrect authorization (approximate) |
| [fileprovider](../skills/fileprovider/SKILL.md) | MASVS-PLATFORM-1, MASVS-STORAGE-2 | CWE-200 exposure of sensitive information, CWE-552 files accessible to external parties (approximate) |
| [deep-link](../skills/deep-link/SKILL.md) | MASVS-PLATFORM-1 | CWE-939 improper authorization in custom URL scheme handler, CWE-601 open redirect (approximate) |
| [webview-bridge](../skills/webview-bridge/SKILL.md) | MASVS-PLATFORM-2 | CWE-749 exposed dangerous method or function, CWE-79 XSS (approximate) |
| [tapjacking-overlay](../skills/tapjacking-overlay/SKILL.md) | MASVS-PLATFORM-3 | CWE-1021 improper restriction of rendered UI layers (tapjacking) |
| [cleartext-traffic](../skills/cleartext-traffic/SKILL.md) | MASVS-NETWORK-1 | CWE-319 cleartext transmission of sensitive information |
| [cert-validation](../skills/cert-validation/SKILL.md) | MASVS-NETWORK-1, MASVS-NETWORK-2 | CWE-295 improper certificate validation, CWE-297 improper validation of certificate with host mismatch |
| [plaintext-storage](../skills/plaintext-storage/SKILL.md) | MASVS-STORAGE-1, MASVS-STORAGE-2 | CWE-312 cleartext storage, CWE-311 missing encryption of sensitive data |
| [hardcoded-secrets](../skills/hardcoded-secrets/SKILL.md) | MASVS-CRYPTO-2, MASVS-STORAGE-1 | CWE-798 hardcoded credentials, CWE-321 hardcoded cryptographic key |
| [crypto-misuse](../skills/crypto-misuse/SKILL.md) | MASVS-CRYPTO-1, MASVS-CRYPTO-2 | CWE-327 broken or risky cryptographic algorithm, CWE-326 inadequate encryption strength, CWE-338 weak PRNG |
| [auth-session](../skills/auth-session/SKILL.md) | MASVS-AUTH-1, MASVS-AUTH-3 | CWE-613 insufficient session expiration, CWE-384 session fixation (approximate) |
| [biometric-auth](../skills/biometric-auth/SKILL.md) | MASVS-AUTH-2 | CWE-287 improper authentication (approximate), CWE-862 missing authorization (approximate) |
| [intent-redirection](../skills/intent-redirection/SKILL.md) | MASVS-PLATFORM-1 | CWE-441 unintended proxy / confused deputy (approximate), CWE-926 improper export of Android components (approximate) |
| [foreground-service](../skills/foreground-service/SKILL.md) | MASVS-PLATFORM-1, MASVS-PRIVACY-1 (approximate) | CWE-862 missing authorization (approximate), CWE-359 exposure of personal information (approximate) |
| [clipboard-data](../skills/clipboard-data/SKILL.md) | MASVS-STORAGE-2, MASVS-PRIVACY-1 (approximate) | CWE-200 exposure of sensitive information, CWE-359 exposure of personal information (approximate) |
| [zip-slip](../skills/zip-slip/SKILL.md) | MASVS-CODE-4 | CWE-22 path traversal, CWE-73 external control of file name (approximate) |
| [dynamic-code-loading](../skills/dynamic-code-loading/SKILL.md) | MASVS-CODE-4 (approximate), MASVS-RESILIENCE (approximate) | CWE-494 download of code without integrity check, CWE-829 inclusion of functionality from untrusted control sphere |
| [native-so](../skills/native-so/SKILL.md) | MASVS-CODE-4 (approximate) | CWE-119 improper restriction of operations within memory buffer, CWE-120 buffer copy without size check (approximate) |
| [privacy-permissions](../skills/privacy-permissions/SKILL.md) | MASVS-PRIVACY-1..4 | CWE-359 exposure of personal information, CWE-200 exposure of sensitive information (approximate) |

| [backup-rules](../skills/backup-rules/SKILL.md) | MASVS-STORAGE-1, MASVS-STORAGE-2 | CWE-200 exposure of sensitive information, CWE-359 exposure of personal information (approximate) |
| [accessibility-service](../skills/accessibility-service/SKILL.md) | MASVS-PLATFORM-3, MASVS-PRIVACY-1 (approximate) | CWE-359 exposure of personal information, CWE-862 missing authorization (approximate) |

| [notification-listener](../skills/notification-listener/SKILL.md) | MASVS-PRIVACY-1, MASVS-PLATFORM-3 (approximate) | CWE-359 exposure of personal information, CWE-200 exposure of sensitive information (approximate) |
| [task-hijacking](../skills/task-hijacking/SKILL.md) | MASVS-PLATFORM-1 (approximate) | CWE-927 use of implicit intent for sensitive communication, CWE-451 user interface misrepresentation (approximate) |

| [flag-secure](../skills/flag-secure/SKILL.md) | MASVS-PLATFORM-3, MASVS-PRIVACY-1 (approximate) | CWE-359 exposure of personal information, CWE-200 exposure of sensitive information (approximate) |
| [play-integrity](../skills/play-integrity/SKILL.md) | MASVS-RESILIENCE-1, MASVS-RESILIENCE-2 (approximate) | CWE-862 missing authorization, CWE-294 authentication bypass by capture-replay (approximate) |
| [broadcast-spoofing](../skills/broadcast-spoofing/SKILL.md) | MASVS-PLATFORM-1 | CWE-925 improper verification of intent by broadcast receiver, CWE-200 exposure of sensitive information (approximate) |
| [insecure-logging](../skills/insecure-logging/SKILL.md) | MASVS-STORAGE-2, MASVS-PRIVACY-1 (approximate) | CWE-532 insertion of sensitive information into log file, CWE-359 exposure of personal information (approximate) |
| [vpn-service](../skills/vpn-service/SKILL.md) | MASVS-PRIVACY-1, MASVS-NETWORK-1 (approximate) | CWE-359 exposure of personal information, CWE-319 cleartext transmission of sensitive information (approximate) |
| [autofill-service](../skills/autofill-service/SKILL.md) | MASVS-AUTH-1, MASVS-PLATFORM-3 (approximate) | CWE-359 exposure of personal information, CWE-862 missing authorization (approximate) |
| [local-server](../skills/local-server/SKILL.md) | MASVS-PLATFORM-1, MASVS-NETWORK-1 (approximate) | CWE-306 missing authentication for critical function, CWE-668 exposure of resource to wrong sphere (approximate) |
| [ime-keyboard](../skills/ime-keyboard/SKILL.md) | MASVS-PRIVACY-1, MASVS-PLATFORM-3 (approximate) | CWE-359 exposure of personal information, CWE-200 exposure of sensitive information (approximate) |
| [media-projection](../skills/media-projection/SKILL.md) | MASVS-PRIVACY-1, MASVS-PLATFORM-3 (approximate) | CWE-359 exposure of personal information, CWE-862 missing authorization (approximate) |
| [account-manager](../skills/account-manager/SKILL.md) | MASVS-AUTH-1, MASVS-PLATFORM-1 (approximate) | CWE-862 missing authorization, CWE-359 exposure of personal information (approximate) |
| [device-admin](../skills/device-admin/SKILL.md) | MASVS-PLATFORM-1, MASVS-PRIVACY-1 (approximate) | CWE-862 missing authorization, CWE-451 user interface misrepresentation (approximate) |
| [keystore](../skills/keystore/SKILL.md) | MASVS-CRYPTO-2, MASVS-AUTH-2 (approximate) | CWE-862 missing authorization (approximate), CWE-311 missing encryption of sensitive data (approximate) |
| [sms-otp](../skills/sms-otp/SKILL.md) | MASVS-PRIVACY-1, MASVS-AUTH-1 (approximate) | CWE-359 exposure of personal information, CWE-200 exposure of sensitive information (approximate) |
| [package-installer](../skills/package-installer/SKILL.md) | MASVS-CODE-4, MASVS-PLATFORM-1 (approximate) | CWE-494 download of code without integrity check, CWE-862 missing authorization (approximate) |
| [nfc-hce](../skills/nfc-hce/SKILL.md) | MASVS-PLATFORM-1, MASVS-AUTH-2 (approximate) | CWE-294 authentication bypass by capture-replay, CWE-862 missing authorization (approximate) |
| [bluetooth-ble](../skills/bluetooth-ble/SKILL.md) | MASVS-NETWORK-1, MASVS-PLATFORM-1 (approximate) | CWE-862 missing authorization, CWE-294 authentication bypass by capture-replay (approximate) |
| [play-billing](../skills/play-billing/SKILL.md) | MASVS-AUTH-3, MASVS-PLATFORM-1 (approximate) | CWE-862 missing authorization, CWE-294 authentication bypass by capture-replay (approximate) |
| [nearby-connections](../skills/nearby-connections/SKILL.md) | MASVS-NETWORK-1, MASVS-PLATFORM-1 (approximate) | CWE-862 missing authorization, CWE-22 path traversal (approximate) |

MASVS groups, for reference: STORAGE, CRYPTO, AUTH,
NETWORK, PLATFORM, CODE, RESILIENCE, PRIVACY.
RESILIENCE (anti-tamper / anti-debug) has no dedicated
skill here on purpose. that is hardening, not the
findings i usually chase. dynamic-code-loading and
native-so only touch it sideways.
