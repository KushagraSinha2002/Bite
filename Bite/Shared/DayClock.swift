import Foundation
import Observation
import UIKit

/// The current calendar day, for screens whose "Today" must roll over (Home and Diary).
///
/// ``today`` changes at midnight, after significant time changes such as a time-zone or
/// daylight-saving change, and when the app returns to the foreground after a day away.
/// Screens restart their store streams when it changes, with `.task(id: dayClock.today)`.
@Observable
final class DayClock {
    /// Local midnight at the start of the current day.
    private(set) var today: Date

    @ObservationIgnored private let calendar: () -> Calendar
    @ObservationIgnored private let now: () -> Date

    init(calendar: @escaping () -> Calendar = { .autoupdatingCurrent }, now: @escaping () -> Date = { .now }) {
        self.calendar = calendar
        self.now = now
        today = calendar().startOfDay(for: now())
    }

    /// Rereads the day; ``today`` only changes when the day did.
    func refresh() {
        let start = calendar().startOfDay(for: now())
        if start != today {
            today = start
        }
    }

    /// Listens for day and time changes until the calling task is cancelled. Call from `.task`.
    func run() async {
        let names: [Notification.Name] = [
            .NSCalendarDayChanged,
            .NSSystemTimeZoneDidChange,
            UIApplication.significantTimeChangeNotification,
            UIApplication.willEnterForegroundNotification,
        ]
        let center = NotificationCenter.default
        let observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.refresh() }
            }
        }
        defer { observers.forEach(center.removeObserver) }
        refresh()
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(3600))
        }
    }
}
