import SwiftUI
import SwiftData

/// "In arrivo" (build 32: on the vehicle page, before that in the Garage tab): what is due within 30 days or
/// already overdue, plus the routine items (tyres, oil) from their due day, held down here to log them.
struct UpcomingSection: View {
    @Environment(\.locale) private var locale
    @Environment(\.appAccent) private var accent
    @Environment(\.modelContext) private var context
    @AppStorage("language") private var language = "it"
    let vehicles: [Vehicle]
    /// Bumped by the page to draw attention to the list: a small swell and an accent glow that fades.
    var attention: Int = 0
    /// Routine items logged on this visit: they stay in the list, ticked, until the page is left (item, entry).
    @State private var justDone: [DoneRoutine] = []
    /// Bumped on every data change: "Va bene" is kept in UserDefaults, which SwiftUI does not watch.
    @State private var refresh = 0
    @State private var swell = false
    @State private var glow = false

    var body: some View {
        list
            .background {
                RoundedRectangle(cornerRadius: Radius.base, style: .continuous)
                    .fill(accent.opacity(glow ? 0.16 : 0))
                    .padding(-Space.s1)
            }
            .scaleEffect(swell ? 1.04 : 1)
            .onChange(of: attention) { _, _ in callAttention() }
            .onDisappear { justDone.removeAll() }
            .onReceive(NotificationCenter.default.publisher(for: .dataChanged)) { _ in
                refresh += 1
                // The history is on the same page: an entry deleted there must not stay ticked here.
                justDone.removeAll { gone($0.entry) }
            }
    }

    private func gone(_ e: MaintenanceEntry) -> Bool { e.isDeleted || e.modelContext == nil }

    /// The swell follows `Motion` (none with animations off); the glow is only a fade, so it always shows.
    private func callAttention() {
        withAnimation(.easeOut(duration: 0.15)) { glow = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            withAnimation(.easeOut(duration: 0.9)) { glow = false }
        }
        guard Motion.enabled else { return }
        withAnimation(Motion.bounce) { swell = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(Motion.bounce) { swell = false }
        }
    }

    @ViewBuilder
    private var list: some View {
        let _ = refresh
        // A vehicle just deleted (or replaced by a restored backup) must not be read any more: that crashes.
        let live = vehicles.filter { !$0.isDeleted && $0.modelContext != nil }
        let doneIDs = Set(justDone.map { $0.item.id })
        let items = Upcoming.dueSoon(Upcoming.items(for: live, lang: language)).filter { !doneIDs.contains($0.id) }
        if !live.isEmpty {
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

    /// Held down: logs the routine job for today and keeps the row, ticked, until the page is left.
    private func logRoutine(_ it: UpcomingItem, _ key: String) {
        guard let v = vehicle(for: it) else { return }
        let entry = Routine.log(key, vehicle: v, context: context)
        withAnimation(Motion.spring) { justDone.append(DoneRoutine(item: it, entry: entry)) }
    }

    /// The tick tapped: the entry is taken back and the row is due again.
    private func undo(_ id: String) {
        guard let i = justDone.firstIndex(where: { $0.item.id == id }) else { return }
        let d = justDone[i]
        withAnimation(Motion.spring) { _ = justDone.remove(at: i) }
        if !gone(d.entry) { Routine.undo(d.entry, context: context) }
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

/// A routine item logged on this visit to the page (see `UpcomingSection.justDone`).
struct DoneRoutine: Identifiable {
    let item: UpcomingItem
    let entry: MaintenanceEntry
    var id: String { item.id }
}
