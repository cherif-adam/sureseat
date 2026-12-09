![SureSeat: carpooling app for Tunisia](docs/banner.png)

# SureSeat

**A carpooling app for Tunisia: drivers publish the seats they have free, passengers find a ride between any two towns, book, chat and share the cost.** Built with Flutter and Supabase, in French, English and Arabic (full right-to-left layout).

[![CI](https://github.com/cherif-adam/sureseat/actions/workflows/ci.yml/badge.svg)](https://github.com/cherif-adam/sureseat/actions/workflows/ci.yml)
![Flutter](https://img.shields.io/badge/Flutter-3.41.1-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.11-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Backend-Supabase-3FCF8E?logo=supabase&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)

## Screenshots

Captured from the app's built-in demo mode (demo data resets every night).

![Passenger screens: search, results by day, ride details and booking request](docs/screenshots/screens-passenger.jpg)

![Driver screens: ride conditions, review and publish, my rides and booking requests](docs/screenshots/screens-driver.jpg)

![Account and messaging screens: sign in or try the demo, booking timeline, messages and profile](docs/screenshots/screens-account.jpg)

### More screens

All screens run on the built-in demo data (hence the "Demo" banner).

| Search | Ride details | Publish a ride |
|:---:|:---:|:---:|
| <img src="docs/screenshots/search.png" width="250" alt="Search with popular routes and available rides"> | <img src="docs/screenshots/ride-details.png" width="250" alt="Ride details with seats, meeting point and trip conditions"> | <img src="docs/screenshots/publish.png" width="250" alt="First step of the publish form"> |
| Popular routes, filters and results by day | Seats, distance, meeting point, conditions | A guided form in seven steps |
| **Messages** | **Profile** | **Arabic (right to left)** |
| <img src="docs/screenshots/messages.png" width="250" alt="Private conversations with booking status"> | <img src="docs/screenshots/profile.png" width="250" alt="Profile with activity counts"> | <img src="docs/screenshots/ride-details-ar.png" width="250" alt="Ride details in Arabic"> |
| One private thread per ride and passenger | Real activity counts from the database | The whole app mirrors in Arabic |

The app draws these itself in a widget test, on demo data only:
`flutter test test/review/store_assets_test.dart --dart-define=STORE_ASSETS=true`
writes full-size `<lang>-<n>.png` images (FR, EN, AR) to `docs/screenshots/`.

## Features

- **Search** rides between 259 Tunisian towns in 24 governorates (or a whole governorate), by day, part of the day, air conditioning and luggage; town search in Latin or Arabic letters that ignores accents, case and Arabic spelling variants; paginated results.
- **Publish** a ride in a guided form: route, meeting point, date and time, seats, a suggested cost-sharing price with an allowed range, and trip preferences.
- **Booking requests**: passengers request seats; drivers accept or decline; both sides can cancel with a reason. Full rides and rides that are no longer bookable are refused by the database.
- **Private chat** per ride between the driver and each passenger, and phone / WhatsApp contact once a booking is accepted (the number stays private before that).
- **Trust and safety**: report and block users, server-side bans and rate limits.
- **Account and data rights**: profile with photo, download my data (JSON), delete my account, legal pages in three languages.
- **Demo mode**: "Try the demo" signs in to an isolated demo world, reset every night, with a visible banner.
- **Three languages**: French, English and Arabic, chosen from the device or in the app; layouts, icons and transitions mirror in Arabic.
- **Crash reporting** with Firebase Crashlytics (no personal data in reports).

## Architecture

```mermaid
flowchart TD
    subgraph App["Flutter app (lib/)"]
        UI["screens/ and widgets/<br/>UI, built on the design system (design/)"]
        NAV["navigation/<br/>go_router, tab shell, auth redirect"]
        STATE["providers/<br/>AuthController, AppStateProvider (Provider)"]
        SVC["services/<br/>auth, rides, bookings, chat, contacts, trust, avatars"]
        MODELS["models/<br/>Ride, Booking, Conversation, RideQuery..."]
        CORE["core/<br/>AppException + guard(), logging, formats, pricing"]
    end
    subgraph Backend["Supabase"]
        AUTH["Auth (email + password)"]
        DB["Postgres<br/>RLS on every table, RPC functions, pg_cron"]
        ST["Storage (profile photos)"]
    end
    FB["Firebase Crashlytics"]

    UI --> NAV
    UI --> STATE
    UI --> SVC
    STATE --> SVC
    SVC --> MODELS
    SVC --> CORE
    SVC --> AUTH
    SVC --> DB
    SVC --> ST
    CORE --> FB
```

- **UI layer** (`screens/`, `widgets/`, `design/`): screens are composed from a small design system (tokens for colour, type, spacing, motion, plus components such as `RideCard`, `HeroHeader` and state views for loading, empty, error, offline and session-expired states).
- **State management** with **Provider**: `AuthController` follows Supabase's auth state and drives the router's redirect (Login whenever a session ends); `AppStateProvider` holds app-wide settings such as the chosen language. Screen state stays local to each screen.
- **Navigation** with **go_router**: a `StatefulShellRoute` with five tabs that each keep their own stack and scroll position.
- **Services** are the only code that talks to Supabase. They return models and throw a single typed `AppException`, so screens never handle raw network or database errors.
- **Backend as code**: the schema, row-level security, RPC functions and scheduled jobs are versioned as numbered SQL migrations in [`supabase/migrations/`](supabase/migrations/).

## Tech stack

| Area | Choice |
|---|---|
| UI | Flutter 3.41 (Material 3), custom design system, IBM Plex Sans Arabic |
| Language | Dart 3.11 |
| State management | Provider |
| Navigation | go_router |
| Backend | Supabase: Postgres, Auth, Storage, RPC functions, pg_cron |
| Security | Row-level security on every table, server-side rate limits and bans |
| Localization | `flutter_localizations` + ARB files (FR, EN, AR), `intl` |
| Crash reporting | Firebase Crashlytics |
| Testing | `flutter_test` with an in-memory fake backend, golden tests, `integration_test` on a device |
| CI | GitHub Actions: format, analyze, test |

## Technical highlights

1. **Booking integrity lives in the database.** Seats are never written by the client: requesting, accepting, declining and cancelling go through Postgres functions that lock the ride row, check that the ride is still bookable and has free seats, and answer with stable error codes. The app maps those codes to typed `AppException` kinds and to short messages in three languages. Two passengers racing for the last seat cannot both get it.
2. **Security enforced by row-level security, and checked by a script.** Every table has RLS; private data such as phone numbers sits in separate tables and is exposed only to the other side of an accepted booking. `tool/rls_check.dart` signs up throwaway accounts and runs over 300 allow/deny checks against the real API. The demo world is fenced off by the same policies, so demo data is never visible to real users.
3. **Trilingual and right-to-left, guarded by tests.** All text is in ARB files; a test fails if a text literal appears in `lib/`. Another test renders every screen in Arabic at a 320 dp width to catch overflow and direction bugs. Prices, phone numbers and Latin town names are isolated so they read correctly inside Arabic text.
4. **Testable without a network.** In tests, Supabase is initialized with an in-memory HTTP client (`test/support/fake_backend.dart`) that answers the app's real queries, RPCs and auth calls from fixture tables, so the production services run unchanged. Screens are tested end to end (publish a ride, book, cancel, delete an account) in milliseconds, and the design system has golden images in both directions.

## Getting started

### Prerequisites

- Flutter **3.41.1** (stable) and Dart 3.11
- Java 17 and the Android SDK (compile SDK 36, min SDK 24)
- Your own **Supabase** project and your own **Firebase** project. Neither the backend keys nor the Firebase config are in this repository.

### 1. Backend

1. Create a Supabase project and enable the `pg_cron` extension.
2. Run the migrations in [`supabase/migrations/`](supabase/migrations/) in order (`0000` to `0010`) in the SQL editor.
3. Create the profile photo bucket as described in [`docs/setup/avatars-storage.md`](docs/setup/avatars-storage.md).

### 2. App configuration (`env/*.json`, not included)

The Supabase URL and publishable key are passed at build time with `--dart-define-from-file`. Copy the template and fill it in:

```bash
cp env/example.json env/dev.json
```

| Key | Required | Meaning |
|---|---|---|
| `SUPABASE_URL` | yes | `https://<project-ref>.supabase.co` |
| `SUPABASE_PUBLISHABLE_KEY` | yes | the project's publishable (anon) key |
| `DEMO_EMAIL`, `DEMO_PASSWORD` | no | demo account; without them "Try the demo" is hidden |
| `REVIEW_EMAIL`, `REVIEW_PASSWORD` | no | only used by `tool/create_review_account.dart` |

`env/*.json` files are gitignored (only `env/example.json` is committed). Without a configuration the app opens on a "Missing Supabase configuration" screen.

### 3. Firebase (`google-services.json`, not included)

The Android build applies the Google Services and Crashlytics Gradle plugins, so it needs `android/app/google-services.json`. Create a Firebase project with two Android apps, `com.sureseat.app` (prod) and `com.sureseat.app.dev` (dev), download the file and place it in `android/app/`. [`android/app/google-services.example.json`](android/app/google-services.example.json) shows the expected shape. The file is gitignored.

### 4. Run

```bash
flutter pub get
flutter run --dart-define-from-file=env/dev.json          # dev flavour (default)
flutter build appbundle --flavor prod --dart-define-from-file=env/prod.json
```

### 5. Test

```bash
flutter analyze
flutter test                          # all tests, goldens included (made on Windows)
flutter test --exclude-tags golden    # what CI runs on Linux
```

These need no backend and no secrets. Two more checks run against a real backend and create throwaway `sureseat-test-…@example.com` accounts:

```bash
dart run tool/rls_check.dart                                   # row-level security
flutter test integration_test -d <device-id> --dart-define-from-file=env/dev.json
```

## Project structure

```
lib/
  core/          errors (AppException, guard), logging, formats, pricing, legal
  data/          Tunisian localities and town search
  design/        design tokens, components, debug-only component gallery
  l10n/          ARB files (fr, en, ar) and generated localizations
  models/        Ride, Booking, Conversation, Message, AppUser, RideQuery, RideDraft
  navigation/    go_router configuration and the tab shell
  providers/     AuthController, AppStateProvider
  screens/       17 screens (search, publish, trips, chat, profile, settings...)
  services/      Supabase access, one service per domain
  widgets/       shared widgets (booking sheet, place picker, state views...)
supabase/
  migrations/    numbered schema migrations (RLS, RPCs, lifecycle jobs)
  queries/       reviewed helper queries (checks, verification, moderation)
test/            unit, widget and golden tests, fake backend
integration_test/  two-account checklist on a real device
tool/            RLS check, localities builder, icon and account scripts
```

## Status and roadmap

- **Status:** feature-complete for a first release. Version 1.0.0 is in **closed testing on Google Play** (Tunisia); the public Google Play release is in preparation.
- **Next:** public release on Google Play, then push notifications for booking and chat events, maps for meeting points, and an iOS build (the code only uses iOS-compatible packages).

Legal pages (privacy policy, terms of use, account deletion) in French, English and Arabic: <https://cherif-adam.github.io/sureseat-legal/>

## Data and credits

- **Towns and governorates** (`assets/data/tn_localities.json`): from [GeoNames](https://www.geonames.org/), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); names curated and translated (FR/EN/AR) for SureSeat. Rebuild with `python -I tool/build_localities.py <TN.txt> <alternatenames TN.txt>`.
- **Font**: IBM Plex Sans Arabic, SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).

## License

Copyright (c) 2026 Adam Cherif. All rights reserved. The source is shared for portfolio review only; see [LICENSE](LICENSE).

## Author

**Adam Cherif**, Flutter developer, Kairouan, Tunisia

- GitHub: [@cherif-adam](https://github.com/cherif-adam)
- LinkedIn: [cherif-adem](https://www.linkedin.com/in/adam-cherif-dev/)
