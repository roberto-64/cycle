# Cycle — DESIGN.md

**Read this whole file before touching any UI.** It is the locked design for Cycle (working name). Every screen, colour, spacing value and animation comes from here. If something is not listed here, ask before inventing it. Changes to this file need the owner's approval.

**This file is the reference.** The design previews ("Cycle – anteprima del design", bozza 7 to 12) were drafts on the way here; where a preview and this file disagree, this file wins. Parts marked **Not built yet** are agreed plans, not things that exist in the app. Last cleaned up on 15 Dec 2026 (contradictions removed, notes checked against the app as of build 18).

---

## Direction

- **Light, flat, calm.** Everything lives on one plane. No cards, no shadows, no floating panels. Structure comes from thin lines and white space. The only exceptions are listed under Effects.
- **Serif for headings and numbers, sans for everything else.** Money and totals are the heroes, so they get the serif.
- **One accent colour**, used sparingly: buttons, progress, the active tab, the selected state.
- iPhone only. Portrait only. Android is deferred.
- Light is the default. Dark mode exists as an option (see Dark mode).

## Font

| Use | Font | Notes |
|---|---|---|
| Headings, big numbers, amounts | **New York** (system serif), **bold (700)**, letter-spacing −0.01 em | `.font(.system(size:, weight: .bold, design: .serif))` + `.tracking(-size × 0.01)` |
| Labels, body, buttons, tab bar | **SF Pro** (system) | default |

Type sizes (pt): **11, 13, 15, 17, 22, 28, 32**, plus **64 for the one big monthly total on Home** (added 12 Nov 2026) and **44 for the amount in the middle of the "Il tuo <anno>" ring** (build 21, as in the approved preview). No other sizes. (Icon sizes are separate, see Icons.) Statistiche was brought back to this list in build 19 (15 Dec 2026).

| Size | Use |
|---|---|
| 11 | tab bar labels, chart axis labels, tiny captions |
| 13 | secondary text, eyebrow line, dates, tags, tile labels |
| 15 | body, list row names |
| 17 | row amounts, buttons, section titles |
| 22 | Statistiche › In breve numbers, detail headings |
| 28 | Statistiche tile numbers (Pagato, Pagamenti…), section hero text |
| 32 | screen titles and greeting ("Ciao, [name]", "Calendario"), the amount on the detail page, the amount typed in "Quanto hai pagato?" |
| 44 | only the amount in the middle of the "Il tuo <anno>" ring |
| 64 | the monthly total on Home (serif bold, with a 32 `€` in `mut` before it) |

Numbers use `.monospacedDigit()` (tabular, lining figures) so columns do not jitter. Amounts never wrap: `.lineLimit(1)` and `.minimumScaleFactor(0.8)`.

## Palette (light, default)

Five tokens plus two derived lines. Use the token, never a raw hex in a view.

| Token | Hex | Use |
|---|---|---|
| `bg` | `#F3F1EC` | the one background of every screen |
| `card` | `#FFFFFF` | only for inputs, the tab bar and sheets (not for list content) |
| `ink` | `#1A1816` | main text (15.7:1 on bg) |
| `mut` | `#6F6A63` | secondary text (4.7:1 on bg) |
| `tag` | `#EFECE6` | tag and chip fill, empty progress track |
| `line` | ink at 9% (`rgba(40,30,20,.09)`) | every separator |
| `accent` | `#2F7A55` (Bosco) | see Accent |

`btnFg` (text on an accent button) is white in light mode.

## Accent

The accent is the one colour the user can change (Impostazioni → Aspetto). Stored in `@AppStorage("accent")`. **Default: Bosco.**

| Name | Light hex | White text on it | As text on bg |
|---|---|---|---|
| Bosco (default) | `#2F7A55` | 5.2 | 4.6 |
| Mare | `#2F6DB5` | 5.3 | 4.7 |
| Prugna | `#8E3F7B` | 6.7 | 5.9 |
| Ambra | `#B85C10` | 4.6 | 4.1 |
| Terracotta | `#C8452C` | 4.8 | 4.3 |
| Nero | `#161616` | 18.1 | 16.0 |

Rules:
- Accent is for: primary buttons, the + button, the active tab icon and label, progress bars, the selected chip, the toggle, links.
- Accent is never used for body text or for large background areas.
- Amber/terracotta are "warm" accents: fine as buttons (white text passes 4.5), but use the `ink` colour for small accent-coloured text.

## Dark mode

Dark mode is **an option, not the default.** Impostazioni → Aspetto → **Automatico / Chiaro / Scuro**. Default **Chiaro**. Stored in `@AppStorage("appearance")`. "Automatico" follows the iPhone.

| Token | Dark hex |
|---|---|
| `bg` | `#121412` |
| `card` | `#1B1D1B` |
| `ink` | `#F1F0EB` (16.2:1) |
| `mut` | `#A29E96` (6.9:1) |
| `tag` | white at 7% |
| `line` | white at 12% |
| `btnFg` | `#0C1711` (very dark green, for text on accent) |

**The accent gets brighter in dark mode**, otherwise it looks pale and grey on dark. Rule: take the light accent, raise lightness by 0.14 and chroma by 10% (OKLCH). Results for the presets:

| Name | Dark accent | Dark text on it | As text on dark bg |
|---|---|---|---|
| Bosco | `#54A67B` | 6.2 | 6.3 |
| Mare | `#5298EB` | 6.2 | 6.2 |
| Prugna | `#C064A8` | 4.9 | 5.0 |
| Ambra | `#ED8338` | 6.9 | 7.0 |
| Terracotta | `#FF6B4E` | 6.5 | 6.6 |
| Nero | **special case** | | |

**Nero in dark mode:** brightening a near-black gives a near-black (1.6:1, invisible). In dark mode Nero becomes **`ink` (`#F1F0EB`)** with `btnFg` `#0C1711`. Do not apply the brighten rule to it.

Implement as asset-catalogue colours (light/dark pairs) plus one function that returns the brightened accent. No view ever checks "is dark" by itself.

## Spacing: 8-pt scale

Allowed values: **4, 8, 16, 24, 32, 40, 48, 56, 64.** (4 only for tight icon-to-text pairs.) Nothing else, no 10, 12, 14, 20.

- Screen side margin: **16**.
- Between a section title and its content: **8**.
- Between sections: **24** (32 before the first section under a hero number).
- List row: padding **16** vertical (so rows are 56 tall with a 24 icon), 16 horizontal gap between icon and text.
- Gaps between the pieces of the stacked category bars: **4**. Gap between the two swipe buttons: **8** (build 19).
- The scale is for spaces, not for the size of an element (the Home category bar is 20 high).
- Icons next to section titles keep **8** from the text and **16** from any separator line. Never touch a line.
- No double lines: when two blocks meet, only one separator is drawn.
- Reset default SwiftUI paddings on buttons and text fields (`.buttonStyle(.plain)`, explicit padding only).

## Radius

| Radius | Use |
|---|---|
| **32** | the top corners of the add/edit sheet, Impostazioni (since build 19), and the build 21 sheets "Metti in pausa" and "Quanto hai pagato?". Other sheets keep the iPhone's default for now. |
| **24** | pills: buttons, chips, search field, segmented controls, the + button (full circle) |
| **16** | squares: logo tiles, inputs, grouped option blocks, the swipe buttons, the "next 7 days" strip, the In breve cards, the Prove in corso box, the "Il tuo <anno>" button and tiles |
| **8** | tags (e.g. "Mensile", "Prova"), the "12,99 → 13,99" pill in Storico pagamenti |
| **6** | the pieces of the stacked category bars (Home bar, Calendario, Statistiche › Andamento) |
| **4** | progress bars, the pieces of the small month chart in "Il tuo <anno>" › Mese più caro |

No other radii. Tiny decorations are outside this rule: the confetti pieces (3) and the thin grey stubs for empty months in the charts (2).

## Effects

- **None.** No shadows, no blurs, no gradients, no cards.
- Exceptions (only these):
  - The tab bar uses a plain `bg` fill with a thin top line; sheets use the system sheet presentation with its own dimming.
  - **The stacked category bars** (Home bar, Calendario 12-month strip, Statistiche › Andamento): each piece has one soft neutral shadow, black 10% in light and 30% in dark, blur 3, 2 down. No coloured glow, no gloss. (12 Nov 2026; a stronger shadow hid the gaps; confirmed 15 Dec 2026.)
  - **Card-like blocks, only these:** the Home "next 7 days" strip and the Statistiche › In breve cards (confirmed 15 Dec 2026); from build 21 also the Home "Prove in corso" box, the "Il tuo <anno>" button and its tiles (all flat `tag` fills, no shadow).
- Separators: 1 pt, `line` colour, full width inside the 16 margin, never edge to edge except in the tab bar.

---

## Navigation

**Tab bar** (bottom, thin top line, `bg` fill): four tabs and one centre button.

`Home` · `Calendario` · **( + )** · `Statistiche` · `Pagamenti`

- The centre **+** is a round accent button (56, circle), slightly larger than the tab icons, opens **Nuovo abbonamento** as a sheet. It is the most animated thing in the app (12 Nov 2026): it pops in with a bounce, hops by itself every ~6 s to say "tap me", and when pressed it shrinks to 80% and spins **135°** while held, then swings back with a wobble. Keep the 135° spin: 45° would end in the same × shape but lose the spin (confirmed 15 Dec 2026).
- Tabs: icon 22 over a label (11). The chosen tab turns accent, its icon fills in, grows a little and bounces.
- Active tab: accent icon + accent label. Inactive: `mut`.
- **Room at the bottom (build 22):** the bar is 64 high and floats over the screens. Every scrolling screen leaves those 64 free and then its own 48 of padding, so the last row always scrolls fully clear of the bar with a cushion below it.
- **Impostazioni** is reached from the round gear button (`gearshape`, 44 circle, `tag` fill, icon in `ink`) at the top right of Home (icon only, no name). There is no profile button (confirmed 15 Dec 2026).

---

## Screens

### Home
- Top: eyebrow (13, `mut`, sentence case): today's date ("mercoledì 11 novembre"; the "Personale ·" profile label was removed, there are no profiles yet), 8 below it the greeting title (serif 32, "Ciao, [name]" with the name set on the phone, or just "Ciao"). The gear button (see Navigation) sits at the right and never pushes the title to a second line.
- **Hero (12 Nov 2026, replaces the 2×2 totals grid):** 32 below the header, label "Spesa mensile" (13, `mut`), then the monthly total as a big serif number (64) with a 32 `€` in `mut` in front, then "€ 1.036,32 all’anno · 6 abbonamenti" (15, `mut`). The number counts up from 0 when the screen opens (smooth ease-out, 1.1 s, it **never passes** the final value).
- **Category bar:** 24 below, a 20-high bar in the style of the app icon (12 Nov 2026): flat solid pieces, corner radius 6, 4 gap, one per category, as wide as its share of the monthly spending, in the category's pastel colour, each with the soft shadow of the stacked bars (see Effects; same as Calendario). Under it a legend of the three biggest categories (dot 8, name 13 `ink`, amount 13 `mut`) plus "Altre N" for the rest. Left out, like in the total: paused subscriptions, running trials and subscriptions with an end (see Quanto dura?).
- **Upcoming strip:** a flat 16-radius band filled with the accent at 16%, clock icon, "2 rinnovi nei prossimi 7 giorni" (15, semibold), the sum of those renewals at the right (serif 17). Hidden when there are none.
- **Prove in corso (build 21):** running free trials (not paused) leave the list and sit here, above "Prossimi rinnovi": heading "Prove in corso" (serif 22) with the count (13, `mut`), then a flat 16-radius `tag` box with one row per trial (pastel circle 40, name serif 17, "finisce tra 5 giorni" 13 `mut`; at the right "Gratis" over "poi finisce" when it just ends, or "€ 8,99" over "poi € 8,99 al mese" when it becomes a subscription), thin lines between rows. Soonest end first. Tap opens the detail page.
- Then the heading "Prossimi rinnovi" (serif 22) with "in ordine di data" (13, `mut`) at the right (hidden when only trials are left). Order: by the date each row shows: the next charge, or for one that ends with no charge left ("finisce il 13 gen") its end day (build 23; it used to fall to the bottom).
- **Search row (Not built yet):** search field (24 radius pill) + filter button + sort button. The field must be able to shrink (`minWidth: 0` equivalent) so the buttons never get cut off.
- **Subscription rows:** a **ring** (56, 3 thick, `line` track, category colour, round ends) showing how far the current period has run, around a **48 circle** that fills the ring (no rounded square), filled with the pastel category colour at 70% and holding the category icon (22) in the dark ink of that colour. Then name (serif 17) with "Categoria · Mensile" (13, `mut`) under it; at the right the amount (serif 17) and under it when it renews. Renewals within 7 days get a small 8-radius tag filled with the category colour at 20% and `ink` text (13, semibold, "Oggi", "Domani", "tra 5 giorni"; it wiggles every few seconds); later ones are plain 13 `mut`. A subscription with an end shows "finisce il 13 gen" there instead. A thin line separates rows. Paused (build 21): ring empty, circle dimmed, "In pausa" with the pause icon. **A tap opens the detail page** (build 21; it used to open the edit sheet).
- **Swipe (12 Nov 2026, two buttons from build 12):** swipe a row to the left and two soft panels (each 76 wide, as tall as the row minus 8 above and below, radius 16, `tag` fill, 8 apart) show behind it: **Stop** (`stop.circle`, `ink`) on the left and **Elimina** (trash, `Theme.danger` red) on the right, each with its icon (20) over a 13 semibold word, popping when the swipe passes half way. While a button is too narrow for its word it shows **only the icon**; the word appears once it fits, so no text is ever cut by the button's edge while dragging. (Build 19; before it the button said "Interrompi", the buttons were 6 apart and the words got cut while dragging.) The buttons squash when pressed. When the finger lets go, the row keeps the finger's speed as it settles (`Motion.snap(velocity:)`, same spring as `snap`), so a flick never restarts from standstill. Only the swipe button says "Stop": the question, the Interrotti list and the rest of the app keep Interrompi / Interrotto. The row springs open (166) and rests; a tap on the open row closes it; only one row is open at a time. **Interrompi** asks "Interrompere «Netflix»?" ("Non sarà più contato nei totali e nel calendario. Lo storico resta nelle statistiche." / Interrompi, Annulla). **Elimina** asks "Eliminare «Netflix»?" and warns "Verrà eliminato anche tutto il suo storico dei pagamenti." (Elimina destructive / Annulla). Button taps give a soft haptic. Vertical scrolling is untouched: a UIKit gesture layer (`SwipeBridge`) only begins for clearly horizontal drags and owns all touches on the row (a swipe never counts as a tap and the page never scrolls during it). VoiceOver gets the Interrompi action. The old long-swipe-to-delete is gone.
- **Interrotti (build 12):** an interrupted subscription is cancelled but not erased: it gets `endedAt` (today), leaves Home's list and totals, the Calendario and the new "da confermare" payments, and its confirmed history stays in Statistiche. A collapsed **Interrotti** section (title, count, rotating chevron) sits at the bottom of Home and opens by itself right after you interrupt something. Its rows are muted ("Interrotto il 20 ago", "Terminato il 13 gen", or "Prova finita il 22 dic"; old amount and cycle); tap one to open its detail page; swipe for **Riattiva** (`arrow.uturn.backward`, accent) and **Elimina**. Riattiva restarts it **from today** (build 21): today is a payment, then every cycle from today; the months in between never turn into "da confermare". A payment already waiting when you interrupt stays confirmable.
- **Sort: Data** (next real charge first). Not built yet: other sorts (Nome A–Z, Prezzo, Categoria) and filters (Tutti, per categoria, per periodo mensile/annuale, Attivi/In pausa).

### Calendario (redesigned 12 Nov 2026: a timeline, not a month grid, because with few subscriptions most months would be empty; built in build 9)
- Title "Calendario" (serif 32) and under it "Prossimi 12 mesi · € total".
- **12-month strip:** twelve bars, one per month starting from the current one, as high as that month's total, stacked in category colours. Same style as the Home bar: flat pieces, radius 6, 4 gap, very soft neutral shadow (black 10%, blur 3, y 2; too strong a shadow hid the gaps). Yearly subscriptions show up as spikes. Month name (11, `mut`) under each bar. Tap a month: the others fade to 30%, a dot marks it, and the list shows only that month's renewals; tap it again to go back.
- **List below:** with no month chosen, each subscription's next renewal in date order, grouped as "Questa settimana", "Questo mese", "Prossimi mesi" (group title serif 22, with the group total and count at the right). **A tap on a renewal opens the subscription's detail page** (build 24, back button "‹ Calendario"; it used to open the edit sheet). With a month chosen: "Gennaio 2027" and all its renewals, or "Nessun rinnovo / Niente da pagare in questo mese." when empty.
- **Row:** day number (serif 22) over the month (11, caps, `mut`), a 40 pastel circle with the category icon, name (serif 17) with "Categoria · ogni mese/anno", amount at the right with "tra N giorni" under it.
- Motion like Home: bars grow up with a bounce one after the other, rows pop in one after the other, each page plays its entrance once: Home when the app starts, the others the first time you open them (never again when you come back). A month grid (switch Elenco / Mese) can be added later if it is missed.

### Statistiche (built in build 12)
Counts only **confirmed** payments, by their due date. Interrupted subscriptions keep their past payments here; only the "current cost" figures leave them out.
- Title "Statistiche" (serif 32) with the period under it ("Ultimi 3 mesi", "Novembre 2026", "2026").
- **Period buttons** (4 pills, selected = `ink` fill with `btnFg` text, others `tag`): **Mese** / **3 mesi** / **12 mesi** / **the calendar year** (the 4th button is labelled with the year, e.g. "2026"; tap it to select, tap it again to move to another year that has payments). There is no "Tutto" button: "Da quando usi Cycle" below covers the whole history.
- **Four tiles** in a 2×2 hairline cross: **Pagato** (confirmed payments total in the period), **Pagamenti** (count, "confermati"), **Costo mensile** (sum of the active subscriptions' monthly equivalents, yearly ones divided by 12), **Risparmiato** (what the interrupted subscriptions would cost per year, "all'anno · N interrotto/i", "—" when none). Costo mensile and Risparmiato do not depend on the period. A free trial that is still running is never a cost (decided 19 Nov 2026): it is left out of every current-cost figure, and Calendario, Home and Pagamenti show its first real charge after the trial.
- **Andamento:** one bar per month of cash actually paid, stacked pastel category pieces (same look as Calendario: radius 6, 4 gap, soft shadow, grow up with a bounce). Mese and 3 mesi show the last 6 months (months outside the period are dimmed), 12 mesi the last 12, a year January to December (empty months are thin stubs). Tap a bar: the others fade, a dot marks it and the line under the chart reads "Novembre 2026 · € 120,00 · 4 pagamenti".
- **Empty:** there is no whole-page empty message; each section shows its own short line when it has nothing ("Ancora nessun pagamento confermato in questo periodo.", "Nessun cambio di prezzo in questo periodo.", "Nessun abbonamento attivo.") (decided 15 Dec 2026).
- **Per categoria:** one row per category, biggest first: pastel circle with the category icon, name, "share % · N pagamenti", amount, a share bar in the category colour, a chevron. Tap a row to open the subscriptions inside it with their amounts. Empty: "Ancora nessun pagamento confermato in questo periodo."
- **Abbonamenti più cari:** the active subscriptions ranked by yearly cost (top 6): name, "€ x/mese · € y/giorno", yearly amount, bar relative to the top one.
- **Prezzi cambiati:** price changes found in the confirmed payment history inside the period (an amount different from the previous confirmed payment): "12,99 → 13,99 · da ago", "+€ 1,00" and "+7,70%"; the header shows the yearly effect ("+€ 12,00 all'anno"). Empty: "Nessun cambio di prezzo in questo periodo."
- **"Il tuo <anno>" (build 21):** see its own section below. Its button sits under the period buttons: whenever a year is picked, and on every period in December and January.
- **In breve** (2-column `tag` cards): Costo al giorno, Costo all'anno, Mensili · annuali (counts and the share of spending that is annual), **Da quando usi Cycle** (all-time confirmed total, "da novembre 2026"), Mese più caro (in the period), Addebito più grande (name · day).
- Left out on purpose: paid-vs-due comparison and a "Variazione" tile (yearly renewals skew any cash comparison month to month).
- Motion: title, period buttons, tiles and each section pop in one after the other, once. In Per categoria and Abbonamenti più cari every row pops in by itself when it is scrolled to, then its bar runs out from the left (build 24).
- Numbers never wrap (`€ 178,91` stays on one line).

### Il tuo <anno> (build 21, 17 Dec 2026)
A year in review, opened from Statistiche. The button shows **whenever a year is picked with the year pill** (any month, any year that has payments; build 22, 17 Dec 2026), and **in December and January on every period** (January looks back at the year before). Only once something was paid that year. A year still running (the current year before December) says **"finora"**: "Il tuo 2027 finora", subtitle "Da gennaio a oggi".
- **Button** (in Statistiche, **under the period pills** since build 22, because it follows them; build 21 had it under the title): a flat 16-radius `tag` block, "Il tuo 2026" (serif 22) over "L’anno in abbonamenti" (13 `mut`), chevron at the right, and a 4-high stripe along the bottom in that year's category colours (each as wide as its share). Squashes when pressed. It springs in with the rest of Statistiche, between the pills and the tiles, and also when it turns up because a year was picked (build 24).
- **Notification (build 23, 22 Dec 2026):** on **31 December**, at the time chosen in Impostazioni › Promemoria (default 9:00): "Il tuo 2026 è pronto!" / "Guarda il tuo anno in abbonamenti." A tap opens the page directly (an open sheet stays on top, so nothing typed is lost). It follows the "Avvisi di rinnovo" switch and is sent only if something was paid that year. The page never opens by itself (offered, not chosen).
- **Page** (rebuilt in build 23, 22 Dec 2026, with ideas from Scoot's yearly recap, approved in a preview; slides in, back button "‹ Statistiche", share icon at the top right). Centred: "Il tuo 2026" (serif 32), "Da novembre, quando hai iniziato a usare Cycle" (13 `mut`; "Da gennaio a dicembre" for a full year).
- **The ring** (260): drawn **exactly like the app icon** (tools/icon/make_icon.py): middle radius 96, width 0.40 × that, one piece per category in its pastel colour (biggest first, clockwise from the top), **6° gaps, straight cuts pointing at the centre, corners rounded by 12% of the width**. In the middle: "Speso" (13 `mut`), the amount in whole euros (serif 44, `€` 22 `mut`), "23 pagamenti" (13 `mut`).
- **Chips** under it, centred and wrapping: one per category, pastel capsule with dark text (13 semibold, "Streaming € 118").
- **The opening show:** the title springs up word by word; then the pieces of the ring land one at a time (from 55% size, turned −25°, with the bounce), each with its chip and a rigid tick that gets stronger, and **each adds its amount to the total** as it lands. With the last one the amount swells to 109% and the phone plays the "boing". About 1.7 s for the ring, never slower than 0.62 s a piece. Tapping the ring plays it again. What is below springs in **as it is scrolled to**, not on a timer. With Reduce Motion everything is simply in place.
- **I tuoi abbonamenti** (serif 22, total serif 17 at the right): one row per subscription paid that year, the most expensive first: pastel circle 40 with its icon, name serif 17, "12 pagamenti" 13 `mut`, amount serif 17, and a 6-high bar (radius 4) in its category colour, as long as its share of the first one. **The rows come in one at a time** (build 24), 0.28 s apart (quicker with a long list), and only once scrolled to: the row springs up from 54, its icon pops, then the bar runs out from the left (no overshoot) while the amount counts up from 0.
- **Tiles**, flat and **neutral** (`tag` fill, radius 16; label 13 `mut`, value serif 28, caption 13 `mut`), straight (never tilted). In Cycle a pastel colour always means a category, so the tiles stay grey. **A tile with nothing to say is not shown** (no zeros). Order: wide **Mese più caro** (with the small 12-month chart stacked in category colours); **Prezzi aumentati** (count, "+€ x all’anno") · **Prove finite** ("senza pagare nulla"); wide **Costo mensile** ("€ 43,73 → € 32,73", "da gennaio a dicembre"; only for a year tracked since January, and only if it changed); **Al giorno** ("in media": every payment spread over the days it pays for) · **Nel 2027** (what the subscriptions of today cost in a year, the same figure as on Home; "con gli abbonamenti di oggi"; only for the year just ended or running). A tile left alone in its row takes the whole width.
- **I momenti dell'anno** (serif 22; flat rows: name serif 17, detail 13 `mut`, value serif 22): **Settimana più cara** (Monday to Sunday), **Il più fedele** (most payments, at least 2), **Mese più leggero** (whole months only, from 3), **Più giorni senza addebiti** (longest stretch between two charges).
- **Condividi** (primary button at the end, and the icon at the top): one long picture of the whole page, 390 wide at 3x, in the current look, titled "Il mio 2026", amounts included.
- **Rejected** (22 Dec 2026): a coffee comparison ("Come 66 caffè al bar"); the cards Risparmiato, Aggiunti · interrotti, Nuovi abbonamenti and Interrotti (unclear or not interesting); Abbonamento più caro (the list says it better, and it counted a one-month subscription as if it lasted a year). Comparing with the year before waits for 2028: 2026 only covers two months.
- **No confetti** and no tilted tiles (tried in the preview, rejected 17 Dec 2026). Not like Home on purpose.

### Pagamenti
- **Payments to confirm (built 12 Nov 2026).** Each time a subscription renews, a payment for that day is created as "da confermare"; the person confirms it when the money has really gone. Nothing is ever marked paid by itself. Charges are only created from the day the subscription was added to the app (a Netflix from 2019 does not show years of old payments), only up to today, never for paused subscriptions or inside a free trial. A still-unpaid payment follows its subscription (edited date/cycle removes days that are no longer renewals; a new price updates only a payment due today, earlier waiting ones keep the price they were charged at); paid ones are never touched. Created when the app opens or returns to the front, and after saving a subscription.
- Title "Pagamenti" (serif 32) with "N da confermare · € total" under it ("Tutto confermato" when none).
- **Da confermare** (top, oldest first): rows with the pastel category circle (40), name, "12 nov · ieri" (13, `mut`), amount, and a mark on the right (empty ring = waiting; filled accent tick = confirmed, 44 touch area). Hint under the title while any are waiting: "Tieni premuta una riga per confermarla, toccala per cambiare l’importo". "Conferma tutti" pill in the header when there are two or more.
- **Hold to confirm (copied from the JustDid feel):** hold the WHOLE row for 0.7 s. An accent fill (45%) rises from the bottom with a bright 2pt top edge, the row squashes slightly (0.985), and the phone "winds up" as it fills (build 17): crisp rigid ticks that speed up (gap 0.11 s down to 0.03 s, about 11 ticks) and get stronger (0.4 to 1.0); at the top a "boing" (heavy 1.0, then medium 0.75, then light 0.5, about 0.08 s apart) with a small pulse (1.03). Undo (tap the tick) steps down: medium then soft. Conferma tutti: one quick rigid tap per payment (up to 6), then the boing. Let go early and the fill drains back (`Motion.snap`), nothing is confirmed. The hint line stays, like the confirmed rows, until the app restarts (so nothing jumps). A confirmed row **stays in Da confermare** with a lighter accent wash (22%), the detail line turns accent ("1 nov · confermato") and the tick is filled; it only moves to its month the next time the app starts. Tap the tick to take the confirmation back. VoiceOver gets a "Conferma pagamento" action.
- **Quanto hai pagato? (build 21):** a quick tap on a row in Da confermare or in the history (not on its tick) opens a sheet (32 corners, half the screen, `bg`): "Quanto hai pagato?" (serif 22), "Netflix · 17 dic" (15 `mut`), the amount in a 16-radius `tag` field (serif 32, `€` 22 `mut`), keyboard up at once. When the amount differs from the subscription's price, a switch appears: "Aggiorna anche il prezzo dell’abbonamento" / "Da questo pagamento in poi" (13 `mut`), on by default. "Conferma pagamento" (primary button) confirms the payment with that amount (and sets the new price if the switch is on). Never retroactive: earlier payments keep their amounts, so Prezzi cambiati and the totals change only from that payment's date. Holding still confirms at the expected price.
- **Prossimi 30 giorni:** each subscription's next renewal within 30 days, information only (no button). The earlier idea of a "Prossimo" tag was dropped: the section title says it.
- **History:** one group per month ("Novembre 2026", with total and count), confirmed payments newest first (those confirmed since the app started stay in Da confermare until the next start); tap a filled tick to take a confirmation back.
- **Tab badge:** the Pagamenti tab shows an accent capsule with the number of payments waiting (99+ max), popping in with a bounce.
- Not built yet: skipping a payment that was never made (for a cancelled subscription use Stop/Interrompi, which ends it from today).

### Dettaglio abbonamento (build 21, 17 Dec 2026)
- A page that **slides in from the right** when a subscription is tapped on Home (list, Prove in corso, Interrotti); the system back button "‹ Home" (accent) and edge swipe go back; **"Modifica"** (accent, 17) at the top right opens the usual edit sheet, without its delete row. The tab bar stays.
- Top, centred: the category circle (80, pastel at 70%, icon 32 in the category's ink) inside a **96 ring** (5 thick, `line` track, category colour, how far the current period has run; empty and dimmed when paused or interrupted); name (serif 28); "Streaming · Mensile" (13 `mut`; "In pausa", "In pausa fino al 1 mar 2027", "Interrotto il …" when so); the amount (serif 32) with "al mese" (15 `mut`).
- **Three numbers** between two thin lines, thin lines between them: **Prossimo addebito** ("3 gen" / "tra 17 giorni"; "In pausa"; "—"), **Speso finora** (confirmed total / "5 pagamenti"), **All'anno** (no caption). Label 13 `mut`, value serif 22, caption 13 `mut`.
- **Facts** (flat rows, label 15 `mut` left, value 15 `ink` right): Categoria, Ciclo ("Ogni mese"), Iniziato il (first payment), Promemoria ("1 giorno prima" / "No"), and only when set: Prova gratuita ("fino al 22 dic · poi finisce"), Quanto dura ("3 pagamenti"), Note. **No payment method** (not tracked).
- **Storico pagamenti** (serif 22, total at the right): payments up to today, newest first: day (serif 22) over month (11 `mut`, capitals), amount (serif 17) over "Confermato" / "Da confermare" (13 `mut`), a filled accent tick or an empty ring (24). When the price changed between two confirmed payments, a small centred pill sits between them: "12,99 → 13,99" (13 `mut`, `tag` fill, radius 8, arrow icon).
- **Actions** (flat rows, icon 20 + word 15): **Metti in pausa** (`pause.circle`) or **Riprendi** (`play.circle`) when paused, or **Riattiva** (`arrow.uturn.backward.circle`) when interrupted; **Interrompi** (`stop.circle`); **Elimina abbonamento** (trash, red). Each asks first: pause with its sheet, the others with a dialog ("Riprendere «Netflix»?" / "Oggi è un pagamento, poi ogni 17 del mese."; Interrompi and Elimina as on Home). Elimina leaves the page first, then deletes.
- **Metti in pausa (sheet, 32 corners, 300 high):** "Metti in pausa Netflix" (serif 22), pills **Finché non lo riprendo** (default) / **Fino al…**; with a date: "Riprende il" and a date picker (tomorrow or later); "Metti in pausa" (primary button). Paused: stays in the Home list as "In pausa", out of totals, no new payments or reminders. **Riprendi, and a pause reaching its date, restart it from that day:** that day is a payment, then every cycle from there. Past payments are never changed.
- Motion: the blocks pop in one after the other, the history row by row as it is scrolled to (build 24); the ring draws with the bounce.

### Impostazioni
- A sheet with 32 top corners (see Radius), about **94%** of the screen high (build 20), never full height: at full height the iPhone shrinks Home behind it into a card with small corners, which clashed with the 32 ones. Content scrolls.
- Sections as flat rows: **Aspetto** (Tema: Automatico/Chiaro/Scuro; Colore principale), **Promemoria**, **Dati** (Esporta, Importa, automatic backups, diagnostics), **Informazioni** (version, "Privato" and the database path). Not built yet: **Lingua** (Italiano / English) and **Categorie**.
- **Promemoria (built in build 16, 23 Nov 2026):** a switch "Avvisi di rinnovo" (on by default; "Quanti giorni prima lo scegli in ogni abbonamento, in Più dettagli.") and, when on, "Ora dell'avviso" (time picker, default 9:00). If notifications for Cycle are off in iPhone Settings, a line says so with "Apri Impostazioni iPhone". Below the time, **Invia un avviso di prova** (bell icon, build 17) sends a sample reminder in 5 seconds, worded like the real one for the subscription that renews next, with "Arriva tra 5 secondi, anche con l’app aperta." under it for a moment. Reminders also show as a normal banner while Cycle is open (build 17; before that iPhone silently dropped them). Each subscription keeps its own switch and days before (0–30, default on, 1 day) in the form's Più dettagli › Promemoria.
- **Renewal reminders:** planned on the phone (local notifications). Each active subscription with its switch on gets a reminder for its next 2 real charges (interrupted, paused and in-trial renewals get none), at the chosen time, N days before. Text: "Netflix si rinnova domani" / "€ 13,99" ("oggi", "domani", "tra N giorni"; the payment method was removed in build 21). The first charge after a free trial that becomes a subscription: "La prova di Disney+ sta per finire" / "Primo addebito domani: € 8,99". A trial that just ends (build 21): one reminder, "La prova di Disney+ finisce domani", no text under it, and nothing after. Re-planned whenever the app opens, any subscription changes, or the settings change; at most 60 (iPhone allows 64 per app). A reminder whose time has already passed is not sent.
- Row icons never touch the separators (16 gap).

### Stati vuoti
See Empty states.

---

## Components

- **Every button reacts when pressed** (build 19): it squashes and springs back with `Motion.press` (`PressStyle`; rows 0.98, pills 0.94, colour dots 0.85). None only dims, none does nothing. A confirmed payment in Pagamenti squashes too, since a tap opens its amount (build 24).
- **Primary button:** accent fill, `btnFg` text, 17 semibold, height 48, 24 radius, full width in sheets; squashes to 0.96 when pressed.
- **Secondary button:** no fill, thin `line` border, `ink` text, same size.
- **Chip / segmented:** `tag` fill, 24 radius; the selected one is accent fill with `btnFg` text.
- **Tag:** `tag` fill, 8 radius, 13 text, 8 horizontal / 4 vertical padding.
- **Toggle:** the custom bouncy switch, see On/off switches.
- Not built yet (no screen uses them): **Logo tile** (16 radius, 40×40 in lists, 64×64 in detail; tinted background with the service's initial in serif; unknown service: initial on `tag`) and **Progress bar** (4 high, 4 radius, accent on `tag`). Rows use the progress ring instead.

## Status and destructive states

- **No red, with one exception (12 Nov 2026): deleting.** The trash icon and the word "Elimina" (the swipe-to-delete panel, the delete row in the edit form, and "Elimina abbonamento" on the detail page) are red (`Theme.danger`, `#C23A30` light, `#FF7066` dark). Nothing else is red; statuses stay icon + word in `ink`/`mut`.
- Status is told by **words**, not colour alone (as the app does it, confirmed 15 Dec 2026):
  - Attivo — no mark; "tra N giorni" in plain 13 `mut`.
  - Renewal within 7 days — small tag in the category colour at 20% with `ink` text ("Oggi", "Domani", "tra 5 giorni").
  - With an end — "finisce il 13 gen" (13 `mut`).
  - Interrotto / Terminato / Prova finita — in the Interrotti list, muted row with "Interrotto il 20 ago", "Terminato il 13 gen" or "Prova finita il 22 dic" (a trial that just ended, build 21), no icon.
  - Prova gratuita — "Prova" in the row's subtitle; while running it sits in the Prove in corso box with "finisce tra N giorni".
  - In pausa (build 21) — pause icon + "In pausa", `mut` text.
- Caution (sand): `#A8742A` on light (3.6:1, so only with an icon and a word, never alone), `#E0AA55` on dark (8.9:1). Used for "price changed" and "trial ending" notes.
- **Elimina:** a row with a trash icon and the word, in red (`Theme.danger`, like the swipe action). It always asks first with a confirmation dialog: title "Eliminare «Netflix»?", buttons "Elimina" (destructive role) and "Annulla".

## Icons

- SF Symbols only, **regular** weight, 17 pt in rows, 22 pt in the tab bar.
- One icon per meaning, used everywhere the same:
  home `house`, calendar `calendar`, stats `chart.xyaxis.line`, payments `creditcard`, add `plus`, search `magnifyingglass`, filter `line.3.horizontal.decrease`, sort `arrow.up.arrow.down`, settings `gearshape`, profile `person`, pause `pause.circle`, delete `trash`, edit `pencil`, renewal `arrow.triangle.2.circlepath`.
- Icon colour follows the text it sits next to (`ink` or `mut`); accent only for the active tab and the +.

## Categories

- Each subscription has exactly one category. Starting list (name, icon): Streaming `play.rectangle`, Musica `music.note`, Software `laptopcomputer`, Cloud `cloud`, Giochi `gamecontroller`, Notizie `newspaper`, Salute e sport `heart`, Casa `house`, Assicurazioni `checkmark.shield`, Altro `ellipsis`.
- Icons are SF Symbols, regular weight. In the add/edit form the category picker uses **coloured category tiles** (pastel fill, dark icon) that bounce when picked (13 Nov 2026; replaces the plain line icons of 11 Nov). Each category has a **colour**. **Pastello** was chosen on 12 Nov 2026 (the hues of the app icon in soft tones, the same in light and dark): Salute e sport Lime `#CFE0A0`, Streaming Burro `#F2DC9B`, Musica Rosa `#D9A8CC`, Giochi Menta `#A5DAD6`, Cloud Cielo `#A9C9F5`, Casa Pesca `#F5C49A`, Software Salvia `#A8D8B9`, Notizie Lavanda `#BFC3F0`, Assicurazioni Corallo `#EFB9AB`, Altro neutral `#CFCBC4` (same soft set as before, re-assigned on 12 Nov evening so the user's own Cloud, Software and Streaming are blue, green and butter yellow, clearly apart; a stronger re-spread was tried and rejected) (in `CategoryPalette`; a user-made category gets the next colour). The colour is shown on the row ring, the icon circle, the category bar and the legend. **A pastel icon on a pastel circle cannot be read**, so the category circle is filled with the pastel at 70% and the icon inside is the pastel mixed with dark (42% colour, 58% `#2A2520`, `CategoryPalette.ink`). Starting categories keep their old order (Streaming 1, Musica 2, Giochi 3, Cloud 4, Casa 5, Software 6, Notizie 7, Assicurazioni 8, Altro 9, Salute 0).
- **Not built yet:** editing categories in Impostazioni → Categorie (add, rename, change icon, delete; own categories pick their icon from a grid of SF Symbols).
- "Altro" cannot be deleted. Deleting any other category moves its subscriptions to "Altro".
- Rows in the Categorie screen: icon (24) · name (15) with 16 between, 56 high, thin line between rows.

## Empty states

Every list has one. Layout: centred, simple line icon (44 pt, `mut`), a serif 22 title, one 15 `mut` sentence, and (where useful) one accent button. No illustrations.

| Screen | Title | Text | Button |
|---|---|---|---|
| Home (no subscriptions) | Nessun abbonamento | Aggiungi il primo per vedere quanto spendi. | Aggiungi abbonamento |
| Search with no results (Not built yet) | Nessun risultato | Prova con un altro nome o filtro. | — |
| Calendario (month with nothing) | Nessun rinnovo | Niente da pagare in questo mese. | — |
| Statistiche | no whole-page message: each section has its own line (see Statistiche) | | |
| Pagamenti | Nessun pagamento | Qui vedrai lo storico dei pagamenti. | — |

## Motion and haptics

- Springs only for UI changes: `.spring(response: 0.35, dampingFraction: 0.85)` for everyday changes; no linear or ease-in-out. Two exceptions: **counting a number up** uses a plain ease-out (it must land exactly on the value without passing it), and Reduce Motion (below).
- **Springy and bouncy on purpose (12 Nov 2026):** things arriving on screen jump up with a bounce (`Motion.bounce`, response 0.6, damping 0.62), one after the other (about 0.08 s apart). The category bar glides open from the left with a spring that does NOT overshoot (`Motion.glide`; an overshoot stretched it past the screen edge); the ring on each row draws with the same spring. Buttons and rows squash when pressed and spring back with a wobble (`Motion.press`, damping 0.5); the + also spins 135°. A "tra 5 giorni" style tag wiggles once every few seconds.
- **Entrances wait to be seen (build 24, 22 Dec 2026):** a block pops in only when its top edge is on screen; what is further down waits until it is scrolled to. The one-after-the-other delays count from the moment the screen starts to arrive, so something added, or shown because a month or a period was picked, comes in at once, with no empty pause. A ring or a bar inside a block starts after its own block (`popIn`, `EntranceClock`, `GrowUp` in `Theme.swift`). With VoiceOver on nothing waits, so everything can be read.
- **Nothing jumps (build 24):** a change of state on screen (paused, confirmed, options opened by a switch) always moves with a spring, never in one step.
- Tab change, filter change, sort change: cross-fade with the spring.
- Sheets use the system presentation.
- Haptics, as the app has them (confirmed 15 Dec 2026). **Nothing else vibrates**: a new vibration is added here first.
  - `.selection` tick: tabs, pills and chips, filters/period buttons, chart bars, category rows, switches, the gear button, a swiped row crossing the point where it will stay open.
  - `.light` tap: the +, "Aggiungi abbonamento" on the empty Home, export of a backup or diagnostics.
  - `.success`: saving a subscription, restoring a backup, "Conferma pagamento" in Quanto hai pagato? (build 21).
  - `.warning`: the missing-data alarm.
  - Soft taps: the Stop and Elimina swipe buttons, interrupting, reactivating and deleting a subscription; the detail page's action rows, pausing and resuming (build 21).
  - Hold to confirm a payment: the winding-up ticks and the boing; undo steps down; Conferma tutti plays a cascade then the boing (see Pagamenti).
  - Il tuo <anno>: one rigid tick for each piece of the ring, then the boing (build 23).
- Respect "Reduce Motion": no bouncing, counting or wiggling; things simply appear (`Motion.reduced`).

## Language

- **Italian is the default**, **English is switchable** in Impostazioni → Lingua.
- **Not built yet:** the English switch and the string catalogue. Today every text is written in Italian directly in the views. The plan: all text goes through a string catalogue (`Localizable.xcstrings`), no hard-coded text in views. Dates and money use the system formatters with the chosen locale (`€ 74,12` in Italian, `€74.12` in English).
- Keep Italian strings short: they must fit one line at 15 pt on the smallest iPhone.

## Before shipping any screen

- [ ] Light mode and dark mode both checked; accent checked in at least Bosco and Nero.
- [ ] Every colour is a token, every size/spacing/radius is from the lists above.
- [ ] No shadows, gradients, cards or red anywhere, except the exceptions listed under Effects and the red delete icon and word.
- [ ] Nothing touches a separator line; no double lines.
- [ ] Amounts are serif, monospaced digits, single line.
- [ ] Every string comes from the catalogue, in Italian and English.
- [ ] Status never relies on colour alone.
- [ ] Empty state exists and matches the table.
- [ ] Smallest iPhone (SE) and largest (Pro Max) both look right; Dynamic Type at large sizes does not break the layout.
- [ ] Haptics and motion match the section above.


## Nuovo abbonamento / Modifica (sheet, 13 Nov 2026)
- The same sheet adds and edits. It is a **sheet that slides up and does not cover the whole screen**: stays at **one height, about 88% of the screen** (never jumps to full screen, also not when the keyboard opens; the content scrolls), shows the grabber, 32 corner radius. Field labels 13 `mut`, values 15 `ink`. While the keyboard is up a round 48 down-arrow button sits left of the save button and lowers it.
- Top to bottom: title and a **round close button** (36 circle, `tag` fill, × icon; it turns a little when pressed; no "Chiudi" text); a **live preview** of the real list row (dashed ring until there is a name; the icon circle and the amount jump when category or amount change); "Come si chiama?" (serif 28) with quick suggestion chips (Netflix, Spotify, iCloud+, YouTube Premium, Disney+, Amazon Prime: one tap fills the name and picks the category); "Quanto costa?" with a huge serif 64 amount; coloured category tiles that bounce when picked; "Ogni quanto si rinnova?" as pills (Ogni mese / Ogni anno / Altro…); "Primo pagamento" as pills (Oggi / Domani / Scegli data…); "Quanto dura?" (see below); a folded "Più dettagli" (free trial, reminder, notes; the payment method was removed in build 21); delete row when editing (not when opened from the detail page, which has its own).
- **Quanto dura? (build 18, 14 Dec 2026):** a form section after "Primo pagamento" with two pills, **Si rinnova sempre** (default) and **Per un periodo**. Per un periodo shows a stepper ("1 pagamento", "3 pagamenti"; the first payment included, 1–99) and "Ultimo pagamento il 14 dic · finisce il 13 gen". Stored as `paymentLimit`. Such a subscription: never counts in Home's "al mese"/"all'anno" or in Statistiche's current-cost figures (Costo mensile, Costo al giorno/all'anno, Mensili · annuali, Abbonamenti più cari) nor in Risparmiato; Calendario, Pagamenti and reminders never show a charge after its last payment; its confirmed payments count in the statistics like any other. On Home its row shows "finisce il 13 gen" (or "finisce oggi/domani") where "tra N giorni" goes; the subtitle stays as usual ("Sport · Mensile"). The day after its end it moves to Interrotti by itself as "Terminato il 13 gen". Riattiva lifts the limit (it renews again from today); editing it back to "Si rinnova sempre" does the same while it is still running.
- **Prova gratuita (build 21):** with the switch on: "Fine della prova" (date) and **"Alla fine della prova"** with two pills, **Finisce** (default for a new trial) and **Diventa un abbonamento**. Finisce: no payments at all; it is left out of the totals like a subscription with an end; one reminder before its last day; the day after, it moves to Interrotti as "Prova finita il 22 dic" (Riattiva starts it from that day as a normal subscription). Diventa un abbonamento: the first charge after the trial arrives in Da confermare as usual. Trials made before build 21 behave as Diventa un abbonamento (`trialEndsAtEnd` false).
- The save button is pinned at the bottom, dim until name and amount are there; on save it says "Aggiunto!" and confetti in the category colours bursts out before the sheet closes (editing just closes).

## On/off switches (12 Nov 2026)
- One custom switch everywhere (`BounceToggleStyle`), flat like the rest of the app: no shadow, 56 x 32 pill track, 24 round knob. Off: quiet `tag` track with a thin line, grey knob. On: accent track, light knob. The knob stretches while pressed, slides with a small bounce, a light tap is felt. Calmer than Scoot's. Reduce Motion: it just switches.
