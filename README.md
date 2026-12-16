# J A BANK — Flutter starter v1.1

A fictional Android banking simulator. This update adds:
- Virtual balance and local transaction passbook
- Deposit and PIN-protected ATM withdrawal
- Fixed deposit creation, estimated maturity and demo closure
- Loan simulator with EMI estimate and demo loan credit
- Profile name and demo PIN settings
- Offline local persistence

## Run
1. Install Flutter SDK and Android Studio.
2. Extract this ZIP and open a terminal in the project folder.
3. Generate the native Android project files:
   ```bash
   flutter create .
   ```
4. Fetch dependencies and run:
   ```bash
   flutter pub get
   flutter run
   ```
5. Build a release APK:
   ```bash
   flutter build apk --release
   ```
   APK: `build/app/outputs/flutter-apk/app-release.apk`

## Honest feature status
- Offline demo is implemented using SharedPreferences.
- The Online switch is only a preference/UI state. No cloud server, player login, sync or multiplayer is implemented yet.
- Transfer records a simulated debit only; it does not credit a recipient.
- FD interest uses a simplified estimate. Loan application is an automatic game simulation, not a real credit decision.
- PIN and balance storage are demo-only and not secure enough for production.

## Next online phase
Use Firebase Authentication + Cloud Firestore + trusted Cloud Functions. Enforce account ownership and perform transfers atomically on the server. Never let a client directly change another player's balance. Add audit logs, rate limiting, validation, and security rules before enabling multiplayer.

## Build APK from an Android phone (GitHub Actions)
1. Create/sign in to a GitHub account in your phone browser.
2. Create a new repository named `ja-bank` (Public or Private is fine).
3. Upload the contents of this project ZIP to the repository, keeping the `.github/workflows/build-apk.yml` file and its folders. GitHub's web uploader may require selecting the files/folders carefully; if it cannot upload hidden `.github` folders, use the GitHub web editor to create `.github/workflows/build-apk.yml` and paste the workflow contents from this ZIP.
4. Open the repository's **Actions** tab. If prompted, enable workflows.
5. Select **Build J A BANK APK**, tap **Run workflow**, then **Run workflow** again.
6. Wait for the run to finish successfully. Open that run, scroll to **Artifacts**, and download `J-A-BANK-release-APK`.
7. Extract the downloaded artifact ZIP. Tap `app-release.apk` and allow Android to install apps from that source if prompted.

GitHub Actions usage limits and account verification may apply. This workflow is intended to compile the demo APK; the build must complete successfully before an APK exists. The app remains a fictional simulator and is not connected to real banks.
