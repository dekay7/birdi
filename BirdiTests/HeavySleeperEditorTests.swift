import BirdiCore
import BirdiShared
import SwiftData
import SwiftUI
import XCTest

@testable import Birdi

@MainActor
final class HeavySleeperEditorTests: XCTestCase {
    private final class DraftBox {
        var draft = AlarmDraft.newAlarm()
    }

    private func binding(_ box: DraftBox) -> Binding<AlarmDraft> {
        Binding(get: { box.draft }, set: { box.draft = $0 })
    }

    private func box(_ type: ChallengeType, picker: Bool = false) -> DraftBox {
        let box = DraftBox()
        box.draft.heavySleeper.isEnabled = true
        box.draft.heavySleeper.challengeType = type
        box.draft.heavySleeper.usePrivacyPhotoPicker = picker
        return box
    }

    // MARK: The section (HS-01)

    func testHeavySleeperChoicesAreSavedWithTheAlarm() async throws {
        let r = try RecorderHarness()
        var draft = AlarmDraft.newAlarm()
        draft.heavySleeper = HeavySleeperConfig(
            isEnabled: true, challengeType: .tap, targetCount: 100, movingTapTarget: true)

        await r.library.create(draft.validated())

        let saved = try XCTUnwrap(try r.alarms().first)
        XCTAssertEqual(saved.draft.heavySleeper, draft.heavySleeper)
    }

    func testAStoredCountShowsAsTheNearestOptionUntilThePickerIsUsed() {
        let box = box(.tap)
        box.draft.heavySleeper.targetCount = 80

        let count = HeavySleeperSection.countBinding(binding(box))

        XCTAssertEqual(count.wrappedValue, 100)
        XCTAssertEqual(box.draft.heavySleeper.targetCount, 80)
        count.wrappedValue = 25
        XCTAssertEqual(box.draft.heavySleeper.targetCount, 25)
    }

    func testTheRowsOfEachChallengeFollowTheContract() {
        func rows(_ type: ChallengeType) -> [HeavySleeperSection.Row] {
            HeavySleeperSection.rows(for: HeavySleeperConfig(isEnabled: true, challengeType: type))
        }
        XCTAssertEqual(HeavySleeperSection.rows(for: HeavySleeperConfig()), [.toggle])
        XCTAssertEqual(rows(.shake), [.toggle, .challenge, .count])
        XCTAssertEqual(rows(.tap), [.toggle, .challenge, .state, .count, .movingTarget])
        XCTAssertEqual(rows(.mantra), [.toggle, .challenge, .phrase, .phraseLine, .state, .count])
        XCTAssertEqual(rows(.photoHunt), [.toggle, .challenge, .objects, .state, .count, .advanced])
    }
}
