# Getting HangPlan onto your iPhone with TestFlight (no Mac needed)

The app is built and signed by Apple's tools on GitHub's cloud Macs. You do these steps once, from
a PC or your phone. **Nothing secret ever goes into the code.** The keys live only in GitHub's
encrypted secrets.

## 1. Join the Apple Developer Program ($99/year)
1. Go to <https://developer.apple.com/programs/enroll/> and sign in with your Apple ID. It needs
   two-factor authentication, which iPhones have on by default.
2. Enroll as an **Individual**. Pay, then wait for the approval email (usually within 1–2 days).

## 2. Register the app's ID
1. <https://developer.apple.com/account/resources/identifiers/list> → **+** → **App IDs** → **App**.
2. Description `HangPlan`. Bundle ID **Explicit**, e.g. `com.yourname.hangplan` (lowercase, no
   spaces). Remember it.
3. Capabilities: leave the defaults. **Register**.

## 3. Create the app in App Store Connect
1. <https://appstoreconnect.apple.com> → **Apps** → **+** → **New App**.
2. Platform iOS, name `HangPlan` (or your final name; you can change it later), language English,
   pick the bundle ID from step 2, SKU `hangplan`, Full Access. **Create**.

## 4. Create an API key for the cloud build
1. App Store Connect → **Users and Access** → **Integrations** → **App Store Connect API** →
   **Team Keys** → **+**.
2. Name `GitHub TestFlight`, Access **Admin** (needed so Apple can manage signing for the cloud
   build). **Generate**.
3. Note the **Key ID** and, at the top of the page, the **Issuer ID**.
4. **Download API Key** (`AuthKey_XXXX.p8`). Apple lets you download it **only once**. Don't put
   it in the repository; delete it from your computer after step 6.

## 5. Find your Team ID
<https://developer.apple.com/account> → **Membership details** → **Team ID** (10 characters).

## 6. Put the values into GitHub (encrypted)
In the repository on github.com: **Settings** → **Secrets and variables** → **Actions**.

**Secrets** tab → **New repository secret**, four times:

| Name | Value |
|---|---|
| `ASC_KEY_ID` | the Key ID from step 4 |
| `ASC_ISSUER_ID` | the Issuer ID from step 4 |
| `APPLE_TEAM_ID` | the Team ID from step 5 |
| `ASC_KEY_P8_BASE64` | the `.p8` file encoded as base64 (see below) |

To base64 the key file:
- **Windows (PowerShell):** `[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\AuthKey_XXXX.p8")) | Set-Clipboard`, then paste.
- **Mac/Linux:** `base64 -i AuthKey_XXXX.p8 | pbcopy` (or `base64 -w0 AuthKey_XXXX.p8`).

**Variables** tab → **New repository variable**: `HANGPLAN_BUNDLE_ID` = your bundle ID from step 2.

Then **Settings** → **Environments** → **New environment** named `testflight` → tick **Required
reviewers** and add yourself. Every upload then waits for your one-tap approval.

## 7. Build and upload
**Actions** tab → **TestFlight** → **Run workflow**. Approve it when GitHub asks. After about
15–25 minutes it uploads, then Apple processes the build (another 5–30 minutes). You'll get an
email.

## 8. Install on your iPhone
1. App Store Connect → your app → **TestFlight** → **Internal Testing** → **+** → add yourself.
2. Install the **TestFlight** app from the App Store, open the invite, tap **Install**.

## 9. Let friends test
- **Internal testers** (up to 100, quickest): App Store Connect → **Users and Access** → add them
  (role *Customer Support* or *Marketing* is enough), then add them to the internal TestFlight
  group.
- **External testers / public link** (up to 10,000): TestFlight → **External Testing** → new group
  → add the build → Apple does a short beta review (usually under a day) → **Enable Public Link**
  and share it.

## Later: the App Store
When it's ready: App Store Connect → the app → fill in the description, screenshots (the CI
attaches simulator screenshots you can use as a starting point), privacy ("Data Not
Collected"), then **Add for Review** with a TestFlight build.

## If something fails
Open the failed run in **Actions** and read the red step. "Missing: …" means a secret or variable
from step 6 isn't set. A signing error usually means the API key isn't **Admin**, or the bundle ID
doesn't match step 2 exactly.
