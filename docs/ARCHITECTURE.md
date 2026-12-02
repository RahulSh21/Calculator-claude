# Calculator — Architecture

Version 0.1 · Draft for review · Owner: Rahul

---

## 1. What the app is

A cross-platform (Android + iOS) app installed and shown on the home screen as **"Calculator"**.

- **Public side:** a full calculator (basic, scientific, converter, financial and everyday tools, programmer mode, graphing, camera math, voice input, widget). No login, no permissions at install, no paywall.
- **Hidden side (vault):** an end-to-end encrypted private space for files, notes, passwords, ID documents, hidden contacts and a secret browser, opened by typing a PIN on the keypad and pressing the vault key — **"−" by default**, changeable by the user in vault settings. Later (v2.0) it also hosts **Secure Chat (Telegram)**.
- **Paid services:** encrypted cloud backup, device transfer and (v2.0) printing of messages.
- **Platforms:** Android 8.0+ (API 26) and iOS 15+, one Flutter codebase.
- **Settings:** calculator settings (theme, number format, haptics) are always visible; vault settings appear only inside the vault — vault key, PIN, decoy PIN, biometrics, auto-lock, intruder selfie, shake to close, A4 print toggle, backup, subscription, Recovery Key, devices, delete account, privacy policy, terms.
- **Voice languages (M12)** are built right after the vault (M8), before payments and launch. **Secure Chat (M13, v2.0)** is built only when the owner asks. Secure Chat is a Telegram client only: no WhatsApp cloning, no SMS features.

## 2. Design principles

1. **Looks like a calculator until the vault is set up.** Nothing about the vault (login, warnings, permissions, plans, shake setting) appears before the user starts vault setup.
2. **Zero-knowledge.** The server never holds plaintext or any key that can decrypt user data.
3. **Offline first.** Everything except currency rates, cloud backup, transfer and (later) chat works without internet.
4. **One codebase, clean layers.** Features are independent modules that can ship or be disabled on their own.
5. **Store-policy compliant.** The vault is disclosed in store listings and review notes; all digital purchases go through Apple / Google billing.

## 3. Technology stack

| Area | Choice | Why |
|---|---|---|
| App framework | Flutter (Dart, stable) | One codebase, native performance, strong plugin ecosystem |
| State management | Riverpod | Testable, compile-safe dependency injection |
| Navigation | go_router | Declarative routes, guarded vault routes |
| Local database | SQLCipher (via `sqflite_sqlcipher` or `drift` + SQLCipher) | Encrypted metadata index |
| Crypto | libsodium (`sodium_libs`) | XChaCha20-Poly1305 / AES-256-GCM, Argon2id, audited |
| Secure key storage | Android Keystore (StrongBox if available), iOS Keychain + Secure Enclave | Hardware-backed device key |
| Math | `decimal` / `rational` packages + own parser | Arbitrary precision, no `eval` |
| Currency rates | ExchangeRate-API open access (`open.er-api.com`, no key, daily) | Free, ~160 currencies incl. INR/AED; attribution shown; cached 12 h |
| OCR | Google ML Kit Text Recognition (on-device), via `google_mlkit_text_recognition`; on iOS the ML Kit binaries come through the community Swift package `d-date/google-mlkit-swiftpm` | Camera math, document scan fields; photo deleted right after reading |
| Speech | Platform recognisers via `speech_to_text`, forced on-device (`onDevice: true`) | Voice input, no audio leaves the phone; languages without an offline model fall back to typing |
| Backend | Supabase (Auth, Postgres, Storage, Edge Functions), region **ap-south-1 (Mumbai)** | Row-level security, India data residency, can self-host later |
| Payments | RevenueCat over StoreKit 2 + Google Play Billing | Mandatory store billing, server-side receipts, webhooks |
| Push (later) | FCM (Android), APNs (iOS) | Telegram push registration |
| Chat (v2.0) | TDLib (official Telegram library) | Allowed third-party client API |
| CI/CD | GitHub Actions + fastlane (or Codemagic) | Build, test, sign, upload |
| Crash reporting | Sentry or Firebase Crashlytics with PII scrubbing; **disabled inside vault screens** | Stability without leaking data |

## 4. High-level architecture

```mermaid
flowchart TB
  subgraph Phone["Phone — Calculator app"]
    direction TB
    UI["Presentation (Flutter widgets, Riverpod)"]
    subgraph Public["Public modules"]
      CALC[Basic + Scientific]
      CONV[Converter]
      TOOLS["Tools: financial, everyday,<br/>programmer, graph, camera math, voice"]
      WIDGET[Home-screen widget]
    end
    subgraph Vault["Vault modules (after unlock)"]
      FILES[File vault]
      NOTES[Notes]
      PASS[Password manager]
      BROW[Secret browser]
      DOCS[Documents & contacts]
      PROT[Protection: intruder, decoy, shake]
      CHAT["Secure Chat — Telegram (v2.0)"]
    end
    CORE["Core: crypto, key manager, lock state,<br/>SQLCipher index, encrypted blob store"]
    UI --> Public
    UI --> Vault
    Vault --> CORE
  end

  subgraph Cloud["Backend — Supabase, Mumbai"]
    AUTH[Auth]
    DB[(Postgres + RLS)]
    STORE[(Storage: encrypted blobs)]
    FN[Edge Functions]
  end

  RC[RevenueCat] -->|webhook| FN
  CORE -->|ciphertext only| STORE
  CORE --> AUTH
  CORE --> DB
  CHAT <-->|MTProto| TG[Telegram servers]
  CONV -->|rates| FX[Currency rate API]
```

## 5. Code structure

```
lib/
  main_dev.dart / main_staging.dart / main_prod.dart
  app/                    # app widget, theme, router, flavors
  core/
    crypto/               # key derivation, AEAD, chunked stream cipher
    keys/                 # master key, wraps, recovery key, device key bridge
    lock/                 # lock state machine, auto-lock, lockout, shake detector
    storage/              # SQLCipher DB, encrypted blob store, temp-file wiper
    platform/             # method channels: FLAG_SECURE, screenshot detect, autofill, print
    network/              # Supabase client, cert pinning
    permissions/          # just-in-time permission explainer + request
  features/
    calculator/           # basic + scientific (data / domain / presentation)
    converter/
    tools/                # financial, everyday, programmer, graph, camera_math, voice
    widget/               # home-screen widget sync (last calculation only, never vault data)
    vault_setup/          # wizard: account, PIN, recovery key, warnings, permissions, plan
    auth/
    files/
    notes/
    passwords/
    browser/
    documents/            # ID cards, A4 print
    contacts/
    protection/           # intruder selfie, decoy vault, fake crash
    backup/               # cloud backup, restore, device transfer
    billing/
    settings/
    chat_telegram/        # v2.0
  l10n/                   # en, hi (+ more later)
assets/
  units/units.json        # converter definitions
  voice/grammars/         # en.json, hi.json, hinglish.json, ...
android/  ios/            # native code: autofill service, credential provider,
                          # widget, notification service extension (v2.0)
supabase/
  migrations/  functions/  policies/
docs/
  ARCHITECTURE.md  MILESTONES.md  SCREEN_FLOW.md
test/  integration_test/
```

Each feature follows **data → domain → presentation**: repositories (data) implement interfaces defined in domain; widgets only talk to Riverpod providers.

## 6. App states and the hidden entry

```mermaid
stateDiagram-v2
  [*] --> Calculator
  Calculator --> VaultSetup: long-press "−" (vault not set up)
  VaultSetup --> VaultUnlocked: setup complete
  Calculator --> VaultUnlocked: correct PIN + "−"
  Calculator --> DecoyUnlocked: decoy PIN + "−"
  Calculator --> Calculator: wrong PIN = normal result<br/>(counts toward lockout / intruder selfie)
  VaultUnlocked --> Calculator: app backgrounded / idle timeout / shake
  DecoyUnlocked --> Calculator: app backgrounded / idle timeout / shake
```

- **Vault key:** "−" by default. Inside the vault, Settings → Vault key lets the user pick another key (+, ×, ÷, %, =) or a long-press of a key; changing it needs the PIN. The setup gesture uses the same key.
- Typing the PIN then "−" looks like the start of a normal subtraction, so a wrong PIN simply leaves "1234 −" on screen waiting for the next number; the PIN check runs on the raw keypad input in parallel, using a constant-time comparison against a stored Argon2id hash.
- The vault-setup gesture is documented in the store description and App Review notes.

### Vault setup wizard (first time any vault UI appears)
1. Short intro: what the vault is, that data is encrypted and only the user can unlock it
2. Create account (email + password, or Google / Apple) and verify by email OTP
3. Create vault PIN (4–8 digits) and optional biometrics
4. Show **Recovery Key** once, require confirmation, offer PDF/print
5. **Warnings:** free plan has no cloud backup (losing the phone = losing the vault unless the user exports); losing both password and Recovery Key = cloud data unrecoverable
6. Optional features with explanation, each asking its permission only if turned on: photo/media access, camera (import + intruder selfie), notifications (document expiry), contacts (move contacts), location (intruder selfie), shake to close, decoy vault
7. Plans: continue free or start Premium trial

## 7. Security architecture

### 7.1 Key hierarchy

```mermaid
flowchart TB
  PIN["Vault PIN"] -->|Argon2id| KPIN[PIN key]
  PWD["Account password"] -->|Argon2id, separate salt| KPWD[Password key]
  RK["Recovery Key (24 chars)"] -->|Argon2id| KRK[Recovery key]
  DEV["Device key<br/>(Keystore / Secure Enclave, non-exportable)"]

  MK(("Master Key<br/>256-bit random"))
  KPIN -. wraps .-> MK
  DEV -. wraps .-> MK
  KPWD -. wraps .-> MK
  KRK -. wraps .-> MK

  MK -->|HKDF| KDB[DB key → SQLCipher]
  MK -->|wraps| FK["Per-file keys"]
  FK --> BLOB["Encrypted file chunks"]

  KPWD -. "wrap uploaded" .-> SRV[(Server)]
  KRK -. "wrap uploaded" .-> SRV
```

- Only the **password wrap** and **Recovery Key wrap** are stored on the server. PIN wrap and device wrap never leave the phone.
- The decoy vault has its **own, separate Master Key**, its own DB and blob folder, and is **never synced**. Nothing on the server reveals that it exists.

### 7.2 Encrypted file format

```
[magic "CVLT"][version][file-id][wrapped file key][chunk size]
[chunk 0: nonce | ciphertext | tag] [chunk 1 ...] ... [final chunk flag]
```
- XChaCha20-Poly1305 secretstream (or AES-256-GCM per chunk) with 1 MB chunks → videos stream-decrypt during playback, random seek supported.
- Filenames, MIME types, sizes, thumbnails live only in the encrypted SQLCipher index.

### 7.3 Unlock and reset flows

| Situation | How MK is recovered |
|---|---|
| Normal unlock | PIN → PIN key → unwrap MK |
| Biometric unlock | Biometric prompt → device key → unwrap MK |
| Forgot PIN, same phone | Email OTP (+ biometric if enabled) → device key → MK → set new PIN, re-wrap |
| New phone / reinstall | Log in → download password wrap → password → MK (or Recovery Key) → set new PIN |
| Forgot account password | Email reset restores the **account**; vault data needs the Recovery Key |
| Lost password **and** Recovery Key | Cloud data unrecoverable (by design) |

### 7.4 Platform protections
- Android: `FLAG_SECURE` on all vault windows (blocks screenshots, recording, recents preview).
- iOS: screenshots cannot be blocked, so vault content is placed in a secure layer that appears blank in screenshots and recordings; screenshot events are detected and logged; blur overlay in the app switcher.
- Lockout: 5 wrong PINs → 30 s, then 1 m, 5 m, 15 m, 1 h.
- Clipboard auto-clear for passwords (30 s); temp decrypted files wiped after export/print.
- Vault directories excluded from iCloud / Android auto-backup.
- Certificate pinning for the Supabase API; no analytics SDK in vault screens.

## 8. Backend design (Supabase)

### 8.1 Tables (all with row-level security: `user_id = auth.uid()`)

| Table | Key columns | Notes |
|---|---|---|
| `profiles` | user_id, created_at, locale | No vault content |
| `devices` | device_id, user_id, platform, last_seen, status (`active` / `revoked` / `wipe_pending`) | One active device per account |
| `key_wraps` | user_id, type (`password` / `recovery`), wrapped_mk, salt, kdf_params, version | Ciphertext only |
| `backup_manifests` | user_id, snapshot_id, encrypted_manifest, created_at, size | Manifest itself is encrypted |
| `backup_objects` | user_id, object_id, storage_path, size, sha256 | Points to encrypted blobs |
| `entitlements` | user_id, product, status, expires_at, quota_bytes | Written only by the RevenueCat webhook |
| `transfer_sessions` | id, user_id, from_device, to_device, status, verified_at | Drives mandatory wipe |
| `audit_events` | user_id, type, at | Security events only (login, revoke, transfer), no content |

### 8.2 Storage
- Bucket `vault-backups/{user_id}/...` holds encrypted chunks only. Policies deny any cross-user access.

### 8.3 Edge Functions
- `revenuecat-webhook` → update `entitlements`
- `enforce-quota` → reject uploads beyond plan quota
- `device-revoke` → mark device revoked / wipe pending
- `transfer-complete` → verify checksums report from new device, mark old device for wipe
- `delete-account` → remove all rows and blobs

## 9. Cloud backup and device transfer

```mermaid
sequenceDiagram
  participant Old as Old phone
  participant S as Server
  participant New as New phone
  New->>S: Log in (email/OTP or Google/Apple)
  Old->>New: QR handshake (local Wi-Fi) or use cloud snapshot
  Old->>S: Upload latest encrypted snapshot (if cloud route)
  New->>S: Download wrap, unlock MK with password / Recovery Key
  New->>S: Download encrypted objects (or receive over Wi-Fi)
  New->>New: Verify every object (SHA-256) and decrypt test
  New->>S: transfer-complete (all checksums OK)
  S->>Old: Status = wipe_pending, session revoked
  Old->>Old: Wipe vault data and keys (now, or on next open if offline)
```

- **Backup:** incremental (only changed objects), resumable uploads, Wi-Fi-only and charging-only options, background scheduling (WorkManager / BGTaskScheduler).
- **No multi-device sync.** One active device per account; transfer moves the vault.
- **Decoy vault is excluded** from backup and transfer.
- **Free users:** can create an encrypted export file and store it themselves.

## 10. Plans and billing

| | Free | Premium (monthly / yearly) | One-time Device Transfer |
|---|---|---|---|
| Calculator, scientific, converter, all tools | ✅ | ✅ | — |
| Local vault | 1 GB | Unlimited | — |
| Notes, passwords, documents, contacts | Limited counts | Unlimited | — |
| Intruder selfie, decoy vault, browser downloads | — | ✅ | — |
| Encrypted cloud backup | — | ✅ (50 GB) | — |
| Device transfer | — | ✅ | ✅ (single use) |
| Print messages (v2.0) | — | ✅ | — |

- Products are configured in RevenueCat; prices change without app updates. 7-day free trial. Restore purchases. Paywall only inside the vault.
- Exact limits are placeholders; tune before launch.

## 11. Documents vault and A4 printing
- Card templates with structured fields, front/back scans, expiry reminders (notification text disguised, e.g. "Calculator: reminder").
- **A4 print** is controlled by a Settings toggle (default off). When on, cards render at real ID-1 size (85.6 × 54 mm) with front and back, several cards per A4 page, cut marks. Printing requires PIN re-entry and goes directly to the OS print dialog (`printing` package / `PrintManager` / `UIPrintInteractionController`) without saving a PDF. No watermark.

## 12. Voice input
- Uses the phone's speech recogniser, on-device where available; audio never goes to our server.
- Recognised text → language grammar → normalised expression (e.g. "ढाई सौ लीटर को गैलन में" → `250 L → gal`).
- **Launch (v0.1): English, Hindi, Hinglish.** Grammars live in `assets/voice/grammars/*.json` behind a `VoiceGrammar` interface.
- **M12 (v0.6, after M8):** more Indian languages, each added as a grammar file + tests. If the phone has no recogniser for a language, the mic button explains and falls back to typing.

## 13. Permissions (just-in-time)

| Permission | Asked when | Module |
|---|---|---|
| Internet | Install (no prompt) | Currency rates, backend |
| Microphone | User taps mic in calculator | Voice input |
| Camera | User taps camera math | Camera math |
| Photos / media | Turned on during vault setup, or first import | File vault |
| Camera (vault) | Turned on during vault setup | Import, scans, intruder selfie |
| Notifications | Turned on during vault setup | Expiry reminders, backup status, chat |
| Contacts | First "move contact from phone" | Hidden contacts |
| Location (optional) | Turned on in intruder selfie setup | Intruder selfie |
| Biometrics | Vault setup | Unlock |

No permission prompt appears on first launch.

## 14. Secure Chat — Telegram (v2.0)
- Third-party Telegram client using **TDLib** with our own `api_id`; named "Secure Chat (Telegram)", no official logo.
- TDLib database and files stored inside the encrypted vault directory, keyed from MK.
- **Disguised notifications:**
  - Android: Telegram push via FCM data message → app builds the notification itself.
  - iOS: Notification Service Extension decrypts Telegram's encrypted push and replaces the text.
  - Styles: contact alias ("Rohan is remembering you"), calculator style ("Calculator: you have a pending calculation"), or generic ("Reminder"). Tapping opens the calculator; content only after PIN.
- Paid: print selected messages (PIN re-entry, no watermark).
- Compliance: report/block, 18+ rating, misuse policy; IT Rules 2021 duties reviewed before launch.

## 15. Compliance and store policy
- **Apple 2.3.1 / Google deceptive-behaviour policies:** vault and its entry gesture disclosed in store description and review notes with a demo account and test PIN.
- **Naming:** home-screen label "Calculator"; store title must be unique (e.g. "Calculator – Converter & Tools"); original icon, not copying Apple or Google calculators.
- **Billing:** all digital services through Apple / Google billing.
- **Sign in with Apple** offered alongside Google on iOS; in-app account deletion on both.
- **India:** DPDP Act 2023 privacy notice and consent; data hosted in Mumbai; CERT-In incident reporting process; grievance contact.

## 16. Threat model (summary — details in SECURITY.md)
- **Protects against:** someone casually using or searching the phone, phone theft (data encrypted at rest), server breach (server only has ciphertext and wrapped keys), network interception (TLS + pinning).
- **Does not protect against:** a compromised / rooted phone with malware while the vault is open, someone photographing the screen with another camera, a user who shares their PIN, forced unlock (decoy vault reduces this risk).

## 17. Testing and quality
- Unit: parser, decimal math, conversions, financial formulas, crypto round-trips, key wraps.
- Widget: keypad, hidden entry, setup wizard.
- Integration: backup/restore, device transfer + wipe, PIN reset, decoy isolation, lockout.
- Performance: cold start < 2 s, 60 fps keypad, 4 GB video import and streaming.
- Security: dependency scanning in CI, external review of §7 before taking payments.

## 18. Git workflow
- Branches: `main` (released), `develop` (integration), `feat/*`, `fix/*`, `chore/*`.
- One PR per milestone (or per sub-feature for big milestones), CI must pass, update `MILESTONES.md` checkboxes and `CHANGELOG.md` in the same PR.
- Tags follow `MILESTONES.md` (`v0.0.1` … `v1.0.0` … `v2.0.0`), semantic versioning.
- Secrets (Supabase keys, RevenueCat keys, Telegram api_hash, signing keys) never committed; use GitHub Actions secrets and local `.env` files in `.gitignore`.
