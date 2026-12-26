import Foundation

// Every word the challenge shows, copied from the Copywriting Contract of 03-UI-SPEC. Plain English, no em
// dashes, no exclamation marks, no blame and no promised time for the next ring. The three iOS permission
// texts live in project.yml.

public enum ChallengeText {
    // MARK: Ringing and shared

    public static let startTitle = "Start challenge"
    /// HS-13.
    public static let openChallengeTitle = "Open challenge"
    public static let ringingDetail = "The sound stops when you start. Finish the challenge to turn off the alarm."
    public static let statusBeforeFirstAttempt = "Finish the challenge to turn off the alarm."
    public static let statusKeepGoing = "Keep going, or the alarm may ring again."
    public static let statusRingingMotion = "The alarm is ringing. Keep going to stop it."
    public static let statusRingingMantra = "The alarm is ringing. Tap Start speaking to stop it."
    public static let statusRingingPhoto = "The alarm is ringing. Take a photo to stop it."
    public static let statusRingingPicker = "The alarm is ringing. Tap Choose photo to stop it."
    /// HS-08.
    public static let escapeHatchTitle = "Can't complete challenge?"
    public static let escapeHatchDetail = "Hold for 5 seconds to switch to Tap"
    public static let escapeHatchStillDetail = "Hold for 5 seconds to keep the button still"
    public static let escapeHatchAnnouncement = "Switching to Tap in 5 seconds. Activate again to cancel."
    public static let buttonStaysStillMessage = "The button stays in one place now."
    public static let completionTitle = "Challenge done"
    public static let completionBody = "Your alarm is off."
    public static let completionBodyCheckAhead = "Your alarm is off. Birdi will still ask if you are up."
    public static let closeTitle = "Close challenge"
    public static let endTitle = "Birdi stopped ringing"
    /// HS-10.
    public static let endMessageWithNextAlarm =
        "Birdi stopped ringing after 30 minutes. Your next alarm is still set."
    /// D-20.
    public static let endMessageWithoutNextAlarm = "Birdi stopped ringing after 30 minutes."

    // MARK: Each challenge

    public static let shakeInstruction = "Shake your phone"
    public static let tapInstruction = "Tap the button"
    public static let tapButtonLabel = "Tap"
    public static let mantraInstruction = "Say this out loud"
    public static let mantraStartTitle = "Start speaking"
    public static let mantraListening = "Birdi is listening."
    public static let mantraHeard = "Birdi hears you. Keep going."
    public static let mantraAccepted = "Good. Say it again."
    public static let mantraNoMatch = "That did not match. Say the phrase slowly."
    public static let microphoneFailed =
        "Birdi cannot use the microphone right now. Try again, or hold the button below to switch to Tap."
    public static let voicePrivacy = "Your voice stays on this device and is never saved."
    public static let cameraLine = "Point the camera at it and take a photo."
    public static let shutterLabel = "Take photo"
    public static let lightOnTitle = "Turn on light"
    public static let lightOffTitle = "Turn off light"
    public static let checkingPhoto = "Checking your photo."
    public static let cameraStarting = "Starting the camera."
    public static let cameraFailed =
        "The camera did not start. Try again, or hold the button below to switch to Tap."
    public static let pickerLine =
        "Take a photo with the Camera app, then choose it here. The alarm may ring while you are away."
    public static let choosePhotoTitle = "Choose photo"
    public static let photoTooOld = "That photo is from before your alarm. Take a new one."
    public static let photoTooOldEarly = "That photo is too old. Take a new one."
    public static let photoNoDate = "That photo has no date. Take a new one with the Camera app."
    public static let photoFutureDate = "The date on that photo is not right. Take a new one."
    public static let photoUnreadable = "Birdi could not open that photo. Choose it again or take a new one."
    public static let photoPrivacy = "Your photo is checked on this device and never saved by Birdi."
    public static let retryTitle = "Try again"

    // MARK: Switched to Tap (HS-11)

    public static let cameraOffMessage = "Camera access is off. Birdi switched your alarm challenge to Tap."
    public static let microphoneOffMessage = "Microphone access is off. Birdi switched your alarm challenge to Tap."
    public static let speechModelMessage =
        "Speech is not ready on this device. Birdi switched your alarm challenge to Tap."
    public static let speechUnsupportedMessage =
        "This device cannot check your phrase. Birdi switched your alarm challenge to Tap."
    public static let noAccelerometerMessage =
        "This device cannot count shakes. Birdi switched your alarm challenge to Tap."

    // MARK: Alarm Editor

    public static let editorTitle = "Heavy Sleeper"
    public static let editorFooterOff = "Makes you finish a challenge to turn off the alarm."
    public static let editorFooterOn =
        "If you stop the alarm without finishing, it can ring again for up to 30 minutes. "
        + "Do not hide Birdi or lock it with Face ID, or its alarms may not ring."
    public static let typePickerTitle = "Challenge"
    public static let shakeTypeName = "Shake"
    public static let tapTypeName = "Tap"
    public static let mantraTypeName = "Mantra"
    public static let photoHuntTypeName = "Photo Hunt"
    public static let shakeCountTitle = "Shakes"
    public static let tapCountTitle = "Taps"
    public static let fallbackCountTitle = "Taps after a switch"
    public static let fallbackCountLine = "Used if you cannot finish the challenge or Birdi cannot run it."
    public static let movingTargetTitle = "Move the button after each tap"
    public static let phraseTitle = "Phrase"
    public static let phraseLine = "You say it 3 times. Small slips are fine."
    public static let phraseTooShort = "Use at least 3 words. If you do not, Birdi uses its own phrase."
    public static let savedMantraAccessOff =
        "Microphone access is off. This alarm uses Tap until you turn it on."
    public static let savedPhotoAccessOff = "Camera access is off. This alarm uses Tap until you turn it on."
    public static let saveFirstLine = "Save your alarm first. iOS may close Birdi when you change this."
    public static let openSettingsTitle = "Open Settings"
    public static let usePickerTitle = "Use Privacy Photo Picker"
    public static let speechDownloading = "Getting speech ready"
    public static let speechDownloadLine =
        "This happens once and needs internet. Until it is done, this alarm uses Tap."
    public static let speechDownloadFailed =
        "The speech download did not finish. Check your internet and try again. This alarm uses Tap until then."
    public static let speechRetryTitle = "Try Download Again"
    public static let speechReady = "Speech is ready"
    public static let mantraUnsupportedDevice =
        "Mantra does not work on this device. Birdi switched your alarm challenge to Tap."
    public static let mantraUnsupportedLanguage =
        "Mantra does not support your language yet. Birdi switched your alarm challenge to Tap."
    public static let objectsTitle = "Objects"
    public static let objectsFooter =
        "Birdi picks one of these each morning. Choose things that are away from your bed. Keep at least one."
    public static let keepOneHint = "Keep at least one."
    public static let advancedTitle = "Advanced"
    public static let pickerToggleTitle = "Privacy Photo Picker"
    public static let pickerToggleLine =
        "You take a photo with the Camera app and choose it in Birdi. Birdi does not need camera access."

    // MARK: I'm Up, lock and notices

    public static let imUpLine = "You finish the challenge first."
    public static let earlyStatus = "Finish the challenge to turn off your alarm."
    public static let keepAlarmOnTitle = "Keep alarm on"
    public static let lockedTitle = "Challenge not finished"
    public static let lockedCardLine = "Finish it to turn off or change this alarm."
    public static let lockedEditorNotice =
        "You can change this alarm after the challenge is done or 30 minutes have passed."
    public static let refusedMessage = "Finish the challenge before you change this alarm."
    public static let keepAlarmTitle = "Keep Alarm"
    public static let settingsLockedLine = "Finish your alarm challenge to change this."
    public static let dismissNoticeTitle = "Dismiss Notice"
    public static let switchNotificationTitle = "Alarm challenge changed"

    /// Every fixed text, for the test that checks the writing rules.
    public static let all: [String] = [
        startTitle, openChallengeTitle, ringingDetail, statusBeforeFirstAttempt, statusKeepGoing,
        statusRingingMotion, statusRingingMantra, statusRingingPhoto, statusRingingPicker, escapeHatchTitle,
        escapeHatchDetail, escapeHatchStillDetail, escapeHatchAnnouncement, buttonStaysStillMessage, completionTitle,
        completionBody, completionBodyCheckAhead, closeTitle, endTitle, endMessageWithNextAlarm,
        endMessageWithoutNextAlarm, shakeInstruction, tapInstruction, tapButtonLabel, mantraInstruction,
        mantraStartTitle, mantraListening, mantraHeard, mantraAccepted, mantraNoMatch, microphoneFailed,
        voicePrivacy, cameraLine, shutterLabel, lightOnTitle, lightOffTitle, checkingPhoto, cameraStarting,
        cameraFailed, pickerLine, choosePhotoTitle, photoTooOld, photoTooOldEarly, photoNoDate, photoFutureDate,
        photoUnreadable, photoPrivacy, retryTitle, cameraOffMessage, microphoneOffMessage, speechModelMessage,
        speechUnsupportedMessage, noAccelerometerMessage, editorTitle, editorFooterOff, editorFooterOn,
        typePickerTitle, shakeTypeName, tapTypeName, mantraTypeName, photoHuntTypeName, shakeCountTitle,
        tapCountTitle, fallbackCountTitle, fallbackCountLine, movingTargetTitle, phraseTitle, phraseLine,
        phraseTooShort, savedMantraAccessOff, savedPhotoAccessOff, saveFirstLine, openSettingsTitle,
        usePickerTitle, speechDownloading, speechDownloadLine, speechDownloadFailed, speechRetryTitle, speechReady,
        mantraUnsupportedDevice, mantraUnsupportedLanguage, objectsTitle, objectsFooter, keepOneHint,
        advancedTitle, pickerToggleTitle, pickerToggleLine, imUpLine, earlyStatus, keepAlarmOnTitle, lockedTitle,
        lockedCardLine, lockedEditorNotice, refusedMessage, keepAlarmTitle, settingsLockedLine, dismissNoticeTitle,
        switchNotificationTitle,
    ]

    // MARK: Texts with a number, a name or a time

    /// D-20: the shorter message when no other alarm is set.
    public static func endMessage(hasOtherAlarm: Bool) -> String {
        hasOtherAlarm ? endMessageWithNextAlarm : endMessageWithoutNextAlarm
    }

    /// `target` is only named after the escape hatch: the other messages are used as they are.
    public static func message(for reason: ChallengeSwitchReason, target: Int) -> String {
        switch reason {
        case .escapeHatch: "Birdi switched to Tap. Tap the button \(target) times."
        case .camera: cameraOffMessage
        case .microphone: microphoneOffMessage
        case .speechModel: speechModelMessage
        case .speechUnsupported: speechUnsupportedMessage
        case .noAccelerometer: noAccelerometerMessage
        }
    }

    /// The challenge line on the ringing screen. `object` is the Photo Hunt object.
    public static func ringingLine(type: ChallengeType, count: Int, object: PhotoObject?) -> String {
        switch type {
        case .shake: "Shake your phone \(count) times"
        case .tap: "Tap the button \(count) times"
        case .mantra: "Say your phrase \(ChallengeSession.mantraRepeats) times"
        case .photoHunt: object.map(findInstruction) ?? photoHuntTypeName
        }
    }

    public static func findInstruction(_ object: PhotoObject) -> String {
        "Find \(object.sentenceName)"
    }

    public static func notRecognizedMessage(_ object: PhotoObject) -> String {
        "That does not look like \(object.sentenceName). Move closer, add light and try again."
    }

    /// "Work, 6:30 AM", or "Alarm, 6:30 AM" without a label.
    public static func alarmLine(label: String, time: Date, calendar: Calendar, locale: Locale) -> String {
        "\(ActiveAlarmText.label(label)), \(timeText(time, calendar: calendar, locale: locale))"
    }

    public static func earlyCompletionBody(time: Date, calendar: Calendar, locale: Locale) -> String {
        "Your \(timeText(time, calendar: calendar, locale: locale)) alarm is off."
    }

    /// The counter as VoiceOver reads it.
    public static func accessibilityCounter(_ count: Int, of target: Int, type: ChallengeType) -> String {
        let unit =
            switch type {
            case .shake: "shakes"
            case .tap: "taps"
            case .mantra: "repeats"
            case .photoHunt: "found"
            }
        return "\(count) of \(target) \(unit)"
    }

    public static func counterSuffix(target: Int) -> String {
        "of \(target)"
    }

    public static func photoCounter(found: Int) -> String {
        "\(found) of 1 found"
    }

    public static func chosenCount(_ count: Int) -> String {
        "\(count) chosen"
    }

    public static func holdingLine(secondsLeft: Int) -> String {
        "Keep holding: \(secondsLeft)"
    }

    /// Without a number while the size is unknown.
    public static func speechProgress(_ fraction: Double?) -> String {
        guard let fraction, fraction.isFinite else { return speechDownloading }
        return "\(speechDownloading): \(Int((min(max(fraction, 0), 1) * 100).rounded()))%"
    }

    private static func timeText(_ date: Date, calendar: Calendar, locale: Locale) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
