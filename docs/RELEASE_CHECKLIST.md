# Google Play Release Checklist — JUGAAD: Make It Work

Official requirements verified against Google Play target API policy (Android 16 / API 36 mandatory for new apps after Aug 31, 2026) and Godot 4.7.2 Android export specifications.

---

## 1. Technical & Binary Compliance
- [x] **Target SDK:** `target_sdk = 36` (Android 16) configured in `export_presets.cfg` and `android/build/config.gradle`.
- [x] **Compile SDK:** `compileSdk = 36` matching Android SDK Platform 36.
- [x] **Min SDK:** `min_sdk = 24` (Android 7.0) for broad compatibility on affordable Android phones.
- [x] **64-bit Support:** `arm64-v8a` + `armeabi-v7a` enabled on `preset.1` (`Android AAB`); `preset.0` (`Android APK`) additionally enables `x86_64=true` for emulator testing.
- [x] **App Bundle Format:** Release `.aab` exported via Godot Gradle build (`use_gradle_build = true`, `export_format = 1`).
- [x] **Installable Test APK:** Standalone `.apk` exported and verified.
- [x] **Landscape Orientation:** `window/handheld/orientation = 0` (`LANDSCAPE`) + safe-area notch insets (`MobilePlatform.update_safe_area()`).
- [x] **Network Security & Permissions:** `INTERNET` permission enabled cleanly for optional online modes; no intrusive permissions requested.

---

## 2. Signing & Credentials (Publisher Action Required Before Play Upload)
> **Important Security Notice:** Do NOT commit `.keystore`/`.jks` files or keystore passwords into Git! No production Play signing credentials are invented or stored in this repository.

1. Generate your official **Play App Signing upload keystore**:
   ```bash
   keytool -genkeypair -v -keystore jugaad-upload.jks -alias jugaad_upload -keyalg RSA -keysize 2048 -validity 10000
   ```
2. Configure `.godot/export_credentials.cfg` locally (gitignored) or CI secrets with your upload keystore path, alias, and passwords.
3. Re-run `godot --headless --path godot --export-release "Android AAB" build/android/jugaad-release.aab`.
4. Enroll in **Play App Signing** in Google Play Console and upload the signed `.aab` to an **Internal Testing** track first.

---

## 3. Store Listing, Privacy & Moderation Readiness
- [x] App Icon (`512x512` PNG): `godot/assets/branding/app_icon.png` + adaptive foreground/background layers (`432x432`).
- [x] Feature Graphic (`1024x500` PNG): `store/feature_graphic.png`.
- [x] Store Screenshots (`1920x1080` captured from live game): `store/screenshots/*.png`.
- [x] Store Copy Draft: `docs/STORE_LISTING.md`.
- [x] Privacy Policy Draft & Host URL Plan: `docs/PRIVACY_POLICY.md` (host publicly over HTTPS and link in Play Console + Settings).
- [x] UGC Moderation & Reporting: Active server-side text sanitization, blueprint structural validation, and 2-report auto-quarantine (`POST /api/v1/workshop/:id/report`), plus in-app **Strict Offline Mode**.
- [ ] Complete Google Play **Data Safety** form & **IARC Content Rating** questionnaire in Play Console.
- [ ] Run Pre-Launch Report on physical/Firebase Test Lab low-end devices (`2 GB RAM` class) after uploading `.aab` to Internal Testing.
