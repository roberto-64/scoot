import SwiftUI
import SwiftData

/// Money spent on one thing other than petrol: maintenance, insurance, bollo, parking...
struct YearCost: Identifiable {
    /// Italian name, also the localisation key.
    let title: String
    let symbol: String
    var amount: Double
    var id: String { title }
}

/// The cheapest petrol of the year.
struct YearPrice {
    let price: Double
    let date: Date
    let liters: Double
}

/// What the summary says about one calendar year, for the vehicles in scope.
struct YearSummary {
    var year: Int
    var km: Double = 0
    var spent: Double = 0
    /// From the first whole month of logging, like every average (see `LoggingStart`), so it is not `spent / km`.
    var perKm: Double? = nil
    var liters: Double = 0
    var fills: Int = 0
    var kmPerL: Double? = nil
    var best: Double? = nil
    var months: [MonthBucket] = []
    /// First day logged in this year, only when logging started this year (so the year is partial).
    var startedOn: Date? = nil
    /// Everything that is not petrol, biggest first. Together with `fuelCost` it adds up to `spent`.
    var others: [YearCost] = []
    var fuelCost: Double = 0
    var cheapest: YearPrice? = nil
    /// Week (Monday to Sunday, cut at the edges of the year) and month with the most km, from the first whole week
    /// and month of logging, so a long gap between two old readings never makes a record.
    var recordWeek: RecapWeek? = nil
    var recordMonth: KmBucket? = nil

    var othersTotal: Double { others.reduce(0) { $0 + $1.amount } }

    /// Month with the highest everyday spending. Insurance, road tax and inspection do not count:
    /// they are paid in the same month every year and would always win.
    var priciestIndex: Int? {
        guard let top = months.map({ $0.variable }).max(), top > 0 else { return nil }
        return months.firstIndex(where: { $0.variable == top })
    }

    /// Years with a fill-up, a job or an expense, newest first. An odometer reading alone does not make a year.
    static func years(_ vehicles: [Vehicle]) -> [Int] {
        let cal = Calendar.current
        return Set(StatsEngine.items(vehicles).map { cal.component(.year, from: $0.date) }).sorted(by: >)
    }

    /// `spread`: the switch in Statistiche, for the cost per km only.
    static func make(vehicles: [Vehicle], year: Int, margin: Double, spread: Bool = false, now: Date = Date()) -> YearSummary {
        let cal = Calendar.current
        var y = YearSummary(year: year)
        let range = StatRange.year(year)
        let s = StatsEngine.summary(vehicles: vehicles, range: range, spread: false, spreadRates: spread, now: now)
        y.spent = s.total
        y.perKm = s.perKm
        y.months = s.months
        y.km = KmStats.year(vehicles: vehicles, year: year).km
        let f = FuelStats.summary(vehicles: vehicles, range: range, marginLiters: margin, now: now)
        y.kmPerL = f.kmPerL
        y.best = f.best
        for v in vehicles {
            for e in v.fuelEntries where cal.component(.year, from: e.date) == year {
                y.liters += e.liters
                y.fills += 1
            }
        }
        addCosts(&y, vehicles: vehicles, range: range, now: now)
        addRecords(&y, vehicles: vehicles)
        var dates: [Date] = []
        for v in vehicles {
            dates += v.fuelEntries.map { $0.date }
            dates += v.maintenance.map { $0.date }
            dates += v.expenses.map { $0.date }
            dates += v.readings.map { $0.date }
        }
        if let first = dates.min(),
           let jan1 = cal.date(from: DateComponents(year: year, month: 1, day: 1)),
           first >= jan1, cal.component(.year, from: first) == year {
            y.startedOn = first
        }
        return y
    }

    private static func addCosts(_ y: inout YearSummary, vehicles: [Vehicle], range: StatRange, now: Date) {
        var sums: [String: YearCost] = [:]
        func add(_ title: String, _ symbol: String, _ amount: Double) {
            guard amount > 0 else { return }
            sums[title, default: YearCost(title: title, symbol: symbol, amount: 0)].amount += amount
        }
        for v in vehicles {
            for f in v.fuelEntries where range.contains(f.date, now: now) {
                y.fuelCost += f.total
                if f.pricePerLiter > 0, f.pricePerLiter < (y.cheapest?.price ?? .infinity) {
                    y.cheapest = YearPrice(price: f.pricePerLiter, date: f.date, liters: f.liters)
                }
            }
            for m in v.maintenance where range.contains(m.date, now: now) {
                add("Manutenzione", "wrench.and.screwdriver", m.total)
            }
            for e in v.expenses where range.contains(e.date, now: now) {
                add(e.category.title, e.category.symbol, e.amount)
            }
        }
        y.others = sums.values.sorted { $0.amount != $1.amount ? $0.amount > $1.amount : $0.title < $1.title }
    }

    private static func addRecords(_ y: inout YearSummary, vehicles: [Vehicle]) {
        let cal = Calendar.current
        guard let first = cal.date(from: DateComponents(year: y.year, month: 1, day: 1)),
              let last = cal.date(from: DateComponents(year: y.year, month: 12, day: 31)) else { return }
        var weeks: [Date: Double] = [:]
        var months: [Date: Double] = [:]
        guard let startDay = LoggingStart.rates(vehicles), let startMonth = LoggingStart.month(vehicles) else { return }
        for (d, km) in KmStats.perDay(vehicles) where cal.component(.year, from: d) == y.year {
            let week = KmStats.weekStart(d), month = d.startOfMonth
            if week >= startDay { weeks[week, default: 0] += km }
            if month >= startMonth { months[month, default: 0] += km }
        }
        // On a tie the earlier one wins, so the answer never changes from one opening to the next.
        if let w = weeks.min(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }), w.value >= 1 {
            y.recordWeek = RecapWeek(id: max(w.key, first), end: min(w.key.addingDays(6), last), km: w.value)
        }
        if let m = months.min(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }), m.value >= 1 {
            y.recordMonth = KmBucket(id: m.key, end: m.key.endOfMonth, km: m.value)
        }
    }
}

/// Straight-line distances from Rome, to give the year's km a size ("Più della distanza tra Roma e Copenaghen").
enum YearDistance {
    private static let cities: [(km: Double, name: String)] = [
        (231, "Firenze"), (477, "Milano"), (764, "Vienna"), (1105, "Parigi"), (1364, "Madrid"), (1434, "Londra"),
        (1532, "Copenaghen"), (1863, "Lisbona"), (2006, "Oslo"), (2132, "il Cairo"), (3302, "Reykjavik"),
        (4321, "Dubai"), (5916, "Delhi"), (6890, "New York"), (8125, "Pechino"), (8453, "Città del Capo"),
        (9198, "Rio de Janeiro"), (9852, "Tokyo"), (11152, "Buenos Aires"), (16321, "Sydney"), (18394, "Auckland")
    ]

    /// The farthest city the km would reach (Italian name, also the localisation key). Nil under 231 km.
    static func city(for km: Double) -> String? {
        cities.last(where: { $0.km < km })?.name
    }
}

/// "2026 · dal 2 novembre" (the second part only when logging started that year).
struct YearSubtitle: View {
    @Environment(\.locale) private var locale
    let summary: YearSummary

    var body: some View {
        let year = String(summary.year)
        if let d = summary.startedOn {
            Text("\(year) · dal \(d.formatted(.dateTime.day().month(.wide).locale(locale)))")
        } else {
            Text(verbatim: year)
        }
    }
}

/// Card at the bottom of Statistiche that opens the yearly summary. The chip picks which year (build 32; it came
/// from Profile's "La tua attività").
struct YearCard: View {
    @Environment(\.appAccent) private var accent
    @Environment(\.locale) private var locale
    @AppStorage("tankMargin") private var margin = 0.5
    let vehicles: [Vehicle]
    /// Year chosen in the chip; nil = the newest year with entries (so on 1 January it still shows the year just ended).
    @State private var picked: Int? = nil
    @State private var pressed = false

    var body: some View {
        let years = YearSummary.years(vehicles)
        if let newest = years.first {
            let year = picked.flatMap { years.contains($0) ? $0 : nil } ?? newest
            card(year, years)
        }
    }

    private func card(_ year: Int, _ years: [Int]) -> some View {
        let y = YearSummary.make(vehicles: vehicles, year: year, margin: margin)
        return NavigationLink {
            YearView(vehicles: vehicles, year: year)
        } label: {
            HStack(spacing: Space.s2) {
                VStack(alignment: .leading, spacing: Space.s1) {
                    YearTitle(vehicles: vehicles, size: 22)
                    HStack(spacing: Space.s1) {
                        // Room for the chip, which lies on top of the card so that it takes its own taps.
                        chipLabel(year).hidden()
                        if let d = y.startedOn {
                            (Text("dal") + Text(verbatim: " " + d.formatted(.dateTime.day().month(.wide).locale(locale)))).eyebrow()
                        }
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(accent)
            }
            .card()
            .contentShape(Rectangle())
        }
        .buttonStyle(PressReporter(pressed: $pressed))
        .overlay(alignment: .bottomLeading) {
            Menu {
                ForEach(years, id: \.self) { n in
                    Button {
                        picked = n
                        Haptics.tick()
                    } label: {
                        if n == year { Label(String(n), systemImage: "checkmark") } else { Text(verbatim: String(n)) }
                    }
                }
            } label: {
                chipLabel(year).contentShape(Rectangle())
            }
            .padding(Space.s2)
        }
        // Same squash as `PressStyle`, but for the card and its chip together.
        .scaleEffect(pressed ? 0.94 : 1)
        .opacity(pressed ? 0.88 : 1)
        .animation(Motion.press, value: pressed)
    }

    private func chipLabel(_ year: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.base, style: .continuous)
        return HStack(spacing: Space.s1) {
            Text(verbatim: String(year)).font(AppFont.sans(13, .semibold)).monospacedDigit()
            Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, Space.s2)
        .frame(height: Space.s4)
        .background(Theme.surface, in: shape)
        .overlay(shape.stroke(Theme.line, lineWidth: 1))
        .cardShadow()
    }
}

/// Reports the press instead of drawing it.
private struct PressReporter: ButtonStyle {
    @Binding var pressed: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onChange(of: configuration.isPressed) { _, p in pressed = p }
    }
}

/// "Il tuo anno con Filippo" (the vehicle's name when a single vehicle is in scope).
struct YearTitle: View {
    let vehicles: [Vehicle]
    let size: CGFloat

    var body: some View {
        Group {
            if vehicles.count == 1, let v = vehicles.first {
                Text("Il tuo anno con \(v.displayName)")
            } else {
                Text("Il tuo anno")
            }
        }
        .font(AppFont.serif(size)).foregroundStyle(Theme.ink)
        .multilineTextAlignment(.leading)
    }
}

/// The page opened from the card in Statistiche. Same content as the pop-up, without the entrance.
struct YearView: View {
    @AppStorage("tankMargin") private var margin = 0.5
    @AppStorage("spreadAnnual") private var spread = false
    let vehicles: [Vehicle]
    let year: Int

    var body: some View {
        let y = YearSummary.make(vehicles: vehicles, year: year, margin: margin, spread: spread)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                BackHeader(title: "Il tuo anno")
                YearSubtitle(summary: y).eyebrow().padding(.top, Space.s3)
                YearBody(summary: y, vehicles: vehicles).padding(.top, Space.s1)
            }
            .padding(.horizontal, Space.s2)
            .padding(.top, Space.s2)
            .padding(.bottom, Space.s4)
        }
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: Space.s8 + Space.s2) }
        .screenBackground(glow: true)
        .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - Content shared by the page, the pop-up and the image

struct YearBody: View {
    @Environment(\.locale) private var locale
    @Environment(\.appAccent) private var accent
    @AppStorage("language") private var language = "it"
    let summary: YearSummary
    let vehicles: [Vehicle]
    var stage = YearStage()
    /// Pop-up only: more confetti when the km are tapped.
    var onTapKm: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
            numbers
            if !summary.others.isEmpty { othersSection.padding(.top, Space.s4) }
            if hasMoments { momentsSection.padding(.top, Space.s4) }
            monthsSection.padding(.top, Space.s4)
        }
    }

    // MARK: Km

    @ViewBuilder
    private var head: some View {
        if stage.animated {
            TimelineView(.animation(minimumInterval: nil, paused: stage.arrived || stage.rideStart == nil)) { t in
                let elapsed = stage.rideStart.map { max(0, t.date.timeIntervalSince($0)) } ?? 0
                kmBlock(progress: stage.arrived ? 1 : eased(elapsed / YearStage.rideTime), elapsed: elapsed)
            }
            .modifier(RiseIn(shown: stage.headIn, from: 30))
        } else {
            kmBlock(progress: 1, elapsed: 0)
        }
        Group {
            if vehicles.count == 1, let v = vehicles.first {
                Text("percorsi con \(v.displayName)")
            } else {
                Text("percorsi")
            }
        }
        .eyebrow().padding(.top, Space.s1)
        .modifier(RiseIn(shown: stage.headIn, delay: 0.06, from: 30))
        if let city = YearDistance.city(for: summary.km) {
            Text("Più della distanza tra Roma e \(Loc.tr(city, language)).")
                .font(AppFont.sans(15)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Space.s1)
                .modifier(RiseIn(shown: stage.arrived, delay: 0.12, from: 34, scale: 0.92))
        }
    }

    /// Slow start, slow arrival.
    private func eased(_ x: Double) -> Double {
        let p = min(1, max(0, x))
        return p < 0.5 ? 4 * p * p * p : 1 - pow(-2 * p + 2, 3) / 2
    }

    private func kmBlock(progress: Double, elapsed: Double) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                Text(verbatim: Int((summary.km * progress).rounded()).grouped(locale))
                    .font(AppFont.serif(56)).foregroundStyle(Theme.ink).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(verbatim: "km").font(AppFont.sans(17)).foregroundStyle(Theme.muted)
            }
            .contentShape(Rectangle())
            .scaleEffect(stage.pop ? 1.09 : 1, anchor: UnitPoint(x: 0, y: 0.6))
            .onTapGesture { onTapKm?() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: Int(summary.km.rounded()).grouped(locale) + " km"))
            if stage.road { RideRoad(progress: progress, elapsed: elapsed) }
        }
    }

    // MARK: Numbers

    private var numbers: some View {
        let y = summary
        return StatGrid(cells: [
            StatCellData(title: "Speso", value: y.spent.money(locale)),
            StatCellData(title: "Al km", value: y.perKm.map { $0.money(locale) } ?? "—", available: y.perKm != nil),
            StatCellData(title: "Litri", value: y.liters > 0 ? "\(y.liters.decimal(1, locale)) L" : "—", available: y.liters > 0),
            StatCellData(title: "Rifornimenti", value: "\(y.fills)"),
            StatCellData(title: "Consumo medio", value: y.kmPerL.map { "\($0.decimal(1, locale)) km/L" } ?? "—", available: y.kmPerL != nil),
            StatCellData(title: "Miglior tratto", value: y.best.map { "\($0.decimal(1, locale)) km/L" } ?? "—", available: y.best != nil)
        ], shown: stage.arrived)
        .padding(.top, Space.s3)
    }

    // MARK: Everything that is not petrol

    private var othersSection: some View {
        let top = max(summary.others.first?.amount ?? 0, 0.01)
        return VStack(alignment: .leading, spacing: 0) {
            reveal { on in
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(title: "Oltre alla benzina")
                    Spacer()
                    Text(summary.othersTotal.money(locale)).font(AppFont.serif(22)).foregroundStyle(Theme.ink).monospacedDigit()
                }
                .padding(.bottom, Space.s1)
                .modifier(RiseIn(shown: on, from: 40, scale: 0.96))
            }
            ForEach(summary.others) { c in
                reveal { on in costRow(c, share: c.amount / top, on: on) }
            }
            reveal { on in
                Text("Benzina: \(summary.fuelCost.money(locale)) · In tutto: \(summary.spent.money(locale))")
                    .eyebrow()
                    .modifier(RiseIn(shown: on, from: 40, scale: 0.96))
            }
            .padding(.top, Space.s1)
        }
    }

    private func costRow(_ c: YearCost, share: Double, on: Bool) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            HStack(spacing: Space.s1) {
                Image(systemName: c.symbol).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.muted)
                    .frame(width: Space.s3)
                Text(LocalizedStringKey(c.title)).font(AppFont.serif(17)).foregroundStyle(Theme.ink)
                Spacer()
                Text(c.amount.money(locale)).font(AppFont.serif(17)).foregroundStyle(Theme.ink).monospacedDigit()
            }
            GeometryReader { g in
                Capsule().fill(accent)
                    .frame(width: max(6, g.size.width * CGFloat(share)))
                    .scaleEffect(x: on ? 1 : 0.001, y: 1, anchor: .leading)
                    .animation(growth(0.12), value: on)
            }
            .frame(height: 6)
            .padding(.leading, Space.s4)
        }
        .padding(.vertical, Space.s2)
        .overlay(alignment: .top) { Hairline() }
        .modifier(RiseIn(shown: on, from: 40, scale: 0.96))
        .accessibilityElement(children: .combine)
    }

    // MARK: Highlights

    private var hasMoments: Bool { summary.recordWeek != nil || summary.cheapest != nil || summary.recordMonth != nil }

    private var momentsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            reveal { on in
                SectionTitle(title: "I momenti dell’anno").padding(.bottom, Space.s1)
                    .modifier(RiseIn(shown: on, from: 40, scale: 0.96))
            }
            if let w = summary.recordWeek {
                moment("Settimana record", weekText(w), "\(Int(w.km.rounded()).grouped(locale)) km")
            }
            if let c = summary.cheapest {
                moment("Benzina più economica",
                       c.date.formatted(.dateTime.day().month(.wide).locale(locale)) + " · \(c.liters.decimal(2, locale)) L",
                       "\(c.price.decimal(3, locale)) €/L")
            }
            if let m = summary.recordMonth {
                moment("Mese con più km", m.id.formatted(.dateTime.month(.wide).locale(locale)), "\(Int(m.km.rounded()).grouped(locale)) km")
            }
        }
    }

    private func moment(_ title: LocalizedStringKey, _ detail: String, _ value: String) -> some View {
        reveal { on in
            HStack(alignment: .firstTextBaseline, spacing: Space.s2) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(AppFont.serif(17)).foregroundStyle(Theme.ink)
                    Text(verbatim: detail).font(AppFont.sans(13)).foregroundStyle(Theme.muted)
                }
                Spacer()
                Text(verbatim: value).font(AppFont.serif(22)).foregroundStyle(Theme.ink).monospacedDigit()
                    .lineLimit(1).fixedSize()
            }
            .padding(.vertical, Space.s2)
            .overlay(alignment: .top) { Hairline() }
            .modifier(RiseIn(shown: on, from: 40, scale: 0.96))
            .accessibilityElement(children: .combine)
        }
    }

    /// "9–15 novembre", or "28 nov – 4 dic" across two months.
    private func weekText(_ w: RecapWeek) -> String {
        if w.id.startOfMonth == w.end.startOfMonth {
            return "\(RecapText.weekLabel(w, locale)) \(RecapText.monthName(w.id, locale))"
        }
        return "\(w.id.dayMonth(locale)) – \(w.end.dayMonth(locale))"
    }

    // MARK: Months

    private var monthsSection: some View {
        let y = summary
        let cap: CGFloat = 72
        let unit = SpendScale.unit(y.months, cap: cap)
        let top = y.priciestIndex
        return VStack(alignment: .leading, spacing: 0) {
            reveal { on in
                SectionTitle(title: "Mese per mese")
                    .modifier(RiseIn(shown: on, from: 40, scale: 0.96))
            }
            reveal { on in
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(y.months.enumerated()), id: \.offset) { i, m in
                        let has = m.variable > 0 || m.annual > 0
                        SpendColumn(bucket: m, unit: unit, cap: cap,
                                    everyday: i == top ? Theme.ink : (has ? accent : Theme.line),
                                    yearly: accent.opacity(0.55))
                            .frame(maxWidth: .infinity)
                            .scaleEffect(x: 1, y: on ? 1 : 0.001, anchor: .bottom)
                            .animation(growth(Double(i) * 0.045), value: on)
                    }
                }
                .frame(height: cap, alignment: .bottom)
            }
            .padding(.top, Space.s2)
            reveal { on in monthLabels(top).modifier(RiseIn(shown: on, from: 20)) }
        }
    }

    private func monthLabels(_ top: Int?) -> some View {
        let y = summary
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                ForEach(Array(y.months.enumerated()), id: \.offset) { i, m in
                    Text(verbatim: m.id.formatted(.dateTime.month(.narrow).locale(locale)))
                        .font(AppFont.sans(11, .semibold))
                        .foregroundStyle(i == top ? Theme.ink : Theme.muted)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, Space.s1)
            if let i = top, y.months.indices.contains(i) {
                let m = y.months[i]
                HStack(alignment: .firstTextBaseline) {
                    Text("Mese più caro").eyebrow()
                    Spacer()
                    Text(verbatim: "\(m.id.formatted(.dateTime.month(.wide).locale(locale))) · \(m.variable.money(locale))")
                        .font(AppFont.serif(17)).foregroundStyle(Theme.ink).monospacedDigit()
                }
                .padding(.top, Space.s2)
                Text("Senza assicurazione, bollo e revisione").eyebrow().padding(.top, Space.s1)
            }
        }
    }

    // MARK: Helpers

    /// Bars growing: the same spring as the rows.
    private func growth(_ delay: Double) -> Animation? {
        Motion.enabled ? .spring(response: 0.5, dampingFraction: 0.5).delay(delay) : nil
    }

    private func reveal<C: View>(@ViewBuilder _ content: @escaping (Bool) -> C) -> some View {
        Reveal(active: stage.animated, ready: stage.arrived, content: content)
    }
}

// MARK: - Pop-up

struct YearRef: Identifiable {
    let year: Int
    var id: Int { year }
}

/// The yearly recap that opens by itself on 31 December, or on the first open after it.
struct YearSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.appAccent) private var accent
    @AppStorage("language") private var language = "it"
    @AppStorage("tankMargin") private var margin = 0.5
    @AppStorage("spreadAnnual") private var spread = false
    let vehicles: [Vehicle]
    let year: Int

    @State private var played = false
    @State private var titleIn = !Motion.enabled
    @State private var stage = YearSheet.startingStage()
    @State private var bursts = 0
    @State private var buzz: Task<Void, Never>? = nil
    @State private var shareItem: RecapShareFile?
    @State private var failed = false

    private static func startingStage() -> YearStage {
        var s = YearStage()
        s.road = true
        if Motion.enabled {
            s.animated = true
            s.headIn = false
            s.arrived = false
        }
        return s
    }

    var body: some View {
        let y = YearSummary.make(vehicles: vehicles, year: year, margin: margin, spread: spread)
        ZStack(alignment: .top) {
            Theme.bg
            Color.clear.overlay(alignment: .top) {
                RecapWatermark(width: 470).offset(x: -20, y: 240)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    YearSubtitle(summary: y).eyebrow()
                    title.padding(.top, Space.s1).padding(.trailing, Space.s6)
                    YearBody(summary: y, vehicles: vehicles, stage: stage, onTapKm: celebrateAgain)
                        .padding(.top, Space.s3)
                }
                .padding(.horizontal, Space.s2)
                .padding(.top, Space.s5)
                .padding(.bottom, Space.s3)
            }
            .scrollIndicators(.hidden)
        }
        .clipped()
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: { IconSquare(systemName: "xmark") }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Text("Chiudi"))
                .padding(.trailing, Space.s2)
                .padding(.top, Space.s3)
        }
        .safeAreaInset(edge: .bottom) { buttons(y) }
        .overlay { ConfettiView(bursts: bursts).ignoresSafeArea() }
        .task { await play() }
        .onDisappear { buzz?.cancel() }
        .sheet(item: $shareItem) { item in
            ShareSheet(url: item.url)
                .presentationDetents([.medium, .large])
        }
        .alert("Impossibile creare l’immagine", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        }
    }

    /// The title word by word, so each one can bounce in.
    private var title: some View {
        let name = RecapText.vehicleName(vehicles)
        let text = name.map { Loc.tr("Il tuo anno con %@", language).replacingOccurrences(of: "%@", with: $0) }
            ?? Loc.tr("Il tuo anno", language)
        let words = text.split(separator: " ").map(String.init)
        return FlowLayout(hSpacing: 10, vSpacing: 0) {
            ForEach(Array(words.enumerated()), id: \.offset) { i, w in
                Text(verbatim: w)
                    .font(AppFont.serif(40)).foregroundStyle(Theme.ink)
                    .modifier(RiseIn(shown: titleIn, delay: Double(i) * 0.09, from: 40, scale: 0.8))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: text))
        .accessibilityAddTraits(.isHeader)
    }

    private func buttons(_ y: YearSummary) -> some View {
        VStack(spacing: Space.s1) {
            PrimaryButton(title: "Condividi") { share(y) }
            Button { dismiss() } label: {
                Text("Chiudi")
                    .font(AppFont.sans(17, .semibold))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: Space.s5)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
        }
        .padding(.horizontal, Space.s2)
        .padding(.top, Space.s1)
        .padding(.bottom, Space.s1)
        .background(Theme.bg.ignoresSafeArea())
        .overlay(alignment: .top) {
            // Soft edge so the content slides under the buttons instead of being cut.
            LinearGradient(colors: [Theme.bg.opacity(0), Theme.bg], startPoint: .top, endPoint: .bottom)
                .frame(height: Space.s4)
                .offset(y: -Space.s4)
                .allowsHitTesting(false)
        }
    }

    /// The entrance, once: title, then the ride with the km counting up, then the arrival.
    @MainActor
    private func play() async {
        guard Motion.enabled, !played else { return }
        played = true
        do {
            try await Task.sleep(nanoseconds: 300_000_000)
            titleIn = true
            try await Task.sleep(nanoseconds: 300_000_000)
            stage.headIn = true
            try await Task.sleep(nanoseconds: 150_000_000)
            stage.rideStart = Date()
            buzz = Haptics.ratchet(total: YearStage.rideTime)
            try await Task.sleep(nanoseconds: UInt64(YearStage.rideTime * 1_000_000_000))
            stage.arrived = true
            bursts += 1
            Haptics.boing()
            popKm()
        } catch { }   // closed before the end
    }

    private func celebrateAgain() {
        guard stage.arrived, Motion.enabled else { return }
        bursts += 1
        Haptics.thump()
        popKm()
    }

    private func popKm() {
        withAnimation(Motion.bounce) { stage.pop = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(Motion.bounce) { stage.pop = false }
        }
    }

    @MainActor
    private func share(_ y: YearSummary) {
        let card = YearShareCard(summary: y, vehicles: vehicles)
            .environment(\.locale, locale)
            .environment(\.appAccent, accent)
        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        guard let data = renderer.uiImage?.pngData(),
              let url = BackupService.tempFile(named: "scoot-\(y.year).png", data: data) else {
            failed = true
            return
        }
        Haptics.tick()
        shareItem = RecapShareFile(url: url)
    }
}

// MARK: - The image that gets shared

/// The whole recap as one tall picture (360 pt wide, drawn at 3x = 1080 px).
struct YearShareCard: View {
    @Environment(\.appAccent) private var accent
    let summary: YearSummary
    let vehicles: [Vehicle]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            YearSubtitle(summary: summary).eyebrow()
            Group {
                if let v = RecapText.vehicleName(vehicles) {
                    Text("Il mio anno con \(v)")
                } else {
                    Text("Il mio anno")
                }
            }
            .font(AppFont.serif(30)).foregroundStyle(Theme.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, Space.s5)
            .padding(.trailing, Space.s5)
            YearBody(summary: summary, vehicles: vehicles, stage: YearStage(road: true)).padding(.top, Space.s2)
            HStack(spacing: 6) {
                ScooterIcon(width: 12)
                    .foregroundStyle(Theme.surface)
                    .frame(width: 20, height: 20)
                    .background(accent, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                Text(verbatim: "Scoot")
                    .font(AppFont.sans(12, .semibold)).foregroundStyle(Theme.ink)
            }
            .opacity(0.85)
            .padding(.top, Space.s4)
        }
        .padding(Space.s3)
        .frame(width: 360, alignment: .topLeading)
        .background(alignment: .topLeading) {
            // Drawn behind the content, so nothing here changes the size of the image.
            ZStack(alignment: .topLeading) {
                Theme.bg
                RadialGradient(colors: [accent.opacity(0.24), accent.opacity(0)],
                               center: .topLeading, startRadius: 0, endRadius: 320)
                    .frame(height: 300)
                Color.clear.overlay(alignment: .topLeading) {
                    RecapWatermark(width: 420).offset(x: -30, y: 190)
                }
                Color.clear.overlay(alignment: .topLeading) {
                    RecapWatermark(width: 420).offset(x: -30, y: 980)
                }
                StillConfetti().frame(width: 360, height: 210)
            }
        }
        .clipped()
    }
}
