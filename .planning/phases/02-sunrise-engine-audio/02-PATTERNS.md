# Phase 2: Sunrise Engine & Audio - Pattern Map

**Mapped:** 2026-12-20
**Files analyzed:** 40 (new or modified)
**Analogs found:** 36 / 40 (all analog paths verified git-tracked)

## File Classification

| New/Modified File | Role | Data Flow | Closest Analog | Match Quality |
|---|---|---|---|---|
| `Packages/BirdiCore/Sources/BirdiCore/SunriseCurve.swift` | utility (pure) | transform | `AlarmActions.swift` (`imUpWindowStart`, lines 73-91) | role-match |
| `.../WakeWindow.swift` | utility (pure) | transform | `AlarmActions.swift` `imUpWindowStart` / `isImUpAvailable` | exact (builds on it) |
| `.../AudioLevel.swift` | utility (pure) | transform | `AlarmActions.swift` | role-match |
| `.../BatteryGuard.swift` | utility (pure) | transform | `AlarmActions.swift` | role-match |
| `.../ClockDrift.swift` | utility (pure) | transform | `AlarmActions.swift` | role-match |
| `.../RingTracker.swift` | utility (pure reducer) | event-driven | `Reconcile.swift` (`LiveAlarm`, `LiveAlarmState`) | role-match |
| `Packages/BirdiCore/Tests/BirdiCoreTests/{SunriseCurve,KelvinRGB,WakeWindow,AudioLevel,BatteryGuard,ClockDrift,RingTracker}Tests.swift` | test | transform | `WakeUpPromptTests.swift`, `NextAlarmTests.swift` | exact |
| `Packages/BirdiShared/.../LightControlService.swift` (add `apply`) | service protocol (modify) | request-response | itself (lines 7-30) | exact |
| `Packages/BirdiShared/Tests/.../ServiceStubTests.swift` (modify) | test | request-response | itself | exact |
| `Birdi/Services/ScreenControlling.swift` | service (protocol+impl+fake) | CRUD (device state) | `AlarmEngine.swift` protocol+Fake pattern | role-match |
| `Birdi/Services/BatteryMonitor.swift` | service (protocol+impl+fake) | event-driven | `AlarmEngine.swift` | role-match |
| `Birdi/Services/AudioEngine.swift` | service (protocol+impl+fake) | streaming | `AlarmEngine.swift` | role-match |
| `Birdi/Services/SunriseEngine.swift` | service | event-driven (tick) | `WakeUpPromptCoordinator.swift` (Sleeper timers) | role-match |
| `Birdi/Services/BedsideSession.swift` | service | event-driven | `WakeUpPromptCoordinator.swift` | role-match |
| `Birdi/Services/BedsideCoordinator.swift` | provider/coordinator | event-driven | `WakeUpPromptCoordinator.swift` | exact |
| `Birdi/Services/AlarmEngine.swift` (add `stop(id:)`, `FakeAlarmEngine.stop`) | service (modify) | request-response | itself (`cancel`, lines 35, 91-95) | exact |
| `Birdi/Services/AlarmKitEngine.swift` (add `stop`) | service (modify) | request-response | itself (`cancel`, lines 56-58) | exact |
| `Birdi/Services/AlarmScheduler.swift` (`liveObserver` to list) | service (modify) | pub-sub | itself (lines 74, 166-195) | exact |
| `Birdi/Services/AlarmEventRecorder.swift` (`install`) | service (modify) | pub-sub | itself (line 51) | exact |
| `Birdi/Services/WakeUpPromptCoordinator.swift` (`setCoverBlocked`) | service (modify) | state | itself (`setHomeSheetOpen`, line 169; `isPresentable`, line 80) | exact |
| `Birdi/App/AppServices.swift` (inject coordinator, launch brightness recovery) | config/composition | wiring | itself (`wakeUpPrompts` property) | exact |
| `Birdi/App/BirdiApp.swift` (add cover, scenePhase) | config | wiring | itself (line 19 `.wakeUpPromptCover`) | exact |
| `Birdi/Views/Bedside/BedsideView.swift` | component | event-driven | `Views/Home/WakeUpPromptView.swift` (cover) + `NextAlarmCard.swift` (TimelineView) | role-match |
| `Birdi/Views/Bedside/ActiveAlarmView.swift` | component | request-response | `Views/Home/WakeUpPromptView.swift` | exact |
| `Birdi/Views/Bedside/SlideToWake.swift` | component | event-driven | none (DragGesture) | no analog |
| `Birdi/Views/Home/NextAlarmCard.swift` (Bedside button) | component (modify) | request-response | itself (lines 48-57) | exact |
| `Birdi/Views/Editor/SunriseAudioSections.swift` (`BedsideModeCopy`) | component (modify) | static copy | itself (lines 6-11) | exact |
| `Birdi/Views/Settings/BedsideSettingsSection.swift` | component | static copy | `SettingsView.swift` Sections (lines 23-42) | exact |
| `Birdi/Views/Settings/AcknowledgementsView.swift` | component | CRUD (read) | `SettingsView.swift` + `SoundCatalog.swift` | role-match |
| `Birdi/Views/Settings/SettingsView.swift` (add section, About link) | component (modify) | wiring | itself | exact |
| `BirdiTests/{BedsideSessionTests,BedsideCoordinatorTests,AudioEngineTests,SunriseEngineTests,AcknowledgementsTests}.swift` | test | event-driven | `WakeUpPromptCoordinatorTests.swift` | exact |
| `BirdiTests/AppBundleTests.swift` (loop ids test) | test (modify) | file-I/O | itself | exact |
| `Birdi/Resources/Sounds/sounds.json` + `.m4a` loops, replaced `.caf` | config/data | file-I/O | existing `sounds.json` entries (lines 1-30) | exact |
| `scripts/make_loops.py` or `make_loop.sh` | utility | batch | `scripts/generate_tones.py` | role-match |
| `scripts/check_sounds.py` (+ kind/extension rules) | utility | batch | itself (lines 20-26) | exact |
| `scripts/test_check_sounds.py` (modify) | test | batch | itself | exact |
| `scripts/check_guards.sh` (`UIScreen.main` guard) | config | batch | itself (`swift_grep`, `report`) | exact |

## Pattern Assignments

### BirdiCore pure files (SunriseCurve, WakeWindow, AudioLevel, BatteryGuard, ClockDrift)

**Analog:** `Packages/BirdiCore/Sources/BirdiCore/AlarmActions.swift` lines 73-91. BirdiCore imports only Foundation (guard 1). Public free functions or `public enum` namespaces, doc comments citing requirement IDs, elapsed-time offsets via `addingTimeInterval`, never calendar math.

```swift
// WakeWindow must reuse this, not recompute it (D5: sunrise off => 30 min window)
private let fixedImUpWindowMinutes = 30
public func imUpWindowStart(fireDate: Date, spec: AlarmSpec) -> Date {
    let minutes = spec.sunriseEnabled ? spec.sunriseDurationMinutes : fixedImUpWindowMinutes
    return fireDate.addingTimeInterval(-Double(minutes) * 60)
}
public func isImUpAvailable(now: Date, fireDate: Date, spec: AlarmSpec) -> Bool {
    now >= imUpWindowStart(fireDate: fireDate, spec: spec) && now < fireDate
}
```
Use the RESEARCH Patterns 1, 2, 5, 6, 7 code bodies (`SunriseCurve`, `kelvinRGB`, `BatteryGuard`) directly. No `Date()` calls: take `now` as a parameter.

### `RingTracker.swift` (BirdiCore, event-driven reducer)
**Analog:** `Reconcile.swift` lines 4-8 (`LiveAlarmState`: `scheduled | alerting | other`; `LiveAlarm { id, state }`). Pure struct with `mutating func ingest(_ live: [LiveAlarm], now: Date) -> [Event]`; emits `.began` / `.ended` per RESEARCH Pattern 9 (including absent-after-T0 yields `.ended`).

### BirdiCore tests
**Analog:** `Packages/BirdiCore/Tests/BirdiCoreTests/WakeUpPromptTests.swift` lines 1-30.
```swift
import Foundation
import Testing
@testable import BirdiCore
// Fixed zones and en_US throughout. Nothing here reads Date() or TimeZone.current.
@Suite("Wake-Up Check prompt (CHK-02)")
struct WakeUpPromptTests {
    private let ny = makeCalendar("America/New_York")
    private func at(_ h: Int, _ m: Int, _ s: Int = 0, day: Int = 22) -> Date { makeDate(ny, 2026, 12, day, h, m, s) }
```
Use `@Suite`, `@Test`, `#expect`; reuse the `makeCalendar` / `makeDate` helpers. Run: `bash scripts/swift-test-core.sh --filter <Suite>`.

### `LightControlService.swift` (modify, BirdiShared)
**Analog:** itself. Protocol is `Sendable`, no framework imports. Add the method with a protocol-extension default, plus an explicit one in the struct.
```swift
public protocol LightControlService: Sendable {
    func isAvailable() async -> Bool
    func beginSunrise(duration: TimeInterval, accessoryIDs: [UUID]) async throws
    func cancelSunrise() async
    // add: func apply(brightness: Double, kelvin: Double, accessoryIDs: [UUID]) async throws
}
public struct NoOpLightControlService: LightControlService {
    public init() {}
    public func isAvailable() async -> Bool { false }
    public func beginSunrise(duration: TimeInterval, accessoryIDs: [UUID]) async throws {}
    public func cancelSunrise() async {}
}
```
Test: extend `ServiceStubTests.noOpLight` (`try await light.apply(...)` never throws) and the `probe(light:weather:)` compile-time seam.

### iOS seams: `ScreenControlling`, `BatteryMonitor`, `AudioEngine` (protocol + real + Fake in one file)
**Analog:** `Birdi/Services/AlarmEngine.swift` lines 30-41 (protocol `@MainActor ... : AnyObject`) and 55-76 (`FakeAlarmEngine` in same file with test-control section and `private(set)` call recorders).
```swift
@MainActor
protocol AlarmEngine: AnyObject { ... }

@MainActor
final class FakeAlarmEngine: AlarmEngine {
    private(set) var cancelledIDs: [UUID] = []
    func cancel(id: UUID) async { cancelledIDs.append(id); scheduled[id] = nil; states[id] = nil }
    // MARK: Test controls
    func setState(_ state: LiveAlarmState, for id: UUID) { states[id] = state }
```
Copy: fake lives beside the protocol, records calls, `// MARK: Test controls`. Real impls use RESEARCH Patterns 4 and 8 (window-scene screen, never `UIScreen.main`).

### `BedsideCoordinator.swift` / `BedsideSession.swift` / `SunriseEngine.swift`
**Analog:** `Birdi/Services/WakeUpPromptCoordinator.swift`.
- Header (lines 1-6, 31-37): `import BirdiCore/BirdiShared/Foundation/Observation/SwiftData/SwiftUI`; `@MainActor @Observable final class`; injectable `typealias Sleeper = @Sendable (TimeInterval) async -> Void`.
- Weak services, ObservationIgnored deps (lines 50-62):
```swift
@ObservationIgnored private weak var services: AppServices?
@ObservationIgnored private let sleep: Sleeper
init(services: AppServices, locale: Locale = .autoupdatingCurrent,
     sleep: @escaping Sleeper = WakeUpPromptCoordinator.systemSleep) { ... }
nonisolated static let systemSleep: Sleeper = { seconds in try? await Task.sleep(for: .seconds(seconds)) }
```
- Time source: `services.scheduler.now()` / `services.scheduler.calendar()` (line ~90). Every tick recomputes from `now()`; never accumulate.
- Single funnel: one `evaluate()`-style function sets state; `BedsideSession.exit(reason:)` is the only restore point.
- Never `await resyncAll` inside a scheduler hook (doc comment lines 25-28).

### `WakeUpPromptCoordinator.swift` (modify, Pitfall 6)
**Analog:** itself, lines 80 and 169-172. Add a sibling flag; do not reuse `setHomeSheetOpen` (AlarmsHomeView's `onChange` overwrites it).
```swift
var isPresentable: Bool { current != nil && !homeSheetIsOpen }   // add && !coverBlocked
func setHomeSheetOpen(_ open: Bool) { guard homeSheetIsOpen != open else { return }; homeSheetIsOpen = open }
```

### `AlarmEngine` / `AlarmKitEngine` `stop(id:)`
**Analogs:** protocol line 35 `func cancel(id: UUID) async`; `AlarmKitEngine.swift` lines 56-58:
```swift
func cancel(id: UUID) async { try? AlarmManager.shared.cancel(id: id) }
```
Add `func stop(id: UUID) async { try? AlarmManager.shared.stop(id: id) }`; Fake: mirror `cancel` (record `stoppedIDs`, remove, push a live snapshot to `liveContinuations`).

### `AlarmScheduler.swift` `liveObserver` fan-out
**Analog:** itself, line 74 and 186-189.
```swift
@ObservationIgnored var liveObserver: (([LiveAlarm]) -> Void)?
...
for await live in liveStream {
    self?.liveObserver?(live)      // change to iterate an array of observers; keep ONE alarmUpdates subscription
```
Recorder install (`AlarmEventRecorder.swift` line 51): `scheduler.liveObserver = { [self] live in self.noteLive(live) }` becomes an append call (e.g. `addLiveObserver`). Update `AlarmEventRecorderTests` / `AlarmSchedulerTests` for the API.

### `BirdiApp.swift` cover + scenePhase
**Analog:** `BirdiApp.swift` line 19 and `WakeUpPromptView.swift` lines 69-114 (`WakeUpPromptCover` ViewModifier, `isShowing` set after first render via `.onChange(of:initial:)`, `lastPrompt` kept during dismiss animation, extension `func wakeUpPromptCover(_:)`).
```swift
.wakeUpPromptCover(services.wakeUpPrompts)   // add .bedsideCover(services.bedside) alongside
```
Use `fullScreenCover(item:)` on one route enum (`.bedside` / `.activeAlarm`). Route scene `.inactive/.background` to the coordinator in the existing `.onChange(of: scenePhase)` (lines 33-35).

### `AppServices.swift`
**Analog:** itself, lines 33-42: late-set `@ObservationIgnored private(set) var wakeUpPrompts: WakeUpPromptCoordinator!` assigned once inside `make(...)`. Add `bedside` the same way, plus launch recovery of `birdi.bedside.savedBrightness`. Update `AppServicesTests`.

### `ActiveAlarmView.swift` / `BedsideView.swift`
**Analog:** `Birdi/Views/Home/WakeUpPromptView.swift` (full-screen, ScrollView-safe for iPad, tested text via a model type). Timeline pattern from `NextAlarmCard.swift` lines 16-22: `TimelineView(.periodic(from: .now, by: 30)) { _ in ... }` (use 1 s for Bedside). Leave a slot above Slide to Wake for Phase 3 challenges (D-11).

### `NextAlarmCard.swift` Bedside button
**Analog:** itself lines 48-57 (button pattern: `Task { ... await services.library... }`, `.buttonStyle`, `.controlSize(.large)`); entry data comes from `NextAlarmCardModel.upcomingAlarmID` / `upcomingFireDate`. Card stays rule-free: model decides visibility (see its doc, lines 5-9), so add a model property and test in `NextAlarmCardModelTests`.

### `SettingsView.swift` + Bedside section + Acknowledgements
**Analog:** `SettingsView.swift` lines 22-43: `Form { Section { ... } header: { Text(..) } footer: { Text(..) } }` with `NavigationLink("...") { Screen() }`; screens that need services get them via `@Environment(AppServices.self)`. `AcknowledgementsView` reads `services.catalog` (`SoundCatalog`, `.sounds`, `kind`, `title`, `author`, `sourceURL`, `license`); filter out `.spike`; `Link` only for `https://`. Copy has no em dash (guard 3).

### `SunriseAudioSections.swift` `BedsideModeCopy`
**Analog:** itself lines 6-11. Replace only the string bodies, keep "Your alarm tone rings either way."

### Sound data and scripts
- `sounds.json` entry shape (lines 4-12): `id, file, kind, title, author, sourceURL, license`; loop entries use `kind: "loop"`, `.m4a`, license one of `CC0-1.0 | CC-BY-4.0 | CC-BY-3.0`.
- `scripts/check_sounds.py` lines 22-26: `ALLOWED_LICENSES`, `ALLOWED_KINDS`, `LISTED_EXTENSIONS = (".caf", ".m4a")`; add per-kind extension rule and the final-library id rule; write unittest cases first in `scripts/test_check_sounds.py`. Reuse `is_bare_file_name` (line ~37).
- `scripts/generate_tones.py` `caf_bytes()`: reuse for any replaced tone CAF (proven on device).
- `scripts/check_guards.sh`: add guard using `swift_grep '<regex>' Birdi` + `report "name" "$matches"` for `UIScreen.main`.

## Shared Patterns

### Testability via protocol + Fake + injected clock
**Source:** `AlarmEngine.swift` / `FakeAlarmEngine`, `WakeUpPromptCoordinator.Sleeper`, `WakeUpPromptCoordinatorTests.swift` (`Rig` struct with `services`, `engine`, `clock: TestClock`, `gate: SleepGate`).
**Apply to:** all Bedside/Audio/Screen/Battery code and its XCTest suites (`@MainActor final class ...Tests: XCTestCase`, `@testable import Birdi`).

### Time is a function of `scheduler.now()`
**Source:** `WakeUpPromptCoordinator.evaluate` (`services.scheduler.now()`).
**Apply to:** SunriseEngine tick, AudioEngine level, battery check, clock drift.

### AlarmKit stays the source of truth
**Source:** `AlarmKitEngine.swift`; only Slide to Wake and I'm Up may call `stop`/`cancel`. After `stop`, let the resync/reconcile path write the `WakeRecord`.

### Guards (CI)
**Source:** `scripts/check_guards.sh`: BirdiCore imports Foundation only; no em dash in Swift; no networking; no `UIScreen.main` (new).

## No Analog Found

| File | Role | Data Flow | Reason |
|---|---|---|---|
| `Birdi/Views/Bedside/SlideToWake.swift` | component | event-driven | No drag-slider control exists; use RESEARCH Pattern 10 gesture notes |
| AVAudioSession/AVAudioPlayer impl inside `AudioEngine.swift` | service | streaming | No audio code exists; use RESEARCH Pattern 8 |
| UIKit brightness/idle-timer impl inside `ScreenControlling.swift` | service | CRUD | No UIKit device-state code beyond `DeviceSettings`; use RESEARCH Pattern 4 |
| Loop crossfade/encode script | utility | batch | `generate_tones.py` is synth-only; use RESEARCH ffmpeg pipeline |

## Metadata

**Analog search scope:** `Birdi/`, `Packages/BirdiCore`, `Packages/BirdiShared`, `BirdiTests/`, `scripts/`
**Files scanned:** about 20 read, full `git ls-files` listed; all paths named above are tracked
**Pattern extraction date:** 2026-12-20
