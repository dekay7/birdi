import Foundation

/// Where the moving button sits: fractions from 0 to 1 of the room its center can move in.
public struct TapPosition: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// Positions of the moving Tap button (D-12). The field is the free area of the screen, so a button inside it covers
/// no other control. Every position is a pure function of the arguments.
public enum TapChallenge {
    public static let movingDiameter = 120.0
    /// Points from one center to the next, where the field allows it.
    public static let minimumJump = 120.0

    private static let candidates = 16

    /// The position after `previous`: at least `minimumJump` away in this field, or else the corner of the free area
    /// farthest from it.
    public static func next(
        after previous: TapPosition?, index: Int, seed: UInt64, fieldWidth: Double, fieldHeight: Double
    ) -> TapPosition {
        func distance(_ a: TapPosition, _ b: TapPosition) -> Double {
            let one = center(a, fieldWidth: fieldWidth, fieldHeight: fieldHeight)
            let two = center(b, fieldWidth: fieldWidth, fieldHeight: fieldHeight)
            return hypot(one.x - two.x, one.y - two.y)
        }
        let corners = [
            TapPosition(x: 0, y: 0), TapPosition(x: 1, y: 0), TapPosition(x: 0, y: 1), TapPosition(x: 1, y: 1),
        ]
        func farthestCorner(from position: TapPosition) -> TapPosition {
            corners.max { distance($0, position) < distance($1, position) } ?? position
        }

        var state = seed &+ UInt64(bitPattern: Int64(index)) &* 0xD1B5_4A32_D192_ED03
        var first: TapPosition?
        for _ in 0..<candidates {
            let candidate = TapPosition(x: unit(splitMix64(&state)), y: unit(splitMix64(&state)))
            first = first ?? candidate
            if let previous {
                if distance(candidate, previous) >= minimumJump { return candidate }
            } else if distance(farthestCorner(from: candidate), candidate) >= minimumJump {
                // The first spot must leave room for the next jump, which a spot in the middle may not.
                return candidate
            }
        }
        return farthestCorner(from: previous ?? first ?? corners[0])
    }

    /// The button's center in the field, in points. An axis too short for the button uses its middle.
    public static func center(_ position: TapPosition, fieldWidth: Double, fieldHeight: Double) -> (x: Double, y: Double)
    {
        func along(_ fraction: Double, _ length: Double) -> Double {
            guard length > movingDiameter else { return length / 2 }
            return movingDiameter / 2 + min(max(fraction, 0), 1) * (length - movingDiameter)
        }
        return (along(position.x, fieldWidth), along(position.y, fieldHeight))
    }

    /// One SplitMix64 step, as in `ClockDrift`.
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
