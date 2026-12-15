# SSSC Progress Tracker

A study and syllabus tracker for the **SSSC exam (2027)**, built with Flutter. It runs as an **Android app** and as a **website** (Chrome), and both stay in **live sync** through Google sign-in and Firebase.

**Live website:** https://ssc-tracker-6f569.web.app

![Dashboard](docs/screenshots/1-dashboard.png)

## Features

**Dashboard ("Study Command Center")**
- Overall syllabus progress with a pie chart across all subjects, plus subject-wise progress bars
- Today's targets, study streak, weekly hours and an exam countdown
- Revision-due card, syllabus-vs-time alert, weekly report, daily quote
- Badges, including custom badges you define yourself

**Subjects and chapters**
- Kanban board of chapters per subject (add or delete subjects and chapters)
- Chapter page: topics with tick-off, revision count, Weak / Medium / Good tag, number of questions done, exam weightage, last-revised date
- Notes and PYQ links (e.g. Google Drive) with a View button
- Weak-chapter filter

**Revision system**
- Automatic revision reminders at 5, 11 and 21 days (configurable, with per-subject overrides)
- Due revisions are added to today's targets automatically, shown as bell badges on the Kanban board, and sent as phone notifications

**Mock Journey**
- Every mock test score is a point on a winding road
- User-set cutoffs mark the zones: Not Selected, Clerk, Income Tax Inspector
- Score trend, best and average, weak-section alert, PYQ toggle, per-mock detail

**Focus Log**
- Yesterday vs today study time, daily target ring, weekly bars against the target, month heatmap, subject split
- Sleep and break log

**Padhai Road**
- A road chart of study hours vs days, with your own hour lines (e.g. 4h, 6h) and a text or voice note for each day

**Exam Forms**
- Track every exam form: applied date, fee, last form date, exam date, status and notes, sorted by the nearest exam

**Mistake Notebook**
- Save mistakes as text or photos, then revise them in a practice mode

**App and settings**
- 10 themes (Dark Pro, Minimal Light, Midnight Blue, Purple Glass, AMOLED and more) with accent and glass-card options
- Settings for exam date, subjects, daily target hours, mock cutoffs and revision intervals
- Android home-screen widgets: a scrollable to-do list with tap-to-tick targets, plus "progress" widgets (dots, bars, squares or ring) for a date range, a subject or the whole syllabus, all with adjustable colours, opacity and text size
- A "Shabash!" celebration with confetti when you finish targets, and motivational revision reminders
- App lock (fingerprint), offline mode, backup / export
- Google sign-in with Firestore sync between phone and website

## Screenshots

| Dashboard | Subjects (Kanban) | Mock Journey |
|---|---|---|
| ![](docs/screenshots/1-dashboard.png) | ![](docs/screenshots/2-subjects-kanban.png) | ![](docs/screenshots/3-mock-journey.png) |

| Focus Log | Mobile (Purple theme) | Settings |
|---|---|---|
| ![](docs/screenshots/4-focus-log.png) | ![](docs/screenshots/5-mobile-purple.png) | ![](docs/screenshots/6-settings-v3.png) |

## Tech stack

- **Flutter / Dart**, one codebase for Android and web
- **Firebase Authentication** (Google sign-in)
- **Cloud Firestore** with offline persistence; data lives under `users/{uid}/...` and the security rules in `firestore.rules` let each user read and write only their own data
- **Firebase Hosting** for the website
- `flutter_local_notifications`, `home_widget`, `local_auth`, `image_picker`, `url_launcher`, `shared_preferences`

## Project structure

```
lib/
  main.dart            app entry, login screen
  firebase_options.dart Firebase client config
  data/                local store, Firestore sync, mistake images
  logic/rules.dart     progress, revision and target rules
  platform/phone.dart  notifications, home widget, app lock
  ui/                  shell, themes, pages and shared widgets
android/               Android project
web/                   web entry point
firestore.rules        Firestore security rules
firebase.json          Firebase Hosting config
test/app_test.dart     widget tests
```

## Build and run

Requirements: Flutter SDK 3.50 or newer, Android SDK (compileSdk 37), Java 17.

```bash
flutter pub get
flutter test

# Run locally
flutter run -d chrome          # website
flutter run                    # connected Android phone

# Android release (small per-ABI APKs)
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols
# -> build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
# Keep using --split-per-abi: split builds get a higher versionCode, so a universal
# build would not install over an installed split build.

# Website
flutter build web --release
firebase deploy --only hosting,firestore:rules
```

### Release signing

Release builds are signed with a keystore that is **not** in this repository. To sign your own build, create `android/key.properties`:

```properties
storePassword=...
keyPassword=...
keyAlias=...
storeFile=/path/to/your-release.jks
```

Without it, the release build falls back to the debug key. `key.properties`, `*.jks` and `*.keystore` are git-ignored.

### Using your own Firebase project

The Firebase config in `lib/firebase_options.dart` and `android/app/google-services.json` are public client identifiers for the hosted app. To point the app at your own project, run `flutterfire configure`, enable Google sign-in in Firebase Authentication, create a Firestore database, and deploy `firestore.rules`. For Google sign-in on Android, add your signing key's SHA-1 to the Firebase Android app.
