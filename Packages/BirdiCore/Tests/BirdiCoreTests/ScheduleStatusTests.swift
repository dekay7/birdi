import Foundation
import Testing
@testable import BirdiCore

// No clock and no zone: the rule maps four flags and a pause to one status, and the status to its words.

@Suite("Schedule status (SCHED-07, CR-01)")
struct ScheduleStatusTests {
    private let pauses: [ResyncPause] = [.storageUnavailable, .fetchFailed, .alarmKitReadFailed]

    private func status(
        pause: ResyncPause? = nil,
        denied: Bool = false,
        ringOff: Bool = false,
        limit: Bool = false,
        error: Bool = false
    ) -> ScheduleStatus? {
        scheduleStatus(
            pause: pause,
            alarmPermissionDenied: denied,
            ringAlarmsOnThisDevice: !ringOff,
            limitReached: limit,
            schedulingError: error
        )
    }

    @Test("a pause outranks every other status, for each of the three pauses")
    func pauseIsFirst() {
        for pause in pauses {
            #expect(status(pause: pause, denied: true, ringOff: true, limit: true, error: true) == .paused(pause))
            #expect(status(pause: pause) == .paused(pause))
        }
    }

    @Test("without a pause the order is denied, ring off, limit, then error")
    func orderWithoutPause() {
        #expect(status(denied: true, ringOff: true, limit: true, error: true) == .denied)
        #expect(status(ringOff: true, limit: true, error: true) == .ringOff)
        #expect(status(limit: true, error: true) == .limitReached)
        #expect(status(error: true) == .schedulingError)
    }

    @Test("each input alone gives its own status")
    func eachAlone() {
        #expect(status(denied: true) == .denied)
        #expect(status(ringOff: true) == .ringOff)
        #expect(status(limit: true) == .limitReached)
        #expect(status(error: true) == .schedulingError)
    }

    @Test("nothing set gives nil")
    func nothingSet() {
        #expect(status() == nil)
    }

    @Test("the storage pause says scheduling is paused, that nothing was deleted and that alarms still ring")
    func storageMessage() {
        let message = ScheduleStatus.paused(.storageUnavailable).message
        #expect(
            message
                == "Alarm scheduling is paused. Birdi could not open your saved alarms. Nothing was deleted, and alarms Birdi already scheduled still ring. Anything you add or change now will not ring and will be lost when you close Birdi. Close and reopen Birdi to try again."
        )
        #expect(message.contains("paused"))
        #expect(message.contains("Nothing was deleted"))
        #expect(message.contains("still ring"))
    }

    @Test("the fetch pause message")
    func fetchMessage() {
        #expect(
            ScheduleStatus.paused(.fetchFailed).message
                == "Alarm scheduling is paused. Birdi could not read your saved alarms just now. Nothing was deleted, and alarms Birdi already scheduled still ring. It will try again the next time you open the app."
        )
    }

    @Test("the AlarmKit read pause message")
    func alarmKitMessage() {
        #expect(
            ScheduleStatus.paused(.alarmKitReadFailed).message
                == "Alarm scheduling is paused. Birdi could not read the alarm list from iOS just now. Nothing was changed, and alarms Birdi already scheduled still ring. It will try again the next time you open the app."
        )
    }

    @Test("the denied and ring off messages are unchanged")
    func deniedAndRingOffMessages() {
        #expect(
            ScheduleStatus.denied.message
                == "Alarms are off for Birdi. Your alarms cannot ring until you turn them on in iOS Settings."
        )
        #expect(
            ScheduleStatus.ringOff.message
                == "Alarms will not ring on this device. Turn on Ring Alarms on This Device in Settings."
        )
    }

    @Test("the limit and scheduling error messages are unchanged")
    func limitAndErrorMessages() {
        #expect(
            ScheduleStatus.limitReached.message
                == "Birdi scheduled your nearest alarms. More are added as days pass."
        )
        #expect(
            ScheduleStatus.schedulingError.message
                == "Birdi could not schedule some alarms. It will try again the next time you open the app."
        )
    }

    @Test("no two statuses share a message, none is empty and none holds an em dash")
    func messagesAreDistinctAndClean() {
        let all: [ScheduleStatus] = [
            .paused(.storageUnavailable), .paused(.fetchFailed), .paused(.alarmKitReadFailed),
            .denied, .ringOff, .limitReached, .schedulingError,
        ]
        let messages = all.map(\.message)
        #expect(Set(messages).count == all.count)
        for message in messages {
            #expect(!message.isEmpty)
            #expect(!message.contains("\u{2014}"))
        }
    }
}
