import Foundation

enum StatRange: Hashable {
    case m3, m6, y1, all, year(Int), month(Date)

    /// Interval start (nil = from the beginning) and an exclusive end.
    func interval(now: Date = Date()) -> (start: Date?, end: Date) {
        let cal = Calendar.current
        let endNow = cal.startOfDay(for: now).addingDays(1)
        switch self {
        case .m3: return (now.addingMonths(-3), endNow)
        case .m6: return (now.addingMonths(-6), endNow)
        case .y1: return (now.addingMonths(-12), endNow)
        case .all: return (nil, endNow)
        case .year(let y):
            let s = cal.date(from: DateComponents(year: y, month: 1, day: 1))
            let e = cal.date(from: DateComponents(year: y + 1, month: 1, day: 1)) ?? endNow
            return (s, min(e, endNow))
        case .month(let d):
            let s = d.startOfMonth
            return (s, min(s.addingMonths(1), endNow))
        }
    }

    func contains(_ d: Date, now: Date = Date()) -> Bool {
        let iv = interval(now: now)
        if let s = iv.start, d < s { return false }
        return d < iv.end
    }
}

enum CostCat: String, Hashable {
    case fuel, maintenance, rca, bollo, revisione, other
    var isAnnual: Bool { self == .rca || self == .bollo || self == .revisione }
    var title: String {
        switch self {
        case .fuel: return "Carburante"
        case .maintenance: return "Manutenzione"
        case .rca: return "Assicurazione"
        case .bollo: return "Bollo"
        case .revisione: return "Revisione"
        case .other: return "Altro"
        }
    }
}

struct CostItem {
    let date: Date
    let amount: Double
    let cat: CostCat
    let cover: Int
    /// Name shown in the held-month legend (e.g. "Parcheggio"); falls back to the category name.
    var label: String? = nil
    var legendTitle: String { label ?? cat.title }
}

/// One line of a month's breakdown: a category name and what it added up to.
struct MonthPart: Identifiable {
    let title: String
    var amount: Double
    let annual: Bool
    var id: String { (annual ? "a." : "v.") + title }
}

struct MonthBucket: Identifiable {
    let id: Date
    var variable: Double
    var annual: Double
    var parts: [MonthPart] = []
    var total: Double { variable + annual }

    mutating func add(_ title: String, _ amount: Double, annual isAnnual: Bool) {
        if isAnnual { annual += amount } else { variable += amount }
        if let i = parts.firstIndex(where: { $0.title == title && $0.annual == isAnnual }) {
            parts[i].amount += amount
        } else {
            parts.append(MonthPart(title: title, amount: amount, annual: isAnnual))
        }
    }
}

struct SplitSlice: Identifiable {
    let id: String
    let title: String
    let amount: Double
    let share: Double
    let tint: Int
}

struct ConsumptionPoint: Identifiable {
    let id = UUID()
    let date: Date
    let kmPerL: Double
}

struct PricePoint: Identifiable {
    let id = UUID()
    let date: Date
    let price: Double
}

struct StatsSummary {
    var total: Double = 0
    var perMonth: Double = 0
    var distance: Int? = nil
    var perKm: Double? = nil
    var entryCount: Int = 0
    var months: [MonthBucket] = []
    var split: [SplitSlice] = []
    var hasData: Bool { entryCount > 0 }
}

struct FuelSummary {
    /// Consumption: always measured over light-to-light stretches (see FuelStats).
    var kmPerL: Double? = nil
    var margin: Double? = nil
    /// One point per stretch that closes inside the range, dated at its closing fill-up.
    var points: [ConsumptionPoint] = []
    var best: Double? = nil
    var worst: Double? = nil
    /// Stretches with most of their km inside the range; and the km and litres that ALL stretches touching
    /// the range contribute to it.
    var stretches: Int = 0
    var stretchKm: Double = 0
    var stretchLiters: Double = 0
    var fuelCostPerKm: Double? = nil
    // Totals and counts: from every fill-up in the range, as logged.
    var avgPrice: Double? = nil
    var litersPerStop: Double? = nil
    var kmBetweenStops: Double? = nil
    var pricePoints: [PricePoint] = []
    var fillsInRange: Int = 0
}

/// Where averages begin (build 33). A reading or a repair typed in from years ago is real, and stays in totals and
/// history, but nothing else is known about the months after it: no fill-ups, and km that can only be spread evenly.
/// So every average and every cost per km or per month starts from the first whole month after the first fill-up
/// (build 34: one start for all of them; for the user that is November 2026).
enum LoggingStart {
    /// Day of the vehicle's first fill-up. Without fill-ups: its first cost. Nil when there is neither.
    static func day(_ v: Vehicle) -> Date? {
        let first = v.fuelEntries.map { $0.date }.min() ?? StatsEngine.items([v]).map { $0.date }.min()
        return first.map { Calendar.current.startOfDay(for: $0) }
    }

    /// The earliest of the vehicles in scope.
    static func day(_ vs: [Vehicle]) -> Date? { vs.compactMap { day($0) }.min() }

    /// First day of the first whole calendar month. While that month is still to come: the month of the first fill-up.
    static func month(_ vs: [Vehicle], now: Date = Date()) -> Date? {
        guard let d = day(vs) else { return nil }
        let start = d.startOfMonth
        if d == start { return start }
        let next = start.addingMonths(1)
        return next <= now ? next : start
    }

    /// First day whose km and costs count, and the earliest a counted week can begin. The day of the first fill-up
    /// itself never does: its km are still an estimate from the reading before it.
    static func rates(_ vs: [Vehicle], now: Date = Date()) -> Date? {
        guard let d = day(vs), let m = month(vs, now: now) else { return nil }
        return max(m, d.addingDays(1))
    }
}

enum StatsEngine {
    static func items(_ vs: [Vehicle]) -> [CostItem] {
        var out: [CostItem] = []
        for v in vs {
            for f in v.fuelEntries { out.append(CostItem(date: f.date, amount: f.total, cat: .fuel, cover: 1)) }
            for m in v.maintenance { out.append(CostItem(date: m.date, amount: m.total, cat: .maintenance, cover: 1)) }
            for e in v.expenses {
                let cat: CostCat
                switch e.category {
                case .rca: cat = .rca
                case .bollo: cat = .bollo
                case .revisione: cat = .revisione
                default: cat = .other
                }
                out.append(CostItem(date: e.date, amount: e.amount, cat: cat, cover: max(1, e.coverMonths),
                                    label: cat == .other ? e.category.title : nil))
            }
        }
        return out
    }

    /// Calendar months from `first` to `now`, counting both ends (March to October = 8).
    static func monthsSpan(from first: Date, to now: Date = Date()) -> Int {
        let c = Calendar.current
        let y = c.component(.year, from: now) - c.component(.year, from: first)
        let m = c.component(.month, from: now) - c.component(.month, from: first)
        return max(1, y * 12 + m + 1)
    }

    /// True when a payment can be spread: yearly, and valid for more than a month (insurance, bollo).
    static func spreads(_ it: CostItem) -> Bool { it.cat.isAnnual && it.cover > 1 }

    /// Share of a yearly payment that belongs to the `count` calendar months ending with the month of `last`, counted
    /// from the month it was paid in (the same split as the spending bars).
    private static func share(_ it: CostItem, months count: Int, endingWith last: Date) -> Double {
        let first = it.date.startOfMonth
        let paid = Calendar.current.dateComponents([.month], from: first, to: last.startOfMonth).month ?? 0
        // Months since the payment, 0 = the month it was paid in: those in the window are paid-count+1 ... paid.
        let from = max(paid - count + 1, 0), to = min(paid, it.cover - 1)
        return to >= from ? it.amount / Double(it.cover) * Double(to - from + 1) : 0
    }

    /// Share of a yearly payment that belongs to the days from `start` to `end`, both included.
    private static func share(_ it: CostItem, from start: Date, through end: Date) -> Double {
        let begins = Calendar.current.startOfDay(for: it.date)
        let ends = begins.addingMonths(it.cover)   // first day no longer covered
        let days = daysBetween(max(begins, start), min(ends, end.addingDays(1)))
        return days > 0 ? it.amount * Double(days) / Double(max(daysBetween(begins, ends), 1)) : 0
    }

    /// `spread` (the switch in Statistiche) spreads insurance and bollo over the months they cover, in the month bars
    /// and, since build 34, in the cost per month and per km. `spreadRates` sets the last two on their own (the year
    /// recap, whose bars are never spread). Totals always count a payment whole, on its day.
    static func summary(vehicles: [Vehicle], range: StatRange, spread: Bool, spreadRates: Bool? = nil,
                        now: Date = Date()) -> StatsSummary {
        let spreadRates = spreadRates ?? spread
        let all = items(vehicles)
        let inRange = all.filter { range.contains($0.date, now: now) }
        var s = StatsSummary()
        s.entryCount = inRange.count
        s.total = inRange.reduce(0) { $0 + $1.amount }

        let iv = range.interval(now: now)
        if let firstMonth = LoggingStart.month(vehicles, now: now) {
            let from = max(iv.start ?? firstMonth, firstMonth)
            let to = max(min(iv.end.addingDays(-1), now), from)
            var months = monthsSpan(from: from, to: to)
            // A period that starts mid-month ("6M" from 22 June) touches seven calendar months but lasts six.
            if months > 1, Calendar.current.component(.day, from: from) > 1 { months -= 1 }
            var cost = inRange.filter { $0.date >= from && !(spreadRates && spreads($0)) }.reduce(0) { $0 + $1.amount }
            if spreadRates {
                for it in all where spreads(it) { cost += share(it, months: months, endingWith: to) }
            }
            s.perMonth = cost / Double(months)
        }

        // Km of the period: the day-by-day estimate, so a reading from long before the period adds nothing to it.
        // Per km: km and costs from the same day on (see `LoggingStart.rates`).
        var dist = 0.0, ratedKm = 0.0, ratedCost = 0.0
        for v in vehicles {
            let start = LoggingStart.rates([v], now: now) ?? .distantFuture
            var firstDay: Date? = nil, lastDay: Date? = nil   // days with counted km
            for (d, km) in KmStats.perDay([v]) where range.contains(d, now: now) {
                dist += km
                guard d >= start else { continue }
                ratedKm += km
                firstDay = min(firstDay ?? d, d)
                lastDay = max(lastDay ?? d, d)
            }
            for it in items([v]) {
                if spreadRates && spreads(it) {
                    // Only up to the last reading: the km after it are not known yet.
                    if let a = firstDay, let b = lastDay { ratedCost += share(it, from: a, through: b) }
                } else if range.contains(it.date, now: now) && it.date >= start {
                    ratedCost += it.amount
                }
            }
        }
        if dist >= 1 { s.distance = Int(dist.rounded()) }
        if ratedKm >= 1, ratedCost > 0 { s.perKm = ratedCost / ratedKm }
        s.months = monthBuckets(items: all, range: range, spread: spread, now: now)
        s.split = split(items: inRange)
        return s
    }

    static func monthBuckets(items: [CostItem], range: StatRange, spread: Bool, now: Date = Date()) -> [MonthBucket] {
        let cal = Calendar.current
        let nowMonth = now.startOfMonth
        var starts: [Date] = []
        switch range {
        case .year(let y):
            for m in 1...12 {
                if let d = cal.date(from: DateComponents(year: y, month: m, day: 1)) { starts.append(d) }
            }
        default:
            var n = 6
            switch range {
            case .m3: n = 3
            case .m6: n = 6
            case .y1: n = 12
            default:
                if let first = items.map({ $0.date }).min() { n = min(monthsSpan(from: first, to: now), 12) }
                else { n = 6 }
            }
            var k = n - 1
            while k >= 0 {
                starts.append(nowMonth.addingMonths(-k))
                k -= 1
            }
        }
        let frozen = starts
        var buckets: [MonthBucket] = frozen.map { MonthBucket(id: $0, variable: 0, annual: 0) }
        for it in items {
            if spread && it.cat.isAnnual && it.cover > 1 {
                let per = it.amount / Double(it.cover)
                for k in 0..<it.cover {
                    let m = it.date.startOfMonth.addingMonths(k)
                    if let i = frozen.firstIndex(of: m) { buckets[i].add(it.legendTitle, per, annual: true) }
                }
            } else if let i = frozen.firstIndex(of: it.date.startOfMonth) {
                buckets[i].add(it.legendTitle, it.amount, annual: it.cat.isAnnual)
            }
        }
        return buckets
    }

    static func split(items: [CostItem]) -> [SplitSlice] {
        var sums: [CostCat: Double] = [:]
        for it in items { sums[it.cat, default: 0] += it.amount }
        let total = sums.values.reduce(0, +)
        guard total > 0 else { return [] }
        let sorted = sums.sorted { $0.value > $1.value }
        var out: [SplitSlice] = []
        for (i, e) in sorted.enumerated() where i < 3 && (sorted.count <= 3 || i < 2) {
            out.append(SplitSlice(id: e.key.rawValue, title: e.key.title, amount: e.value, share: e.value / total, tint: i))
        }
        if sorted.count > 3 {
            let rest = sorted.dropFirst(2).reduce(0) { $0 + $1.value }
            out.append(SplitSlice(id: "rest", title: "Altro", amount: rest, share: rest / total, tint: 2))
        }
        return out
    }

    /// Recurring yearly costs plus average variable spending times 12. Needs at least 3 months of data, counted (like
    /// the spending itself) from the first whole month of logging.
    static func annualEstimate(vehicles: [Vehicle], now: Date = Date()) -> (recurring: Double, variable: Double)? {
        let all = items(vehicles)
        guard let first = LoggingStart.month(vehicles, now: now) else { return nil }
        let months = monthsSpan(from: first, to: now)
        guard months >= 3 else { return nil }
        var recurring = 0.0
        for cat in [CostCat.rca, CostCat.bollo, CostCat.revisione] {
            if let last = all.filter({ $0.cat == cat }).max(by: { $0.date < $1.date }) {
                recurring += cat == .revisione ? last.amount / 2 : last.amount
            }
        }
        let variable = all.filter { !$0.cat.isAnnual && $0.date >= first && $0.date <= now }.reduce(0) { $0 + $1.amount } / Double(months) * 12
        if recurring == 0 && variable == 0 { return nil }
        return (recurring, variable)
    }
}

/// THE RULE (build 26): anything that compares km with litres uses light-to-light STRETCHES; anything that
/// only adds up or counts (money, litres bought, price per litre, number of fill-ups, litres per stop,
/// km between fill-ups) uses every fill-up as logged.
///
/// A stretch runs from one fill-up made with the reserve light on to the next one. Both times the tank held
/// about the same fuel when the scooter reached the pump, so the fuel burned over the stretch is the litres
/// of the opening fill-up plus every fill-up in between (light off), but NOT the closing one, whose litres
/// start the next stretch. Where the pump clicks off doesn't matter.
///
/// A stretch can straddle the edge of a range (e.g. 28 Nov to 2 Dec). Its km are split across the range by
/// date, between each pair of consecutive fill-ups inside it, and each part burns fuel at the stretch's rate.
/// So November counts only its own km of that stretch, and December the rest.
enum FuelStats {
    struct Stretch {
        let closeDate: Date
        let km: Int
        let liters: Double
        let cost: Double
        /// Consecutive fill-ups from the opening to the closing one: (date, odometer).
        let path: [(Date, Int)]
        var kmPerL: Double { Double(km) / liters }
    }

    /// Every complete stretch of one vehicle, in odometer order.
    static func stretches(of v: Vehicle) -> [Stretch] {
        let fills = v.fuelEntries.sorted { $0.odometer < $1.odometer }
        let marked = fills.indices.filter { fills[$0].reserveLight }
        guard marked.count >= 2 else { return [] }
        var out: [Stretch] = []
        for m in 1..<marked.count {
            let a = marked[m - 1], b = marked[m]
            var liters = 0.0, cost = 0.0
            for k in a..<b { liters += fills[k].liters; cost += fills[k].total }
            let km = fills[b].odometer - fills[a].odometer
            guard liters > 0, km > 0 else { continue }
            out.append(Stretch(closeDate: fills[b].date, km: km, liters: liters, cost: cost,
                               path: (a...b).map { (fills[$0].date, fills[$0].odometer) }))
        }
        return out
    }

    /// Km of a stretch that fall inside [start, end). Between two consecutive fill-ups the km are spread
    /// evenly over the time between them (the same estimate the recap uses for km per week).
    static func km(of s: Stretch, start: Date?, end: Date) -> Double {
        var total = 0.0
        for i in 1..<s.path.count {
            let (d0, o0) = s.path[i - 1], (d1, o1) = s.path[i]
            let km = Double(o1 - o0)
            guard km > 0 else { continue }
            if d1 <= d0 {
                // Same moment (or dates out of order): all of it belongs where the later fill-up is.
                if (start == nil || d1 >= start!) && d1 < end { total += km }
                continue
            }
            let lo = max(d0, start ?? d0), hi = min(d1, end)
            if hi > lo { total += km * hi.timeIntervalSince(lo) / d1.timeIntervalSince(d0) }
        }
        return total
    }

    static func summary(vehicles: [Vehicle], range: StatRange, marginLiters: Double, now: Date = Date()) -> FuelSummary {
        var out = FuelSummary()
        let iv = range.interval(now: now)
        var cost = 0.0
        var gaps = 0, gapDist = 0
        var allLiters = 0.0, allCost = 0.0, stops = 0

        for v in vehicles {
            // Consumption: stretches.
            for s in stretches(of: v) {
                if range.contains(s.closeDate, now: now) {
                    out.points.append(ConsumptionPoint(date: s.closeDate, kmPerL: s.kmPerL))
                }
                let k = km(of: s, start: iv.start, end: iv.end)
                guard k >= 0.5 else { continue }
                let l = k / s.kmPerL
                // Its km and litres always count, but it is counted as one of the range's stretches only when
                // most of its km fall inside: the last few km of a stretch that closed on the 1st at 8:00 are not
                // "a stretch" of the new month (that would turn on the month comparison too early).
                if k >= Double(s.km) / 2 { out.stretches += 1 }
                out.stretchKm += k
                out.stretchLiters += l
                cost += l * (s.cost / s.liters)
            }

            // Totals and counts: every fill-up in the range.
            let fills = v.fuelEntries.sorted { $0.odometer < $1.odometer }
            let inside = fills.filter { range.contains($0.date, now: now) }
            for f in inside {
                allLiters += f.liters
                allCost += f.total
                stops += 1
                out.pricePoints.append(PricePoint(date: f.date, price: f.pricePerLiter))
            }
            if inside.count >= 2, let first = inside.first, let last = inside.last, last.odometer > first.odometer {
                gaps += inside.count - 1
                gapDist += last.odometer - first.odometer
            }
        }

        out.points.sort { $0.date < $1.date }
        out.pricePoints.sort { $0.date < $1.date }
        out.fillsInRange = stops
        if out.stretchLiters > 0 && out.stretchKm > 0 {
            out.kmPerL = out.stretchKm / out.stretchLiters
            out.margin = min(marginLiters / out.stretchLiters, 0.99)
            out.fuelCostPerKm = cost / out.stretchKm
        }
        if allLiters > 0 { out.avgPrice = allCost / allLiters }
        if stops > 0 { out.litersPerStop = allLiters / Double(stops) }
        if gaps > 0 { out.kmBetweenStops = Double(gapDist) / Double(gaps) }
        out.best = out.points.map { $0.kmPerL }.max()
        out.worst = out.points.map { $0.kmPerL }.min()
        return out
    }
}

/// One period of the km chart: a calendar month or a week (Monday to Sunday).
struct KmBucket: Identifiable {
    let id: Date        // first day
    let end: Date       // last day
    let km: Double
    /// Before the first whole month (or week) of logging: only an estimate from two distant readings, so it is drawn
    /// lighter and left out of averages and records.
    var estimated = false
}

enum KmStats {
    private static var weekCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = Calendar.current.timeZone
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }

    /// Monday of the week that contains `d`.
    static func weekStart(_ d: Date) -> Date {
        weekCalendar.dateInterval(of: .weekOfYear, for: d)?.start ?? Calendar.current.startOfDay(for: d)
    }

    /// Km driven on each day. The odometer is only read now and then, so the km between two readings
    /// are spread evenly over the days between them. It is an estimate for any single day or week.
    /// With `since`, readings before that date are ignored (so a long gap before it is not spread forward).
    static func perDay(_ vehicles: [Vehicle], since: Date? = nil) -> [Date: Double] {
        let cal = Calendar.current
        var out: [Date: Double] = [:]
        for v in vehicles {
            var byDay: [Date: Int] = [:]
            for p in v.odometerPoints where since == nil || p.date >= since! {
                let d = cal.startOfDay(for: p.date)
                byDay[d] = max(byDay[d] ?? 0, p.km)
            }
            var prevDay: Date? = nil
            var prevKm = 0
            for d in byDay.keys.sorted() {
                let km = byDay[d] ?? 0
                if let pd = prevDay {
                    let gain = km - prevKm
                    if gain > 0 {
                        let n = max(1, daysBetween(pd, d))
                        let each = Double(gain) / Double(n)
                        var day = pd.addingDays(1)
                        for _ in 0..<n {
                            out[day, default: 0] += each
                            day = day.addingDays(1)
                        }
                    }
                    prevKm = max(prevKm, km)
                } else {
                    prevKm = km
                }
                prevDay = d
            }
        }
        return out
    }

    /// Every month from the first odometer reading to the current one, oldest first; at least `minCount` of them.
    static func months(vehicles: [Vehicle], minCount: Int, now: Date = Date()) -> [KmBucket] {
        let days = perDay(vehicles)
        var sums: [Date: Double] = [:]
        for (d, km) in days { sums[d.startOfMonth, default: 0] += km }
        let current = now.startOfMonth
        let firstReal = LoggingStart.month(vehicles, now: now)
        let earliest = min(sums.keys.min() ?? current, current.addingMonths(1 - max(minCount, 1)))
        var out: [KmBucket] = []
        var m = earliest
        while m <= current {
            out.append(KmBucket(id: m, end: m.endOfMonth, km: sums[m] ?? 0, estimated: m < (firstReal ?? .distantPast)))
            m = m.addingMonths(1)
        }
        return out
    }

    /// The last `count` weeks, the current one last.
    static func weeks(vehicles: [Vehicle], count: Int, now: Date = Date()) -> [KmBucket] {
        let days = perDay(vehicles)
        var sums: [Date: Double] = [:]
        for (d, km) in days { sums[weekStart(d), default: 0] += km }
        let thisWeek = weekStart(now)
        let firstDay = LoggingStart.rates(vehicles, now: now) ?? .distantPast
        var out: [KmBucket] = []
        var k = count - 1
        while k >= 0 {
            let s = thisWeek.addingDays(-7 * k)
            out.append(KmBucket(id: s, end: s.addingDays(6), km: sums[s] ?? 0, estimated: s < firstDay))
            k -= 1
        }
        return out
    }

    /// Total km in the calendar year (same estimate), and the first day with any km counted.
    static func year(vehicles: [Vehicle], year: Int) -> (km: Double, first: Date?) {
        let cal = Calendar.current
        var km = 0.0
        var first: Date? = nil
        for (d, v) in perDay(vehicles) where cal.component(.year, from: d) == year {
            km += v
            if first == nil || d < first! { first = d }
        }
        return (km, first)
    }
}
