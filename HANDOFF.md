# HANDOFF.md — Scoot

Read this file first, then read `DESIGN.md` in full before touching any UI.
**Status, 22 Dec 2026:** version 1.5, build 34 (build 33 is in daily use on the owner's iPhone). All files exist. Section 5 has the current status; the round notes further down are history.

---

## 1. Project goal

A private iOS app (display name "Scoot") to manage vehicles. It is for one person in Italy, for personal use, installed by sideloading. It is not for the App Store.

What it does:
- **Fuel:** log fill-ups (litres, price per litre, odometer, date) and estimate consumption in km/L.
- **Maintenance:** log jobs (date, price, what was done, workshop). Each job carries its own "next service" rule (km, months, both, or never), as in the app OdoKeep.
- **Italian deadlines:** RCA insurance, Bollo, Revisione, with alerts.
- **Statistics** (own tab since build 32): totals, cost per month, cost per km, charts, split by category, yearly estimate, yearly recap (also a pop-up on 31 December).
- **Profile:** name, vehicles, backup/export, settings.
- Supports several vehicles. The user's own vehicle is a Piaggio Liberty 125 (nickname "Filippo", first registered January 2023, about 33,600 km, petrol 95, air-cooled, probably rear drum brake).

Defaults: km, litres, euros. **UI language Italian by default, English switchable** in Settings. No accounts, no plate number, no VIN, no email. All data stays on the phone.

The user took design inspiration from the app **OdoKeep** (layout, record types, statistics) and from **Daylio** (serif + sans pairing), and from **LastHop** (warm paper look and system fonts).

---

## 2. Key decisions and why

### Platform and delivery
- **Native SwiftUI + SwiftData, iOS 17+, fully local.** No backend, no accounts, no analytics.
  *Rejected:* a backend, accounts, iCloud/CloudKit sync (free-account sideloading cannot use iCloud, and the user wants privacy).
- **The user has no Mac.** Builds run on a GitHub Actions macOS runner. XcodeGen generates the Xcode project from `project.yml`, and the workflow produces an **unsigned .ipa**.
- **Install with Signulous** (paid signing service the user already uses; app does not expire every 7 days).
  *Rejected:* Sideloadly and AltStore (not needed).
  *Risk:* certificates can be revoked, and the app may need reinstalling, so data can be lost. Hence the in-app backup (JSON/CSV export, import, 30-day reminder).
- **STORAGE RULE (never break it, for this and every other app of the user):** the database is private and has its own name (`Scoot.store` in the app's own Application Support, explicit `ModelConfiguration(url:)`). Never use SwiftData's default container: Signulous gives every sideloaded app the same shared App Group, the default `default.store` goes there, and two apps wipe each other (happened 11 Nov 2026 with Cycle, all data after 2 Nov lost). Safety net on top (builds 21-23): daily automatic backups into the app's own Documents folder ("Sul mio iPhone › Scoot › Backup automatici", `UIFileSharingEnabled`), a configurable reminder to export a copy to iCloud Drive (Settings "Promemoria per esportare": Mai / 7 / 30 giorni, `backupReminderDays`, default 30), and a missing-data alarm with one-tap restore. Picking an outside folder (iCloud Drive) does not work on the user's phone: the picker's "Apri" never hands the folder over (builds 21-22), so do not try that again.
- The GitHub repo is meant to be **public** (free macOS build minutes). It must contain no personal data or secrets.
- Claude cannot compile Swift in its sandbox. Every build is therefore checked by the GitHub Actions run, and the user pastes back error lines from the `build-log` artifact.

### Design (locked in `DESIGN.md`)
- **Direction chosen: "Warm Paper".** Cream background, brown ink, one amber accent. Light only; **dark mode is parked** (do not add it).
  *Rejected directions:* "Midnight Editorial" (dark serif) and "Instrument Panel" (dark, mono).
- **Fonts: Apple system fonts only** (New York serif for headlines and figures, SF Pro for everything else). *Rejected:* bundled fonts (build 1 used Source Serif 4 and Inter, now removed), monospace fonts.
- Five colour tokens, an 8px spacing scale, corner radius 24 with a few listed exceptions, and "no gradients or shadows unless listed". Only the effects listed in DESIGN.md are allowed (the list grew as screens were approved; DESIGN.md is the one place that counts them).
- The accent is the only user-changeable colour (six presets in Settings). Presets were checked for contrast.
- **No red or other status colours.** Overdue is shown with a dark ink-filled chip and the word "Scaduta". Destructive actions use ink text with a trash icon and a confirmation.
- **Icons:** the four tabs use SF Symbols (`house`, `chart.bar`, `fuelpump`, `person`). Until build 31 there was a Garage tab with a custom front-view car. The user's own **solid scooter silhouette** (traced from an icon they supplied) appears only on vehicle cards, the first-launch card and the recaps. *Rejected:* outline and simplified scooter versions in the tab bar ("looks bad"), the SF Symbol `scooter`. The add button is a **+** (it was a pencil; the user changed it).
- **Chart colours** are tints of the accent only (100%, 55%, 28%).
- **Routine items (build 29):** the user's only frequent maintenance is inflating the tyres and topping up the oil, done on weekends. They are catalogue jobs ("Gonfiaggio pneumatici", "Rabbocco olio") with their own rules in `Services/Routine.swift`: due one month after the last time, moved to the first Saturday on or after it; shown in "In arrivo" (on the vehicle page since build 32) and named on Home's status line only from the due day; logged by holding the row (Cycle's hold-to-confirm feel, which the user asked for: "fun to check off"); they keep **no odometer reading, only date and time** (build 30); oil also has "Va bene" (checked, level fine) which logs nothing. He does not want oil *checks* logged, only top-ups. Quick hold buttons sit under the four tiles of the + sheet; he wants the tiles to stay four. Holding + opens a new fill-up (he logs fill-ups far more than anything else).
- **Text keeps fixed sizes; it does not follow the iPhone's Text Size setting** (Dynamic Type). Offered on 16 Dec 2026 (all, or reading text only with a cap) and turned down: the user does not use larger text, and the layouts are drawn around fixed sizes. Do not convert to text styles or `@ScaledMetric` unless he asks.

### Tabs and year recap (build 32, 21-22 Dec 2026)
- **No Garage tab.** The user has one vehicle and never opened it. Its place went to Statistiche, which he found hard to reach and confusingly named ("Riepilogo" now only means the recaps). Several vehicles still work: they live in Profile, and each vehicle page has its own "In arrivo".
- **Home stays as it is:** he likes it and does not want more on it. That is why "In arrivo" went to the vehicle page and Home only got a tappable status line. Do not move lists onto Home.
- **Recap notifications (build 34):** one at most on the 1st at 9:00 (`Notifier.recapDue`). On 1 January the year's replaces December's, the user's choice; if the year was already watched on the 31st, or its switch is off, December's arrives. They are planned at each reschedule for the next 1st, so they follow what has been seen. A tap goes `NotificationTap` -> `QuickRoute.shared.recap` -> `RootView.takeRecapRoute`, which goes ahead of the automatic pop-ups and never closes an open form. Switching a kind off never switches the recap itself off.
- **The year recap should be "something I look forward to all year"**: the show (ride, count-up, confetti) plays only in the pop-up, never on the page in Statistiche. December's recap comes before it, and the two never show in the same opening (his choice). The shared image is for himself, so it includes the amounts.

### Product and statistics
- **Fill-up form has no full/partial switch.** The user never fills to the brim (the tank does not read full consistently). One entry per stop, with the total litres. An optional "Spia della riserva accesa" switch was first turned down (2 Nov), then added at the user's request in build 5; since build 26 consumption depends on it entirely (see the next point).
- **Consumption is measured light to light only (build 26, agreed with the user on 19 Nov 2026).** The user fills up at varying levels (two bars, one bar or reserve light, depending on weather and commute), so no single fill-up is a reliable start or end; only the reserve light is a level he recognises every time, and he toggles it reliably and logs every fill-up. THE RULE: anything that compares km with litres uses stretches (from one light-on fill-up to the next; litres = the opening fill-up plus any in between, not the closing one): average consumption, chart points, best/worst stretch, the last-two-stretches pop-up, monthly consumption, fuel cost per km. Anything that only adds up or counts uses every fill-up: spending, litres bought, price per litre, number of fill-ups, litres per stop, km between fill-ups. The old 400 km rolling window is gone; never reintroduce a second method or switching. A stretch across a range edge (e.g. 28 Nov to 2 Dec) has its km split by date between its consecutive fill-ups and burns fuel at the stretch's rate, so each month counts only its own km. Margin = tank-level setting (user has 0.5 L) / litres; never show per-fill km/L.
- **Build 27 safety notes:** the database never crashes the app at launch: an unreadable `Scoot.store` is moved aside and the app starts empty so the wipe alarm can restore (ScooterLogApp.swift). Automatic backup rewrites today's file after any change (`AutoBackup.dirtyKey`, set by `ModelContext.didSave` and `.dataChanged`, written on `.background` and on open). File names use `Date.fileDay` (local time zone), never `.iso8601` (UTC). A stretch counts toward a range's stretch count only when at least half its km are inside the range.
- **Averages start from the first fill-up (build 33, 22 Dec 2026).** Cost per month counts calendar months from the first whole month of logging, the current one included (it used to be from the first entry, like OdoKeep). Reason: the user typed in a real workshop reading from March (27,000 km) and plans to add one from a photo (24,000 km, 19 Nov 2025), but logged nothing else before 26 October. Since build 34 one start holds for months, weeks, Al km, Al mese, Stima annua and records: the first whole month ("November 2026 is officially the first month of statistics and cost calculations"). Rule: `LoggingStart`. Totals and the year's km count everything. Never go back to dividing by the first entry's date.
- **Spending split is by cost, not by number of records.** A toggle can spread yearly costs (insurance, bollo) across the months they cover; it is off by default. Since build 34 it drives the cost per month and per km too (Statistiche, vehicle page, year recap): the user wanted one switch, not a second hidden rule.
- **Annual estimate** = latest yearly costs + average monthly variable spending × 12; shown only after 3 months of data (from the first whole month of logging).
- **Maintenance:** a catalogue of about 75 jobs in 16 categories, adapted to a scooter (CVT belt, rollers and so on). Car-only jobs and parts that do not apply (coolant on an air-cooled bike, rear shoes versus discs) are hidden unless a switch is on. The picker supports search, recents, multi-select and custom jobs.
- **Default next-service rules** come from Piaggio's own interval sheets for the Liberty 125–150 iGet. They are shown with a "Piaggio" tag; unverified ones carry "Da verificare" or no tag (see section 7).
- **Deadlines (Italy):**
  - Revisione: first due 4 years after first registration, then every 2 years, at the end of the month. For a January 2023 registration the first is due **31 January 2027**.
  - Bollo: due by the end of the month after the expiry month (a January registration gives **28 February 2027**).
  - RCA: yearly, with a 15-day grace period that applies only to annual policies and is shown as information only.
  - Alerts at 9:00: Revisione at 60, 30, 7 and 1 days before; RCA, Bollo and service items at 30, 7 and 1.
- **Privacy:** no plate, VIN, account or email anywhere. The vehicle sheet states this.
- **Skipped on purpose:** sharing a car with other users, multi-currency, a backend, Home Screen widgets, the fuel-price map (would need internet), photos on fill-ups. **Built later:** photos on maintenance and expenses, the PDF history for buyers (Settings > Storico per la vendita) and a Shortcuts action for a new fill-up (all build 8).

---

## 3. Tech stack and architecture

- Swift 5 mode, SwiftUI, **SwiftData**, **Swift Charts**, UserNotifications, LocalAuthentication.
- **XcodeGen** (`project.yml`), **GitHub Actions** (`macos-15-intel`, `xcodebuild`, unsigned .ipa).
- **Build machine rules (14 Dec 2026, commit `5b8428b`):** XcodeGen is downloaded as the official ready-made release zip, version set once in `build.yml` as `XCODEGEN_VERSION` (currently `2.49.0`; change it there to update), and the step checks `xcodegen --version`. Do not use `brew install` for build tools: Homebrew no longer ships ready-made packages for Intel Macs, so it built XcodeGen from scratch (5–15 min per build). Do not switch to the Apple Silicon runner (`macos-15`): on 2 Nov 2026 it never got a machine in 15 minutes (Hush hit the same on 4 Nov). The repo is public, so builds don't use monthly minutes. A full build takes about 3.7 min.
- Deployment target **iOS 17.0**, bundle id `com.personal.scooterlog`, iPhone only, portrait, light.
- No third-party packages. No bundled fonts.

### Folder structure (source of truth is the tree in section 11)

```
ScooterLog/
  App/            ScooterLogApp.swift  entry point, private Scoot.store; QuickRoute.swift (Shortcuts, icon menu)
  Design/         Theme.swift          tokens, fonts, effects, reusable components
  Models/         Models.swift         SwiftData models
                  Catalog.swift        maintenance jobs and categories, default rules
  Services/       Format.swift         number/date formatting helpers
                  Loc.swift            string lookup outside SwiftUI Text
                  Stats.swift          totals, months, split, consumption, annual estimate
                  Upcoming.swift       upcoming deadlines and service items
                  Notifier.swift       local notification scheduling, kinds, recap taps
                  Backup.swift         JSON/CSV export, import, ShareSheet
  Views/          RootView, HomeView, VehicleDetailView, UpcomingSection, VehicleFormView,
                  EntryForms (fuel, expense, odometer), MaintenanceViews, FuelView,
                  StatsView, Charts, Shared, and more added since (the repo is the full list)
  Resources/      Assets.xcassets (AppIcon, AccentColor, Scooter)
```

### How the pieces connect
- **Data:** models are `Vehicle` (owns everything), `FuelEntry`, `MaintenanceEntry` with `MaintenanceJob`, `ExpenseEntry` (also used for paid RCA/bollo/revisione costs), `OdometerReading`, `Deadline`. Next-service countdowns are **derived** from the latest job per job key; there is no separate rule model.
- **Navigation:** `RootView` switches four tabs (Home, Stats, Fuel, Profile) and shows the floating bar. The **+** button opens `NewEntrySheet`, whose tiles push the entry forms.
- **Refresh signal:** after any save or delete, code calls `DataSignal.fire()`. `RootView` listens and reschedules notifications.
- **Accent:** read from `@AppStorage("accent")` in the app entry, injected as the environment value `appAccent`. Views never hard-code the accent.
- **Language:** `@AppStorage("language")` ("it" or "en") sets the environment `locale`. **Italian text is the localisation key**: views write `Text("Attività recente")`, and the string catalogue (`Localizable.xcstrings`) holds the **English** translations. `Loc.tr(key, lang)` does lookups outside `Text`.
- **AppStorage keys in use:** `language`, `accent`, `userName`, `selectedVehicle`, `hideChecklist`, `statRange`, `statVehicle`, `spreadAnnual`, `tankMargin`, `alerts` (main notification switch), `notifyDeadlines`, `notifyMaintenance`, `notifyRoutine`, `notifyMonth`, `notifyYear`, `recapSeen`, `yearSeen`, `animations`, `haptics`, `lastBackup`, `faceID`.
- **Assets:** `Scooter` is a PDF vector template image. Source vectors are in `design-assets/`.

---

## 4. design.md (actually named `DESIGN.md`)

**`DESIGN.md` at the project root is the single source of truth for every design element.** The user calls it "design.md"; the file name is uppercase, so keep that exact name.

It covers: direction (Warm Paper, light only), fonts (New York + SF Pro, allowed sizes 11, 13, 15, 17, 22, 28, 32, 40, 56, plus 72 for the recap km), the five colour tokens (`bg` #F8F1E4, `surface` #FFFDF8, `ink` #4A2F20, `muted` #7A634F, `accent` #B85C10 default) with derived values (line, glow, chart tints), the six accent presets with contrast ratios, the 8px spacing scale, radius 24 with its listed exceptions, the allowed effects, deadline status chips, layout rules for every screen, icon rules, empty-state rules, motion and haptics, language, and a pre-ship checklist.

**It must be followed exactly. Do not change it, and do not deviate from it in code, without the user's explicit approval.** If a screen needs something it does not define, propose the addition to the user first.

`docs/design-preview.html` is the last interactive mockup of all screens (open it in a browser). It is a reference, `DESIGN.md` wins on any conflict.

---

## 5. Status

- **Version 1.5, build 35** (22 Dec 2026): "Save Image" in the recap share sheet. Compiles or not is shown by its GitHub run; not yet tried on the phone. Build 34: one start for every average, km of deadline payments ignored, recap notifications and Settings > Notifiche, installed and confirmed (its notifications have not been seen yet). Build 33: averages from the first fill-up, scrolling month chart, installed and confirmed. Build 32 (new tabs, year recap) is installed and confirmed; its 31 December pop-up has not been seen yet. Every file referenced by the code exists; the string catalogue has English for every key.
- Every round listed below, up to build 31, was built and installed. CHANGELOG.md has what each build changed. Labels such as "not yet tested" or "not compiled" in those notes are history, not current status.
- Not built: a unit-test target, a learned tank margin, Home Screen widgets, the fuel-price map, photos on fill-ups.
- Claude still cannot compile Swift in its sandbox: only the GitHub build proves a change compiles.
- **Installing (22 Dec 2026):** build 32 would not replace build 31: Signulous installed nothing new and gave no error, while the same file with another bundle id installed fine, so iOS was refusing the replacement (probably a new signing certificate). What worked, without losing data: export a backup outside Scoot, install a copy with another bundle id and name, import and compare there, only then delete the old app, install the normal .ipa, import, delete the copy. If "Versione" stays on the old number after an install, do this again. Never tell the user to delete the app before the data has been seen in another copy. The backup does not hold the settings.
- Known limit (build 32): the city distances in the year recap are straight lines from Rome (the user asked not to say so on screen), fixed in `YearDistance`.
- Known limit (build 28): grabbing a swipe row while it is still settling may make it jump once. A proper fix needs the row rewritten; left as is unless the user notices it.

### To do (agreed with the user, not started)
- (From build 34 the download carries the build number: "Scoot-34" with "Scoot-34.ipa" inside, asked for by the user after an old file was hard to tell from the new one. Before: "Scoot-ipa" / "Scoot.ipa".) **Rule for this list:** before pushing any build, go through the open items here and ask the user, item by item, whether to include them in that build. No open items right now.

---

## 6. Early build history (rounds 2-3)

**Round 2, 2 Nov 2026 (after the first successful GitHub build and install).** The first build compiled and installed. Changes made from the owner's testing notes (all approved by the owner; DESIGN.md updated to match): (1) iOS-style toggle with knob shadow (`SwitchControl` in `Theme.swift`); (2) tap any entry to edit it, with delete and confirmation, for fill-ups, maintenance, expenses and odometer readings (`EntryEditSheet`, `editing:` parameter on each form); (3) swipe left on a row for an accent trash block with confirmation (`SwipeToDelete` in `Shared.swift`); (4) Home vehicle card opens the vehicle page; (5) Garage vehicle card tappable anywhere, plus `contentShape` fixes on other full-width rows; (6) stronger menu-bar shadow (`BarShadow`); (7) Garage "In arrivo" limited to 30 days with a PIAGGIO tag (`Upcoming.dueSoon`, `UpcomingItem.isPiaggio`); (8) 32 pt space above the new-entry title; (9) bouncier motion (`Motion.spring/bounce/press`; `Motion.fade` keeps the original tab content fade); (10) swipe from left to right anywhere to go back (`SwipeBack.swift`, uses internal UIKit names looked up defensively, charts and open swipe rows excluded); (11) the + button in the bar is filled with the accent. The workflow now uses `macos-15-intel` because the arm64 macOS runners were unavailable. **None of this has been compiled or run yet.** Likely first places to look if the build fails: `SwipeBack.swift`, `SwipeToDelete`, `SwitchControl`, the `editing:` forms.

**Versioning:** from round 3 on, every upload bumps `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml` and adds an entry to `CHANGELOG.md` (version 1.1, build 2 is the first). 

**Round 3, 2 Nov 2026.** Round 2 built and ran correctly on the owner's phone. Changes (owner-approved): (12) swipe-to-delete rewritten to follow WhatsApp's swipe-to-archive: new `SwipeRow.swift` (`SwipeBridge` adds a pan recogniser to the page's UIScrollView, locks scrolling while a row is dragged sideways, closes an open row on scroll or on a tap elsewhere, one open row at a time) and a springier `SwipeToDelete` (flick, rubber band, `Motion.snap`, icon pop, haptic tick); (13) a 72 pt bottom buffer on the vehicle page, Stats and Settings; (14) tab bar touch targets enlarged to each tab's full quarter and 56 pt height. Not compiled or run yet. If the swipe does nothing, the likely cause is that the row's scroll view was not found in the view hierarchy (`SwipeBridgeView.attach`).
Small changes made outside those files: the backup-reminder text in `Notifier.swift` now uses a typographic apostrophe (matches the catalogue); `LineField` in `Theme.swift` now translates its placeholder and unit text. Decision: no insurer-name field on deadlines.

---

## 7. Known bugs and open questions

### Things to keep in mind
- String-catalogue keys with `%`: the stats margin text avoids a literal `%` in a localised key on purpose (it concatenates `Text(verbatim:)` with `Text("stima")`).
- Catalogue keys must match the code **exactly**, apostrophes included; typographic ones (’) are the norm.

### Open questions for the user
- **Spark plug interval:** Piaggio's Italian sheet lists it at 10,000 / 20,000 / 30,000 km, the English one only at 20,000. The code uses 10,000 and tags it "Da verificare". Ask the user to check their libretto.
- Unverified defaults: valve clearance check (20,000 km), gear oil (30,000 km), fork oil (40,000 km / 60 months), 12V battery (48 months), tyre age alert (72 months).
- Tank capacity of the Liberty 125 was used as 6.0 L in a mockup only; confirm with the user. It is a user-entered field.
- Rear brake type on the user's 2023 scooter (drum assumed).
- Bollo rule for a January registration (applied from the general rule, not verified on ACI).
- The "Nuova registrazione" sheet (tiles for Rifornimento, Manutenzione, Spesa, Aggiorna contachilometri) was **never shown as a mockup**; it was built from the text of `DESIGN.md` and needs the user's visual approval.
- Display name decided on 2 Nov 2026: **Scoot**. Internal names (project, folders, bundle id, `CFBundleName`) stay "ScooterLog"; Signulous shows that name in its install prompt, and the user said on 22 Dec 2026 to leave it. Never change the bundle id: the next build would install as a second, empty app.

Sources for the Piaggio schedule (Liberty 125–150 iGet):
- Italian: https://www.piaggio.com/mediaObject/piaggio/IT/servizi/interventi-da-effettuare/IT-Piaggio-IM-Liberty/original/IT-Piaggio-IM-Liberty.pdf
- English: https://wlassets.piaggio.com/wlassets/piaggio/gb/maintenance_intervals/Gamma-Liberty-125-150/original/Gamma+Liberty+125-150.pdf

---

## 8. User preferences and working conventions

- **Plan first, then build.** The user wants to see designs (interactive previews or mockups) and approve them before code.
- **Design is locked.** Follow `DESIGN.md`; propose changes, never make them silently.
- **Short answers.** The user replies with brief confirmations ("looks good") and wants brief, scannable responses: a couple of paragraphs or short lists, no walls of text. Lead with the answer.
- **Ask at most one question at a time**, and only when a real decision is needed.
- **Verify facts; flag uncertainty.** The user asked for Italian rules and the Piaggio schedule to be looked up and sourced. Say plainly what is verified and what is a guess.
- **Italian-first product.** UI default is Italian, English switchable. Italian text is the localisation key.
- **Privacy:** no plate, VIN, email or account anywhere. Do not put personal data in code or files.
- **No red.** No gradients or shadows beyond the effects listed in DESIGN.md. No bundled fonts. No dark mode yet.
- **The user is on a phone most of the time and on a Windows PC only sometimes.** Give GitHub steps that work from a browser on Windows.
- **Code style:** small SwiftUI views; use tokens and `Space`/`Radius`/`AppFont`, never literals; sizes only from the allowed list; spacing only on the 8px scale; no force-unwraps where avoidable; prefer simple expressions over long ones (the compiler cannot be run here).
- **Do not start extra features.** Stay inside the agreed scope; list ideas as "later".
- **Every build updates the progress files in the same push:** CHANGELOG.md (new entry), HANDOFF.md (status line at the top and section 5, to-do list, known limits) and DESIGN.md when the look or behaviour changed. Check all three before asking to push; never leave them for a later notes-only push. Notes-only changes with no build wait for the next build (user's rule, 16 Dec 2026).

---

## 9. Setup and run instructions

### Normal path (no Mac): GitHub Actions
1. On a Windows PC, create a **public** GitHub repository.
2. Upload **all** files from the project folder, including the hidden-looking `.github/workflows/build.yml` and the `ScooterLog/` folder (drag the contents of the unzipped folder into the repo's "Add file → Upload files" page, then commit).
3. Open the repo's **Actions** tab. The **Build IPA** workflow starts by itself (about 4 minutes). It can also be started manually with "Run workflow".
4. On success, open the run, download the artifact **Scoot-<build>** (for example Scoot-34), unzip it, and upload `Scoot-<build>.ipa` to **Signulous**; install on the iPhone.
5. On failure, download the artifact **build-log** (or copy the red error lines) and send it to Claude.

### With a Mac (optional)
```bash
brew install xcodegen
xcodegen generate
open ScooterLog.xcodeproj
# command line build for the simulator:
xcodebuild -project ScooterLog.xcodeproj -scheme ScooterLog \
  -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 15' build
```

### Checks that work without a Mac
```bash
pip install tree-sitter tree-sitter-swift
python3 tools/syntax_check.py        # reports syntax errors in every .swift file
```
This checks syntax only, **not types**. Only the GitHub build proves the code compiles.

### Tests
There is no test target yet.

---

## 10. Environment variables

**None.** The app and the workflow use no API keys, tokens or secrets. (The workflow uses only GitHub's built-in permissions.) Do not add any.

---

## 11. Where everything lives

The GitHub repo `roberto-64/scoot` holds the whole project. There is no separate download zip any more.

## Round 4 (built in build 5, not yet tested on the phone)
- Swipe-to-delete: a 16 pt gap (Space.s2) of bare background between the sliding row and the trash block (`SwipeToDelete` in Shared.swift; `reveal` is now 88 pt, block 72 pt).
- Reserve-light toggle on the fill-up form (new and edit). New field `FuelEntry.reserveLight` (Bool, default false: SwiftData adds it to an existing store by itself, unverified on the phone). Backup JSON carries it as an optional field, so older backups still load; CSV details say "reserve light".
- Consumption: `FuelStats.summary` (Services/Stats.swift) builds stretches between consecutive marked fill-ups (litres = first marked fill-up plus those in between, not the closing one; distance = odometer difference; point dated at the closing fill-up). (Build 26: stretches are now the only method; see the consumption rule near the top, `FuelStats.stretches` / `FuelStats.km(of:start:end:)`.)
- Hold and drag on the monthly bars: new `Views/ColumnScrub.swift` (a long-press recogniser on the enclosing UIScrollView, locks scrolling while held, same trick as `SwipeBridge`). Used in Home `spendSection` (number and title follow the held month) and Stats `MonthlyBars` (readout line above the bars: month and total, plus the yearly part). Both exclude swipe-back with `.blocksSwipeBack()`.
- Build 4 first failed to compile: `SwipeRow.swift` needed `override` on `gestureRecognizerShouldBegin` (UIView already has that method). Fixed, and the build then passed.
- Things to check on the phone: hold a bar without the page scrolling; drag across bars; the toggle row spacing; a fill-up edited after marking the toggle; existing data still there after the update.

## Round 5 (built in build 6, version 1.2 (6), not yet tested on the phone)
- Version number bumped: `MARKETING_VERSION` 1.2, `CURRENT_PROJECT_VERSION` 6 (shown in Settings), so builds can be told apart.
- Swipe-to-delete, divider lines: the line under an open row now stops at the same gap as the line above. Dividers are a top hairline on each row, so `HistoryRow` takes `previousID` and shortens its own top line while the row above is open (`SwipeCoordinator.shared.openID`, set by `SwipeToDelete`; sizes shared in `SwipeMetrics`). The three list screens (Fuel, Home recent, Vehicle detail) pass `previousID`. While a row is still being dragged the line below only shortens once the row has opened.
- Monthly bars (Home `spendSection`, Stats `MonthlyBars`): new `SpendScale.unit` and `SpendColumn` in Charts.swift. Bars follow everyday spending (tallest everyday bar = 55% of the height when yearly costs exist, 100% otherwise); the yearly part (rca, bollo, revisione) is stacked above in accent 55% (full accent for the held month on Home); when it would pass the chart height it is cut and fades out towards the top (style A). All bars share a 4 pt corner radius (DESIGN.md exception). Home chart 88 pt with 8 pt above and no caption; Stats cap 96 pt.
- Held-month legend (Home): `Views/MonthLegend.swift` (`FlowLayout`, `MonthLegend.items`, `MonthLegendView`). `MonthBucket` now carries `parts` (category name, amount, yearly or not), built in `StatsEngine.monthBuckets`; expenses use their own category name (Parcheggio, Multa, Pulizia...), fuel is "Carburante", maintenance "Manutenzione". The legend lists the biggest categories that fit two lines (text widths measured with UIFont) and ends with "Altre voci" = total of the rest. 40 pt (plus 16 pt above) is always reserved, so the Filippo card sits lower all the time.
- New-entry sheet is only as tall as its content (title, tiles, `Space.s4` + 34 pt bottom allowance), and grows to large when a form is opened inside it. Unverified: whether `.height` includes the bottom safe area; the 34 pt is a guess.
- Home status line: overdue ("N scadute", ink colour, `exclamationmark.circle.fill`) shown separately from "N in arrivo"; singular handled; a distance-only job past its km counts as overdue (`UpcomingItem.isOverdue` / `isComingUp`). New catalog keys (261 in total).
- Things to check on the phone: hold a bar without the page scrolling; drag across bars; July-style month (insurance) fades at the top while the other months are readable; the legend stays on two lines and the Filippo card never jumps; the legend adds up to the number; sheet height with four tiles and when a form opens; dividers when a row is swiped; status line wording with one overdue item; version number in Settings. Compile errors are possible: nothing here has been built yet.

## Round 6 (built in build 7, version 1.2 (7), not yet tested on the phone)
- `ColumnScrub` no longer waits 0.25 s: the long-press recogniser has `minimumPressDuration = 0` and runs alongside the page's own scroll. The first movement decides: sideways (over 6 pt) locks scrolling and keeps selecting; up or down (over 8 pt) cancels the selection (recogniser switched off and on) and the page scrolls. Check on the phone: instant highlight, sideways drag does not scroll, vertical drag starting on the bars still scrolls, a quick tap just flashes the month.

## Monthly recap (builds 14-15, version 1.4 (15), 2026-11-09, not yet tested on the phone)
- Files: `Services/Recap.swift` (`MonthRecap`: km per day via `KmStats.perDay`, split into Monday-to-Sunday weeks cut to the month; everyday spending only, so insurance/road tax/inspection are left out; fuel via `FuelStats.summary(range: .month)`; previous month for the "Rispetto a" pills), `Views/RecapView.swift` (`RecapSheet`, `RecapShareCard`, `RecapListView`, `RecapWeekBars`, `RecapPills`, `RecapWatermark`).
- `StatRange` has a new case `.month(Date)`.
- First-open trigger: `RootView.checkRecap()`. `@AppStorage("recapSeen")` holds "2026-10" for the month already shown. It runs on appear, when the app becomes active and when the lock is released; it is skipped while locked (`EnvironmentValues.appLocked`, set in `ScooterLogApp`), while the new-entry sheet is open, and when the previous month has no data. The recap sheet has its own host view (`Color.clear.sheet`) in `RootView`'s background. **Build 32:** `recapSeen` (and `yearSeen` for the year) is written only when the sheet is closed by hand; both recaps are decided after the 0.7 s wait and only if nothing else is open (`RootView.nothingOpen`), otherwise they wait for the next open. At most one recap per opening (`recapThisOpen`), the monthly one first.
- Share: `ImageRenderer` on `RecapShareCard` (scale 3) -> PNG in the temp folder -> `ShareSheet`.
- Settings: new section "Riepiloghi" under the tank margin, opens `RecapListView` (months newest first, grouped by year, each opens `RecapSheet`).
- Build 15: `RecapStart.date` (1 Nov 2026) is the first day that counts; everything earlier was testing. `KmStats.perDay(_, since:)` ignores readings before it, so the km of November are not polluted by the long gap from the April reading. The first pop-up is 1 Dec. The list also shows the running month ("in corso") for previews. The wide watermark must always be in an overlay/background: inside a ZStack it widened the layout (build 14 bug).
- Not verified on a device: ImageRenderer output (watermark, fonts, GeometryReader in the split bar) and the sheet's bottom gradient/buttons.

## Tab animation: "cascata dal basso" (build 13, 2026-11-09, not yet tested on the phone)
Chosen by the user from mockups (previews page, section "Tre idee più vivaci"); pages keep their normal look, no cards. `Views/Cascade.swift`: `CascadeIn` modifier + `cascadeToken` environment value. `RootView` bumps `cascadeTokens[tab]` when a tab is selected; every block marked `.cascadeIn(index)` on Home, Garage, Fuel and Profile resets below (54 pt, invisible) and springs up (`response 0.5, damping 0.5`, 0.055 s per index, index capped at 9). The screen itself fades in over the old one in 0.16 s (`Motion.tabIn`), the old one switches off after 0.18 s (`Motion.tabOut`). Tab screens stay alive (each tab remembers its position). Tune: `rise`, `step`, spring in Cascade.swift. The "from the top" version was also mocked (user preferred from below).

## Tab animation: earlier tries (2026-11-07)
The user tried the soft fade (builds 10/11) and the bouncy pop (build 12) and is "not a fan" of either; he will come back to it later. Build 9 has the original behaviour (screens rebuilt on switch, 0.35 s calm spring fade). If he asks to go back, restore `RootView` body from build 9 (`Group { switch tab ... }.animation(Motion.fade, value: tab)`), or iterate on `tabScreen` / `Motion.tabIn/tabOut` / the scale in build 12. Ask what he dislikes first (too slow? the bounce? remembering the position per tab?).

## Round 9 (build 12, not yet tested on the phone)
- Tab content got a bounce on request: `RootView.tabScreen` now also scales the incoming screen from 0.92 to 1 with `Motion.bounce` (response 0.4, damping 0.52), opacity fade shortened to 0.22 s (`Motion.tabIn`); the outgoing screen keeps full size and switches off after 0.4 s (`Motion.tabOut`), then snaps to 0.92 while hidden. If it feels too wobbly: raise the damping or drop the scale to 0.96.

## Round 8 (build 10, version 1.3 (10); build 11 fixes the hidden tab bar: `FloatingBar` needs `.zIndex(10)` because the selected screen has zIndex 1; not yet tested on the phone)
- Tab switching (`RootView.tabScreen`, `Motion.tabIn/tabOut`): the four tab screens are no longer rebuilt on every switch. They all stay alive; the selected one is on top (`zIndex`) and fades in over the old one with a 0.3 s ease-in-out, the old one drops to opacity 0 after 0.3 s (no dip). Hidden screens do not take touches and are hidden from VoiceOver. Side effect, chosen by the user: each tab keeps its scroll position and any opened page when you come back. The user chose "soft fade" over slide/rise. Locked rule in DESIGN.md updated. Check: tapping tabs quickly, a page opened inside a tab is still there when you return, Home slide still works, nothing flickers at launch, battery/heat not worse.

## Round 7 (built in build 8, version 1.3 (8); build 9 = same plus the slide fix, not yet tested on the phone)
Build 7 was tested by the user (2026-11-04): the instant hold on the month bars works great. Build 5 was tested earlier and works well.
Everything below was approved in mockups and written in one go. **None of it has been compiled.**

- **Sliding card (Home):** the Filippo card sits directly under the month bars. Holding a month slides it down with `Motion.spring` to uncover the legend; slide depth follows the legend rows (1 row about 34 pt, 2 rows about 56 pt) and changes while dragging between months (`MonthLegend.height(rows:)`, `legendMonth`, `barsWidth` in `HomeView.spendSection`). **Build 9 fix:** in build 8 the card jumped without animation (it was moved by a height change). Now the legend takes no room; the card and "Attività recente" are moved with `.offset(y: slideAmount)` (set inside `withAnimation` in the `ColumnScrub` callbacks, plus `.animation(Motion.spring, value:)`).
- **Km percorsi (Stats):** `KmStats` in Services/Stats.swift (km between consecutive odometer readings spread evenly over the days; weeks Monday to Sunday) and `Views/KmBars.swift` (Mese / Settimana switch, hold and drag readout, average and best of finished periods). Inserted before "Spesa mensile" in `StatsView`.
- **Il tuo anno con Filippo:** `Views/YearView.swift` (`YearSummary`, `YearCard`, `YearView`), card at the bottom of Stats under "Stima annua". Current year only until build 31; any year since build 32. Subtitle "2026 · dal 2 novembre" is the only partial-year text. "Mese più caro" ignores insurance, bollo and revisione.
- **Shortcuts and icon menu:** `App/QuickRoute.swift`: `NewFuelIntent` (App Intent, `openAppWhenRun`), `ScootShortcuts` (AppShortcutsProvider), `QuickRoute.shared.pending`, `AppDelegate`/`SceneDelegate` for the long-press icon menu (`UIApplicationShortcutItems` in project.yml). `RootView` takes the pending route and opens the new-entry sheet with `NewEntrySheet(initialRoute:)`. Unverified: App Intents under Signulous signing and iOS 27; the custom scene delegate with SwiftUI's `App` lifecycle (cold launch from the icon menu is read in `configurationForConnecting`, warm launch in `SceneDelegate.windowScene(_:performActionFor:)`). A Control Center widget extension is NOT planned.
- **Storico per la vendita (PDF):** Settings row (`salesSection`) opens `Views/SalesHistoryView.swift`: `SalesReport` (data), `SalesPDF` (UIGraphicsPDFRenderer, A4, page breaks), PDFKit preview, "Condividi PDF" through `ShareSheet`. Make and model only (never "Filippo"), no photos, the owner's language. Vehicle menu appears when there is more than one vehicle.
- **Photos:** new `@Model EntryPhoto` (Views/Photos.swift; `@Attribute(.externalStorage) data`, relationships `MaintenanceEntry.photos` and `ExpenseEntry.photos`, cascade delete, added to the schema in `ScooterLogApp`). `PhotoSection` in `MaintenanceEntryView` and `ExpenseFormView` (thumbnails, "Aggiungi" tile, choice dialog, camera via `UIImagePickerController`, library via `.photosPicker`, max 8). Photos are held in the form until saved; save deletes and re-creates them. Shrunk to 1600 px, JPEG 0.7. `PhotoViewer`: full-screen cover, UIScrollView pinch zoom (double tap too), "N di M", "Elimina foto". Backup JSON carries `photos: [Data]?` (base64) on `MaintDTO` and `ExpDTO` (optional, older backups still load); restore re-creates them. Not in CSV, not in the PDF. `NSCameraUsageDescription` added. Unverified: SwiftData adding a new entity to an existing store, camera permission under Signulous, backup file size.
- **Search in Storico:** `Views/HistorySearch.swift` (`HistoryFilter`, `HistorySearch.haystack/matches/highlighted`, `HistorySearchField`, `HistoryFilterChips`), wired into `VehicleDetailView`. While searching or filtering: result count, total cost, flat list with matches marked (`HistoryRow(highlight:)`; workshop and notes are shown under maintenance rows while searching); otherwise month groups.
- 308 catalog keys. Weekly odometer reminder: dropped by the user (not built).
- Things to check on the phone: everything above, plus existing data still there after the update, the slide with 1 and 2 legend rows, week bars, the yearly page, the Shortcuts action (and adding it to Control Center / Action Button / lock screen), the icon long-press menu (cold and warm), a PDF with a few entries, adding a photo (camera and library), opening it, pinch zoom, deleting, a backup with photos and restoring it, search words (workshop, month name, an amount, a km number).
- Compile risks I would look at first if the build fails: `QuickRoute.swift` (App Intents, scene delegate), `Photos.swift` (`photosPicker`, `preparingThumbnail`), `HistorySearch.highlighted` (AttributedString index conversion), `SalesHistoryView.swift` (the `Binding` for the share sheet item), `KmBars.swift`.

## Activity page (build 16, version 1.4 (16))
- `Views/HistoryList.swift`: `HistoryList(vehicles:showVehicle:)` holds search field, filter chips, search results and month groups (`MonthGroup`). Used by `VehicleDetailView` (one vehicle) and by `ActivityView`.
- `ActivityView`: pushed from Home, via the "Attività recente >" title (`NavigationLink` in `HomeView.recentSection`). Shows all vehicles; the vehicle name appears on rows when there is more than one.

## Last two tanks pop-up (build 17, version 1.4 (17), not yet tested on the phone)
- `Services/TankRecap.swift`: `TankRecap.make(vehicles:marginLiters:)`. Needs 3 reserve-light fill-ups on the vehicle with the newest fill-up, the newest being its latest. Tank = from one marked fill-up to the next; litres = the first one plus those in between, not the closing one. km/L = both tanks together; plus/minus = tank-level margin / litres.
- `Views/TankRecapView.swift`: `TankRecapCard`, dim + centred card, shown as an `.overlay` of `RootView` (not a sheet).
- Trigger in `RootView`: on scene `.background` the latest fill-up key is stored in `tankArmed`; on the next `.active`/appear, if `tankArmed == key` and `tankSeen != key`, the card shows after 0.9 s (skipped while locked, new-entry sheet open, monthly recap open) and `tankSeen = key`. Locking while it shows resets `tankSeen` so it returns after unlock. The first background after installing this build arms the current latest fill-up, so the pop-up can appear once for it.
- Same build: chart hint wording ("Servono almeno 400 km in totale tra i rifornimenti registrati") and `.chartXScale(range: .plotDimension(padding: 12))` on `ConsumptionChart` and `PriceChart`.

## Tab tap and recap weeks (build 18, version 1.4 (18), not yet tested on the phone)
- `Views/TabTap.swift`: `TabTap.send(tab)` is called by `FloatingBar` when the tapped tab is already selected. `TabTapHelper(tab:)` (a zero-size UIKit view in the background of each tab's main page, inside the scroll view) listens; if its `UINavigationController` has more than one page it pops one (`popViewController`), otherwise it scrolls the enclosing `UIScrollView` to the top. Unverified on device: that a UIKit pop keeps SwiftUI's `NavigationStack` in sync (the swipe-back already uses UIKit), and the scroll offset with the safe-area insets.
- `MonthRecap.make`: weeks are Monday-to-Sunday cut to the month; a first or last week with under 4 days is merged into its neighbour.

## Data loss investigation (build 19)
- 11 Nov 2026: the user opened the app and the database was empty, while the settings (accent, "Ultimo backup") survived, so the app was not reinstalled. No model, container or bundle ID change since the Nov 7 upload. The only in-app wipes are deleting the vehicle (`VehicleFormView`, with confirmation) and restoring a backup (`BackupService.restore`, with confirmation).
- `Services/DatabaseExport.swift` + Settings row "Esporta database (diagnostica)": zips `default.store`, `-wal`, `-shm`, `.default_SUPPORT` and `report.txt` (file listing with dates, version, settings) through `NSFileCoordinator(.forUploading)`. Analyse it with sqlite3: `Z_PRIMARYKEY.Z_MAX` (deleted rows vs a new store), `ATRANSACTION`/`ACHANGE` (history with timestamps), free pages and WAL frames for leftovers.
- `BackupImporter`: picker accepts `[.json, .data]`, contents still validated.

## Safety net (builds 21-23, not yet fully tested on the phone)
- Build 23: the folder is fixed, `Documents/Backup automatici` (visible in Files thanks to `UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace`); on by default (`AutoBackup.isOn`); automatic backups do not update `lastBackup`, which drives the export reminder (`backupReminderDays`: 0 never, 7 or 30; build 24). `FilesPicker` opens files `asCopy: true`; "Importa backup" uses it too. The notes below about the folder bookmark are history.
- `Services/AutoBackup.swift`: folder chosen with `DocumentPicker([.folder])` (`Views/DocumentPicker.swift`: `FilesPicker.present` shows `UIDocumentPickerViewController` with UIKit `present` on the top view controller; inside a SwiftUI `.sheet` its "Apri" did nothing for folders, build 21), stored as a bookmark in `autoBackupFolder`. `runIfDue` on appear/active: on, folder set, data not empty, not yet today → `write` (NSFileCoordinator, `.forReplacing`), then prune to 30. `latest()` reads newest valid file (maps `.name.json.icloud` placeholders back; coordinated read downloads).
- Alarm: `RootView` stores `knownEntryCount` on `.background` (vehicles + all entries; not while the alarm is up). On appear/active/unlock, if `knownEntryCount > 0` and the app is empty → `WipeAlarmCard` (`Views/WipeAlarmView.swift`) with the newest automatic backup; restore uses `BackupService.restore` without a confirmation (the app is empty). Deleting everything on purpose does not trigger it, because the count is saved at background.
- Unverified on device: folder bookmark across launches for an iCloud Drive folder, coordinated write and read in iCloud, the picker sheet closing itself after a pick.

## Root cause of the 11 Nov data loss, fixed in build 20
- The diagnostic export showed the store at `/Containers/Shared/AppGroup/<uuid>/Library/Application Support/default.store`: Signulous signs every sideloaded app with the same App Group, and SwiftData's default `ModelContainer(for:)` puts `default.store` in the first App Group. `roberto-64/cycle` (`.modelContainer(for: [Subscription, Payment, Category])`, default store) used the same file. History strings: `com.personal.cycle`, `Cycle`, three "lightweight migration from model with digest ..."; last transaction 2026-11-11 15:35:46 UTC by ScooterLog; `Z_PRIMARYKEY.Z_MAX` = 0 for every entity; no trace of old rows. Not recoverable.
- Fix: explicit `ModelConfiguration("Scoot", schema:, url: URL.applicationSupportDirectory/Scoot.store)`. Every other SwiftData app of the user (Cycle, and the planned recipe and colouring apps) must do the same, with its own file name, or it keeps sharing `default.store` with the others.
- Info.plist now takes `CFBundleShortVersionString`/`CFBundleVersion` from the project settings.
