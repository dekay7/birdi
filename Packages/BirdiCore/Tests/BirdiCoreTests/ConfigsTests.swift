import Foundation
import Testing
@testable import BirdiCore

private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
    try JSONDecoder().decode(type, from: Data(json.utf8))
}

private func sortedEncoder() -> JSONEncoder {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return encoder
}

@Suite("Tolerant configs (DATA-03)")
struct ConfigsTests {
    // MARK: Empty object decodes to defaults

    @Test func emptyObjectDecodesSunriseDefaults() throws {
        let config = try decode(SunriseConfig.self, "{}")
        #expect(config == SunriseConfig())
        #expect(config.isEnabled == true)
        #expect(config.durationMinutes == 20)
        #expect(config.useScreenSunrise == true)
        #expect(config.homeKitConfigured == false)
        #expect(config.homeKitAccessoryIDs.isEmpty)
        #expect(config.requireAtHome == true)
    }

    @Test func emptyObjectDecodesAudioDefaults() throws {
        let config = try decode(AudioConfig.self, "{}")
        #expect(config == AudioConfig())
        #expect(config.preAlarmSoundID == "gentle_birds")
        #expect(config.primaryAlarmSoundID == "crisp_chime")
        #expect(config.preAlarmMaxVolume == 0.4)
    }

    @Test func emptyObjectDecodesHeavySleeperDefaults() throws {
        let config = try decode(HeavySleeperConfig.self, "{}")
        #expect(config == HeavySleeperConfig())
        #expect(config.isEnabled == false)
        #expect(config.challengeType == .shake)
        #expect(config.targetCount == 50)
        #expect(config.movingTapTarget == false)
        #expect(config.mantraPhrase == "I am awake and ready for the day")
        #expect(config.photoTargetObjects == ["coffee mug", "toothbrush", "shoe", "chair", "sink"])
        #expect(config.usePrivacyPhotoPicker == false)
    }

    @Test func partialObjectKeepsGivenValuesAndDefaultsTheRest() throws {
        let config = try decode(SunriseConfig.self, #"{"durationMinutes": 30, "isEnabled": false}"#)
        #expect(config.durationMinutes == 30)
        #expect(config.isEnabled == false)
        #expect(config.useScreenSunrise == true)
        #expect(config.requireAtHome == true)
    }

    // MARK: Unknown keys and values

    @Test func extraKeyIsIgnored() throws {
        let sunrise = try decode(SunriseConfig.self, #"{"futureField": 42, "durationMinutes": 15}"#)
        #expect(sunrise.durationMinutes == 15)
        let audio = try decode(AudioConfig.self, #"{"futureField": {"a": [1, 2]}}"#)
        #expect(audio == AudioConfig())
        let heavy = try decode(HeavySleeperConfig.self, #"{"futureField": "x", "targetCount": 80}"#)
        #expect(heavy.targetCount == 80)
    }

    @Test func challengeTypeDecodesKnownValue() throws {
        let value = try decode(ChallengeType.self, #""tap""#)
        #expect(value == .tap)
        #expect(try decode(ChallengeType.self, #""photoHunt""#) == .photoHunt)
    }

    @Test func unknownChallengeTypeDecodesAsShake() throws {
        let value = try decode(ChallengeType.self, #""laser""#)
        #expect(value == .shake)
    }

    @Test func malformedChallengeTypeDecodesAsShake() throws {
        #expect(try decode(ChallengeType.self, "5") == .shake)
        let config = try decode(HeavySleeperConfig.self, #"{"challengeType": "laser", "targetCount": 10}"#)
        #expect(config.challengeType == .shake)
        #expect(config.targetCount == 10)
    }

    @Test func challengeTypeCaseIterableListsAllFour() {
        #expect(ChallengeType.allCases == [.shake, .tap, .mantra, .photoHunt])
    }

    // MARK: Absent versus null pre-alarm sound

    @Test func missingPreAlarmSoundGivesGentleBirds() throws {
        let config = try decode(AudioConfig.self, #"{"primaryAlarmSoundID": "soft_bell"}"#)
        #expect(config.preAlarmSoundID == "gentle_birds")
        #expect(config.primaryAlarmSoundID == "soft_bell")
    }

    @Test func explicitNullPreAlarmSoundGivesNil() throws {
        let config = try decode(AudioConfig.self, #"{"preAlarmSoundID": null}"#)
        #expect(config.preAlarmSoundID == nil)
    }

    @Test func explicitPreAlarmSoundIsKept() throws {
        let config = try decode(AudioConfig.self, #"{"preAlarmSoundID": "soft_rain"}"#)
        #expect(config.preAlarmSoundID == "soft_rain")
    }

    @Test func nilPreAlarmSoundSurvivesARoundTrip() throws {
        var config = AudioConfig()
        config.preAlarmSoundID = nil
        let data = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(AudioConfig.self, from: data)
        #expect(decoded.preAlarmSoundID == nil)
        #expect(decoded == config)
    }

    // MARK: Ordering and determinism

    @Test func decodingDoesNotDependOnKeyOrder() throws {
        let a = try decode(
            HeavySleeperConfig.self,
            #"{"isEnabled": true, "challengeType": "mantra", "targetCount": 3, "movingTapTarget": true}"#
        )
        let b = try decode(
            HeavySleeperConfig.self,
            #"{"movingTapTarget": true, "targetCount": 3, "challengeType": "mantra", "isEnabled": true}"#
        )
        #expect(a == b)
        #expect(a.challengeType == .mantra)
    }

    @Test func sortedKeysEncodingIsByteIdenticalForEqualValues() throws {
        let one = SunriseConfig(isEnabled: true, durationMinutes: 15)
        let two = SunriseConfig(isEnabled: true, durationMinutes: 15)
        let encoder = sortedEncoder()
        #expect(try encoder.encode(one) == encoder.encode(two))
        #expect(try encoder.encode(AudioConfig()) == encoder.encode(AudioConfig()))
        #expect(try encoder.encode(HeavySleeperConfig()) == encoder.encode(HeavySleeperConfig()))
    }

    @Test func encodingAnUnchangedConfigTwiceYieldsIdenticalBytes() throws {
        let config = HeavySleeperConfig(isEnabled: true, challengeType: .photoHunt)
        let encoder = sortedEncoder()
        let first = try encoder.encode(config)
        let decoded = try JSONDecoder().decode(HeavySleeperConfig.self, from: first)
        #expect(try encoder.encode(decoded) == first)
    }

    @Test func roundTripPreservesEveryField() throws {
        let heavy = HeavySleeperConfig(
            isEnabled: true,
            challengeType: .tap,
            targetCount: 12,
            movingTapTarget: true,
            mantraPhrase: "Up",
            photoTargetObjects: ["shoe"],
            usePrivacyPhotoPicker: true
        )
        let ids = [UUID(), UUID()]
        let sunrise = SunriseConfig(
            isEnabled: false,
            durationMinutes: 10,
            useScreenSunrise: false,
            homeKitConfigured: true,
            homeKitAccessoryIDs: ids,
            requireAtHome: false
        )
        let audio = AudioConfig(preAlarmSoundID: "soft_rain", primaryAlarmSoundID: "soft_bell", preAlarmMaxVolume: 0.7)
        #expect(try JSONDecoder().decode(HeavySleeperConfig.self, from: JSONEncoder().encode(heavy)) == heavy)
        #expect(try JSONDecoder().decode(SunriseConfig.self, from: JSONEncoder().encode(sunrise)) == sunrise)
        #expect(try JSONDecoder().decode(AudioConfig.self, from: JSONEncoder().encode(audio)) == audio)
    }

    @Test func durationOptionsAreTheFourBlueprintValues() {
        #expect(SunriseConfig.durationOptions == [10, 15, 20, 30])
    }
}
