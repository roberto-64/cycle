# HANDOFF.md — Cycle

Read this file first, then read `DESIGN.md` in full before touching any UI.
Snapshot of 11 Nov 2026. **A small skeleton app is written but has never been compiled or run. Nothing else exists yet.**

---

## 1. Project goal

A private iPhone app to track subscriptions (streaming, software, gym, insurance and so on): what is paid, when it renews, and how much it costs per month and per year. It is for one person in Italy, for personal use, installed by sideloading. It is not for the App Store.

"Cycle" is a **working name**. The display name and repo name can change later (availability not checked).

What the approved design shows (see `DESIGN.md` for every screen):
- **Home:** totals (monthly, yearly, number of subscriptions, renewals coming up), search, filter and sort, and a list of subscriptions with a renewal progress bar.
- **Calendario:** month view with renewal days marked.
- **Statistiche:** period picker (month / 3 months / 12 months), four totals, trend chart, split by category.
- **Pagamenti:** history of past and upcoming payments.
- **Dettaglio / Nuovo / Modifica:** one subscription, and the form to add or change it.
- **Impostazioni:** appearance (Automatico / Chiaro / Scuro, accent colour), language, reminders, data export/import, version.

Defaults: euros (the only currency). **UI language Italian by default, English switchable.** No accounts, no email, no analytics. All data stays on the phone.

---

## 2. Key decisions and why

### Platform and delivery (same workflow as Scoot)
- **Native SwiftUI + SwiftData, iOS 17+, iPhone only, portrait, fully local.** No backend, no accounts.
- **The user has no Mac.** Builds run on a GitHub Actions macOS runner. XcodeGen generates the Xcode project from `project.yml`, and the workflow produces an **unsigned .ipa**. The workflow runs on `macos-15-intel`: do not switch to the Apple Silicon runner (`macos-15`). Scoot (2 Nov) and Hush (4 Nov) both asked for it, waited 15 minutes without ever getting a machine, and were cancelled. **No `brew install` for build tools:** Homebrew no longer makes ready-made packages for Intel Macs, so it compiles them from scratch (build 17 took ~15 min because of `brew install xcodegen`). Since 14 Dec 2026 (commit `c1385ed`) the workflow downloads the official XcodeGen release zip instead; the version is set once in `build.yml` as `XCODEGEN_VERSION` (2.49.0), and the step fails in seconds if `xcodegen --version` doesn't run. A build now takes about 2 minutes.
- **Install with Signulous.** Certificates can be revoked and the app reinstalled, so data can be lost: plan an in-app backup (export/import) early.
- **STORAGE RULE (never break it): the database is private and has its own name.** `CycleApp` builds `ModelConfiguration("Cycle", url: Application Support/Cycle.store)`. Never use the default `.modelContainer(for:)` or `ModelContainer(for:)` without a URL: Signulous gives every sideloaded app the same shared App Group, SwiftData's default `default.store` goes there, and two apps then convert the same file back and forth and wipe each other. On 11 Nov 2026 this wiped all of Scoot's data (and Cycle's test data). Any other file the app writes also stays in its own container, never in a shared group. Safeguards in code: `StoreInfo` (path, shared-folder check; the app calls `fatalError` at launch if the path is shared) and Settings → Informazioni, which shows the version, "Privato" and the full path so it can be checked on the phone.
- **Claude cannot compile Swift in its sandbox.** Every build is checked by the GitHub Actions run; the user pastes back the red error lines (or the `build-log` artifact) and Claude fixes them.
- **The repo is public** (since 14 Dec 2026, so GitHub builds no longer use the monthly minutes). It holds no keys, passwords or personal data, and that must stay true: never commit backups, logs, real subscription data or anything secret. Every push to `main` still starts a build, so keep bundling changes into one build.
- **Android is deferred.** SwiftUI cannot be reused for Android. Do not spend time on it.

### Design (locked in `DESIGN.md`)
- **Light, flat, calm.** No cards, shadows, gradients or blurs. Thin lines and white space.
- **Serif (New York) for headings and money, SF Pro for the rest.** Sizes only 11, 13, 15, 17, 22, 28, 32.
- **Accent: Bosco green `#2F7A55`** by default, user-changeable (six presets). It gets brighter in dark mode by a fixed rule.
- **Dark mode is an option** in Impostazioni → Aspetto (Automatico / Chiaro / Scuro). **Default is Chiaro.**
- **8-pt spacing scale**, radii 24 / 16 / 8 / 4, **no red anywhere** (status = icon + word).
- The layout was inspired by three screenshots of an example subscription app the user liked, not copied. It is deliberately different from Scoot's layout.

### Product decisions
- **Currency: euros only** (decided 11 Nov 2026). No currency field, no exchange rate, no currency setting. Dollars were considered first and dropped to keep things simple; they can be added later (each subscription would then get its own currency, and totals would convert with a rate).
- **Payments are confirmed by hand** (decided 11 Nov 2026). Each renewal shows up as "to confirm" and the user taps to mark it paid. *Rejected:* fully automatic payments, automatic with editing. Still to settle: how unconfirmed renewals show in Pagamenti and Statistiche, and what happens to ones left unconfirmed for a long time.
- **Free trials are in the first version** (decided 11 Nov 2026): a subscription can be marked as a trial with an end date; it shows a "Prova" tag, costs nothing until it ends, and a reminder warns before the first charge.
- **Categories are user-editable** (decided 11 Nov 2026). Starting list: Streaming, Musica, Software, Cloud, Giochi, Notizie, Salute e sport, Casa, Assicurazioni, Altro. In Settings the user can add, rename and remove categories. Each subscription has exactly one. Deleting a category moves its subscriptions to "Altro" (which cannot be deleted). Category icons: thin SF Symbol line icons, no tiles or colour (user picked this over emoji and coloured tiles).

- **Rules used for the Home numbers (my choice, confirm):** "Rinnovi in arrivo" = renewals in the next 7 days; paused subscriptions and running free trials are left out of the monthly and yearly totals; the list is sorted by next renewal. Reminders are saved but **no notification is scheduled yet**. Payments ("to confirm") are not created yet. Texts are hard-coded in Italian until `Localizable.xcstrings` exists.

### Name
- Several name lists were rejected. "Cycle" is a placeholder the user likes for now.

---

## 3. Tech stack and architecture (proposed, not built)

- Swift 5 mode, SwiftUI, **SwiftData**, **Swift Charts**, UserNotifications.
- **XcodeGen** (`project.yml`), **GitHub Actions**, unsigned .ipa.
- Deployment target **iOS 17.0**. Proposed bundle id `com.personal.cycle` (not final).
- No third-party packages. System fonts only.

Proposed folder structure (mirrors Scoot):

```
Cycle/
  App/        CycleApp.swift
  Design/     Theme.swift      colour tokens (light/dark), accent presets, fonts, spacing, radius, components
  Models/     Models.swift     Subscription, Payment, Category (SwiftData)  [written]
  Services/   Format, Loc, Stats, Notifier, Backup
  Views/      Root, Home, Calendar, Stats, Payments, Detail, Form, Settings, Shared
  Resources/  Assets.xcassets, Localizable.xcstrings
```

How things should connect (carried over from Scoot, to confirm when writing):
- **Accent** from `@AppStorage("accent")` and **appearance** from `@AppStorage("appearance")`, injected once at the app entry. Views never hard-code colours.
- **Language** from `@AppStorage("language")` ("it" or "en"). Italian text is the localisation key; `Localizable.xcstrings` holds English.
- **Money and dates** use the system formatters with the chosen locale. Amounts: serif, monospaced digits, one line.

---

## 4. DESIGN.md

**`DESIGN.md` at the project root is the single source of truth for every design element.** It is already in the repo. Follow it exactly. Do not change it, and do not deviate from it in code, without the user's explicit approval. If a screen needs something it does not define, propose the addition first.

Three things in it were my own proposals, not seen in the preview: the Nero accent in dark mode (uses the light ink colour), which actions vibrate, and the wording of the empty states. Ask the user to confirm them.

The interactive preview ("Cycle – anteprima del design (bozza 7)") is a private artifact in the original chat. It is a reference; `DESIGN.md` wins on any conflict.

---

## 5. Status

| Item | State |
|---|---|
| `DESIGN.md` | written, in the repo |
| `project.yml`, `.github/workflows/build.yml`, `.gitignore`, `README.md` | written |
| `Cycle/Design/Theme.swift` | written, **not compiled**: colour tokens (light + dark), six accent presets, spacing, radius, fonts, haptics, `Hairline`, `PrimaryButtonStyle` |
| `Cycle/App/CycleApp.swift` | written, **not compiled**: reads `accent` and `appearance`, applies them |
| `Cycle/Views/HomeView.swift`, `SubscriptionRow.swift`, `CategoryBar.swift` | written, **not compiled** (redesigned 12 Nov, local only): big counting monthly total, category colour bar + legend, 7-day strip, rows with progress ring and coloured category icon, springy motion (`Motion.bounce/press/count`, `popIn`, `PressStyle` in Theme.swift). No search or filters yet |
| `Cycle/Views/SubscriptionFormView.swift` | written, **not compiled** (rewritten 13 Nov, local only): add/edit form as a fixed-height bottom sheet (single detent 0.88, never expands; round down-arrow button lowers the keyboard) with live preview row, name suggestions, big amount, coloured category tiles, pill buttons, folded "Più dettagli", confetti on save, delete with confirmation |
| `Models/SubscriptionDisplay.swift`, `Services/Format.swift` | written, **not compiled**: display texts, money formatting |
| `Cycle/Views/SettingsView.swift` | written, **not compiled**: only Tema and Colore principale, to check light/dark on the phone |
| `Cycle/Resources/Assets.xcassets` | AppIcon (split arrow ring: big green arc with arrowhead plus plum, blue and orange pieces, dark background, soft shadow baked in; user-approved composition), AccentColor |
| `Cycle/Models/Models.swift` | written, **not compiled**: `Subscription` (amount in cents, cycle = every N day/week/month/year, trial, pause, reminder, notes, category), `Payment` (due date, amount, paid or to confirm), `Category` (name, SF Symbol, fallback flag) |
| `Cycle/Services/CategoryStore.swift` | written, **not compiled**: starting categories, first-run seeding, delete-moves-to-Altro |
| `CycleApp.swift`, `HomeView.swift` | now create the data store and seed categories on first launch |
| `Services/Backup.swift`, `Services/AutoBackup.swift`, `Services/Notifier.swift`, `Views/DocumentPicker.swift`, `Views/BackupImporter.swift`, `Views/WipeAlarmView.swift`, Home/Settings wiring, `project.yml` file-sharing keys | written **locally, not pushed, not compiled**: JSON backup of categories + subscriptions + payments (restore replaces everything, rolled back on failure), daily automatic backup into Documents/Backup automatici (keep 30, never when empty), missing-data alarm with one-tap restore, manual export/import, "save a copy" reminder (Mai / 7 / 30 days). Settings has a new **Dati** section |
| `Cycle/Views/RootView.swift`, `CycleTabBar.swift` | written, **not compiled** (local, 12 Nov): app frame with the four-tab bar and the animated centre +; owns the "Nuovo abbonamento" sheet and the data safety net. Calendario / Statistiche / Pagamenti are `ComingSoonView` placeholders |
| `Services/AppLog.swift`, `CrashWatch.swift`, `DiagnosticsExport.swift` | written, **not compiled** (local, 12 Nov): private log, crash detection (running flag, exception + signal handlers, MetricKit), Settings › Dati › Esporta diagnostica. RULE: never log subscription names/amounts/notes |
| Everything else (other screens, subscription reminders, `Localizable.xcstrings`) | **not started** |

No `Localizable.xcstrings` yet, so English shows Italian text for now.

---

## 6. Next steps (exact order)

1. ~~Add `HANDOFF.md`, `CHANGELOG.md`, `README.md`.~~ Done.
2. ~~Add `project.yml`, the build workflow and `.gitignore`.~~ Done.
3. **Get the skeleton to a green build and install it** (written, waiting for the first build). Scoot was written in full before its first compile; do not repeat that. Small steps mean small errors. Check on the phone: light and dark colours, accent change, Home layout.
4. Decide the data model with the user (what a subscription stores: name, amount, cycle, first date, category, payment method, reminder, notes, paused). Then write `Models.swift`.
5. Build the screens one at a time in this order: Home, Nuovo/Modifica, Dettaglio, Calendario, Pagamenti, Statistiche, Impostazioni. Build and test after each.
6. Subscription reminders (local notifications), then `Localizable.xcstrings`. (Backup export/import and the safety net below are already written locally, awaiting the next push and a build to test.) **Before the user relies on Cycle with real data**, copy Scoot's safety net (Scoot build 21): daily automatic backups into the app's own Documents folder (Files › Sul mio iPhone › Cycle › Backup automatici; picking an iCloud Drive folder did not work on the phone), keeping the last 30 and never saving when empty, plus the missing-data alarm with one-tap restore (Scoot: `Services/AutoBackup.swift`, `Views/WipeAlarmView.swift`, `Views/DocumentPicker.swift`, `RootView.checkWipe`). Decided with the user on 11 Nov 2026 after the data loss.
7. Test on the phone, then consider anything deferred.

**Small to-dos (ride along with the next push, no build just for them):**
- App icon vertical position: the outline-centred version looked too low, so the icon moves to the weight-balanced position (14 px lower than the arrowhead-first original). Already in the working copy.

---

## 7. Open questions for the user

- Confirm the three proposals in `DESIGN.md` (section 4 above).
- Final name, display name and bundle id.
- Backup format: proposed JSON export/import like Scoot (not yet confirmed; low stakes).

---

## 8. User preferences and working conventions

- **The user does not know programming.** Explain simply, no jargon.
- **Plan first, then build.** Show designs and get approval before code. The design is locked.
- **Ask before any change to GitHub** (push, new file, edit, delete). Reading is fine without asking. Claude changes the repo directly through the GitHub connection, never by sending zip files.
- **Short answers**, at most one question at a time, lead with the answer.
- **Work in English.** The app itself is Italian first, English switchable.
- **Previews and pages go on a dark page background** (the user uses Claude in dark mode).
- **Verify facts; flag uncertainty.** Say plainly what is checked and what is a guess.
- **Do not start extra features.** List ideas as "later".
- **Code style:** small SwiftUI views; use tokens, never literals; sizes only from the allowed list; spacing only on the 8-pt scale; avoid force-unwraps and long expressions (the compiler cannot be run here).

---

## 9. Setup and run instructions

1. Claude commits files to the repo `roberto-64/cycle` (public since 14 Dec 2026; after the user's OK each time).
2. The **Build IPA** workflow runs on every push to `main` (and can be started by hand in the Actions tab).
3. On success, download the `Cycle-ipa` artifact, unzip it, upload the .ipa to Signulous and install it on the iPhone.
4. On failure, send Claude the red error lines or the `build-log` artifact.

Note: the `.github` folder is skipped when uploading through the GitHub website. Claude pushing through the connection should avoid that problem, but it is **untested** for this repo: if the workflow file will not push, the user creates it by hand.

---

## 10. Environment variables

**None.** No keys, tokens or secrets. Do not add any.


## Design decisions of 12 Nov 2026 (after build 6)
- Category colours: **Pastello** (see DESIGN.md → Categories). Pastel circle, dark icon (`Category.tintInk`).
- Category bar and the future 12-month bars: flat icon-style pieces, radius 6, soft neutral shadow.
- Calendario = timeline (12-month strip + list of next renewals), approved as a direction in the mockup "Cycle – anteprima del design (bozza 10)"; not built. Order of the remaining screens: Dettaglio, Calendario, Pagamenti, Statistiche.
- Local, NOT pushed: build 7 changes (fixed-height sheet, keyboard-lowering arrow, instant + button, bouncy toggles `BounceToggleStyle`), round close button, Pastello, new bar. `project.yml` is still build 6: bump to 7 at the next push.
