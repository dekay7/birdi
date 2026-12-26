# Phase 3: Heavy Sleeper Challenges - Research

**Researched:** 2026-12-26
**Domain:** AlarmKit alarm chains and App Intents, SpeechAnalyzer, Vision classification, PhotosPicker and EXIF, Core Motion
**Confidence:** MEDIUM overall. Repo facts and API availability are HIGH. AlarmKit behaviour with overlapping alarms is LOW until probed on the user's phone.

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

Project decisions DEC-01 to DEC-14 and earlier phase decisions still apply.

#### Ringing during a challenge
- **D-01:** Backup rings pause while the user makes progress and resume after about 60 s without it.
- **D-02:** The challenge screen is silent.
- **D-03:** Only real attempts count as progress (shake, tap, speech heard, photo taken). An open screen does not.
- **D-04:** Ringing always ends 30 minutes after the alarm time; quiet time does not extend it.

#### Loopholes
- **D-05:** While a challenge is unfinished, the alarm cannot be edited, turned off or deleted (until done or 30 minutes pass).
- **D-06:** I'm Up on a Heavy Sleeper alarm requires the challenge.
- **D-07:** After the 5-second escape hatch, Tap uses the usual tap count (default 50).

#### Photo Hunt
- **D-08:** Birdi picks one object at random from the user's list each morning.
- **D-09:** Unlimited retries after an unrecognized photo; the escape hatch is the way out.
- **D-10:** The object list is editable, chosen from objects Birdi can reliably recognize.

#### Difficulty
- **D-11:** Shake and tap counts are selectable: 25, 50 (default), 100, 200.
- **D-12:** The optional moving Tap button jumps to a new spot after each tap.
- **D-13:** Mantra matching is forgiving: most words right, small slips allowed.
- **D-14:** The Mantra is said three times.

#### Notes for the planner
- D-01 refines DEC-02 and HS-09 (backups about every 60 s). Force-quit protection must survive the pause: backups stay scheduled at all times, so a killed or suspended app still rings. Whether AlarmKit allows this reliably needs research; if it does not, ask the user.
- D-02 means opening the challenge also silences the current ring and any pre-alarm sound.

### Claude's Discretion
- Layout of the challenge screen and the editor section, shake threshold, how fuzzy "most words" is, and the reliable object list (validated against Vision labels, HS-06).

### Deferred Ideas (OUT OF SCOPE)
None.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| HS-01 | The Alarm Editor has a Heavy Sleeper section with an enable toggle, challenge picker (Shake, Tap, Mantra, Photo Hunt), target count, moving tap target toggle, mantra phrase, photo target objects and an advanced Privacy Photo Picker toggle | Editor section, Pattern 7 (object catalog), Pitfall 3 (edits must reach AlarmKit) |
| HS-02 | A Heavy Sleeper alarm shows a challenge UI on the Active Alarm view with a progress counter, completing it dismisses the alarm and records `challengeCompleted` on the `WakeRecord` | Patterns 1 and 4: persisted occurrence, challenge route separate from the ring |
| HS-03 | Shake challenge counts shakes from the raw accelerometer magnitude (default target 50) and needs no Motion permission | Pattern 6, Core Motion needs no permission |
| HS-04 | Tap challenge counts taps on a static button (default target 50), with an optional moving target | Tap view; count and next position are pure BirdiCore values |
| HS-05 | Mantra challenge listens with on-device SpeechAnalyzer/SpeechTranscriber and accepts the configured phrase using fuzzy word matching, requesting Speech and Microphone permission just-in-time, and the exact permission requirements are confirmed and recorded | Pattern 5: microphone permission only, model asset installed in the editor |
| HS-06 | Photo Hunt challenge uses a live camera and Vision's built-in classifier to recognize one of the configured target objects, and the default target list is validated against the classifier's real labels | Pattern 7: verified label list; `toothbrush` and plain `sink` do not exist |
| HS-07 | With the Privacy Photo Picker on, Photo Hunt uses PhotosPicker (no Photo Library permission), requires an EXIF original date after the alarm's scheduled time, runs the same classifier, and keeps images in memory only, never saving them | Pattern 8: Data from PhotosPicker, EXIF date plus offset |
| HS-08 | User can hold "Can't complete challenge?" for 5 seconds to fall back to the Tap challenge | 5 s hold sets the session type to Tap, target from config (D-07) |
| HS-09 | When a Heavy Sleeper occurrence is scheduled, backup AlarmKit alarms are pre-scheduled about every 60 seconds from T+60s to T+30 min (timing computed and tested in BirdiCore), and all are cancelled the moment the challenge completes (DEC-02) | Patterns 2 and 3; blocked on the device probe (Open Question 1) |
| HS-10 | When the 30 minute cap is reached the backup chain stops, the `WakeRecord` is marked `backupChainExhausted`, and the user sees "Birdi stopped ringing after 30 minutes. Your next alarm is still set." | Pattern 9; an unattended last ring cannot be stopped (Open Question 2) |
| HS-11 | Camera, microphone and speech permissions are requested just-in-time, and if one is denied or revoked Birdi switches the challenge to Tap and tells the user in plain English ("Camera access is off. Birdi switched your alarm challenge to Tap." or "Microphone access is off. Birdi switched your alarm challenge to Tap."), showing the message in-app on next open if notifications are denied | Permission table, Pattern 9 for messages |
| HS-12 | A Wake-Up Check alarm that goes unanswered rings with the Heavy Sleeper challenge when Heavy Sleeper is on for that alarm | Pattern 3, Wake-Up Check rules |
| HS-13 | A ringing Heavy Sleeper alarm, including each backup, offers an "Open challenge" button that opens Birdi straight to the challenge (after unlock if iOS requires it); confirmed from the Lock Screen on a device | Pattern 4: `.custom` secondary button with a `LiveActivityIntent` |
| HS-14 | While a challenge is unfinished, opening Birdi by any route shows it, including between rings and after a force-quit, until it is completed or the 30 minute cap is reached | Pattern 1: one rule computed from stored data, never from a remembered tap |
</phase_requirements>

## Summary

**D-01 can be done without a gap, by cancelling only.** Pre-schedule the whole chain. While the user makes progress, cancel only the next backup, about 10 seconds before it is due, and never touch the later ones. Nothing is rescheduled, so there is no moment between a cancel and a schedule in which a killed app leaves nothing behind. A simulation of 4,000 random runs gave 60 to 119 seconds from the last progress to the next ring with the app alive, and at most 69 seconds from a kill to the next ring. The simulation assumes AlarmKit fires on time. The cost is that "about 60 s" becomes "1 to 2 minutes".

**The larger risk is the chain itself.** A developer report on iOS 26.6.2 says untouched, staggered AlarmKit alarms silence each other: the second muted the first, and with three ringing all were silent while still reported as `.alerting`. A heavy sleeper who does not touch the phone is exactly that case. The Phase 1 spike did not test it. If the user's iPhone (iOS 27.2.1) behaves the same way while locked, the chain in DEC-02 could make the alarm quieter instead of louder, and DEC-02 must go back to the user. Shipping apps advertise similar chains (AlarmPop: 100 backups 30 seconds apart), so the pattern may work in practice, but that is marketing copy and not a measurement.

**The current resync would break the chain.** It cancels anything not derived from a future primary, it switches off one-time alarms once they ring, and it ignores edits that do not change the time. All three need changes before any challenge UI matters.

**Primary recommendation:** Make the first plan a device probe of a 60-second chain, with a user checkpoint on the result. Build the BirdiCore rules in parallel, and build nothing that depends on DEC-02's spacing until the probe passes.

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Chain slots, caps, which backup to cancel, 30 min deadline | BirdiCore | `AlarmScheduler` applies it | Pure time logic, Linux-tested |
| "Is a challenge unfinished?" (HS-14), lock rule (D-05) | BirdiCore | App coordinator, `AlarmLibrary` | One rule, so every route agrees |
| Shake detection, mantra matching, EXIF date rule, object catalog | BirdiCore | App adapters feed samples | Testable without hardware |
| Heavy Sleeper occurrence record | App, UserDefaults | none | Per device, like the AlarmKit id map (DEC-12) |
| Schedule, cancel, stop | `AlarmKitEngine` | `AlarmScheduler` | Existing single seam |
| "Open challenge" button | App target `LiveActivityIntent` | AlarmKit system alert | The intent runs in the app process |
| Challenge screen | SwiftUI in `ActiveAlarmWindow` | `ChallengeCoordinator` (new) | Already sits above sheets (Phase 2 D-25) |
| Camera, microphone, motion, Vision, Speech | App services behind protocols | none | CI has no such hardware |
| Results | SwiftData `WakeRecord` | none | Fields already exist |

## Standard Stack

### Core

| Library | Version | Purpose | Why Standard |
|---------|---------|---------|--------------|
| AlarmKit | iOS 26.0+; `Alert(title:secondaryButton:secondaryButtonBehavior:)` is 26.1+ | Chain and alert button | Already in use [CITED: developer.apple.com/documentation/alarmkit/alarmpresentation/alert-swift.struct/init(title:secondarybutton:secondarybuttonbehavior:)] |
| AppIntents | `LiveActivityIntent` iOS 17+, `supportedModes` iOS 26+ | Open the app from the alert | `openAppWhenRun` is deprecated in favour of `supportedModes` [CITED: developer.apple.com/documentation/appintents/appintent/openappwhenrun] |
| Speech | iOS 26.0+ | On-device transcription | Required by HS-05 [CITED: developer.apple.com/documentation/speech/speechanalyzer] |
| Vision `ClassifyImageRequest` | iOS 18+, only `revision2` listed | Photo Hunt | Required by HS-06 [CITED: developer.apple.com/documentation/vision/classifyimagerequest/revision-swift.enum] |
| AVFoundation | `AVCaptureSession`, `AVCapturePhotoOutput` | Live camera | System framework |
| PhotosUI, ImageIO | `PhotosPicker`, `CGImageSource` | Privacy Photo Picker and EXIF | No library permission needed |
| CoreMotion | `CMMotionManager` | Shake | System framework |

**iOS 27 only, do not use:** `AnalyzerInputConverter` and `CaptureInputSequenceProvider` appear in Apple's current sample code but need iOS 27 [CITED: developer.apple.com/documentation/speech/analyzerinputconverter]. CI picks the newest `Xcode_26*.app` and the target is iOS 26.0, so convert audio with `AVAudioConverter`.

### Alternatives Considered

| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| Cancel only the next backup | Schedule a shifted chain, then cancel the old one | Closer to 60 s, but up to 29 daemon calls per pause, and overlap if the app dies half way |
| `SpeechTranscriber` | `DictationTranscriber` | Apple's suggestion for older hardware [CITED: developer.apple.com/documentation/speech/speechtranscriber]. Optional; Tap is a sufficient fallback |
| Built-in classifier | Bundled CoreML model | Only if device tests show poor results |

**Installation:** none. System frameworks only.

## Package Legitimacy Audit

Not applicable. This phase installs no external packages.

## Architecture Patterns

### System Architecture Diagram

```
 save / resync --> BirdiCore: primaries + checks (cap 64), then chains for nearest 3
                      |
                      v
            AlarmKit: T, T+1 ... T+29 min      UserDefaults: occurrence record
                      |                         (config copy, deadline, progress)
        +-------------+--------------+                     |
     Stop / button press     "Open challenge"              |
     ends this ring only     app to foreground             |
        |                    (unlock expected)             |
        v                            v                     v
   next backup rings  --->  HS-14 rule: T <= now < T+30 and not completed
   (app not needed)                  |
                                     v
                      Challenge screen; current ring stopped (D-02)
                                     |
              real attempt --> lastProgressAt --> cancel only the next backup
                                     |
            +------------------------+-----------------------+
         completed                                     T+30 reached
   mark done, cancel chain,                    mark backupChainExhausted,
   write WakeRecord, unlock edits              message, unlock edits
```

### Recommended Project Structure

```
Packages/BirdiCore/Sources/BirdiCore/
  BackupChain.swift         slots, caps, nextCancellation
  ChallengeSession.swift    occurrence record, active rule, lock rule, progress
  ShakeDetector.swift  MantraMatcher.swift  PhotoRules.swift  PhotoObjectCatalog.swift
Birdi/Intents/OpenChallengeIntent.swift
Birdi/Services/ChallengeCoordinator.swift
Birdi/Services/Challenges/   ShakeSource, MantraListener, PhotoClassifier, CameraSource (protocol + fake each)
Birdi/Views/Challenge/       one view per type plus the shared frame
Birdi/Views/Editor/HeavySleeperSection.swift
```

### Pattern 1: A stored occurrence record, not the ring, decides what is on screen

After a force-quit no Birdi code ran when the alarm rang, so nothing can depend on having seen it. When a chain is scheduled, store one record per occurrence in UserDefaults: `OccurrenceRef`, alarm time, deadline (T+30 min), a copy of `HeavySleeperConfig`, the chosen photo object, progress count, `lastProgressAt`, current type, fallback reason, completed flag.

- **Active rule (HS-14):** `alarmTime <= now < deadline && !completed`. Evaluate it on launch, on scene active, after each resync, and with a timer, the way `WakeUpPromptCoordinator.evaluate()` works.
- Remove the record when its occurrence is skipped, edited away or dismissed early before it rings.
- **The route must not follow the ring.** Today `.ended` clears the Active Alarm route [VERIFIED: Birdi/Services/BedsideCoordinator.swift:304-319, `case .ended(let id):` ... `setRoute(session == nil ? nil : .bedside)`]. D-02 stops the ring on opening, so a challenge hung on that route would close itself at once.
- `slideToWake()` must refuse a Heavy Sleeper occurrence.
- **D-08:** pick the object once and store it. Relaunching must not reroll it.

### Pattern 2: Cancel only the next backup (D-01)

```swift
// BirdiCore. Call about once a second while the challenge is on screen, and after each attempt.
public func nextBackupToCancel(
    scheduled: [Date], now: Date, lastProgressAt: Date?,
    quiet: TimeInterval = 60, lead: TimeInterval = 10
) -> Date? {
    guard let lastProgressAt, let next = scheduled.filter({ $0 > now }).min() else { return nil }
    guard next.timeIntervalSince(now) <= lead,
          next.timeIntervalSince(lastProgressAt) < quiet else { return nil }
    return next
}
```

- **Killed, suspended or locked:** the timer stops, nothing is cancelled, and the next slot rings.
- **Do not reschedule cancelled slots.** `resyncAll` runs after every AlarmKit change and would put them back. Keep cancelled slot dates in the occurrence record and exclude them from the desired set.
- **A ring during an open challenge** keeps ringing until the next real attempt, which stops it. An open screen is not progress (D-03). For Mantra and Photo Hunt, let "Start speaking" or "Take photo" stop the current ring without counting as progress, or the microphone hears the alarm.
- **When several alarms are alerting and Birdi is running,** stop the older ones and keep the newest.
- The 10 s lead is `[ASSUMED]`. Measure cancel latency in the probe.

### Pattern 3: Chain slots and limits

- **Slots:** T+1 to T+29 min, 29 alarms. HS-09 says up to T+30, but a ring that starts at T+30 would sound after the cap (D-04), and a suspended app cannot stop it.
- **Limit:** Apple gives no number: "There is no set number as a limit", and the device "may impose a limit" [CITED: developer.apple.com/forums/thread/797158]. This phone held 200 probe alarms without refusal, with 0 Birdi alarms present [VERIFIED: .planning/phases/01-core-alarm-engine-local-data/01-SPIKE.md:48, "The probe scheduled 200 alarms with no refusal, so the real limit is greater than 200"].
- **Budget:** existing cap `WindowPolicy(windowDays: 14, maxScheduledAlarms: 64, maxWakeUpChecks: 32)` [VERIFIED: Packages/BirdiCore/Sources/BirdiCore/OccurrenceCalculator.swift:16]. Chains for the nearest **3** Heavy Sleeper occurrences add 87, for 151 in total. Every occurrence in 14 days would need up to 406 backups and does not fit.
- **Consequence:** the fourth and later occurrences get their chain on a later resync. If Birdi does not run for days and the background refresh does not fire, they ring once without backups. Completing a challenge opens Birdi, which refreshes the chains.
- **Order:** schedule all primaries and checks first, then chains, nearest first. The current loop follows fire date order, so at the limit a chain would push out tomorrow's primary.
- **Collisions:** a developer reports two of their alarms in the same minute both staying silent [CITED: developer.apple.com/forums/thread/855535]. Drop any slot within 30 s of another Birdi alarm, and merge slots shared by two chains. Clock app alarms cannot be detected.
- **Wake-Up Check (HS-12):** the check rings at T + delay + 60 s, which is exactly on a slot. Let the check take that slot and carry the challenge button. After the challenge is completed before the check, cancel the whole chain (HS-09) and then schedule backups from the check time + 60 s to the original T+29. The check alarm itself stays scheduled throughout. This applies D-04 to the original alarm time.

**Resync changes needed:**

| Today | Change |
|-------|--------|
| `OccurrenceKind` has `case primary` and `case wakeUpCheck` [VERIFIED: Packages/BirdiCore/Sources/BirdiCore/Occurrence.swift:3-6] | Add `backup`. `reconcile` must treat a past backup as neither a dismissal nor an unanswered check |
| Entries not desired are cancelled; only checks are exempt (`return occurrence.kind == .wakeUpCheck`) [VERIFIED: Birdi/Services/AlarmScheduler.swift:337-339] | Build an active chain from the occurrence record, independent of the alarm being enabled |
| One-time alarms are disabled once they ring (SCHED-05) | Must not cancel the running chain |
| The diff compares only alarm, fire date and kind [VERIFIED: Packages/BirdiCore/Sources/BirdiCore/Resync.swift:129, `let desiredKeys = Set(desired.map(\.key))`] | Store a configuration signature per entry (Pitfall 3) |

### Pattern 4: Open challenge (HS-13)

```swift
struct OpenChallengeIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Open challenge"
    static let isDiscoverable = false
    static var supportedModes: IntentModes { .foreground(.immediate) }
    @Parameter(title: "Alarm ID") var alarmID: String
    init() { alarmID = "" }
    init(alarmID: UUID) { self.alarmID = alarmID.uuidString }
    @MainActor func perform() async throws -> some IntentResult {
        ChallengeLaunch.shared.requested(alarmID)   // then the HS-14 rule runs
        return .result()
    }
}
// AlarmKitEngine, only when metadata.hasChallenge:
//   secondaryButton: AlarmButton(text: "Open challenge", textColor: .white, systemImageName: "figure.walk")
//   secondaryButtonBehavior: .custom
//   .alarm(schedule:attributes:secondaryIntent: OpenChallengeIntent(alarmID: id), sound:)
```

| Question | Finding |
|----------|---------|
| Does the button stop the ring? | No. Two developers report `.custom` leaves the alarm ringing [CITED: wakrapp.com/engineering/alarmkit-mission-alarm, wakeprint.app/developers/alarmkit-stop-snooze]. Birdi stops it when the challenge appears (D-02) |
| Unlock? | Expect Face ID or passcode before the app appears `[ASSUMED]`. The ring should continue meanwhile. HS-13 requires a device check |
| After a reboot? | The secondary intent "is only available after first unlock" [CITED: developer.apple.com/documentation/alarmkit/alarmmanager/alarmconfiguration] |
| What does Stop allow? | It silences the ring before app code runs. A `stopIntent` can then run code, but on 26.2.1 it was reported skipped when an unlocked user dismissed the banner [CITED: developer.apple.com/forums/thread/815064]. Never depend on it. The chain does not need one |
| Side and volume buttons | "Any physical button that causes a reaction from AlarmKit will stop the currently alerting alarm", and one press dismisses all alerting alarms [CITED: developer.apple.com/forums/thread/797158]. The next backup covers this |
| Birdi hidden or behind Face ID | Its alarms "silently fail" (same FAQ). Worth a line in the editor footer |

**D-02 trap:** with Birdi open in Bedside Mode at T, showing the challenge automatically would silence the alarm before it wakes anyone. In the foreground, show the Active Alarm with a "Start challenge" button and let it ring. Go straight to the silent challenge only when the user opened Birdi, meaning the intent ran or the scene came from `.background`. `.inactive` to `.active` does not count, because Control Center causes it.

**Silencing order:** stop the pre-alarm loop, then `engine.stop(id:)` for every alerting Birdi alarm. Use `stop`, not `cancel`, for a ringing alarm. `stop` deletes a one-shot [CITED: developer.apple.com/documentation/alarmkit/alarmmanager/stop(id:)].

### Pattern 5: Mantra (HS-05)

**Permission finding to record for HS-05: microphone only.** Apple says the speech recognition authorization "only applies to speech recognition using SFSpeechRecognizer" [CITED: developer.apple.com/documentation/speech/asking-permission-to-use-speech-recognition]. Another Apple page says to include `NSSpeechRecognitionUsageDescription` "if your app uses the Speech framework". Add the key, but do not call `SFSpeechRecognizer.requestAuthorization`, so there is no second prompt. This differs from the wording of HS-05 and HS-11, so confirm on the device that no speech prompt appears.

| Step | When | Rule |
|------|------|------|
| `SpeechTranscriber.isAvailable` | Editor and ring | False: offer Tap. Apple publishes no device list; iPhone 11 and the simulator are reported unsupported, iPhone 12 and later work. The user's iPhone17,1 should work |
| `supportedLocale(equivalentTo:)` | Editor | `nil`: explain and offer another type. Use a locale that matches the phrase |
| Microphone permission | Editor, on choosing Mantra | `AVAudioApplication.requestRecordPermission()` |
| Model download | Editor | `AssetInventory.assetInstallationRequest(supporting:)`, then `downloadAndInstall()`. Needs network once, then persists |
| `AssetInventory.status(forModules:)` | Each foreground and at the ring | Not `.installed`: use Tap. Never download at ring time. The system may drop unused assets |

- **Audio:** `AVAudioEngine` input tap, `AVAudioConverter` to `bestAvailableAudioFormat(compatibleWith:)`, then `AnalyzerInput`. Request volatile results so progress shows quickly.
- **Session:** stop the ring first, then activate `.playAndRecord` with `.defaultToSpeaker`. Avoid `.record`, which silences "virtually all output on the system" [CITED: developer.apple.com/documentation/avfaudio/avaudiosession/category-swift.struct/record] and might mute a backup ring.
- Expect a ringing backup to interrupt the microphone `[ASSUMED]`. Restart listening after the ring is stopped.
- **Matching (D-13, D-14):** lowercase, strip punctuation, expand "I'm". Two words match if equal, or if both have 4 or more letters and differ by one edit. Accept a repetition when at least 75% of the words match in order. Count three non-overlapping repetitions, and count only finalized text so revised results are not counted twice. A Python prototype accepted "I'm a wake and ready for a day" and rejected "awake ready day" and unrelated speech.
- **Progress (D-03):** new text containing at least one phrase word, so a television does not hold off the backups. Do not store or log transcripts.

### Pattern 6: Shake (HS-03)

Raw accelerometer data needs no permission: Apple lists the usage key as "Not required" for accelerometer and gyroscope data [CITED: developer.apple.com/documentation/technologyoverviews/device-sensors]. Do not use `CMPedometer` or activity APIs, which do.

Sample at 50 Hz. The magnitude includes gravity, about 1.0 g at rest. Count a shake when it reaches 2.0 g, re-arm below 1.3 g, and require 0.25 s between counts. These numbers are `[ASSUMED]`; tune them on the phone. Feed `(timestamp, x, y, z)` to a pure `ShakeDetector`. If `isAccelerometerAvailable` is false, use Tap.

### Pattern 7: Photo Hunt objects (HS-06)

Three published dumps of the classifier's identifiers, from 2021 to 2023, are identical at 1,303 labels. **Two of the five current defaults fail:** there is no `toothbrush`, and `sink` exists only as `kitchen_sink`. "coffee mug" and "shoe" are named `mug` and `shoes`. Current defaults: `["coffee mug", "toothbrush", "shoe", "chair", "sink"]` [VERIFIED: Packages/BirdiCore/Sources/BirdiCore/Configs.swift:134].

Every label below was checked against those dumps. Whether each object is recognized reliably is untested.

| id | Name | Labels accepted | Default |
|----|------|-----------------|---------|
| mug | Mug or cup | `mug`, `cup` | yes |
| shoe | Shoe | `shoes`, `sneaker`, `footwear`, `sandal` | yes |
| chair | Chair | `chair`, `chair_other`, `folding_chair`, `swivel_chair`, `armchair` | yes |
| sink | Sink or faucet | `kitchen_sink`, `kitchen_faucet`, `bathroom_faucet` | yes |
| refrigerator | Refrigerator | `refrigerator` | yes, replaces toothbrush |
| microwave | Microwave | `microwave` | |
| toaster | Toaster | `toaster`, `toaster_oven` | |
| kettle | Kettle or teapot | `kettle`, `teapot` | |
| stove | Stove or oven | `stove`, `oven`, `kitchen_oven` | |
| toilet | Toilet | `toilet_seat` | |
| washer | Washing machine | `laundry_machine` | |
| trash_can | Trash can | `trash_can` | |
| television | TV | `television` | |
| plant | Plant | `plant`, `decorative_plant` | |
| backpack | Backpack | `backpack` | |
| umbrella | Umbrella | `umbrella` | |

- Leave out things reachable from bed: pillow, bed, lamp, clock, book, phone.
- **Saved alarms already hold the old strings.** Map `coffee mug` to `mug`, keep `shoe`, `chair` and `sink`, turn `toothbrush` into `refrigerator`, drop unknown ids, and use the defaults if the list ends up empty.
- Add a CI test that every catalog label is in `ClassifyImageRequest().supportedIdentifiers`. If the simulator cannot answer, run it in the Lab on the device.
- Use a shutter button, not continuous recognition, because "photo taken" is the attempt (D-03). Pass the image orientation.
- Start with Apple's high-precision filter, `hasMinimumRecall(0.01, forPrecision: 0.9)` [CITED: developer.apple.com/documentation/vision/classifying-images-for-categorization-and-search]. Show the top labels in the Lab and loosen it if real objects are rejected.

### Pattern 8: Privacy Photo Picker (HS-07)

- `PhotosPicker` runs out of process and needs no library permission. All image metadata is included by default; the user can remove location [CITED: developer.apple.com/videos/play/wwdc2023/10107].
- Load `Data`, never `Image` or `UIImage`, which lose metadata. Use `matching: .images` and `preferredItemEncoding: .current`. Read with `CGImageSourceCopyPropertiesAtIndex`, classify the same bytes, then release them.
- **Date:** `kCGImagePropertyExifDateTimeOriginal` is `yyyy:MM:dd HH:mm:ss` with no zone. Parse with `en_US_POSIX` and the Gregorian calendar. Use `kCGImagePropertyExifOffsetTimeOriginal` (for example `+05:30`) when present, otherwise the current time zone.
- **Rule:** `alarmTime <= taken <= now + 60 s`. No date: reject with a clear message. A wrong guess is possible only without an offset, around a time zone or DST change.
- Taking the photo in the Camera app suspends Birdi, so backups keep ringing until the user returns. That follows from D-01.

### Pattern 9: Permissions, messages and the 30 minute end

| Challenge | Permission | Info.plist | Status |
|-----------|-----------|------------|--------|
| Shake, Tap | none | none | |
| Mantra | Microphone | `NSMicrophoneUsageDescription` | **Must be rewritten.** It now says "Birdi never records you" [VERIFIED: project.yml:41] |
| Mantra | none requested | `NSSpeechRecognitionUsageDescription` | Add |
| Photo Hunt, camera | Camera | `NSCameraUsageDescription` | Add; without it the app is terminated |
| Photo Hunt, picker | none | none | |

- Ask in the editor when the type is chosen. At ring time only read the status. Anything other than authorized means Tap plus the HS-11 message, never a prompt.
- Check status on every foreground too, so the user learns the evening before.
- **At T+30:** if Birdi is running, stop the ring. On any later run, a record past its deadline and not completed sets `backupChainExhausted`. Pre-schedule a local notification with the HS-10 text at T+30 and remove it on completion. If notifications are denied, show it on Home at the next open.
- Use a notification id prefix of its own. The Wake-Up Check sync removes stale ids under its prefix.

### Pattern 10: The lock (D-05) and I'm Up (D-06)

- Enforce the lock in `AlarmLibrary` (`update`, `setEnabled`, `delete`, `skipNext`) and not only in views.
- **"Ring Alarms on This Device" is another way out:** turning it off cancels everything except the alarm ringing now. Disable it while a challenge is active.
- I'm Up before T starts a challenge with no ring and no lock. On completion call the existing `imUp`. If abandoned, the alarm rings as planned. Both buttons need it: the Home card and Bedside.

### Anti-Patterns to Avoid

- **Cancel then reschedule for the pause:** a kill in between leaves a gap. WWDR states AlarmKit has no atomic alternative [CITED: developer.apple.com/forums/thread/852856].
- **Scheduling backups when the alarm rings:** Birdi may not be running.
- **Treating `.alerting` as audible.** It only means not stopped.
- **Playing Birdi's own tone.** It would break D-02 and dies on force-quit.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Ringing after a force-quit | Background audio, silent loops | Pre-scheduled AlarmKit alarms | They persist through force-quit and reboot |
| Speech to text | A recognizer or audio buffering scheme | `SpeechAnalyzer` | On device, system managed |
| Object recognition | A trained model | `ClassifyImageRequest` | 1,303 labels, no bundle cost |
| EXIF parsing | A byte parser | ImageIO | HEIC and JPEG handled |
| Photo browsing | A PhotoKit grid | `PhotosPicker` | Avoids the permission |

**Key insight:** write only the rules (slots, matching, thresholds) and keep them in BirdiCore. Everything that must work while Birdi is dead belongs to AlarmKit.

## Common Pitfalls

### Pitfall 1: The untouched chain goes silent
**What goes wrong:** overlapping alerts mute each other [CITED: developer.apple.com/forums/thread/845563].
**Why it happens:** every backup fires while the previous alarm is still alerting if nobody presses Stop.
**How to avoid:** probe first (Open Question 1). In the foreground, stop older alerts.
**Warning signs:** the Lab shows two or more alarms alerting with no sound.

### Pitfall 2: Dense alarms fire late or bunched
**What goes wrong:** a similar chain on iOS 26 was 20 seconds to over 4 minutes late on a locked phone, with some rings bunched [CITED: developer.apple.com/forums/thread/825427]. Overnight lateness is also reported up to the iOS 27.0 RC [CITED: developer.apple.com/forums/thread/846063].
**How to avoid:** Birdi cannot fix it. Measure on the device, and do not promise exact timing in the copy.

### Pitfall 3: Turning Heavy Sleeper on does not reach scheduled alarms
**What goes wrong:** the resync sees the same alarm, date and kind and keeps the old AlarmKit alarm, without the button. From reading the code, tone and label edits have the same problem today.
**How to avoid:** store a signature (label, tone, sunrise time, challenge flag, presentation version). Schedule the replacement first, then cancel the old one. Leave alone anything alerting or due within 2 minutes. Bumping the version also fixes alarms scheduled by older builds.

### Pitfall 4: The repo guards and strings
**What goes wrong:** guard 14 allows `AVAudioSession` only in `AudioEngine.swift`, so the microphone code fails CI.
**How to avoid:** extend its allow-list to the one Mantra file, and extend the CI Info.plist step to the new keys.

### Pitfall 5: The screen locks mid-challenge
**What goes wrong:** auto-lock suspends Birdi and the backups resume.
**How to avoid:** set `isIdleTimerDisabled` while a challenge is on screen and clear it on completion, deadline or background. Coordinate with `BedsideSession`, which also owns that flag.

### Pitfall 6: Relaunch resets progress
**How to avoid:** save the count and type after each attempt. Otherwise a crash at 49 of 50 starts over, or a relaunch undoes the fallback.

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| `openAppWhenRun` | `supportedModes: .foreground(.immediate)` | iOS 26 | Use the new form |
| `Alert(title:stopButton:...)` | `Alert(title:secondaryButton:...)` | iOS 26.1 | Keep both branches, as `makeAlert` does |
| `SFSpeechRecognizer` | `SpeechAnalyzer` | iOS 26 | No speech prompt |
| `interruptionNotification` | Audio life-cycle notifications | iOS 27 | Not available in Xcode 26 |

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | A 60 s chain is audible when nobody touches the phone | Summary | **Critical.** DEC-02 must change |
| A2 | Cancelling 10 s ahead reliably prevents a ring | Pattern 2 | Rings during progress; raise the lead |
| A3 | 151 alarms fit with real alarms present | Pattern 3 | Far chains are missing until the next resync |
| A4 | "Open challenge" asks for unlock, then opens Birdi | Pattern 4 | HS-13 needs another route |
| A5 | No speech prompt appears | Pattern 5 | Add the request in the editor |
| A6 | A ringing backup interrupts the microphone and listening can restart | Pattern 5 | Mantra sticks; restart by hand |
| A7 | Shake numbers | Pattern 6 | Too easy or too hard |
| A8 | The classifier recognizes the listed objects at home | Pattern 7 | Trim the list, loosen the filter |
| A9 | Label list is unchanged on iOS 27 | Pattern 7 | The supported-label test catches it |
| A10 | `PhotosPicker` presents from the separate Active Alarm window | Pattern 8 | Present from the main window |

## Open Questions (RESOLVED)

1. **Does an untouched 60-second chain stay audible on iOS 27.2.1? (blocks DEC-02, D-01, HS-09)**
   - RESOLVED for planning: gated by D-15. The phone test comes first (plan 03-01); on failure execution stops and the user is asked.
   - What we know: the 26.6.2 report above. The Phase 1 burst of 5 alarms, 2 minutes apart, "worked fine", but nobody recorded whether each was stopped before the next.
   - What's unclear: the locked case on this phone.
   - Recommendation: probe first. **If it goes silent, ask the user.** The likely alternative is one long ring (one developer logged the sound ending after 900 s), backups scheduled by a `stopIntent` when Stop is pressed, and a few sparse pre-scheduled backups as a safety net. That is weaker after a force-quit and changes a locked decision.

2. **"At 30 minutes they stop" cannot be guaranteed when Birdi is not running (D-04, HS-10)**
   - RESOLVED by D-17: no new ring starts at or after 30 minutes; the T+29 ring may run past it.
   - What we know: there is no API to end an unattended alert [CITED: developer.apple.com/forums/thread/852856]. The T+29 ring can sound past T+30 if nobody touches the phone and Birdi is suspended.
   - Recommendation: tell the user. Wording to confirm: "no new ring starts after 30 minutes".

3. **Is 1 to 2 minutes acceptable for "resume after about 60 s"? (D-01)**
   - RESOLVED by D-16: yes.
   - Recommendation: accept it. It is the price of never leaving a gap. Confirm in the same checkpoint.

4. **Does a Wake-Up Check get its own 30 minutes? (HS-12, D-04)**
   - RESOLVED by D-18: no, it ends 30 minutes after the original alarm.
   - Recommendation: no. End at the original T+30, which leaves 14 to 26 minutes depending on the delay.

5. **Two Heavy Sleeper alarms within 30 minutes of each other**
   - RESOLVED: recommendation adopted as an assumption in plans 03-05 and 03-12.
   - Recommendation: one completed challenge satisfies every alarm that has already rung. The later alarm still rings if it has not rung yet.

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| swift | BirdiCore tests locally | no | none | ci-linux |
| podman | `scripts/swift-test-core.sh` | **no**, `podman: command not found` | none | ci-linux, or install podman |
| gh | CI runs | yes | logged in as dekay7 | none |
| Xcode 26 | App build and tests | CI only | `macos-26` runner | none |
| iPhone, iOS 27.2.1 | All device checks | yes, the user's | iPhone17,1 | none |

**Missing dependencies with no fallback:** none.

**Missing dependencies with fallback:** no local Swift at all. Every red/green step needs `scripts/ci-verify.sh ci-linux.yml`, which pushes a temporary `ci/verify-*` branch and not `main`. Installing podman restores the local loop and is worth asking for, since this phase has a lot of BirdiCore logic.

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Swift Testing (BirdiCore, BirdiShared), XCTest (BirdiTests) |
| Config file | `Packages/*/Package.swift`, `project.yml` |
| Quick run command | `bash scripts/swift-test-core.sh` (needs podman), else `bash scripts/ci-verify.sh ci-linux.yml` |
| Full suite command | `bash scripts/ci-verify.sh ci-macos.yml` |

Recent CI runs took about 1m16s on Linux and 8 to 9 minutes on macOS.

### Phase Requirements → Test Map

Quick means the quick run command, Full the full suite. No test file below exists yet.

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| HS-01 | Counts limited to 25, 50, 100, 200; old object names mapped | unit | Quick, `HeavySleeperConfigTests` | ❌ Wave 0 |
| HS-02 | Completion stops the ring, cancels the chain, writes the record | unit with fakes | Full, `ChallengeCoordinatorTests` | ❌ Wave 0 |
| HS-03 | Threshold, re-arm, minimum interval | unit, plus device tuning | Quick, `ShakeDetectorTests` | ❌ Wave 0 |
| HS-04 | Count; the button moves and stays on screen | unit | Quick, `TapChallengeTests` | ❌ Wave 0 |
| HS-05 | Matching, three repetitions, fallbacks | unit, plus device for microphone and prompts | Quick, `MantraMatcherTests` | ❌ Wave 0 |
| HS-06 | Catalog labels all supported; pick is stable | unit, plus device for real objects | Full, `PhotoClassifierTests` | ❌ Wave 0 |
| HS-07 | Date with offset, without offset, missing, too old, in the future | unit | Quick, `PhotoRulesTests` | ❌ Wave 0 |
| HS-08 | 5 s hold switches to Tap with the usual count | unit, plus manual | Full, `ChallengeCoordinatorTests` | ❌ Wave 0 |
| HS-09 | Slots, caps, order, next cancellation, resync keeps an active chain | unit, plus device | Quick, `BackupChainTests`; Full, `BackupChainSchedulerTests` | ❌ Wave 0 |
| HS-10 | Deadline marks exhausted once; message queued | unit | Full, `ChallengeCoordinatorTests` | ❌ Wave 0 |
| HS-11 | Each denied state gives Tap and the exact text | unit | Full, `ChallengePermissionTests` | ❌ Wave 0 |
| HS-12 | Check carries the challenge and takes the slot | unit | Quick, `BackupChainTests` | ❌ Wave 0 |
| HS-13 | Button on primary, backup and check | unit, **device required** | Full, `AlarmKitEngineTests` | ❌ Wave 0 |
| HS-14 | Active rule from stored data only | unit | Quick, `ChallengeSessionTests` | ❌ Wave 0 |

### Device probe (first plan, extends the AlarmKit Lab)

| # | Probe | Pass |
|---|-------|------|
| P1 | 6 alarms 60 s apart, phone locked, untouched for 8 minutes | Sound never stops for long |
| P2 | Same, pressing Stop each time | Each one rings; note the lateness |
| P3 | Same as P1 with Birdi open | Audible, or fixed by stopping older alerts |
| P4 | "Open challenge" from the Lock Screen, Birdi force-quit | Unlock, then the app; note if it keeps ringing |
| P5 | Cancel an alarm 10, 5 and 2 s before it is due | It does not ring |
| P6 | One press of a volume or side button | Only the current ring ends |

### Sampling Rate
- **Per task commit:** quick run command
- **Per wave merge:** full suite
- **Phase gate:** full suite green and the device checks for HS-05, HS-06, HS-09 and HS-13 done before `/gsd-verify-work`

### Wave 0 Gaps
- [ ] Every test file in the map
- [ ] Fakes for motion, listening, camera, classifier and permissions
- [ ] Lab chain probe
- [ ] Decision on podman

## Security Domain

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | no | No accounts. The device unlock stays iOS's job |
| V3 Session Management | no | none |
| V4 Access Control | yes | Lock enforced in `AlarmLibrary`; permissions asked for only when a challenge needs them |
| V5 Input Validation | yes | Clamp counts, limit mantra length, reject an empty phrase, treat intent ids and EXIF as untrusted |
| V6 Cryptography | no | none |

### Known Threat Patterns for iOS

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| Forged or stale intent id completes a challenge | Spoofing | The intent only opens the screen. It never cancels or completes anything |
| Corrupt occurrence record cancels alarms | Tampering | An unreadable record cancels nothing. Keep the existing rule that a failed read pauses the pass |
| Photos, audio or transcripts leak | Information disclosure | Memory only, no logging, no network (guard 2) |
| A bug makes the alarm impossible to stop | Denial of service | Fixed deadline, escape hatch to Tap, and Tap needs no permission or hardware |
| Edited EXIF date or a changed clock | Tampering | Accepted. The user can only fool themselves |

## Sources

### Primary (HIGH confidence)
- Repo files read this session, cited inline
- developer.apple.com documentation for AlarmKit, AppIntents, Speech, Vision, PhotosUI, ImageIO, CoreMotion and AVFAudio, including availability metadata
- Python simulation of Pattern 2 and prototype of the mantra matcher, run this session

### Secondary (MEDIUM confidence)
- Apple staff answers: forums 797158 (AlarmKit FAQ), 852856 (no alert timeout, no atomic swap), 801197 and 802863 (SpeechTranscriber hardware)
- Label dumps: gists by ktustanowski, alexdong and mikeparisstuff, identical

### Tertiary (LOW confidence)
- Developer reports without an Apple answer: forums 845563, 825427, 846063, 855535, 815064, 806765
- Developer posts: wakeprint.app, wakrapp.com, note.com/shu_game, dev.to/lightning_llc; alarmpop.app (marketing)

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH. Availability read from Apple's documentation
- Architecture: MEDIUM. The rules are testable, but the chain rests on A1
- Pitfalls: MEDIUM. Several come from single developer reports

**Research date:** 2026-12-26
**Valid until:** 2027-01-09. AlarmKit behaviour changes between iOS releases, so repeat the probe after an iOS update
