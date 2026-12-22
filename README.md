# PG Khata (v1)

Flutter + Firebase app for small PG owners: rooms and vacant beds, tenants, monthly rent status, and one-tap WhatsApp reminders.

Design docs (source of truth, kept outside this folder): `../FSD/PG_Khata_FRD.md`, `../TECH/PG_Khata_HLD.md`, `../TECH/PG_Khata_LLD.md`, `../prototype/index.html`.

## Layout

```
lib/
  main_dev.dart, main_prod.dart   flavor entry points
  bootstrap.dart                  Firebase, App Check, Crashlytics, ProviderScope
  app/                            router (go_router), theme, shared providers
  core/                           MonthKey, DateOnly, money, phone, validators, Firestore mapping, widgets
  features/<feature>/
    domain/        pure Dart rules (RentCalculator, OccupancyCalculator, TenantRules, ReminderBuilder)
    data/          Firestore / url_launcher / contact picker
    application/   Riverpod providers and controllers
    presentation/  screens and sheets
test/              unit tests for core + domain
firebase/          firestore.rules, indexes, emulator config, rules tests (Node)
.github/workflows  ci.yml, release.yml, deploy-rules.yml
```

Notes on choices made during implementation:
- Models are hand-written immutable classes (no `freezed` / `riverpod_generator` code generation), so there is no `build_runner` step.
- UI strings are in English inside the widgets. Moving them to ARB files for Kannada is a later, mechanical step.

## One-time setup (Windows)

1. Install Flutter (stable) and Android Studio. Run `flutter doctor` until Android is green.
2. Generate the Android platform folder (only the first time):
   ```
   flutter create --platforms android --org in.pgkhata --project-name pg_khata .
   ```
   Then apply the flavor and manifest changes described in `android_setup.md`.
3. Firebase (needs your Google account):
   - Create projects `pgkhata-dev` and `pg-khata-prod`.
   - In each: Authentication → Phone on; Firestore (Native) in `asia-south1`.
   - Prod: Blaze plan with a ₹500/month budget alert (50/90/100 %). Auth → SMS region policy: allow India only.
   - `npm install -g firebase-tools`, then `firebase login`.
   - `dart pub global activate flutterfire_cli`, then:
     ```
     flutterfire configure --project=pgkhata-dev  --out=lib/firebase_options_dev.dart  --android-package-name=in.pgkhata.app.dev --platforms=android
     flutterfire configure --project=pg-khata-prod --out=lib/firebase_options_prod.dart --android-package-name=in.pgkhata.app     --platforms=android
     ```
     Move each generated `google-services.json` to `android/app/src/dev/` and `android/app/src/prod/`.
   - Add SHA-1 and SHA-256 of the debug key (`cd android && ./gradlew signingReport`) to both Android apps in Firebase.
   - Deploy rules and indexes: `cd firebase && firebase deploy --only firestore --project dev`.
   - Dev: add a Firebase test phone number (Auth → Phone → test numbers) so no real SMS is sent.

## Everyday commands

```
flutter pub get
flutter test                                   # unit tests
flutter analyze
flutter run --flavor dev -t lib/main_dev.dart  # on a phone or emulator
flutter run --flavor dev -t lib/main_dev.dart --dart-define=USE_EMULATOR=true   # against local emulators
```

Rules tests (needs Java and firebase-tools):
```
cd firebase
npm --prefix rules-tests install
firebase emulators:exec --project demo-pg-khata --only firestore "npm --prefix rules-tests test"
```

Release build:
```
flutter build appbundle --flavor prod -t lib/main_prod.dart --obfuscate --split-debug-info=build/symbols
```

## Subscription switch

Off by default. To turn plans on, open Firestore in the Firebase console and set `config/app` → `subscriptionEnabled` (boolean) to `true`. Missing or `false` means free for everyone. Limits and prices are optional fields in the same document (LLD 21.2).

Don't turn it on in prod until Google Play payment (LLD 21.7) is released: owners would hit the 10-bed limit with no way to pay.

Deploy the Firestore rules before releasing this version. Without them, account deletion stops with an error.

## CI

- `ci.yml`: format check, analyze, unit tests, Firestore rules tests on the emulator.
- `release.yml` (tag `v*`): signed prod AAB as a workflow artifact. Needs secrets `UPLOAD_KEYSTORE_B64` and `KEY_PROPERTIES`.
- `deploy-rules.yml` (manual): deploys rules/indexes to dev or prod. Needs secret `FIREBASE_SERVICE_ACCOUNT`.

## Before Play release

Privacy policy URL (set `kPrivacyPolicyUrl` in `settings_screen.dart`), account-deletion web link, Data safety form, Play App Signing SHA keys added to the prod Firebase app, App Check enforcement after 1–2 weeks of clean metrics.
