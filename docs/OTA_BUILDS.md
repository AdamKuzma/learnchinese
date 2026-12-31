# Over-the-air iPhone builds (no TestFlight)

This repo can produce a device-signed IPA in GitHub Actions, upload it to **Firebase App Distribution**, and notify your iPhone so you can install a new build in a few minutes.

The loop is:

1. Ask for a code change from your phone (Cursor / GitHub).
2. The change is pushed to `main`, or you start **OTA iPhone build** from the GitHub mobile app.
3. A `macos-26` runner signs the app with your personal Apple Developer team.
4. Firebase emails / notifies you. After the in-app alerts are configured, open **Chinese** and tap **Update** when a new build is available. The first launch of an OTA build asks you to sign in to Firebase App Distribution once.

No Mac is required for that loop after the one-time setup below.

## Why development signing is the default

This app uses Family Controls (`com.apple.developer.family-controls`) in both the main target and the Device Activity Monitor extension.

Apple splits that capability in two:

| Capability | Who gets it | Profiles that can include it |
| --- | --- | --- |
| **Family Controls (Development)** | Available by default to Apple Developer Program teams | Development profiles only |
| **Family Controls (Distribution)** | Requires a separate Apple approval from the Account Holder | Development, Ad Hoc, and App Store profiles |

The first CI run on `main` created **ad-hoc** profiles. Xcode then failed with:

> Provisioning profile "LearnChinese AdHoc …" doesn't include the Family Controls (Development) capability.

That is the expected failure when the team has development Family Controls but has **not** been granted the distribution entitlement. Ad-hoc and App Store profiles will keep failing until Apple assigns Family Controls (Distribution) to both App IDs.

Until that approval exists, CI signs with:

- an **Apple Development** certificate
- **development** provisioning profiles for `adamkuzma.LearnChinese` and `adamkuzma.LearnChinese.DeviceActivityMonitorExtension`
- Xcode export method `development`

Firebase App Distribution can install those IPAs on registered devices. Development-signed apps on iOS 16+ also require **Developer Mode**.

Ad-hoc remains available. Set repository variable `OTA_SIGNING_MODE=adhoc` after Apple grants Family Controls (Distribution).

## Why this signing and distribution setup

**Signing: stored certificate + `sigh` with an App Store Connect API key.**

| Approach | Why it was or was not chosen |
| --- | --- |
| Certificate in GitHub Secrets + `sigh` | Chosen. CI imports one long-lived `.p12`, then regenerates profiles for the app **and** the Device Activity extension so every currently registered device is included. No extra certificates repo. |
| fastlane `match` | Strong for teams that share certs through a private git repo or S3 bucket. Extra moving parts for a single-developer personal team, including a `MATCH_PASSWORD` and a second repository. |
| Recreate certificates on every CI run | Avoided. Apple limits certificates per team, and a lost private key makes the certificate useless. |

**Distribution: Firebase App Distribution.**

Firebase is the preferred path because testers get an email / notification, a durable install page, and a home-screen web clip. Diawi is simpler but links expire and there is no first-class tester notification flow. Hosting an `itms-services` manifest on GitHub Releases or Pages works, but you would have to host HTTPS files, keep the manifest in sync, and send yourself the link after every build.

## Project facts used by CI

| Item | Value |
| --- | --- |
| Xcode project | `LearnChinese.xcodeproj` (Swift Package Manager: FirebaseCore and FirebaseAppDistribution-Beta on the app target only) |
| Scheme | `LearnChinese` |
| App bundle ID | `adamkuzma.LearnChinese` |
| Extension bundle ID | `adamkuzma.LearnChinese.DeviceActivityMonitorExtension` |
| Team ID | `LK8M3QQF58` |
| Display name | Chinese |
| Entitlements | Family Controls, App Group `group.adamkuzma.LearnChinese` |
| Default signing mode | `development` |

The workflow builds a Release archive, assigns a unique increasing `CFBundleVersion` (`CURRENT_PROJECT_VERSION`) to both the app and the Device Activity Monitor extension, and does not commit the new build number. Marketing version stays `1.0`. CI reads the latest Firebase App Distribution release and uses `max(latest + 1, GITHUB_RUN_NUMBER * 100 + attempt)`. After export it checks that the IPA's app and extension build numbers match.

CI also tries to enable **Family Controls** and **App Groups** on both App IDs through the App Store Connect API. If that API call fails, enable those capabilities in the developer portal.

## GitHub secrets

Add these in **GitHub → AdamKuzma/learnchinese → Settings → Secrets and variables → Actions**. Names must match exactly.

### Required for the default development builds

| Secret name | What to paste |
| --- | --- |
| `APP_STORE_CONNECT_API_KEY_ID` | App Store Connect API **Key ID** (about 10 characters). |
| `APP_STORE_CONNECT_ISSUER_ID` | App Store Connect **Issuer ID** (UUID). |
| `APP_STORE_CONNECT_API_KEY_BASE64` | Base64 of the downloaded `AuthKey_XXXXXXXXXX.p8` file. |
| `DEV_CERTIFICATE_BASE64` | Base64 of your **Apple Development** `.p12` export. |
| `DEV_P12_PASSWORD` | Password you set when exporting that development `.p12`. |
| `FIREBASE_APP_ID` | Firebase iOS App ID, like `1:1234567890:ios:abcdef123456`. |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Full JSON of a Google service-account key with the **Firebase App Distribution Admin** role. |
| `FIREBASE_TESTERS` | Comma-separated tester emails, for example `you@example.com`. |

`BUILD_CERTIFICATE_BASE64` and `P12_PASSWORD` can stay as the Apple Distribution certificate. They are unused until you switch to ad-hoc.

### Required later for ad-hoc

| Secret name | What to paste |
| --- | --- |
| `BUILD_CERTIFICATE_BASE64` | Base64 of your **Apple Distribution** `.p12` export. |
| `P12_PASSWORD` | Password you set when exporting that distribution `.p12`. |

### Optional

| Name | Where | What to paste |
| --- | --- | --- |
| `FIREBASE_GROUPS` | Secret | Comma-separated Firebase tester group aliases. Use this instead of, or in addition to, `FIREBASE_TESTERS`. At least one of the two must be set. |
| `APPLE_TEAM_ID` | Secret | Only if the team is not `LK8M3QQF58`. |
| `OPENAI_API_KEY` | Secret | Lets Daily Voice / flashcard details keep working in the CI-installed app. CI writes `LearnChinese/Secrets.plist` for that build only. The file stays gitignored. |
| `GOOGLE_SERVICE_INFO_PLIST_BASE64` | Secret | Base64 of the Firebase `GoogleService-Info.plist` for `adamkuzma.LearnChinese`. Needed for in-app new-build alerts. If this secret is missing, CI still builds and uploads the IPA; the app simply skips Firebase and does not show update alerts. |
| `OTA_SIGNING_MODE` | **Variable**, not a secret | `development` (default) or `adhoc`. |

`KEYCHAIN_PASSWORD` is **not** required. Fastlane `setup_ci` creates a temporary keychain on the runner.

## How to create or find each value

### 1. App Store Connect API key (Team Key)

Provisioning endpoints need a **Team** key, not an Individual key.

1. Open [App Store Connect → Users and Access → Integrations → App Store Connect API](https://appstoreconnect.apple.com/access/integrations/api).
2. If you already created a key, reuse it. The `.p8` can be downloaded only once; if you no longer have the file, create a new Team key.
3. Create a Team key with **Admin** or **App Manager** access.
4. Copy:
   - **Issuer ID** at the top of the Keys page → `APP_STORE_CONNECT_ISSUER_ID`
   - **Key ID** on the key row → `APP_STORE_CONNECT_API_KEY_ID`
5. Download `AuthKey_<KEY_ID>.p8`.
6. Base64-encode it:

```bash
base64 -i AuthKey_XXXXXXXXXX.p8 | tr -d '\n'
```

Paste the single-line output into `APP_STORE_CONNECT_API_KEY_BASE64`.

### 2. Apple Development certificate (`.p12`) — required now

CI needs the **Apple Development** certificate **and** its private key. An Apple Distribution `.p12` cannot sign development profiles.

1. On a Mac, open **Keychain Access**.
2. Find **Apple Development: …** under login → My Certificates. Expand it and confirm a private key is nested under it.
3. If you do not have one yet: Xcode → Settings → Accounts → Manage Certificates → **+** → Apple Development.
4. Right-click the certificate → Export. Choose `.p12` and set a password.
5. Encode it:

```bash
base64 -i AppleDevelopment.p12 | tr -d '\n'
```

6. Save:
   - Base64 output → `DEV_CERTIFICATE_BASE64`
   - Export password → `DEV_P12_PASSWORD`

Keep the `.p12` and password somewhere safe. Do not commit them. Development certificates expire after about a year; export a new one when CI starts failing on certificate expiry.

### 3. Apple Distribution certificate (`.p12`) — only for later ad-hoc

Keep this if you already created it. Switch to it only after Family Controls (Distribution) is approved.

1. Keychain Access → **Apple Distribution: …** with its private key.
2. Export as `.p12`.
3. Base64 → `BUILD_CERTIFICATE_BASE64`
4. Password → `P12_PASSWORD`

### 4. Register your iPhone and confirm App IDs

Your iPhone UDID must be in the Apple Developer devices list. If you have already run this app from Xcode onto the phone, it is probably registered.

1. [developer.apple.com/account/resources/devices/list](https://developer.apple.com/account/resources/devices/list)
2. Confirm both App IDs exist:
   - `adamkuzma.LearnChinese`
   - `adamkuzma.LearnChinese.DeviceActivityMonitorExtension`
3. On **each** App ID, enable:
   - **Family Controls** (the development capability; no Apple approval needed)
   - **App Groups**, and assign `group.adamkuzma.LearnChinese`

CI tries to enable Family Controls and App Groups through the API. Assigning the specific app group can still require the portal if the API only turns the capability on.

Each CI run calls `sigh` with `force: true`, which rebuilds the profiles and attaches **every device currently registered** on the team.

### 5. Firebase project, app ID, and service account

App Distribution uploads only need the iOS app registered. In-app new-build alerts also need `GoogleService-Info.plist` in the OTA build.

1. Open the [Firebase console](https://console.firebase.google.com/) and create a project (or reuse one). The current project is `learnchinese-6734f`.
2. Add an **iOS** app with bundle ID `adamkuzma.LearnChinese`.
3. Open **Project settings → General** and copy **App ID** → `FIREBASE_APP_ID`.
4. Download **GoogleService-Info.plist** for that iOS app. Base64-encode it:

```bash
base64 -i GoogleService-Info.plist | tr -d '\n'
```

Paste the single-line output into GitHub secret `GOOGLE_SERVICE_INFO_PLIST_BASE64`. Do not commit the plist; CI writes it into the app target for that build only.
5. Open **App Distribution** and click **Get started**.
6. Add yourself under **Testers & Groups**. Put the same email in `FIREBASE_TESTERS`.
7. In [Google Cloud IAM](https://console.cloud.google.com/iam-admin/serviceaccounts), create a service account.
8. Grant **Firebase App Distribution Admin**.
9. Create a JSON key and paste the **entire JSON file** into `FIREBASE_SERVICE_ACCOUNT_JSON`.
10. Enable the **Firebase App Distribution Tester API** (Google Cloud also lists it as **Firebase App Testers API**) for project `learnchinese-6734f`: [firebaseapptesters.googleapis.com](https://console.cloud.google.com/apis/library/firebaseapptesters.googleapis.com?project=learnchinese-6734f). In-app `checkForUpdate` calls fail until this API is on. If the API key used by the iOS app has API restrictions, allow this API there too.

OTA builds set the `OTA_BUILD` Swift compilation flag. Local Xcode builds and a future App Store build do not set that flag, so they never show the tester sign-in prompt. Local builds also work without `GoogleService-Info.plist`.

### 6. Tester email

`FIREBASE_TESTERS` should be the email you will open on the iPhone. After the first successful workflow, Firebase sends an invitation if that address has not accepted one yet.

## One-time iPhone steps

Do these on the iPhone that should receive builds:

1. **Enable Developer Mode** (required for development-signed apps on iOS 16 and later):
   - Settings → Privacy & Security → Developer Mode → On
   - Restart, unlock, tap **Turn On**
2. After the first successful **OTA iPhone build** run, open the Firebase invitation email **in Safari**.
3. Sign in with a Google account and accept the invite.
4. Tap **Register device**, download the Firebase profile, then install it in Settings. This adds the App Distribution web clip and shares the device UDID with the Firebase project.
5. If Firebase emails a new UDID, add that UDID in the Apple Developer devices list, then re-run the workflow so `sigh` can put the device on the development profiles.
6. When a build is ready, open the notification or the App Distribution web clip and tap **Download**.
7. If iOS asks you to trust the developer: Settings → General → VPN & Device Management.
8. After `GOOGLE_SERVICE_INFO_PLIST_BASE64` is set and the Tester API is enabled, open **Chinese**. The first OTA launch asks you to turn on new-build alerts and sign in to Firebase App Distribution once. Later launches show **New version available** with **Update** and **Later**.

Until those two setup steps are done, keep installing from the Firebase notification or web clip. You do not need TestFlight.

## Start a build from your phone

**Automatic:** merge or push to `main`. The workflow runs on that push with `OTA_SIGNING_MODE` defaulting to `development`.

**On demand:**

1. Open the GitHub app.
2. Open `AdamKuzma/learnchinese` → Actions → **OTA iPhone build**.
3. Tap **Run workflow**, optionally add release notes, leave signing mode as `development`, and start it.

You can also open [the workflow page](https://github.com/AdamKuzma/learnchinese/actions/workflows/ota-adhoc.yml) in Safari.

To turn off automatic `main` builds, edit `.github/workflows/ota-adhoc.yml` and comment out the `push:` trigger. Leave `workflow_dispatch` in place.

## Switch to ad-hoc later

Do this only after Apple grants **Family Controls (Distribution)** for both App IDs:

1. Confirm Certificates, Identifiers & Profiles shows Family Controls (Distribution) with Ad Hoc provisioning support.
2. Keep `BUILD_CERTIFICATE_BASE64` and `P12_PASSWORD` set to the Apple Distribution `.p12`.
3. Set repository variable `OTA_SIGNING_MODE` to `adhoc`, or choose `adhoc` when running the workflow manually.
4. Re-run **OTA iPhone build**.

To request distribution access: [Family Controls distribution request](https://developer.apple.com/contact/request/family-controls-distribution) or Certificates, Identifiers & Profiles → Capability Requests. Submit the request for the app **and** the Device Activity Monitor extension.

## What Adam still needs to do

These cannot be completed from CI, because they need your Apple, Firebase, and GitHub accounts:

1. Export the **Apple Development** certificate as `.p12` and add `DEV_CERTIFICATE_BASE64` and `DEV_P12_PASSWORD`.
2. Confirm the iPhone UDID is registered on team `LK8M3QQF58`.
3. Confirm both App IDs have Family Controls (Development) and App Group `group.adamkuzma.LearnChinese`. CI will try to enable the capabilities; if the App Group is not assigned, assign it in the portal.
4. Enable Developer Mode on the iPhone, accept the Firebase invite if needed, and register the device.
5. Download `GoogleService-Info.plist` from Firebase project `learnchinese-6734f` and add GitHub secret `GOOGLE_SERVICE_INFO_PLIST_BASE64`.
6. Enable the **Firebase App Distribution Tester API** for that Google Cloud project.
7. Run **OTA iPhone build**, install the build, and accept the one-time in-app tester sign-in.

Family Controls (Distribution) is **not** required for the current development-signing path.

## Local dry run (optional, Mac only)

```bash
bundle install
bundle exec fastlane ios ota
```

Export the same environment variables the workflow uses, including `DEV_CERTIFICATE_BASE64` and `DEV_P12_PASSWORD`. Prefer CI for day-to-day installs so the phone loop stays Mac-free.
