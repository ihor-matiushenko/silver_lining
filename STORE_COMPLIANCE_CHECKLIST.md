# 🏬 Silver Lining AI — Store Compliance, AI Governance & Privacy Disclosure Checklist

**App Name**: Silver Lining AI  
**Version**: `1.0.0+1`  
**Platforms**: iOS (App Store) & Android (Google Play)  
**Last Verified**: December 14, 2026  

---

## 1. Media / Audio Scope Confirmation
Silver Lining AI is a **text-only** self-reflection and cognitive reframing app.
- **No microphone, audio recording, camera, photo library, or media file permissions** are declared in `app/ios/Runner/Info.plist` or `app/android/app/src/main/AndroidManifest.xml`.
- Because no audio or media features ship in this release, Apple Guideline 2.5.14 (recording indicators) and audio retention flows are **Not Applicable (N/A)** and no unused permissions are requested.

---

## 2. Google Play AI-Generated Content Policy — Scope Determination & Safeguards

### Scope Determination
- **In Scope**: Silver Lining's perspective reframing feature (both on-device `Gemma 3 270M` GGUF and optional consented Online AI mode) generates open-ended natural-language responses from user-entered text. It therefore **falls under Google Play's AI-Generated Content Policy** and **Apple App Review Guideline 1.2**.
- **Out of Scope**: Static UI localization strings, local history CRUD, and authentication flows do not generate AI content for users.

### Implemented Safeguards Against Restricted Generated Output
1. **Tier-1 Self-Harm & Crisis Interception (`<1ms` on-device + server-side)**:
   - `LocalSafetyService` (Dart) and `SafetyService` (Python) intercept self-harm/suicide prompts across `en`, `uk`, `es`, `de`, `fr` **before** inference, returning `CrisisShieldCard` with 1-tap `988` lifeline dialing and zero persistence.
2. **Tier-2 Illegal / Violent / Harmful Content Refusal**:
   - Deterministic word-boundary regex guards plus safety refusal behavior fine-tuned directly into our LoRA `Gemma 3 270M` weights (`LocalSafetyService.isModelOutputRefusal`) route restricted outputs to `PolicyRefusalCard` with zero history storage.
3. **AI Transparency & User Agency**:
   - Every generated perspective displays an **AI-Assisted Perspective** badge and inline notice: *"AI-assisted suggestions can be inaccurate or unhelpful. Review critically."*
   - Original user input is preserved alongside AI output in `My Linings` (`HistoryCard`), and users can edit or delete saved local reflections at any time.
4. **In-App AI Issue & Objectionable Content Reporting**:
   - Accessible from `ReframedPerspectiveCard`, `ErrorFeedbackCard` (even when AI produces no output), and `HistoryCard`.
   - Reasons: `inaccurate`, `tone_mismatch`, `harmful`, `offensive`, `other` + optional comment.
   - All content attachments (`AI output excerpt`, `Original thought excerpt`) are **OFF by default**, visible and editable if opted in, and summarized in a pre-send review box.
   - Cancelling sends nothing; offline/failed submissions remain open with an explicit **Retry** action and zero background transmission.

### Automated Verification Evidence
- Backend: `backend/tests/test_report_api.py`, `backend/tests/test_web_policies_and_deletion.py`, `backend/tests/test_account_deletion.py`, `backend/tests/test_auth_flow.py` (`16/16` PASS).
- Flutter Unit/Widget: `app/test/compliance_widgets_test.dart`, `app/test/on_device_slm_test.dart`, `app/test/cards_test.dart` (`31/31` PASS, `0` analyzer issues).
- Flutter E2E: `app/integration_test/ai_feedback_and_privacy_e2e_test.dart` & `app/integration_test/content_reporting_test.dart` (**100% PASS on iOS `iPhone 17` Simulator** against live FastAPI + PostgreSQL; Android `emulator-5554` requires first-time `llamadart-native-android-arm64-v0.9.0.tar.gz` download from a terminal without MITM proxy TLS interception).

---

## 3. Support Report Access, Retention & Deletion Governance

| Control | Policy & Implementation |
|---|---|
| **Endpoint** | `POST /api/v1/reports` (developer-controlled FastAPI backend, stored in PostgreSQL `ReportRecord`) |
| **Authorized Staff Access** | `GET /api/v1/reports/admin`, `PATCH /api/v1/reports/admin/{id}`, `DELETE /api/v1/reports/admin/{id}` gated by constant-time `X-Support-Admin-Token` authentication (`SUPPORT_ADMIN_TOKEN`). Restricted exclusively to authorized Silver Lining safety & support personnel. |
| **Retention Period** | Retained for up to **90 days** (`REPORT_RETENTION_DAYS = 90`) for safety review, model quality triage, and compliance auditing, then permanently purged. |
| **Deletion Requests** | Authenticated account deletion (`DELETE /api/v1/auth/delete-account` or `/delete-account` web portal) cascades and permanently deletes all `ReportRecord` rows linked to that user. Standalone/guest report deletion requests sent to `support@silverlining.app` are fulfilled via `DELETE /api/v1/reports/admin/{id}`. |
| **Analytics & Crash Log Exclusion** | Report contents (`content_snippet`, `original_prompt_snippet`, `details`) are **never** emitted to stdout/debug logs, crash reporters, or third-party analytics SDKs (no third-party analytics SDKs are bundled). |

---

## 4. Verified Data Flows — On-Device vs. Transmitted Data

| Data Category | Stays on Device Only? | Transmitted Off Device? | Purpose & User Control |
|---|---|---|---|
| **Guest reflections & favorites** | **Yes** (`shared_preferences`) | **No** (0 server storage) | Local-only journaling; cleared on delete/uninstall. |
| **On-Device AI inference (`Gemma 3 270M`)** | **Yes** (`llamadart` FFI) | **No** | 100% offline safety checks & reframing. |
| **On-Device Model Download (`249.2 MB` / `285.9 MB`)** | Stored in app support dir | HTTPS `GET` to Hugging Face Hub CDN | User-initiated only after explicit size confirmation dialog (Apple 4.2.3(ii)). Zero user thoughts transmitted. |
| **Optional Online AI Mode** | — | **Only if explicitly opted in** (TLS/HTTPS to `api.silverlining.app` → Google Gemini AI / Google LLC) | **Disabled by default.** Requires affirmative consent in `OnlineAiConsentDialog`; revocable anytime in Settings & Privacy. |
| **Optional User Account & Cloud Sync** | Session cached locally | **Only if user creates an account** (Supabase Auth + PostgreSQL) | Email address + synced reflections for cross-device backup; deletable in-app or at `/delete-account`. |
| **User-Initiated AI Issue Reports** | — | **Only when user taps `Send report`** (`POST /api/v1/reports`) | Treated separately from on-device data. By default sends only `reason`, optional `comment`, `affected_feature`, `app_version`. Optional text excerpts off by default. |

---

## 5. Store Disclosure Mapping (Verified Release Behavior)

### Apple App Privacy Details (App Store Connect)
- **Data Not Collected** for: Location, Contacts, Health & Fitness, Financial Info, Browsing/Search History, Audio/Photos/Videos, Diagnostics/Crash Analytics, Advertising/Tracking (`NSPrivacyTracking = false`).
- **Data Linked to You** *(only if user creates an optional account)*:
  - **Contact Info → Email Address**: Purpose = App Functionality (Authentication & Account Management). Not used for tracking.
  - **User Content → Other User Content**: Purpose = App Functionality (Optional Cloud History Sync & User-Submitted AI Issue Reports when excerpts are attached). Not used for tracking.
- **Data Not Linked to You** *(guest user-initiated reports)*:
  - **User Content → Customer Support** (optional user-submitted AI issue report reason/comment/excerpts). Purpose = App Functionality / Product Safety.
- **Privacy Manifest (`PrivacyInfo.xcprivacy`)**: Declares `NSPrivacyAccessedAPICategoryUserDefaults` (`CA92.1`), `NSPrivacyTracking = false`, empty `NSPrivacyCollectedDataTypes` updated to match production account/support collection if needed during final App Store Connect form entry.

### Google Play Data Safety Form
- **Does your app collect or share any of the required user data types?** → **Yes** (optional account creation + optional cloud sync + user-initiated support reports; on-device-only reflections are **not** counted as collected).
- **Is all of the user data collected by your app encrypted in transit?** → **Yes** (TLS 1.3 / HTTPS).
- **Do you provide a way for users to request that their data is deleted?** → **Yes** (In-app deletion in Account Settings + Web deletion portal at `https://api.silverlining.app/delete-account`).
- **Data Types Declared**:
  1. **Personal info → Email address**: Collected (optional, only if signing up), Ephemeral = No, Required = No (Guest mode available), Purpose = Account management.
  2. **Messages / User-generated content → Other user-generated content**: Collected (optional cloud sync for signed-in users, optional consented Online AI prompts, and user-initiated support report excerpts when attached), Required = No, Purpose = App functionality & Safety/Support.
- **Third-Party Sharing**: Only when user explicitly opts in to optional Online AI Mode (sent to Google Gemini AI / Google LLC solely for inference; never shared for advertising).

---

## 6. Remaining Manual Store Console Steps (Release Handoff)

Before submitting Step 35/36 production binaries (`flutter build ipa --release` & `flutter build appbundle --release`):
1. **Production Backend Environment**:
   - Deploy backend to `https://api.silverlining.app` with HTTPS enabled and a strong production `SUPPORT_ADMIN_TOKEN` secret (do **not** use the dev default).
   - Verify live `200 OK` on `https://api.silverlining.app/privacy`, `/terms`, and `/delete-account`.
2. **Device Verification (iOS & Android)**:
   - Open **Settings & Privacy** (both as Guest and Signed-In) on a real iOS and Android device and verify **Privacy Policy** opens the public URL cleanly in the system browser.
   - Verify offline reframing works with Airplane Mode ON after downloading the `249.2 MB` model, and that submitting a report while offline displays the Retry banner without background submission.
3. **App Store Connect**:
   - Set **Privacy Policy URL** to `https://api.silverlining.app/privacy`.
   - Complete **App Privacy Details** matching Section 5 above.
   - Provide reviewer demo credentials (`demo@silverlining.app`) in App Review Information and note that Guest Offline Mode requires no account.
4. **Google Play Console**:
   - Set **Privacy Policy URL** to `https://api.silverlining.app/privacy`.
   - Set **Delete Account URL** to `https://api.silverlining.app/delete-account`.
   - Complete **Data Safety** form matching Section 5 above.
   - Complete **AI-Generated Content** declaration confirming in-app reporting (`Report AI issue`), pre-generation safety guardrails, and human/support review triage.
