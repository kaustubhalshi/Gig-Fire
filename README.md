# GigFire

GigFire is an Android task planner for freelancers and gig workers. Keep track of client deadlines in your personal list and share a task list when a job involves other people.

![GigFire banner with coral and mint task cards and the tagline “Plan your work.”](assets/branding/gigfire-play-feature-graphic.png)

## Screenshots

| My tasks | Edit a task |
| :---: | :---: |
| <a href="assets/branding/gigfire-play-phone-01.png"><img src="assets/branding/gigfire-play-phone-01.png" alt="My tasks with progress, search, filters, and tasks grouped by due date" width="230"></a> | <a href="assets/branding/gigfire-play-phone-02.png"><img src="assets/branding/gigfire-play-phone-02.png" alt="Task editor showing an invoice task with a description, due date, and high priority" width="230"></a> |
| **Shared lists** | **Reminders and dark mode** |
| <a href="assets/branding/gigfire-play-phone-03.png"><img src="assets/branding/gigfire-play-phone-03.png" alt="Shared shoot list showing its owner, editors, and invite code option" width="230"></a> | <a href="assets/branding/gigfire-play-phone-04.png"><img src="assets/branding/gigfire-play-phone-04.png" alt="Settings in dark mode with due-date reminders enabled for 9 AM" width="230"></a> |

## What you can do

- **Plan your tasks.** Create, edit, complete, reopen, and swipe to delete tasks. Set a title, description, due date, and priority for each one.
- **Find what’s due.** Search by title or description and filter by priority or completion status. Tasks are grouped by due date and sorted earliest first.
- **Share work with a crew.** Create a shared list, invite collaborators with a code, and edit tasks together. Firestore rules scope personal tasks to the account owner and shared tasks to list members.
- **Set reminders.** Choose a time to get one local reminder on days with unfinished tasks due. With notifications enabled, a successful sign-in also triggers a welcome push to the Android device that signed in.
- **Make it yours.** Sign in with email or Google, reset your password, add a profile photo, and choose light, dark, or system appearance. A three-page onboarding introduces the app on first launch.

## Run locally

You’ll need Flutter with Dart 3.11.5 or newer, the Android SDK, and an Android device or emulator. Use a device or emulator with Google Play services to test Google sign-in and push notifications.

1. In your Firebase project, register Android package `com.kaustubh.gigfire` and place that app’s `google-services.json` in `android/app/`.
2. Enable Email/Password and Google in Firebase Authentication. Add the SHA-1 fingerprint for the signing key used by your test build, then refresh `google-services.json`.
3. Create the default Cloud Firestore database and enable Cloud Storage. Set up the project’s rules and welcome notification function using the commands below. The function uses Node.js 22 and runs in `asia-south1`.

   ```sh
   cd functions
   npm ci
   cd ..
   npx firebase-tools deploy --only firestore:rules,storage,functions:sendSignInWelcome --project YOUR_FIREBASE_PROJECT_ID
   ```

4. Start the app from the repository root.

   ```sh
   flutter pub get
   flutter run
   ```

## Project structure

- [`lib/app/`](lib/app/) wires together navigation, theming, and feature dependencies with GoRouter.
- [`lib/features/`](lib/features/) separates the UI and BLoC/Cubit state from domain models, repository interfaces, and data implementations.
- [`lib/shared/`](lib/shared/) contains reusable Material 3 components.
- [`functions/`](functions/) contains the Firebase callable function that sends the sign-in welcome notification. Firestore stores tasks and shared lists, Firebase Storage stores uploaded profile photos, and SharedPreferences stores local settings.

## Checks and release builds

```sh
flutter analyze
flutter test
```

Run `npm test` from [`functions/`](functions/) after installing its dependencies to check the welcome notification handler.

Release builds use your upload keystore through `android/key.properties`. Keep the key and its passwords out of version control.

```sh
flutter build apk --release
flutter build appbundle --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. Upload `build/app/outputs/bundle/release/app-release.aab` to Google Play. For Google sign-in on Play-installed builds, register the Play app signing certificate’s SHA-1 in Firebase.
