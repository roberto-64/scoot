import SwiftUI
import SwiftData

struct VehicleDetailView: View {
    let vehicle: Vehicle
    /// True when opened from Home's status line with something due: the page glides down to "In arrivo".
    var revealUpcoming: Bool = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.locale) private var locale
    @Environment(\.appAccent) private var accent
    @AppStorage("tankMargin") private var margin = 0.5
    /// The switch in Statistiche: "Costo / mese" follows it.
    @AppStorage("spreadAnnual") private var spread = false
    @State private var showEdit = false
    @State private var confirmDelete = false
    @State private var deadlineSheet: DeadlineRoute? = nil
    @State private var revealed = false
    /// Bumped once the glide has arrived, so "In arrivo" pops.
    @State private var attention = 0
    private static let upcomingID = "upcoming"
    /// Bumped on every data change, so the page notices when its vehicle is gone.
    @State private var refresh = 0
    /// Deleted from the edit sheet, or replaced by a restored backup while this page was open in another tab.
    private var gone: Bool { vehicle.isDeleted || vehicle.modelContext == nil }

    var body: some View {
        let _ = refresh
        Group {
            if gone {
                // Nothing of the vehicle may be read any more (it would crash): leave the page.
                Color.clear
                    .screenBackground(glow: true)
                    .toolbar(.hidden, for: .navigationBar)
                    .onAppear { dismiss() }
            } else {
                ScrollViewReader { proxy in
                    page.task { await reveal(proxy) }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .dataChanged)) { _ in refresh += 1 }
    }

    @ViewBuilder
    private var page: some View {
        let stats = StatsEngine.summary(vehicles: [vehicle], range: .all, spread: spread)
        let fuel = FuelStats.summary(vehicles: [vehicle], range: .all, marginLiters: margin)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                Text(verbatim: "“\(vehicle.displayName)”")
                    .font(AppFont.serif(32)).foregroundStyle(Theme.ink)
                    .padding(.top, Space.s3)
                HStack(spacing: Space.s2) {
                    Text(verbatim: String(vehicle.year)).font(AppFont.sans(17, .medium)).foregroundStyle(Theme.ink)
                    Rectangle().fill(Theme.line).frame(width: 1, height: Space.s2)
                    Text(LocalizedStringKey(FuelKind(rawValue: vehicle.fuelKey)?.title ?? "Benzina 95"))
                        .font(AppFont.sans(17, .medium)).foregroundStyle(Theme.ink)
                }
                .padding(.top, Space.s1)

                Hairline().padding(.top, Space.s3)
                Text("Contachilometri").eyebrow().padding(.top, Space.s2)
                HStack(alignment: .firstTextBaseline, spacing: Space.s1) {
                    Text(vehicle.currentOdometer.grouped(locale))
                        .font(AppFont.serif(40)).foregroundStyle(Theme.ink).monospacedDigit()
                    Text(verbatim: "km").font(AppFont.sans(15)).foregroundStyle(Theme.muted)
                }
                .padding(.top, Space.s1)

                Hairline().padding(.top, Space.s2)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: Space.s1) {
                        Text("Costo / mese").eyebrow()
                        Text(stats.perMonth.money(locale)).font(AppFont.serif(28)).foregroundStyle(Theme.ink).monospacedDigit()
                    }
                    Spacer()
                    VStack(alignment: .leading, spacing: Space.s1) {
                        Text("Consumo medio").eyebrow()
                        if let k = fuel.kmPerL {
                            Text(verbatim: "\(k.decimal(1, locale)) km/L").font(AppFont.serif(28)).foregroundStyle(Theme.ink).monospacedDigit()
                            if let m = fuel.margin { Text(verbatim: "± \(Int((m * 100).rounded()))%").eyebrow() }
                        } else {
                            Text(verbatim: "—").font(AppFont.serif(28)).foregroundStyle(Theme.muted)
                        }
                    }
                    Spacer()
                }
                .padding(.top, Space.s2)

                Hairline().padding(.top, Space.s2)
                Text("Scadenze").eyebrow().padding(.top, Space.s2)
                DeadlineCells(vehicle: vehicle) { kind in deadlineSheet = DeadlineRoute(vehicle: vehicle, kind: kind) }
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.base, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Radius.base, style: .continuous).stroke(Theme.line, lineWidth: 1))
                    .cardShadow()
                    .padding(.top, Space.s1)

                UpcomingSection(vehicles: [vehicle], attention: attention)
                    .padding(.top, Space.s4)
                    .id(Self.upcomingID)

                HStack {
                    Text("Storico").eyebrow()
                    Text(verbatim: String(vehicle.entryCount)).eyebrow()
                }
                .padding(.top, Space.s4)
                HistoryList(vehicles: [vehicle])
            }
            .padding(.horizontal, Space.s2)
            .padding(.top, Space.s2)
            .padding(.bottom, Space.s4)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: Space.s8 + Space.s2) }
        .screenBackground(glow: true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showEdit) {
            VehicleFormView(vehicle: vehicle, onDeleted: { dismiss() })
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
    }

    /// Waits for the page to finish sliding in, glides to "In arrivo", then makes it pop. Once per visit.
    @MainActor
    private func reveal(_ proxy: ScrollViewProxy) async {
        guard revealUpcoming, !revealed else { return }
        do {
            try await Task.sleep(nanoseconds: 450_000_000)
            revealed = true
            // Not flush with the top: a bit of "Scadenze" stays visible above.
            withAnimation(Motion.enabled ? .easeInOut(duration: 0.45) : nil) {
                proxy.scrollTo(Self.upcomingID, anchor: UnitPoint(x: 0.5, y: 0.08))
            }
            try await Task.sleep(nanoseconds: 480_000_000)
            attention += 1
        } catch { }   // page closed before it arrived
    }

    private var header: some View {
        HStack(spacing: Space.s2) {
            Button { dismiss() } label: { IconSquare(systemName: "chevron.left") }
                .buttonStyle(PressStyle())
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: vehicle.make).eyebrow()
                Text(verbatim: vehicle.model).font(AppFont.serif(22)).foregroundStyle(Theme.ink)
            }
            Spacer()
            Button { showEdit = true } label: { IconSquare(systemName: "slider.horizontal.3") }
                .buttonStyle(PressStyle())
        }
    }
}
