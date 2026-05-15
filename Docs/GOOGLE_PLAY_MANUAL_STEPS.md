# Google Play — manual steps (outside the repos)

Tasks you do in **consoles**, on **devices**, or on your **PC** — not by editing IN-Backend or Flutter source alone.

**App package ID:** `com.inhangouts.app`  
**Display name:** IN

Steps **1–3** below are marked done if you already completed package ID, Firebase Android app, and upload keystore — use them as a verification list.

---

## A. Already done (verify once)

| Item                   | Where                                  | Check                                                |
| ---------------------- | -------------------------------------- | ---------------------------------------------------- |
| Package ID             | `app/android/app/build.gradle`         | `applicationId` / `namespace` = `com.inhangouts.app` |
| Upload keystore        | `app/android/app/upload-keystore.jks`  | File backed up; passwords stored safely              |
| `key.properties`       | `app/android/key.properties`           | Local only; not in git                               |
| Firebase Android app   | Firebase Console                       | App registered for `com.inhangouts.app`              |
| `google-services.json` | `app/android/app/google-services.json` | Matches package ID                                   |

---

## B. Firebase & Google Sign-In (Console)

Do in [Firebase Console](https://console.firebase.google.com/) and [Google Cloud Console](https://console.cloud.google.com/) (same project):

- [ ] **SHA-1** and **SHA-256** of the **upload** keystore added to the Firebase Android app
  - Get fingerprints (PowerShell, adjust JDK path if needed):
    ```powershell
    & "C:\Program Files\Java\jdk-17\bin\keytool.exe" -list -v -keystore "C:\Users\fares\INN-1\app\android\app\upload-keystore.jks" -alias upload
    ```
  - After adding SHA, download a fresh `google-services.json` if Firebase prompts you.
- [ ] **Google Sign-In** enabled; OAuth client IDs correct for Android (and Web client ID in app `.env` as `INN_GOOGLE_WEB_CLIENT_ID` if you use web flow).
- [ ] **Authentication** providers enabled (Email, Google, etc.) that the app uses.
- [ ] **Storage rules** (if using Firebase Storage for images) are production-ready, not wide open.

---

## C. Production API URL (coordinate with backend, then build)

- [ ] Backend team completes `docs/GOOGLE_PLAY_BACKEND_REPO.md` and gives you **`https://api.YOUR-DOMAIN.com`**.
- [ ] Open that URL’s `/health` in a phone browser on mobile data (not only Wi‑Fi) to confirm it’s public.
- [ ] Build the Play bundle on your PC:

  ```powershell
  cd C:\Users\fares\INN-1\app
  .\scripts\build_play_release.ps1 -ApiUrl "https://api.YOUR-DOMAIN.com"
  ```

- [ ] Artifact path: `app\build\app\outputs\bundle\release\app-release.aab`

**Local dev only:** keep `app/.env` with `INN_API_URL=http://localhost:3000` — do not upload an AAB built without `--dart-define` for production.

---

## D. Release QA on a physical device (manual testing)

- [ ] Install a **release** build (APK is easier than AAB for sideload):

  ```powershell
  cd C:\Users\fares\INN-1\app
  flutter build apk --release --dart-define=INN_API_URL=https://api.YOUR-DOMAIN.com
  ```

  Copy `build\app\outputs\flutter-apk\app-release.apk` to the phone (or `adb install`).

- [ ] Test matrix (note pass/fail):
  - Email sign-up / login, logout
  - Google Sign-In
  - User: onboarding, home, plans, profile, uploads
  - Vendor: onboarding, profile, schedule, QR scan, revenue (if enabled)
  - Bookings + Paymob (success / fail / cancel)
  - Language / theme settings
  - Errors when API is unreachable

---

## E. Google Play Console (web UI)

[Google Play Console](https://play.google.com/console)

### Create app & signing

- [ ] Create app (if new).
- [ ] Accept **Play App Signing** on first upload (Google holds app signing key; you keep **upload** keystore).
- [ ] Upload **`app-release.aab`** to **Internal testing** first (not straight to production).

### Store listing (prepare assets offline, upload in Console)

- [ ] App name, short description (≤80 chars), full description (≤4000 chars).
- [ ] App icon **512×512** PNG.
- [ ] Feature graphic **1024×500**.
- [ ] Phone screenshots (real flows).
- [ ] **Privacy policy** URL (public HTTPS, not PDF-only).
- [ ] Support email; optional website.

### Policy & compliance forms

- [ ] **Data safety** (aligned with privacy policy: auth, profile, photos, bookings, payments).
- [ ] **Content rating** questionnaire.
- [ ] **Target audience** / children’s policy if applicable.
- [ ] **Ads** declaration.
- [ ] **App access**: demo login or instructions if reviewers need an account.
- [ ] **Account / data deletion** path (in-app or documented request flow).

### Release tracks

- [ ] **Internal testing** → install via Play, smoke-test production API.
- [ ] **Closed testing** (optional but recommended).
- [ ] **New personal developer accounts** (created after Nov 2023): **12 opted-in testers for 14 continuous days** on closed testing before production access.
- [ ] **Production** release → submit for review → monitor Console messages → staged rollout if offered.

### Target API

- [ ] Confirm your Flutter `targetSdk` meets Play’s current requirement (new apps/updates typically need recent API levels, e.g. Android 15 / API 35 — verify in [Play target API requirements](https://developer.android.com/google/play/requirements/target-sdk) at submit time).

---

## F. Secrets & backups (manual discipline)

- [ ] Backup **`upload-keystore.jks`** + keystore password + key alias `upload` (encrypted storage, 2 copies minimum).
- [ ] Never commit `key.properties`, `.jks`, or production Paymob keys to git.
- [ ] Play Console: save any **upload key certificate** / enrollment prompts Google shows after first upload.

---

## G. Optional: version bump before each upload

In `app/pubspec.yaml`, bump e.g. `1.0.0+1` → `1.0.1+2` (`+N` = Android `versionCode`). Each Play upload needs a **higher** `versionCode` than the last.

---

## Suggested timeline

| Phase | Who     | What                                             |
| ----- | ------- | ------------------------------------------------ |
| 1     | Backend | Deploy HTTPS API (`GOOGLE_PLAY_BACKEND_REPO.md`) |
| 2     | You     | Firebase SHA + production AAB build              |
| 3     | You     | Device QA on release APK/AAB                     |
| 4     | You     | Play Console internal test + compliance          |
| 5     | You     | Closed → production                              |

---

## Quick reference paths (this machine)

| File              | Path                                                                        |
| ----------------- | --------------------------------------------------------------------------- |
| Upload keystore   | `C:\Users\fares\INN-1\app\android\app\upload-keystore.jks`                  |
| Release AAB       | `C:\Users\fares\INN-1\app\build\app\outputs\bundle\release\app-release.aab` |
| Play build script | `C:\Users\fares\INN-1\app\scripts\build_play_release.ps1`                   |
