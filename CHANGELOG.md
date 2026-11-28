# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org) with the tags listed in `docs/MILESTONES.md`.

## [Unreleased]

## [0.0.1] — M0 Project foundation

### Added
- Flutter project (Android API 26+, iOS 15+) installed as **Calculator**; app id `io.github.rahulsh21.calculatorconvertertools`.
- `dev`, `staging`, `prod` flavors: Android product flavors, iOS schemes and per-flavor build configurations, `main_<flavor>.dart` entry points, env files for separate Supabase projects.
- Riverpod, go_router, English + Hindi localization scaffold, light / dark / system theme.
- Folder structure from `docs/ARCHITECTURE.md` §5.
- `very_good_analysis` lints with strict analyzer modes; `dart format` enforced in CI.
- GitHub Actions CI: PR-title check, format, analyze, tests with coverage, Android builds for every flavor and an unsigned iOS prod build, both checking the home-screen name.
- Docs: README, SECURITY.md stub, CHANGELOG, PR and issue templates.
