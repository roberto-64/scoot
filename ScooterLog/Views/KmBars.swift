import SwiftUI

/// "Km percorsi": km per month or per week. The months go back to the first odometer reading (build 33): swipe to
/// scroll, rest the finger to read. The weeks are always the last 12 and read at once, like the spending bars.
struct KmBars: View {
    @Environment(\.appAccent) private var accent
    @Environment(\.locale) private var locale
    @AppStorage("language") private var language = "it"
    /// Every month there is, the current one last.
    let months: [KmBucket]
    /// How many of them fit in the chart (the chosen period).
    let visibleMonths: Int
    /// How many of the last ones the average and the record look at; nil = all.
    let averageMonths: Int?
    let weeks: [KmBucket]
    /// 0 = months, 1 = weeks.
    @State private var mode = 0
    @State private var held: Int? = nil
    /// There are months further back than the ones in view.
    @State private var moreBefore = false

    private var scrolls: Bool { mode == 0 && months.count > visibleMonths }
    private var buckets: [KmBucket] { mode == 0 ? months : weeks }

    private func weekLabel(_ b: KmBucket) -> String {
        let cal = Calendar.current
        let same = cal.component(.month, from: b.id) == cal.component(.month, from: b.end)
        var text = same
            ? "\(b.id.formatted(.dateTime.day().locale(locale)))–\(b.end.dayMonth(locale))"
            : "\(b.id.dayMonth(locale)) – \(b.end.dayMonth(locale))"
        if b.id == weeks.last?.id { text += " (\(Loc.tr("in corso", language)))" }
        return text
    }

    private var readout: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let i = held, buckets.indices.contains(i) {
                let b = buckets[i]
                let name = mode == 0
                    ? b.id.formatted(.dateTime.month(.wide).year().locale(locale))
                    : "\(Loc.tr("Settimana", language)) \(weekLabel(b))"
                Text(verbatim: "\(name) · \(Int(b.km.rounded()).grouped(locale)) km"
                     + (b.estimated && b.km > 0 ? " (\(Loc.tr("stima", language)))" : ""))
                    .font(AppFont.sans(15, .semibold)).foregroundStyle(Theme.ink).monospacedDigit()
            } else {
                Text(hint)
                    .eyebrow()
            }
        }
        .frame(height: Space.s5, alignment: .topLeading)
    }

    private var hint: LocalizedStringKey {
        if scrolls { return "Scorri indietro, tieni premuto per leggere." }
        return mode == 0 ? "Tieni premuto un mese per leggerlo." : "Tieni premuta una settimana per leggerla."
    }

    /// Finished periods only: the one still running would pull the average and the record down. The ones before the
    /// first whole month or week of logging are left out too (see `KmBucket.estimated`).
    private var finished: [KmBucket] {
        let period = mode == 0 ? Array(months.suffix(averageMonths ?? months.count)) : weeks
        let done = period.dropLast().filter { !$0.estimated }
        return done.isEmpty ? period.suffix(1).filter { !$0.estimated } : done
    }

    var body: some View {
        let cap: CGFloat = 96
        let data = buckets
        let tallest = max(data.map { $0.km }.max() ?? 0, 1)
        let unit = cap / CGFloat(tallest)
        let avg = finished.isEmpty ? 0 : finished.reduce(0) { $0 + $1.km } / Double(finished.count)
        let best = finished.map { $0.km }.max() ?? 0
        VStack(alignment: .leading, spacing: 0) {
            Segmented(options: [SegmentOption(value: 0, label: "Mese"), SegmentOption(value: 1, label: "Settimana")],
                      selection: $mode)
            if (months + weeks).allSatisfy({ $0.km <= 0 }) {
                ChartPlaceholder(title: "Il grafico arriva con più letture",
                                 hint: "Servono almeno due letture del contachilometri.")
                    .padding(.top, Space.s2)
            } else {
                readout.padding(.top, Space.s2)
                Group {
                    if mode == 0 { monthBars(unit: unit, cap: cap) } else { weekBars(unit: unit, cap: cap) }
                }
                .blocksSwipeBack()
                .padding(.top, Space.s1)
                .animation(Motion.spring, value: mode)

                Text(mode == 0
                     ? LocalizedStringKey("Km tra una lettura del contachilometri e l’altra, divisi sui giorni.")
                     : LocalizedStringKey("Ultime 12 settimane. Il numero sotto è il lunedì. Tra due letture i km sono divisi sui giorni, quindi è una stima."))
                    .eyebrow().padding(.top, Space.s1)
                if data.contains(where: { $0.estimated && $0.km > 0 }) {
                    Text("Le barre chiare vengono da prima del primo mese completo e non contano nella media.").eyebrow()
                }

                StatGrid(cells: [
                    StatCellData(title: mode == 0 ? "Media al mese" : "Media a settimana",
                                 value: avg > 0 ? "\(Int(avg.rounded()).grouped(locale)) km" : "—", available: avg > 0),
                    StatCellData(title: mode == 0 ? "Mese migliore" : "Settimana migliore",
                                 value: best > 0 ? "\(Int(best.rounded()).grouped(locale)) km" : "—", available: best > 0)
                ])
                .padding(.top, Space.s2)
            }
        }
        .onChange(of: mode) { _, _ in held = nil }
    }

    // MARK: Bars

    private func bar(_ b: KmBucket, unit: CGFloat, cap: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(accent.opacity(b.estimated ? 0.32 : 1))
            .frame(height: max(Space.s1, CGFloat(b.km) * unit))
            .frame(height: cap, alignment: .bottom)
    }

    private func select(_ i: Int) {
        Haptics.tick()
        withAnimation(Motion.spring) { held = i }
    }

    private func release() {
        withAnimation(Motion.bounce) { held = nil }
    }

    private func weekBars(unit: CGFloat, cap: CGFloat) -> some View {
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(weeks.enumerated()), id: \.offset) { i, b in
                VStack(spacing: Space.s1) {
                    bar(b, unit: unit, cap: cap)
                    Text(verbatim: b.id.formatted(.dateTime.day().locale(locale)))
                        .font(AppFont.sans(10, .semibold))
                        .foregroundStyle(held == i ? Theme.ink : Theme.muted)
                        .frame(height: 14)
                }
                .frame(maxWidth: .infinity)
                .opacity(held == nil || held == i ? 1 : 0.35)
            }
        }
        .frame(height: cap + Space.s1 + 14, alignment: .bottom)
        .background(ColumnScrub(count: weeks.count, onSelect: select, onEnd: release))
    }

    /// Opens on the current month; the year is written under each January and under the first month there is.
    private func monthBars(unit: CGFloat, cap: CGFloat) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .bottom, spacing: Space.s1) {
                ForEach(Array(months.enumerated()), id: \.element.id) { i, b in
                    VStack(spacing: Space.s1) {
                        bar(b, unit: unit, cap: cap)
                        VStack(spacing: 0) {
                            Text(verbatim: b.id.formatted(.dateTime.month(.narrow).locale(locale)))
                                .foregroundStyle(held == i ? Theme.ink : Theme.muted)
                                .frame(height: 14)
                            Text(verbatim: yearTag(i))
                                .foregroundStyle(accent)
                                .fixedSize()
                                .frame(height: 14)
                        }
                        .font(AppFont.sans(11, .semibold))
                    }
                    .containerRelativeFrame(.horizontal, count: max(visibleMonths, 1), span: 1, spacing: Space.s1)
                    .opacity(held == nil || held == i ? 1 : 0.35)
                }
            }
            .scrollTargetLayout()
            .background(ColumnScrub(count: months.count, onSelect: select, onEnd: release, hold: 0.22))
            .background {
                GeometryReader { g in
                    Color.clear.onChange(of: g.frame(in: .named("kmMonths")).minX < -4, initial: true) { _, more in
                        moreBefore = more
                    }
                }
            }
        }
        .coordinateSpace(name: "kmMonths")
        .scrollTargetBehavior(.viewAligned)
        .defaultScrollAnchor(.trailing)
        .frame(height: cap + Space.s1 + 28)
        // Fades out on the left while there is more to scroll to.
        .mask {
            HStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(moreBefore ? 0 : 1), .black], startPoint: .leading, endPoint: .trailing)
                    .frame(width: Space.s3)
                Color.black
            }
        }
        // A new period changes how wide the bars are: start again from the current month.
        .id(visibleMonths)
    }

    private func yearTag(_ i: Int) -> String {
        let c = Calendar.current.dateComponents([.year, .month], from: months[i].id)
        guard scrolls, i == 0 || c.month == 1, let y = c.year else { return "" }
        return String(y)
    }
}
