import SwiftUI
import SwiftData

// MARK: - Short message with "Annulla" (build 29)

/// One short message at a time, with an optional "Annulla". Shown by every `ToastHost` (RootView, and inside the
/// new-entry sheet, which covers RootView's own host).
final class ToastCenter: ObservableObject {
    static let shared = ToastCenter()
    struct Item: Identifiable {
        let id = UUID()
        let text: LocalizedStringKey
        let undo: (() -> Void)?
    }
    @Published var item: Item? = nil

    func show(_ text: LocalizedStringKey, undo: (() -> Void)? = nil) {
        let it = Item(text: text, undo: undo)
        withAnimation(Motion.spring) { item = it }
        let id = it.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if self.item?.id == id { withAnimation(Motion.spring) { self.item = nil } }
        }
    }

    func dismiss() { withAnimation(Motion.spring) { item = nil } }
}

/// Shows the current toast at the bottom, `bottom` points above the edge.
struct ToastHost: ViewModifier {
    @ObservedObject private var center = ToastCenter.shared
    var bottom: CGFloat

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let it = center.item {
                HStack(spacing: Space.s2) {
                    Text(it.text).font(AppFont.sans(15)).foregroundStyle(Theme.surface)
                        .lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                    if let undo = it.undo {
                        Button {
                            undo()
                            center.dismiss()
                            Haptics.tick()
                        } label: {
                            Text("Annulla").font(AppFont.sans(15, .bold)).foregroundStyle(Theme.surface)
                                .frame(minHeight: Space.s5)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, Space.s3)
                .frame(minHeight: Space.s6)
                .background(Theme.ink, in: RoundedRectangle(cornerRadius: Radius.base, style: .continuous))
                .padding(.horizontal, Space.s2)
                .padding(.bottom, bottom)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .id(it.id)
            }
        }
    }
}

extension View {
    func toastHost(bottom: CGFloat = Space.s2) -> some View { modifier(ToastHost(bottom: bottom)) }
}

// MARK: - Hold to confirm (build 29, the same feel as Cycle's payments)

/// Hold for `holdTime`: a fill rises from the bottom (linear, it shows time passing) with a winding-up ratchet;
/// when full, a "boing" and a small bounce, then `onDone`. Let go early and it drains back; nothing happens.
/// `done` keeps the fill (lighter) once confirmed.
struct HoldToConfirm: ViewModifier {
    @Environment(\.appAccent) private var accent
    var done: Bool
    var onDone: () -> Void
    @State private var progress: CGFloat = 0
    @State private var pressing = false
    @State private var completed = false
    @State private var pop = false
    @State private var buzz: Task<Void, Never>? = nil

    static let holdTime: Double = 0.7

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: Radius.base, style: .continuous)
                    .fill(accent.opacity(done ? 0.14 : 0.30))
                    .overlay(alignment: .top) {
                        Rectangle().fill(Theme.surface.opacity(done ? 0 : 0.6)).frame(height: 2)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: Radius.base, style: .continuous))
                    .scaleEffect(x: 1, y: done ? 1 : progress, anchor: .bottom)
            }
            .contentShape(Rectangle())
            .scaleEffect(pop ? 1.03 : (pressing && !done ? 0.985 : 1))
            .animation(Motion.press, value: pressing)
            .onLongPressGesture(minimumDuration: Self.holdTime, maximumDistance: 12, perform: finish, onPressingChanged: pressChanged)
            .onChange(of: done) { _, now in
                if !now {
                    completed = false
                    withAnimation(Motion.snap) { progress = 0 }
                }
            }
            .onDisappear { buzz?.cancel() }
    }

    private func pressChanged(_ down: Bool) {
        if down {
            guard !done else { return }
            completed = false
            withAnimation(Motion.press) { pressing = true }
            if Motion.enabled {
                withAnimation(.linear(duration: Self.holdTime)) { progress = 1 }
            } else {
                progress = 1
            }
            buzz?.cancel()
            buzz = Haptics.ratchet(total: Self.holdTime)
        } else {
            withAnimation(Motion.press) { pressing = false }
            buzz?.cancel()
            buzz = nil
            if !completed && !done {
                withAnimation(Motion.snap) { progress = 0 }
            }
        }
    }

    private func finish() {
        guard !done else { return }
        completed = true
        buzz?.cancel()
        buzz = nil
        Haptics.boing()
        withAnimation(Motion.bounce) { pop = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(Motion.bounce) { pop = false }
        }
        onDone()
    }
}

extension View {
    func holdToConfirm(done: Bool = false, onDone: @escaping () -> Void) -> some View {
        modifier(HoldToConfirm(done: done, onDone: onDone))
    }
}

// MARK: - Garage "In arrivo" row for a routine item

/// Name, due date and days like every "In arrivo" row, plus a ring on the right. Hold the row to log it; once done
/// the ring becomes a tick (tap it to take the entry back) and the row stays tinted until the screen is left.
/// The oil row also has "Va bene": the level was fine, so the month restarts with nothing written in the history.
struct RoutineRow: View {
    @Environment(\.appAccent) private var accent
    @AppStorage("language") private var language = "it"
    let item: UpcomingItem
    var showVehicle: Bool = false
    var done: Bool
    var onDone: () -> Void
    var onUndo: () -> Void
    var onOK: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: Space.s2) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: item.title).font(AppFont.serif(17)).foregroundStyle(Theme.ink)
                if showVehicle {
                    Text(verbatim: item.vehicleName).font(AppFont.sans(13)).foregroundStyle(Theme.muted)
                }
                if done {
                    Text(item.routineKey == Routine.tyres ? "Gonfiate oggi" : "Rabboccato oggi")
                        .font(AppFont.sans(13)).foregroundStyle(accent)
                } else {
                    Text(verbatim: item.subtitle).font(AppFont.sans(13)).foregroundStyle(Theme.muted)
                    if let ok = onOK {
                        Button(action: ok) {
                            Text("Va bene").font(AppFont.sans(13, .semibold)).foregroundStyle(Theme.ink)
                                .padding(.horizontal, Space.s2)
                                .frame(height: Space.s4)
                                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.base, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: Radius.base, style: .continuous).stroke(Theme.line, lineWidth: 1))
                                .frame(minHeight: Space.s5)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .padding(.top, 2)
                    }
                }
            }
            Spacer()
            if !done, let d = item.days {
                Text(verbatim: d < 0 ? Loc.tr("Scaduta", language) : "\(d) \(Loc.tr("gg", language))")
                    .font(AppFont.serif(17)).foregroundStyle(Theme.ink).monospacedDigit()
            }
            mark
        }
        .padding(.vertical, Space.s2)
        .padding(.horizontal, Space.s2)
        .holdToConfirm(done: done, onDone: onDone)
        .padding(.horizontal, -Space.s2)
        .overlay(alignment: .top) { Hairline() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: done ? Text("Annulla") : Text("Segna come fatto")) { done ? onUndo() : onDone() }
    }

    @ViewBuilder
    private var mark: some View {
        if done {
            Button(action: onUndo) {
                ZStack {
                    Circle().fill(accent)
                    Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.surface)
                }
                .frame(width: Space.s4, height: Space.s4)
                .frame(width: Space.s5 + 4, height: Space.s5 + 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .transition(.scale.combined(with: .opacity))
            .accessibilityLabel(Text("Annulla"))
        } else {
            Circle()
                .stroke(Theme.muted.opacity(0.45), lineWidth: 2)
                .frame(width: Space.s4, height: Space.s4)
                .frame(width: Space.s5 + 4, height: Space.s5 + 4)
        }
    }
}

// MARK: - Quick buttons under the new-entry tiles

/// "Gomme gonfiate" / "Olio aggiunto": hold to log for today at the current km, with "Annulla" in a toast.
/// A plain tap does nothing, so nothing is logged by accident.
struct RoutineQuickRow: View {
    @Environment(\.modelContext) private var context
    let vehicle: Vehicle

    var body: some View {
        HStack(spacing: Space.s2) {
            button(Routine.tyres, symbol: "circle.dashed", title: "Gomme gonfiate", toast: "Gonfiaggio registrato")
            button(Routine.oil, symbol: "drop", title: "Olio aggiunto", toast: "Rabbocco registrato")
        }
    }

    private func button(_ key: String, symbol: String, title: LocalizedStringKey, toast: LocalizedStringKey) -> some View {
        QuickHoldButton(symbol: symbol, title: title) {
            let entry = Routine.log(key, vehicle: vehicle, context: context)
            ToastCenter.shared.show(toast) { Routine.undo(entry, context: context) }
        }
    }
}

private struct QuickHoldButton: View {
    @Environment(\.appAccent) private var accent
    let symbol: String
    let title: LocalizedStringKey
    let onDone: () -> Void
    /// Bumped after each log so the fill drains again.
    @State private var round = 0

    var body: some View {
        HStack(spacing: Space.s1) {
            Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(accent)
            Text(title).font(AppFont.sans(15, .semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Space.s6)
        // The fill sits between the label and the white button face.
        .holdToConfirm {
            onDone()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { round += 1 }
        }
        .id(round)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Radius.base, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.base, style: .continuous).stroke(Theme.line, lineWidth: 1))
        .cardShadow()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onDone() }
    }
}
