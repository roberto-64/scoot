import Foundation
import SwiftData

/// Routine items (build 29): tyre inflation and oil top-up. They are ordinary maintenance jobs in the catalogue
/// (so they can also be logged, or back-dated, through Manutenzione), but they behave differently in "In arrivo":
/// - Due one month after the last time, moved to the first Saturday on or after that day (the user does these on
///   weekends). Never logged yet: due today.
/// - Shown in "In arrivo" (vehicle page) only from their due day, held down there to log them.
/// - Named in the Home status line from their due day (build 32), never counted as deadlines, and notified once, at
///   9:00 on the due Saturday.
/// - "Va bene" (oil only): the level was fine. It restarts the month without writing anything in the history; the
///   date is kept in UserDefaults (`routineOK.<vehicle>.<job>`), so it is not part of backups (harmless).
enum Routine {
    static let tyres = "tyre_air"
    static let oil = "oil_topup"
    static let keys = [tyres, oil]

    static func isRoutine(_ key: String) -> Bool { keys.contains(key) }

    private static func okKey(_ v: Vehicle, _ key: String) -> String { "routineOK.\(v.uid.uuidString).\(key)" }

    /// The "Va bene" date, if any.
    static func okDate(_ v: Vehicle, _ key: String) -> Date? {
        let t = UserDefaults.standard.double(forKey: okKey(v, key))
        return t > 0 ? Date(timeIntervalSince1970: t) : nil
    }

    static func setOK(_ v: Vehicle, _ key: String, _ date: Date?) {
        if let d = date {
            UserDefaults.standard.set(d.timeIntervalSince1970, forKey: okKey(v, key))
        } else {
            UserDefaults.standard.removeObject(forKey: okKey(v, key))
        }
        DataSignal.fire()
    }

    /// The latest time the job was logged (any maintenance entry carrying it) or marked "Va bene".
    static func lastDone(_ v: Vehicle, _ key: String) -> Date? {
        let logged = v.maintenance.filter { m in m.jobs.contains { $0.jobKey == key } }.map { $0.date }.max()
        let ok = okDate(v, key)
        switch (logged, ok) {
        case let (a?, b?): return max(a, b)
        case let (a?, nil): return a
        case let (nil, b?): return b
        default: return nil
        }
    }

    /// First Saturday on or after `date` (the day itself if it is a Saturday), at the start of the day.
    static func saturdayOnOrAfter(_ date: Date) -> Date {
        let c = Calendar.current
        let day = c.startOfDay(for: date)
        let weekday = c.component(.weekday, from: day)   // 1 = Sunday ... 7 = Saturday
        return day.addingDays((7 - weekday + 7) % 7)
    }

    /// Due date: one month after the last time, moved to the first Saturday on or after it. Never done: today.
    static func dueDate(_ v: Vehicle, _ key: String, now: Date = Date()) -> Date {
        guard let last = lastDone(v, key) else { return Calendar.current.startOfDay(for: now) }
        return saturdayOnOrAfter(last.addingMonths(1))
    }

    /// Logs the job now, as a one-job maintenance entry with no price and no odometer (build 30: just date and time).
    /// Returns the entry so it can be taken back.
    @discardableResult
    static func log(_ key: String, vehicle v: Vehicle, context: ModelContext, date: Date = Date()) -> MaintenanceEntry {
        let entry = MaintenanceEntry(date: date, odometer: 0, workshop: "", note: "")
        context.insert(entry)
        entry.vehicle = v
        let job = MaintenanceJob(jobKey: key, customName: "", categoryKey: Catalog.job(key)?.category ?? "oil",
                                 unitPrice: 0, quantity: 1, ruleKm: 0, ruleMonths: 1)
        context.insert(job)
        job.entry = entry
        try? context.save()
        DataSignal.fire()
        return entry
    }

    /// One time (build 30): entries made with build 29 stored a km reading. Routine entries now keep no km, so
    /// those readings are cleared from entries whose only jobs are routine ones.
    static func clearOldKm(_ vehicles: [Vehicle], context: ModelContext) {
        let flag = "routineKmCleared"
        guard !UserDefaults.standard.bool(forKey: flag) else { return }
        var changed = false
        for v in vehicles {
            for m in v.maintenance where m.odometer > 0 && !m.jobs.isEmpty && m.jobs.allSatisfy({ isRoutine($0.jobKey) }) {
                m.odometer = 0
                changed = true
            }
        }
        if changed { try? context.save(); DataSignal.fire() }
        UserDefaults.standard.set(true, forKey: flag)
    }

    /// Takes back an entry made by `log`.
    static func undo(_ entry: MaintenanceEntry, context: ModelContext) {
        context.delete(entry)
        try? context.save()
        DataSignal.fire()
    }
}
