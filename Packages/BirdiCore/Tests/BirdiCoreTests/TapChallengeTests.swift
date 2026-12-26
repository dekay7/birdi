import Foundation
import Testing
@testable import BirdiCore

@Suite("Moving Tap button (HS-04, D-12)")
struct TapChallengeTests {
    private let radius = TapChallenge.movingDiameter / 2
    private let fields: [(width: Double, height: Double)] = [(327, 240), (327, 420), (432, 700)]

    private func positions(_ width: Double, _ height: Double, seed: UInt64) -> [TapPosition] {
        var all: [TapPosition] = []
        for index in 0..<200 {
            all.append(
                TapChallenge.next(after: all.last, index: index, seed: seed, fieldWidth: width, fieldHeight: height))
        }
        return all
    }

    private func distance(_ a: (x: Double, y: Double), _ b: (x: Double, y: Double)) -> Double {
        hypot(a.x - b.x, a.y - b.y)
    }

    private func isInside(_ center: (x: Double, y: Double), _ width: Double, _ height: Double) -> Bool {
        center.x >= radius - 1e-9 && center.x <= width - radius + 1e-9
            && center.y >= radius - 1e-9 && center.y <= height - radius + 1e-9
    }

    @Test func everyButtonStaysInsideAndJumpsFarEnough() {
        #expect(TapChallenge.movingDiameter == 120)
        #expect(TapChallenge.minimumJump == 120)
        for field in fields {
            for seed: UInt64 in [0, 1, 42, .max] {
                let centers = positions(field.width, field.height, seed: seed).map {
                    TapChallenge.center($0, fieldWidth: field.width, fieldHeight: field.height)
                }
                #expect(centers.allSatisfy { isInside($0, field.width, field.height) })
                let shortest = zip(centers, centers.dropFirst()).map { distance($0, $1) }.min()!
                #expect(shortest >= 120 - 1e-9, "\(field) \(seed)")
            }
        }
    }

    @Test func theButtonCoversMuchOfAField() {
        let all = positions(432, 700, seed: 3)
        #expect(all.map(\.x).min()! < 0.2 && all.map(\.x).max()! > 0.8)
        #expect(all.map(\.y).min()! < 0.2 && all.map(\.y).max()! > 0.8)
    }

    @Test func aFieldTooSmallForTheJumpStillMovesTheButton() {
        let centers = positions(160, 160, seed: 5).map {
            TapChallenge.center($0, fieldWidth: 160, fieldHeight: 160)
        }
        #expect(centers.allSatisfy { isInside($0, 160, 160) })
        #expect(zip(centers, centers.dropFirst()).allSatisfy { distance($0, $1) > 1 })
    }

    @Test func aFieldSmallerThanTheButtonUsesItsCenter() {
        for position in positions(100, 80, seed: 9) {
            let center = TapChallenge.center(position, fieldWidth: 100, fieldHeight: 80)
            #expect(center.x == 50 && center.y == 40)
        }
    }

    @Test func theSameSeedAndIndexGiveTheSamePosition() {
        #expect(positions(327, 420, seed: 11) == positions(327, 420, seed: 11))
        #expect(positions(327, 420, seed: 11) != positions(327, 420, seed: 12))
    }

    @Test func aPortraitPositionStaysInsideALandscapeField() {
        for position in positions(327, 700, seed: 2) {
            #expect((0...1).contains(position.x) && (0...1).contains(position.y))
            #expect(isInside(TapChallenge.center(position, fieldWidth: 700, fieldHeight: 240), 700, 240))
        }
    }

    @Test func aPositionSurvivesAnEncodingRoundTrip() throws {
        let position = TapPosition(x: 0.25, y: 1)
        let data = try JSONEncoder().encode(position)
        #expect(try JSONDecoder().decode(TapPosition.self, from: data) == position)
    }
}
