# Context

All entries sourced from /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (v1.2).

## Topic: Product vision
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 1)
- Birdi is a native iOS alarm and sunrise wake-up app (Swift, SwiftUI, iOS 26+) that wakes users gently with a simulated screen sunrise, pre-alarm soundscapes, and Apple Watch haptic taps, backed by reliable AlarmKit alarms and optional Heavy Sleeper challenges.
- Function First, Polish Later: early phases prioritize reliable alarm scheduling, modular permissions and clean native SwiftUI layouts (Form, List, Sheet, dark-mode-first). Visual polish is deferred to Phase 6.
- Linux-First Authoring: manage the Xcode project with XcodeGen so agents on Linux never edit .pbxproj.

## Topic: Explicit v1 non-goals (deferred to v2)
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 1, Section 11)
- Snooze (intentionally omitted from v1); custom Snooze intervals in v2 backlog.
- Wind-Down / bedtime sunset routine.
- Anti-doomscrolling / Morning App Blocking (FamilyControls, ManagedSettings, DeviceActivityMonitor, after Apple distribution entitlement approval).

## Topic: Why no local Mac
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 2)
- The available 2018 MacBook Air tops out at macOS Sonoma 14.x and cannot run Xcode 26 (needs macOS 15.6+), which is required for the iOS 26 SDK and AlarmKit.

## Topic: Account tier strategy
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 2)
- Paid $99/year program before Phase 1 so CI can sign and ship to TestFlight. Feature phasing unchanged: App Groups, CloudKit, HomeKit, WeatherKit stay out until Phase 5. Protocol-first rules remain to keep the core testable and the Phase 5 swap clean.

## Topic: Phased execution roadmap
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 11)
- Prerequisite (before Phase 1): enroll in the Apple Developer Program, register bundle IDs, create the App Store Connect app record, generate an App Store Connect API key for CI.
- Phase 1, Core Alarm Engine & Local Data: XcodeGen project.yml for Birdi, BirdiCore, BirdiShared, BirdiWidgets; GitHub Actions macOS CI (simulator build + tests) and TestFlight deploy workflow; Linux `swift test` for BirdiCore; sound manifest + license check with placeholder tones; versioned CloudKit-safe local SwiftData models (no App Group); AlarmScheduler (rolling one-shot window, BirdiAlarmMetadata, resync triggers, BGAppRefreshTask); Alarms Home; Alarm Editor; Skip Next; Early Wake-Up (I'm Up); Wake-Up Check. Day-1 spike: confirm AlarmKit custom sound playback (format, length, location) and foreground banner behavior, and get a first TestFlight build onto the iPhone.
- Phase 2, Sunrise Engine & Audio: Bedside Mode (brightness save/restore, Auto-Brightness handling, battery guard, burn-in drift, Guided Access tip), Kelvin color ramp, AudioEngine (speaker routing + call interruptions), final 6 loops + 4 tones with Acknowledgements screen, NoOpLightControlService stub.
- Phase 3, Heavy Sleeper Challenges: ChallengeEngine, 30-minute backup chain, 5-second escape hatch, ShakeChallenge, TapChallenge, MantraChallenge (SpeechAnalyzer), PhotoHuntChallenge (live camera + Vision classifier + advanced Privacy Photo Picker with EXIF check), plain-English fallback notifications.
- Phase 4, Briefing, Watch & Portability: BriefingService (EventKit calendar + wake streak + NoOpWeatherProvider stub + deferred briefing), BirdiWatch Smart Alarm haptic companion (WatchConnectivity), .birdi JSON Export/Import, Reset flows.
- Phase 5, Paid Entitlements & Ecosystem: App Groups, SwiftData + CloudKit Private Database sync (plus NSUbiquitousKeyValueStore), real HomeKitService (CoreLocation "Only When Home", manual override detection, 3-way .birdi import light-mapping), WeatherKitService.
- Phase 6, UX Curation & Polish: refine copy, typography, transitions, subtle mascot assets based on real daily use.
- v2 backlog: custom Snooze intervals; Wind-Down sunset routine; Anti-Doomscrolling Morning App Blocking.

## Topic: Open questions
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 12, Section 5 MantraChallenge, Section 8)
- Photo Hunt targets: validate the default object list against Vision classifier labels during Phase 3.
- Mantra permission requirements: confirm in Phase 3.
- AlarmKit custom tone length/location limits and foreground banner behavior: confirm in the Phase 1 day-1 spike.

## Topic: Current project status (from orchestrator, not in the source doc)
- source: orchestrator message accompanying this synthesis run
- Apple Developer Program enrollment is still processing, so signing and TestFlight work is blocked until it becomes active.
