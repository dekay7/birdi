import Foundation

public struct TapPosition: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public enum TapChallenge {
    public static let movingDiameter = 120.0
    public static let minimumJump = 120.0

    public static func next(
        after previous: TapPosition?, index: Int, seed: UInt64, fieldWidth: Double, fieldHeight: Double
    ) -> TapPosition { TapPosition(x: 0, y: 0) }

    public static func center(_ position: TapPosition, fieldWidth: Double, fieldHeight: Double) -> (x: Double, y: Double) {
        (0, 0)
    }
}
