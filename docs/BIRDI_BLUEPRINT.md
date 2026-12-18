# Birdi: Finalized Engineering & Product Blueprint (v1.2)

## 1. Product Vision & Principles
* **What Birdi Is:** A native iOS alarm and sunrise wake-up app (Swift, SwiftUI, iOS 26+) that wakes users gently with a simulated screen sunrise, pre-alarm soundscapes, and Apple Watch haptic taps, backed by reliable `AlarmKit` alarms and optional Heavy Sleeper challenges.
* **Privacy & Ownership:** Zero accounts, zero telemetry, zero third-party analytics. All data lives on-device in v1, with CloudKit Private Database sync unlocked in the paid phase.
* **Function First, Polish Later:** Initial phases prioritize reliable alarm scheduling, modular permissions, and clean native SwiftUI layouts (`Form`, `List`, `Sheet`, dark-mode-first). Visual polish is deferred to Phase 6.
* **Mascot Restraint:** Birdi has a minimal, cute bird mascot used **only** in three places: (1) App Icon, (2) Empty Alarms state, and (3) Morning Briefing header. Nowhere else.
* **Copy Style:** All user-facing notifications, alerts, and tips must be short, plain English, and **never use em dashes**.
* **Linux-First Authoring:** Manage the Xcode project declaratively using **XcodeGen** (`project.yml`) so coding agents on Linux never manually edit `.pbxproj` files.
* **Explicit v1 Non-Goals (Deferred to v2):**
  * Snooze functionality (intentionally omitted from v1).
  * Wind-Down / bedtime sunset routine.
  * Anti-doomscrolling / Morning App Blocking (`FamilyControls`, `ManagedSettings`, `DeviceActivityMonitor`).

---

## 2. Toolchain & Account Tier Strategy

### Build & Deploy Toolchain
* **Authoring:** Linux. All source, `project.yml`, and package manifests are plain text.
* **Linux-side tests:** `BirdiCore` (pure Swift, no Apple frameworks) runs under `swift test` on Linux. This is where scheduling, DST, skip, backup-chain, and streak logic lives so most logic bugs are caught without a Mac.
* **CI (every push / PR):** GitHub Actions macOS runners run `xcodegen generate`, build all targets for the simulator, and run unit tests.
* **CI (deploy, `main` or manual dispatch):** Builds a signed archive and uploads it to **TestFlight**. Builds install over the air on iPhone and Apple Watch. No local Mac is required.
  * Signing uses an **App Store Connect API key** (`.p8`, key ID, issuer ID) stored as GitHub Actions secrets, with `xcodebuild -allowProvisioningUpdates -authenticationKeyPath ...` (or fastlane `match` if automatic signing proves flaky on CI).
  * Build number = GitHub run number. TestFlight builds expire after 90 days, which is not a constraint for daily use.
* **Why no local Mac:** The available 2018 MacBook Air tops out at macOS Sonoma 14.x and cannot run Xcode 26 (needs macOS 15.6+), which is required for the iOS 26 SDK and AlarmKit.

### Account Tier: Paid From Day 1, Features Still Phased
Birdi enrolls in the **$99/year Apple Developer Program before Phase 1** so CI can sign and ship to TestFlight. The feature phasing is unchanged: App Groups, CloudKit, HomeKit, and WeatherKit stay out until Phase 5 so early phases stay small. The protocol-first rules below remain, because they keep the core testable and the Phase 5 swap clean.

* Register bundle IDs for `Birdi`, `BirdiWidgets`, and `BirdiWatch` once and keep them stable.
* Enable only the capabilities each phase needs; add entitlements (App Groups, iCloud, HomeKit, WeatherKit) in Phase 5.

### Architectural Rules for Phase 5 Portability
1. **CloudKit-Safe `SwiftData` Schema from Day 1:** Even though iCloud Sync stays off in Phases 1 through 4, use **no `@Attribute(.unique)`**, provide **default values on every property**, and keep any future relationships optional in `WakeAlarm` and `WakeRecord`.
2. **Versioned Schema from Day 1:** Wrap models in a `VersionedSchema` + `SchemaMigrationPlan` (`BirdiSchemaV1`). Embedded `Codable` config structs implement `init(from:)` with `decodeIfPresent` for every field so adding fields later never breaks stored alarms.
3. **Protocol-First Stubs for Paid Frameworks:** Define `protocol LightControlService` and `protocol WeatherProvider` in `BirdiShared`.
   * Phases 1 through 4: Inject `NoOpLightControlService` and `NoOpWeatherProvider` (hide or disable those UI rows).
   * Phase 5 (Paid): Swap in `HomeKitService` and `WeatherKitService` without touching `SunriseEngine` or `BriefingService`.
4. **No App Groups in Phases 1 through 4:** Pass display data (alarm label, sunrise time, challenge flag) directly in the `BirdiAlarmMetadata` payload (conforming to AlarmKit's `AlarmMetadata` protocol) so `BirdiWidgets` renders Lock Screen and Dynamic Island alerts without needing an App Group container.

---

## 3. Targets & Module Architecture (`project.yml`)

| Target / Package | Type | Responsibility | Key Frameworks |
|---|---|---|---|
| **`BirdiCore`** | Local Swift Package (Linux-testable) | Pure logic: occurrence calculation (DST rules, rolling window), skip handling, backup-chain timing, Wake-Up Check timing, streak computation, `.birdi` DTOs + schema validation. | `Foundation` only |
| **`BirdiShared`** | Local Swift Package | CloudKit-safe `SwiftData` models, `Codable` config structs, `LightControlService` & `WeatherProvider` protocols, `BirdiAlarmMetadata`. Depends on `BirdiCore`. | `SwiftData`, `AlarmKit`, `AppIntents` |
| **`Birdi`** | iOS App | SwiftUI views, Bedside Mode, Sunrise Engine, Audio Engine, Heavy Sleeper challenges, Morning Briefing, Settings. | `SwiftUI`, `AVFoundation`, `CoreMotion`, `Speech`, `Vision`, `EventKit`, `PhotosUI`, `UserNotifications`, `BackgroundTasks` *(Phase 5 adds `HomeKit`, `WeatherKit`, `CoreLocation`)* |
| **`BirdiWidgets`** | Widget Extension | Renders Lock Screen, Dynamic Island, and StandBy `AlarmKit` alerts using `BirdiAlarmMetadata`. | `WidgetKit`, `ActivityKit`, `AlarmKit` |
| **`BirdiWatch`** | watchOS App | Lightweight companion receiving next alarm timestamp via `WatchConnectivity` and scheduling a Smart Alarm session for silent haptic taps at `T - 5 min`. Depends on `BirdiCore` only (AlarmKit is iOS-only). | `WatchKit`, `WatchConnectivity` |

---

## 4. Data Models (`BirdiShared`)

Naming: AlarmKit already defines `Alarm` and `AlarmMetadata`, so Birdi uses **`WakeAlarm`** and **`BirdiAlarmMetadata`** to avoid collisions.

Keep AlarmKit ID mappings strictly local in `UserDefaults` (`[UUID: [ScheduledOccurrence]]` mapping `WakeAlarm.id` to its rolling window of AlarmKit alarm IDs and fire dates, plus any active backup-chain and Wake-Up Check IDs) so each device schedules its own alarms independently.

```swift
import Foundation
import SwiftData

@Model
final class WakeAlarm {
    var id: UUID = UUID()
    var label: String = ""
    var hour: Int = 7                     // Local wall-clock 0...23
    var minute: Int = 0                   // Local wall-clock 0...59
    var repeatDays: [Int] = []            // 1 = Sunday ... 7 = Saturday; empty = one-time
    var isEnabled: Bool = true
    var skippedOccurrence: Date? = nil    // Fire date of the skipped occurrence; cleared once it passes

    // Embedded Codable Configs (custom init(from:) with decodeIfPresent)
    var sunrise: SunriseConfig = SunriseConfig()
    var audio: AudioConfig = AudioConfig()
    var heavySleeper: HeavySleeperConfig = HeavySleeperConfig()

    // Post-Wake
    var wakeUpCheckEnabled: Bool = false
    var wakeUpCheckDelayMinutes: Int = 5

    init(
        id: UUID = UUID(),
        label: String = "",
        hour: Int = 7,
        minute: Int = 0,
        repeatDays: [Int] = [],
        isEnabled: Bool = true
    ) {
        self.id = id
        self.label = label
        self.hour = hour
        self.minute = minute
        self.repeatDays = repeatDays
        self.isEnabled = isEnabled
    }
}

struct SunriseConfig: Codable, Hashable {
    var isEnabled: Bool = true
    var durationMinutes: Int = 20          // 10, 15, 20, or 30
    var useScreenSunrise: Bool = true      // Only takes effect in Bedside Mode
    var homeKitConfigured: Bool = false    // Intent flag (survives sanitized .birdi export)
    var homeKitAccessoryIDs: [UUID] = []   // Phase 5; stripped by default on .birdi export
    var requireAtHome: Bool = true         // Phase 5; skip HomeKit if away from Home
}

struct AudioConfig: Codable, Hashable {
    var preAlarmSoundID: String? = "gentle_birds"  // Bedside Mode only
    var primaryAlarmSoundID: String = "crisp_chime" // Played by AlarmKit; file must ship in the app bundle
    var preAlarmMaxVolume: Float = 0.4     // 0.0...1.0
}

enum ChallengeType: String, Codable, CaseIterable {
    case shake
    case tap
    case mantra
    case photoHunt
}

struct HeavySleeperConfig: Codable, Hashable {
    var isEnabled: Bool = false
    var challengeType: ChallengeType = .shake
    var targetCount: Int = 50              // Default 50 for .shake and .tap
    var movingTapTarget: Bool = false      // Optional difficulty toggle for .tap
    var mantraPhrase: String = "I am awake and ready for the day"
    var photoTargetObjects: [String] = ["coffee mug", "toothbrush", "shoe", "chair", "sink"] // Must map to Vision classifier labels
    var usePrivacyPhotoPicker: Bool = false // Advanced toggle: PhotosPicker + EXIF check instead of live camera
}

@Model
final class WakeRecord {
    var id: UUID = UUID()
    var alarmID: UUID = UUID()
    var scheduledTime: Date = Date()
    var dismissedTime: Date = Date()
    var dismissedEarly: Bool = false
    var challengeCompleted: ChallengeType? = nil
    var backupChainExhausted: Bool = false // Heavy Sleeper: 30 min cap hit without completing challenge
    var wakeUpCheckPassed: Bool? = nil     // nil = check not enabled
    var briefingShown: Bool = false

    init(
        alarmID: UUID,
        scheduledTime: Date,
        dismissedTime: Date = .now,
        dismissedEarly: Bool = false,
        challengeCompleted: ChallengeType? = nil
    ) {
        self.id = UUID()
        self.alarmID = alarmID
        self.scheduledTime = scheduledTime
        self.dismissedTime = dismissedTime
        self.dismissedEarly = dismissedEarly
        self.challengeCompleted = challengeCompleted
    }
}
```

---

## 5. Wake-Up Timeline & Core Services

### Wake-Up Timeline
| Time | Event |
|---|---|
| **`T - X min`** *(e.g. 20m)* | **Bedside Mode only:** screen ramps `1800K -> 5500K` and brightness `0% -> 100%`, pre-alarm soundscape fades in, optional `LightControlService` mirrors curve (Phase 5). **"I'm Up (Turn Off Alarm)"** button becomes available in-app and on the Alarms Home card. Without Bedside Mode, nothing happens in this window except the Watch tap; the Alarm Editor states this plainly. |
| **`T - 5 min`** | `BirdiWatch` Smart Alarm session fires silent wrist haptic taps (suppressed if Watch is charging). |
| **`T = 0` (Alarm Time)** | Primary `AlarmKit` alarm fires. If Bedside Mode is open (phone unlocked), AlarmKit shows a banner, so Birdi also presents its own full-screen Active Alarm view. Heavy Sleeper: AlarmKit's Stop button cannot be removed, so the backup chain (below) enforces the challenge. |
| **On Dismiss (or Early "I'm Up")** | Restores pre-Bedside screen brightness, logs `WakeRecord`, opens **Morning Briefing Card** if the app is foreground. If dismissed from the Lock Screen (app not opened), the briefing shows on the next app open within 3 hours. |
| **`Original T + 5 min`** | If Wake-Up Check is enabled: a notification asks "Are you up?" with an "I'm up" action, and an AlarmKit alarm is pre-scheduled 60 seconds later. Tapping the action cancels that alarm and sets `wakeUpCheckPassed = true`. If unanswered, the alarm rings (with challenge if Heavy Sleeper is on). The check runs once only; there is no second check. |

### Scheduling Model (Rolling One-Shots)
AlarmKit's weekly repeat schedules cannot skip a single occurrence, so Birdi never uses them.
* Each enabled `WakeAlarm` is materialized as individual `.fixed(Date)` AlarmKit alarms covering the **next 14 days**.
* Occurrence dates come from `BirdiCore` using `Calendar.nextDate(after:matching:matchingPolicy: .nextTime, repeatedTimePolicy: .first)`, which gives the DST rules in Section 9.
* `resyncAll()` diffs desired vs. scheduled occurrences and runs on: app launch, foreground, any alarm edit, `.birdi` import, `NSSystemTimeZoneDidChange`, `NSCalendarDayChanged`, and a daily `BGAppRefreshTask`.
* **Skip Next / I'm Up** cancel exactly one occurrence. One-time alarms auto-disable after ringing; Skip Next on a one-time alarm disables it.

### Service Layer (`@Observable`)
1. **`AlarmScheduler`:** Single source of truth for `AlarmManager.shared` (`AlarmKit`). Respects local per-device setting `ringAlarmsOnThisDevice` (default `true` on iPhone, `false` on iPad). Owns the rolling window, skip, early wake-up cancellation, Heavy Sleeper backup chain, and Wake-Up Check scheduling. Observes `alarmUpdates` to detect fired/stopped alarms.
2. **`SunriseEngine`:** Captures `UIScreen.main.brightness` on entering Bedside Mode and restores it on exit/dismiss. Sets `UIApplication.shared.isIdleTimerDisabled = true`. Ticks on a timer during `T - X min`, re-applying brightness to counteract iOS Auto-Brightness, and sends throttled updates (10 to 15s) to `LightControlService`.
3. **`AudioEngine`:** Configures `AVAudioSession` (`.playback`, speaker override when no wired headphones) so pre-alarm soundscapes do not route silently to idle Bluetooth earbuds. Pauses on `AVAudioSession.interruptionNotification` (phone calls) and resumes if the call ends before `T = 0`. Bedside Mode only.
4. **`ChallengeEngine`:** Protocol `WakeChallenge` with 4 implementations:
   * `ShakeChallenge`: `CMMotionManager` raw accelerometer magnitude threshold (requires **no** Motion permission).
   * `TapChallenge`: Static or moving-target SwiftUI button.
   * `MantraChallenge`: On-device `SpeechAnalyzer` / `SpeechTranscriber` (iOS 26) with fuzzy word matching. Confirm permission requirements in Phase 3.
   * `PhotoHuntChallenge`: Default = live `AVCaptureSession` + Vision's built-in image classifier (`ClassifyImageRequest`, no bundled model). Advanced toggle (`usePrivacyPhotoPicker`) = `PhotosPicker` (zero Photo Library permission) + `ImageIO` EXIF `kCGImagePropertyExifDateTimeOriginal` check (taken after `scheduledTime`) + the same classifier. Images processed in memory only and never saved. If the built-in classifier's labels prove too coarse, fall back to a bundled CoreML model.
   * **Emergency Escape Hatch:** Holding a "Can't complete challenge?" button for 5 seconds falls back to `TapChallenge`.
   * **Backup Chain:** When a Heavy Sleeper occurrence is scheduled, backup AlarmKit alarms are pre-scheduled every ~60s from `T + 60s` to `T + 30 min`. All are cancelled the moment the challenge completes. If the 30 min cap is reached, the chain stops and the `WakeRecord` is marked `backupChainExhausted = true`.
5. **`BriefingService`:** Fetches `EventKit` (today's events) and `WeatherProvider` (stub in Phases 1 through 4, `WeatherKit` in Phase 5) in parallel. **Wake streak:** count consecutive days that *had a scheduled occurrence*, going backward from today, where a `WakeRecord` exists with `wakeUpCheckPassed != false` and `backupChainExhausted == false`. Days with no scheduled alarm (or a skipped occurrence) neither count nor break the streak.
6. **`WatchSyncService`:** Uses `WatchConnectivity` (`updateApplicationContext`) to push next alarm timestamp and haptic lead-time to `BirdiWatch`, which schedules a `WKExtendedRuntimeSession` (Smart Alarm, `start(at:)`) and uses `notifyUser(hapticType:)` for repeating taps. Only one session can be scheduled at a time, so the watch reschedules on each context update and on app launch.

---

## 6. Modular Permissions & Transparent Fallback Rules

Request every optional permission **just-in-time** only when the user enables that feature. Never block the core alarm if an optional permission is denied or revoked.

| Feature | Permission | If Denied or Revoked |
|---|---|---|
| Core Alarms (`AlarmKit`) | **Required** (`NSAlarmKitUsageDescription`) | Show banner on Home screen explaining alarms cannot ring until enabled in iOS Settings. |
| Wake-Up Check & fallback messages (`UserNotifications`) | Optional | Hide the Wake-Up Check toggle with a short note. Fallback messages appear in-app on next open instead. |
| Screen Sunrise, Audio, Shake, Tap | **None** | Always available. |
| Mantra (`Speech` + `Microphone`) | Optional | Fall back to Tap Challenge. |
| Photo Hunt (`Camera`) | Optional | Fall back to Tap Challenge (or user can enable Privacy Photo Picker toggle). |
| Briefing Calendar (`EventKit`) | Optional | Omit calendar section from Morning Briefing. |
| *(Phase 5)* Smart Lights (`HomeKit`) | Optional | Skip lights; run Screen Sunrise only. |
| *(Phase 5)* "Only When Home" (`CoreLocation`) | Optional | Play it safe: skip HomeKit lights so they do not turn on in an empty room. |
| *(Phase 5)* Briefing Weather (`CoreLocation`) | Optional | Allow manual city/ZIP entry, or omit weather. |

### Transparent Fallback Notifications (Plain English, No Em Dashes)
* **Camera revoked:** *"Camera access is off. Birdi switched your alarm challenge to Tap."*
* **Microphone/Speech revoked:** *"Microphone access is off. Birdi switched your alarm challenge to Tap."*
* **Low battery in Bedside Mode:** *"Bedside Mode paused to save battery. Your alarm is still set."*
* **Backup chain exhausted:** *"Birdi stopped ringing after 30 minutes. Your next alarm is still set."*
* *(Phase 5)* **HomeKit unreachable:** *"Birdi could not reach your smart lights. Your alarm ran with screen sunrise only."*
* *(Phase 5)* **Location revoked:** *"Location access is off. Birdi skipped your smart lights because it could not check if you are home."*

---

## 7. `.birdi` Config Portability & Reset Flows

* **`.birdi` Export (Settings -> Advanced):** Exports a versioned JSON file (`schemaVersion: 1`) via `.fileExporter`. Includes a toggle: **Include HomeKit Devices** (default **OFF**). When OFF, `homeKitAccessoryIDs` is exported as `[]` while `homeKitConfigured` remains `true`. Skip state and local AlarmKit IDs are never exported.
* **`.birdi` Import (Settings -> Advanced):** Validates `schemaVersion`, previews alarm count, lets user choose **Merge** or **Replace**, and immediately runs `AlarmScheduler.resyncAll()`. *(Phase 5 adds 3-way HomeKit UUID resolution and a post-import light-mapping prompt.)*
* **Reset Options (Settings -> Advanced):**
  * **Reset App Settings:** Restores preferences to default; keeps alarms.
  * **Full Factory Reset:** Cancels all `AlarmKit` schedules, wipes `SwiftData` alarms/history, restores defaults.

---

## 8. Sound Library

All sounds are Creative Commons, sourced from Freesound and similar libraries. v1 ships **6 pre-alarm loops + 4 alarm tones**.

| Kind | IDs | Format | Notes |
|---|---|---|---|
| Pre-alarm loops (Bedside Mode, `AudioEngine`) | `gentle_birds`, `soft_rain`, `ocean_waves`, `forest_stream`, `morning_forest`, `light_wind` | `.m4a` (AAC), seamless 1 to 3 min loops | Faded in by `AudioEngine` up to `preAlarmMaxVolume`. |
| Alarm tones (`AlarmKit`) | `crisp_chime`, `bright_birdsong`, `soft_bell`, `rising_tone` | `.caf`, bundled in the app | Exact length and location limits confirmed in the Phase 1 spike. |

**License rules:**
* **Allowed:** CC0, CC BY (attribution required).
* **Rejected:** any NC (Birdi may ship on the App Store) or ND (looping, trimming, and fading are modifications).
* **Manifest:** `Birdi/Resources/Sounds/sounds.json` lists `id`, `file`, `kind`, `title`, `author`, `sourceURL`, `license`. A CI check fails the build if any entry is NC/ND, if any listed file is missing, or if any sound file is not listed.
* **Attribution:** Settings -> About -> **Acknowledgements** is generated from the manifest.

---

## 9. Runtime Edge Cases Checklist
* **Heavy Sleeper Force-Quit / Lock Screen Stop:** Pre-scheduled backup chain fires every ~60s until the challenge is completed, capped at 30 minutes.
* **DST / Timezone Shifts:** Spring Forward skipped hour fires immediately at the jump (e.g., 2:30 AM -> 3:00 AM). Fall Back fires once on the first occurrence. Timezone change triggers `resyncAll()` so wall-clock times stay correct.
* **App Never Opened:** Rolling window covers 14 days; daily `BGAppRefreshTask` tops it up.
* **Bedside Mode Battery:** Warn on entry if unplugged. Auto-exit Bedside Mode (re-enabling Auto-Lock) if battery drops below `15%` while unplugged.
* **Bedside Mode OLED Burn-In:** Clock drifts a few pixels every minute.
* **Bedside Mode Security & Heat Tips:** Note in Settings/Bedside setup that the phone stays unlocked in Bedside Mode, include a brief **Guided Access** setup tip, and advise keeping the phone uncovered on a nightstand.
* **Alarm While Foreground:** AlarmKit shows a banner when the phone is unlocked; Birdi detects the fire via `alarmUpdates` and presents its full-screen Active Alarm view.
* **Apple Watch Charging:** Suppress `T - 5 min` haptic tap if `WKInterfaceDevice.current().batteryState == .charging`.
* *(Phase 5)* **HomeKit Manual Override:** Before each 10 to 15s brightness step, check if the bulb's state drifted from the last sent value; if so, yield control for the session.

---

## 10. Lean v1 Screen Map
1. **Alarms Home:** Top "Next Alarm" card (sunrise start time, one-tap **Skip Next**, **Start Bedside Mode**, and **I'm Up** when inside sunrise window) + native alarm list. Empty state shows subtle Birdi mascot. Pending Morning Briefing (Lock Screen dismissal within 3 hours) presents on open.
2. **Alarm Editor (`Form` Sheet):** Grouped chronologically: Schedule -> Sunrise -> Audio -> Heavy Sleeper (challenge picker + advanced Privacy Photo Picker toggle) -> Wake-Up Check. Sunrise and pre-alarm audio sections note they need Bedside Mode.
3. **Bedside Mode (Full-Screen Cover):** Pure black OLED background, ultra-dim red-shifted drifting clock, tap to peek, swipe up to exit. Smoothly transitions into full-screen sunrise gradient + "I'm Up" button.
4. **Active Alarm & Challenge View:** Standard = Slide to Wake. Heavy Sleeper = active challenge UI with progress counter and 5-second emergency escape hatch.
5. **Morning Briefing Card (Post-Dismissal Sheet):** Subtle Birdi mascot + greeting, wake streak, scrollable today's Calendar events *(Weather added in Phase 5)*.
6. **Settings:** Per-device "Ring Alarms on This Device" toggle, Bedside Mode + Guided Access tip, Watch Haptics toggle, Permissions status list, **About** (Acknowledgements for sound credits), and **Advanced** (`.birdi` Export/Import, Reset Settings, Full Factory Reset).

---

## 11. GSD Phased Execution Roadmap

### Prerequisite (before Phase 1)
* Enroll in the Apple Developer Program, register bundle IDs, create the App Store Connect app record, and generate an App Store Connect API key for CI.

### Core Build (Phases 1 through 4, no Phase 5 entitlements)
* **Phase 1: Core Alarm Engine & Local Data:** Set up XcodeGen (`project.yml`) for `Birdi`, `BirdiCore`, `BirdiShared`, and `BirdiWidgets`; GitHub Actions macOS CI (simulator build + tests) and TestFlight deploy workflow; Linux `swift test` for `BirdiCore`; sound manifest + license check with placeholder tones; versioned CloudKit-safe local `SwiftData` models (no App Group); `AlarmScheduler` (rolling one-shot window, `BirdiAlarmMetadata`, resync triggers, `BGAppRefreshTask`); Alarms Home; Alarm Editor; Skip Next; Early Wake-Up ("I'm Up"); and Wake-Up Check. **Day-1 spike:** confirm AlarmKit custom sound playback (format, length, location) and foreground banner behavior, and get a first TestFlight build onto the iPhone.
* **Phase 2: Sunrise Engine & Audio:** Implement Bedside Mode (brightness save/restore, Auto-Brightness handling, battery guard, burn-in drift, Guided Access tip), Kelvin color ramp, `AudioEngine` (speaker routing + call interruptions), the final 6 loops + 4 tones with Acknowledgements screen, and `NoOpLightControlService` stub.
* **Phase 3: Heavy Sleeper Challenges:** Implement `ChallengeEngine`, 30-minute backup chain, 5-second escape hatch, `ShakeChallenge`, `TapChallenge`, `MantraChallenge` (`SpeechAnalyzer`), `PhotoHuntChallenge` (live camera + Vision classifier + advanced Privacy Photo Picker with EXIF check), and plain-English fallback notifications.
* **Phase 4: Briefing, Watch & Portability:** Implement `BriefingService` (`EventKit` calendar + wake streak + `NoOpWeatherProvider` stub + deferred briefing), `BirdiWatch` Smart Alarm haptic companion (`WatchConnectivity`), `.birdi` JSON Export/Import, and Reset flows.

### Ecosystem Unlock
* **Phase 5: Paid Entitlements & Ecosystem:** Enable App Groups, flip on `SwiftData` + CloudKit Private Database sync (plus `NSUbiquitousKeyValueStore`), swap in real `HomeKitService` (with `CoreLocation` "Only When Home" check, manual override detection, and 3-way `.birdi` import light-mapping), and swap in `WeatherKitService`.
* **Phase 6: UX Curation & Polish:** Refine copy, typography, transitions, and subtle Birdi mascot assets based on real daily use.

### v2 Backlog (Post-Launch)
* Custom Snooze intervals.
* Wind-Down sunset routine.
* Anti-Doomscrolling Morning App Blocking (`FamilyControls` / `ManagedSettings` / `DeviceActivityMonitor` after Apple distribution entitlement approval).

---

## 12. Open Questions
* **Photo Hunt targets:** Validate the default object list against Vision classifier labels during Phase 3.
