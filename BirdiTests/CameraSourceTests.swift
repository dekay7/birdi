import SwiftUI
import XCTest

@testable import Birdi

/// Holds async work back until a test lets it go.
@MainActor
private final class Gate {
    private(set) var waiting = 0
    private var isOpen = false
    private var held: [CheckedContinuation<Void, Never>] = []

    func pass() async {
        guard !isOpen else { return }
        waiting += 1
        await withCheckedContinuation { held.append($0) }
    }

    func open() {
        isOpen = true
        held.forEach { $0.resume() }
        held = []
    }
}

/// Camera hardware driven by hand.
@MainActor
private final class Hardware: CameraHardware {
    var onFailure: (@MainActor () -> Void)?
    var hasLight = true
    var starts = true
    var startGate: Gate?
    var photoGate: Gate?
    var photo = Data([1, 2, 3])
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private(set) var light = false

    func start() async -> Bool {
        startCount += 1
        await startGate?.pass()
        return starts
    }

    func capture() async throws -> Data {
        await photoGate?.pass()
        return photo
    }

    func setLight(_ on: Bool) { light = on }
    func stop() { stopCount += 1 }
    func makePreview() -> AnyView { AnyView(EmptyView()) }
}

/// The live camera of Photo Hunt behind its seam (HS-06).
@MainActor
final class CameraSourceTests: XCTestCase {
    private func until(_ condition: () -> Bool) async {
        for _ in 0..<1000 where !condition() {
            await Task.yield()
        }
    }

    /// A sleeper that never ends on its own, so the start decides.
    private func camera(_ hardware: Hardware) -> CaptureCamera {
        CaptureCamera(hardware: hardware, sleep: { _ in try? await Task.sleep(for: .seconds(3600)) })
    }

    /// The simulator has no camera.
    func testTheRealCameraFailsInTheSimulatorAndCanBeTriedAgain() async {
        let camera = CaptureCamera()
        await camera.start()
        XCTAssertEqual(camera.state, .failed)
        await camera.start()
        XCTAssertEqual(camera.state, .failed)
        camera.stop()
        XCTAssertEqual(camera.state, .idle)
    }

    func testAStartRunsTheCameraAndAFailedOneIsTriedAgain() async {
        let hardware = Hardware()
        hardware.starts = false
        let camera = camera(hardware)
        await camera.start()
        XCTAssertEqual(camera.state, .failed)
        hardware.starts = true
        await camera.start()
        XCTAssertEqual(camera.state, .running)
        await camera.start()
        XCTAssertEqual(hardware.startCount, 2)
    }

    func testAStartThatNeverAnswersFailsAfterFiveSeconds() async {
        let hardware = Hardware()
        let startGate = Gate()
        hardware.startGate = startGate
        let timer = Gate()
        var waited: [Duration] = []
        let camera = CaptureCamera(
            hardware: hardware,
            sleep: { duration in
                waited.append(duration)
                await timer.pass()
            })
        let start = Task { await camera.start() }
        await until { startGate.waiting > 0 && timer.waiting > 0 }
        XCTAssertEqual(camera.state, .starting)
        timer.open()
        await start.value
        XCTAssertEqual(camera.state, .failed)
        XCTAssertEqual(waited, [.seconds(5)])

        // The late answer does not revive it, and the camera is switched off again.
        let stops = hardware.stopCount
        startGate.open()
        await until { hardware.stopCount > stops }
        XCTAssertEqual(camera.state, .failed)
        XCTAssertGreaterThan(hardware.stopCount, stops)
    }

    func testStopTurnsTheLightOff() async {
        let hardware = Hardware()
        let camera = camera(hardware)
        await camera.start()
        camera.setLight(true)
        XCTAssertTrue(camera.isLightOn)
        XCTAssertTrue(hardware.light)
        camera.stop()
        XCTAssertFalse(camera.isLightOn)
        XCTAssertFalse(hardware.light)
        XCTAssertEqual(camera.state, .idle)
    }

    func testTakingAPhotoWhileNotRunningThrows() async {
        let camera = camera(Hardware())
        do {
            _ = try await camera.takePhoto()
            XCTFail("a photo was taken by a camera that does not run")
        } catch {
            XCTAssertEqual(error as? CameraError, .notRunning)
        }
    }

    func testAPhotoThatArrivesAfterStopIsDropped() async throws {
        let hardware = Hardware()
        let gate = Gate()
        hardware.photoGate = gate
        let camera = camera(hardware)
        await camera.start()
        let photo = Task { try await camera.takePhoto() }
        await until { gate.waiting > 0 }
        camera.stop()
        gate.open()
        do {
            _ = try await photo.value
            XCTFail("the photo was delivered after stop")
        } catch {
            XCTAssertEqual(error as? CameraError, .stopped)
        }
    }

    func testAnInterruptionMakesTheCameraFail() async {
        let hardware = Hardware()
        let camera = camera(hardware)
        await camera.start()
        camera.setLight(true)
        hardware.onFailure?()
        XCTAssertEqual(camera.state, .failed)
        XCTAssertFalse(camera.isLightOn)
    }

    func testTheFakeGivesTheDataItWasGiven() async throws {
        let camera = FakeCamera()
        camera.photo = Data([9])
        await camera.start()
        let data = try await camera.takePhoto()
        XCTAssertEqual(data, Data([9]))
        camera.setLight(true)
        camera.stop()
        XCTAssertFalse(camera.isLightOn)
        XCTAssertEqual(camera.state, .idle)
    }
}
