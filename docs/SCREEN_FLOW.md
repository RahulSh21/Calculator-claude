# Calculator — Screen Flow

Every screen in the app and what you tap to move between them. Arrows are labelled with the action. Solid boxes are built; dashed boxes are planned (milestone in brackets). Update this file in the same PR whenever a screen or route is added.

Legend: 🟢 built · ⚪ planned · 🔒 inside the vault (only after unlock)

---

## 1. Whole app at a glance

```mermaid
flowchart LR
  classDef built fill:#e6f4ea,stroke:#2e7d32,color:#1b1b1b
  classDef planned fill:#f5f5f5,stroke:#9e9e9e,stroke-dasharray:4 3,color:#555
  classDef vault fill:#fff3e0,stroke:#ef6c00,stroke-dasharray:4 3,color:#555

  subgraph PUBLIC["Public side — looks like a normal calculator"]
    direction TB
    CALC["Calculator<br/>basic + scientific"]:::built
    HIST["History"]:::built
    SET["Settings<br/>(calculator only)"]:::built
    CONV["Converter"]:::built
    TOOLS["Tools"]:::built
  end

  subgraph HIDDEN["Hidden side — vault"]
    direction TB
    SETUP["Vault setup wizard (M4)"]:::vault
    VHOME["🔒 Vault home (M4–M8)"]:::vault
  end

  CALC -- "history icon" --> HIST
  HIST -- "tap a calculation / back" --> CALC
  CALC -- "⋮ → Settings" --> SET
  SET -- "back" --> CALC
  CALC <-->|"bottom tab"| CONV
  CALC <-->|"bottom tab"| TOOLS
  CALC -- "long-press vault key '−'<br/>(no vault yet)" --> SETUP
  CALC -- "PIN + vault key" --> VHOME
  SETUP -- "finish" --> VHOME
  VHOME -- "lock / app hidden / idle / shake" --> CALC
```

The vault key is **"−"** by default and can be changed inside the vault (M10). A wrong PIN just looks like a subtraction (`1234 −`) and stays on the Calculator.

---

## 2. Public side

```mermaid
flowchart TB
  classDef built fill:#e6f4ea,stroke:#2e7d32,color:#1b1b1b
  classDef planned fill:#f5f5f5,stroke:#9e9e9e,stroke-dasharray:4 3,color:#555
  classDef overlay fill:#e3f2fd,stroke:#1565c0,color:#1b1b1b

  CALC["Calculator<br/>display · basic keys"]:::built
  SCI["Scientific keys<br/>(portrait toggle · always in landscape)"]:::built
  CLIP["Copy / Paste menu"]:::overlay
  HIST["History"]:::built
  CLEAR["Clear history? dialog"]:::overlay
  UNDO["'Deleted — Undo' snackbar"]:::overlay
  SET["Settings<br/>theme · number format · vibration"]:::built

  CONV["Converter<br/>categories · from/to · swap · favourites"]:::built
  PICK["Unit picker<br/>search"]:::overlay
  CUR["Currency<br/>live rates · 'last updated'"]:::built
  TOOLS["Tools tab<br/>list of tools"]:::built
  FIN["Money: EMI + schedule, GST, discount,<br/>tip, SIP, FD, RD, interest"]:::built
  EVERY["Everyday: age, dates, BMI, % change"]:::built
  DATEPICK["Date picker"]:::overlay
  PROG["Programmer: BIN/OCT/DEC/HEX, bitwise"]:::built
  GRAPH["Graph: up to 3 functions<br/>pinch · pan · trace"]:::built
  CAM["Camera math: photo → check / edit<br/>expression → use"]:::built
  VOICE["Voice input: English / हिन्दी / Hinglish<br/>speak → preview → use"]:::built
  WIDGET["Home-screen widget<br/>last calculation"]:::built

  CALC -- "Σ icon" --> SCI
  SCI -- "Σ icon" --> CALC
  CALC -- "long-press display" --> CLIP
  CLIP -- "Copy / Paste" --> CALC
  CALC -- "history icon" --> HIST
  HIST -- "tap a row (reuse)" --> CALC
  HIST -- "swipe a row" --> UNDO
  HIST -- "bin icon" --> CLEAR
  CLEAR -- "Clear / Cancel" --> HIST
  CALC -- "⋮ → Settings" --> SET
  SET -- "back" --> CALC

  CALC <-->|"Converter tab"| CONV
  CONV -- "Currency chip" --> CUR
  CONV -- "tap From / To unit" --> PICK
  PICK -- "choose unit" --> CONV
  CONV -- "⋮ → Settings" --> SET
  CALC <-->|"Tools tab"| TOOLS
  TOOLS -- "tap a tool" --> FIN & EVERY & PROG & GRAPH
  EVERY -- "tap a date" --> DATEPICK
  FIN -- "back" --> TOOLS
  CALC -- "camera button<br/>(asks camera permission first time)" --> CAM
  CALC -- "mic button<br/>(asks mic permission first time)" --> VOICE
  CAM -- "use result" --> CALC
  VOICE -- "use result" --> CALC
  VOICE -- "use conversion" --> CONV
  WIDGET -- "tap" --> CALC
```

| Screen | Route | Reached by | Status |
|---|---|---|---|
| Calculator | `/` | App launch, widget tap, back from any public screen | 🟢 M1 |
| Scientific keys | (panel on `/`) | Σ icon (portrait), rotate to landscape | 🟢 M1 |
| Copy / Paste menu | (popup on `/`) | Long-press the display | 🟢 M1 |
| History | `/history` | History icon | 🟢 M1 |
| Settings | `/settings` | ⋮ → Settings | 🟢 M1 |
| Converter | `/converter` | Converter tab (bottom bar in portrait, side rail in landscape) | 🟢 M2 |
| Unit picker | (sheet on `/converter`) | Tap the From or To unit | 🟢 M2 |
| Tools list | `/tools` | Tools tab | 🟢 M3a |
| Money / everyday tools | `/tools/emi`, `/gst`, `/discount`, `/tip`, `/sip`, `/fd`, `/rd`, `/interest`, `/age`, `/dates`, `/bmi`, `/percent` | Tap a tool | 🟢 M3a |
| Programmer, graph | `/tools/programmer`, `/tools/graph` | Tap a tool | 🟢 M3b |
| Camera math | (system camera, then a sheet on `/`) | Camera button on the calculator | 🟢 M3c |
| Voice input | (sheet on `/`) | Mic button on the calculator | 🟢 M3c |

No public screen ever shows login, vault, PIN, permissions (except mic/camera when tapped) or a paywall.

---

## 3. Vault setup (first time only)

Reached only by **long-pressing the vault key** while no vault exists. This is the first time any vault, login, warning, permission or plan appears.

```mermaid
flowchart LR
  classDef vault fill:#fff3e0,stroke:#ef6c00,stroke-dasharray:4 3,color:#555

  CALC["Calculator"] -- "long-press '−'" --> S1
  S1["Step 1 · Intro<br/>what the vault is"]:::vault --> S2
  S2["Step 2 · Account<br/>email + password / Google / Apple<br/>→ email OTP"]:::vault --> S3
  S3["Step 3 · Vault PIN (4–8 digits)<br/>+ optional biometrics"]:::vault --> S4
  S4["Step 4 · Recovery Key<br/>shown once · confirm · PDF/print"]:::vault --> S5
  S5["Step 5 · Warnings<br/>no cloud backup on free ·<br/>lost password + key = data gone"]:::vault --> S6
  S6["Step 6 · Optional features<br/>each asks its permission only if on"]:::vault --> S7
  S7["Step 7 · Plan<br/>continue free / start trial"]:::vault --> HOME["🔒 Vault home"]:::vault
  S1 -- "back / cancel" --> CALC
```

---

## 4. Unlock, lock and recovery

```mermaid
flowchart TB
  classDef vault fill:#fff3e0,stroke:#ef6c00,stroke-dasharray:4 3,color:#555
  classDef built fill:#e6f4ea,stroke:#2e7d32,color:#1b1b1b

  CALC["Calculator"]:::built
  HOME["🔒 Vault home"]:::vault
  DECOY["🔒 Decoy vault (M8)<br/>separate data, never synced"]:::vault
  BIO["Biometric prompt (M4)"]:::vault
  LOCKOUT["Lockout timer (M4)<br/>5 wrong → 30 s, 1 m, 5 m…"]:::vault
  FORGOT["Forgot PIN (M4)<br/>email OTP + device key"]:::vault
  CRASH["Fake crash screen (M8, optional)"]:::vault

  CALC -- "correct PIN + vault key" --> HOME
  CALC -- "decoy PIN + vault key" --> DECOY
  CALC -- "PIN + vault key, biometrics on" --> BIO
  BIO -- "success" --> HOME
  CALC -- "wrong PIN + vault key<br/>(looks like normal maths)" --> CALC
  CALC -- "too many wrong PINs" --> LOCKOUT
  LOCKOUT -- "timer ends" --> CALC
  HOME -- "Settings → Forgot PIN" --> FORGOT
  FORGOT -- "new PIN set" --> HOME
  CALC -.->|"fake crash on"| CRASH
  CRASH -- "exit gesture (defined in M8)" --> HOME
  HOME -- "lock button · app hidden ·<br/>idle timeout · shake" --> CALC
  DECOY -- "same exits" --> CALC
```

---

## 5. Inside the vault 🔒

```mermaid
flowchart TB
  classDef vault fill:#fff3e0,stroke:#ef6c00,stroke-dasharray:4 3,color:#555

  HOME["🔒 Vault home<br/>tiles for each module · lock button"]:::vault

  FILES["Files (M5)<br/>albums · grid/list · search · Trash"]:::vault
  VIEW["Viewer (M5)<br/>photo · video · audio · PDF · text"]:::vault
  IMPORT["Import (M5)<br/>gallery · camera · files · share sheet"]:::vault
  NOTES["Notes (M5)<br/>folders · tags · checklists"]:::vault
  NOTE["Note editor (M5)"]:::vault
  PASS["Passwords (M6)<br/>list · search"]:::vault
  ENTRY["Password entry (M6)<br/>fields · TOTP · generator"]:::vault
  BROWSER["Secret browser (M6)<br/>tabs · bookmarks"]:::vault
  DOCS["Documents (M7)<br/>Aadhaar · PAN · Passport…"]:::vault
  CARD["Card detail (M7)<br/>front/back · present mode"]:::vault
  PRINT["A4 print (M7)<br/>PIN re-entry → system print dialog"]:::vault
  CONTACTS["Hidden contacts (M7)"]:::vault
  PROTECT["Protection (M8)<br/>intruder log · decoy · shake · activity"]:::vault
  CHAT["Secure Chat — Telegram (M13, v2.0)"]:::vault

  VSET["Vault settings (M4–M10)<br/>vault key · PIN · biometrics · auto-lock ·<br/>backup · plan · Recovery Key · devices · delete account"]:::vault
  PAY["Paywall / plans (M9)"]:::vault
  BACKUP["Cloud backup & restore (M9)"]:::vault
  TRANSFER["Device transfer (M9)<br/>QR / cloud → verify → wipe old phone"]:::vault

  HOME --> FILES & NOTES & PASS & BROWSER & DOCS & CONTACTS & PROTECT & CHAT
  HOME -- "gear icon" --> VSET
  FILES -- "add button" --> IMPORT
  FILES -- "tap item" --> VIEW
  NOTES -- "tap / add" --> NOTE
  PASS -- "tap / add" --> ENTRY
  BROWSER -- "download" --> FILES
  DOCS -- "tap card" --> CARD
  CARD -- "Print (toggle on in settings)" --> PRINT
  VSET --> BACKUP & TRANSFER
  VSET -- "Plan" --> PAY
  BACKUP -- "needs Premium" --> PAY
  TRANSFER -- "needs Premium or one-time" --> PAY
  CHAT -- "print messages (paid)" --> PAY
```

Every vault screen: screenshots blocked (Android) / hidden (iOS), no analytics, back from Vault home returns to the Calculator and locks.

---

## 6. Route list (go_router)

| Route | Screen | Guard |
|---|---|---|
| `/` | Calculator | — |
| `/history` | History | — |
| `/settings` | Calculator settings | — |
| `/converter` | Converter | — |
| `/tools`, `/tools/:tool` | Tools list and each tool | unknown tool → `/tools` |
| `/vault/setup/:step` | Setup wizard (M4) | only from the long-press gesture, only while no vault exists |
| `/vault/...` | All vault screens (M4+) | `redirect` to `/` unless the lock state is *unlocked* |
