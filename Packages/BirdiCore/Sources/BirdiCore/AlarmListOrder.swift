import Foundation

/// The sort key for one row on Alarms Home (HOME-01): hour, minute, label ignoring case, then the id string.
///
/// The enabled state is deliberately not part of the key, so switching an alarm on or off never moves its
/// row. Two alarms at the same time stay two rows, ordered by label and then id.
public struct AlarmListKey: Comparable, Hashable, Sendable {
    public var hour: Int
    public var minute: Int
    public var label: String
    public var id: UUID

    public init(hour: Int, minute: Int, label: String, id: UUID) {
        self.hour = hour
        self.minute = minute
        self.label = label
        self.id = id
    }

    private var foldedLabel: String { label.lowercased() }

    public static func == (lhs: AlarmListKey, rhs: AlarmListKey) -> Bool {
        lhs.hour == rhs.hour && lhs.minute == rhs.minute
            && lhs.foldedLabel == rhs.foldedLabel && lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(hour)
        hasher.combine(minute)
        hasher.combine(foldedLabel)
        hasher.combine(id)
    }

    public static func < (lhs: AlarmListKey, rhs: AlarmListKey) -> Bool {
        if lhs.hour != rhs.hour { return lhs.hour < rhs.hour }
        if lhs.minute != rhs.minute { return lhs.minute < rhs.minute }
        let left = lhs.foldedLabel
        let right = rhs.foldedLabel
        if left != right { return left < right }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}

/// Puts items in Home's order. The result depends only on the keys, never on the input order.
public func alarmListOrder<T>(_ items: [T], key: (T) -> AlarmListKey) -> [T] {
    items
        .map { (key: key($0), item: $0) }
        .sorted { $0.key < $1.key }
        .map(\.item)
}
