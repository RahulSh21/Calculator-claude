# Calculator

A cross-platform Flutter app (Android 8.0+ / iOS 15+) shown on the home screen as **Calculator**.

- **Public side:** a full calculator, converter and tools. No login, no permission prompts at install, no paywall.
- **Hidden side:** an end-to-end encrypted vault, set up and opened from the keypad.

The design is in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) and the roadmap in [`docs/MILESTONES.md`](docs/MILESTONES.md). Those two files are the source of truth.

## Requirements

- Flutter **3.50.1** (stable), Dart 3.14
- Android: Android Studio / Android SDK, JDK 21 (the build tools need it; the app targets Java 17)
- iOS: Xcode 26+, CocoaPods

## Flavors

| Flavor | Entry point | Android app id / iOS bundle id | Home-screen name |
|---|---|---|---|
| `dev` | `lib/main_dev.dart` | `io.github.rahulsh21.calculatorconvertertools.dev` | Calculator Dev |
| `staging` | `lib/main_staging.dart` | `io.github.rahulsh21.calculatorconvertertools.staging` | Calculator Stg |
| `prod` | `lib/main_prod.dart` | `io.github.rahulsh21.calculatorconvertertools` | **Calculator** |

Each flavor talks to its own Supabase project. On iOS each flavor is an Xcode scheme (`dev`, `staging`, `prod`) with `Debug-*`, `Profile-*`, `Release-*` configurations.

## Secrets / environment

Nothing secret is committed. Copy the example file for the flavor you use and fill it in:

```bash
cp env/dev.example.json env/dev.json
```

`env/*.json` is git-ignored. CI reads the same values from GitHub Actions secrets.

## Run

```bash
flutter pub get
```

```bash
flutter run --flavor dev -t lib/main_dev.dart --dart-define-from-file=env/dev.json
```

The `--dart-define-from-file` flag is optional until the backend arrives (M4).

## Test and analyze

```bash
dart format --set-exit-if-changed lib test integration_test
```

```bash
flutter analyze --fatal-infos
```

```bash
flutter test --coverage
```

```bash
flutter test integration_test --flavor dev
```

## Build

```bash
flutter build apk --release --flavor prod -t lib/main_prod.dart
```

```bash
flutter build ios --release --flavor prod -t lib/main_prod.dart
```

Release signing (Android keystore, Apple certificates) and store upload via fastlane are added before launch (M10).

## Project layout

```
lib/
  main_dev.dart / main_staging.dart / main_prod.dart
  app/        app widget, theme, router, flavors
  core/       crypto, keys, lock, storage, platform, network, permissions
  features/   one folder per feature: data / domain / presentation
  l10n/       en, hi (.arb); generated code goes to l10n/gen (git-ignored)
assets/       units, voice grammars
supabase/     migrations, functions, policies
docs/         ARCHITECTURE.md, MILESTONES.md, SCREEN_FLOW.md
```

## Git workflow

- `main` = released, `develop` = integration, work on `feat/*`, `fix/*`, `chore/*`.
- One PR per milestone into `develop`; CI must pass; PR titles and commits use [Conventional Commits](https://www.conventionalcommits.org).
- Each PR ticks its boxes in `docs/MILESTONES.md` and updates `CHANGELOG.md`.
- Releases are tagged on `main` (`v0.0.1`, `v0.0.2`, …).

## Release steps

1. Merge `develop` into `main` through a PR once a milestone is approved.
2. Bump `version:` in `pubspec.yaml` to the milestone tag.
3. Tag `main` (`git tag v0.0.x && git push --tags`).
