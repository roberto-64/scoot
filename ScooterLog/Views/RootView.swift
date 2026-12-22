import SwiftUI
import SwiftData
import UniformTypeIdentifiers

enum AppTab: Int, Hashable {
    case home, stats, fuel, profile
}

enum NewRoute: Hashable {
    case fuel, maintenance, expense, odometer
}

struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appLocked) private var locked
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("language") private var language = "it"
    @AppStorage("alerts") private var alerts = true
    @AppStorage("lastBackup") private var lastBackup: Double = 0
    @AppStorage("backupReminderDays") private var reminderDays = 30
    /// Month ("2026-10") whose recap pop-up has already been shown and closed.
    @AppStorage("recapSeen") private var recapSeen = ""
    @State private var recapRef: RecapRef? = nil
    /// The month to mark as seen when the sheet closes. Empty = do not mark.
    @State private var recapShown = ""
    /// Last year whose recap pop-up has been shown and closed. See `checkYear`.
    @AppStorage("yearSeen") private var yearSeen = 0
    @State private var yearRef: YearRef? = nil
    /// The year to mark as seen when the sheet closes (`yearRef` is already nil by then). 0 = do not mark.
    @State private var yearShown = 0
    /// A recap (monthly or yearly) has already come up since the app was opened: the other one waits for the next open.
    @State private var recapThisOpen = false
    /// Waits for room to open the recap whose notification was tapped.
    @State private var routeTask: Task<Void, Never>? = nil
    @AppStorage(NotifyKind.deadlines.key) private var notifyDeadlines = true
    @AppStorage(NotifyKind.maintenance.key) private var notifyMaintenance = true
    @AppStorage(NotifyKind.routine.key) private var notifyRoutine = true
    @AppStorage(NotifyKind.month.key) private var notifyMonth = true
    @AppStorage(NotifyKind.year.key) private var notifyYear = true
    /// Fill-up whose "last two tanks" pop-up has already been shown, and the one that was in the app when it
    /// last went to the background (the pop-up waits for the next open, not the moment of saving).
    @AppStorage("tankSeen") private var tankSeen = ""
    @AppStorage("tankArmed") private var tankArmed = ""
    @AppStorage("tankMargin") private var tankMargin = 0.5
    @State private var tankRecap: TankRecap? = nil
    /// Missing-data alarm: how many entries the app had when it last left the screen.
    @Environment(\.modelContext) private var context
    @AppStorage("knownEntryCount") private var knownCount = 0
    @State private var wipeAlarm: WipeAlarm? = nil
    @State private var alarmRestoreFailed = false
    @State private var tab: AppTab = .home
    @State private var showNew = false
    /// Form to open straight away when the sheet comes from Shortcuts or the icon menu.
    @State private var openRoute: NewRoute? = nil
    @ObservedObject private var quick = QuickRoute.shared
    /// Bumped for the tab that is coming in, so its blocks replay the bounce-in (see Cascade.swift).
    @State private var cascadeTokens = [0, 0, 0, 0]

    var body: some View {
        ZStack(alignment: .bottom) {
            // All four screens stay alive, so switching never has to build anything (no hiccup) and each
            // tab remembers where you were. The chosen one sits on top and fades in over the others.
            tabScreen(.home) {
                HomeView(onAdd: { showNew = true }, onStats: { withAnimation(Motion.spring) { tab = .stats } })
            }
            tabScreen(.stats) { StatsView() }
            tabScreen(.fuel) { FuelView() }
            tabScreen(.profile) { ProfileView() }
            FloatingBar(tab: $tab, onNew: { showNew = true },
                        onNewFuel: { openRoute = .fuel; showNew = true })
                .zIndex(10)
        }
        .toastHost(bottom: Space.s8 + Space.s1)
        .sheet(isPresented: $showNew, onDismiss: { openRoute = nil }) {
            NewEntrySheet(initialRoute: openRoute)
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(Radius.base)
                .presentationBackground(Theme.bg)
        }
        .background(
            // Own host view, so it never competes with the new-entry sheet above.
            Color.clear.sheet(item: $recapRef, onDismiss: recapClosed) { ref in
                RecapSheet(vehicles: vehicles, month: ref.month)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(Radius.base)
                    .presentationBackground(Theme.bg)
            }
        )
        .background(
            Color.clear.sheet(item: $yearRef, onDismiss: yearClosed) { ref in
                YearSheet(vehicles: vehicles, year: ref.year)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(Radius.base)
                    .presentationBackground(Theme.bg)
            }
        )
        .alert("File non valido", isPresented: $alarmRestoreFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Questo file non è un backup di Scoot.")
        }
        .overlay {
            if let a = wipeAlarm {
                WipeAlarmCard(alarm: a,
                              onRestore: { f in restore(f.data, count: f.count) },
                              onPickFile: {
                                  withAnimation(Motion.spring) { wipeAlarm = nil }
                                  DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                      FilesPicker.present(types: [.json, .data]) { url in restoreFromFile(url) }
                                  }
                              },
                              onLater: { withAnimation(Motion.spring) { wipeAlarm = nil } })
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    .zIndex(30)
            }
        }
        .overlay {
            if let t = tankRecap {
                TankRecapCard(recap: t) { withAnimation(Motion.spring) { tankRecap = nil } }
                    .transition(.opacity.combined(with: .scale(scale: 0.94)))
                    .zIndex(20)
            }
        }
        .onChange(of: tab) { _, new in cascadeTokens[new.rawValue] += 1 }
        .onAppear { Routine.clearOldKm(vehicles, context: context); askNotifications(); reschedule(); takeQuickRoute(); takeRecapRoute(); checkWipe(); AutoBackup.runIfDue(vehicles: vehicles); checkRecap(); checkYear(); checkTank() }
        .onChange(of: quick.pending) { _, _ in takeQuickRoute() }
        .onChange(of: quick.recap) { _, _ in takeRecapRoute() }
        .onChange(of: scenePhase) { _, p in
            if p == .active {
                reschedule(); takeRecapRoute(); checkWipe(); AutoBackup.runIfDue(vehicles: vehicles); checkRecap(); checkYear(); checkTank()
            } else if p == .background {
                // Really left: what waits for "the next open" may show from here on.
                recapThisOpen = false
                routeTask?.cancel()
                armTank()
                // Protect what was logged today right away (only rewrites if something changed).
                AutoBackup.runIfDue(vehicles: vehicles)
                // While the alarm is up the app is empty on purpose: keep the old count so it can come back.
                if wipeAlarm == nil { knownCount = AutoBackup.entryCount(vehicles) }
            }
        }
        .onChange(of: locked) { _, nowLocked in
            if nowLocked {
                routeTask?.cancel()
                // Closed by the lock, not by hand: they come back after unlocking.
                recapShown = ""
                recapRef = nil
                yearShown = 0
                yearRef = nil
                // Closed by the lock before it was read: let it come back after unlocking.
                if tankRecap != nil { tankRecap = nil; tankSeen = "" }
            } else {
                askNotifications(); takeRecapRoute(); checkWipe(); checkRecap(); checkYear(); checkTank()
            }
        }
        .onChange(of: notifyState) { _, _ in reschedule() }
        .onChange(of: alerts) { _, _ in askNotifications(); reschedule() }
        .onReceive(NotificationCenter.default.publisher(for: .dataChanged)) { _ in reschedule(); AutoBackup.markDirty() }
        // Every save, including SwiftData's own automatic ones, marks today's backup as out of date.
        .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)) { _ in AutoBackup.markDirty() }
    }

    private func tabScreen<Content: View>(_ t: AppTab, @ViewBuilder content: () -> Content) -> some View {
        let on = tab == t
        return content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(on ? 1 : 0)
            .animation(on ? Motion.tabIn : Motion.tabOut, value: on)
            .zIndex(on ? 1 : 0)
            .allowsHitTesting(on)
            .accessibilityHidden(!on)
            .environment(\.cascadeToken, cascadeTokens[t.rawValue])
    }

    private func takeQuickRoute() {
        guard let r = quick.pending else { return }
        quick.pending = nil
        openRoute = r
        showNew = true
    }

    /// Everything outside the entries that changes what is planned: the switches, the language, a recap just seen.
    private var notifyState: String {
        "\(notifyDeadlines) \(notifyMaintenance) \(notifyRoutine) \(notifyMonth) \(notifyYear) "
            + "\(language) \(reminderDays) \(recapSeen) \(yearSeen)"
    }

    /// iOS asks once per installation. Until build 33 it only happened when the switch was turned on by hand, so
    /// a new installation (where it is already on) never asked and nothing ever arrived.
    private func askNotifications() {
        guard alerts, !locked, !vehicles.isEmpty else { return }
        Notifier.requestAuthorization { reschedule() }
    }

    /// Opens the recap whose notification was tapped, ahead of whatever would have opened by itself. Behind the
    /// Face ID lock it waits for the unlock; over a form or another sheet it waits for that to be closed, so
    /// nothing half-written is lost. Leaving the app or locking stops the wait; it starts again on return.
    private func takeRecapRoute() {
        routeTask?.cancel()
        guard quick.recap != nil, !locked else { return }
        routeTask = Task { @MainActor in
            // As for the others: the app must have finished appearing.
            try? await Task.sleep(for: .seconds(0.5))
            while !Task.isCancelled, let route = quick.recap {
                if openRecap(route) {
                    quick.recap = nil
                    return
                }
                try? await Task.sleep(for: .seconds(0.4))
            }
        }
    }

    /// True when dealt with: opened, already open, or nothing left to show.
    private func openRecap(_ route: RecapRoute) -> Bool {
        switch route {
        case .month(let m) where recapRef?.month == m: return true
        case .year(let y) where yearRef?.year == y: return true
        default: break
        }
        guard !showNew, recapRef == nil, yearRef == nil, tankRecap == nil, wipeAlarm == nil,
              !FilesPicker.somethingPresented else { return false }
        switch route {
        case .month(let m):
            let days = KmStats.perDay(vehicles, since: RecapStart.date)
            guard MonthRecap.hasData(vehicles: vehicles, month: m, perDay: days) else { return true }
            // An old notification must not put `recapSeen` back to an earlier month.
            recapShown = m == Date().startOfMonth.addingMonths(-1) ? RecapKey.string(m) : ""
            recapRef = RecapRef(month: m)
        case .year(let y):
            guard YearSummary.years(vehicles).contains(y) else { return true }
            yearShown = y
            yearRef = YearRef(year: y)
        }
        recapThisOpen = true
        return true
    }

    /// If Scoot had entries when it last left the screen and now opens empty, something wiped it:
    /// show the alarm with the newest automatic backup (looked up off the main thread, it may download).
    private func checkWipe() {
        guard !locked, wipeAlarm == nil, knownCount > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            guard !locked, wipeAlarm == nil, knownCount > 0, AutoBackup.entryCount(vehicles) == 0 else { return }
            let known = knownCount
            DispatchQueue.global(qos: .userInitiated).async {
                let found = AutoBackup.latest()
                DispatchQueue.main.async {
                    guard wipeAlarm == nil, AutoBackup.entryCount(vehicles) == 0 else { return }
                    recapShown = ""
                    recapRef = nil
                    yearShown = 0
                    yearRef = nil
                    tankRecap = nil
                    Haptics.warning()
                    withAnimation(Motion.spring) { wipeAlarm = WipeAlarm(knownCount: known, found: found) }
                }
            }
        }
    }

    private func restore(_ data: Data, count: Int) {
        if BackupService.restore(data, into: context) {
            Haptics.success()
            DataSignal.fire()
            knownCount = count
            withAnimation(Motion.spring) { wipeAlarm = nil }
        } else {
            alarmRestoreFailed = true
        }
    }

    private func restoreFromFile(_ url: URL) {
        let opened = url.startAccessingSecurityScopedResource()
        defer { if opened { url.stopAccessingSecurityScopedResource() } }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = try? Data(contentsOf: url),
              let file = try? decoder.decode(BackupFile.self, from: data) else {
            alarmRestoreFailed = true
            return
        }
        restore(data, count: AutoBackup.entryCount(file))
    }

    /// On the first open of a new month, shows the recap of the month that just ended (once).
    /// Nothing opens while the Face ID lock is up, over another sheet, or when the month has no data.
    private func checkRecap() {
        guard let month = monthDue else { return }
        // A short wait so the app has finished appearing (or unlocking) before the sheet slides up. Only then is it
        // decided: if something else is open by now (+ tapped at once), the recap waits for the next open.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            guard recapSeen != RecapKey.string(month), nothingOpen else { return }
            recapThisOpen = true
            recapShown = RecapKey.string(month)
            recapRef = RecapRef(month: month)
        }
    }

    /// The month that just ended, when its recap has something to say and was not seen yet.
    private var monthDue: Date? {
        let previous = Date().startOfMonth.addingMonths(-1)
        guard previous >= RecapStart.date, recapSeen != RecapKey.string(previous) else { return nil }
        let days = KmStats.perDay(vehicles, since: RecapStart.date)
        return MonthRecap.hasData(vehicles: vehicles, month: previous, perDay: days) ? previous : nil
    }

    private func recapClosed() {
        guard !recapShown.isEmpty else { return }
        recapSeen = recapShown
        Notifier.clear(.month(Date().startOfMonth.addingMonths(-1)))
    }

    /// The yearly recap opens by itself on 31 December, or on the first open after it (then it is about the year that
    /// just ended). When a monthly recap is due too, that one goes first and the year waits for the next open.
    /// Both recaps count as seen only once closed by hand.
    private func checkYear() {
        let cal = Calendar.current
        let today = cal.dateComponents([.year, .month, .day], from: Date())
        guard let thisYear = today.year else { return }
        let year = (today.month == 12 && today.day == 31) ? thisYear : thisYear - 1
        // Seen "in the future": the iPhone's date had been moved forward to try it. Forget it, so the real one shows.
        if yearSeen > year { yearSeen = year }
        // Never for years before Scoot was in real use (old entries can be dated earlier).
        guard year >= cal.component(.year, from: RecapStart.date), yearSeen < year,
              YearSummary.years(vehicles).contains(year), monthDue == nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            guard yearSeen < year, nothingOpen else { return }
            recapThisOpen = true
            yearShown = year
            yearRef = YearRef(year: year)
        }
    }

    /// The Face ID lock and the missing-data alarm set `yearShown` to 0 first.
    private func yearClosed() {
        guard yearShown > 0 else { return }
        yearSeen = max(yearSeen, yearShown)
        Notifier.clear(.year(yearShown))
    }

    /// Room for a recap: no lock, no alarm, no other pop-up, form or sheet anywhere, and none shown since the app opened.
    private var nothingOpen: Bool {
        !locked && !showNew && recapRef == nil && yearRef == nil && !recapThisOpen && quick.recap == nil
            && tankRecap == nil && wipeAlarm == nil && scenePhase != .background && !FilesPicker.somethingPresented
    }

    /// When the app leaves the screen, remembers the latest fill-up. The next time the app opens, the
    /// pop-up for that fill-up shows once (so it does not appear right after saving).
    private func armTank() {
        if let r = TankRecap.make(vehicles: vehicles, marginLiters: tankMargin) { tankArmed = r.key }
    }

    /// On the first open after a fill-up, shows the last two tanks (once per fill-up).
    private func checkTank() {
        guard !locked, !showNew, recapRef == nil, yearRef == nil, tankRecap == nil, wipeAlarm == nil, scenePhase != .background else { return }
        guard let r = TankRecap.make(vehicles: vehicles, marginLiters: tankMargin),
              r.key == tankArmed, r.key != tankSeen else { return }
        // A short wait so the app has finished appearing, and the monthly recap (if any) goes first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            guard !locked, !showNew, recapRef == nil, yearRef == nil, quick.recap == nil,
                  tankRecap == nil, tankSeen != r.key else { return }
            tankSeen = r.key
            withAnimation(Motion.spring) { tankRecap = r }
        }
    }

    private func reschedule() {
        var reminder: Date? = nil
        if let first = vehicles.first, reminderDays > 0 {
            let base = lastBackup > 0 ? Date(timeIntervalSince1970: lastBackup) : first.createdAt
            reminder = base.addingDays(reminderDays)
        }
        Notifier.reschedule(vehicles: vehicles, lang: language, enabled: alerts, backupReminder: reminder,
                            recapSeen: recapSeen, yearSeen: yearSeen)
    }
}

struct FloatingBar: View {
    @Environment(\.appAccent) private var accent
    @Binding var tab: AppTab
    var onNew: () -> Void
    /// Holding + (build 29): straight to a new fill-up.
    var onNewFuel: () -> Void
    /// Set when the hold fired, so lifting the finger afterwards does not also open the tiles.
    @State private var heldOpen = false
    @Namespace private var ns

    var body: some View {
        HStack(spacing: Space.s1) {
            HStack(spacing: 0) {
                tabButton(.home) { Image(systemName: "house").font(.system(size: 20, weight: .medium)) }
                tabButton(.stats) { Image(systemName: "chart.bar").font(.system(size: 20, weight: .medium)) }
                tabButton(.fuel) { Image(systemName: "fuelpump").font(.system(size: 20, weight: .medium)) }
                tabButton(.profile) { Image(systemName: "person").font(.system(size: 20, weight: .medium)) }
            }
            .padding(.horizontal, Space.s1)
            .frosted()

            Button {
                if heldOpen { heldOpen = false; return }
                onNew()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Theme.surface)
                    .frame(width: Space.s7, height: Space.s7)
                    .background(accent, in: RoundedRectangle(cornerRadius: Radius.base, style: .continuous))
                    .barShadow()
            }
            .buttonStyle(PressStyle())
            // Opens while the finger is still down, like a context menu.
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                    heldOpen = true
                    Haptics.thump()
                    onNewFuel()
                }
            )
            .accessibilityAction(named: Text("Nuovo rifornimento")) { onNewFuel() }
        }
        .padding(.horizontal, Space.s2)
        .padding(.bottom, Space.s1)
        .sensoryFeedback(.selection, trigger: tab)
    }

    private func tabButton<Icon: View>(_ t: AppTab, @ViewBuilder icon: () -> Icon) -> some View {
        let on = tab == t
        return Button {
            if tab == t { TabTap.send(t) } else { withAnimation(Motion.spring) { tab = t } }
        } label: {
            icon()
                .foregroundStyle(on ? Theme.surface : Theme.ink)
                .frame(maxWidth: .infinity)
                .frame(height: Space.s5)
                .background {
                    if on {
                        RoundedRectangle(cornerRadius: Radius.base, style: .continuous)
                            .fill(accent)
                            .matchedGeometryEffect(id: "pill", in: ns)
                    }
                }
                // The tap area is the whole quarter of the bar, top to bottom (56 pt), not just the icon.
                .padding(.vertical, Space.s1)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

private struct SheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct NewEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("selectedVehicle") private var selectedID = ""
    var initialRoute: NewRoute? = nil
    @State private var route: NewRoute? = nil
    /// Height of the title and cards (measured), so the sheet is only as tall as it needs to be.
    @State private var contentHeight: CGFloat = 440

    private var vehicle: Vehicle? { selectedVehicle(vehicles, id: selectedID) }

    /// Room under the cards: breathing space plus the home indicator strip at the bottom of the sheet.
    private var bottomAllowance: CGFloat { Space.s4 + 34 }

    /// Only as tall as the cards need; a form opened inside the sheet needs the full height.
    private var detents: Set<PresentationDetent> {
        route == nil ? [.height(contentHeight + bottomAllowance)] : [.large]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s4) {
                    HStack {
                        Text("Nuova registrazione").font(AppFont.serif(28)).foregroundStyle(Theme.ink)
                        Spacer()
                        Button { dismiss() } label: { IconSquare(systemName: "xmark") }
                            .buttonStyle(PressStyle())
                    }
                    if let v = vehicle {
                        if vehicles.count > 1 {
                            Menu {
                                ForEach(vehicles) { x in
                                    Button(x.displayName) { selectedID = x.uid.uuidString }
                                }
                            } label: {
                                HStack(spacing: Space.s1) {
                                    Text(verbatim: v.displayName).font(AppFont.sans(15, .semibold))
                                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
                                }
                                .foregroundStyle(Theme.ink)
                            }
                        }
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: Space.s2), GridItem(.flexible())], spacing: Space.s2) {
                            tile(.fuel, "fuelpump", "Rifornimento", last: v.fuelEntries.map { $0.date }.max())
                            tile(.maintenance, "wrench.and.screwdriver", "Manutenzione", last: v.maintenance.map { $0.date }.max())
                            tile(.expense, "receipt", "Spesa", last: v.expenses.map { $0.date }.max())
                            tile(.odometer, "gauge", "Aggiorna contachilometri", last: v.readings.map { $0.date }.max())
                        }
                        RoutineQuickRow(vehicle: v)
                    } else {
                        Text("Aggiungi prima un veicolo dal profilo.")
                            .font(AppFont.serif(22)).foregroundStyle(Theme.ink)
                            .padding(.top, Space.s3)
                    }
                }
                .padding(.horizontal, Space.s2)
                .padding(.top, Space.s4)
                .background(
                    GeometryReader { g in
                        Color.clear.preference(key: SheetHeightKey.self, value: g.size.height)
                    }
                )
            }
            .screenBackground()
            .toastHost(bottom: Space.s4)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(item: $route) { r in
                if let v = vehicle {
                    destination(r, v)
                }
            }
        }
        .onPreferenceChange(SheetHeightKey.self) { h in
            if h > 0 { contentHeight = h }
        }
        .onAppear {
            if let r = initialRoute, route == nil {
                DispatchQueue.main.async { route = r }
            }
        }
        .presentationDetents(detents)
    }

    @ViewBuilder
    private func destination(_ r: NewRoute, _ v: Vehicle) -> some View {
        switch r {
        case .fuel: FuelFormView(vehicle: v, onSaved: { dismiss() })
        case .maintenance: MaintenanceEntryView(vehicle: v, onSaved: { dismiss() })
        case .expense: ExpenseFormView(vehicle: v, onSaved: { dismiss() })
        case .odometer: OdometerFormView(vehicle: v, onSaved: { dismiss() })
        }
    }

    private func tile(_ r: NewRoute, _ symbol: String, _ title: String, last: Date?) -> some View {
        Button { route = r } label: {
            VStack(alignment: .leading, spacing: Space.s2) {
                TileIcon(symbol: symbol)
                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey(title)).font(AppFont.serif(17)).foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading)
                    if let d = last {
                        Text("Ultimo: \(d.dayMonth(locale))").eyebrow()
                    } else {
                        Text("Ancora niente").eyebrow()
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
            .card()
        }
        .buttonStyle(PressStyle())
    }
}

struct TileIcon: View {
    @Environment(\.appAccent) private var accent
    let symbol: String
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 20, weight: .medium))
            .foregroundStyle(accent)
            .frame(width: Space.s6, height: Space.s6)
            .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: Radius.base, style: .continuous))
    }
}
