import Foundation

// Pure alarm-action rules (ACT-01, D-01, D-02). Nothing here reads `Date()` or the current time
// zone: `now` and `calendar` are always inputs.

/// Whether Skip Next may be applied to `spec` right now.
///
/// The model stores one `skippedOccurrence`, so only one skip is pending per alarm: Skip Next is
/// unavailable until the pending skip has passed (`<= now`) or been undone.
public func canSkipNext(_ spec: AlarmSpec, now: Date) -> Bool {
    guard spec.isEnabled else { return false }
    guard let skipped = spec.skippedOccurrence else { return true }
    return skipped <= now
}

/// Skip the next occurrence of `spec` (ACT-01).
///
/// - Repeating alarm: `skippedOccurrence` becomes the next primary fire date after `now`, so
///   `desiredOccurrences` omits that one occurrence and keeps every later one.
/// - One-time alarm: the alarm is disabled instead, with no skip recorded.
/// - When `canSkipNext` is false the spec is returned unchanged.
public func skipNext(_ spec: AlarmSpec, now: Date, calendar: Calendar) -> AlarmSpec {
    guard canSkipNext(spec, now: now) else { return spec }

    var result = spec
    if spec.isOneTime {
        result.isEnabled = false
        result.skippedOccurrence = nil
        return result
    }

    // An expired skip must not hide the next occurrence from the search below.
    var candidate = spec
    candidate.skippedOccurrence = nil
    let end = windowEnd(from: now, policy: .standard, calendar: calendar)
    guard let next = primaryOccurrences(for: candidate, after: now, through: end, calendar: calendar).first else {
        return spec
    }
    result.skippedOccurrence = next.fireDate
    return result
}

/// Undo a pending skip: the occurrence returns to the desired set on the next resync (D-01).
public func undoSkip(_ spec: AlarmSpec) -> AlarmSpec {
    var result = spec
    result.skippedOccurrence = nil
    return result
}

/// Clears a skip whose time has arrived or passed (ACT-01 "clears once that time passes").
public func clearingExpiredSkip(_ spec: AlarmSpec, now: Date) -> AlarmSpec {
    guard let skipped = spec.skippedOccurrence, skipped <= now else { return spec }
    var result = spec
    result.skippedOccurrence = nil
    return result
}

/// Saving any change in the Alarm Editor is a fresh start: the pending skip is cleared (D-02).
public func applyingEdit(_ edited: AlarmSpec) -> AlarmSpec {
    var result = edited
    result.skippedOccurrence = nil
    return result
}

/// Toggling from the list is also a fresh start, consistent with D-02, so the skip is cleared in
/// both directions (CONTEXT discretion item on toggling).
public func settingEnabled(_ spec: AlarmSpec, _ enabled: Bool) -> AlarmSpec {
    var result = spec
    result.isEnabled = enabled
    result.skippedOccurrence = nil
    return result
}

// MARK: I'm Up window (ACT-02, D-03)

/// Length of the I'm Up window when sunrise is off (D-03).
private let fixedImUpWindowMinutes = 30

/// When the I'm Up window opens for an occurrence firing at `fireDate`.
///
/// The window is `sunriseDurationMinutes` long when sunrise is on, else a fixed 30 minutes (D-03).
/// It is an elapsed-time offset (`addingTimeInterval`), never calendar arithmetic, so it is exactly
/// that many minutes long even when a DST change falls inside it.
public func imUpWindowStart(fireDate: Date, spec: AlarmSpec) -> Date {
    let minutes = spec.sunriseEnabled ? spec.sunriseDurationMinutes : fixedImUpWindowMinutes
    return fireDate.addingTimeInterval(-Double(minutes) * 60)
}

/// True from the window start (inclusive) until the alarm fires (exclusive).
public func isImUpAvailable(now: Date, fireDate: Date, spec: AlarmSpec) -> Bool {
    now >= imUpWindowStart(fireDate: fireDate, spec: spec) && now < fireDate
}
