import BackgroundTasks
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

extension RefreshRequestOutcome {
    /// The outcome for a submit that threw, in short plain words. The three errors BGTaskScheduler documents get
    /// their own sentence, because their system text is "The operation could not be completed" and a code.
    static func refused(by error: Error) -> RefreshRequestOutcome {
        if let schedulerError = error as? BGTaskScheduler.Error {
            switch schedulerError.code {
            case .unavailable:
                return .refused("iOS says background refresh is not available for Birdi.")
            case .tooManyPendingTaskRequests:
                return .refused("iOS says too many refresh requests are already waiting.")
            case .notPermitted:
                return .refused("iOS did not permit this request. Birdi's refresh name may not be allowed.")
            @unknown default:
                break
            }
        }
        return .refused(RefreshRequestStamp.cleanError(error.localizedDescription))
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
    /// The last request Birdi sent to iOS for a background refresh, kept apart from the trigger times.
    static let requestKey = "birdi.refreshLog.request.v1"

    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    func record(_ reason: ResyncReason, at date: Date) {
        var stored = defaults.dictionary(forKey: Self.defaultsKey) ?? [:]
        stored[reason.rawValue] = date.timeIntervalSince1970
        defaults.set(stored, forKey: Self.defaultsKey)
    }

    /// Keeps the last request Birdi sent to iOS: when it asked, the earliest start it asked for, and the answer.
    /// A time that is not a finite positive number is stored as none, and the error text is cleaned and cut short.
    func recordRequest(asked: Date, earliestStart: Date?, outcome: RefreshRequestOutcome) {
        guard let askedEpoch = Self.validEpoch(asked.timeIntervalSince1970) else { return }
        var stored: [String: Any] = ["at": askedEpoch]
        if let earliest = earliestStart.flatMap({ Self.validEpoch($0.timeIntervalSince1970) }) {
            stored["earliest"] = earliest
        }
        switch outcome {
        case .accepted:
            stored["accepted"] = true
        case .refused(let text):
            stored["accepted"] = false
            stored["error"] = RefreshRequestStamp.cleanError(text)
        }
        defaults.set(stored, forKey: Self.requestKey)
    }

    /// The last request Birdi sent to iOS, or nil when it never sent one or the stored value has the wrong shape.
    func lastRequest() -> RefreshRequestStamp? {
        guard
            let stored = defaults.dictionary(forKey: Self.requestKey),
            let askedEpoch = (stored["at"] as? Double).flatMap(Self.validEpoch),
            let accepted = stored["accepted"] as? Bool
        else { return nil }
        let earliest = (stored["earliest"] as? Double).flatMap(Self.validEpoch).map { Date(timeIntervalSince1970: $0) }
        let outcome: RefreshRequestOutcome
        if accepted {
            outcome = .accepted
        } else if let text = stored["error"] as? String {
            outcome = .refused(RefreshRequestStamp.cleanError(text))
        } else {
            outcome = .refused("unknown error")
        }
        return RefreshRequestStamp(
            askedAt: Date(timeIntervalSince1970: askedEpoch), earliestStart: earliest, outcome: outcome)
    }

    private static func validEpoch(_ epoch: Double) -> Double? {
        epoch.isFinite && epoch > 0 ? epoch : nil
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
