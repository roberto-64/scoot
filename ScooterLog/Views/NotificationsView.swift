import SwiftUI
import UIKit

/// Settings › Notifiche (build 34): one main switch and one per kind of notification.
/// The kinds keep their own setting while the main switch is off. Switching a recap's notification off does
/// not switch the recap off: it still opens by itself (`RootView.checkRecap`, `checkYear`).
/// The reminder to export a backup is not here: it has its own control in Backup dei dati.
struct NotificationsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("alerts") private var alerts = true
    @AppStorage(NotifyKind.deadlines.key) private var deadlines = true
    @AppStorage(NotifyKind.maintenance.key) private var maintenance = true
    @AppStorage(NotifyKind.routine.key) private var routine = true
    @AppStorage(NotifyKind.month.key) private var month = true
    @AppStorage(NotifyKind.year.key) private var year = true
    /// iOS itself is blocking Scoot's notifications, whatever the switches say.
    @State private var blocked = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s3) {
                BackHeader(title: "Notifiche")
                if blocked { blockedCard }
                row("Notifiche", "Accende o spegne tutte quelle qui sotto", $alerts)
                    .opacity(blocked ? 0.4 : 1)
                    .disabled(blocked)
                kinds
                Text("Il promemoria per esportare il backup si regola in Backup dei dati.").eyebrow()
            }
            .padding(.horizontal, Space.s2)
            .padding(.top, Space.s2)
            .padding(.bottom, Space.s4)
        }
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: Space.s8 + Space.s2) }
        .screenBackground()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { refresh() }
        // Back from the iPhone's settings, or from the system's own question.
        .onChange(of: scenePhase) { _, p in if p == .active { refresh() } }
    }

    private var kinds: some View {
        let usable = alerts && !blocked
        return VStack(alignment: .leading, spacing: Space.s2) {
            SectionTitle(title: "Quali")
            VStack(spacing: Space.s2) {
                Hairline()
                row("Scadenze", "Assicurazione, bollo e revisione, nei giorni prima", $deadlines)
                Hairline()
                row("Manutenzione", "30, 7 e 1 giorno prima di un lavoro", $maintenance)
                Hairline()
                row("Gomme e olio", "Il sabato in cui toccano", $routine)
                Hairline()
                row("Riepilogo mensile", "Il 1° del mese, quando è pronto", $month)
                Hairline()
                row("Riepilogo dell’anno", "Il 1° gennaio, al posto di quello mensile", $year)
                Hairline()
            }
            .opacity(usable ? 1 : 0.4)
            .disabled(!usable)
        }
    }

    private func row(_ title: LocalizedStringKey, _ detail: LocalizedStringKey, _ on: Binding<Bool>) -> some View {
        Toggle(isOn: on) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(AppFont.sans(17)).foregroundStyle(Theme.ink)
                Text(detail).font(AppFont.sans(13)).foregroundStyle(Theme.muted)
            }
        }
        .toggleStyle(AccentToggleStyle())
    }

    private var blockedCard: some View {
        VStack(alignment: .leading, spacing: Space.s2) {
            Text("Bloccate da iOS").font(AppFont.serif(17)).foregroundStyle(Theme.ink)
            Text("Scoot non ha il permesso di mandare notifiche. Puoi darlo nelle impostazioni dell’iPhone.").eyebrow()
            PrimaryButton(title: "Apri Impostazioni") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: Space.s2)
    }

    private func refresh() {
        Notifier.checkBlocked { blocked = $0 }
    }
}
