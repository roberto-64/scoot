import SwiftUI
import SwiftData

/// Statistiche tab (build 32; before that a page opened from Home and Profile, called "Riepilogo").
struct StatsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("statRange") private var rangeRaw = "m6"
    @AppStorage("statVehicle") private var scope = "all"
    @AppStorage("tankMargin") private var margin = 0.5
    @AppStorage("spreadAnnual") private var spread = false

    var body: some View {
        NavigationStack { page }
    }

    private var hasSpread: Bool {
        StatsEngine.items(scopedVehicles(vehicles, selection: scope)).contains { StatsEngine.spreads($0) }
    }

    @ViewBuilder
    private var page: some View {
        // The tab stays alive for days: read the phase so the periods are worked out again when the app comes back.
        let _ = scenePhase
        let vs = scopedVehicles(vehicles, selection: scope)
        let range = StatRange.from(rangeRaw)
        let s = StatsEngine.summary(vehicles: vs, range: range, spread: spread)
        let f = FuelStats.summary(vehicles: vs, range: range, marginLiters: margin)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Space.s2) {
                    Text("Statistiche").font(AppFont.serif(32)).foregroundStyle(Theme.ink)
                    Spacer()
                    VehiclePill(vehicles: vehicles, selection: $scope)
                }
                .cascadeIn(0)

                if vehicles.isEmpty {
                    Text("Aggiungi un veicolo dal profilo per iniziare.")
                        .font(AppFont.sans(15)).foregroundStyle(Theme.muted).padding(.top, Space.s3)
                        .cascadeIn(1)
                } else {
                    RangeChips(raw: $rangeRaw).padding(.top, Space.s3).cascadeIn(1)
                    if s.hasData {
                        totals(s, f).cascadeIn(2)
                        kmSection(s, vs).cascadeIn(3)
                        spendSection(s).cascadeIn(4)
                        consumptionSection(f).cascadeIn(5)
                        estimateCard(vs).cascadeIn(5)
                    } else {
                        ChartPlaceholder(title: "Nessun dato in questo periodo",
                                         hint: "Aggiungi una registrazione con il tasto + oppure scegli un periodo più ampio.")
                            .padding(.top, Space.s3)
                            .cascadeIn(2)
                    }
                    YearCard(vehicles: vs).padding(.top, Space.s2).cascadeIn(5)
                }
            }
            .background(TabTapHelper(tab: .stats))
            .padding(.horizontal, Space.s2)
            .padding(.top, Space.s2)
            .padding(.bottom, Space.s4)
        }
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: Space.s8 + Space.s2) }
        .screenBackground(glow: true)
        .toolbar(.hidden, for: .navigationBar)
    }

    private func totals(_ s: StatsSummary, _ f: FuelSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Spesa totale").eyebrow().padding(.top, Space.s3)
            HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                Text(s.total.decimal(2, locale)).font(AppFont.serif(56)).foregroundStyle(Theme.ink).monospacedDigit()
                    .contentTransition(.numericText())
                Text(verbatim: "€").font(AppFont.serif(32)).foregroundStyle(Theme.muted)
            }
            .padding(.top, Space.s1)
            .animation(Motion.spring, value: s.total)

            StatGrid(cells: [
                StatCellData(title: "Al mese", value: s.perMonth.money(locale)),
                StatCellData(title: "Al km", value: s.perKm.map { $0.money(locale) } ?? "—", available: s.perKm != nil),
                StatCellData(title: "Distanza", value: s.distance.map { "\($0.grouped(locale)) km" } ?? "—", available: s.distance != nil),
                StatCellData(title: "Consumo medio",
                             value: f.kmPerL.map { "\($0.decimal(1, locale)) km/L" } ?? "—", available: f.kmPerL != nil)
            ])
            .padding(.top, Space.s3)
            if let m = f.margin, f.kmPerL != nil {
                (Text(verbatim: "± \(Int((m * 100).rounded()))%, ") + Text("stima")).eyebrow().padding(.top, Space.s1)
            }
            // The switch is further down the page: say here that Al mese and Al km follow it.
            if spread && hasSpread {
                Text("Con assicurazione e bollo ripartiti").eyebrow().padding(.top, Space.s1)
            }
        }
    }

    private func kmSection(_ s: StatsSummary, _ vs: [Vehicle]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(title: "Km percorsi").padding(.top, Space.s4)
            KmBars(months: KmStats.months(vehicles: vs, minCount: s.months.count),
                   visibleMonths: s.months.count,
                   averageMonths: StatRange.from(rangeRaw) == .all ? nil : s.months.count,
                   weeks: KmStats.weeks(vehicles: vs, count: 12))
                .padding(.top, Space.s2)
        }
    }

    private func spendSection(_ s: StatsSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(title: "Spesa mensile").padding(.top, Space.s4)
            MonthlyBars(months: s.months).padding(.top, Space.s2)
            Toggle(isOn: $spread) {
                Text("Ripartisci assicurazione e bollo sui mesi coperti")
                    .font(AppFont.sans(15)).foregroundStyle(Theme.ink)
            }
            .toggleStyle(AccentToggleStyle())
            .padding(.top, Space.s2)

            if !s.split.isEmpty {
                SectionTitle(title: "Dove vanno i soldi").padding(.top, Space.s4)
                SplitBar(slices: s.split).padding(.top, Space.s2)
            }
        }
    }

    private func consumptionSection(_ f: FuelSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(title: "Consumo, km/L").padding(.top, Space.s4)
            if f.points.count >= 2 {
                ConsumptionChart(points: f.points, average: f.kmPerL).padding(.top, Space.s2)
                Text("Da una spia della riserva alla successiva. Trascina il dito per leggere. Linea tratteggiata: media.")
                    .eyebrow().padding(.top, Space.s1)
                StatGrid(cells: [
                    StatCellData(title: "Miglior tratto", value: f.best.map { "\($0.decimal(1, locale)) km/L" } ?? "—", available: f.best != nil),
                    StatCellData(title: "Peggior tratto", value: f.worst.map { "\($0.decimal(1, locale)) km/L" } ?? "—", available: f.worst != nil)
                ])
                .padding(.top, Space.s2)
            } else {
                ChartPlaceholder(title: f.points.count == 1 ? LocalizedStringKey("Il grafico arriva col prossimo pieno con la spia accesa")
                                                            : LocalizedStringKey("Il grafico arriva con i pieni con la spia accesa"),
                                 hint: "Il consumo si misura da una spia della riserva alla successiva.")
                    .padding(.top, Space.s2)
            }
        }
    }

    @ViewBuilder
    private func estimateCard(_ vs: [Vehicle]) -> some View {
        if let e = StatsEngine.annualEstimate(vehicles: vs) {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text("Stima annua").eyebrow()
                Text("≈ \((e.recurring + e.variable).money(locale))")
                    .font(AppFont.serif(32)).foregroundStyle(Theme.ink).monospacedDigit()
                Text("\(e.recurring.money(locale)) di costi annuali + \(e.variable.money(locale)) di spese variabili (media mensile × 12)")
                    .eyebrow()
            }
            .card()
            .padding(.top, Space.s4)
        } else {
            VStack(alignment: .leading, spacing: Space.s1) {
                Text("Stima annua").eyebrow()
                Text("Arriva dopo tre mesi di registrazioni.").font(AppFont.sans(15)).foregroundStyle(Theme.ink)
            }
            .card()
            .padding(.top, Space.s4)
        }
    }
}
