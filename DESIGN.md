# DESIGN.md — Scoot

**Read this whole file before touching any UI.** Every screen is built from these rules and nothing else.
If a screen needs something that isn't defined here, add it here first, then use it.
Never hard-code a colour, size, radius, shadow or gradient in a view. Use the tokens below.

## Direction

Warm Paper. Soft, warm, bookish: cream pages, brown ink, one amber accent.
Light only. Dark mode is parked, not forgotten: do not add dark values yet.

## Font

- **Serif: New York** (system serif). SwiftUI: `.system(size:, weight: .bold, design: .serif)`. Used for headlines, big numbers, row titles.
- **Sans: SF Pro** (system). Used for labels, body, buttons, captions.
- No bundled fonts. (Source Serif and Inter from the first build are removed.)
- Figures: serif bold, lining and tabular (`.monospacedDigit()`).
- Labels above values ("eyebrows"): sans 13, +0.04 em tracking, `muted`, **sentence case, never uppercase**.
- Type sizes: 11, 13, 15, 17, 22, 28, 32, 40, 56. Nothing else on screens, with one exception: **72, only for the km number of the monthly recap**.
- The shared recap image is a picture, not a screen, and has its own sizes: title serif 30, grid figures serif 20, "Scoot" badge sans 12 (badge corners 7). They are never used on a screen.

## Palette: five tokens

| Token | Hex | Use |
|---|---|---|
| `bg` | `#F8F1E4` | Screen background |
| `surface` | `#FFFDF8` | Cards, chips, tab pills, inputs, text on accent |
| `ink` | `#4A2F20` | Primary text, selected states |
| `muted` | `#7A634F` | Secondary text, labels, inactive icons |
| `accent` | `#B85C10` (default) | Buttons, active tab, key figures, status text, glow |

Derived values (not extra tokens):
- `line` = `ink` at 14% opacity. Hairlines, card borders, dividers.
- `glow` = `accent` at 24% opacity.
- Text on `accent` is always `surface`.
- Chart series: `accent` at 100%, 55% and 28%. Use these, in this order, for stacked bars and split bars. No other chart colours exist.

### Accent is the one user-changeable token

Settings → "Colore principale" offers exactly these six presets. `bg`, `surface`, `ink`, `muted` never change.
Stored as a preset id in `@AppStorage("accent")`, default `amber`. Views read it from the environment, never from a hex.

| Id | Name | Hex | Button text contrast | Accent-as-text contrast |
|---|---|---|---|---|
| `amber` | Ambra | `#B85C10` | 4.5 | 4.1 |
| `terracotta` | Terracotta | `#C8452C` | 4.8 | 4.3 |
| `forest` | Bosco | `#2F7A55` | 5.1 | 4.6 |
| `sea` | Mare | `#2F6DB5` | 5.2 | 4.7 |
| `plum` | Prugna | `#8E3F7B` | 6.6 | 5.9 |
| `graphite` | Grafite | `#4F5560` | 7.4 | 6.7 |

Rules: any new preset must reach 4.5:1 for `surface` text on it. Accent as text only at 17 pt semibold or larger, or as icons and graphics.

## Spacing: 8px scale

`8, 16, 24, 32, 40, 48, 56, 64`. Every padding, gap, margin and frame size is one of these.
Screen edge padding 16. Gap between sections 24 to 32. Tap targets 40 minimum, 48 preferred.
Hairlines are 1 pt. No 4, 12, 20 or other off-scale values.

## Radius: 24, with four listed exceptions

**24 everywhere:** cards, buttons, chips, inputs, icon squares, swatches, toggles, tab pills, sheets, pop-up cards.
SwiftUI clamps to half the shorter side, so 48-high items read as full pills. Do not invent other radii.

**Exceptions, all small shapes where 24 would turn them into circles or pills. There are no others:**
- **Bars: 4.** Month bars (Home, Stats), km bars (Stats) and week bars (monthly recap). Columns keep the same small radius whatever their height.
- **Legend squares: 3.** The 10 pt squares in the Home month legend.
- **Photo tiles: 12.** The 88 x 112 pt photo tiles in forms.
- **Alarm icon: 16.** The 48 pt icon square at the top of the missing-data alarm stays a rounded square; at 24 it would turn into a circle (user's choice, 16 Dec 2026).
(The shared recap image has its own badge corner; see Font.)

## Effects: no gradients or shadows unless listed here

Only these seven exist. Everything else is flat.

1. **Header glow.** One radial gradient, `glow` fading to transparent, from the top-left, at most 300 pt tall, behind the top of root tab screens (Home, Stats, Fuel, Profile) and the pages opened from them. Not on sheets or forms. The one other place is the shareable recap images, monthly and yearly (pictures, not screens).
2. **Frosted tab pill.** The tab capsule: `surface` at 55% over a background blur, 1 pt border of `surface` at 70%.
3. **Card shadow.** y 8, blur 24, `ink` at 12%. Allowed on cards, chips, icon squares and the primary button. Nowhere else.
4. **Bar shadow.** A stronger two-layer shadow for the floating menu bar only (tab capsule and + button): y 14, blur 36, `ink` at 30%, plus y 3, blur 8, `ink` at 18%.
5. **Toggle knob shadow.** A soft shadow under the toggle knob only: y 2, blur 6, `ink` at 25%.
6. **Pop-up card shadow.** A deep, soft shadow under the centred cards that float over a dimmed screen: y 12, blur 48, `ink` at 35%. Only on the last-two-stretches pop-up and the missing-data alarm.
7. **Recap bottom fade.** A vertical fade from transparent to `bg` behind the pinned "Condividi" and "Chiudi" buttons of the monthly and yearly recap sheets, so content scrolls away under them. Nowhere else.

A glow that is not a gradient: "In arrivo" on the vehicle page gets a flat `accent` 16% background that fades in about a second when the page is opened from Home's status line. See Motion.

The scrolling month chart fades out over its left 24 pt while there are older months (a mask, not a colour).

One more fade, not a gradient fill: a month bar whose yearly part (insurance, road tax, inspection) would pass the chart height is cut at the chart top and the yearly part fades to transparent there. No edge, no caption.

## Layout rules

- **Home:** date, greeting (serif 32), status line in `accent`, monthly spend (serif 56) with six month bars (press and hold a bar, then drag sideways: the number and title follow the held month, the held bar turns `ink`; lifting the finger returns to the current month), vehicle card (tap opens the vehicle page), recent activity.
- **New-entry sheet:** 32 pt of space above the title and 32 pt between the title row and the tiles, so the title clears the sheet's drag handle and rounded corners.
- **Entries (all four types):** tap an entry in any list to open the same form, pre-filled; the form opens as a sheet with a close cross, "Salva modifiche" at the bottom and an "Elimina registrazione" button (ink text, trash icon) that asks for confirmation. Press-and-hold shows "Elimina", also with confirmation. Swipe left on a row to show a full-height `accent` block with a `surface` trash icon; tapping it asks for confirmation, then deletes. The swipe behaves like WhatsApp's: the row follows the finger, the page cannot scroll while a row is dragged sideways, a flick opens or closes it, pulling past the end stretches with resistance, it settles with a bounce that starts at the finger's speed, the trash icon pops in and a haptic tick marks the point where it will stay open. Only one row is open at a time; scrolling the page or tapping elsewhere slides an open row back.
- **Going back:** on any screen opened from another, swipe from left to right anywhere to go back (the built-in edge swipe also works). Charts you drag across to read values, and a row that is swiped open, are excluded.
- **Monthly recap:** a bottom sheet at the large detent (same drag handle, `Radius.base` corners and `bg` background as the new-entry sheet), opened by itself once on the first launch of a new month, for the month that just ended, and from Settings > Riepiloghi mensili for any past month. It scrolls; "Condividi" (primary button) and "Chiudi" stay pinned at the bottom under a soft fade. Content: month and year (eyebrow), "Il tuo [mese] con [veicolo]" (serif 40), km (serif 72), km per week (bars with the km inside each bar in `surface`, best week in full `accent`, the others at 78%), a two-by-two grid (Speso, Carburante in L, Consumo medio, Rifornimenti), "Rispetto a [mese]" as capsule pills (km, euros, km/L; signs only, no good/bad colours) with the percentages under them, the cost split, and a consumption chart when the month has at least two points. Behind everything the app's scooter is drawn about 470 pt wide at 4% `ink`, fixed while the content scrolls. The shared image has the same ingredients in a 360 pt wide vertical card (saved at 3x).
- **Statistiche** (tab): title serif 32, period chips, total, grid, km chart, monthly spending, split, consumption, yearly estimate, year card. The spreading switch under the monthly spending also drives Al mese and Al km; when it is on, an eyebrow line under the grid says "Con assicurazione e bollo ripartiti".
- **Profile** (tab): title and settings gear, name card, vehicles with "Aggiungi veicolo", backup card.
- **Vehicle:** back, make and model, quoted nickname (serif 32), year and fuel, odometer, cost per month, average consumption, deadline chips, "In arrivo", history grouped by month.
- **Forms (fill-up, maintenance, vehicle):** back button and title, underlined fields with serif numbers, calculated cost, one `accent` button pinned at the bottom. No tab bar on forms.
- **Fill-up form:** quantity, price per litre, calculated cost, odometer, date. No full/partial switch. One optional toggle, "Spia della riserva accesa", sits under the odometer (same toggle as Settings, label with a small muted line). One entry per stop, with the total litres. Consumption is then measured from one marked fill-up to the next marked one: litres = the first marked fill-up plus those in between, not the closing one (see Consumption figures).
- **Missing-data alarm:** same centred card over a dimmed screen as the tank pop-up. Accent icon square (exclamation), serif 22 title "I tuoi dati sembrano spariti", muted 15 text, a row with the newest automatic backup (date · entries), full-width "Ripristina questo backup", then text buttons "Scegli un altro file" (accent, semibold) and "Non ora" (muted). No red.
- **Segmented controls:** the selected pill (surface fill, 1 pt line) is one always-present view that slides between options with the tab bar's spring (driven by the selected index); it never fades out and in.
- **Fill-up odometer field:** empty on open, last reading shown faded as the hint; tapping completes the leading digits shared with the guessed next reading (`OdometerGuess`). Warning text waits for a full-length number. An odometer/date that conflicts with another entry shows a 13 pt semibold ink warning line (warning haptic) without blocking Salva.
- **Automatic backup rows (Settings > Backup dei dati):** toggle "Backup automatico" with a 13 pt muted line, and when on a "Cartella" row ("Sul mio iPhone › Scoot › Backup automatici", plus "Ultimo:" date) with an accent chevron that opens Files there. Below: "Promemoria per esportare" (17 pt) with a three-way segmented control Mai / 7 giorni / 30 giorni and an eyebrow explanation.
- **Last two stretches pop-up:** a centred card over a dimmed screen (not a sheet), with the pop-up card shadow, shown once on the first open after a fill-up with the reserve light on, once two stretches exist. `surface`, 24 pt radius, 1 pt `line`, close square top right. Eyebrow "Ultimi due tratti", km/L in serif 56 (unit "km/L" in sans 22 `muted`), "± n, stima" in eyebrow, then three rows "Ultimo tratto", "Tratto precedente", "In tutto" with km and litres, and a full-width "Ok" button. No explanatory note.
- **Consumption figures** are measured from one reserve-light fill-up to the next ("tratti"), shown with a margin ("40,2 km/L ± 11%, stima") and a line under it saying what they are made of ("1 tratto da spia a spia: 181 km con 4,50 L"). One chart point per stretch; caption "Da una spia della riserva alla successiva…". Empty states: "Servono due pieni con la spia accesa." / "Il grafico arriva col prossimo pieno con la spia accesa". Monthly recap compares consumption only when both months have at least two stretches. Never show per-fill km/L as a headline.
- **"In arrivo" (vehicle page, between Scadenze and Storico):** only items due within 30 days from today, plus anything already overdue. A job that depends only on distance appears once it is estimated to fall inside the window (this needs about two weeks of odometer entries) or when its distance has passed. Maintenance whose interval comes from the official Piaggio schedule carries a small **PIAGGIO** tag next to its name. When nothing is due the section says so in one line.
- **Maintenance:** a picker sheet with search, recents, expandable categories and multi-select, then an entry form with one card per job. Each job card has price, quantity and its own next-service rule (km, months, both or never). Defaults carry a source tag ("Piaggio" for official values, none for typical ones). Car-only jobs are hidden unless the switch is on.
- **Deadline setup:** a sheet per deadline with a calculated, editable due date and an alerts row. Renewing moves the old date into a renewal history and calculates the next one.
- **Settings** (Profile, top-right gear), in this order: accent colour; language (Italiano / English); Notifiche (a row with "Attive", "Spente" or "Bloccate" in 15 pt `muted` and an accent chevron, opens its own page); switches (Face ID, Animazioni, Vibrazioni); tank margin; Riepiloghi mensili (list of past recaps); Backup dei dati (last backup date, Esporta JSON, Esporta CSV, Importa backup, Esporta database (diagnostica), Backup automatico with its folder row, Promemoria per esportare); Storico per la vendita (PDF); Versione.
- **Settings > Notifiche (build 34):** the main switch, then "Quali" with one switch per kind between hairlines: Scadenze, Manutenzione, Gomme e olio, Riepilogo mensile, Riepilogo dell'anno. Each has a 13 pt `muted` line saying when it arrives. With the main switch off, the kinds dim to 40% and keep their setting. When iOS blocks Scoot, a card on top says so with a primary button "Apri Impostazioni".
- **Recap notifications (build 34):** a title only, ending with "!", no second line (the user removed it). Never two on the same day.
- **Home month bars (build 31):** a tap picks a month (its bar turns `ink`, the title and total follow it, an older month shows its breakdown legend under the chart and the cards slide down, the list reads "Attività di <mese>" with all that month's entries newest first). Tap the current month to return; the app returns to it on its own after going to the background. Hold-and-slide is unchanged.
- **Holding +** (0.45 s) opens a new fill-up straight away, with one medium vibration, while the finger is still down; a tap opens the new-entry sheet.
- **Routine items ("In arrivo"):** "Gonfiaggio pneumatici" and "Rabbocco olio" appear from their due day (a Saturday) with the usual row (serif 17 name, 13 muted date, days on the right) plus a 32 pt ring at the far right (`muted` 45%, 2 pt). Hold the row to log: an `accent` 30% fill rises from the bottom (linear, 0.7 s, 2 pt `surface` 60% edge, 24 corners), then a small bounce; done rows keep an `accent` 14% fill, the ring becomes an `accent` tick (tap to take back), the date line reads "Gonfiate oggi" / "Rabboccato oggi" in `accent`, until the page is left. Oil row: a 32-high "Va bene" capsule (`surface`, 1 pt `line`, 13 semibold) under the date. No hint text.
- **Maintenance form with only routine jobs:** no odometer field; the job card shows no interval controls, just one eyebrow line "Prossima: 2 gennaio 2027" (month in full). History rows for these entries read "date · time" instead of "date · km".
- **New-entry sheet quick row:** under the four tiles (unchanged), two 48-high buttons side by side, "Gomme gonfiate" (`circle.dashed`) and "Olio aggiunto" (`drop`): `surface`, 1 pt `line`, card shadow, `accent` icon, 15 semibold `ink` label. Hold to log (same fill); a tap does nothing. No label above the row.
- **Toast:** `ink` capsule (24 corners, 48 high) at the bottom with 15 `surface` text and a bold "Annulla"; slides in, gone after 3 s.
- **Tab bar:** four icon tabs in one frosted capsule, selected tab filled with `accent`, plus a separate **+** button, filled with `accent` with a `surface` plus, that opens the new-entry sheet. Labels are not shown. Each tab's tap area is its whole quarter of the bar and the full 56 pt height, not just the icon.
- **Bottom buffer:** every screen that scrolls under the floating bar (the four tabs and every screen opened from them) ends with 72 pt of empty space so the last item stops above the bar.
- **Cards:** `surface`, 1 pt `line` border, card shadow. **Buttons:** 48 to 56 high, `accent`, label in `surface`, semibold 17.

## Month bars and legend

- Bars follow everyday spending; the yearly part is stacked above in `accent` at 55% (full `accent` while that month is held on Home). Everyday part: `ink` for the shown month, `line` for the others on Home; `accent` on Stats.
- Home chart is 88 pt high with 8 pt above it; Stats 96 pt. No caption under the chart.
- Holding a month on Home shows a legend under the bars: 10 pt square (3 pt corners, `ink` for everyday, `accent` for yearly), category in 13 pt `muted`, amount in 13 pt semibold `ink`, flowing over at most two lines. Anything that does not fit is added up under "Altre voci", so the legend always equals the number shown. The 40 pt it needs (plus 16 pt above) is always reserved.

## Home card, km chart, yearly summary (build 8)

- The vehicle card sits 24 pt under the month bars. Holding a month slides it down with `Motion.spring` by the legend's height (one row 34 pt, two rows 56 pt); the legend fades in at the same time. Nothing else on the page moves.
- Km chart (Stats): same bars as the spending chart (4 pt radius, 96 pt cap), `accent`, readout line above ("5–11 ott · 262 km"), the others dim to 35% while one is held. Months and weeks before the first whole one of logging are `accent` at 32%, with one eyebrow line saying they are not in the average. **Months scroll sideways** back to the first reading (build 33): as many bars in view as the chosen period (12 at most), opening on the current month, the year in 11 pt semibold `accent` under each January and the first bar, and the left 24 pt fading out while there is more. A swipe scrolls; resting the finger 0.22 s reads, then sliding moves across the bars. Weeks: the last 12, no scrolling (user's choice), read at once. Average and best use the usual two-column grid. Weekly labels are the Monday's day number only.
- Yearly summary: big serif km total, the distance line ("Più della distanza tra Roma e Copenaghen.", sans 15), six-cell grid, "Oltre alla benzina" (serif 22 with its total on the right; one row per expense type with its icon, serif 17 name and amount and a 6 pt `accent` bar, biggest first; eyebrow with petrol and overall total), "I momenti dell'anno" (record week, cheapest petrol, month with the most km: serif 17 name, 13 muted detail, serif 22 value), month-by-month bars (yearly part lighter), one-line note. Subtitle "2026 · dal 2 novembre" only.
- Year card (bottom of Statistiche): title serif 22, under it a 32 high year chip ("2026" with a chevron, menu of the years with entries) and "dal 2 novembre" when the year is partial.
- **Year recap pop-up (build 32):** the monthly recap's sheet with the yearly content: title serif 40 word by word, km serif 56, and under them Filippo's road, a 44 high strip with a 2 pt `line` road, the 52 wide scooter in `accent` and an `accent` trail behind him. "Condividi" and "Chiudi" pinned as in the monthly recap. The image is the whole recap, 360 pt wide, "Il mio anno con Filippo", with a few still pieces of confetti in the top right corner.

## Search, photos, PDF (build 8)

- Search field in Storico: 48 pt high, `surface`, 24 pt radius, 1 pt `line`, card shadow, magnifier left, clear button right. Chips below: 40 pt high, 24 pt radius, selected = `accent` fill with `surface` text. Matches are marked with `accent` at 22% behind the text. Result count and total in eyebrow style.
- Photo tiles in forms: 88 x 112 pt with a 12 pt radius (one of the listed Radius exceptions), 1 pt `line`, card shadow. "Aggiungi" tile: dashed `accent` outline at 55%. Full-screen viewer: dark brown background (#1D130D) with cream controls; the only dark surface in the app.
- Sales PDF: A4, white paper, `ink` and `muted` text, hairline rules, no accent colour, no nickname, no photos.

## Status and destructive states

There is no red and no other status colour. State is shown by shape and word as well as fill:

| State | Look | Label |
|---|---|---|
| Not set | dashed `muted` outline | `+ Imposta` |
| OK (more than 30 days) | `accent` outline, check icon | `OK` |
| Soon (30 days or fewer) | `accent` fill, `surface` text | `12 gg` |
| Overdue | `ink` fill, `surface` text | `Scaduta` |

- Destructive actions (remove, delete): `ink` text with a trash icon, always behind a confirmation. The swipe-to-delete block is the one place `accent` marks a delete; it still asks for confirmation. A 16 pt gap of bare background separates the sliding row from the block.
  The divider lines on both sides of an open row stop at the same gap (the line under it is shortened while it is open).
- **Home status line:** "Il tuo garage è in regola" when nothing is overdue or due within 30 days. Otherwise it counts overdue and coming-up items separately ("2 scadute · 1 in arrivo"); anything overdue uses `ink` text and a filled exclamation icon, coming-up only uses `accent`. From their due day the routine items are named too, in `accent` with the outlined exclamation icon: "Gonfiaggio pneumatici", "Rabbocco olio", "Pneumatici e olio"; after a deadline only the short names ("· Pneumatici", "· Olio"), so the line stays on one row. A small chevron at the right end: tapping the line opens the vehicle page, at "In arrivo" when something is due.
- **New-entry sheet** (the + button) is only as tall as its content, and grows to full height when a form is opened inside it.
- Deadline alerts go out at 9:00. Revisione: 60, 30, 7 and 1 days before, so there is time to book. RCA and Bollo: 30, 7 and 1 days before.
- Lists of upcoming items ("In arrivo") are always sorted by due date, deadlines and service items together.

## Icons

- Interface icons are SF Symbols, template-rendered in `ink`, `muted` or `accent`. Nothing else.
- Tab icons are SF Symbols at 20 pt medium: `house`, `chart.bar`, `fuelpump`, `person`. (Until build 31 the second tab was Garage, with a custom front-view car; its source is still in `design-assets/car-front.svg`.)
- The custom scooter (`scooter.svg`, a solid silhouette traced from the approved icon, shipped as a vector template asset) appears only on vehicle cards, the first-launch card and the recaps (watermark, year ride, confetti). It is not used in the tab bar: simplified and outline versions were tried and rejected.
- Custom icons take `accent` or `ink` like any icon and are never given a colour of their own. The SF Symbol `scooter` is never used.

## Empty states

Every empty screen says what is missing in one sentence, why it matters, and offers one primary action. Never show a blank chart or a bare zero without a hint.
- **First launch:** greeting without a name, one card "Aggiungi il tuo primo veicolo" with a single accent button, and a quiet "Ho già un backup: importa" link.
- **Vehicle, no entries:** a "Per iniziare" checklist of three steps (add vehicle, first fill-up, set deadlines). Steps are tappable, done steps are struck through, and the card disappears when all are done. Monthly spend shows muted `0,00 €` with a hint.
- **Not enough data for a chart:** a dashed `line` outline card with a faint dashed line, a title saying what unlocks it, and how many entries are missing. Figures that cannot be computed show a muted `—`.

## Motion and haptics

Playful, springs only. Everyday spring: response 0.32, damping 0.68. Pop spring (new entries, save, toggle knob): response 0.4, damping 0.52. Swipe settle spring: response 0.36, damping 0.6. Press-down spring: response 0.26, damping 0.55.
- Taps: buttons and cards squash to 94% and bounce back; list rows to 98%.
- Toggles: the knob stretches while pressed and bounces into place. A switch flips only when the finger lifts on it; sliding away cancels, and a scroll that starts on it never flips it.
- Lists: a new entry pops in (scale from 92%), a deleted one slides out to the left.
- Tabs: the highlight pill bounces to the new tab. The screen content change (changed in build 10 at the user's request) is (build 13) a "cascade from below": the new screen appears at once (0.16 s) and its blocks, top first, rise 54 pt with a springy bounce (response 0.5, damping 0.5, 0.055 s apart). Screens keep their normal look; only the entrance moves. All four screens stay alive in the background, so each tab remembers its scroll position and any page that was open.
- **"In arrivo" reached from the status line:** the page glides down (0.45 s) once it has slid in, then the list swells to 104% and settles with the pop spring, over the fading glow. With animations off: no glide and no swell, only the glow.
- **Year recap entrance (pop-up only, once):** title words spring up (40 pt, 0.09 s apart), then the road; Filippo crosses in 1.9 s, slow at both ends, while the km count up; on arrival the number pops to 109% and confetti (110 pieces a burst, `accent` tints, `ink` and `muted` only, some of them small scooters) flies in from both edges and is gone in under 4 s. The figures then spring in one by one, and the rows below as they are scrolled to. Tapping the km repeats the confetti. Nothing loops.
- Save: the Save button gives a small pop (105%) just before the screen closes.
- Numbers roll when they change. Sheets slide natively.
One haptic per action: selection tick on tabs, success on save, warning on invalid odometer, a medium thump when holding + opens a fill-up. **Exception (user's choice, 16 Dec 2026):** hold-to-confirm (routine rows and quick buttons) plays a winding-up ratchet while held and a three-tap "boing" when complete, copied from Cycle. The year recap uses the same pair: ratchet during the ride, "boing" on arrival (22 Dec 2026).
Respect Reduce Motion and the Settings switch for animations and haptics.

## Language

Italian is the default, English is switchable. Every user-facing string lives in the string catalogue in both languages. No hard-coded text in views.

## Before shipping any screen

- [ ] Only the five tokens (plus derived `line` and `glow`) appear.
- [ ] Every spacing value is on the 8px scale.
- [ ] Every corner is 24, or one of the exceptions listed under Radius.
- [ ] Every text size is on the list (72 only for the recap km).
- [ ] No gradient or shadow outside the seven listed above.
- [ ] Fonts are New York and SF Pro only.
- [ ] Changing the accent in Settings recolours every accent element on this screen.
- [ ] Both languages tested.
