import Foundation
import UserNotifications

struct PlannedNotification {
    let id: String
    let title: String
    let body: String
    let fire: Date
}

/// The kinds of notification, each with its own switch in Settings › Notifiche. All on until switched off.
enum NotifyKind: String, CaseIterable {
    case deadlines, maintenance, routine, month, year

    /// UserDefaults key of its switch, e.g. "notifyDeadlines". No dots: `@AppStorage` misses changes to dotted keys.
    var key: String { "notify" + rawValue.capitalized }
    var isOn: Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
}

/// The recap a notification is about: opened straight away when it is tapped (see `RootView.takeRecapRoute`).
enum RecapRoute: Equatable {
    case month(Date)
    case year(Int)

    /// Notification id: "sl.recap.2026-12" or "sl.year.2026".
    var id: String {
        switch self {
        case .month(let m): return "\(Notifier.prefix)recap.\(RecapKey.string(m))"
        case .year(let y): return "\(Notifier.prefix)year.\(y)"
        }
    }

    init?(id: String) {
        let monthPrefix = Notifier.prefix + "recap.", yearPrefix = Notifier.prefix + "year."
        if id.hasPrefix(monthPrefix) {
            let parts = id.dropFirst(monthPrefix.count).split(separator: "-").compactMap { Int($0) }
            guard parts.count == 2,
                  let m = Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: 1)) else { return nil }
            self = .month(m)
        } else if id.hasPrefix(yearPrefix), let y = Int(id.dropFirst(yearPrefix.count)) {
            self = .year(y)
        } else {
            return nil
        }
    }
}

/// Receives the taps on notifications. Set at launch, so a tap that starts the app is not lost.
final class NotificationTap: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationTap()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
           let route = RecapRoute(id: response.notification.request.identifier) {
            DispatchQueue.main.async { QuickRoute.shared.recap = route }
        }
        completionHandler()
    }
}

enum Notifier {
    static let prefix = "sl."

    /// Asks for permission if iOS has never asked (it does so once per installation), then calls `granted`.
    static func requestAuthorization(granted: @escaping () -> Void = {}) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { s in
            guard s.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
                if ok { DispatchQueue.main.async { granted() } }
            }
        }
    }

    /// Whether iOS is blocking Scoot's notifications.
    static func checkBlocked(_ done: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { s in
            let denied = s.authorizationStatus == .denied
            DispatchQueue.main.async { done(denied) }
        }
    }

    /// Takes a recap's notification off the lock screen once that recap has been seen.
    static func clear(_ route: RecapRoute) {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [route.id])
    }

    /// The recap to announce on the 1st of a month, if any: never two on the same day. On 1 January it is the year's;
    /// December's takes its place when the year was already watched on the 31st or has its switch off.
    /// `first` is the first day of a month.
    static func recapDue(on first: Date, vehicles: [Vehicle], perDay: [Date: Double],
                         recapSeen: String, yearSeen: Int) -> RecapRoute? {
        let cal = Calendar.current
        if cal.component(.month, from: first) == 1, NotifyKind.year.isOn {
            let year = cal.component(.year, from: first) - 1
            if year >= cal.component(.year, from: RecapStart.date), yearSeen < year,
               YearSummary.years(vehicles).contains(year) { return .year(year) }
        }
        let month = first.addingMonths(-1)
        guard NotifyKind.month.isOn, recapSeen != RecapKey.string(month),
              MonthRecap.hasData(vehicles: vehicles, month: month, perDay: perDay) else { return nil }
        return .month(month)
    }

    /// "Il tuo dicembre con Filippo è pronto!", "Il tuo 2026 con Filippo è pronto!"
    private static func recapTitle(_ route: RecapRoute, vehicles: [Vehicle], lang: String) -> String {
        let what: String
        switch route {
        case .month(let m): what = RecapText.monthName(m, Loc.locale(lang))
        case .year(let y): what = String(y)
        }
        if let name = RecapText.vehicleName(vehicles) {
            return String(format: Loc.tr("Il tuo %@ con %@ è pronto!", lang), what, name)
        }
        return String(format: Loc.tr("Il tuo %@ è pronto!", lang), what)
    }

    private static func nineAM(on day: Date) -> Date? {
        Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: day)
    }

    private static func body(daysLeft: Int, lang: String) -> String {
        if daysLeft <= 0 { return Loc.tr("Scade oggi", lang) }
        if daysLeft == 1 { return Loc.tr("Scade domani", lang) }
        return String(format: Loc.tr("Scade tra %ld giorni", lang), daysLeft)
    }

    /// Plans everything on the main thread (SwiftData objects), then hands plain values to the system.
    static func reschedule(vehicles: [Vehicle], lang: String, enabled: Bool, backupReminder: Date?,
                           recapSeen: String, yearSeen: Int) {
        let now = Date()
        var planned: [PlannedNotification] = []

        if enabled {
            for v in vehicles {
                for d in v.deadlines where d.alertsOn && NotifyKind.deadlines.isOn {
                    for off in d.kind.alertOffsets {
                        guard let fire = nineAM(on: d.dueDate.addingDays(-off)), fire > now else { continue }
                        planned.append(PlannedNotification(
                            id: "\(prefix)dl.\(v.uid).\(d.kindRaw).\(off)",
                            title: "\(v.displayName): \(Loc.tr(d.kind.title, lang))",
                            body: body(daysLeft: off, lang: lang), fire: fire))
                    }
                }
            }
            for item in Upcoming.items(for: vehicles, lang: lang, now: now) where !item.isDeadline {
                guard let due = item.dueDate,
                      (item.routineKey != nil ? NotifyKind.routine : NotifyKind.maintenance).isOn else { continue }
                // Routine items (monthly): one reminder, at 9:00 on the due Saturday.
                for off in (item.routineKey != nil ? [0] : [30, 7, 1]) {
                    guard let fire = nineAM(on: due.addingDays(-off)), fire > now else { continue }
                    planned.append(PlannedNotification(
                        id: "\(prefix)sv.\(item.id).\(off)",
                        title: "\(item.vehicleName): \(item.title)",
                        body: body(daysLeft: off, lang: lang), fire: fire))
                }
            }
            // Recaps: this month's 1st (while it is still before 9:00) and the next one. Planned again at every
            // change, so an opened recap or a month left empty sends nothing. Title only (the user's choice).
            let perDay = KmStats.perDay(vehicles, since: RecapStart.date)
            for first in [now.startOfMonth, now.startOfMonth.addingMonths(1)] {
                guard let fire = nineAM(on: first), fire > now,
                      let route = recapDue(on: first, vehicles: vehicles, perDay: perDay,
                                           recapSeen: recapSeen, yearSeen: yearSeen) else { continue }
                planned.append(PlannedNotification(
                    id: route.id, title: recapTitle(route, vehicles: vehicles, lang: lang), body: "", fire: fire))
            }
        }
        if let b = backupReminder, b > now {
            planned.append(PlannedNotification(
                id: "\(prefix)backup",
                title: Loc.tr("Backup dei dati", lang),
                body: Loc.tr("È ora di salvare una copia del backup su iCloud Drive.", lang),
                fire: b))
        }
        planned.sort { $0.fire < $1.fire }
        let limited = Array(planned.prefix(60))

        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { reqs in
            let old = reqs.map { $0.identifier }.filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old)
            for p in limited {
                let content = UNMutableNotificationContent()
                content.title = p.title
                content.body = p.body
                content.sound = .default
                let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: p.fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
                center.add(UNNotificationRequest(identifier: p.id, content: content, trigger: trigger))
            }
        }
    }
}
