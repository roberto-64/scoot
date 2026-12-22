import SwiftUI
import SwiftData

struct FuelView: View {
    @Environment(\.locale) private var locale
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @AppStorage("statRange") private var rangeRaw = "m6"
    @AppStorage("statVehicle") private var scope = "all"
    @AppStorage("tankMargin") private var margin = 0.5
    @State private var mode = 0

    var body: some View {
        let vs = scopedVehicles(vehicles, selection: scope)
        let range = StatRange.from(rangeRaw)
        let f = FuelStats.summary(vehicles: vs, range: range, marginLiters: margin)
        let fills = HistoryEntry.recentFuel(vs, range: range)

        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Carburante").font(AppFont.serif(32)).foregroundStyle(Theme.ink)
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
                    hero(f).padding(.top, Space.s3).cascadeIn(2)
                    StatGrid(cells: [
                        StatCellData(title: "Prezzo medio", value: f.avgPrice.map { "\($0.decimal(2, locale)) €/L" } ?? "—", available: f.avgPrice != nil),
                        StatCellData(title: "Carburante al km", value: f.fuelCostPerKm.map { $0.money(locale) } ?? "—", available: f.fuelCostPerKm != nil),
                        StatCellData(title: "Litri per sosta", value: f.litersPerStop.map { "\($0.decimal(1, locale)) L" } ?? "—", available: f.litersPerStop != nil),
                        StatCellData(title: "Km tra le soste", value: f.kmBetweenStops.map { "\(Int($0.rounded()).grouped(locale)) km" } ?? "—", available: f.kmBetweenStops != nil)
                    ])
                    .padding(.top, Space.s3)
                    .cascadeIn(3)

                    Segmented(options: [SegmentOption(value: 0, label: "Consumo"), SegmentOption(value: 1, label: "Prezzo al litro")], selection: $mode)
                        .padding(.top, Space.s4)
                        .cascadeIn(4)
                    chart(f).padding(.top, Space.s3).cascadeIn(4)

                    if !fills.isEmpty {
                        HStack {
                            Text("Rifornimenti").eyebrow()
                            Text(verbatim: String(fills.count)).eyebrow()
                        }
                        .padding(.top, Space.s4)
                        .cascadeIn(5)
                        ForEach(Array(fills.enumerated()), id: \.element.id) { i, e in
                            HistoryRow(entry: e, showVehicle: vehicles.count > 1, previousID: i > 0 ? fills[i - 1].id : nil).rowTransition()
                                .cascadeIn(6 + i)
                        }
                    }
                }
            }
            .animation(Motion.bounce, value: fills.map { $0.id })
            .background(TabTapHelper(tab: .fuel))
            .padding(.horizontal, Space.s2)
            .padding(.top, Space.s2)
        }
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: Space.s8 + Space.s2) }
        .screenBackground(glow: true)
    }

    @ViewBuilder
    private func hero(_ f: FuelSummary) -> some View {
        VStack(alignment: .leading, spacing: Space.s1) {
            Text("Consumo medio").eyebrow()
            if let k = f.kmPerL {
                HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                    Text(k.decimal(1, locale)).font(AppFont.serif(56)).foregroundStyle(Theme.ink).monospacedDigit()
                        .contentTransition(.numericText())
                    Text(verbatim: "km/L").font(AppFont.sans(17)).foregroundStyle(Theme.muted)
                }
                .animation(Motion.spring, value: k)
                if let m = f.margin { (Text(verbatim: "± \(Int((m * 100).rounded()))%, ") + Text("stima")).eyebrow() }
                StretchLine(summary: f)
            } else {
                Text(verbatim: "—").font(AppFont.serif(56)).foregroundStyle(Theme.muted)
                Text("Servono due pieni con la spia accesa.").eyebrow()
            }
        }
    }

    @ViewBuilder
    private func chart(_ f: FuelSummary) -> some View {
        if mode == 0 {
            if f.points.count >= 2 {
                ConsumptionChart(points: f.points, average: f.kmPerL)
                Text("Da una spia della riserva alla successiva. Trascina il dito per leggere. Linea tratteggiata: media.")
                    .eyebrow().padding(.top, Space.s1)
            } else {
                ChartPlaceholder(title: f.points.count == 1 ? LocalizedStringKey("Il grafico arriva col prossimo pieno con la spia accesa")
                                                            : LocalizedStringKey("Il grafico arriva con i pieni con la spia accesa"),
                                 hint: "Il consumo si misura da una spia della riserva alla successiva.")
            }
        } else {
            if f.pricePoints.count >= 2 {
                PriceChart(points: f.pricePoints)
                Text("Prezzo pagato a ogni rifornimento. Trascina il dito per leggere.").eyebrow().padding(.top, Space.s1)
            } else {
                ChartPlaceholder(title: "Il grafico arriva col secondo rifornimento",
                                 hint: "Ne manca almeno 1. Aggiungilo con il tasto +.")
            }
        }
    }
}

extension HistoryEntry {
    static func recentFuel(_ vs: [Vehicle], range: StatRange) -> [HistoryEntry] {
        var out: [HistoryEntry] = []
        for v in vs {
            for f in v.fuelEntries where range.contains(f.date) { out.append(.fuel(f)) }
        }
        return out.sorted { $0.date > $1.date }
    }
}

/// "1 tratto da spia a spia: 181 km con 4,50 L" under the average consumption: what the figure is made of.
struct StretchLine: View {
    @Environment(\.locale) private var locale
    let summary: FuelSummary

    var body: some View {
        let km = Int(summary.stretchKm.rounded()).grouped(locale)
        let liters = summary.stretchLiters.decimal(2, locale)
        Group {
            if summary.stretches == 0 {
                EmptyView()   // only parts of stretches in this period: nothing sensible to count
            } else if summary.stretches == 1 {
                Text("1 tratto da spia a spia: \(km) km con \(liters) L")
            } else {
                Text("\(summary.stretches) tratti da spia a spia: \(km) km con \(liters) L")
            }
        }
        .eyebrow()
    }
}
