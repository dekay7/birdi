# Phase 1: Core Alarm Engine & Local Data - Research

**Researched:** 2026-12-17
**Domain:** iOS 26 AlarmKit scheduling, Linux-testable Swift core, SwiftData (CloudKit-safe, versioned), XcodeGen, GitHub Actions macOS CI, TestFlight deploy
**Confidence:** MEDIUM overall (HIGH for BirdiCore, DST and Linux testing, which were executed this session; MEDIUM for the AlarmKit API surface and the signing and upload flow, which come from Apple docs and Apple forum answers; LOW for AlarmKit custom-sound limits, which are community-reported and are exactly what the FND-07 device spike measures)

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

Project-level locked decisions DEC-01 to DEC-05 and the proposed defaults DEC-06 to DEC-14 in `.planning/PROJECT.md` apply here and are not repeated. The decisions below come from this discussion.

### Skip Next and I'm Up
- **D-01:** Skip Next is undoable. After a skip, the Next Alarm card shows the skipped occurrence ("Skipped Tue 7:00", with an Undo button) until that time passes. Undo clears `skippedOccurrence` and reschedules that one AlarmKit occurrence through `resyncAll()`. After the time passes the skip clears automatically, as ACT-01 requires.
- **D-02:** Saving any change to an alarm in the Alarm Editor clears its pending skip (`skippedOccurrence = nil`) and resyncs. An edit is a fresh start for that alarm. The skip does not carry over to the new time.
- **D-03:** I'm Up opens at T minus the sunrise duration (10, 15, 20 or 30 min) when sunrise is on. When sunrise is off, a fixed 30-minute window before T applies. BirdiCore owns this window calculation and tests it on Linux.
- **D-04:** Skip Next and I'm Up on the Next Alarm card act only on the single soonest upcoming occurrence across all alarms. They never batch-cancel other alarms that morning. Other alarms can be skipped from their own list row, using a swipe action or context menu with the same skip and undo rules. This is a small extension of ACT-01 to list rows.

### New-alarm defaults
- **D-05:** A new alarm starts at 7:00 AM, repeats Monday to Friday, has sunrise on with a 20-minute duration and uses the default alarm tone. These are the editor's initial values. The SwiftData property defaults required by DATA-01 can stay neutral, but the "new alarm" factory must produce these values.
- **D-06:** Phase 1 ships 4 generated placeholder alarm tones. They are script-generated, released as CC0, and stored as `.caf` files under the final IDs `crisp_chime`, `bright_birdsong`, `soft_bell` and `rising_tone`, each with a manifest entry in `sounds.json`. This exercises the tone picker, the manifest and license check, and AlarmKit tone playback now. Phase 2 swaps the audio files without code changes. The generator script is committed so the files are reproducible.
- **D-07:** Wake-Up Check offers delays of 3, 5, 10 and 15 minutes, with 5 selected by default. It is a picker, not a stepper.
- **D-08:** Wake-Up Check is off by default on new alarms, so it is opt-in. Notification permission is requested just-in-time when the user first turns it on, as CHK-01 requires.

### Claude's Discretion
The user chose not to discuss these. The planner decides and records each choice.
- **Bundle ID prefix:** propose a reverse-DNS prefix for Birdi, BirdiWidgets and BirdiWatch. This is a **one-way** choice: IDs are registered with Apple in FND-05 and cannot be renamed. The planner must add a `checkpoint:decision` so the user confirms the exact IDs before registration.
- **Repo and CI triggers:** the repo has no remote yet, and the local branch is `master` while the docs assume `main`. Recommendation: rename the branch to `main` before CI exists, with the user's OK. Run the cheap Linux `swift test` job on every push. Keep the macOS build and test job within budget (for example, push to `main` and PRs) if the repo is private, because private-repo macOS runner minutes are billed at a premium. FND-03 says "every push and pull request", so confirm with the user before narrowing it.
- **Alarms Home layout:** the Next Alarm card content when sunrise is off (for example, hide the sunrise start line), list sort order (by time of day is suggested), row content (time, label, repeat summary, enable toggle), and how to reach Settings (a toolbar button). Use native `List`, `Form` and `Sheet`, dark-mode first, per "Function First, Polish Later".
- **Default pre-alarm loop selection** in the Audio section, while loops are not yet bundled (Phase 2). The default alarm tone is `crisp_chime` unless the planner has a reason to choose otherwise.
- **Toggling an alarm off and on from the list:** whether this also clears a pending skip. Keep it consistent with D-02 if in doubt.

### Deferred Ideas (OUT OF SCOPE)

None. The discussion stayed within the phase scope.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| FND-01 | `xcodegen generate` from `project.yml` yields app + widget + local packages | XcodeGen local `packages:` with `path:`, `app-extension` embedding (Pattern 6) |
| FND-02 | BirdiCore Foundation-only, `swift test` on Linux | Verified: swift:6.2 container ran Swift Testing on Linux (Environment Availability, Validation) |
| FND-03 | CI on every push/PR: generate, build all targets for simulator, test | `macos-26` runner, Xcode 26.x, simulator names (Pattern 7); budget decision (Open Question 3) |
| FND-04 | `sounds.json` + CI license/missing/unlisted check | Python stdlib checker, CAF generator verified with ffprobe (Pattern 8) |
| FND-05 | Bundle IDs, App Store Connect app record, API key stored as secrets | Plannable now (enrollment active). Manual steps for the app record and key, signing-time or API registration for bundle IDs (Step C section) |
| FND-06 | Signed archive uploaded to TestFlight, build number = run number | `xcodebuild archive` then `-exportArchive` with `destination: upload` and API key flags (Pattern 9) |
| FND-07 | Device spike for tone format/length/location and foreground banner | Spike protocol and community reports (Pitfall 4, Spike Checklist) |
| DATA-01 | `WakeAlarm` @Model, defaults on every property, no `.unique` | CloudKit rules cited from Apple; Pattern 3 |
| DATA-02 | `WakeRecord` @Model with defaults | Pattern 3 |
| DATA-03 | Codable configs with `decodeIfPresent` | Pattern 4, Pitfall 3 (SwiftData composite storage caveat) |
| DATA-04 | `BirdiSchemaV1` + `SchemaMigrationPlan` | `VersionedSchema` API cited; Pattern 3 |
| DATA-05 | `LightControlService` / `WeatherProvider` protocols | Plain protocols plus NoOp types in BirdiShared |
| DATA-06 | `BirdiAlarmMetadata: AlarmMetadata` with label, sunrise time, challenge flag | Pattern 2 |
| SCHED-01 | BirdiCore occurrences, DST rules, Linux tests | Executed on Linux this session: results quoted in Pattern 1 |
| SCHED-02 | 14-day rolling `.fixed(Date)` one-shots, no repeat | `Alarm.Schedule.fixed(Date)` cited; Pattern 1, 2 |
| SCHED-03 | `resyncAll()` diff + triggers | Pure diff in BirdiCore, I/O in BirdiShared (Pitfall 5) |
| SCHED-04 | Daily `BGAppRefreshTask` | `BGAppRefreshTaskRequest`; Info.plist identifier; best-effort caveat (Pitfall 6) |
| SCHED-05 | One-time alarm disables itself after ringing | Detect via `alarmUpdates` plus resync reconciliation (Pitfall 7) |
| SCHED-06 | UserDefaults mapping per device | Codable `[UUID: [ScheduledOccurrence]]` store; keep out of SwiftData |
| SCHED-07 | Just-in-time AlarmKit authorization + denied banner | `requestAuthorization()`, `authorizationUpdates`, `NSAlarmKitUsageDescription` |
| ACT-01 | Skip Next | BirdiCore skip semantics; D-01, D-02, D-04 |
| ACT-02 | I'm Up inside sunrise window | BirdiCore window (D-03) |
| ACT-03 | `alarmUpdates` observer + `WakeRecord` | Pitfall 7 (dedupe, who-stopped ambiguity) |
| CHK-01 | Wake-Up Check section, JIT notification permission | `UNUserNotificationCenter.requestAuthorization`; D-07, D-08 |
| CHK-02 | "Are you up?" notification + 30 s pre-scheduled alarm | `UNNotificationAction` handled via delegate; Pitfall 8 |
| HOME-01 | Native alarm list CRUD | `@Query` + `List`; sorted by time of day (discretion) |
| HOME-02 | Next Alarm card | BirdiCore `nextOccurrence` across alarms |
| HOME-03 | Empty state with placeholder mascot | `ContentUnavailableView` with SF Symbol placeholder |
| EDIT-01 | Schedule section in Form sheet | Pattern 5 (editor draft struct, save clears skip) |
| EDIT-02 | Sunrise + Audio sections with Bedside Mode statement | Copy rule: no em dashes |
| WGT-01 | BirdiWidgets renders AlarmKit alert from `BirdiAlarmMetadata` | Widget extension + `ActivityConfiguration(for: AlarmAttributes<BirdiAlarmMetadata>.self)` (Pattern 2, CI compile check) |
| SET-01 | "Ring Alarms on This Device" toggle | `@AppStorage`/UserDefaults, default per `UIDevice.current.userInterfaceIdiom` |
</phase_requirements>

## Summary

Phase 1 is a greenfield build with an unusual constraint: the developer is on Linux with no Mac, so every Apple-framework line can only be compiled by GitHub Actions, and only `BirdiCore` can be tested locally. The research confirms this split is workable. This session ran a real Swift 6.2.4 toolchain on Linux (a podman `swift:6.2` container) and proved that `Calendar.nextDate(after:matching:matchingPolicy: .nextTime, repeatedTimePolicy: .first)` produces the exact DST behavior the requirements specify, and that Swift Testing runs under `swift test` on Linux. That makes SCHED-01 and FND-02 low risk. It also surfaced a manifest pitfall: `.iOS(.v26)` in `Package.swift` fails to compile unless `swift-tools-version` is 6.2 or newer.

The high-risk area is AlarmKit (iOS 26 only, no simulator experience available, no Mac). The API surface is documented and small. The things the plan cannot know in advance (custom tone format, length, bundle location, looping, behavior when the app is foreground, late firing when many alarms are scheduled close together) are community-reported and unconfirmed by Apple, so they must be treated as spike outputs (FND-07), not facts. Design so the tone IDs, file names, and the maximum number of scheduled occurrences are configuration, not hard-coded.

Apple Developer enrollment is now ACTIVE (confirmed 2026-12-17), so sequencing step C (bundle ID registration, App Store Connect record and API key, signing, TestFlight deploy workflow, device spike) is plannable now, and the roadmap's A then B then C build order is kept. Step C has a hard manual core that no automation can remove: Apple states the App Store Connect API must not be used to create apps, so the app record is created by hand in the App Store Connect website, and the API key is created by hand and stored as GitHub secrets. Everything else (registering IDs, certificates, profiles, archive, upload) can be driven from CI with `xcodebuild ... -allowProvisioningUpdates -authenticationKeyPath ...`, with the exact first-run behavior flagged as needing one real trial. There is no AlarmKit entitlement or Developer Portal capability: the only requirement is the `NSAlarmKitUsageDescription` Info.plist key (an Apple forum answer says an `com.apple.developer.alarmkit` entitlement does not exist and should be removed if added).

**Primary recommendation:** Put every decision that can be a pure function (occurrence dates, rolling-window diff, skip and I'm Up semantics, Wake-Up Check times, sound-manifest validation) into BirdiCore or a Linux-runnable script and test it exhaustively on Linux; keep the AlarmKit/SwiftData/SwiftUI layer thin and compile-checked by macOS CI; build the deploy pipeline as soon as the app target compiles (not last) so the device spike runs on a real TestFlight build early.

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Occurrence date math (DST, repeat days, rolling 14-day window) | BirdiCore (pure logic) | none | Must be Linux-testable (FND-02); Foundation `Calendar` only |
| Desired-vs-scheduled diff for `resyncAll()` | BirdiCore | BirdiShared `AlarmScheduler` applies the diff | Diff is a pure function over value types; I/O is separate |
| Skip / Undo / I'm Up window / Wake-Up Check timing | BirdiCore | BirdiShared | D-03 says BirdiCore owns the I'm Up window |
| Talking to `AlarmManager.shared` | BirdiShared (`AlarmScheduler`, `@Observable`) | Birdi app calls it | Only place that imports AlarmKit; single source of truth |
| SwiftData models, `BirdiSchemaV1`, migration plan | BirdiShared | Birdi app owns the `ModelContainer` | CloudKit-safe from day 1 (DEC-08) |
| AlarmKit-ID mapping store | BirdiShared (UserDefaults) | none | Per-device, never synced (DEC-12, SCHED-06) |
| Authorization state + denied banner | Birdi app (SwiftUI) | BirdiShared exposes state | UI concern; state from `authorizationUpdates` |
| Lock Screen / Dynamic Island / StandBy alert UI | BirdiWidgets extension | BirdiShared `BirdiAlarmMetadata` | WGT-01; no App Group, data travels in metadata |
| Wake-Up Check notification and "I'm up" action | Birdi app (`UNUserNotificationCenterDelegate`) | BirdiShared scheduler cancels the pre-scheduled alarm | Action may run with app in background |
| Daily top-up | Birdi app (`BGAppRefreshTask` registration) | BirdiShared `resyncAll()` | Registration must occur at launch in the app target |
| Sound manifest validation | CI script (Python, runs on Linux and macOS) | none | FND-04; no Apple tooling needed |
| Build, test, sign, deploy | GitHub Actions | none | Only place app targets build |
| App record, API key, bundle ID decisions | Human, one time, in Apple web consoles | CI consumes secrets | App record creation is not available via API |

## Standard Stack

### Core

| Component | Version | Purpose | Why Standard |
|-----------|---------|---------|--------------|
| Swift | 6.2 (Linux verified: 6.2.4 in `swift:6.2` image) | Language | Matches Xcode 26 toolchain line [VERIFIED: podman run swift:6.2 printed Swift 6.2.4] |
| swift-tools-version | 6.2 | `Package.swift` manifests | Required for `.iOS(.v26)`, `.watchOS(.v26)`, `.macOS(.v26)`; with an older manifest version the compile fails with "'v26' ... introduced in PackageDescription 6.2" [VERIFIED: executed this session] |
| Swift Testing (`import Testing`) | ships with 6.2 toolchain | BirdiCore tests | Ran under `swift test` on Linux: "Test springForward() passed" [VERIFIED: executed this session] |
| AlarmKit | iOS 26.0+ | Alarms that break through Silent and Focus | [CITED: developer.apple.com/documentation/alarmkit] |
| SwiftData | iOS 17+ | Local models | `VersionedSchema`, `SchemaMigrationPlan` [CITED: developer.apple.com/documentation/swiftdata/versionedschema] |
| BackgroundTasks | iOS 13+ | Daily top-up | `BGAppRefreshTaskRequest` [CITED: developer.apple.com/documentation/backgroundtasks/bgapprefreshtaskrequest] |
| UserNotifications | iOS 10+ | Wake-Up Check "Are you up?" | `UNNotificationAction` handled by delegate [CITED: developer.apple.com/documentation/usernotifications/unnotificationaction] |
| XcodeGen | 2.45.2 (latest seen via search) | Generate `.xcodeproj` from `project.yml` | DEC-06; supports local packages and app extensions [CITED: github.com/yonaskolb/XcodeGen Docs/ProjectSpec.md] |
| GitHub Actions `macos-26` (arm64) | Xcode 26.6 default | iOS builds | `macos-26`, `macos-26-xlarge` and `macos-latest` map to the macOS 26 arm64 image; Xcode 26.6 default, 26.5 to 26.0.1 also installed [CITED: github.com/actions/runner-images] |
| `xcodebuild` (`archive`, `-exportArchive`) | Xcode 26.x | Sign and upload to TestFlight | `-allowProvisioningUpdates` plus `-authenticationKeyPath/-KeyID/-KeyIssuerID`; ExportOptions `destination: upload` [CITED: developer.apple.com/forums/thread/756929, docs.devin.ai TestFlight page; not an Apple reference page, see A6] |
| GitHub Actions Linux + `swift:6.2` container | 6.2 | BirdiCore job | Same image verified locally with podman |

### Supporting

| Component | Version | Purpose | When to Use |
|-----------|---------|---------|-------------|
| Python 3 stdlib | 3.x (3.15.2 locally) | `scripts/check_sounds.py`, `scripts/generate_tones.py` | No pip dependencies; runs on Linux dev box and macOS runner |
| ffmpeg | 9.0.2 locally | Optional: inspect or convert CAF | Not required in CI; generator is pure Python |
| podman | 6.2.1 locally | Run `swift test` locally on Linux | Local substitute for CI Linux job |
| gh CLI | 2.104.0 locally | Create remote, set secrets (`gh secret set`) | Needed once the repo gets a remote |

### Alternatives Considered

| Instead of | Could Use | Tradeoff |
|------------|-----------|----------|
| `xcodebuild -exportArchive` with `destination: upload` | `xcrun altool --upload-app --apiKey --apiIssuer` | Apple engineer: altool does not support individual API keys, only Team keys [CITED: developer.apple.com/forums/thread/756929]. Use as fallback with a Team key |
| `xcodebuild` upload | `apple-actions/upload-testflight-build` or fastlane `pilot` | Extra third-party supply chain (see Security); only if the xcodebuild path fails |
| Swift Testing for app test targets | XCTest | Swift Testing is fine on Xcode 26; XCTest only needed for UI tests (none planned) |
| Pure-Python CAF writer | ffmpeg `-c:a pcm_s16le out.caf` | ffmpeg also produces a valid CAF (verified), but adds a tool dependency to CI |
| UserDefaults ID map (DEC-12) | SwiftData table | Rejected: would sync via CloudKit in Phase 5 and break per-device scheduling |

**Installation (CI macOS job):**
```bash
brew install xcodegen   # idempotent; skip if already present
```
No third-party Swift packages are used in Phase 1. BirdiCore has zero dependencies.

**Version verification:** There are no npm, PyPI or crates packages in this phase, so `package-legitimacy check` does not apply. XcodeGen version came from a web search result listing 2.45.2 as latest; confirm with `brew info xcodegen` in the first CI run and pin if desired. [CITED: github.com/yonaskolb/XcodeGen/releases via search snippet]

## Package Legitimacy Audit

| Package | Registry | Age | Downloads | Source Repo | Verdict | Disposition |
|---------|----------|-----|-----------|-------------|---------|-------------|
| XcodeGen | Homebrew formula (not npm/PyPI/crates) | years (releases 2.4x) | n/a | github.com/yonaskolb/XcodeGen | not run (seam supports npm/pypi/crates only) | Approved as a build tool, not a code dependency |
| actions/checkout | GitHub Actions | official | n/a | github.com/actions/checkout | n/a | Approved (first-party GitHub action) |

**Packages removed due to SLOP verdict:** none
**Packages flagged SUS:** none
No application dependencies are installed, which is deliberate for a first phase: the whole surface is first-party Apple frameworks plus Foundation. Any third-party Swift package or third-party GitHub Action proposed later (for example `apple-actions/upload-testflight-build`) must be tagged `[ASSUMED]`, pinned by commit SHA, and gated behind a `checkpoint:human-verify`.

## Architecture Patterns

### System Architecture Diagram

```
 User edits alarm / launch / foreground / TZ change / day change / daily BGAppRefresh
        |
        v
 [Birdi app]  SwiftUI Alarms Home + Editor + Settings
        |  (SwiftData ModelContext: WakeAlarm, WakeRecord)
        v
 [BirdiShared]  AlarmScheduler (@Observable)  <--------------------------+
        |                                                                  |
        | 1. snapshot WakeAlarm -> value types (AlarmSpec)                |
        | 2. read UserDefaults ScheduledOccurrence map (per device)       |
        v                                                                  |
 [BirdiCore]  pure functions (Linux-tested)                                |
        |  occurrences(spec, now, calendar, windowDays=14)                 |
        |  resyncPlan(desired, scheduled) -> {toSchedule, toCancel}        |
        |  skip / undo / imUpWindow / wakeUpCheckTimes                     |
        v                                                                  |
 AlarmScheduler applies plan:                                              |
   AlarmManager.shared.schedule(id:configuration:)  -> fires at T          |
   AlarmManager.shared.cancel(id:)                                         |
   write new map to UserDefaults                                           |
        |                                                                  |
        v                                                                  |
 [AlarmKit system]  rings on Lock Screen, over Focus/Silent                |
        |  alarmUpdates (AsyncSequence<[Alarm], Never>) --------------------+
        |     -> detect fired/stopped -> WakeRecord, one-time auto-disable
        v
 [BirdiWidgets]  renders Lock Screen / Dynamic Island / StandBy UI from BirdiAlarmMetadata

 Wake-Up Check branch: UNUserNotificationCenter "Are you up?" at T+delay
   action "I'm up" -> delegate -> cancel pre-scheduled AlarmKit alarm (T+delay+30s) -> wakeUpCheckPassed = true
   no action -> AlarmKit alarm rings

 Ship path: git push -> GitHub Actions (Linux swift test | macOS xcodegen+build+test)
   -> main only: archive (CURRENT_PROJECT_VERSION = run number) -> exportArchive destination=upload
   -> App Store Connect -> TestFlight -> device (spike FND-07, success criteria 4 and 5)
```

### Recommended Project Structure

```
project.yml                      # XcodeGen spec (only project definition)
Packages/
  BirdiCore/                     # Foundation only, swift test on Linux
    Package.swift                # swift-tools-version: 6.2
    Sources/BirdiCore/
    Tests/BirdiCoreTests/
  BirdiShared/                   # SwiftData, AlarmKit, AppIntents; depends on BirdiCore
    Package.swift
    Sources/BirdiShared/
    Tests/BirdiSharedTests/      # macOS CI only
Birdi/
  App/  Views/  Resources/Sounds/{*.caf, sounds.json}
BirdiWidgets/
scripts/
  generate_tones.py              # D-06 reproducible CC0 tones
  check_sounds.py                # FND-04 license/missing/unlisted
  ExportOptions.plist            # Step C
.github/workflows/
  ci-linux.yml  ci-macos.yml  deploy.yml (Step C)
```

Package location under `Packages/` is a recommendation. XcodeGen requires only that `path:` point at a directory containing a `Package.swift` [CITED: XcodeGen ProjectSpec.md].

### Pattern 1: Pure scheduling core with explicit time inputs

**What:** BirdiCore takes `now: Date` and `calendar: Calendar` as parameters and returns value types. Nothing reads the system clock or time zone.
**Verified behavior (America/New_York, Swift 6.2.4 on Linux, `nextDate(... .nextTime, .first)`):**
```
spring: after 2026-03-07 12:00:00 -05:00 matching 2:30 -> 2026-03-08 03:00:00 -04:00
fall: after 2026-10-31 12:00:00 -04:00 matching 1:30 -> 2026-11-01 01:30:00 -04:00
after-first: after 2026-11-01 01:30:00 -04:00 matching 1:30 -> 2026-11-02 01:30:00 -05:00
normal: after 2026-06-01 08:00:00 -04:00 matching 7:0 -> 2026-06-02 07:00:00 -04:00
```
[VERIFIED: executed this session in `docker.io/library/swift:6.2` via podman]. Spring-forward 2:30 fires at 3:00; fall-back 1:30 fires at the first occurrence (EDT) and the next search after it goes to the following day, so it fires once. This is exactly SCHED-01.

**Example:**
```swift
// Source: verified locally; API per Apple Calendar.nextDate
import Foundation

public struct Occurrence: Hashable, Codable, Sendable {
    public let alarmID: UUID
    public let fireDate: Date
}

public func nextFireDate(after: Date, hour: Int, minute: Int, weekday: Int?, calendar: Calendar) -> Date? {
    var c = DateComponents(hour: hour, minute: minute, second: 0)
    c.weekday = weekday   // nil for "any day"
    return calendar.nextDate(after: after, matching: c,
                             matchingPolicy: .nextTime, repeatedTimePolicy: .first)
}
```
Generate the window by repeatedly calling `nextDate(after:)` from the previous result (do not add 86,400 seconds, which breaks across DST), stopping when the date is past `now + 14 days`. For repeat days, either match one weekday component per `repeatDays` entry and merge-sort, or iterate `nextDate` with a `weekday` filter; test both on a DST boundary.

### Pattern 2: AlarmKit scheduling shape

**What:** One `.fixed(Date)` AlarmKit alarm per occurrence, each with its own `UUID` recorded in the local mapping.
**API surface read from Apple docs this session:**
- `AlarmManager.shared.requestAuthorization()`, `authorizationState`, `authorizationUpdates`; AlarmKit asks automatically when the first alarm is added if the app has not requested [CITED: developer.apple.com/documentation/alarmkit/alarmmanager]
- `schedule(id:configuration:)`, `cancel(id:)`, `stop(id:)`, `alarms`, `alarmUpdates` [CITED: developer.apple.com/documentation/alarmkit/alarmmanager]
- `Alarm.Schedule` has "case fixed(Date)": "A one-shot alarm that fires at a specific time, not a time relative to the current time zone." [VERIFIED: developer.apple.com/documentation/alarmkit/alarm/schedule-swift.enum.md]
- `AlarmPresentation.Alert.init(title:secondaryButton:secondaryButtonBehavior:)` is current; the `stopButton:` variant is deprecated and "The system provides a stop button automatically." [VERIFIED: developer.apple.com/documentation/alarmkit/alarmpresentation/alert-swift.struct.md]
- `AlarmAttributes<Metadata: AlarmMetadata>` init is `init(presentation:metadata:tintColor:)` and conforms to `ActivityAttributes` [VERIFIED: developer.apple.com/documentation/alarmkit/alarmattributes.md]
- Sound: `AlertConfiguration.AlertSound` offers `static func named(String)` and `.default` [VERIFIED: developer.apple.com/documentation/activitykit/alertconfiguration/alertsound.md]
- `NSAlarmKitUsageDescription` must be present and non-empty in Info.plist or alarms cannot be scheduled [CITED: developer.apple.com/documentation/alarmkit/scheduling-an-alarm-with-alarmkit]
- No AlarmKit entitlement or Developer Portal capability toggle exists: an Apple forum answer asked whether an AI tool had invented `com.apple.developer.alarmkit` and said to remove it [CITED: developer.apple.com/forums/thread/797950; absence claim from a forum answer, so MEDIUM, see A11]. Do not add one to `project.yml`.
- Only one documented `AlarmError` case: `maximumLimitReached` [CITED: developer.apple.com/documentation/alarmkit/alarmmanager/alarmerror]

**Example (shape only; compile-check in CI):**
```swift
// Source: Apple AlarmKit docs; [ASSUMED] exact initializer labels, confirm by CI compile (A1)
import AlarmKit
import SwiftUI

struct BirdiAlarmMetadata: AlarmMetadata {
    var label: String = ""
    var sunriseTime: Date? = nil
    var hasChallenge: Bool = false
}

func schedule(occurrence: Date, label: String, soundFile: String, meta: BirdiAlarmMetadata) async throws -> UUID {
    let id = UUID()
    let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: label.isEmpty ? "Alarm" : label))
    let attributes = AlarmAttributes(presentation: AlarmPresentation(alert: alert),
                                     metadata: meta, tintColor: .orange)
    let config = AlarmManager.AlarmConfiguration.alarm(
        schedule: .fixed(occurrence),
        attributes: attributes,
        sound: .named(soundFile))          // full file name with extension, per forum report
    _ = try await AlarmManager.shared.schedule(id: id, configuration: config)
    return id
}
```
Treat `.named("crisp_chime.caf")` (full file name including extension, file in the main bundle or `Library/Sounds`) as a hypothesis to confirm in the FND-07 spike [community report only: Apple Developer Forums thread 836432; LOW].

**Widget (WGT-01):** AlarmKit alert UI is rendered by a widget extension using `ActivityConfiguration(for: AlarmAttributes<BirdiAlarmMetadata>.self)` [ASSUMED from Apple's sample pattern; confirm by CI compile]. Apple states AlarmKit "expects a widget extension if an app supports a countdown presentation. Otherwise, the system may unexpectedly dismiss alarms and fail to alert." Birdi does not use countdown, but ship the extension anyway (WGT-01 requires custom Lock Screen UI) [CITED: scheduling-an-alarm-with-alarmkit]. A Live Activities Info.plist flag (`NSSupportsLiveActivities`) on the app target may be required by the widget side [ASSUMED: A12]; add it in `project.yml` and let the first TestFlight device run confirm.

### Pattern 3: CloudKit-safe, versioned SwiftData from day 1

**What:** Copy blueprint models, with defaults on every property, no `.unique`, wrapped in `BirdiSchemaV1`.
**Blueprint values to reproduce exactly (quoted from `docs/BIRDI_BLUEPRINT.md`, read this session):**
```
67:final class WakeAlarm {
68:    var id: UUID = UUID()
69:    var label: String = ""
70:    var hour: Int = 7                     // Local wall-clock 0...23
71:    var minute: Int = 0                   // Local wall-clock 0...59
72:    var repeatDays: [Int] = []            // 1 = Sunday ... 7 = Saturday; empty = one-time
73:    var isEnabled: Bool = true
74:    var skippedOccurrence: Date? = nil    // Fire date of the skipped occurrence; cleared once it passes
...
77:    var sunrise: SunriseConfig = SunriseConfig()
78:    var audio: AudioConfig = AudioConfig()
79:    var heavySleeper: HeavySleeperConfig = HeavySleeperConfig()
...
82:    var wakeUpCheckEnabled: Bool = false
83:    var wakeUpCheckDelayMinutes: Int = 5
```
[VERIFIED: docs/BIRDI_BLUEPRINT.md:67-83]. Config structs: `SunriseConfig` fields `isEnabled = true`, `durationMinutes = 20`, `useScreenSunrise = true`, `homeKitConfigured = false`, `homeKitAccessoryIDs: [UUID] = []`, `requireAtHome = true` [VERIFIED: docs/BIRDI_BLUEPRINT.md:102-109]. `AudioConfig`: `preAlarmSoundID: String? = "gentle_birds"`, `primaryAlarmSoundID: String = "crisp_chime"`, `preAlarmMaxVolume: Float = 0.4` [VERIFIED: docs/BIRDI_BLUEPRINT.md:111-115]. `ChallengeType`: `shake`, `tap`, `mantra`, `photoHunt` [VERIFIED: docs/BIRDI_BLUEPRINT.md:117-122]. `WakeRecord` fields: `id`, `alarmID`, `scheduledTime`, `dismissedTime`, `dismissedEarly`, `challengeCompleted: ChallengeType?`, `backupChainExhausted`, `wakeUpCheckPassed: Bool?`, `briefingShown` [VERIFIED: docs/BIRDI_BLUEPRINT.md:135-144].

**Rules (Apple):** SwiftData with CloudKit cannot use `.unique`, non-optional relationships or the `.deny` delete rule; a schema promoted to production is additive only [CITED: developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices].

**Versioned schema:** `VersionedSchema` requires `static var versionIdentifier: Schema.Version` and `static var models: [any PersistentModel.Type]` [VERIFIED: developer.apple.com/documentation/swiftdata/versionedschema.md].
```swift
// Source: Apple VersionedSchema docs (protocol requirements); migration plan shape [ASSUMED] standard SwiftData usage
enum BirdiSchemaV1: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [WakeAlarm.self, WakeRecord.self] }
}
enum BirdiMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [BirdiSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
// let container = try ModelContainer(for: Schema(versionedSchema: BirdiSchemaV1.self),
//                                    migrationPlan: BirdiMigrationPlan.self,
//                                    configurations: ModelConfiguration(cloudKitDatabase: .none))
```
Pass `cloudKitDatabase: .none` explicitly in Phases 1 to 4 so SwiftData never attempts sync even if an entitlement appears later [CITED: syncing-model-data article, "Disable automatic sync"]. Declare `@Model` classes `public` with a `public init` since they live in a package; keep all `@Model` types in one module.

### Pattern 4: Codable config structs with `decodeIfPresent`

Every config struct gets a custom `init(from:)` that falls back to the property default for every key, and `ChallengeType` decoding must tolerate unknown raw values by falling back to `.shake`. Unit-test with a JSON missing every field and a JSON with an extra unknown field. See Pitfall 3 for the SwiftData-storage caveat.

### Pattern 5: Alarm Editor uses a draft value, not the live model

Edit a local `AlarmDraft` struct and write back on Save. Save does three things in order: clear `skippedOccurrence` (D-02), persist, call `resyncAll()`. This makes Cancel free and makes D-02 testable as a pure BirdiCore function `applyEdit(old, new) -> new with skip cleared`.

### Pattern 6: XcodeGen `project.yml` essentials

```yaml
# Source: XcodeGen ProjectSpec.md (local packages, app-extension embed, info properties)
name: Birdi
options:
  deploymentTarget:
    iOS: "26.0"
packages:
  BirdiCore:
    path: Packages/BirdiCore
  BirdiShared:
    path: Packages/BirdiShared
targets:
  Birdi:
    type: application
    platform: iOS
    sources: [Birdi]
    dependencies:
      - package: BirdiCore
      - package: BirdiShared
      - target: BirdiWidgets          # embedded by default for application targets
    info:
      path: Birdi/Info.plist
      properties:
        NSAlarmKitUsageDescription: "Birdi uses alarms to wake you at the times you choose."
        NSSupportsLiveActivities: true            # [ASSUMED] A12
        BGTaskSchedulerPermittedIdentifiers: ["<bundle-prefix>.refresh"]
        ITSAppUsesNonExemptEncryption: false      # avoids the export-compliance prompt in TestFlight [ASSUMED] A13
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: <bundle-prefix>.Birdi
        DEVELOPMENT_TEAM: <TEAM_ID>
        CODE_SIGN_STYLE: Automatic
  BirdiWidgets:
    type: app-extension
    platform: iOS
    sources: [BirdiWidgets]
    dependencies:
      - package: BirdiShared
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: <bundle-prefix>.Birdi.Widgets
schemes:
  Birdi:
    build: { targets: { Birdi: all } }
    test:  { targets: [BirdiTests] }
```
Embedding, `info:` generation, `packages:` with `path:`, test target types `bundle.unit-test`, and per-target `deploymentTarget` are documented [CITED: XcodeGen ProjectSpec.md]. Bundle ID values depend on the one-way decision (Open Question 1). The widget ID must start with the app ID. Do not commit the generated `.xcodeproj`; CI regenerates it (FND-01). Simulator builds pass `CODE_SIGNING_ALLOWED=NO`, which overrides the team setting for CI test runs; archive builds do not.

### Pattern 7: macOS CI job

```yaml
# Source: runner-images README for macOS 26 arm64 (labels, Xcode, simulators); xcodebuild flags [ASSUMED] standard
jobs:
  build-test:
    runs-on: macos-26
    steps:
      - uses: actions/checkout@v4
      - run: sudo xcode-select -s /Applications/Xcode_26.6.app
      - run: brew install xcodegen || true
      - run: xcodegen generate
      - run: |
          xcodebuild test -scheme Birdi \
            -destination 'platform=iOS Simulator,name=iPhone 17' \
            CODE_SIGNING_ALLOWED=NO
```
Runner image facts: `macos-26` is arm64, default Xcode 26.6, also 26.5, 26.4.1, 26.3, 26.2, 26.1.1, 26.0.1; iOS simulator runtimes 26.2, 26.4, 26.5; device names include "iPhone 17" [CITED: github.com/actions/runner-images macos-26-arm64 README, fetched this session]. An Xcode 27 runner image went GA on 2026-10-15 [CITED: GitHub changelog via search], so pin Xcode explicitly. Confirm `actions/checkout` major at write time (A7).

Linux job:
```yaml
  core:
    runs-on: ubuntu-latest
    container: swift:6.2
    steps:
      - uses: actions/checkout@v4
      - run: cd Packages/BirdiCore && swift test
```
Local equivalent (verified): `podman run --rm -v "$PWD/Packages/BirdiCore":/w:Z docker.io/library/swift:6.2 bash -c 'cp -r /w /tmp/p && cd /tmp/p && swift test'`. The image is already pulled locally (3.83 GB).

### Pattern 8: Sound manifest, generator and checker

- Manifest path and fields from FND-04: "`Birdi/Resources/Sounds/sounds.json` lists id, file, kind, title, author, sourceURL and license" [VERIFIED: .planning/REQUIREMENTS.md:19]. Allowed licenses CC0 and CC BY; rejected NC and ND [VERIFIED: docs/BIRDI_BLUEPRINT.md:244-246].
- `check_sounds.py` (stdlib `json`, `pathlib`) fails on: a license outside an allow-list (`CC0-1.0`, `CC-BY-4.0`, `CC-BY-3.0`, fail closed so NC/ND and unknown strings fail), a listed file that does not exist, any `.caf/.m4a/.wav/.mp3` file in the Sounds directory not listed, duplicate ids. Add Python unit tests (run on Linux in the core job).
- `generate_tones.py`: pure-Python CAF writer, verified to produce a file ffprobe decodes as "codec_name=pcm_s16be sample_rate=44100 channels=1 duration=2.000000". Layout: `caff` header, version 1, flags 0; `desc` chunk via `struct.pack(">d4sIIIII", rate, b"lpcm", 0, 2, 1, 1, 16)`; `data` chunk with a 4-byte edit count then big-endian 16-bit samples. [VERIFIED: executed this session]. Whether AlarmKit accepts big-endian PCM `.caf` on device is unproven (FND-07, A10); keep the generator able to emit little-endian or AAC-in-CAF cheaply.
- Manifest `license` for generated tones: `CC0-1.0`; `author`: the project; `sourceURL`: the generator script path or repo URL.

### Pattern 9: Deploy workflow (Step C, now plannable)

Facts gathered this session (Apple forum answers and a CI vendor guide; no single Apple reference page, so MEDIUM):

1. Archive:
```bash
xcodebuild -project Birdi.xcodeproj -scheme Birdi -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/Birdi.xcarchive \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID" \
  CURRENT_PROJECT_VERSION=${{ github.run_number }} archive
```
[CITED: docs.devin.ai/onboard-devin/environment/testflight.md for the archive shape; the blueprint already specifies `-allowProvisioningUpdates -authenticationKeyPath` at docs/BIRDI_BLUEPRINT.md:24 and the run-number build number]
2. Export and upload in one step with `ExportOptions.plist` containing `method` = `app-store-connect` (legacy value `app-store`), `destination` = `upload`, `teamID`, `signingStyle` = `automatic`:
```bash
xcodebuild -exportArchive -archivePath build/Birdi.xcarchive -exportOptionsPlist scripts/ExportOptions.plist \
  -exportPath build/export -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"
```
[CITED: developer.apple.com/forums/thread/756929 and docs.devin.ai TestFlight page]
3. Key: must be a **Team** key (not an individual key). altool "does not support individual API Keys" per an Apple engineer; an individual key also failed with xcodebuild on Xcode 15.4+ in that thread [CITED: developer.apple.com/forums/thread/756929]. Required role is **App Manager**; if Xcode cannot create a distribution certificate with App Manager, use **Admin** [CITED: docs.devin.ai TestFlight page]. Recommend creating the key as Admin only if the first run fails on certificate creation (least privilege first).
4. Key file handling: write the `.p8` from the GitHub secret to `$RUNNER_TEMP` (or `~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8`, the location altool and Xcode also search), `chmod 600`, never `echo`, delete in an `always()` step.
5. Build number: `${{ github.run_number }}` is monotonic per workflow, but App Store Connect requires a build number higher than any prior upload for the same marketing version. If `deploy.yml` is ever recreated or renamed, run numbers restart; keep one workflow file name, or add an offset variable. [ASSUMED: A14]
6. Trigger: `deploy.yml` on push to `main` plus `workflow_dispatch`, never on pull requests (secrets), with `concurrency` so two deploys do not race.
7. Fallbacks, in order: `xcrun altool --upload-app -f x.ipa -t ios --apiKey --apiIssuer` with a Team key, then fastlane `pilot`, then `apple-actions/upload-testflight-build` pinned by SHA.

### Anti-Patterns to Avoid

- **Using `.relative` schedules with `repeats`:** forbidden by DEC-01; cannot skip a single day.
- **Adding 86,400 seconds to step days:** breaks across DST; always step via `Calendar`.
- **Reading `Date()` or `TimeZone.current` inside BirdiCore:** makes DST tests non-deterministic; inject them.
- **Storing the AlarmKit ID map in SwiftData:** would sync in Phase 5 and break per-device scheduling (DEC-12).
- **Hard-coding tone filenames or a 30-second limit:** the spike may change them; read from `sounds.json`.
- **Treating simulator results as proof of AlarmKit behavior:** only the FND-07 spike counts [ASSUMED].
- **Hand-editing or committing `.pbxproj`:** violates FND-01 and DEC-06.
- **Adding an AlarmKit entitlement:** it does not exist; a made-up entitlement can break signing [CITED: forums thread 797950].
- **Creating the API key or app record by trial-and-error mid-pipeline:** do the human steps once, up front, as explicit checkpoint tasks.

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Next-occurrence date math | Manual hour/minute arithmetic, `+86400` | `Calendar.nextDate(after:matching:matchingPolicy:repeatedTimePolicy:)` | DST rules verified exactly as required |
| Alarms that ring over Silent/Focus | `UNNotification` sounds, background audio tricks | AlarmKit | Only sanctioned path [CITED: DTS FAQ, forums thread 797158] |
| Local project file | Hand-written `.pbxproj` | XcodeGen | FND-01 |
| Data migration engine | Custom JSON versioning for the store | SwiftData `VersionedSchema` + `SchemaMigrationPlan` | DATA-04 |
| Sound license checks by eye | Manual review | `check_sounds.py` in CI | FND-04 fails the build |
| Certificates and provisioning profiles | Manual cert export and fastlane `match` repo | `-allowProvisioningUpdates` with an API key (blueprint approach) | Fewer moving parts; `match` is the documented fallback |
| App Store Connect upload client | Custom JWT plus HTTP calls | `xcodebuild -exportArchive` with `destination: upload` | Apple-maintained |
| Periodic wakeups | Silent push, background audio | `BGAppRefreshTask` plus 14-day window | Window makes top-up a safety net |

**Key insight:** The design makes timing correctness a property of pure functions plus a 14-day buffer, so unreliable pieces (BGAppRefresh, AlarmKit quirks, no simulator fidelity) degrade gracefully instead of breaking the alarm.

## Step C: Enrollment-Gated Work (now unblocked)

Enrollment is active, so these are ordinary plan tasks. Order matters because several are human actions in Apple web consoles that CI cannot do.

| # | Task | Who | Automation | Notes |
|---|------|-----|------------|-------|
| C1 | Decide bundle ID prefix and exact IDs (app, widget, watch placeholder) | User | `checkpoint:decision` | One-way. Widget ID must be prefixed by app ID. Also record the Team ID |
| C2 | Register App IDs | CI or user | `-allowProvisioningUpdates` with an API key can create App IDs and profiles during archive [ASSUMED: A15]; manual alternative in the Developer Portal (Identifiers); API alternative `POST /v1/bundleIds` (works per a forum report, no capability needed for AlarmKit) | No special capability is required for Phase 1 (AlarmKit has none; App Groups are not used per DEC-09; iCloud and Background Modes capabilities arrive in Phase 5) |
| C3 | Create the App Store Connect app record | User, manual | None. Apple says do not use the API to create apps; create it on the website, and it must exist before a build upload [CITED: developer.apple.com/documentation/appstoreconnectapi/apps.md and help/app-store-connect/create-an-app-record/add-a-new-app via search results] | `checkpoint:human-action`. Needs name, primary language, bundle ID (from C2), SKU. App name may be taken; have a fallback name |
| C4 | Create a Team API key (App Manager, escalate to Admin only if needed); note Key ID and Issuer ID; download the `.p8` once | User, manual | None | The `.p8` can only be downloaded once. Put it directly into secrets |
| C5 | Set GitHub secrets: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY` (and `APPLE_TEAM_ID` as a variable) | User or `gh secret set` | `gh secret set ASC_PRIVATE_KEY < AuthKey_XXXX.p8` | Requires the GitHub remote from Open Question 2 |
| C6 | Write `deploy.yml` and `ExportOptions.plist`; first run to TestFlight | Agent | CI | Expect 1 to 3 iterations; failures are most likely cert creation role, missing app record, or export compliance |
| C7 | Add yourself as an internal TestFlight tester and install | User | None | Internal testing of a new build is not gated by Beta App Review [ASSUMED: A16] |
| C8 | Device spike FND-07, then success criteria 4 and 5 (ring while locked with Lock Screen alert, time zone change) | User with agent-written spike build | `checkpoint:human-verify` | See Spike Checklist |

Sequencing recommendation for the planner: do C1 to C5 as soon as the repo has a remote and an app target that compiles in CI (end of Wave B start), so the deploy pipeline and an early TestFlight build exist before the UI work completes. The earlier a real device build exists, the earlier the spike can resolve the tone-format questions, which feed back into the placeholder tones (D-06) and the window size.

## Runtime State Inventory

Not applicable: Phase 1 is greenfield (repository holds only `docs/` and `.planning/`). No rename, refactor, or migration. [VERIFIED: git status shows `?? docs/` and no source tree]

## Common Pitfalls

### Pitfall 1: Manifest platform versions need tools-version 6.2
**What goes wrong:** `platforms: [.iOS(.v26)]` fails: "'v26' is unavailable ... introduced in PackageDescription 6.2".
**How to avoid:** Use `// swift-tools-version: 6.2` in every `Package.swift`. [VERIFIED: reproduced and fixed this session]
**Warning signs:** CI Linux job fails at manifest compile before any test runs.

### Pitfall 2: The Linux job must not touch BirdiShared
BirdiShared imports SwiftData, AlarmKit, AppIntents and cannot build on Linux. Run `swift test` only inside `Packages/BirdiCore`. Keep BirdiCore free of `import SwiftData`, `Combine`, `os`, `Observation`. Gate with a CI grep: fail if `grep -RhE "^import " Packages/BirdiCore/Sources | grep -v Foundation` is non-empty.

### Pitfall 3: Embedded Codable structs in SwiftData do not behave like JSON blobs
**What goes wrong:** A custom `init(from:)` with `decodeIfPresent` is safe for JSON decoding, but SwiftData may store a Codable struct as a composite attribute and not route through your decoder. Adding a field to a struct later may then need a real (lightweight) migration. I could not verify this without a Mac.
**How to avoid:** Decide explicitly in a plan task: either (a) store each config as a `Data` JSON blob attribute with computed typed accessors, where `decodeIfPresent` truly protects you, or (b) store the structs directly and add a macOS CI migration test. Recommend (a); it also gives the `.birdi` export (Phase 4) a stable JSON shape. [ASSUMED: A2]

### Pitfall 4: AlarmKit sound facts are unproven
Community reports (not Apple): custom sound must be in the app bundle or `Library/Sounds`, referenced as `.named("file.caf")` with extension (thread 836432); a 30-second cap and non-looping playback (threads 795417, 797172; the second returned HTTP 429 and was not read in full); dense scheduling a few minutes apart reportedly fires late on a locked device (thread 825427); alarms set on iOS 26.1 reportedly stopped ringing after 26.2 beta 3 (thread 809398). [LOW, unverified: A3]. Plan for: placeholder tones of 25 seconds or less, the spike recording exact values, and resync on every launch.

### Pitfall 5: `maximumLimitReached` with 14 days times N alarms
No documented fixed limit, but `AlarmError.maximumLimitReached` can be thrown [CITED: alarmerror docs]. 7 alarms x 14 days is 98 alarms. The scheduler must catch the error, schedule the nearest occurrences first, and shrink the window rather than fail whole. Make window days and the total cap configurable; record the ceiling in the spike.

### Pitfall 6: BGAppRefreshTask is best-effort
The system decides if and when it runs [ASSUMED: A4]. That is why the window is 14 days and why `resyncAll()` also runs on launch, foreground, `NSSystemTimeZoneDidChange` and `NSCalendarDayChanged`. Register the handler before the end of app launch, list the identifier under `BGTaskSchedulerPermittedIdentifiers`, resubmit a new `BGAppRefreshTaskRequest` each time it runs, and call `task.setTaskCompleted(success:)`. CI can only compile it.

### Pitfall 7: Detecting "rang and was stopped" from `alarmUpdates`
`alarmUpdates` emits the current set; an alarm leaving the set means it is no longer scheduled but not why. Reconcile against your own mapping: if an occurrence you did not cancel disappears and its fire date has passed, treat it as dismissed; create `WakeRecord` once (dedupe on alarm ID plus fire date, because the stream replays on every launch). One-time auto-disable (SCHED-05) must use the same reconciliation and also run from `resyncAll()` on launch, because the app may not be running when the alarm rings. Distinguishing Stop on the Lock Screen from in-app is not possible from the documented API [ASSUMED: A5].

### Pitfall 8: Wake-Up Check actions when the app is not running
The action reaches `userNotificationCenter(_:didReceive:withCompletionHandler:)` [CITED: UNNotificationAction doc]. Set the delegate and register categories at launch, before the first scene appears, or the action is lost. Use a non-foreground action option so tapping "I'm up" does not open the app [ASSUMED: A9]. The handler must cancel the pre-scheduled AlarmKit alarm and set `wakeUpCheckPassed` using only data in the notification `userInfo` plus the UserDefaults map; the SwiftData container may have to be opened inside the handler. Schedule the notification and the T+delay+30 s alarm together so a failure of one cancels the other.

### Pitfall 9: Missing `NSAlarmKitUsageDescription` fails silently or at schedule time
Put it in `project.yml` `info.properties`. Add a macOS CI step that reads the generated Info.plist with `plutil -extract NSAlarmKitUsageDescription raw` and fails if empty.

### Pitfall 10: Hidden or passcode-protected apps cannot ring
DTS FAQ says hidden or locked apps fail silently [CITED: forums thread 797158]. Note in the spike; not a Phase 1 blocker.

### Pitfall 11: Em dashes in user-facing strings
Blueprint rule: plain English, no em dashes. Add a CI grep over `Birdi/` string literals and `.xcstrings` for the em dash character.

### Pitfall 12: Branch name and no remote
Local branch is `master`, there is no remote, and docs assume `main`. Workflows triggered on `main` never run until renamed and pushed. Get the user's OK, then `git branch -m master main`.

### Pitfall 13: Upload and signing failure modes in CI
Likely first-run failures and the fix to try first: "No Accounts with App Store Connect Access" (-19000) means the key is an individual key or the Key ID, Issuer ID or path is wrong, so use a Team key [CITED: forums thread 756929]; `Invalid authentication key credential` or a PEM error means the secret lost its newlines or has extra quoting, so write it with `printf '%s\n'` from the secret and verify with `openssl pkey -in key.p8 -noout`; certificate creation refused means escalate the key from App Manager to Admin; "app record not found" or missing build upload target means C3 was skipped; export compliance prompt on every build means `ITSAppUsesNonExemptEncryption` is unset. The `-exportArchive` step with `destination: upload` uploads directly, so there is no `.ipa` artifact unless you also export once with `destination: export`.

### Pitfall 14: Widget extension signing and bundle IDs
Automatic signing creates a profile for each target. If the widget's bundle ID does not start with the app's ID, the archive fails validation. Register both before the first archive, or let `-allowProvisioningUpdates` create both and confirm in the portal after run one.

## Code Examples

### BirdiCore skip and window semantics (pure, testable)
```swift
// Source: derived from D-01..D-04 in 01-CONTEXT.md; logic [ASSUMED] until tested
public struct AlarmSpec: Sendable, Hashable {
    public var id: UUID
    public var hour: Int, minute: Int
    public var repeatDays: [Int]          // 1 = Sunday ... 7 = Saturday; empty = one-time
    public var isEnabled: Bool
    public var skippedOccurrence: Date?
    public var sunriseEnabled: Bool
    public var sunriseDurationMinutes: Int
}

public func imUpWindowStart(fireDate: Date, spec: AlarmSpec) -> Date {
    let minutes = spec.sunriseEnabled ? spec.sunriseDurationMinutes : 30   // D-03
    return fireDate.addingTimeInterval(-Double(minutes) * 60)
}
```
`addingTimeInterval` is correct because T minus minutes is an elapsed offset from an absolute instant; test across a DST boundary.

### Wake-Up Check times
```swift
public func wakeUpCheckTimes(originalFire: Date, delayMinutes: Int) -> (notifyAt: Date, alarmAt: Date) {
    let n = originalFire.addingTimeInterval(Double(delayMinutes) * 60)
    return (n, n.addingTimeInterval(30))     // CHK-02: alarm 30 s after the notification
}
```

### Linux test (verified pattern)
```swift
import Testing
import Foundation
@testable import BirdiCore
@Test func springForward() {
    var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "America/New_York")!
    let start = cal.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 12))!
    let r = nextFireDate(after: start, hour: 2, minute: 30, weekday: nil, calendar: cal)!
    let c = cal.dateComponents([.day, .hour, .minute], from: r)
    #expect(c.day == 8 && c.hour == 3 && c.minute == 0)
}
```
[VERIFIED: equivalent test passed under `swift test` in swift:6.2 container]

### Resync diff (pure)
```swift
public struct ScheduledOccurrence: Hashable, Codable, Sendable { public let alarmKitID: UUID; public let alarmID: UUID; public let fireDate: Date }
public struct ResyncPlan: Sendable { public var toCancel: [ScheduledOccurrence]; public var toSchedule: [Occurrence] }
public func resyncPlan(desired: Set<Occurrence>, scheduled: [ScheduledOccurrence]) -> ResyncPlan { /* set difference keyed by (alarmID, fireDate) */ fatalError("planner implements") }
```
Key on `(alarmID, fireDate)`, not on the AlarmKit ID, so time-zone changes produce a cancel plus a schedule.

### ExportOptions.plist
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>TEAM_ID_HERE</string>
  <key>signingStyle</key><string>automatic</string>
</dict></plist>
```
[CITED: docs.devin.ai TestFlight page and forums thread 756929; key names not read from an Apple reference page]

### deploy.yml skeleton
```yaml
name: deploy
on:
  push: { branches: [main] }
  workflow_dispatch:
concurrency: { group: deploy, cancel-in-progress: false }
jobs:
  testflight:
    runs-on: macos-26
    steps:
      - uses: actions/checkout@v4
      - run: sudo xcode-select -s /Applications/Xcode_26.6.app
      - run: brew install xcodegen || true
      - run: xcodegen generate
      - name: Write API key
        run: |
          KEY_PATH="$RUNNER_TEMP/AuthKey_${{ secrets.ASC_KEY_ID }}.p8"
          printf '%s\n' "${{ secrets.ASC_PRIVATE_KEY }}" > "$KEY_PATH"; chmod 600 "$KEY_PATH"
          echo "KEY_PATH=$KEY_PATH" >> "$GITHUB_ENV"
      - name: Archive
        run: xcodebuild -scheme Birdi -configuration Release -destination 'generic/platform=iOS' -archivePath build/Birdi.xcarchive -allowProvisioningUpdates -authenticationKeyPath "$KEY_PATH" -authenticationKeyID "${{ secrets.ASC_KEY_ID }}" -authenticationKeyIssuerID "${{ secrets.ASC_ISSUER_ID }}" CURRENT_PROJECT_VERSION=${{ github.run_number }} archive
      - name: Export and upload
        run: xcodebuild -exportArchive -archivePath build/Birdi.xcarchive -exportOptionsPlist scripts/ExportOptions.plist -exportPath build/export -allowProvisioningUpdates -authenticationKeyPath "$KEY_PATH" -authenticationKeyID "${{ secrets.ASC_KEY_ID }}" -authenticationKeyIssuerID "${{ secrets.ASC_ISSUER_ID }}"
      - if: always()
        run: rm -f "$KEY_PATH"
```
Shape only; the planner should pass secrets via `env:` rather than inline `${{ }}` in shell to avoid script injection and log exposure, and confirm all flags in the first real run (A6).

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|------------------|--------------|--------|
| Local notifications with sounds for alarms (cut off by Silent/Focus) | AlarmKit | iOS 26 (2025) | True alarm behavior, Lock Screen UI via widget extension |
| `AlarmPresentation.Alert(title:stopButton:...)` | `Alert(title:secondaryButton:secondaryButtonBehavior:)`; system supplies stop | iOS 26 SDK | `stopButton` is deprecated [VERIFIED: alert-swift.struct.md] |
| Manifest `.iOS(.v18)` | `.iOS(.v26)` needs tools-version 6.2 | Swift 6.2 | Pitfall 1 |
| `macos-14/15` runners | `macos-26` (arm64), Xcode 26.x; Xcode 27 image GA since 2026-10-15 | 2026 | Pin Xcode explicitly |
| ExportOptions `method: app-store` | `app-store-connect` (legacy value still accepted) | Xcode 15.3+ [ASSUMED] | Use the new value |

**Deprecated/outdated:** the `stopButton:` AlarmKit initializer. Blueprint pseudo-code that uses it must be updated at plan time.

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | `ActivityConfiguration(for: AlarmAttributes<BirdiAlarmMetadata>.self)` is the widget entry shape and `AlarmConfiguration.alarm(...)` labels are as in Pattern 2 | Pattern 2 | CI compile fails; fix is a label change |
| A2 | SwiftData stores Codable structs as composite attributes, so `decodeIfPresent` alone does not protect stored data on schema change | Pitfall 3 | Needs user confirmation of storage choice |
| A3 | Custom tone constraints (full filename with extension, 30 s cap, no loop, late firing when dense, 26.2 regression) | Pitfall 4 | Tone length and window size may need adjusting; FND-07 measures |
| A4 | `BGAppRefreshTask` timing is system-controlled and not guaranteed | Pitfall 6 | None; design does not depend on it |
| A5 | AlarmKit does not expose who or why an alarm was stopped | Pitfall 7 | `dismissedEarly` inference may be easier or harder |
| A6 | Exact `xcodebuild -exportArchive` upload flags and ExportOptions keys work with a Team API key on the Xcode 26.x runner as in the forum and vendor guides | Pattern 9 | Deploy needs iteration; fallbacks listed |
| A7 | `actions/checkout@v4` and `brew install xcodegen` available on `macos-26` | Pattern 7 | Trivial CI edit |
| A8 | The simulator may not behave like a device for `AlarmManager.shared.schedule` | Anti-patterns | Only unit tests that avoid AlarmKit can run in CI |
| A9 | `UNNotificationActionOptions` without `.foreground` runs the delegate in the background | Pitfall 8 | CHK-02 flow may need `.foreground` |
| A10 | Pure-Python big-endian PCM `.caf` is accepted by AlarmKit on device | Pattern 8 | Switch generator output; manifest and code unchanged |
| A11 | No AlarmKit entitlement or capability exists (from a forum answer) | Pattern 2 | If one exists, provisioning needs it; the first signed archive would surface it |
| A12 | `NSSupportsLiveActivities` is needed or harmless for the AlarmKit widget presentation | Pattern 6 | Lock Screen UI may not render until added |
| A13 | `ITSAppUsesNonExemptEncryption: false` is correct for an app with no custom crypto | Pattern 6 | Export compliance prompt per build |
| A14 | `github.run_number` stays monotonic if the deploy workflow file keeps its name | Pattern 9 | Upload rejected for a lower build number |
| A15 | `-allowProvisioningUpdates` with a Team API key registers App IDs and creates profiles for app and widget automatically | Step C, C2 | Register IDs manually in the portal first |
| A16 | Internal TestFlight testing does not need Beta App Review | Step C, C7 | A review wait before device testing |

## Open Questions

1. **Bundle ID prefix and Team ID (one-way).**
   - Known: IDs are registered in FND-05 and cannot be renamed; Birdi, BirdiWidgets, BirdiWatch need IDs; the widget ID must be prefixed by the app ID.
   - Unclear: the user's reverse-DNS domain and Team ID.
   - Recommendation: `checkpoint:decision` before any `project.yml` value is committed; use a placeholder token in plans until answered.
2. **Branch rename and remote creation.**
   - Known: branch is `master`, no remote; CI and secrets need a GitHub remote.
   - Recommendation: one `checkpoint:decision` covering rename to `main`, creating the repo (private or public), and pushing; visibility drives macOS minutes cost and affects whether PR workflows may see secrets (they should not).
3. **macOS CI trigger scope.**
   - Known: FND-03 says every push and PR; CONTEXT suggests narrowing if private.
   - Recommendation: default to FND-03 literally until the user agrees; Linux job on every push, macOS on push and PR, with `concurrency` cancel-in-progress for non-deploy workflows.
4. **Codable-config storage (Pitfall 3 option a vs b).** Plan-time decision; recommend JSON `Data` backing.
5. **Does AlarmKit work in the iOS 26 simulator?** Unknown. Put the scheduler behind a protocol (`AlarmEngine`) with a fake so CI never depends on the answer.
6. **How many one-shots can be scheduled?** Spike output. Until then, cap by a configurable total (suggest an initial ceiling of 64 across all alarms, ASSUMED) and prefer nearest first.
7. **Pre-alarm loop default** while loops are not bundled: store `"gentle_birds"` (blueprint default) but show the picker disabled with "Available soon" copy that has no em dash; planner confirms.
8. **App name availability in App Store Connect.** The user must create the record with a name nobody else holds; have a fallback display name. The bundle ID is unaffected by the display name.
9. **API key role.** Start with App Manager; escalate to Admin only if certificate creation fails.

## Environment Availability

| Dependency | Required By | Available | Version | Fallback |
|------------|------------|-----------|---------|----------|
| swift (local) | BirdiCore tests | no | not installed | podman `swift:6.2` container (works) |
| podman | Local Linux Swift | yes | 6.2.1 | none needed |
| `docker.io/library/swift:6.2` image | Local Swift | yes (pulled, 3.83 GB) | Swift 6.2.4 | pull again |
| docker | n/a | no | not installed | podman |
| xcodegen (local) | `project.yml` validation | no | not installed | Cannot generate on Linux; validated only in macOS CI |
| Xcode / macOS | App targets | no | none | GitHub Actions `macos-26` only |
| python3 | scripts | yes | 3.15.2 | none needed |
| ffmpeg / ffprobe | CAF inspection | yes | 9.0.2 | pure-Python writer |
| gh CLI | Remote, secrets | yes | 2.104.0 | none needed |
| node | GSD tooling | yes | v22.23.4 | none needed |
| Git remote | CI, secrets | no | none yet | User creates repo (Open Question 2) |
| Apple Developer Program enrollment | FND-05, FND-06, FND-07 | yes, ACTIVE | confirmed by the user 2026-12-17 [CITED: coordinator message relaying the user] | none needed |
| App Store Connect app record, Team API key | FND-05, FND-06 | no, not yet created | none | Human steps C3 to C5 |
| Physical iPhone on iOS 26 | FND-07, success criteria 4 and 5 | unknown | unknown | Confirm with the user; the spike cannot run without it |

**Missing dependencies with no fallback:** GitHub remote (blocks any CI), an iOS 26 iPhone for the spike (confirm), the app record and API key (human steps).
**Missing dependencies with fallback:** swift (podman); xcodegen and Xcode (CI only).

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | Swift Testing (`import Testing`) on Swift 6.2.4 for BirdiCore (verified on Linux); Swift Testing or XCTest in app test targets; Python `unittest` for scripts |
| Config file | `Packages/BirdiCore/Package.swift` (create; tools-version 6.2) |
| Quick run command | `podman run --rm -v "$PWD/Packages/BirdiCore":/w:Z docker.io/library/swift:6.2 bash -c 'cp -r /w /tmp/p && cd /tmp/p && swift test'` |
| Full suite command | Linux job above plus macOS `xcodegen generate && xcodebuild test -scheme Birdi -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO` plus `python3 -m unittest discover scripts` |

### Phase Requirements to Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| FND-01 | project generates, targets present | CI smoke | `xcodegen generate && xcodebuild -list` | Wave 0 |
| FND-02 | BirdiCore builds and tests on Linux | unit | quick run command | Wave 0 |
| FND-03 | CI workflow passes | CI | GitHub Actions run | Wave 0 |
| FND-04 | manifest rules (NC/ND, missing, unlisted) | unit (Python) | `python3 -m unittest discover scripts` | Wave 0 |
| FND-05 | App IDs and app record exist; secrets set | manual checkpoint plus `gh secret list` | `gh secret list` shows the three secrets | n/a |
| FND-06 | archive and upload succeed, build appears in TestFlight with build number = run number | CI deploy run, then manual check in App Store Connect | `gh run view` green; build visible | n/a |
| FND-07 | spike results recorded | manual device | SPIKE.md written | n/a |
| DATA-01/02 | model defaults, no unique | unit (macOS CI) | xcodebuild test `BirdiSharedTests` | Wave 0 |
| DATA-03 | missing-field JSON decodes | unit | BirdiSharedTests (or BirdiCore DTO) | Wave 0 |
| DATA-04 | V1 container opens, plan compiles | unit (macOS CI) | xcodebuild test | Wave 0 |
| DATA-05 | NoOp services conform | compile | CI build | Wave 0 |
| DATA-06 | metadata Codable round trip | unit | xcodebuild test | Wave 0 |
| SCHED-01 | spring-forward 3:00, fall-back once | unit (Linux) | quick run command | Wave 0 |
| SCHED-02 | 14-day window of `.fixed` dates, count per day mask | unit (Linux) | quick run command | Wave 0 |
| SCHED-03 | diff add/cancel/no-op; TZ change re-keys | unit (Linux) | quick run command | Wave 0 |
| SCHED-04 | refresh identifier in Info.plist | CI check | `plutil -extract BGTaskSchedulerPermittedIdentifiers` | Wave 0 |
| SCHED-05 | one-time disables after fire (pure rule) | unit (Linux) | quick run command | Wave 0 |
| SCHED-06 | map Codable round trip | unit | Linux or macOS | Wave 0 |
| SCHED-07 | usage string present; denied state maps to banner | CI check + manual | `plutil` check | Wave 0 |
| ACT-01/02 | skip, undo, window, one-time skip disables | unit (Linux) | quick run command | Wave 0 |
| ACT-03 | dismissal dedupe | unit (Linux, pure reconcile function) | quick run command | Wave 0 |
| CHK-01/02 | delay options, times T+d and T+d+30s | unit (Linux) | quick run command | Wave 0 |
| HOME-01..03, EDIT-01/02, SET-01 | UI | build + manual simulator | CI build; manual walkthrough | n/a |
| WGT-01 | widget compiles and embeds | CI build | xcodebuild build for simulator | Wave 0 |
| Success criteria 4, 5 | rings while locked with Lock Screen alert; TZ change | manual device on TestFlight build | checkpoint:human-verify | n/a |

Required Linux test cases for SCHED/ACT: US spring-forward and fall-back (America/New_York), a southern-hemisphere zone, a half-hour-offset zone (Asia/Kolkata), Lord Howe (30-minute DST) as a stretch, a time zone change moving the same wall-clock time, repeat-day masks including Sunday = 1 and Saturday = 7, one-time alarm whose time already passed today, alarm exactly at `now`, window boundary at exactly 14 days, skip then edit clears skip (D-02), skip then undo (D-01), sunrise-off window of 30 minutes (D-03), and card actions choosing the single soonest occurrence across alarms (D-04).

### Sampling Rate
- **Per task commit:** BirdiCore quick run command (and Python tests when scripts change)
- **Per wave merge:** full suite including macOS CI
- **Phase gate:** CI green on Linux and macOS, a TestFlight build installed, and the device checks done, before `/gsd-verify-work`

### Wave 0 Gaps
- [ ] `Packages/BirdiCore/Package.swift` and test target (tools-version 6.2)
- [ ] `scripts/test_check_sounds.py` and fixtures for NC, ND, missing, unlisted, unknown license
- [ ] `project.yml` and test targets `BirdiTests`, `BirdiSharedTests`
- [ ] `.github/workflows/ci-linux.yml`, `ci-macos.yml`, `deploy.yml`
- [ ] Linux-only import guard (Pitfall 2)

## Security Domain

`security_enforcement` is not set (no `.planning/config.json`), so this section is included.

### Applicable ASVS Categories

| ASVS Category | Applies | Standard Control |
|---------------|---------|-----------------|
| V2 Authentication | no (no user accounts) | App Store Connect API key is a CI credential only |
| V3 Session Management | no | none |
| V4 Access Control | partial | AlarmKit and notification permissions requested just-in-time; deny states handled |
| V5 Input Validation | yes | Clamp hour 0...23, minute 0...59, repeat days 1...7, delay in {3,5,10,15}, sunrise duration in {10,15,20,30}; reject unknown manifest licenses (fail closed) |
| V6 Cryptography | no | none; no custom crypto (supports `ITSAppUsesNonExemptEncryption: false`) |
| V14 Config | yes | No secrets in repo; `.p8` only in GitHub secrets |

### Known Threat Patterns

| Pattern | STRIDE | Standard Mitigation |
|---------|--------|---------------------|
| App Store Connect API key leak in CI logs | Information disclosure | GitHub secrets, write `.p8` to `$RUNNER_TEMP`, `chmod 600`, never `echo`, delete in an `always()` step |
| Workflow from a fork or PR reading secrets | Elevation | Deploy workflow only on `main` and manual dispatch; PR workflow uses no secrets; no `pull_request_target` |
| Script injection via `${{ }}` in shell | Tampering | Pass secrets and event data through `env:` and reference as shell variables |
| Over-privileged API key | Elevation | Start with App Manager; use Admin only if required; revoke the key if exposed |
| Third-party Actions supply chain | Tampering | Prefer first-party actions and plain `xcodebuild`; pin any third-party action by commit SHA |
| License-violating sound slipped in | Tampering/Legal | Manifest checker fails closed on unknown licenses |
| Telemetry creep | Information disclosure | DEC-13 zero telemetry: no analytics SDKs; BirdiCore has no network imports |
| Untrusted files (future `.birdi` import) | Tampering | Out of scope for Phase 1 |

## Sources

### Primary (HIGH confidence)
- Executed locally this session: Swift 6.2.4 DST test, Swift Testing run, manifest compile error, pure-Python CAF writer decoded by ffprobe
- developer.apple.com/documentation/alarmkit/alarm/schedule-swift.enum.md (fixed vs relative)
- developer.apple.com/documentation/alarmkit/alarmattributes.md
- developer.apple.com/documentation/alarmkit/alarmpresentation/alert-swift.struct.md (stopButton deprecated)
- developer.apple.com/documentation/activitykit/alertconfiguration/alertsound.md
- developer.apple.com/documentation/swiftdata/versionedschema.md
- developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices.md
- developer.apple.com/documentation/usernotifications/unnotificationaction.md
- developer.apple.com/documentation/backgroundtasks/bgapprefreshtaskrequest.md (API only)
- github.com/actions/runner-images (macos-26 labels) and macos-26-arm64 README (Xcode and simulator list)
- github.com/yonaskolb/XcodeGen Docs/ProjectSpec.md
- docs/BIRDI_BLUEPRINT.md, .planning/REQUIREMENTS.md, 01-CONTEXT.md, ROADMAP.md (read this session)

### Secondary (MEDIUM confidence)
- developer.apple.com alarmkit pages: alarmkit, alarmmanager, alarmconfiguration, alarmmetadata, alarm, alarm.state, alarmerror, scheduling-an-alarm-with-alarmkit
- Apple Developer Forums thread 797158 (DTS AlarmKit FAQ)
- Apple Developer Forums thread 756929 (Apple engineer: altool does not support individual keys; xcodebuild exportArchive with API key flags)
- Apple Developer Forums thread 797950 (no AlarmKit entitlement; Apple-affiliated answer)
- developer.apple.com/documentation/appstoreconnectapi/apps.md and App Store Connect Help "Add a new app" (create app records on the website; app record must exist before upload), seen via search results
- docs.devin.ai/onboard-devin/environment/testflight.md (CI archive and export commands, ExportOptions, key location, App Manager vs Admin)
- github.blog changelog: macOS 26 GA, Xcode 27 runner image GA (via search results)

### Tertiary (LOW confidence)
- Apple Developer Forums community threads 836432, 795417, 797172 (HTTP 429, snippet only), 825427, 809398 (custom sound and firing behavior)
- Search-result summaries about TestFlight upload actions and ExportOptions

## Metadata

**Confidence breakdown:**
- Standard stack: HIGH for Swift/Linux/Swift Testing (executed); MEDIUM for XcodeGen and runner details (docs fetched)
- Architecture: MEDIUM-HIGH; pure-core split is proven on Linux, AlarmKit layer unverified without a device
- Step C signing and upload: MEDIUM; flags come from an Apple forum answer and a vendor guide, and need one real run
- Pitfalls: MEDIUM; sound and background behaviors are community-reported and listed as assumptions

**Research date:** 2026-12-17
**Valid until:** 2027-01-16 for tooling and runner images (Xcode image changes monthly); re-check AlarmKit behavior notes after the FND-07 spike

### Spike Checklist for FND-07 (record results in a SPIKE.md in this phase directory)
1. Which audio formats and codecs ring (PCM big-endian CAF, little-endian CAF, AAC CAF, m4a)
2. Maximum duration before cut-off, and whether the tone loops until stopped
3. Where the file must live (main bundle vs `Library/Sounds`) and the exact `named(_:)` string form
4. Foreground behavior: banner appears, `alarmUpdates` emits `alerting`
5. Count of simultaneous scheduled `.fixed` alarms before `maximumLimitReached`
6. Timing accuracy when many alarms are scheduled minutes apart while locked
7. Behavior after force quit, reboot, and time zone change
8. Whether the widget-rendered Lock Screen alert shows `BirdiAlarmMetadata` fields without an App Group, and whether `NSSupportsLiveActivities` was needed
