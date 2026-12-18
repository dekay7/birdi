# Constraints

All entries sourced from /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (SPEC).

## CON-01: Build, test and CI toolchain
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 2 "Build & Deploy Toolchain")
- type: nfr
- content: Authoring on Linux; all source, project.yml and package manifests are plain text. BirdiCore (pure Swift, Foundation only) runs under `swift test` on Linux and holds scheduling, DST, skip, backup-chain and streak logic. CI on every push/PR (GitHub Actions macOS runners): `xcodegen generate`, build all targets for simulator, run unit tests. Deploy CI (`main` or manual dispatch): signed archive uploaded to TestFlight; builds install OTA on iPhone and Apple Watch. Build number = GitHub run number. TestFlight builds expire after 90 days.

## CON-02: Signing and account setup
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 2, Section 11 Prerequisite)
- type: nfr
- content: Signing uses an App Store Connect API key (.p8, key ID, issuer ID) stored as GitHub Actions secrets, with `xcodebuild -allowProvisioningUpdates -authenticationKeyPath ...` (or fastlane `match` if automatic signing proves flaky). Register bundle IDs for Birdi, BirdiWidgets, BirdiWatch once and keep them stable. Enable only the capabilities each phase needs; App Groups, iCloud, HomeKit, WeatherKit entitlements added in Phase 5. Prerequisite before Phase 1: enroll in Apple Developer Program, register bundle IDs, create App Store Connect app record, generate API key for CI. Platform: iOS 26+, Xcode 26 (needs macOS 15.6+).

## CON-03: Targets and module architecture
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 3)
- type: api-contract
- content: BirdiCore = local Swift package, Foundation only (occurrence calculation with DST rules and rolling window, skip handling, backup-chain timing, Wake-Up Check timing, streak computation, .birdi DTOs and schema validation). BirdiShared = local Swift package depending on BirdiCore (SwiftData models, Codable configs, LightControlService and WeatherProvider protocols, BirdiAlarmMetadata; SwiftData, AlarmKit, AppIntents). Birdi = iOS app (SwiftUI, AVFoundation, CoreMotion, Speech, Vision, EventKit, PhotosUI, UserNotifications, BackgroundTasks; Phase 5 adds HomeKit, WeatherKit, CoreLocation). BirdiWidgets = widget extension rendering Lock Screen, Dynamic Island, StandBy AlarmKit alerts from BirdiAlarmMetadata (WidgetKit, ActivityKit, AlarmKit). BirdiWatch = watchOS app depending on BirdiCore only (AlarmKit is iOS-only); receives next alarm timestamp via WatchConnectivity and schedules a Smart Alarm session for silent haptic taps at T-5 min.

## CON-04: WakeAlarm SwiftData schema
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 4)
- type: schema
- content: `@Model final class WakeAlarm` with defaults on every property: id UUID, label String "", hour Int 7 (0...23 local wall-clock), minute Int 0, repeatDays [Int] [] (1=Sunday...7=Saturday; empty = one-time), isEnabled Bool true, skippedOccurrence Date? nil (cleared once it passes), sunrise SunriseConfig, audio AudioConfig, heavySleeper HeavySleeperConfig, wakeUpCheckEnabled Bool false, wakeUpCheckDelayMinutes Int 5. Init takes id, label, hour, minute, repeatDays, isEnabled. No `.unique` attributes; schema wrapped as BirdiSchemaV1 with SchemaMigrationPlan.

## CON-05: Embedded Codable config structs
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 4)
- type: schema
- content: SunriseConfig (isEnabled true; durationMinutes 20 from 10/15/20/30; useScreenSunrise true, Bedside Mode only; homeKitConfigured false; homeKitAccessoryIDs [UUID] [] Phase 5; requireAtHome true Phase 5). AudioConfig (preAlarmSoundID String? "gentle_birds", Bedside only; primaryAlarmSoundID "crisp_chime", must ship in app bundle; preAlarmMaxVolume Float 0.4 in 0.0...1.0). ChallengeType enum: shake, tap, mantra, photoHunt. HeavySleeperConfig (isEnabled false; challengeType .shake; targetCount 50 for shake and tap; movingTapTarget false; mantraPhrase "I am awake and ready for the day"; photoTargetObjects default ["coffee mug","toothbrush","shoe","chair","sink"] must map to Vision classifier labels; usePrivacyPhotoPicker false). All implement `init(from:)` with `decodeIfPresent` for every field.

## CON-06: WakeRecord SwiftData schema
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 4)
- type: schema
- content: `@Model final class WakeRecord`: id UUID, alarmID UUID, scheduledTime Date, dismissedTime Date, dismissedEarly Bool false, challengeCompleted ChallengeType? nil, backupChainExhausted Bool false (30 min cap hit without completing challenge), wakeUpCheckPassed Bool? nil (nil = check not enabled), briefingShown Bool false. Init(alarmID, scheduledTime, dismissedTime = .now, dismissedEarly = false, challengeCompleted = nil).

## CON-07: Rolling one-shot scheduling and DST rules
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 5 "Scheduling Model", Section 9)
- type: protocol
- content: Occurrence dates from BirdiCore using `Calendar.nextDate(after:matching:matchingPolicy: .nextTime, repeatedTimePolicy: .first)`. Spring Forward: skipped hour fires immediately at the jump (e.g. 2:30 AM -> 3:00 AM). Fall Back: fires once on the first occurrence. Timezone change triggers resyncAll() so wall-clock times stay correct. One-time alarms auto-disable after ringing; Skip Next on a one-time alarm disables it. App never opened: 14-day window plus daily BGAppRefreshTask top-up.

## CON-08: Wake-Up Timeline
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 5)
- type: protocol
- content: T-X min (e.g. 20m), Bedside Mode only: screen ramps 1800K -> 5500K and brightness 0% -> 100%, pre-alarm soundscape fades in, optional LightControlService mirrors (Phase 5); "I'm Up (Turn Off Alarm)" becomes available in-app and on the Alarms Home card. T-5 min: BirdiWatch Smart Alarm session fires silent haptic taps (suppressed if Watch charging). T=0: primary AlarmKit alarm fires; if Bedside Mode open (phone unlocked) AlarmKit shows a banner and Birdi also presents its own full-screen Active Alarm view; AlarmKit's Stop button cannot be removed so the backup chain enforces the Heavy Sleeper challenge. On dismiss or early I'm Up: restore pre-Bedside brightness, log WakeRecord, open Morning Briefing Card if app foreground; if dismissed from Lock Screen the briefing shows on next app open within 3 hours. Original T+5 min (Wake-Up Check enabled): notification "Are you up?" with "I'm up" action and an AlarmKit alarm pre-scheduled 60 seconds later; tapping cancels that alarm and sets wakeUpCheckPassed = true; if unanswered the alarm rings (with challenge if Heavy Sleeper on). Runs once only.

## CON-09: AlarmScheduler contract
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 5 "Service Layer" 1)
- type: api-contract
- content: `@Observable` single source of truth for AlarmManager.shared (AlarmKit). Respects local per-device setting `ringAlarmsOnThisDevice` (default true on iPhone, false on iPad). Owns rolling window, skip, early wake-up cancellation, Heavy Sleeper backup chain, Wake-Up Check scheduling. Observes `alarmUpdates` to detect fired/stopped alarms.

## CON-10: SunriseEngine and AudioEngine contracts
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 5 "Service Layer" 2-3)
- type: api-contract
- content: SunriseEngine captures UIScreen.main.brightness on entering Bedside Mode and restores it on exit/dismiss; sets UIApplication.shared.isIdleTimerDisabled = true; ticks during T-X re-applying brightness to counter Auto-Brightness; sends throttled (10 to 15s) updates to LightControlService. AudioEngine configures AVAudioSession (.playback, speaker override when no wired headphones), pauses on interruptionNotification and resumes if the call ends before T=0; Bedside Mode only.

## CON-11: ChallengeEngine contract
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 5 "Service Layer" 4)
- type: api-contract
- content: Protocol `WakeChallenge` with four implementations. ShakeChallenge: CMMotionManager raw accelerometer magnitude threshold, no Motion permission. TapChallenge: static or moving-target SwiftUI button. MantraChallenge: on-device SpeechAnalyzer/SpeechTranscriber (iOS 26) with fuzzy word matching; permission requirements to be confirmed in Phase 3. PhotoHuntChallenge: default live AVCaptureSession + Vision ClassifyImageRequest (no bundled model); advanced usePrivacyPhotoPicker = PhotosPicker (zero Photo Library permission) + ImageIO EXIF kCGImagePropertyExifDateTimeOriginal check (taken after scheduledTime) + same classifier; images in memory only, never saved; fall back to a bundled CoreML model if built-in labels are too coarse. Emergency Escape Hatch: holding "Can't complete challenge?" for 5 seconds falls back to TapChallenge. Backup chain per DEC-02.

## CON-12: BriefingService and wake streak
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 5 "Service Layer" 5)
- type: api-contract
- content: Fetches EventKit (today's events) and WeatherProvider (stub Phases 1-4, WeatherKit Phase 5) in parallel. Wake streak: count consecutive days that had a scheduled occurrence, going backward from today, where a WakeRecord exists with wakeUpCheckPassed != false and backupChainExhausted == false. Days with no scheduled alarm (or a skipped occurrence) neither count nor break the streak.

## CON-13: WatchSyncService
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 5 "Service Layer" 6, Section 9)
- type: protocol
- content: WatchConnectivity `updateApplicationContext` pushes next alarm timestamp and haptic lead-time to BirdiWatch, which schedules a WKExtendedRuntimeSession (Smart Alarm, `start(at:)`) and uses `notifyUser(hapticType:)` for repeating taps. Only one session can be scheduled at a time, so the watch reschedules on each context update and on app launch. Suppress T-5 haptic if `WKInterfaceDevice.current().batteryState == .charging`.

## CON-14: Modular permissions and fallbacks
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 6)
- type: nfr
- content: Request every optional permission just-in-time when the feature is enabled; never block the core alarm if an optional permission is denied or revoked. Core Alarms (AlarmKit, NSAlarmKitUsageDescription) required; if denied show Home banner explaining alarms cannot ring until enabled in iOS Settings. Notifications (Wake-Up Check, fallback messages) optional; if denied hide the toggle with a short note and show fallback messages in-app. Screen Sunrise, Audio, Shake, Tap need no permission. Mantra (Speech + Microphone) denied -> Tap. Photo Hunt (Camera) denied -> Tap or Privacy Photo Picker. EventKit denied -> omit calendar section. Phase 5: HomeKit denied -> screen sunrise only; CoreLocation "Only When Home" denied -> skip HomeKit lights; CoreLocation weather denied -> manual city/ZIP or omit weather.

## CON-15: Fallback notification copy and style
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 1 "Copy Style", Section 6)
- type: nfr
- content: All user-facing notifications, alerts and tips are short, plain English, never using em dashes. Strings: Camera revoked "Camera access is off. Birdi switched your alarm challenge to Tap." Microphone/Speech revoked "Microphone access is off. Birdi switched your alarm challenge to Tap." Low battery "Bedside Mode paused to save battery. Your alarm is still set." Backup chain exhausted "Birdi stopped ringing after 30 minutes. Your next alarm is still set." Phase 5 HomeKit unreachable "Birdi could not reach your smart lights. Your alarm ran with screen sunrise only." Phase 5 Location revoked "Location access is off. Birdi skipped your smart lights because it could not check if you are home."

## CON-16: .birdi export/import and reset flows
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 7)
- type: schema
- content: Export (Settings -> Advanced) is versioned JSON (`schemaVersion: 1`) via `.fileExporter`, with toggle "Include HomeKit Devices" default OFF; when OFF homeKitAccessoryIDs exported as [] while homeKitConfigured stays true. Skip state and local AlarmKit IDs never exported. Import validates schemaVersion, previews alarm count, offers Merge or Replace, then runs AlarmScheduler.resyncAll(). Phase 5 adds 3-way HomeKit UUID resolution and post-import light-mapping prompt. Reset App Settings restores preferences, keeps alarms. Full Factory Reset cancels all AlarmKit schedules, wipes SwiftData alarms/history, restores defaults.

## CON-17: Sound library format and license enforcement
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 8)
- type: nfr
- content: Pre-alarm loops: .m4a (AAC), seamless 1 to 3 min loops, faded in up to preAlarmMaxVolume. Alarm tones: .caf bundled in app; exact length and location limits confirmed in the Phase 1 spike. License allowed: CC0, CC BY (attribution). Rejected: NC (may ship on App Store) and ND (looping/trimming/fading are modifications). Manifest `Birdi/Resources/Sounds/sounds.json` lists id, file, kind, title, author, sourceURL, license. A CI check fails the build if any entry is NC/ND, any listed file is missing, or any sound file is unlisted. Settings -> About -> Acknowledgements generated from the manifest.

## CON-18: Runtime edge cases
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 9)
- type: nfr
- content: Heavy Sleeper force-quit / Lock Screen Stop: backup chain fires ~every 60s until challenge completed, capped at 30 min. Bedside Mode battery: warn on entry if unplugged; auto-exit (re-enabling Auto-Lock) if battery < 15% while unplugged. OLED burn-in: clock drifts a few pixels every minute. Security and heat: note phone stays unlocked in Bedside Mode, include a brief Guided Access setup tip, advise keeping the phone uncovered. Alarm while foreground: AlarmKit shows banner; Birdi detects fire via alarmUpdates and presents full-screen Active Alarm view. Phase 5 HomeKit manual override: before each 10 to 15s brightness step check bulb drift from last sent value; if drifted, yield control for the session.

## CON-19: Lean v1 screen map
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 10)
- type: api-contract
- content: (1) Alarms Home: Next Alarm card (sunrise start time, Skip Next, Start Bedside Mode, I'm Up inside sunrise window) + native alarm list; empty state shows mascot; pending Morning Briefing presents on open. (2) Alarm Editor (Form sheet): Schedule -> Sunrise -> Audio -> Heavy Sleeper (challenge picker + advanced Privacy Photo Picker toggle) -> Wake-Up Check; Sunrise and audio sections note they need Bedside Mode. (3) Bedside Mode full-screen cover: pure black OLED, ultra-dim red-shifted drifting clock, tap to peek, swipe up to exit; transitions into sunrise gradient + I'm Up button. (4) Active Alarm and Challenge view: standard = Slide to Wake; Heavy Sleeper = challenge UI with progress counter and 5-second escape hatch. (5) Morning Briefing Card sheet: mascot + greeting, wake streak, scrollable today's Calendar events (Weather in Phase 5). (6) Settings: Ring Alarms on This Device toggle, Bedside Mode + Guided Access tip, Watch Haptics toggle, Permissions status list, About (Acknowledgements), Advanced (.birdi Export/Import, Reset Settings, Full Factory Reset).
