import BirdiCore
import Foundation

extension ResyncReason {
    /// The trigger in plain words, for the Background refresh block of Previews and tests. The switch is
    /// exhaustive, so a new reason cannot ship without words.
    var plainWords: String {
        switch self {
        case .launch: "Birdi opening"
        case .foreground: "Birdi coming to the front"
        case .edit: "an alarm change"
        case .timeZoneChange: "a time zone change"
        case .dayChange: "a new day"
        case .backgroundRefresh: "a background refresh"
        case .authorizationChange: "an alarm permission change"
        case .settingsChange: "a settings change"
        case .alarmEvent: "an alarm event"
        }
    }
}

/// When each resync trigger last ran, kept in UserDefaults so it survives a relaunch (SCHED-03, SCHED-04).
///
/// It exists to answer two questions on a real phone: does iOS ever run Birdi's background refresh, and does
/// iOS ever tell a running Birdi that the time zone changed. It records a reason and a time and nothing else.
/// Reading is defensive: a value of the wrong shape, a reason name Birdi does not know and a time that is not a
/// positive number each count as none (T-01-36 style).
@MainActor
final class RefreshLog {
    static let defaultsKey = "birdi.refreshLog.v1"

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    func record(_ reason: ResyncReason, at date: Date) {
        var stored = defaults.dictionary(forKey: Self.defaultsKey) ?? [:]
        stored[reason.rawValue] = date.timeIntervalSince1970
        defaults.set(stored, forKey: Self.defaultsKey)
    }

    /// When this trigger last ran, or nil when it never did.
    func lastRun(of reason: ResyncReason) -> Date? {
        entries()[reason]
    }

    /// The newest trigger across all reasons, or nil when none was recorded.
    func latest() -> (reason: ResyncReason, at: Date)? {
        entries().max { $0.value < $1.value }.map { (reason: $0.key, at: $0.value) }
    }

    private func entries() -> [ResyncReason: Date] {
        guard let stored = defaults.dictionary(forKey: Self.defaultsKey) else { return [:] }
        var result: [ResyncReason: Date] = [:]
        for (name, value) in stored {
            guard
                let reason = ResyncReason(rawValue: name),
                let epoch = value as? Double,
                epoch.isFinite, epoch > 0
            else { continue }
            result[reason] = Date(timeIntervalSince1970: epoch)
        }
        return result
    }
}
