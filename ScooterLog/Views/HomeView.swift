import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.locale) private var locale
    @Environment(\.appAccent) private var accent
    @AppStorage("userName") private var userName = ""
    @AppStorage("language") private var language = "it"
    @AppStorage("selectedVehicle") private var selectedID = ""
    @AppStorage("hideChecklist") private var hideChecklist = false
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    var onAdd: () -> Void
    /// "Statistiche ›" next to the month's spending: switches to that tab.
    var onStats: () -> Void

    @State private var showVehicleForm = false
    @State private var showImport = false
    @State private var deadlineSheet: DeadlineRoute? = nil
    /// Vehicle page opened from the status line.
    @State private var statusRoute: StatusRoute? = nil
    /// Bumped on every data change: "Va bene" (oil) is kept in UserDefaults, which SwiftUI does not watch.
    @State private var refresh = 0
    /// Month bar being held (index into the six bars); nil means the current month.
    @State private var heldMonth: Int? = nil
    /// Month picked with a tap (build 31): the total, the breakdown and the list below show it. nil = current month.
    /// Back to the current month when tapping it again or when the app goes to the background.
    @State private var pinnedMonth: Int? = nil
    @Environment(\.scenePhase) private var scenePhase
    /// Last month that was held. The legend keeps showing it while it slides away.
    @State private var legendMonth: Int = 0
    /// Width of the bars row, to know how many lines the legend needs.
    @State private var barsWidth: CGFloat = 0
    /// How far the cards below the bars are pushed down while a month is held (they slide with an offset,
    /// which animates smoothly; the page itself does not change height).
    @State private var slideAmount: CGFloat = 0

    private var vehicle: Vehicle? { selectedVehicle(vehicles, id: selectedID) }
    private var hasEntries: Bool { vehicles.contains(where: { $0.entryCount > 0 }) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale))).eyebrow()
                        .cascadeIn(0)
                    greeting
                        .font(AppFont.serif(32))
                        .foregroundStyle(Theme.ink)
                        .padding(.top, Space.s1)
                        .cascadeIn(0)

                    if vehicles.isEmpty {
                        firstLaunch
                    } else {
                        statusLine.cascadeIn(1)
                        if !hasEntries && !hideChecklist { checklist.cascadeIn(1) }
                        spendSection.cascadeIn(2)
                        if let v = vehicle {
                            vehicleCard(v)
                                .offset(y: slideAmount)
                                .animation(Motion.spring, value: slideAmount)
                                .cascadeIn(3)
                        }
                        recentSection
                            .offset(y: slideAmount)
                            .animation(Motion.spring, value: slideAmount)
                            .cascadeIn(4)
                        // The cards slide with an offset; keep room so the last row can still be reached.
                        Color.clear.frame(height: pinnedMonth == nil ? 0 : slideAmount)
                    }
                }
                .background(TabTapHelper(tab: .home))
                .padding(.horizontal, Space.s2)
                .padding(.top, Space.s2)
                .padding(.bottom, Space.s2)
            }
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: Space.s8 + Space.s2) }
            .screenBackground(glow: true)
            .toolbar(.hidden, for: .navigationBar)
            .onChange(of: scenePhase) { _, p in
                if p == .background { pinnedMonth = nil; slideAmount = 0 }
            }
            .sheet(isPresented: $showVehicleForm) {
                VehicleFormView()
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(Radius.base)
                    .presentationBackground(Theme.bg)
            }
            .sheet(item: $deadlineSheet) { r in
                DeadlineSheet(vehicle: r.vehicle, kind: r.kind)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(Radius.base)
                    .presentationBackground(Theme.bg)
            }
            .backupImporter(isPresented: $showImport)
            .navigationDestination(item: $statusRoute) { r in
                VehicleDetailView(vehicle: r.vehicle, revealUpcoming: r.reveal)
            }
            .onReceive(NotificationCenter.default.publisher(for: .dataChanged)) { _ in refresh += 1 }
        }
    }

    // MARK: pieces

    @ViewBuilder
    private var greeting: some View {
        if userName.isEmpty { Text("Ciao") } else { Text("Ciao, \(userName)") }
    }

    private var firstLaunch: some View {
        VStack(spacing: Space.s3) {
            VStack(spacing: Space.s3) {
                ScooterIcon(width: 160).foregroundStyle(accent)
                Text("Aggiungi il tuo primo veicolo")
                    .font(AppFont.serif(22)).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                Text("Registra rifornimenti, manutenzioni e scadenze. Niente account e niente targa: i dati restano su questo telefono.")
                    .font(AppFont.sans(15)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                PrimaryButton(title: "Aggiungi veicolo") { showVehicleForm = true }
            }
            .padding(.vertical, Space.s2)
            .card(padding: Space.s3)

            Button { showImport = true } label: {
                HStack(spacing: Space.s1) {
                    Image(systemName: "square.and.arrow.down")
                    Text("Ho già un backup: importa")
                }
                .font(AppFont.sans(15, .semibold))
                .foregroundStyle(accent)
            }
            .buttonStyle(PressStyle())
            .frame(maxWidth: .infinity)
        }
        .padding(.top, Space.s4)
    }

    /// What the status line talks about: deadlines and services overdue or within 30 days, and the routine items
    /// (tyres, oil) that are due. Tapping it opens the vehicle page; with something due, at "In arrivo".
    private var statusLine: some View {
        let _ = refresh
        let all = Upcoming.items(for: vehicles, lang: language)
        let late = all.filter { $0.routineKey == nil && $0.isOverdue }
        let soon = all.filter { $0.routineKey == nil && $0.isComingUp }
        let routine = Upcoming.dueSoon(all).filter { $0.routineKey != nil }
        let first = late.first ?? soon.first ?? routine.first
        return Button {
            let target = first.flatMap { it in vehicles.first { $0.uid.uuidString == it.vehicleUID } } ?? vehicle
            if let v = target { statusRoute = StatusRoute(vehicle: v, reveal: first != nil) }
        } label: {
            HStack(spacing: Space.s1) {
                Image(systemName: !late.isEmpty ? "exclamationmark.circle.fill" : (first == nil ? "checkmark.circle" : "exclamationmark.circle"))
                statusText(late: late.count, soon: soon.count, routine: Set(routine.compactMap { $0.routineKey }))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: Space.s1)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
            }
            .font(AppFont.sans(15, .semibold))
            .foregroundStyle(!late.isEmpty ? Theme.ink : accent)
            .padding(.vertical, Space.s1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowPressStyle())
        .overlay(alignment: .top) { Hairline() }
        .overlay(alignment: .bottom) { Hairline() }
        .padding(.top, Space.s2)
    }

    /// "In regola", or what is overdue and what is coming up (with the right singular for one), then the routine
    /// items: by full name on their own, by short name after a deadline so everything stays on one line.
    private func statusText(late: Int, soon: Int, routine: Set<String>) -> Text {
        let both = routine.count > 1
        let tyres = routine.contains(Routine.tyres)
        if late == 0 && soon == 0 {
            if routine.isEmpty { return Text("Il tuo garage è in regola") }
            if both { return Text("Pneumatici e olio") }
            return tyres ? Text("Gonfiaggio pneumatici") : Text("Rabbocco olio")
        }
        let dot = Text(verbatim: " · ")
        var out: Text
        if late > 0 {
            out = late == 1 ? Text("1 scaduta") : Text("\(late) scadute")
            if soon > 0 { out = out + dot + (soon == 1 ? Text("1 in arrivo") : Text("\(soon) in arrivo")) }
        } else {
            out = soon == 1 ? Text("1 scadenza in arrivo") : Text("\(soon) scadenze in arrivo")
        }
        if routine.isEmpty { return out }
        return out + dot + (both ? Text("Pneumatici e olio") : (tyres ? Text("Pneumatici") : Text("Olio")))
    }

    private var checklist: some View {
        let hasVehicle = !vehicles.isEmpty
        let hasDeadlines = vehicles.contains(where: { !$0.deadlines.isEmpty })
        let done = 1 + (hasEntries ? 1 : 0) + (hasDeadlines ? 1 : 0)
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                SectionTitle(title: "Per iniziare")
                Spacer()
                Text("\(done) di 3").eyebrow()
            }
            .padding(.bottom, Space.s2)
            checkRow("Aggiungi il veicolo", done: hasVehicle, hint: nil, action: {})
            checkRow("Registra il primo rifornimento", done: hasEntries, hint: "Serve per vedere i consumi", action: onAdd)
            checkRow("Imposta le scadenze", done: hasDeadlines, hint: "RCA, Bollo e Revisione") {
                if let v = vehicle { deadlineSheet = DeadlineRoute(vehicle: v, kind: .rca) }
            }
            Button { hideChecklist = true } label: {
                Text("Nascondi").font(AppFont.sans(13, .semibold)).foregroundStyle(Theme.muted)
            }
            .padding(.top, Space.s1)
        }
        .card()
        .padding(.top, Space.s3)
    }

    private func checkRow(_ title: String, done: Bool, hint: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Space.s2) {
                ZStack {
                    Circle().fill(done ? accent : Color.clear)
                    Circle().stroke(done ? accent : Theme.muted, lineWidth: 1.5)
                    if done { Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.surface) }
                }
                .frame(width: Space.s3, height: Space.s3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(LocalizedStringKey(title))
                        .font(AppFont.serif(17))
                        .foregroundStyle(done ? Theme.muted : Theme.ink)
                        .strikethrough(done)
                    if let h = hint, !done { Text(LocalizedStringKey(h)).font(AppFont.sans(13)).foregroundStyle(Theme.muted) }
                }
                Spacer()
                if !done { Image(systemName: "chevron.right").foregroundStyle(Theme.muted) }
            }
            .padding(.vertical, Space.s2)
            .contentShape(Rectangle())
            .overlay(alignment: .top) { Hairline() }
        }
        .buttonStyle(.plain)
    }

    private var spendSection: some View {
        let summary = StatsEngine.summary(vehicles: vehicles, range: .m6, spread: false)
        let lastIndex = max(summary.months.count - 1, 0)
        let sel = min(heldMonth ?? pinnedMonth ?? lastIndex, lastIndex)
        let shown: MonthBucket? = summary.months.indices.contains(sel) ? summary.months[sel] : nil
        let thisMonth = shown?.total ?? 0
        let shownDate = shown?.id ?? Date()
        let chartHeight: CGFloat = 88
        let unit = SpendScale.unit(summary.months, cap: chartHeight)
        // Legend of the held month, and how far the cards below slide down to make room for it.
        let legendIndex = min(legendMonth, lastIndex)
        let legendBucket: MonthBucket? = summary.months.indices.contains(legendIndex) ? summary.months[legendIndex] : nil
        let legendWidth = barsWidth > 0 ? barsWidth : 361
        let legendItems = legendBucket.map {
            MonthLegend.items(for: $0, language: language, locale: locale, width: legendWidth)
        } ?? []
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Spesa di \(shownDate.formatted(.dateTime.month(.wide).locale(locale)))").eyebrow()
                Spacer()
                Button(action: onStats) {
                    HStack(spacing: 2) { Text("Statistiche"); Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)) }
                        .font(AppFont.sans(13, .semibold)).foregroundStyle(accent)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
            }
            .padding(.top, Space.s3)
            HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                Text(thisMonth.decimal(2, locale))
                    .font(AppFont.serif(56))
                    .foregroundStyle(thisMonth > 0 ? Theme.ink : Theme.muted)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(verbatim: "€").font(AppFont.serif(32)).foregroundStyle(Theme.muted)
            }
            .padding(.top, Space.s1)
            .animation(Motion.spring, value: thisMonth)
            if thisMonth == 0 && !hasEntries {
                Text("Qui comparirà quello che spendi ogni mese.").eyebrow().padding(.top, Space.s1)
            }
            HStack(alignment: .bottom, spacing: Space.s1) {
                ForEach(Array(summary.months.enumerated()), id: \.offset) { i, m in
                    let current = i == sel
                    VStack(spacing: Space.s1) {
                        SpendColumn(
                            bucket: m, unit: unit, cap: chartHeight,
                            everyday: current ? Theme.ink : Theme.line,
                            yearly: (i == (heldMonth ?? pinnedMonth)) ? accent : accent.opacity(0.55))
                        Text(verbatim: m.id.formatted(.dateTime.month(.narrow).locale(locale)))
                            .font(AppFont.sans(11, .semibold))
                            .foregroundStyle(current ? Theme.ink : Theme.muted)
                            .frame(height: 14)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: chartHeight + Space.s1 + 14, alignment: .bottom)
            .background(
                GeometryReader { g in
                    Color.clear
                        .onAppear { barsWidth = g.size.width }
                        .onChange(of: g.size.width) { _, w in barsWidth = w }
                }
            )
            .background(
                ColumnScrub(
                    count: summary.months.count,
                    onSelect: { i in
                        Haptics.tick()
                        legendMonth = i
                        let depth = legendDepth(summary.months[i], width: legendWidth)
                        withAnimation(Motion.spring) {
                            heldMonth = i
                            slideAmount = depth
                        }
                    },
                    onEnd: {
                        // Back to the picked month (or the current one), with its breakdown if it is an older month.
                        if let p = pinnedMonth, summary.months.indices.contains(p) { legendMonth = p }
                        let depth = pinnedMonth.flatMap { summary.months.indices.contains($0) ? legendDepth(summary.months[$0], width: legendWidth) : nil } ?? 0
                        withAnimation(Motion.bounce) {
                            heldMonth = nil
                            slideAmount = depth
                        }
                    },
                    onTap: { i in
                        // Tap a month to keep it; tap the current month (or the picked one again) to go back.
                        pinnedMonth = (i == lastIndex || i == pinnedMonth) ? nil : i
                    }
                )
            )
            .blocksSwipeBack()
            .padding(.top, Space.s1)
            .animation(Motion.spring, value: sel)
            .animation(Motion.spring, value: thisMonth)
            // Breakdown of the held month. It takes no room of its own: it sits behind the vehicle card,
            // which slides down (see `slideAmount`) and uncovers it.
            Color.clear
                .frame(height: 0)
                .overlay(alignment: .topLeading) {
                    MonthLegendView(items: legendItems)
                        .padding(.top, Space.s2)
                        .opacity(heldMonth == nil && pinnedMonth == nil ? 0 : 1)
                        .animation(Motion.fade, value: heldMonth == nil && pinnedMonth == nil)
                }
                .accessibilityHidden(heldMonth == nil && pinnedMonth == nil)
        }
    }

    /// How far the cards below slide down to uncover a month's breakdown.
    private func legendDepth(_ bucket: MonthBucket, width: CGFloat) -> CGFloat {
        let items = MonthLegend.items(for: bucket, language: language, locale: locale, width: width)
        let rows = MonthLegend.rows(of: items, width: width, locale: locale)
        return rows == 0 ? 0 : Space.s2 + MonthLegend.height(rows: rows)
    }

    private func vehicleCard(_ v: Vehicle) -> some View {
        NavigationLink {
            VehicleDetailView(vehicle: v)
        } label: {
            VStack(alignment: .leading, spacing: Space.s3) {
                HStack(spacing: Space.s2) {
                    VehicleBadge()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "\(v.make) \(v.model)").font(AppFont.sans(13)).foregroundStyle(Theme.muted)
                        Text(verbatim: v.displayName).font(AppFont.serif(22)).foregroundStyle(Theme.ink)
                    }
                    Spacer()
                }
                HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                    Text(v.currentOdometer.grouped(locale)).font(AppFont.serif(40)).foregroundStyle(Theme.ink).monospacedDigit()
                    Text(verbatim: "km").font(AppFont.sans(15)).foregroundStyle(Theme.muted)
                }
            }
            .card()
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .padding(.top, Space.s3)
    }

    /// The first day of the picked month, if a month is picked (same six months as the bars).
    private var pickedMonthStart: Date? {
        guard let p = pinnedMonth else { return nil }
        let months = StatsEngine.summary(vehicles: vehicles, range: .m6, spread: false).months
        return months.indices.contains(p) ? months[p].id : nil
    }

    private var recentSection: some View {
        let start = pickedMonthStart
        let recent: [HistoryEntry] = {
            guard let s = start else { return HistoryEntry.recent(vehicles, limit: 5) }
            let end = Calendar.current.date(byAdding: .month, value: 1, to: s) ?? s
            // Every entry of the picked month, newest first.
            return vehicles.flatMap { HistoryEntry.all($0) }.filter { $0.date >= s && $0.date < end }.sorted { $0.date > $1.date }
        }()
        let monthName = start?.formatted(.dateTime.month(.wide).locale(locale)) ?? ""
        return VStack(alignment: .leading, spacing: 0) {
            if let _ = start, recent.isEmpty {
                Text("Attività di \(monthName)").eyebrow().padding(.top, Space.s3).padding(.bottom, Space.s1)
                Text("Niente registrato in \(monthName).").font(AppFont.sans(15)).foregroundStyle(Theme.muted)
                    .padding(.vertical, Space.s2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .overlay(alignment: .top) { Hairline() }
            }
            if !recent.isEmpty {
                NavigationLink { ActivityView() } label: {
                    HStack {
                        if start != nil {
                            Text("Attività di \(monthName)").eyebrow()
                        } else {
                            Text("Attività recente").eyebrow()
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(accent)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, Space.s3)
                ForEach(Array(recent.enumerated()), id: \.element.id) { i, e in
                    HistoryRow(entry: e, showVehicle: vehicles.count > 1, previousID: i > 0 ? recent[i - 1].id : nil).rowTransition()
                }
            }
        }
        .animation(Motion.bounce, value: recent.map { $0.id })
    }
}

struct DeadlineRoute: Identifiable {
    let id = UUID()
    let vehicle: Vehicle
    let kind: DeadlineKind
}

/// Where the status line leads. A new id every time, so the same vehicle can be opened again.
struct StatusRoute: Identifiable, Hashable {
    let id = UUID()
    let vehicle: Vehicle
    /// Something is due: glide down to "In arrivo".
    let reveal: Bool
}

/// Accent square with the custom scooter, used on vehicle cards.
struct VehicleBadge: View {
    @Environment(\.appAccent) private var accent
    var body: some View {
        ScooterIcon(width: Space.s4)
            .foregroundStyle(Theme.surface)
            .frame(width: Space.s6, height: Space.s6)
            .background(accent, in: RoundedRectangle(cornerRadius: Radius.base, style: .continuous))
    }
}
