# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org) with the tags listed in `docs/MILESTONES.md`.

## [Unreleased]

## [0.1.0] — v0.1 Calculator alpha (M3: tools, camera, voice, widget)

### Added — M3d Home-screen widget
- Android App Widget and iOS WidgetKit widget (small and medium) showing the last calculation; tap opens the calculator. Updates after every calculation, when history is cleared and when the number format changes. Calculator data only, never vault data.
- iOS: `CalculatorWidget` extension target (one build configuration per flavor, embedded before Flutter's Thin Binary phase) and an App Group shared with the app.

### Changed
- Android CI builds use JDK 21 (lint in AGP 9 needs it).
- M12 (more voice languages) moved forward: it is now built right after M8, before payments, and tagged v0.6.0.

### Added — M3c Camera math and voice input
- Mic button: say a calculation or a conversion in English, Hindi or Hinglish ("twelve times five", "ढाई सौ लीटर को गैलन में", "500 ka 20 pratishat"); preview, then use it in the calculator or open the converter. Speech recognition is forced on-device, so no audio leaves the phone; languages without an offline model explain and suggest typing.
- Voice grammars are JSON (`assets/voice/grammars/en.json`, `hi.json`, `hinglish.json`): numbers (incl. all Hindi 0–99, lakh, crore, डेढ़, ढाई, सवा, साढ़े, पौने), operators, percent, units and currencies. New languages need only a new file.
- Camera button: photo → on-device text recognition (ML Kit) → pick / edit the expression → use. Fixes common OCR slips (x→×, O→0, l→1), skips question labels and "= ?"; the photo is deleted after reading.
- Camera and microphone permissions are asked only when those buttons are tapped (Android RECORD_AUDIO; iOS usage texts).

### Added — M3b Programmer mode and graphing
- Programmer: HEX / DEC / OCT / BIN shown together (tap one to type in it), 8/16/32/64-bit words, signed (two's complement) or unsigned, AND, OR, XOR, NOT, <<, >> (arithmetic when signed), + − × ÷ MOD with wrap-around like a CPU register.
- Graph: up to 3 functions of x (e.g. `x^2 − 2x + 1`, `sin(x)`, `sqrt(x)`), pinch to zoom, drag to pan, touch-and-hold to trace values, DEG/RAD, reset view; asymptotes (e.g. `tan(x)`) aren't joined.
- The expression parser understands the graph variable `x`; plotting uses a fast double evaluator over the same expression tree.

### Added — M3a Tools tab: money and everyday
- Tools tab (third tab) with 12 tools; inputs are remembered between runs (dates of birth are never saved).
- Money: loan EMI with yearly / monthly repayment schedule, GST add / remove with CGST + SGST and quick rates, discount (+ extra discount), tip & split, SIP, fixed deposit (any compounding, years + months), recurring deposit (quarterly compounding), simple / compound interest.
- Everyday: exact age and days to next birthday (29 Feb handled), days between dates and add / subtract days, BMI with WHO categories, % change.
- Golden tests against published calculator results (e.g. ₹10 L at 8.5% for 20 y → ₹8,678.23 EMI; ₹5,000/month SIP at 12% for 10 y → ₹11,61,695.38; ₹1 L FD at 7% quarterly → ₹1,07,185.90), re-derived with 50-digit Python.
- Money amounts use the chosen number format with two decimals.

## [0.0.3] — M2 Unit converter

### Changed
- CI skips docs-only changes and no longer re-runs on merges into `develop`.
- `tool/local_ci.sh` runs the CI checks locally (`--ios` adds an unsigned iOS build).

### Added
- Converter tab next to Calculator (bottom bar in portrait, side rail in landscape); each tab keeps its state.
- 13 categories, 117 units defined in `assets/units/units.json` (add units without code changes): length, area (incl. guntha, cent), volume (US / UK gallons), weight (incl. tola, quintal), temperature, speed, time, data (1000 and 1024), pressure, energy, power (incl. AC tonnage), fuel economy (km/L, L/100 km, mpg US / UK), angle.
- Exact conversions: factors are exact decimals or fractions (°F uses 5/9), so 212 °F = 100 °C exactly.
- Currency with live rates from ExchangeRate-API (no key), cached for offline use and refreshed when older than 12 hours; "Rates updated …" / "Offline — rates from …" label and attribution.
- Convert as you type, swap (carries the result over), unit picker with search, all-units list, favourite pairs as chips, long-press to copy.
- Every unit is checked against an independent equivalence (e.g. 1 acre = 43,560 ft²); CI coverage gate for the converter domain (≥ 95%).
- Android release builds declare the INTERNET permission (install-time, no prompt).

### Added
- `docs/SCREEN_FLOW.md`: every screen and what you tap to move between them.
- PR titles are fixed automatically from the branch name; work branches opened against `main` are rejected.

### Removed
- `docs/PROMPT.md` (its remaining requirements moved into ARCHITECTURE.md §1).

## [0.0.2] — M1 Basic & scientific calculator

### Added
- Own expression engine: tokens → Pratt parser → evaluator. No `eval`.
- Exact rational arithmetic (`0.1 + 0.2 = 0.3`, `1 ÷ 3 × 3 = 1`); irrational results computed to 60 digits and kept to 34 significant digits. Exact answers wherever they exist (`√(9/4)`, `sin 30°`, `log 1000`, `(−8)^(1/3)`).
- Basic keypad: digits, + − × ÷, %, ±, decimal, smart parentheses, C/AC, backspace (long-press clears), live preview.
- Scientific keys (toggle in portrait, always in landscape): sin/cos/tan and inverses, hyperbolic and inverses (2nd / hyp), ln, log, eˣ, 10ˣ, xʸ, ʸ√x, √, ∛, x², x³, x!, 1/x, |x|, π, e, EXP, DEG/RAD, MC/MR/M+/M−.
- ± makes a closed, editable negative number: `5 ±` → `(−5)`, then typing continues inside it.
- Percent like a desk calculator (`200 + 10% = 220`).
- History of the last 100 results: tap to reuse, swipe to delete with undo, clear all, long-press to copy.
- Copy / paste from the display (long-press); pasted text accepts `*`, `/`, `x`, `sqrt(`, grouping commas.
- Indian (12,34,567) and international (1,234,567) number format, defaulting to Indian on devices set to India.
- Settings: theme (system / light / dark), number format, key vibration.
- Hidden vault entry hook stubbed: PIN + vault key and long-press of the vault key reach an inactive hook; the vault key is read from storage (default "−").
- English and Hindi strings, screen-reader labels for every key, layout tested from 320×568 to tablets and at 2× text size.
- CI coverage gate: parser and math engine must stay ≥ 95% (currently 99.6%).

### Fixed
- Hindi-locale crash: Material localizations now come from `material_ui`.

## [0.0.1] — M0 Project foundation

### Added
- Flutter project (Android API 26+, iOS 15+) installed as **Calculator**; app id `io.github.rahulsh21.calculatorconvertertools`.
- `dev`, `staging`, `prod` flavors: Android product flavors, iOS schemes and per-flavor build configurations, `main_<flavor>.dart` entry points, env files for separate Supabase projects.
- Riverpod, go_router, English + Hindi localization scaffold, light / dark / system theme.
- Folder structure from `docs/ARCHITECTURE.md` §5.
- `very_good_analysis` lints with strict analyzer modes; `dart format` enforced in CI.
- GitHub Actions CI: PR-title check, format, analyze, tests with coverage, Android builds for every flavor and an unsigned iOS prod build, both checking the home-screen name.
- Docs: README, SECURITY.md stub, CHANGELOG, PR and issue templates.
