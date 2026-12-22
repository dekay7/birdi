import Foundation
import Testing
@testable import BirdiCore

private func reading(_ level: Float, _ state: BatteryChargeState = .unplugged) -> BatteryReading {
    BatteryReading(level: level, state: state)
}

@Suite("Bedside Mode battery rule and copy (BED-03, D-07)")
struct BedsideEntryTests {
    @Test func percentIsARoundedWholeNumberAndNilWhenUnknown() {
        #expect(BatteryGuard.percent(0.145) == 15)
        #expect(BatteryGuard.percent(0.14) == 14)
        #expect(BatteryGuard.percent(0.15) == 15)
        #expect(BatteryGuard.percent(0) == 0)
        #expect(BatteryGuard.percent(1) == 100)
        #expect(BatteryGuard.percent(-1) == nil)
        #expect(BatteryGuard.percent(.nan) == nil)
    }

    @Test func lowMeansUnpluggedAndBelowFifteen() {
        #expect(BatteryGuard.isLow(reading(0.14)))
        #expect(!BatteryGuard.isLow(reading(0.15)))
        #expect(!BatteryGuard.isLow(reading(0.10, .charging)))
        #expect(!BatteryGuard.isLow(reading(0.10, .full)))
    }

    @Test func anUnknownReadingIsNeverLowOrUnplugged() {
        for unknown in [reading(0.10, .unknown), reading(-1), reading(-1, .unknown), .unknown] {
            #expect(!BatteryGuard.isLow(unknown))
            #expect(!BatteryGuard.isUnplugged(unknown))
        }
        #expect(BatteryGuard.isUnplugged(reading(0.5)))
        #expect(!BatteryGuard.isUnplugged(reading(0.5, .charging)))
    }

    @Test func thePausedMessageIsExact() {
        #expect(BedsideEntryText.pausedMessage == "Bedside Mode paused to save battery. Your alarm is still set.")
    }

    @Test func theNoticesUseTheUISpecWords() {
        #expect(BedsideEntryText.message(for: .pausedForBattery) == BedsideEntryText.pausedMessage)
        #expect(
            BedsideEntryText.message(for: .alarmChanged)
                == "Bedside Mode stopped because your alarm changed. Check your next alarm.")
        #expect(BedsideEntryText.dismissNoticeTitle == "Dismiss Notice")
    }
}

private func gates(
    _ battery: BatteryReading, volume: Float = 0.5, sound: Bool = true
) -> [BedsideEntryGate] {
    BedsideEntry.gates(battery: battery, outputVolume: volume, hasPreAlarmSound: sound)
}

@Suite("Bedside Mode entry gates (BED-03, D-07, D-15)")
struct BedsideEntryGateTests {
    @Test func aLowBatteryRefusesAloneEvenWithASilentPhone() {
        #expect(gates(reading(0.14)) == [.refuseLowBattery])
        #expect(gates(reading(0.14), volume: 0) == [.refuseLowBattery])
    }

    @Test func offPowerWarnsOnce() {
        #expect(gates(reading(0.5)) == [.warnUnplugged])
        #expect(gates(reading(0.15)) == [.warnUnplugged])
    }

    @Test func aNearSilentPhoneWithASoundWarns() {
        #expect(gates(reading(0.04, .charging), volume: 0.04) == [.warnLowVolume])
        #expect(gates(reading(0.5, .full), volume: 0) == [.warnLowVolume])
    }

    @Test func theUnpluggedWarningComesBeforeTheVolumeWarning() {
        #expect(gates(reading(0.5), volume: 0.04) == [.warnUnplugged, .warnLowVolume])
    }

    @Test func thereIsNoVolumeWarningWithoutASound() {
        #expect(gates(reading(0.5, .charging), volume: 0.04, sound: false) == [])
    }

    @Test func fivePercentVolumeIsNotNearSilent() {
        #expect(gates(reading(0.5, .charging), volume: 0.05) == [])
    }

    @Test func anUnknownBatteryHasNoBatteryGate() {
        #expect(gates(.unknown) == [])
        #expect(gates(reading(-1)) == [])
        #expect(gates(reading(0.02, .unknown), volume: 0.01) == [.warnLowVolume])
    }

    @Test func theAlertsUseTheUISpecWords() {
        #expect(BedsideEntryText.title(for: .refuseLowBattery) == "Battery is low")
        #expect(BedsideEntryText.message(for: .refuseLowBattery) == BedsideEntryText.pausedMessage)
        #expect(BedsideEntryText.title(for: .warnUnplugged) == "Your phone is not charging")
        #expect(
            BedsideEntryText.message(for: .warnUnplugged)
                == "Bedside Mode keeps the screen on and uses battery. Plug in your phone if you can. "
                + "Below 15%, Bedside Mode stops. Your alarm is still set.")
        #expect(BedsideEntryText.title(for: .warnLowVolume) == "Volume is very low")
        #expect(
            BedsideEntryText.message(for: .warnLowVolume)
                == "The morning sound will be very quiet or silent. You can turn it up now. "
                + "Birdi never changes your volume.")
    }

    @Test func theAlertButtonsUseTheUISpecWords() {
        #expect(BedsideEntryText.startTitle == "Start Bedside Mode")
        #expect(BedsideEntryText.dontStartTitle == "Don't Start")
        #expect(BedsideEntryText.closeAlertTitle == "Close Alert")
    }
}
