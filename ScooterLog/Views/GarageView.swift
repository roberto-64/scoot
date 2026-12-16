import SwiftUI
import SwiftData

struct GarageView: View {
    @Environment(\.locale) private var locale
    @Environment(\.appAccent) private var accent
    @AppStorage("language") private var language = "it"
    @Query(sort: \Vehicle.createdAt) private var vehicles: [Vehicle]
    @State private var showNew = false
    @State private var deadlineSheet: DeadlineRoute? = nil
    @Environment(\.modelContext) private var context
    /// Routine items logged on this visit: they stay in the list, ticked, until the screen is left (item, entry).
    @State private var justDone: [DoneRoutine] = []
    /// Bumped on every data change: "Va bene" is kept in UserDefaults, which SwiftUI does not watch.
    @State private var refresh = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s3) {
                    HStack {
                        Text("Il mio garage").font(AppFont.serif(32)).foregroundStyle(Theme.ink)
                        Spacer()
                        Button { showNew = true } label: { IconSquare(systemName: "plus", filled: true) }
                            .buttonStyle(PressStyle())
                    }
                    .cascadeIn(0)
                    if vehicles.isEmpty {
                        Text("Nessun veicolo. Tocca + per aggiungerne uno.")
                            .font(AppFont.sans(15)).foregroundStyle(Theme.muted)
                            .cascadeIn(1)
                    }
                    ForEach(vehicles) { v in garageCard(v).cascadeIn(1) }
                    upcomingSection.cascadeIn(2)
                }
                .background(TabTapHelper(tab: .garage))
                .padding(.horizontal, Space.s2)
                .padding(.top, Space.s2)
            }
            .safeAreaInset(edge: .bottom) { Color.clear.frame(height: Space.s8 + Space.s2) }
            .screenBackground(glow: true)
            .onDisappear { justDone.removeAll() }
            .onReceive(NotificationCenter.default.publisher(for: .dataChanged)) { _ in refresh += 1 }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showNew) {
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
        }
    }

    private func garageCard(_ v: Vehicle) -> some View {
        VStack(spacing: 0) {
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
                        Spacer()
                        Text(verbatim: String(v.year)).font(AppFont.sans(15)).foregroundStyle(Theme.muted)
                    }
                }
                .padding(Space.s2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            Hairline()
            DeadlineCells(vehicle: v) { kind in deadlineSheet = DeadlineRoute(vehicle: v, kind: kind) }
        }
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.base, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.base, style: .continuous).stroke(Theme.line, lineWidth: 1))
        .cardShadow()
    }

    @ViewBuilder
    private var upcomingSection: some View {
        let _ = refresh
        let doneIDs = Set(justDone.map { $0.item.id })
        let items = Upcoming.dueSoon(Upcoming.items(for: vehicles, lang: language)).filter { !doneIDs.contains($0.id) }
        if !vehicles.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Space.s1) {
                    Text("In arrivo").eyebrow()
                    Text("entro 30 giorni").eyebrow()
                }
                .padding(.bottom, Space.s1)
                ForEach(justDone) { d in
                    RoutineRow(item: d.item, showVehicle: vehicles.count > 1, done: true,
                               onDone: {}, onUndo: { undo(d.item.id) })
                }
                if items.isEmpty && justDone.isEmpty {
                    Text("Niente in scadenza nei prossimi 30 giorni.")
                        .font(AppFont.sans(15)).foregroundStyle(Theme.muted)
                        .padding(.vertical, Space.s2)
                        .overlay(alignment: .top) { Hairline() }
                }
                ForEach(items) { it in
                    if let key = it.routineKey {
                        RoutineRow(item: it, showVehicle: vehicles.count > 1, done: false,
                                   onDone: { logRoutine(it, key) }, onUndo: {},
                                   onOK: key == Routine.oil ? { markOK(it, key) } : nil)
                    } else {
                    HStack(alignment: .top, spacing: Space.s2) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: Space.s1) {
                                Text(verbatim: it.title).font(AppFont.serif(17)).foregroundStyle(Theme.ink)
                                if it.isPiaggio { piaggioBadge }
                            }
                            if vehicles.count > 1 {
                                Text(verbatim: it.vehicleName).font(AppFont.sans(13)).foregroundStyle(Theme.muted)
                            }
                            Text(verbatim: it.subtitle).font(AppFont.sans(13)).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        countdown(it)
                    }
                    .padding(.vertical, Space.s2)
                    .overlay(alignment: .top) { Hairline() }
                    }
                }
            }
            .animation(Motion.spring, value: justDone.map { $0.item.id })
        }
    }

    private func vehicle(for it: UpcomingItem) -> Vehicle? {
        vehicles.first { $0.uid.uuidString == it.vehicleUID }
    }

    /// Held down: logs the routine job for today and keeps the row, ticked, until the screen is left.
    private func logRoutine(_ it: UpcomingItem, _ key: String) {
        guard let v = vehicle(for: it) else { return }
        let entry = Routine.log(key, vehicle: v, context: context)
        withAnimation(Motion.spring) { justDone.append(DoneRoutine(item: it, entry: entry)) }
    }

    /// The tick tapped: the entry is taken back and the row is due again.
    private func undo(_ id: String) {
        guard let i = justDone.firstIndex(where: { $0.item.id == id }) else { return }
        let d = justDone[i]
        withAnimation(Motion.spring) { justDone.remove(at: i) }
        Routine.undo(d.entry, context: context)
        Haptics.tick()
    }

    /// "Va bene" on the oil row: the level was fine. The month restarts; nothing goes in the history.
    private func markOK(_ it: UpcomingItem, _ key: String) {
        guard let v = vehicle(for: it) else { return }
        let before = Routine.okDate(v, key)
        Routine.setOK(v, key, Date())
        Haptics.tick()
        ToastCenter.shared.show("Olio a posto: ricontrolla tra un mese") { Routine.setOK(v, key, before) }
    }

    /// Small tag for maintenance whose interval comes from the official Piaggio schedule.
    private var piaggioBadge: some View {
        Text(verbatim: "PIAGGIO")
            .font(AppFont.sans(11, .semibold)).tracking(0.5)
            .foregroundStyle(accent)
            .padding(.horizontal, Space.s1).frame(height: Space.s3)
            .background(accent.opacity(0.14), in: RoundedRectangle(cornerRadius: Radius.base, style: .continuous))
    }

    @ViewBuilder
    private func countdown(_ it: UpcomingItem) -> some View {
        if let d = it.days {
            Text(verbatim: d < 0 ? Loc.tr("Scaduta", language) : "\(d) \(Loc.tr("gg", language))")
                .font(AppFont.serif(17)).foregroundStyle(Theme.ink).monospacedDigit()
        } else if let k = it.kmLeft {
            Text(verbatim: k <= 0 ? Loc.tr("Scaduta", language) : "\(k.grouped(locale)) km")
                .font(AppFont.serif(17)).foregroundStyle(Theme.ink).monospacedDigit()
        }
    }
}

/// A routine item logged on this visit to Garage (see `GarageView.justDone`).
struct DoneRoutine: Identifiable {
    let item: UpcomingItem
    let entry: MaintenanceEntry
    var id: String { item.id }
}
