# Cycle — DESIGN.md

**Read this whole file before touching any UI.** It is the locked design for Cycle (working name). Every screen, colour, spacing value and animation comes from here. If something is not listed here, ask before inventing it. Changes to this file need the owner's approval.

The approved visual reference is the design preview "Cycle – anteprima del design (bozza 7)". If this file and the preview ever disagree, ask.

---

## Direction

- **Light, flat, calm.** Everything lives on one plane. No cards, no shadows, no floating panels. Structure comes from thin lines and white space.
- **Serif for headings and numbers, sans for everything else.** Money and totals are the heroes, so they get the serif.
- **One accent colour**, used sparingly: buttons, progress, the active tab, the selected state.
- iPhone only. Portrait only. Android is deferred.
- Light is the default. Dark mode exists as an option (see Dark mode).

## Font

| Use | Font | Notes |
|---|---|---|
| Headings, big numbers, amounts | **New York** (system serif), **bold (700)**, letter-spacing −0.01 em | `.font(.system(size:, weight: .bold, design: .serif))` + `.tracking(-size × 0.01)` |
| Labels, body, buttons, tab bar | **SF Pro** (system) | default |

Type sizes (pt): **11, 13, 15, 17, 22, 28, 32**. No other sizes.

| Size | Use |
|---|---|
| 11 | tab bar labels, chart axis labels, tiny captions |
| 13 | secondary text, eyebrow line, dates, tags, tile labels |
| 15 | body, list row names |
| 17 | row amounts, buttons, section titles |
| 22 | stat tile numbers, detail headings |
| 28 | big tile numbers on Home, section hero text |
| 32 | screen titles and greeting ("Ciao, Roberto", "Calendario"), the amount on the detail screen |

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
- Icons next to section titles keep **8** from the text and **16** from any separator line. Never touch a line.
- No double lines: when two blocks meet, only one separator is drawn.
- Reset default SwiftUI paddings on buttons and text fields (`.buttonStyle(.plain)`, explicit padding only).

## Radius

| Radius | Use |
|---|---|
| **24** | pills: buttons, chips, search field, segmented controls, the + button (full circle) |
| **16** | squares: logo tiles, inputs, sheets, grouped option blocks |
| **8** | tags (e.g. "Mensile", "Prova") |
| **4** | progress and chart bars |

No other radii.

## Effects

- **None.** No shadows, no blurs, no gradients.
- Exceptions (only these): the tab bar uses a plain `bg` fill with a thin top line; sheets use the system sheet presentation with its own dimming.
- Separators: 1 pt, `line` colour, full width inside the 16 margin, never edge to edge except in the tab bar.

---

## Navigation

**Tab bar** (bottom, thin top line, `bg` fill): four tabs and one centre button.

`Home` · `Calendario` · **( + )** · `Statistiche` · `Pagamenti`

- The centre **+** is a round accent button (24 radius = circle), slightly larger than the tab icons, opens **Nuovo abbonamento** as a sheet.
- Active tab: accent icon + accent label. Inactive: `mut`.
- **Impostazioni** is reached from the round profile chip at the top right of Home (icon only, no name).

---

## Screens

### Home
- Top: eyebrow (13, `mut`, sentence case): profile name · today's date ("Personale · mercoledì 11 novembre"), 8 below it the greeting title (serif 32, "Ciao, Roberto"). The profile button is **icon only, accent colour, no background or border**, at the right; it never pushes the title to a second line.
- Under the header, an optional status line (15, semibold, accent colour), e.g. "2 in arrivo" with a small icon. Hidden when there is nothing to say.
- **2×2 totals grid, flat**, in this order: Rinnovi in arrivo (count), Abbonamenti (count), Totale mensile, Totale annuo. Each tile: label on the left (13, `mut`) and a 24 pt icon on the right (`mut`), then 16 below, the number (serif 28). The number of "Rinnovi in arrivo" is in the accent colour, the others in `ink`. Tiles are separated only by thin lines (a cross), no boxes: 24 below the header, a line above and below each row, and a line between the two columns. Left tiles have 16 right padding, right tiles 16 left padding.
- **Search row:** search field (24 radius pill) + filter button + sort button. The field must be able to shrink (`minWidth: 0` equivalent) so the buttons never get cut off.
- **Subscription rows:** logo tile (16 radius, 40×40, coloured initial or logo), name (15), category/period tag (13, `mut`), amount at the right (serif 17) with the next renewal ("tra 5 giorni") under it (13, `mut`), and a thin **renewal progress bar** (4 radius, accent on `tag` track) showing how far the current period has run.
- **Default sort: Data** (next renewal first). Other sorts: Nome A–Z, Prezzo, Categoria.
- Filters: Tutti, per categoria, per periodo (mensile/annuale), Attivi/In pausa.

### Calendario
- Month grid, week starts Monday. Today is a filled accent circle. Days with renewals show a small accent dot (or up to three, then a "+").
- Tapping a day lists that day's renewals below the grid as normal rows.
- Month switcher with chevrons, month name in serif.
- Day cells use no margins of their own; spacing comes from the grid.

### Statistiche
- **Period picker** (segmented, 24 radius): Questo mese / 3 mesi / 12 mesi.
- **Four stat tiles** (flat, same cross layout as Home): Totale periodo, Pagamenti (count), Media, Variazione (with arrow ↑/↓ and %).
- **Trend chart:** line/area for the period, accent colour, `tag` grid lines, axis labels 11 `mut`. Chart text has no stroke, no bold.
- **By category:** rows with name, amount, share bar (4 radius).
- Numbers never wrap (`€ 178,91` stays on one line).

### Pagamenti
- List of past and upcoming payments grouped by month (month header: serif 17).
- Row: logo tile, name, date (13 `mut`), amount at the right. Upcoming ones carry the tag "Prossimo".

### Dettaglio abbonamento
- Big logo tile, name (serif 28), amount + period (serif 32).
- Fact list (flat rows with thin lines): Prossimo rinnovo, Ciclo, Categoria, Metodo di pagamento, Promemoria, Note, Iniziato il.
- Renewal progress bar at the top.
- Actions at the bottom as flat rows: **Modifica**, **Metti in pausa**, **Elimina** (see Status and destructive states).
- Payment history for this subscription below the facts.

### Nuovo / Modifica
- Sheet. Title in serif 22. Fields as flat rows with thin lines: Nome, Importo, Ciclo (mensile / annuale / personalizzato), Prima data, Categoria, Metodo di pagamento, Promemoria, Note.
- Primary button "Salva" (full width pill, accent), disabled until Nome and Importo are valid.
- Field label 13 `mut`, value 15 `ink`. Labels and values use their own colours; never let a section style override them.

### Impostazioni
- Sections as flat rows: **Aspetto** (Tema: Automatico/Chiaro/Scuro; Colore principale), **Lingua** (Italiano / English), **Promemoria** (default time, days before), **Categorie**, **Dati** (Esporta, Importa), **Informazioni** (version).
- Row icons never touch the separators (16 gap).

### Stati vuoti
See Empty states.

---

## Components

- **Primary button:** accent fill, `btnFg` text, 17 semibold, height 48, 24 radius, full width in sheets.
- **Secondary button:** no fill, thin `line` border, `ink` text, same size.
- **Chip / segmented:** `tag` fill, 24 radius; the selected one is accent fill with `btnFg` text.
- **Tag:** `tag` fill, 8 radius, 13 text, 8 horizontal / 4 vertical padding.
- **Logo tile:** 16 radius, 40×40 in lists, 64×64 in detail; tinted background with the service's initial in serif. Unknown service: initial on `tag`.
- **Toggle:** system toggle tinted with accent.
- **Progress bar:** 4 high, 4 radius, accent on `tag`.

## Status and destructive states

- **No red.** The app never uses red for anything.
- Status is told by **shape + word**, not colour alone:
  - Attivo — no mark.
  - In pausa — pause icon + the word "In pausa", `mut` text.
  - Scade presto (renewal within 3 days) — clock icon + "Tra 2 giorni", ink text, bar in accent.
  - Scaduto/terminato — dash icon + "Terminato", `mut` text.
  - Prova gratuita — tag "Prova" with the days left.
- Caution (sand): `#A8742A` on light (3.6:1, so only with an icon and a word, never alone), `#E0AA55` on dark (8.9:1). Used for "price changed" and "trial ending" notes.
- **Elimina:** an ink-coloured row with a trash icon and the word. It always asks first with a confirmation dialog: title "Eliminare «Netflix»?", buttons "Elimina" (destructive role) and "Annulla".

## Icons

- SF Symbols only, **regular** weight, 17 pt in rows, 22 pt in the tab bar.
- One icon per meaning, used everywhere the same:
  home `house`, calendar `calendar`, stats `chart.xyaxis.line`, payments `creditcard`, add `plus`, search `magnifyingglass`, filter `line.3.horizontal.decrease`, sort `arrow.up.arrow.down`, settings `gearshape`, profile `person`, pause `pause.circle`, delete `trash`, edit `pencil`, renewal `arrow.triangle.2.circlepath`.
- Icon colour follows the text it sits next to (`ink` or `mut`); accent only for the active tab and the +.

## Categories

- Each subscription has exactly one category. Starting list (name, icon): Streaming `play.rectangle`, Musica `music.note`, Software `laptopcomputer`, Cloud `cloud`, Giochi `gamecontroller`, Notizie `newspaper`, Salute e sport `heart`, Casa `house`, Assicurazioni `checkmark.shield`, Altro `ellipsis`.
- Icons are the same thin line icons as everywhere else (SF Symbols, regular weight, `ink`), no tiles, no colour. Decided by the user on 11 Nov 2026 after seeing an example of the plain line style.
- Categories are editable in Impostazioni → Categorie: add, rename, change icon, delete. Own categories pick their icon from a grid of SF Symbols.
- "Altro" cannot be deleted. Deleting any other category moves its subscriptions to "Altro".
- Rows in the Categorie screen: icon (24) · name (15) with 16 between, 56 high, thin line between rows.

## Empty states

Every list has one. Layout: centred, simple line icon (44 pt, `mut`), a serif 22 title, one 15 `mut` sentence, and (where useful) one accent button. No illustrations.

| Screen | Title | Text | Button |
|---|---|---|---|
| Home (no subscriptions) | Nessun abbonamento | Aggiungi il primo per vedere quanto spendi. | Aggiungi abbonamento |
| Search with no results | Nessun risultato | Prova con un altro nome o filtro. | — |
| Calendario (empty day) | Nessun rinnovo | Niente da pagare in questo giorno. | — |
| Statistiche (no data) | Ancora nessun dato | Le statistiche appariranno dopo i primi pagamenti. | — |
| Pagamenti | Nessun pagamento | Qui vedrai lo storico dei pagamenti. | — |

## Motion and haptics

- Springs only: `.spring(response: 0.35, dampingFraction: 0.85)` for UI changes; no linear or ease-in-out.
- Tab change, filter change, sort change: cross-fade with the spring.
- Progress bars and chart lines animate in once when the screen appears (0.6 s spring).
- Sheets use the system presentation.
- Haptics: `.selection` on chip/segment changes, `.light` impact on tapping the +, `.success` notification on saving, `.warning` when the delete confirmation appears. Nothing else vibrates.
- Respect "Reduce Motion": swap springs for a plain fade.

## Language

- **Italian is the default**, **English is switchable** in Impostazioni → Lingua.
- All text goes through a string catalogue (`Localizable.xcstrings`). **No hard-coded text in views.** Dates and money use the system formatters with the chosen locale (`€ 74,12` in Italian, `€74.12` in English).
- Keep Italian strings short: they must fit one line at 15 pt on the smallest iPhone.

## Before shipping any screen

- [ ] Light mode and dark mode both checked; accent checked in at least Bosco and Nero.
- [ ] Every colour is a token, every size/spacing/radius is from the lists above.
- [ ] No shadows, gradients, cards or red anywhere.
- [ ] Nothing touches a separator line; no double lines.
- [ ] Amounts are serif, monospaced digits, single line.
- [ ] Every string comes from the catalogue, in Italian and English.
- [ ] Status never relies on colour alone.
- [ ] Empty state exists and matches the table.
- [ ] Smallest iPhone (SE) and largest (Pro Max) both look right; Dynamic Type at large sizes does not break the layout.
- [ ] Haptics and motion match the section above.
