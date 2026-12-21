import XCTest
@testable import RE2PLAY

final class PerformanceDiagnosticsTests: XCTestCase {
    func testDisabledDoesNotKeepMetricsAndEachSessionStartsEmpty() {
        var probe = RE2PerformanceDiagnostics()
        probe.observe(uptime: 1, playerFrame: 4, epoch: 1)
        probe.recordOutput(.init(sampleRate: 48000, channels: 2, queuedBuffers: 1, scheduledFrames: 120))
        probe.recordPreparation(0.5, generation: probe.generation)
        XCTAssertNil(probe.snapshot)
        probe.setEnabled(true)
        let generation = probe.generation
        probe.recordPreparation(0.4, generation: generation)
        probe.recordPreparation(0.3, generation: generation)
        XCTAssertEqual(probe.snapshot?.maxPreparationSeconds, 0.4)
        probe.setEnabled(false)
        XCTAssertNil(probe.snapshot)
        probe.setEnabled(true)
        probe.recordPreparation(5, generation: generation)
        XCTAssertEqual(probe.snapshot, .init())
    }

    func testHealthyAndStalledClockAreDistinguishedFromLongObservationGap() {
        var probe = RE2PerformanceDiagnostics()
        probe.setEnabled(true)
        probe.observe(uptime: 1, playerFrame: 100, epoch: 2)
        probe.observe(uptime: 2, playerFrame: 48100, epoch: 2)
        XCTAssertEqual(probe.snapshot?.clockChecks, 1)
        XCTAssertEqual(probe.snapshot?.renderClockStalls, 0)
        probe.observe(uptime: 3, playerFrame: 48100, epoch: 2)
        probe.observe(uptime: 4, playerFrame: 48100, epoch: 2)
        XCTAssertEqual(probe.snapshot?.renderClockStalls, 1, "one continuous stall")
        probe.observe(uptime: 8, playerFrame: 48100, epoch: 2)
        XCTAssertEqual(probe.snapshot?.longObservationGaps, 1)
        XCTAssertEqual(probe.snapshot?.renderClockStalls, 1, "a delayed main-thread observation is not an audio stall")
        probe.observe(uptime: 9, playerFrame: 96100, epoch: 2)
        probe.observe(uptime: 10, playerFrame: 96100, epoch: 2)
        XCTAssertEqual(probe.snapshot?.renderClockStalls, 2)
    }

    func testIdleStartPauseSeekAndPlannedEndDoNotCountAsStalls() {
        var probe = RE2PerformanceDiagnostics()
        probe.setEnabled(true)
        probe.observe(uptime: 1, playerFrame: nil, epoch: 0)
        probe.observe(uptime: 2, playerFrame: 100, epoch: 1)
        probe.boundary()
        probe.observe(uptime: 3, playerFrame: 100, epoch: 1)
        probe.observe(uptime: 4, playerFrame: 100, epoch: 2)
        probe.observe(uptime: 5, playerFrame: nil, epoch: 2)
        XCTAssertEqual(probe.snapshot?.clockChecks, 0)
        XCTAssertEqual(probe.snapshot?.renderClockStalls, 0)
        XCTAssertEqual(probe.snapshot?.longObservationGaps, 0)
    }
}

extension PerformanceDiagnosticsTests {
    func testTimelinePacesUseMeasuredTimeAndSeparateStallsDelaysAndBoundaries() {
        var probe = RE2PerformanceDiagnostics()
        probe.setEnabled(true)
        probe.observe(uptime: 10, playerFrame: 100, epoch: 1, sampleRate: 22_050)
        probe.observe(uptime: 11.5, playerFrame: 33175, epoch: 1, sampleRate: 22_050)
        probe.observe(uptime: 12.5, playerFrame: 33175, epoch: 1, sampleRate: 22_050)
        probe.observe(uptime: 15.5, playerFrame: 33175, epoch: 1, sampleRate: 22_050)
        probe.boundary(uptime: 16)
        probe.observe(uptime: 17, playerFrame: nil, epoch: 2, sampleRate: 0)
        XCTAssertEqual(probe.snapshot?.timeline, [
            .init(uptime: 11.5, kind: .advancing(1)),
            .init(uptime: 12.5, kind: .stalled),
            .init(uptime: 15.5, kind: .delayed),
            .init(uptime: 16, kind: .boundary)
        ])
        XCTAssertEqual(probe.snapshot?.clockChecks, 2)
        XCTAssertEqual(probe.snapshot?.renderClockStalls, 1)
        XCTAssertEqual(probe.snapshot?.longObservationGaps, 1)
    }

    func testHistoryBoundedClearsAndDoesNotRecordWhileOff() {
        var probe = RE2PerformanceDiagnostics()
        probe.setEnabled(true)
        for second in 0...80 {
            probe.observe(uptime: Double(second), playerFrame: Int64(second) * 44_100, epoch: 4, sampleRate: 44_100)
        }
        XCTAssertEqual(probe.snapshot?.timeline.count, 60)
        XCTAssertEqual(probe.snapshot?.timeline.first?.uptime, 21)
        XCTAssertEqual(probe.snapshot?.timeline.last?.uptime, 80)
        XCTAssertEqual(probe.snapshot?.clockChecks, 80)
        probe.setEnabled(false)
        probe.observe(uptime: 81, playerFrame: nil, epoch: 5, sampleRate: 0)
        XCTAssertNil(probe.snapshot)
        probe.setEnabled(true)
        XCTAssertEqual(probe.snapshot?.timeline, [])
    }

    func testMissingTimestampOrRateChangeAddBoundaryNotStall() {
        var probe = RE2PerformanceDiagnostics()
        probe.setEnabled(true)
        probe.observe(uptime: 1, playerFrame: 100, epoch: 1, sampleRate: 48_000)
        probe.observe(uptime: 2, playerFrame: 100, epoch: 1, sampleRate: 44_100)
        probe.observe(uptime: 3, playerFrame: nil, epoch: 1, sampleRate: 0)
        probe.observe(uptime: 4, playerFrame: nil, epoch: 1, sampleRate: 0)
        XCTAssertEqual(probe.snapshot?.timeline.map(\.kind), [.boundary, .boundary])
        XCTAssertEqual(probe.snapshot?.renderClockStalls, 0)
    }
}
