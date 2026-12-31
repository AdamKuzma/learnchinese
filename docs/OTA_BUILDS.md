# Over-the-air iPhone builds (no TestFlight)

This repo can produce an **ad-hoc signed** IPA in GitHub Actions, upload it to **Firebase App Distribution**, and notify your iPhone so you can install a new build in a few minutes.

The loop is:

1. Ask for a code change from your phone (Cursor / GitHub).
2. The change is pushed to `main`, or you start **OTA ad-hoc build** from the GitHub mobile app.
3. A `macos-26` runner signs the app with your personal Apple Developer team.
4. Firebase emails / notifies you. Tap the link, install, and open **Chinese**.

No Mac is required for that loop after the one-time setup below.

## Why this signing and distribution setup

**Signing: stored Apple Distribution certificate + `sigh` with an App Store Connect API key.**

| Approach | Why it was or was not chosen |
| --- | --- |
| Certificate in GitHub Secrets + `sigh` | Chosen. CI imports one long-lived `.p12`, then regenerates ad-hoc profiles for the app **and** the Device Activity extension so every currently registered device is included. No extra certificates repo. |
| fastlane `match` | Strong for teams that share certs through a private git repo or S3 bucket. Extra moving parts for a single-developer personal team, including a `MATCH_PASSWORD` and a second repository. |
| Recreate a distribution certificate on every CI run | Avoided. Apple limits how many Distribution certificates a team can have, and a lost private key makes the certificate useless. |

**Distribution: Firebase App Distribution.**

Firebase is the preferred path because testers get an email / notification, a durable install page, and a home-screen web clip. Diawi is simpler but links expire and there is no first-class tester notification flow. Hosting an `itms-services` manifest on GitHub Releases or Pages works, but you would have to host HTTPS files, keep the manifest in sync, and send yourself the link after every build.

Firebase App Distribution for iOS **requires an ad-hoc IPA**. App Store / TestFlight signing will not install through this path.

## Project facts used by CI

| Item | Value |
| --- | --- |
| Xcode project | `LearnChinese.xcodeproj` (no workspace, no CocoaPods, no SPM packages) |
| Scheme | `LearnChinese` |
| App bundle ID | `adamkuzma.LearnChinese` |
| Extension bundle ID | `adamkuzma.LearnChinese.DeviceActivityMonitorExtension` |
| Team ID | `LK8M3QQF58` |
| Display name | Chinese |
| Entitlements | Family Controls, App Group `group.adamkuzma.LearnChinese` |

The workflow builds a Release archive, bumps `CURRENT_PROJECT_VERSION` for that CI run only, and does not commit the new build number.

## GitHub secrets

Add these in **GitHub → AdamKuzma/learnchinese → Settings → Secrets and variables → Actions → New repository secret**. Names must match exactly.

### Required

| Secret name | What to paste |
| --- | --- |
| `APP_STORE_CONNECT_API_KEY_ID` | App Store Connect API **Key ID** (about 10 characters). |
| `APP_STORE_CONNECT_ISSUER_ID` | App Store Connect **Issuer ID** (UUID). |
| `APP_STORE_CONNECT_API_KEY_BASE64` | Base64 of the downloaded `AuthKey_XXXXXXXXXX.p8` file. |
| `BUILD_CERTIFICATE_BASE64` | Base64 of your **Apple Distribution** `.p12` export. |
| `P12_PASSWORD` | Password you set when exporting that `.p12`. |
| `FIREBASE_APP_ID` | Firebase iOS App ID, like `1:1234567890:ios:abcdef123456`. |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Full JSON of a Google service-account key with the **Firebase App Distribution Admin** role. |
| `FIREBASE_TESTERS` | Comma-separated tester emails, for example `you@example.com`. |

### Optional

| Secret name | What to paste |
| --- | --- |
| `FIREBASE_GROUPS` | Comma-separated Firebase tester group aliases. Use this instead of, or in addition to, `FIREBASE_TESTERS`. At least one of the two must be set. |
| `APPLE_TEAM_ID` | Only if the team is not `LK8M3QQF58`. |
| `OPENAI_API_KEY` | Lets Daily Voice / flashcard details keep working in the CI-installed app. CI writes `LearnChinese/Secrets.plist` for that build only. The file stays gitignored. |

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
6. Base64-encode it on a Mac or Linux machine:

```bash
base64 -i AuthKey_XXXXXXXXXX.p8 | tr -d '\n'
```

Paste the single-line output into `APP_STORE_CONNECT_API_KEY_BASE64`.

On macOS you can also run `base64 -i AuthKey_XXXXXXXXXX.p8 | pbcopy`.

### 2. Apple Distribution certificate (`.p12`)

CI needs the certificate **and** its private key.

1. On a Mac, open **Keychain Access**.
2. Find **Apple Distribution: …** under login → My Certificates. Expand it and confirm a private key is nested under it.
3. If you do not have one yet: Xcode → Settings → Accounts → Manage Certificates → **+** → Apple Distribution. You can also create it at [developer.apple.com/account/resources/certificates](https://developer.apple.com/account/resources/certificates/list).
4. Right-click the certificate → Export. Choose `.p12` and set a password.
5. Encode it:

```bash
base64 -i Certificates.p12 | tr -d '\n'
```

6. Save:
   - Base64 output → `BUILD_CERTIFICATE_BASE64`
   - Export password → `P12_PASSWORD`

Keep the `.p12` and password somewhere safe. Do not commit them.

### 3. Register your iPhone and confirm App IDs

Your iPhone UDID must be in the Apple Developer devices list. If you have already run this app from Xcode onto the phone, it is probably registered.

1. [developer.apple.com/account/resources/devices/list](https://developer.apple.com/account/resources/devices/list)
2. Confirm both App IDs exist and have **Family Controls** and **App Groups** (`group.adamkuzma.LearnChinese`):
   - `adamkuzma.LearnChinese`
   - `adamkuzma.LearnChinese.DeviceActivityMonitorExtension`
3. Ad-hoc installs of Family Controls apps can also require Apple to enable **Family Controls (Distribution)** on the App ID. If CI fails with an entitlement error, request that capability from Apple, then re-run the workflow.

Each CI run calls `sigh` with `adhoc: true` and `force: true`, which rebuilds the ad-hoc profiles and attaches **every device currently registered** on the team.

### 4. Firebase project, app ID, and service account

The iOS app does **not** need the Firebase SDK. Registering the bundle ID is enough for App Distribution.

1. Open the [Firebase console](https://console.firebase.google.com/) and create a project (or reuse one).
2. Add an **iOS** app with bundle ID `adamkuzma.LearnChinese`. Skip the SDK download.
3. Open **Project settings → General** and copy **App ID** → `FIREBASE_APP_ID`.
4. Open **App Distribution** and click **Get started**.
5. Add yourself under **Testers & Groups**. Put the same email in `FIREBASE_TESTERS`.
6. In [Google Cloud IAM](https://console.cloud.google.com/iam-admin/serviceaccounts), create a service account.
7. Grant **Firebase App Distribution Admin**.
8. Create a JSON key and paste the **entire JSON file** into `FIREBASE_SERVICE_ACCOUNT_JSON`.

### 5. Tester email

`FIREBASE_TESTERS` should be the email you will open on the iPhone, usually the Apple ID / Gmail you use on that device. After the first successful workflow, Firebase sends an invitation if that address has not accepted one yet.

## One-time iPhone steps

Do these on the iPhone that should receive builds:

1. **Enable Developer Mode** (required for ad-hoc apps on iOS 16 and later):
   - Settings → Privacy & Security → Developer Mode → On
   - Restart, unlock, tap **Turn On**
2. After the first successful **OTA ad-hoc build** run, open the Firebase invitation email **in Safari**.
3. Sign in with a Google account and accept the invite.
4. Tap **Register device**, download the Firebase profile, then install it in Settings. This adds the App Distribution web clip and shares the device UDID with the Firebase project.
5. If Firebase emails a new UDID, add that UDID in the Apple Developer devices list, then re-run the workflow so `sigh` can put the device on the ad-hoc profiles.
6. When a build is ready, open the notification or the App Distribution web clip and tap **Download**.
7. If iOS asks you to trust the developer: Settings → General → VPN & Device Management → trust the Apple Distribution profile.

Later builds show up as Firebase notifications. Tap through and install; you do not need TestFlight.

## Start a build from your phone

**Automatic:** merge or push to `main`. The workflow runs on that push.

**On demand:**

1. Open the GitHub app.
2. Open `AdamKuzma/learnchinese` → Actions → **OTA ad-hoc build**.
3. Tap **Run workflow**, optionally add release notes, and start it.

You can also open [the workflow page](https://github.com/AdamKuzma/learnchinese/actions/workflows/ota-adhoc.yml) in Safari.

To turn off automatic `main` builds, edit `.github/workflows/ota-adhoc.yml` and comment out the `push:` trigger. Leave `workflow_dispatch` in place.

The workflow also uploads `LearnChinese.ipa` as a GitHub Actions artifact for 14 days. Installing still goes through Firebase, because iOS needs the ad-hoc signing and Firebase install flow.

## Remaining manual steps after this PR merges

These cannot be completed from CI, because they need your Apple, Firebase, and GitHub accounts:

1. Add every required GitHub secret listed above.
2. Confirm the iPhone UDID is registered on team `LK8M3QQF58`.
3. Confirm both App IDs have Family Controls and the shared App Group. Request Family Controls (Distribution) if ad-hoc signing fails on entitlements.
4. Create the Firebase iOS app and service account if they do not already exist.
5. Enable Developer Mode on the iPhone, accept the Firebase invite, and register the device.
6. Run **OTA ad-hoc build** once from the Actions tab and install that first build.

Until the secrets exist, the workflow fails immediately with a missing-secret error. That is expected.

## Local dry run (optional, Mac only)

```bash
bundle install
bundle exec fastlane ios ota
```

Export the same environment variables the workflow uses. Prefer CI for day-to-day installs so the phone loop stays Mac-free.
