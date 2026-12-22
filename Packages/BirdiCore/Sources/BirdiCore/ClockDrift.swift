import Foundation

// Burn-in protection for the Bedside clock (BED-04, D-05): once a minute the clock moves to a new spot within
// 8 points of the center. The spot is a pure function of the minute, so it is the same on every run and
// testable without a clock. This file reads no clock and no time zone: the caller passes the moment.

/// How far the clock sits from the center of the screen, in points. Positive x is right, positive y is down.
public struct DriftOffset: Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public enum ClockDrift {
    /// The farthest the clock ever sits from the center, in points (UI-SPEC `sm`).
    public static let radius = 8.0

    /// Whole minutes since 1970 (UTC), so the value is the same for every second of a minute.
    public static func minuteIndex(for date: Date) -> Int {
        Int((date.timeIntervalSince1970 / 60).rounded(.down))
    }

    /// Where the clock sits during minute `index`.
    ///
    /// A SplitMix64 step seeded with the index gives an angle and a position inside the disc (the square root
    /// of the area share, so the spots spread evenly over the disc, not toward its middle). Two minutes in a
    /// row never match, and that is guaranteed rather than likely: an even minute draws from the inner half of
    /// the disc's area and an odd minute from the outer half, and the two halves share no point. That holds
    /// for any index, with no look at the minute before, so the offset stays a pure function of the index.
    public static func offset(forMinute index: Int) -> DriftOffset {
        var state = UInt64(bitPattern: Int64(index))
        let angleUnit = unit(splitMix64(&state))
        let areaUnit = unit(splitMix64(&state))

        let isOdd = index & 1 != 0
        let areaShare = isOdd ? 0.5 + 0.5 * areaUnit : 0.5 * areaUnit
        // Stay a hair inside the radius so rounding in cos and sin can never push a point over the edge.
        let distance = min(radius * areaShare.squareRoot(), radius - 1e-9)
        let angle = 2 * Double.pi * angleUnit
        return DriftOffset(x: distance * cos(angle), y: distance * sin(angle))
    }

    /// One SplitMix64 step: a small, well-known integer hash with good spread for consecutive seeds.
    private static func splitMix64(_ state: inout UInt64) -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// The top 53 bits as a number from 0 up to, but never reaching, 1.
    private static func unit(_ value: UInt64) -> Double {
        Double(value >> 11) * 0x1.0p-53
    }
}
