# Decisions

Source of all entries: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (v1.2, classified SPEC, not an ADR).
The first five entries are LOCKED per the orchestrator: the user confirmed them in review and they are recorded in the blueprint. The remaining entries are decisions stated in the blueprint but not separately ratified, so they are marked proposed.

## DEC-01: Rolling 14-day one-shot AlarmKit scheduling
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 5 "Scheduling Model", Section 9)
- status: locked
- decision: Never use AlarmKit weekly repeat schedules (they cannot skip a single occurrence). Each enabled WakeAlarm is materialized as individual `.fixed(Date)` AlarmKit alarms covering the next 14 days. `resyncAll()` diffs desired vs scheduled and runs on app launch, foreground, alarm edit, .birdi import, NSSystemTimeZoneDidChange, NSCalendarDayChanged, and a daily BGAppRefreshTask. Skip Next and I'm Up cancel exactly one occurrence.
- scope: AlarmScheduler, BirdiCore occurrence calculation, Skip Next, I'm Up

## DEC-02: Heavy Sleeper backup chain capped at 30 minutes
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 5 "ChallengeEngine / Backup Chain", Section 9, WakeRecord model)
- status: locked
- decision: When a Heavy Sleeper occurrence is scheduled, backup AlarmKit alarms are pre-scheduled every ~60s from T+60s to T+30 min. All are cancelled when the challenge completes. At the 30 min cap the chain stops and WakeRecord.backupChainExhausted = true, with the notification "Birdi stopped ringing after 30 minutes. Your next alarm is still set."
- scope: Heavy Sleeper, ChallengeEngine, AlarmScheduler, WakeRecord

## DEC-03: Screen sunrise and pre-alarm audio are Bedside Mode only
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 5 timeline, AudioEngine, Section 10 Alarm Editor)
- status: locked
- decision: Screen sunrise and pre-alarm soundscapes only run while the app is open in Bedside Mode (iOS suspends background apps). Without Bedside Mode nothing happens in the T-X window except the Watch tap, and the Alarm Editor states this plainly.
- scope: SunriseEngine, AudioEngine, Bedside Mode, Alarm Editor copy

## DEC-04: Paid Apple Developer Program from day 1; GitHub Actions to TestFlight; no local Mac
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 2, Section 11 Prerequisite)
- status: locked
- decision: Enroll in the $99/year Apple Developer Program before Phase 1. CI on GitHub Actions macOS runners builds, tests, signs (App Store Connect API key) and uploads to TestFlight; builds install over the air on iPhone and Apple Watch. No local Mac is used (2018 MacBook Air cannot run Xcode 26). Feature entitlements (App Groups, CloudKit, HomeKit, WeatherKit) stay phased to Phase 5.
- scope: toolchain, CI/CD, signing, account tier

## DEC-05: Ship 6 pre-alarm loops + 4 alarm tones, CC0 / CC BY only
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 8)
- status: locked
- decision: v1 ships 6 pre-alarm loops (gentle_birds, soft_rain, ocean_waves, forest_stream, morning_forest, light_wind) and 4 alarm tones (crisp_chime, bright_birdsong, soft_bell, rising_tone), sourced from Creative Commons libraries (Freesound and similar). Allowed licenses: CC0, CC BY. Rejected: any NC or ND.
- scope: Sound Library, licensing

## DEC-06: Declarative project via XcodeGen
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 1 "Linux-First Authoring", Section 3)
- status: proposed
- decision: Manage the Xcode project with XcodeGen (`project.yml`); coding agents never hand-edit `.pbxproj`.
- scope: project structure, tooling

## DEC-07: Protocol-first stubs for paid frameworks
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 2 rule 3)
- status: proposed
- decision: Define `LightControlService` and `WeatherProvider` protocols in BirdiShared. Phases 1-4 inject NoOpLightControlService and NoOpWeatherProvider (hide or disable UI rows). Phase 5 swaps in HomeKitService and WeatherKitService without touching SunriseEngine or BriefingService.
- scope: HomeKit, WeatherKit, SunriseEngine, BriefingService

## DEC-08: CloudKit-safe, versioned SwiftData schema from day 1
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 2 rules 1-2)
- status: proposed
- decision: No `@Attribute(.unique)`, default values on every property, optional future relationships. Wrap models in VersionedSchema + SchemaMigrationPlan (BirdiSchemaV1). Embedded Codable config structs use `init(from:)` with `decodeIfPresent` for every field.
- scope: WakeAlarm, WakeRecord, persistence

## DEC-09: No App Groups in Phases 1-4
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 2 rule 4)
- status: proposed
- decision: Pass display data (alarm label, sunrise time, challenge flag) in the BirdiAlarmMetadata payload (AlarmMetadata conformance) so BirdiWidgets renders Lock Screen and Dynamic Island alerts without an App Group container.
- scope: BirdiWidgets, BirdiAlarmMetadata

## DEC-10: Snooze omitted from v1
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 1 non-goals, Section 11 v2 backlog)
- status: proposed
- decision: Snooze is intentionally omitted from v1. Wind-Down routine and Morning App Blocking (FamilyControls, ManagedSettings, DeviceActivityMonitor) are also deferred to v2.
- scope: v1 non-goals

## DEC-11: Naming to avoid AlarmKit collisions
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 4)
- status: proposed
- decision: Use `WakeAlarm` and `BirdiAlarmMetadata` instead of `Alarm` and `AlarmMetadata`.
- scope: BirdiShared data models

## DEC-12: AlarmKit ID mappings stay local per device
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 4)
- status: proposed
- decision: Keep `[UUID: [ScheduledOccurrence]]` (WakeAlarm.id to rolling-window AlarmKit IDs and fire dates, plus active backup-chain and Wake-Up Check IDs) in local UserDefaults so each device schedules independently. Skip state and local AlarmKit IDs are never exported.
- scope: AlarmScheduler, multi-device behavior, .birdi export

## DEC-13: Privacy stance, zero accounts and telemetry
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 1)
- status: proposed
- decision: Zero accounts, zero telemetry, zero third-party analytics. All data on-device in v1; CloudKit Private Database sync is unlocked in Phase 5.
- scope: privacy, data storage

## DEC-14: Mascot restraint
- source: /home/darsh/Documents/birdi/docs/BIRDI_BLUEPRINT.md (Section 1)
- status: proposed
- decision: The Birdi mascot appears only in the App Icon, the Empty Alarms state, and the Morning Briefing header.
- scope: UI, branding
