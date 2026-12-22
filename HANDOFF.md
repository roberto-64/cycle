# HANDOFF.md — Cycle

Read this file first, then read `DESIGN.md` in full before touching any UI. **`DESIGN.md` holds every design detail; this file holds the project, the decisions and the status.** If the two ever seem to disagree on a design point, `DESIGN.md` wins: fix this file.

Snapshot of 22 Dec 2026, build 24 (the full rewrite was on 15 Dec, build 20).

---

## 1. Project goal

A private iPhone app to track subscriptions (streaming, software, gym, insurance and so on): what is paid, when it renews, and how much it costs per month and per year. It is for one person in Italy, for personal use, installed by sideloading. It is not for the App Store.

"Cycle" is a **working name**. The display name and repo name can change later (availability not checked).

Defaults: euros (the only currency). UI in Italian (English planned, see Not built yet). No accounts, no email, no analytics. All data stays on the phone.

---

## 2. Key decisions and why

### Platform and delivery (same workflow as Scoot)
- **Native SwiftUI + SwiftData, iOS 17+, iPhone only, portrait, fully local.** No backend, no accounts.
- **The user has no Mac.** Builds run on a GitHub Actions macOS runner. XcodeGen generates the Xcode project from `project.yml`, and the workflow produces an **unsigned .ipa**. The workflow runs on `macos-15-intel`: do not switch to the Apple Silicon runner (`macos-15`). Scoot (2 Nov) and Hush (4 Nov) both asked for it, waited 15 minutes without ever getting a machine, and were cancelled. **No `brew install` for build tools:** Homebrew no longer makes ready-made packages for Intel Macs, so it compiles them from scratch (build 17 took ~15 min because of `brew install xcodegen`). Since 14 Dec 2026 (commit `c1385ed`) the workflow downloads the official XcodeGen release zip instead; the version is set once in `build.yml` as `XCODEGEN_VERSION` (2.49.0), and the step fails in seconds if `xcodegen --version` doesn't run. A build now takes about 2 minutes. GitHub sometimes takes a few minutes to find a free Intel machine; that is normal.
- **Install with Signulous.** Certificates can be revoked and the app reinstalled, so data can be lost: that is why the app has backups and a missing-data alarm (see Status).
- **If a new build does not replace the old one (22 Dec 2026, build 23; the same day as Scoot's build 32):** Signulous shows no error but Impostazioni › Versione stays on the old number. Bundle id and build number are right, so it is most likely iOS refusing the replacement after a certificate change at Signulous. Way around without losing data: (1) in the old app, Impostazioni › Esporta backup, saved **outside** Cycle (iCloud Drive: the automatic backups in Cycle's own folder are deleted with the app); (2) install the new .ipa as a copy with another bundle id and name; (3) import there and compare; (4) only then delete the old app, install the normal .ipa, import; (5) delete the copy, or its reminders arrive twice. The backup does not hold the settings. Never tell the user to delete the app before the data has been seen in the copy.
- **STORAGE RULE (never break it): the database is private and has its own name.** `CycleApp` builds `ModelConfiguration("Cycle", url: Application Support/Cycle.store)`. Never use the default `.modelContainer(for:)` or `ModelContainer(for:)` without a URL: Signulous gives every sideloaded app the same shared App Group, SwiftData's default `default.store` goes there, and two apps then convert the same file back and forth and wipe each other. On 11 Nov 2026 this wiped all of Scoot's data (and Cycle's test data). Any other file the app writes also stays in its own container, never in a shared group. Safeguards in code: `StoreInfo` (path, shared-folder check; the app calls `fatalError` at launch if the path is shared) and Settings → Informazioni, which shows the version, "Privato" and the full path so it can be checked on the phone. If the database can't be opened, it is renamed "Cycle-non-leggibile-<date>.store" (kept, never deleted) and a fresh one starts, so the missing-data alarm can offer the newest backup.
- **Claude cannot compile Swift in its sandbox.** Every build is checked by the GitHub Actions run; Claude reads the run's errors and fixes them.
- **Claude's workspace can be reset during long pauses.** Work that was written but not pushed can be lost (it happened to build 17 on 29 Nov). Push finished work, or ask the user about saving it to a separate draft branch (pushes to `main` start a build; other branches don't).
- **The repo is public** (since 14 Dec 2026, so GitHub builds no longer use the monthly minutes). It holds no keys, passwords or personal data, and that must stay true: never commit backups, logs, real subscription data, names or anything secret. Every push to `main` still starts a build, so keep bundling changes into one build.
- **Android is deferred.** SwiftUI cannot be reused for Android. Do not spend time on it.

### Product decisions
- **Currency: euros only** (11 Nov 2026). No currency field, no exchange rate, no currency setting. Dollars were considered first and dropped to keep things simple; they can be added later (each subscription would then get its own currency, and totals would convert with a rate).
- **Payments are confirmed by hand** (11 Nov 2026). Each renewal shows up in Pagamenti as "da confermare" and the user holds the row to confirm it. *Rejected:* fully automatic payments, automatic with editing. Payments exist only from the day a subscription was added, only up to today. Statistics count only confirmed payments.
- **What counts as a cost now** (Home totals, Costo mensile, Costo all'anno…): active subscriptions only. Left out: paused ones, running free trials (19 Nov 2026: "the point of free trials is that they're free") and subscriptions with an end (14 Dec 2026). Their confirmed payments still count in the statistics.
- **Interrupting instead of deleting** (12 Nov 2026): a cancelled subscription is interrupted (it keeps its history in the statistics and moves to the Interrotti list) rather than deleted. Deleting removes the history too, after a warning.
- **Subscriptions with an end** (14 Dec 2026): "Quanto dura? › Per un periodo" with a number of payments, for things paid once or a few times with no auto-renew.
- **Price changes:** editing a price changes only a payment due today; waiting payments from earlier days keep the price they were charged at (19 Nov 2026). Tapping a payment in Pagamenti lets the user enter what was actually paid, and optionally make it the new price "from this payment on" (17 Dec 2026). Never retroactive: past payments keep their amounts, so Prezzi cambiati and totals change only from that date.
- **Pause and restart** (17 Dec 2026): a pause lasts until "Riprendi" (default) or until a chosen day. Riprendi, Riattiva and a pause reaching its day all restart the subscription **from that day**: that day is a payment, then every cycle from there (resume 42 days late: the calendar simply moves). Past payments are never touched (`restartedAt` keeps older waiting payments where they are).
- **Payment method is not tracked** (17 Dec 2026: "I don't log it"). Removed from the form and reminders; the stored field stays only so old data and backups load.
- **Renewal reminders** are local notifications planned on the phone (23 Nov 2026), one switch and time in Impostazioni, days before per subscription.
- **Free trials** (11 Nov 2026): a subscription can be a trial with an end date; it costs nothing until it ends. Since 17 Dec 2026 the form asks what happens at the end: **Finisce** (default: the user turns auto-renew off as soon as a trial starts, so it simply ends, moves to Interrotti as "Prova finita", never asks for a payment) or **Diventa un abbonamento** (first charge in Da confermare, reminder "Primo addebito domani"). Trials made before build 21 keep the old behaviour (`trialEndsAtEnd` = false).
- **Il tuo <anno>** (17 Dec 2026, rebuilt 22 Dec 2026): the year in review, in Statistiche. It has an opening show, the cost of every subscription, tiles, "I momenti dell'anno" and a picture to share. What was rejected, and why, is in `DESIGN.md`. It opens from its button or from the 31 December notification, never by itself.
- **Statistiche** (12 Nov 2026): rejected a paid-vs-due comparison and a "Variazione" tile (yearly renewals skew any month-to-month cash comparison); a calendar-year button replaced "Tutto".

### Name
- Several name lists were rejected. "Cycle" is a placeholder the user likes for now.

---

## 3. Tech stack and architecture

- Swift 5 mode, SwiftUI, **SwiftData**, UserNotifications. No third-party packages. System fonts only.
- **XcodeGen** (`project.yml`), **GitHub Actions** (`.github/workflows/build.yml`), unsigned .ipa.
- Deployment target **iOS 17.0**. Bundle id `com.personal.cycle` (not final). Version 0.1, build number in `project.yml` (`CURRENT_PROJECT_VERSION`): raise it by one for each build the user will install.

```
Cycle/
  App/        CycleApp.swift            private data store, accent and appearance, crash watch, notification banners
  Design/     Theme.swift               colour tokens (light/dark), accents, spacing, radius, fonts, motion, haptics, button/toggle styles
  Models/     Models.swift              Subscription, Payment, Category (SwiftData)
              SubscriptionDisplay.swift texts and date maths for the screens
  Services/   PaymentService            creates the "da confermare" payments
              Notifier                  renewal and backup reminders, test reminder
              Backup, AutoBackup        JSON export/import, daily automatic backups
              StoreInfo, CategoryStore, Format, AppLog, CrashWatch, DiagnosticsExport
  Views/      Root, CycleTabBar, Home, SubscriptionRow, CategoryBar, SwipeToDelete, InterruptedRow,
              SubscriptionDetail (+ PauseSheet), SubscriptionForm, Calendar, Statistics, YearReview,
              Payments (+ "Quanto hai pagato?"), Settings, WipeAlarm, BackupImporter, DocumentPicker
  Resources/  Assets.xcassets (AppIcon, AccentColor)
```

- **Accent** from `@AppStorage("accent")` and **appearance** from `@AppStorage("appearance")`, injected once at the app entry. Views never hard-code colours.
- **Money and dates** use the system formatters. Amounts: serif, monospaced digits, one line.
- **Logging rule:** never log subscription names, amounts or notes.
- The icon is drawn by `tools/icon/make_icon.py` (run: `python3 make_icon.py 14`).

---

## 4. Status (build 21, 17 Dec 2026)

Build 21 was written on 17 Dec and is waiting to be tested on the phone (the user will look for bugs). Built:
- **Home:** greeting, big monthly total, category bar with legend, "next 7 days" strip, "Prove in corso" box, list with progress rings (paused ones say "In pausa"), swipe to Stop/Elimina, Interrotti list with Riattiva. A tap opens the detail page.
- **Detail page** (build 21): ring and price, Prossimo addebito · Speso finora · All'anno, facts, Storico pagamenti with price changes, Metti in pausa / Riprendi / Riattiva, Interrompi, Elimina; "Modifica" opens the edit sheet.
- **Add/edit sheet:** live preview, name suggestions, big amount, category tiles, cycle, first payment, Quanto dura?, Più dettagli (trial with "Alla fine della prova", reminder, notes), delete (not when opened from the detail page).
- **Calendario:** 12-month strip and renewals list.
- **Statistiche:** "Il tuo <anno>" button whenever a year is picked, and on every period in Dec/Jan (builds 21–22), periods, tiles, Andamento, Per categoria, Abbonamenti più cari, Prezzi cambiati, In breve.
- **Pagamenti:** da confermare with hold-to-confirm, tap for "Quanto hai pagato?" (build 21), next 30 days, history, tab badge.
- **Impostazioni:** Aspetto, Promemoria (incl. test reminder), Dati (export/import, automatic backups, diagnostics), Informazioni.
- **Safety net:** daily automatic backups (Files › Sul mio iPhone › Cycle › Backup automatici, keeps 30, never when empty), safety copy before a restore, missing-data alarm with one-tap restore, crash log.

**Not built yet** (agreed plans, see `DESIGN.md`): Home search, filters and other sorts; Impostazioni › Lingua and › Categorie; the English text catalogue (`Localizable.xcstrings`; all text is Italian in the views today); skipping a single payment.

---

## 5. Next steps

Build 19 (15 Dec 2026) did the design clean-up and the Apple-design review: Statistiche text sizes on the allowed list, Impostazioni with 32 corners, swipe buttons "Stop"/8 apart/icon until the word fits, every button squashes when pressed, the swipe keeps the finger's speed, the unused "Arriva presto" code removed. Build 20 made Impostazioni open at about 94% of the screen, so Home behind it no longer shrinks into a small-cornered card next to the sheet's 32 corners (checked on the phone).

**To check on the phone after build 19:** grab a row again while it is still bouncing after a swipe; the code suggests it may jump to its resting place before following the finger. If it does, fix it in the next build.

**Left alone on purpose (15 Dec 2026):** text size following iPhone Settings (Dynamic Type). It touches every screen; the user chose not to do it for now.

**Build 21 (17 Dec 2026)** added the detail page, pause with restart-from-that-day, "Quanto hai pagato?", trials that just end with the Prove in corso box, "Il tuo 2026", and removed the payment method. It was designed with a preview and approved feature by feature, then written in one go; the user is testing it on the phone. **Fix whatever they find first.** Things worth trying: open, edit and delete from the detail page; pause by hand and until a date, then Riprendi (today should become a payment); tap a payment and change its amount with and without "Aggiorna anche il prezzo"; a new trial with Finisce (should end in Interrotti as "Prova finita"); "Il tuo 2026" in Statistiche.

**Build 22 (17 Dec 2026)** fixed the first bug found in build 21: on Home and Statistiche the list ran under the tab bar with no room at the bottom (the NavigationStack added in build 21 ignored the tab bar's safe-area inset). The tab bar now floats over the screens and every scrolling screen leaves room for it with `tabBarSpace()` (in `CycleTabBar.swift`): **any new scrolling screen must call it too.** Build 22 also opens "Il tuo <anno>" outside December and January (asked 17 Dec 2026, chosen from three options with a preview): the button appears whenever a year is picked with the year pill, for any year; a running year says "finora".

**Build 23 (19 Dec 2026)** fixed the Home list order: a subscription with no charge left (its last payment made, "finisce il 13 gen") sorted as "never" and fell to the bottom; it now sorts by its end day (`listDay()` in `SubscriptionDisplay.swift`). It also adds the 31 December notification "Il tuo <anno> è pronto!" (22 Dec 2026), which opens the year page when tapped (`rescheduleYearReview` and `YearReviewLink` in `Notifier.swift`). And it **rebuilds the "Il tuo <anno>" page** with ideas from the yearly recap in the user's Scoot app (`YearReviewView.swift`: `YearReviewView` runs the show, `YearReviewContent` is shared by the screen and the shared picture, `YearReview` has the numbers). `NSPhotoLibraryAddUsageDescription` in `project.yml` is needed for "Salva immagine": without it iOS leaves the option out of the share sheet (seen in Scoot, fixed there in its build 35). To check on the phone: the show and its vibration, tapping the ring, tiles springing in while scrolling, Condividi and Salva immagine, and before 31 December that Cycle has been opened once after installing (the notification is planned then).

**Build 24 (22 Dec 2026, in preparation)** collects what the user finds while testing build 23. So far: the "Il tuo <anno>" button in Statistiche springs in with the rest of the page, the rows of "I tuoi abbonamenti" come in one at a time with a growing bar and a counting amount (`bringRowsIn` in `YearReviewView.swift`); an animation review of the whole app (entrances wait until they are on screen, the bars in Statistiche grow, no empty pause for a new subscription or a month picked in Calendario, pause / amount / switches move smoothly, confirmed payments and Chiudi react to the touch); a tap in Calendario opens the detail page, so that page can be open under two tabs and closes by itself if its subscription is deleted elsewhere; and the app file carries the build number (`Cycle-24.ipa`).

Nothing else is scheduled: the user picks from Not built yet.

**Previews:** the user likes previews as one dark page with a tab per screen, "Now" next to "Proposed", playable, and a line saying what changes.

---

## 6. Open questions for the user

- Confirm the Nero accent in dark mode (uses the light ink colour), a proposal never explicitly confirmed.
- Final name, display name and bundle id.

---

## 7. User preferences and working conventions

- **The user does not know programming.** Explain simply, no jargon.
- **Plan first, then build.** Show a preview of any visual change and get approval before code.
- **Ask before any change to GitHub** (push, new file, edit, delete). Reading is fine without asking. Claude changes the repo directly, never by sending zip files.
- **Short answers, one point and one question at a time** (no walls of text), lead with the answer.
- **Work in English.** The app itself is Italian.
- **Previews and pages go on a dark page background.**
- **Verify facts; flag uncertainty.** Say plainly what is checked and what is a guess.
- **Do not start extra features.** List ideas as "later".
- **Code style:** small SwiftUI views; use tokens, never literals; sizes only from the allowed lists; spacing on the 8-pt scale; avoid force-unwraps and long expressions (the compiler cannot be run here).
- **Before every push, big or small, update all four notes files:** `DESIGN.md` (any design change), `HANDOFF.md` (status and next steps), `CHANGELOG.md` (an entry naming the build it goes into, never "local, not yet compiled") and `README.md` (status line). Decided with the user on 15 Dec 2026, after the notes had drifted.

---

## 8. Setup and run instructions

1. Claude commits to the repo `roberto-64/cycle` (public since 14 Dec 2026; after the user's OK each time).
2. The **Build IPA** workflow runs on every push to `main` (and can be started by hand in the Actions tab).
3. On success, download the `Cycle-<build>` artifact (from build 24 on the file name carries the build number, e.g. `Cycle-24.ipa`, asked 22 Dec 2026), unzip it, upload the .ipa to Signulous and install it on the iPhone.
4. On failure, Claude reads the errors from the run (or the `build-log` artifact) and fixes them.

---

## 9. Environment variables

**None.** No keys, tokens or secrets. Do not add any.
