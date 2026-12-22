# Changelog

Newest first. Dates are 2 and 3 November 2026.

## Build 35

Version 1.5 (35).
- Fixed: "Condividi" on a monthly or yearly recap did not offer "Save Image". iOS hides it when the app does not declare why it adds pictures to the photo library (`NSPhotoLibraryAddUsageDescription` in `project.yml`). It asks for permission the first time; Scoot can only add pictures, not see the others.
- Not tested on the phone: the option in the share sheet, for a month and for the year.

## Build 34

Version 1.5 (34).
- Fixed: an insurance, bollo or revisione payment typed in from its deadline sheet was saved with the scooter's current km, even when dated months earlier. A payment dated 1 July with October's km made the km chart show 2,189 km in April and June and nothing from August to October. These payments no longer save km (`DeadlineSheet.record`), and the km on the ones already saved are ignored (`Vehicle.odometerPoints`, `ExpenseCategory.isDeadline`), also after restoring an old backup.
- One start for every average and cost (`LoggingStart.rates`): the first whole month after the first fill-up, November 2026 for the user. In build 33 Al km started the day after the first fill-up (27 October) and the weeks from the week of the first fill-up, so 26 October - 1 November counted as a whole week (346 km, partly estimated) and would have been the year's record week. Now it is drawn lighter and left out.
- The switch "Ripartisci assicurazione e bollo sui mesi coperti" now also drives Al mese and Al km in Statistiche, Costo / mese on the vehicle page and Al km in the year recap, not only the bars. On: each payment counts by the months (per month) or days (per km) it covers, including payments made before the period. Off: whole, on the day it was paid. A line under the figures says when it is on. Totals, history and Stima annua are unchanged.
- **Recap notifications** (approved in the next-build preview, 22 Dec 2026). At 9:00 on the 1st: "Il tuo dicembre con Filippo è pronto!", only when that month has something to show. On 1 January only the year's arrives ("Il tuo 2026 con Filippo è pronto!"); if the year was already watched on 31 December, December's arrives instead. Title only, no second line.
  - Tapping it opens that recap directly, also from a closed app and after Face ID. Over an open form it waits until the form is closed. Ignored, the recap opens at the next opening as before.
  - A recap already closed by hand sends nothing, and its notification leaves the lock screen.
- **Settings > Notifiche** (`Views/NotificationsView.swift`) replaces the "Avvisi" switch: one main switch and one each for Scadenze, Manutenzione, Gomme e olio, Riepilogo mensile, Riepilogo dell'anno. A card says when iOS is blocking Scoot, with a button to the iPhone's settings. The backup reminder stays in Backup dei dati.
- Fixed: a new installation never asked iOS for permission to send notifications (it only asked when the Avvisi switch was turned on by hand, and it starts on), so no reminder arrived. Now it asks at the first opening with a vehicle.
- Not tested on the phone: everything above. To check: the permission question may appear at the first opening; the switches in Notifiche; on 1 January, tap the notification; turn the spreading switch on and off and look at Al mese and Al km; the first week of the km chart (26 October) is lighter.
- Build setup: the GitHub download carries the build number, "Scoot-34" with "Scoot-34.ipa" inside.

## Build 33

Version 1.5 (33): the user's choice, because builds 32 and 33 together are a major change. Approved in the next-build preview, 22 Dec 2026.
- **Averages start from the first fill-up** (`LoggingStart` in `Services/Stats.swift`). One real but old entry (27,000 km at the workshop on 31 March) was pulling everything down: its km were spread over months with no fill-ups, and costs were divided by those months.
  - Al mese, Costo / mese and Stima annua count from the first whole month (November 2026 for the user), with only the costs from then on. Stima annua still needs three months: until then its card says "Arriva dopo tre mesi di registrazioni."
  - Al km (Statistiche and year recap): km and costs after the day of the first fill-up.
  - Distanza: the km of the chosen period only. Before, a reading from long before the period added all its km.
  - "6M" and "1A" divide by six and twelve months; from the middle of a month they used to count one too many.
  - Km chart: average and best leave out months and weeks before the first whole one, which are drawn lighter, with a line saying so and "(stima)" in the reading.
  - Year recap: record week and month from the first whole week and month (was a fixed 1 Nov 2026). The big km number still counts every reading.
  - "In arrivo": the days left for a job due by km use the pace since the first fill-up.
  - Totals, history and countdowns are unchanged.
- **Km per month scrolls back** to the first odometer reading (`KmBars`): swipe to scroll, rest the finger 0.22 s to read (`ColumnScrub.hold`), then slide as before. The year is written under each January. Weeks stay the last 12, read at once.
- The year chip lists only years with a fill-up, a job or an expense, not with an odometer reading alone.
- Not tested on the phone: everything above. To check: swipe and hold on the month chart, and that the page still scrolls when the swipe goes up; 6M, 1A and Tutto; the numbers after adding the 24,000 km reading of 19 Nov 2025.

## Build 32

Version 1.4 (32). Approved in the next-build preview, 21-22 Dec 2026.
- **New tab order: Home, Statistiche, Carburante, Profilo.** The Garage tab is gone (one vehicle, never used).
  - Statistiche is the old "Riepilogo" page as a tab (icon SF Symbol `chart.bar`), title "Statistiche". Same content. The link next to the month's spending on Home now reads "Statistiche ›" and switches to the tab.
  - "In arrivo" moved to the vehicle page, between Scadenze and Storico (`Views/UpcomingSection.swift`, taken from `GarageView`, which is deleted). Same rows, hold to log, undo, "Va bene".
  - Profile: "La tua attività" removed (Statistiche shows the same). Vehicles are listed and added there. Its year chip moved to the year card.
  - "Aggiungi un veicolo dal garage" now says "dal profilo" (Carburante, new-entry sheet, PDF history).
- **Home status line** can be tapped: it opens the vehicle page. With something due, the page glides down to "In arrivo", which swells slightly and glows for a moment. Routine items are now named on it from their due day: "Gonfiaggio pneumatici", "Rabbocco olio", "Pneumatici e olio"; after a deadline the short names ("1 scadenza in arrivo · Pneumatici").
- **Year recap pop-up** (`YearSheet` in `Views/YearView.swift`): opens by itself on 31 December, or on the first open after it, once, for the year just ended. If December's monthly recap is due too, that one comes first and the year waits for the next open. Marked as seen (`yearSeen`) only when closed by hand; closed by Face ID it comes back.
  - Entrance (`Views/YearShow.swift`): the title bounces in word by word, Filippo rides across while the km count up (1.9 s, ratchet vibration), then a "boing", a pop and confetti. Tapping the km throws more confetti. With animations off everything is simply in place.
  - "Condividi" makes one long image of the whole recap, amounts included.
- **Year page and pop-up, new content:** the km compared with the straight-line distance from Rome to a city ("Più della distanza tra Roma e Copenaghen."), "Oltre alla benzina" (every other expense by type, biggest first, with the petrol and the total under it) and "I momenti dell'anno" (record week, cheapest petrol, month with the most km).
- Fixed: the year page always showed the current year, so on 1 January it would have been almost empty. The card in Statistiche now has a year chip and starts from the newest year with entries.
- Bug hunt before the push (22 Dec), fixed:
  - The vehicle page closes by itself when its vehicle is deleted or replaced by a restored backup, instead of reading data that is gone (possible crash).
  - Monthly and yearly recap count as seen only when closed by hand, and wait for the next open if any form, sheet or alert is up (`FilesPicker.somethingPresented`). Before, tapping + right after opening on the 1st, or the Face ID lock, could make the monthly one disappear for good.
  - Everything Home counts as overdue is always listed in "In arrivo".
  - Year recap: the petrol total and the month letters appear together with their rows.
- Removed: `GarageView.swift`, the `CarFront` image and eight unused texts.
- Not tested on the phone: everything above. To check: the four tabs; tap the status line with the tyres due; hold and undo a row on Filippo's page, then look at the status line; delete that entry from the history on the same page; the year chip; the pop-up on 31 December (to see it earlier, set the iPhone's date to 31 December, open Scoot, then set it back: the real one still shows); its image.

## Build 31

Version 1.4 (31). Approved in the next-build preview, 17 Dec 2026.
- Home: tap a month bar to pick that month. It stays dark; "Spesa di <mese>" and the total switch to it; an older month keeps its breakdown (Carburante, Bollo, ...) under the chart, with the cards below pushed down as while holding; the list becomes "Attività di <mese>" with every entry of that month, newest first ("Niente registrato in <mese>." when empty). Tap the current month, or the picked one again, to go back; Home also returns to the current month when the app goes to the background. Holding and sliding across the bars works as before and returns to the picked month on release. `ColumnScrub.onTap` (quick touch, no sideways move, under 0.35 s), `HomeView.pinnedMonth`.
- Not tested on the phone. To check: tap November and back to December; hold-and-slide while a month is picked; scroll the page starting on the bars (must not pick a month); reopen the app.

## Build 30

Version 1.4 (30). Approved in the next-build preview, 17 Dec 2026.
- Routine items (tyre inflation, oil top-up) keep no odometer reading, only date and time:
  - Maintenance form: when the only jobs chosen are routine ones, the odometer field is hidden and Salva works without it; adding any other job brings it back. Their interval controls are replaced by one line, "Prossima: 2 gennaio 2027" (first Saturday on or after one month later, month written in full).
  - Held rows and quick buttons save no km either (`Routine.log`, odometer 0).
  - History rows show the time instead of "· 0 km". Entries with km 0 never count as odometer readings (`Vehicle.odometerPoints`).
  - One-time cleanup at launch (`Routine.clearOldKm`, flag `routineKmCleared`): km saved by build 29 on routine-only entries are cleared.
  - Routine-only entries are left out of the PDF history for a buyer (monthly chores, not service history).
- Build setup: the GitHub download is now "Scoot-ipa" with "Scoot.ipa" inside (was "ScooterLog-ipa" / "ScooterLog.ipa"). Internal names unchanged. From the to-do list.
- Not tested on the phone: everything above. To check: a back-dated tyre inflation saves without km; history shows the time; the download name on GitHub.

## Build 29

Version 1.4 (29). Approved in the "Scoot – next build preview" page, 16 Dec 2026.
- Holding + (0.45 s) opens a new fill-up straight away, while the finger is still down (one "thump" vibration); a tap still opens the four tiles. `FloatingBar.onNewFuel`, same path as the Shortcuts action.
- Two routine items, new catalogue jobs: "Gonfiaggio pneumatici" (`tyre_air`, Pneumatici) and "Rabbocco olio" (`oil_topup`, Oli e filtri). No Piaggio interval exists (the Liberty manual only says "periodically"), so no PIAGGIO tag. Rules in `Services/Routine.swift`:
  - Due one month after the last time, moved to the first Saturday on or after that day (the user does them on weekends). Never logged yet: due today. Past dates can be logged through Manutenzione as usual, and the countdown starts from them.
  - Garage "In arrivo" shows them only from their due day. Hold the row (0.7 s): it fills from the bottom with a winding-up ratchet and ends with a "boing" and a small bounce (same feel as Cycle's payments). Let go early and it drains back. Done rows show a tick (tap it to take the entry back) and stay until the screen is left.
  - Oil row also has "Va bene" (the level was fine): restarts the month without writing anything; kept in UserDefaults (`routineOK.<vehicle>.<job>`), not in backups. Undo from the toast.
  - One notification, 9:00 on the due Saturday (other service items keep 30/7/1 days). Not counted in the Home status line.
  - Logged as a one-job maintenance entry with no price; history rows with no price no longer show "0,00 €".
- New-entry sheet: the four tiles are unchanged; under them a row of two quick buttons, "Gomme gonfiate" and "Olio aggiunto". Hold to log for today at the current km (a plain tap does nothing), then a toast with "Annulla".
- New toast (`ToastCenter`/`.toastHost`): `ink` capsule, `surface` text, "Annulla" in bold, 3 s.
- Docs: HANDOFF status, to-do (.ipa name), known limits and the "docs with every build" rule; DESIGN for all of the above, including the haptic exception.
- Not tested on the phone: everything above. To check: hold + (form opens while holding; a tap still opens the tiles); hold a routine row and let go early; "Va bene" and its undo; the quick buttons in the sheet; the Saturday notification.

## Build 28

Version 1.4 (28). Design cleanup and review of 15-16 Dec 2026 (approved point by point, shown in the "Scoot – next build preview" page).
- Monthly recap: the consumption chart can be held and dragged to read each point (km/L and date), like the chart on the fuel page.
- Text sizes moved onto the allowed list: "km/L" on the last-two-stretches pop-up 20 -> 22; week labels under the recap's km bars 10 -> 11.
- Switches (`SwitchControl`, now a `Button` with `SwitchButtonStyle`): flip only when the finger lifts on them; sliding away cancels and a scroll starting on a switch no longer flips it. Same look, stretch and bounce. VoiceOver reads "Attivo / Disattivo" (English "On / Off") instead of a fixed English "On / Off".
- Swipe-to-delete rows: after release the settle starts at the finger's speed (`Motion.snap(velocity:)`, same spring as `Motion.snap`) instead of from rest. The open/close decision is unchanged.
- Design notes brought up to date (DESIGN.md, HANDOFF.md, one comment in Theme.swift): reserve-light switch history, effects list (now seven), text sizes (72 for the recap km; shared image sizes), corner exceptions (bars 4, legend 3, photo tiles 12, alarm icon 16), current status, pop-up description, app name, full Settings list. Text keeps fixed sizes (Dynamic Type turned down).
- Not tested on the phone: everything above. To check: a switch flips only when lifted on it; scrolling Settings starting on a switch; a fast flick on a row; grabbing a row while it is still settling (it may jump once, a known limit).

## Build machine change (14 Dec 2026, no new app build)

- `.github/workflows/build.yml` only (commit `5b8428b`): the `Install XcodeGen` step no longer runs `brew install xcodegen`; it downloads the official XcodeGen release zip (`XCODEGEN_VERSION: '2.49.0'`, same version as before) and checks `xcodegen --version`. Reason: Homebrew stopped making ready-made packages for Intel Macs, so XcodeGen was being built from scratch (5–15 min). Runner stays `macos-15-intel` (the Apple Silicon one never got a machine on 2 Nov). Test run 49305610367 succeeded in 3.7 min, XcodeGen step 1 s. Same app as build 27, nothing to install. App code, design, build number and data storage (`Scoot.store`) untouched.

## Build 27

Version 1.4 (27). Fixes from a bug hunt of the recent changes (19 Nov 2026).
- Database that can't be opened (e.g. a failed conversion after a future update): Scoot no longer crashes at every launch. The unreadable file is set aside as `Scoot-unreadable-<time>.store` (kept) and the app opens empty, so the "data vanished" alarm offers the newest automatic backup. Before, the only way out was reinstalling, which also deletes the automatic backups.
- Automatic backup also when leaving the app after a change (any save, including SwiftData's own autosave, marks it out of date: `autoBackupDirty`). Before, it ran only at the first open of the day, so entries logged later that day were unprotected until the next day.
- Consumption: a stretch counts as one of a month's (or range's) stretches only when most of its km fall inside it. Its km and litres still count either way. Before, the last few km of a stretch closing on the 1st counted as a whole stretch of the new month, which could turn on the month-to-month comparison with only one real stretch and showed "2 tratti" for about one.
- Pop-up title "Ultimi due pieni" -> "Ultimi due tratti".
- File names (automatic backups, exports) use the local date. Before, they used UTC, so between midnight and 1 am (2 am in summer) they got the previous day's date and the automatic backup replaced the previous day's file.

## Build 26

Version 1.4 (26).
- Segmented switches: build 25's pill disappeared after a tap and then reappeared and slid. It is now a single pill that is always on screen and moves by position (animated by the selected index), so it slides smoothly every time, like the tab bar's pill.
- Fill-up form: new warning "Il contachilometri non torna con le altre registrazioni: controlla il valore e la data." when the odometer and date are physically impossible next to another entry (an earlier-dated entry with more km, or a later-dated one with fewer). Counts fuel, maintenance and odometer-reading entries only (not expenses, whose km is often the current reading stamped on an old date). Warning only: Salva stays on, so back-adding old entries still works. Also applies when editing a fill-up. Appears once the number is as long as the last reading.
- Consumption, one method only: light to light. The 400 km rolling window and the switching between methods are gone (the switch also caused a bug: with exactly one light-to-light stretch the chart showed the "servono almeno 400 km" message). Rule: anything comparing km with litres uses stretches (average, chart, best/worst, pop-up, monthly consumption, fuel cost per km); totals and counts use every fill-up. A stretch across a month edge has its km split by date between its fill-ups, at the stretch's rate. New line under the average: "1 tratto da spia a spia: 181 km con 4,50 L". New empty-state texts. Monthly recap compares consumption only when both months have at least two stretches. Pop-up rows renamed "Ultimo tratto" / "Tratto precedente". Verified with the user's data: 40,2 km/L ± 11% (181 km, 4,50 L).

## Build 25

Version 1.4 (25).
- Every segmented switch (Mai/7/30 giorni, Consumo/Prezzo, Mese/Settimana, ...) now has a pill that slides to the chosen option, like the tab bar's pill (`matchedGeometryEffect`), instead of fading in and out.
- Fill-up form, odometer field: it no longer starts with the old reading (which had to be erased). It starts empty with the last reading as a faded hint; tapping it fills in the leading digits the next reading will share (last reading + the median of the last 5 gaps between fill-ups, `OdometerGuess`). E.g. last 33,878, usual gap 120: tap gives "33", type "998". Near a rollover only the shared digits appear (33,950 -> "3"). Fewer than two fill-ups: nothing is filled in.
- "Salva" is off while a new fill-up's odometer is below the last reading and dated after it (a half-typed number). A lower number with an earlier date (backdated entry) is still allowed. The "inferiore all'ultima lettura" warning waits until the number is as long as the last reading.

## Build 24

Version 1.4 (24).
- Settings > Backup dei dati: new "Promemoria per esportare" with Mai / 7 giorni / 30 giorni (default 30, like before build 23). It counts from the last "Esporta JSON"/"Esporta CSV". New notification text: "È ora di salvare una copia del backup su iCloud Drive." Automatic backups keep running whatever the choice.

## Build 23

Version 1.4 (23).
- Automatic backups now go into Scoot's own folder in Files: **Sul mio iPhone › Scoot › Backup automatici** (no folder to pick; picking an iCloud Drive folder never worked on the user's phone, builds 21-22). On by default. Tapping "Cartella" opens Files there.
- These backups live outside the database, so a wipe like the one of 11 Nov 2026 leaves them intact and the missing-data alarm can restore them. They do not survive deleting the app or losing the phone, so:
- The backup reminder is now weekly (was 30 days) and asks to export a copy to iCloud Drive. Automatic backups no longer count as "Ultimo backup"; Settings shows them separately ("Ultimo:" under Cartella).
- "Importa backup" and "Scegli un altro file" use the system picker in copy mode (the app gets a copy of the file, no access permission needed).

## Build 22

Version 1.4 (22).
- Automatic backup folder: tapping "Apri" in the folder picker did nothing. The Files picker is now shown directly by the system instead of inside a SwiftUI sheet (same for "Scegli un altro file" in the missing-data alarm).

## Build 21

Version 1.4 (21).
- Automatic backups: Settings > Backup dei dati > "Backup automatico". The first time it asks for a folder (pick one in iCloud Drive); from then on Scoot saves a backup there once a day when you open the app (`scoot-auto-YYYY-MM-DD.json`) and keeps the last 30. It never saves when the app is empty, so a wipe cannot push good backups out. An automatic backup also updates "Ultimo backup".
- Missing-data alarm: Scoot remembers how many entries it had when it last left the screen. If it opens empty after having data, a card over everything says "I tuoi dati sembrano spariti" and offers the newest automatic backup in one tap ("Ripristina questo backup"), another file, or "Non ora".

## Build 20

Version 1.4 (20).
- Data loss fix. The database is now `Scoot.store` in Scoot's own private folder. Until build 19 SwiftData used its default: `default.store` in the App Group folder that Signulous adds to every sideloaded app, shared with any other SwiftData app. On 11 Nov 2026 the Cycle app (same default) opened that file and converted it to its own format, dropping Scoot's tables; when Scoot opened at 16:35 it converted it back, empty. Proof in the diagnostic export: the change log names `com.personal.cycle` and three lightweight migrations, all entity counters at zero.
- The new private database starts empty: restore the last backup after installing.
- Settings shows the real version (it always said 1.0 (1): the Info.plist did not take the project version).

## Build 19

Version 1.4 (19).
- Settings > Backup: new "Esporta database (diagnostica)". It copies the raw database files exactly as they are (database, its journal files, the photos folder) plus a report (file sizes and dates, version, a few settings) into one .zip to share. Added to find out why the data disappeared on 11 Nov 2026. It does not count as a backup.
- Import backup: the file picker now lets you choose any file (a backup .json saved in iCloud Drive was greyed out). The app still checks that the contents are a real Scoot backup before replacing anything.

## Build 18

Version 1.4 (18).
- Tab bar: tapping the tab you are already on goes back one page when you are inside a sub-page (Settings, Attività, a vehicle page, Stats), and scrolls the page to the top when you are on the main page.
- Monthly recap, km per week: a week cut by the month edge that has fewer than 4 days is merged into its neighbour, so there are no one-day bars (November 2026 shows 1–8, 9–15, 16–22, 23–30).

## Build 17

Version 1.4 (17).
- New pop-up "Ultimi due pieni": the first time you open the app after a fill-up, a card over everything shows the km/L of your last two tanks ("40 km/L, ± 3, stima"), with km and litres for each tank and in total. Close it with the X, "Ok" or a tap outside. It shows once per fill-up and never right after saving (the app must go to the background first). It needs three fill-ups marked "Spia della riserva accesa", the newest being the latest fill-up.
- Fuel and Stats: the chart hint now says "Servono almeno 400 km in totale tra i rifornimenti registrati" (the old text suggested 400 km between two fill-ups).
- Price and consumption charts: a small gap between the last point and the y-axis labels.

## Build 16

Version 1.4 (16).
- Home: the "Attività recente" title now has a ">" and opens "Attività", the full history of all your vehicles. It is the same view as Garage > Filippo: search, filter chips and entries grouped by month with totals. Swipe to edit or delete works there too.
- The history block of the vehicle page was moved into one shared view (`HistoryList`), so both places always look and behave the same.

## Build 15

Version 1.4 (15).
- Fixed: the recap pop-up was wider than the screen (the big scooter behind the text stretched the layout), so the text was cut on both sides. The shared image had the same problem.
- Recaps now count only from 1 November 2026: the earlier entries were tests. No recap for earlier months, and km are no longer spread over the gap between an old reading (for example the April repair) and the first real one. The first recap pop-up is on 1 December, for November.
- Settings > Riepiloghi mensili also shows the running month, marked "in corso", so you can preview it before the month ends. It never opens by itself.
- If a month has no usable day-by-day estimate, km come from the lowest and highest odometer reading of that month.

## Build 14

Version 1.4 (14).
- Monthly recap. On the first open of a new month, a sheet slides up with the month that just ended: km, km per week (with the km inside each bar), spent, litres, average consumption, refuels, change compared with the month before, where the money went and a consumption chart. It opens once per month; if you miss the 1st it opens the next time you open the app. Nothing opens when the month has no data, over the Face ID lock, or over another sheet.
- "Condividi" makes a vertical image of the month (360 pt wide, saved at 1080 px) and opens the share sheet.
- Settings > Riepiloghi mensili: a list of every past month with data; tap one to see its full recap again.
- The scooter from the app is drawn large and almost invisible behind the text of the pop-up and of the image.

## Build 13

Version 1.3 (13).
- Switching tabs: the new screen appears right away and its blocks then bounce up from below one after the other, top block first ("cascata dal basso"). Replaces the earlier fade and pop.

## Build 12

Version 1.3 (12).
- Switching tabs is bouncier: the new screen fades in quickly and pops up from slightly smaller with a springy bounce (same bounce as the bar's highlight)

## Build 11

Version 1.3 (11).
- Fixed: the tab bar at the bottom had disappeared in build 10 (the screens were drawn on top of it)

## Build 10

Version 1.3 (10).
- Switching tabs is now a soft fade: the new screen fades in over the old one, no bounce
- The screens stay ready in the background, so there is no hiccup, and each tab remembers where you were (scroll position, open page)

## Build 9

Version 1.3 (9).
- Home: the Filippo card now slides down smoothly when you hold a month (in build 8 it jumped)

## Build 8

Version 1.3 (8). Everything below is new and has not been run on a phone yet.

Home
- The Filippo card sits right under the month bars; hold a month and it slides down smoothly to make room for the list of where the money went

Statistics
- New "Km percorsi": kilometres per month or per week (last 12 weeks), hold and drag to read, average and best
- New "Il tuo anno con Filippo" card at the bottom, opening a yearly summary (km, money, fuel, month by month, priciest month without insurance, road tax and inspection)

Quick start
- Shortcuts action "Nuovo rifornimento" opens the app on the new fill-up form (add it to Control Center, the Action Button or the lock screen from the Shortcuts app)
- Long-press the app icon: "Nuovo rifornimento"

Selling
- Settings: "Storico per la vendita" makes a PDF with make, model, kilometres, maintenance and deadlines (no nickname, no photos) and shares it

Photos
- Maintenance and expense entries can have photos (camera or library); tap to open full screen, pinch to zoom, delete
- Photos are saved in the backup (the backup file gets bigger); they are not in the PDF

Search
- Vehicle page, Storico: search box and filters (Tutto, Rifornimenti, Manutenzione, Spese, Km), result count and total, matches marked

## Build 7

Version 1.2 (7).

Month bars (Home and Stats)
- The month lights up the moment you touch the bars, like the price graph: no waiting
- Drag sideways to move between months (the page stays still); drag up or down and the page scrolls as usual

## Build 6

Version 1.2 (6), shown in Settings.

Spending by month (Home and Stats)
- Bars follow everyday spending, so insurance in July no longer makes the other months look empty
- The yearly part (insurance, road tax, inspection) sits on top in a lighter colour; when it is too tall it fades out at the top
- All bars have the same small corner radius, so tall bars are rectangles, not pills
- Home: the chart is taller and there is no caption under it
- Home: hold a month and a small list under the bars shows where the money went (category, amount); what does not fit on two lines is added up under "Altre voci". The Filippo card now sits a little lower all the time

New entry
- The "Nuova registrazione" sheet is only as tall as its four cards; it grows when you open a form

Home status line
- Overdue items are shown separately from coming-up ones ("1 scaduta · 2 in arrivo"), with the right singular
- A maintenance job that is past its km counts as overdue even before the app can estimate days

Swipe to delete
- The line under an open row now stops at the same gap as the line above it

## Build 5

Fuel
- New switch "Spia della riserva accesa" on the fill-up form (also when editing)
- Consumption is measured from one fill-up with the light on to the next one, once two are marked; until then the 400 km average is used
- Stats and Fuel say which method the graph is showing

Spending by month
- Press and hold a month bar on Home, then drag to another month: the number and title follow, and lifting your finger returns to this month
- Same on the Stats screen, with a line above the bars showing the month, the total and the yearly part

Swipe to delete
- A gap between the amount and the trash block when a row is open

Fix
- Build 4 did not compile (one missing word); fixed

## Build 4

Swipe to delete on entries
- The page no longer scrolls while a row is dragged sideways
- An open row slides back when the page is scrolled or something else is tapped
- Only one row is open at a time
- Flick to open or close, stretch past the end, bouncy settle
- The trash icon pops in, with a haptic tick at the point where the row stays open

Screens
- Bottom buffer on the vehicle page, Stats and Settings, so the last item stops above the menu bar

Menu bar
- Each tab is tappable across its whole quarter of the bar and the full 56 pt height, not only the icon

## Build 3

Entries
- Tap any entry (fill-up, maintenance, expense, odometer) to edit it
- Delete button in the edit form, with a confirmation
- Swipe left on an entry to show an accent-coloured trash block, with a confirmation before deleting
- Press and hold still offers Delete, now with a confirmation

Look
- New iOS-style toggle switches with a soft knob shadow
- Stronger shadow under the menu bar
- The + button in the menu bar is now filled with the accent colour
- More space above the title on the new-entry screen (32 pt)

Screens
- Tapping the vehicle card on Home opens the full vehicle page
- The whole upper part of the vehicle card in the Garage is tappable
- Garage "In arrivo" shows only what is due in the next 30 days, plus anything overdue
- A PIAGGIO tag marks maintenance whose interval comes from the official Piaggio schedule
- Other full-width rows are now tappable across their whole width (checklist, maintenance picker, deadline cells, summary link)

Motion
- Bouncier taps, toggles, list changes and Save button
- New entries pop in, deleted ones slide out
- The tab content fade is unchanged

Navigation
- Swipe from left to right anywhere to go back (charts are excluded)

Project
- Build workflow uses the Intel macOS runner
- DESIGN.md and HANDOFF.md updated to match
