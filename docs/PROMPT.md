# Master build prompt — Calculator

Paste this into Claude Code (or another AI coding agent) at the root of the Git repo. Keep `docs/ARCHITECTURE.md` and `docs/MILESTONES.md` in the repo before starting.

---

```
You are a senior Flutter engineer and security architect working in this Git repository.

## Read first
1. Read docs/ARCHITECTURE.md and docs/MILESTONES.md completely. They are the source of truth.
   If anything in this prompt conflicts with them, stop and ask me.
2. Work milestone by milestone (M0 → M11 for v1.0; M12 and M13 are later releases).
3. For each milestone:
   - create the branch named in MILESTONES.md from `develop`
   - implement every checkbox, with tests
   - tick the checkboxes in MILESTONES.md and update CHANGELOG.md
   - use Conventional Commits; open one PR into `develop`; CI must pass
   - give me a short summary (what was built, what to test, open questions) and WAIT for my approval before the next milestone
4. Never commit secrets. Use .env files (git-ignored) and GitHub Actions secrets.

## Product summary
A cross-platform Flutter app (Android 8.0+ / API 26+, iOS 15+) shown on the home screen as
"Calculator" on both platforms (no other name, no icon switching). Store title must be unique,
e.g. "Calculator – Converter & Tools". Original icon (do not copy Apple's or Google's).

Public side: full calculator with no login, no permission prompts at install and no paywall.
Hidden side: an end-to-end encrypted vault opened by typing the PIN on the keypad and pressing the vault key,
"−" by default (wrong PIN just looks like a normal subtraction). First-time vault setup is
started by long-pressing "−". Inside the vault, Settings → "Vault key" lets the user choose
another key (+, ×, ÷, %, =) or a long-press; changing it requires the PIN. Everything vault-related — login,
warnings, permissions, plans, shake setting, decoy, intruder selfie — appears ONLY during or after vault setup.

## Stack (details in ARCHITECTURE.md §3)
Flutter + Riverpod + go_router, clean architecture (data / domain / presentation),
SQLCipher, libsodium (XChaCha20-Poly1305 / AES-256-GCM, Argon2id), Android Keystore / iOS
Secure Enclave, ML Kit OCR, speech_to_text, Supabase (Mumbai region) for Auth/Postgres/Storage/
Edge Functions, RevenueCat over StoreKit 2 + Play Billing, GitHub Actions + fastlane.
Light / dark / system theme. Localization: English and Hindi.

## Modules
A. Basic calculator — own parser (no eval), arbitrary precision (0.1+0.2=0.3), live preview,
   history, copy/paste, haptics, Indian / international number format.
B. Scientific — landscape or toggle; trig + inverse, hyperbolic, log, ln, powers, roots, n!,
   1/x, |x|, π, e, EXP, parentheses, DEG/RAD, MC/MR/M+/M−.
C. Converter — JSON-driven units: length, area, volume (litre ↔ US/UK gallon…), weight,
   temperature, speed, time, data (1000/1024), pressure, energy, power, fuel economy, angle,
   currency (free live API, cached, "last updated"). Swap, convert as you type, favourites.
D. Calculator extras (Tools tab) — EMI/loan + amortization, GST incl/excl, discount, tip & split,
   SIP, FD, RD, simple/compound interest; age, date difference, BMI, % change; programmer mode
   (BIN/OCT/DEC/HEX + bitwise); graphing (3 functions, zoom, pan, trace); camera math (ML Kit
   on-device, confirm then solve); voice input (on-device recogniser; grammars for English,
   Hindi and Hinglish in assets/voice/grammars behind a VoiceGrammar interface so more
   languages can be added later); home-screen widget (Android + iOS WidgetKit).
   Mic and camera permissions are asked only when the user taps those buttons.
E. Accounts & keys — vault setup wizard exactly as ARCHITECTURE.md §6; email + password,
   email OTP, Google, Sign in with Apple; Master Key with 4 wraps (PIN, device key, account
   password, Recovery Key shown once); forgot-PIN flows as §7.3; lockout; biometrics; auto-lock;
   one active device per account; remote sign-out; in-app account deletion; FLAG_SECURE on
   Android, hide-and-detect screenshots + app-switcher blur on iOS. Warn during vault setup that
   the free plan has no cloud backup and that losing both password and Recovery Key means cloud
   data cannot be recovered.
F. File vault — any file type from gallery/camera/files/share sheet; per-file keys; 1 MB
   chunked encryption with streaming video playback; encrypted names/thumbnails/metadata;
   offer to delete originals; albums, sort, search, multi-select, Trash (30 days), storage meter;
   viewers for photo, video, audio, PDF, text; secure export via wiped temp file; free
   encrypted export file for offline backup.
G. Private notes — rich text, checklists, folders, tags, pin, search, attach vault files.
H. Password manager — custom fields, TOTP, generator, strength meter, clipboard clear after
   30 s, Android Autofill Service, iOS AutoFill Credential Provider, HIBP k-anonymity breach
   check, CSV import (Chrome/Bitwarden/LastPass), encrypted export.
I. Secret browser — tabs, non-persistent data store, downloads straight into vault, private
   bookmarks, tracker blocking.
J. Documents & contacts — card templates (Aadhaar, PAN, Passport, DL, Voter ID, RC, Insurance,
   Bank card with last 4 digits by default, Custom); front/back scan with edge detection;
   structured fields; expiry reminders (90/30/7 days, disguised notification text); present mode.
   A4 PRINT: Settings toggle, OFF by default. When ON, print cards at real ID-1 size
   (85.6 × 54 mm), front and back, several per A4 sheet with cut marks, straight to the system
   print dialog, PIN re-entry required, NO watermark, no PDF saved.
   Hidden contacts: create, move from phone (and remove from phone), call/SMS/WhatsApp actions.
K. Protection — intruder selfie after N wrong PINs (time + optional location, alert on next
   unlock); decoy vault with its own Master Key, DB and storage that is NEVER synced and leaves
   no server trace; shake to close; optional fake-crash screen; activity log.
L. Cloud backup, device transfer & payments (PAID) — zero-knowledge encrypted backup,
   incremental + resumable, Wi-Fi-only / charging-only, background tasks; restore all or
   selected folders. Device transfer via cloud or local Wi-Fi QR handshake (Android ↔ iOS).
   MANDATORY wipe of the old device after the new device verifies every object by SHA-256;
   an offline old device is revoked server-side and wipes on next open. No multi-device sync.
   Plans via RevenueCat: Free, Premium Monthly/Yearly (7-day trial), one-time Device Transfer.
   Paywall only inside the vault. Server-side quota enforcement and webhook-driven
   entitlements. Backend schema, RLS and Edge Functions exactly as ARCHITECTURE.md §8.
Settings — calculator settings always visible; vault settings only inside the vault (vault key, PIN,
   decoy PIN, biometrics, auto-lock, intruder selfie, shake to close, A4 print toggle, backup,
   subscription, Recovery Key, devices, delete account, privacy policy, terms).

## Later releases (do NOT build until I say so)
M12 (v1.1): extra voice languages — Marathi, Bengali, Tamil, Telugu, Gujarati, Kannada,
   Malayalam, Punjabi.
M13 (v2.0): Secure Chat (Telegram) using TDLib with our own api_id, named
   "Secure Chat (Telegram)", data inside the encrypted vault, disguised notifications
   (contact alias / calculator style / generic; FCM data push on Android, Notification Service
   Extension on iOS), paid printing of selected messages with PIN re-entry and no watermark,
   report/block, 18+ rating. No WhatsApp cloning and no SMS features.

## Non-functional
Cold start < 2 s, 60 fps keypad, handles a 4 GB video. No analytics/ads in vault screens;
crash reports scrub all user data. Certificate pinning, auth/OTP rate limits, RLS audit.
Accessibility (screen-reader labels, dynamic type, contrast). Tests as listed per milestone.

## Store and compliance deliverables (M10)
Store listing that clearly describes the vault and the long-press "−" setup gesture, App
Review notes with demo account and test PIN (Apple 2.3.1), privacy policy and terms,
DPDP Act 2023 notice, SECURITY.md threat model, README with setup/build/release steps.

Start with M0 now.
```
