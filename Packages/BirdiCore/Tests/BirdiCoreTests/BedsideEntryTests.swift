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
