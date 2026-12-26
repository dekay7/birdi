import Foundation

/// Why a chosen photo counts or not. Each case has its own message.
public enum PhotoDateVerdict: Sendable {
    case accepted, tooOld, noDate, future
}

/// When a photo chosen with the Privacy Photo Picker is recent enough (HS-07).
public enum PhotoRules {
    /// How far ahead of now a capture date may be, for clocks that differ a little.
    private static let futureAllowance: TimeInterval = 60

    /// The instant from EXIF `DateTimeOriginal` and `OffsetTimeOriginal`, or nil when there is no readable date.
    /// `timeZone` is used only when the photo carries no usable offset.
    public static func captureDate(original: String?, offset: String?, timeZone: TimeZone) -> Date? {
        guard let original else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = offset.flatMap(zone(offset:)) ?? timeZone
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        formatter.isLenient = false
        // Cameras with no clock write zeros.
        guard !original.hasPrefix("0000") else { return nil }
        return formatter.date(from: original)
    }

    /// The earliest capture date that counts. D-19: in an early I'm Up challenge, before the alarm time, a photo
    /// taken since the challenge was opened counts. From the alarm time on, the alarm time is the limit.
    public static func notBefore(alarmTime: Date, earlyOpenedAt: Date?, now: Date) -> Date {
        guard let earlyOpenedAt, now < alarmTime else { return alarmTime }
        // EXIF has no fractions of a second.
        return Date(timeIntervalSinceReferenceDate: earlyOpenedAt.timeIntervalSinceReferenceDate.rounded(.down))
    }

    public static func verdict(taken: Date?, notBefore: Date, now: Date) -> PhotoDateVerdict {
        guard let taken else { return .noDate }
        if taken < notBefore { return .tooOld }
        if taken > now.addingTimeInterval(futureAllowance) { return .future }
        return .accepted
    }

    /// "+HH:MM" or "-HH:MM", hours up to 14 and minutes up to 59. Anything else counts as no offset.
    private static func zone(offset: String) -> TimeZone? {
        let parts = Array(offset.utf8)
        let digits = UInt8(ascii: "0")...UInt8(ascii: "9")
        guard parts.count == 6, parts[0] == UInt8(ascii: "+") || parts[0] == UInt8(ascii: "-"),
            parts[3] == UInt8(ascii: ":"), [1, 2, 4, 5].allSatisfy({ digits.contains(parts[$0]) })
        else { return nil }
        let value = { (index: Int) in Int(parts[index] - digits.lowerBound) }
        let hours = value(1) * 10 + value(2)
        let minutes = value(4) * 10 + value(5)
        guard hours <= 14, minutes <= 59 else { return nil }
        let seconds = hours * 3600 + minutes * 60
        return TimeZone(secondsFromGMT: parts[0] == UInt8(ascii: "-") ? -seconds : seconds)
    }
}
