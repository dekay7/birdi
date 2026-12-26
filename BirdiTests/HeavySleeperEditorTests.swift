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

    // MARK: Permissions and the speech download (HS-05, HS-07, HS-11)

    /// Access whose prompt stays open until `answer`.
    private final class HeldPermissions: ChallengePermissionReading {
        private(set) var isAsking = false
        private var continuation: CheckedContinuation<ChallengeAccess, Never>?

        func status(_ resource: ChallengeResource) -> ChallengeAccess { .notDetermined }

        func request(_ resource: ChallengeResource) async -> ChallengeAccess {
            isAsking = true
            return await withCheckedContinuation { continuation = $0 }
        }

        func answer(_ access: ChallengeAccess) {
            continuation?.resume(returning: access)
            continuation = nil
        }
    }

    private struct Rig {
        let permissions = FakeChallengePermissions()
        let speech = FakeSpeechModel()
        let model: HeavySleeperEditorModel

        @MainActor
        init() {
            model = HeavySleeperEditorModel(
                environment: ChallengeEnvironment(permissions: permissions, speechModel: speech))
        }
    }

    private func choose(_ type: ChallengeType, _ rig: Rig, _ box: DraftBox) async {
        await rig.model.typeChanged(to: type, draft: binding(box))
    }

    func testOpeningASavedMantraAlarmAsksForNothing() async {
        let rig = Rig()

        await rig.model.opened(with: box(.mantra).draft.heavySleeper)

        XCTAssertTrue(rig.permissions.requested.isEmpty)
        XCTAssertTrue(rig.speech.history.isEmpty)
        XCTAssertNil(rig.model.notice)
    }

    func testPickingMantraAsksOnceAndDownloadsAMissingModel() async {
        let rig = Rig()
        rig.permissions.answers[.microphone] = .authorized
        rig.speech.refreshResult = .notInstalled

        await choose(.mantra, rig, box(.mantra))

        XCTAssertEqual(rig.permissions.requested, [.microphone])
        XCTAssertEqual(rig.speech.history.last, .ready)
        XCTAssertEqual(rig.model.notice, .speechReady)
    }

    func testARefusedMicrophoneMovesThePickerToTap() async {
        let rig = Rig()
        let box = box(.mantra)

        await choose(.mantra, rig, box)
        XCTAssertEqual(box.draft.heavySleeper.challengeType, .tap)
        XCTAssertEqual(rig.model.notice, .microphoneDenied)

        // The change the model made reaches it again and keeps the notice.
        await choose(.tap, rig, box)
        XCTAssertEqual(rig.model.notice, .microphoneDenied)
    }

    func testARefusedCameraMovesThePickerToTapUnlessThePhotoPickerIsUsed() async {
        let rig = Rig()
        let box = box(.photoHunt)

        await choose(.photoHunt, rig, box)
        XCTAssertEqual(box.draft.heavySleeper.challengeType, .tap)
        XCTAssertEqual(rig.model.notice, .cameraDenied)

        rig.model.usePhotoPicker(draft: binding(box))
        XCTAssertEqual(box.draft.heavySleeper.challengeType, .photoHunt)
        XCTAssertTrue(box.draft.heavySleeper.usePrivacyPhotoPicker)
        XCTAssertNil(rig.model.notice)

        await choose(.photoHunt, rig, box)
        XCTAssertEqual(box.draft.heavySleeper.challengeType, .photoHunt)
        XCTAssertEqual(rig.permissions.requested, [.camera])
    }

    func testALateAnswerDoesNotChangeAnotherChallenge() async {
        let permissions = HeldPermissions()
        let model = HeavySleeperEditorModel(environment: ChallengeEnvironment(permissions: permissions))
        let box = box(.mantra)
        let draft = binding(box)

        let asking = Task { await model.typeChanged(to: .mantra, draft: draft) }
        let asked = await waitUntil { permissions.isAsking }
        XCTAssertTrue(asked)
        box.draft.heavySleeper.challengeType = .shake
        await model.typeChanged(to: .shake, draft: draft)
        permissions.answer(.denied)
        await asking.value

        XCTAssertEqual(box.draft.heavySleeper.challengeType, .shake)
        XCTAssertNil(model.notice)
    }

    func testAccessTurnedOffLaterKeepsTheSavedChoice() async {
        let rig = Rig()
        let box = box(.mantra)
        rig.permissions.statuses[.microphone] = .denied

        await rig.model.opened(with: box.draft.heavySleeper)
        XCTAssertEqual(box.draft.heavySleeper.challengeType, .mantra)
        XCTAssertEqual(rig.model.notice, .microphoneOffLater)

        rig.permissions.statuses[.microphone] = .authorized
        await rig.model.becameActive(box.draft.heavySleeper)
        XCTAssertNotEqual(rig.model.notice, .microphoneOffLater)

        rig.permissions.statuses[.camera] = .denied
        await rig.model.opened(with: self.box(.photoHunt).draft.heavySleeper)
        XCTAssertEqual(rig.model.notice, .cameraOffLater)
        XCTAssertTrue(rig.permissions.requested.isEmpty)
    }

    func testAnUnsupportedDeviceOrLanguageMovesThePickerToTap() async {
        for (state, notice) in [
            (SpeechModelState.unsupportedDevice, HeavySleeperEditorModel.Notice.mantraUnsupportedDevice),
            (.unsupportedLanguage, .mantraUnsupportedLanguage),
        ] {
            let rig = Rig()
            rig.permissions.answers[.microphone] = .authorized
            rig.speech.refreshResult = state
            let box = box(.mantra)

            await choose(.mantra, rig, box)

            XCTAssertEqual(box.draft.heavySleeper.challengeType, .tap)
            XCTAssertEqual(rig.model.notice, notice)
            XCTAssertTrue(rig.speech.history.isEmpty)
        }
    }

    func testAFailedDownloadCanBeTriedAgain() async {
        let rig = Rig()
        rig.permissions.answers[.microphone] = .authorized
        rig.speech.refreshResult = .notInstalled
        rig.speech.installFails = true

        await choose(.mantra, rig, box(.mantra))
        XCTAssertEqual(rig.model.notice, .speechFailed)

        rig.speech.installFails = false
        await rig.model.retryDownload(phrase: HeavySleeperConfig.defaultPhrase)
        XCTAssertEqual(rig.model.notice, .speechReady)
    }

    func testTheServicesBuiltForTestsUseFakeSeams() {
        let services = AppServices.forTestHost()
        XCTAssertTrue(services.challengeEnvironment.permissions is FakeChallengePermissions)
        XCTAssertTrue(services.challengeEnvironment.speechModel is FakeSpeechModel)
    }

    // MARK: Phrase, objects and the Privacy Photo Picker (HS-01)

    func testObjectsToggleInCatalogOrder() {
        let added = PhotoObjectList.toggled("microwave", in: ["shoe", "mug"])
        XCTAssertEqual(added, ["mug", "shoe", "microwave"])
        XCTAssertEqual(PhotoObjectList.toggled("mug", in: added), ["shoe", "microwave"])
    }

    func testTheLastObjectCannotBeTurnedOff() {
        XCTAssertEqual(PhotoObjectList.toggled("shoe", in: ["shoe"]), ["shoe"])
        XCTAssertEqual(PhotoObjectList.toggled("chair", in: ["shoe"]), ["shoe", "chair"])
    }

    func testAShortPhraseShowsItsLineAndALongOneIsCut() {
        XCTAssertEqual(HeavySleeperSection.phraseLine(for: "wake up"), ChallengeText.phraseTooShort)
        XCTAssertEqual(HeavySleeperSection.phraseLine(for: "I am up"), ChallengeText.phraseLine)
        let long = String(repeating: "a", count: 100)
        XCTAssertEqual(HeavySleeperSection.limited(long + "b"), long)
        XCTAssertEqual(HeavySleeperSection.limited("wake up"), "wake up")
    }

    func testSavingAShortPhraseStoresTheDefaultPhrase() async throws {
        let r = try RecorderHarness()
        var draft = AlarmDraft.newAlarm()
        draft.heavySleeper.isEnabled = true
        draft.heavySleeper.challengeType = .mantra
        draft.heavySleeper.mantraPhrase = "wake up"

        await r.library.create(draft.validated())

        let saved = try XCTUnwrap(try r.alarms().first)
        XCTAssertEqual(saved.draft.heavySleeper.mantraPhrase, HeavySleeperConfig.defaultPhrase)
    }

    func testTurningThePhotoPickerOffAsksForTheCamera() async {
        let rig = Rig()
        rig.permissions.answers[.camera] = .authorized
        let box = box(.photoHunt, picker: true)

        await rig.model.photoPickerChanged(to: true, draft: binding(box))
        XCTAssertTrue(rig.permissions.requested.isEmpty)

        box.draft.heavySleeper.usePrivacyPhotoPicker = false
        await rig.model.photoPickerChanged(to: false, draft: binding(box))
        XCTAssertEqual(rig.permissions.requested, [.camera])
        XCTAssertEqual(box.draft.heavySleeper.challengeType, .photoHunt)
    }
}
