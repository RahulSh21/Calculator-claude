# Calculator — Milestones & Roadmap

Order of work: M0 → M8, then **M12**, then M9 → M11, then M13. (M12 keeps its number; it was moved forward.)

Status legend: ⬜ not started · 🟨 in progress · ✅ done

Each milestone = one feature branch → one Pull Request into `develop` → tagged release when merged to `main`.
Tick the checkboxes in this file as part of each PR so the repo always shows the real progress.

---

## Release plan at a glance

| Release | Milestones | What the user gets |
|---|---|---|
| **v0.1 – Calculator alpha** | M0–M3 | Basic, scientific, converter, all calculator extras incl. voice (English, Hindi, Hinglish) |
| **v0.5 – Vault beta** | M4–M8 | Accounts, encrypted vault, notes, passwords, browser, documents & contacts, protection features |
| **v0.6 – Voice languages** | M12 | More Indian languages for voice input (moved before launch, after M8) |
| **v1.0 – Public launch** | M9–M11 | Paid cloud backup, device transfer, payments, store launch |
| **v2.0 – Secure Chat** | M13 | Telegram inside the vault, disguised notifications, paid message printing |

---

## M0 — Project foundation 🟨
**Branch:** `chore/m0-foundation` · **Tag:** `v0.0.1`

- [ ] Git repo with `main` (releases) and `develop` (integration) branches, branch protection on both
- [x] Flutter project created, package id / bundle id fixed, home-screen name = **"Calculator"** on Android and iOS
- [x] Folder structure as per `docs/ARCHITECTURE.md` §5
- [x] Riverpod, go_router, lint rules (`very_good_analysis` or `flutter_lints` strict), formatter
- [x] GitHub Actions CI: analyze + test + build Android & iOS on every PR
- [x] Environments: `dev`, `staging`, `prod` (flavors / schemes, separate Supabase projects)
- [x] `docs/` committed: ARCHITECTURE.md, MILESTONES.md; plus README, SECURITY.md (stub), CHANGELOG.md
- [x] Conventional Commits + PR template + issue templates

**Done when:** an empty app builds in CI for both platforms and installs as "Calculator".

---

## M1 — Basic & scientific calculator ✅
**Branch:** `feat/m1-calculator` · **Tag:** `v0.0.2`

- [x] Expression parser (tokenizer → shunting-yard / Pratt parser), no `eval`
- [x] Arbitrary-precision decimal engine (0.1 + 0.2 = 0.3)
- [x] Basic keypad: digits, + − × ÷, %, ±, decimal, C/AC, backspace, live preview
- [x] Scientific keypad (landscape + toggle): trig + inverse, hyperbolic, log, ln, powers, roots, n!, 1/x, |x|, π, e, EXP, parentheses
- [x] DEG/RAD, memory keys (MC, MR, M+, M−)
- [x] History (reuse, swipe delete, clear all), copy/paste, haptics
- [x] Number format: Indian (1,00,000) / international (100,000)
- [x] Theme: light / dark / system
- [x] Hidden vault entry hook (long-press "−" and PIN + "−") stubbed but inactive; vault key read from a setting so it can be changed later
- [x] Unit tests ≥ 95% coverage on parser & math engine; widget tests for keypad

**Done when:** all calculator tests pass and no permission prompt or login appears anywhere.

---

## M2 — Unit converter ✅
**Branch:** `feat/m2-converter` · **Tag:** `v0.0.3`

- [x] JSON-driven unit definitions (add units without code changes)
- [x] Length, Area, Volume (litre ↔ US/UK gallon etc.), Weight, Temperature, Speed, Time, Data (1000/1024), Pressure, Energy, Power, Fuel economy, Angle
- [x] Currency with live rates (free API), offline cache, "last updated" label
- [x] Swap, convert-as-you-type, favourites
- [x] Unit tests for every conversion factor

---

## M3 — Calculator extras (Tools tab) 🟨
**Branch:** `feat/m3-tools-*` (one PR per part: finance, programmer-graph, camera-voice, widget) · **Tag:** `v0.1.0` → **Release v0.1 Calculator alpha**

- [x] Financial: EMI/loan + amortization table, GST inclusive/exclusive, discount, tip & bill split, SIP, FD, RD, simple & compound interest
- [x] Everyday: age, date difference / add-subtract days, BMI, percentage change
- [x] Programmer mode: BIN/OCT/DEC/HEX + bitwise AND, OR, XOR, NOT, shifts
- [x] Graphing: up to 3 functions, pinch-zoom, pan, trace
- [x] Camera math: on-device ML Kit text recognition → confirm expression → solve
- [x] Voice input: on-device speech recognition; English, Hindi, Hinglish grammars (numbers, operators, units, "% of", conversions)
- [x] Home-screen widget (Android App Widget + iOS WidgetKit)
- [x] Mic / camera permission asked **only when the user taps the mic / camera button** (calculator features, not vault)
- [x] Golden tests for financial formulas against known bank calculators

**Done when:** internal testers use it as a daily calculator for one week with no crash.

---

## M4 — Accounts & key management (security core) ⬜
**Branch:** `feat/m4-accounts-keys` · **Tag:** `v0.2.0`

- [ ] Supabase project (Mumbai region), Auth: email + password, email OTP, Google, Sign in with Apple
- [ ] Vault setup wizard (only reachable from the hidden entry); this is the **first time** the app shows login, warnings, permissions or plans
- [ ] Master Key generation and 4 wraps (PIN, device key, account password, Recovery Key)
- [ ] Recovery Key shown once, confirmation step, "save as PDF / print"
- [ ] No-backup warning for free users, shown during vault setup
- [ ] Unlock with PIN + vault key (default "−"), biometric unlock, auto-lock, lockout with increasing delays
- [ ] Forgot-PIN flows (same device via email OTP + device key; new device via password or Recovery Key)
- [ ] Device registry + remote sign-out; in-app account deletion
- [ ] FLAG_SECURE (Android); hide & detect screenshots / app-switcher blur (iOS)
- [ ] Crypto round-trip and key-wrap unit tests; SECURITY.md threat model written
- [ ] **External security review of the key design before M9 money flows**

---

## M5 — File vault & private notes ⬜
**Branch:** `feat/m5-vault-notes` · **Tag:** `v0.3.0`

- [ ] Import from gallery, camera, file picker, share sheet; per-file keys; chunked encryption
- [ ] Encrypted filenames, thumbnails, metadata (SQLCipher index)
- [ ] Offer to delete originals from the gallery after import
- [ ] Albums/folders, grid/list, sort, search, multi-select, move, rename, Trash (30-day purge), storage meter
- [ ] Viewers: photo, streaming video, audio, PDF, text; secure export/share via temp file wipe
- [ ] Private notes: rich text, checklists, folders, tags, pin, search, attach vault files
- [ ] Free encrypted export to a user-chosen file (offline backup for free users)

---

## M6 — Password manager & secret browser ⬜
**Branch:** `feat/m6-passwords-browser` · **Tag:** `v0.4.0`

- [ ] Entries with custom fields, TOTP codes, generator, strength meter, clipboard auto-clear (30 s)
- [ ] Android Autofill Service + iOS AutoFill Credential Provider extension
- [ ] Breach check via HIBP k-anonymity API
- [ ] CSV import (Chrome, Bitwarden, LastPass), encrypted export
- [ ] Secret browser: tabs, non-persistent storage, downloads straight into the vault, private bookmarks, tracker blocking

---

## M7 — Documents & contacts vault ⬜
**Branch:** `feat/m7-documents-contacts` · **Tag:** `v0.4.5`

- [ ] Card templates: Aadhaar, PAN, Passport, Driving Licence, Voter ID, Vehicle RC, Insurance, Bank card (last 4 digits default), Custom
- [ ] Front/back scan with edge detection & crop; structured fields; search
- [ ] Expiry reminders (90 / 30 / 7 days) as local notifications with disguised text
- [ ] Present mode (full-screen, brightness boost)
- [ ] **A4 print (Settings toggle, off by default):** real ID-card size (85.6 × 54 mm) front & back on A4, multiple cards per sheet, cut marks, sent straight to the system print dialog, PIN re-entry required, no watermark, no PDF saved
- [ ] Hidden contacts: create, move from phone (and remove from phone), call / SMS / WhatsApp actions

---

## M8 — Protection features ⬜
**Branch:** `feat/m8-protection` · **Tag:** `v0.5.0` → **Release v0.5 Vault beta (TestFlight / Play internal testing)**

- [ ] Intruder selfie after N wrong PINs (time + optional location), alert on next unlock
- [ ] Decoy vault with its own PIN and data; **never synced**, no server trace
- [ ] Shake to close (instant lock → calculator)
- [ ] Optional fake-crash screen on vault entry
- [ ] Activity log (unlocks, failed attempts, prints, exports)

---

## M12 — More voice languages ⬜
**Branch:** `feat/m12-voice-languages` · **Tag:** `v0.6.0` (built right after M8, before payments)

- [ ] Add grammars for Marathi, Bengali, Tamil, Telugu, Gujarati, Kannada, Malayalam, Punjabi (one PR per language is fine)
- [ ] Language auto-detect or picker; fall back to typed input when the device has no recogniser for that language

---

## M9 — Cloud backup, device transfer & payments ⬜
**Branch:** `feat/m9-cloud-payments` · **Tag:** `v0.8.0`

- [ ] RevenueCat with StoreKit 2 + Play Billing; products: Premium Monthly, Premium Yearly, One-time Device Transfer; 7-day trial
- [ ] Paywall shown only inside the vault (never on first launch)
- [ ] End-to-end encrypted backup: incremental, resumable, Wi-Fi-only / charging-only options, background tasks
- [ ] Restore: choose all or selected folders
- [ ] Device transfer via cloud or local Wi-Fi with QR handshake, Android ↔ iOS
- [ ] **Mandatory wipe of old device** after the new device verifies every file (checksums); offline old device is revoked server-side and wipes on next open
- [ ] One active device per account
- [ ] Server-side quota enforcement, RevenueCat webhook → entitlements table

---

## M10 — Settings, hardening & store preparation ⬜
**Branch:** `chore/m10-hardening` · **Tag:** `v0.9.0`

- [ ] Complete Settings screen (calculator settings visible always; vault settings only inside the vault)
- [ ] "Vault key" setting inside the vault: choose − (default), +, ×, ÷, %, = or long-press of any of them; needs PIN to change
- [ ] Certificate pinning, rate limits on auth/OTP, row-level security audit
- [ ] Accessibility pass, performance pass (cold start < 2 s), memory test with 4 GB video
- [ ] Integration tests: backup/restore, PIN reset, device transfer, decoy isolation
- [ ] Privacy policy, terms, DPDP Act 2023 notice, store listing (unique store title + vault clearly described), App Review notes with demo account and test PIN
- [ ] Original app icon (must not copy Apple's or Google's calculator icon)
- [ ] Register the App Group `group.io.github.rahulsh21.calculatorconvertertools` (app + widget extension) in the Apple Developer account before signed iOS builds

---

## M11 — Public launch ⬜
**Tag:** `v1.0.0`

- [ ] Closed beta feedback fixed
- [ ] Submitted to App Store and Google Play, approved, released
- [ ] Crash monitoring live (user data scrubbed), support email & grievance contact live

---

## M13 — Secure Chat (Telegram inside the vault) ⬜
**Branch:** `feat/m13-telegram` · **Tag:** `v2.0.0`

- [ ] Own Telegram `api_id` / `api_hash` registered; name "Secure Chat (Telegram)"; no official Telegram logo use
- [ ] TDLib integration: login with phone + code + 2FA, chat list, chats, media, voice notes, groups, channels, search
- [ ] All TDLib data stored inside the encrypted vault directory
- [ ] Disguised notifications: contact alias / calculator-style / generic, chosen by the user; tap opens the calculator; content only after PIN
- [ ] Android: FCM data push → app builds notification. iOS: Notification Service Extension decrypts Telegram's encrypted push and rewrites it
- [ ] **Paid:** print selected messages / chat (PIN re-entry, no watermark)
- [ ] Report / block, 18+ age rating, misuse policy
