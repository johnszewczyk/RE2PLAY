import Foundation

/// Numeric, in-memory observations from the player clock, never an audio-device underrun counter.
struct RE2PerformanceDiagnostics {
    struct Output: Equatable {
        let sampleRate: Double
        let channels: Int
        let queuedBuffers: Int
        let scheduledFrames: Int
    }

    static let timelineCapacity = 60

    struct Observation: Equatable {
        enum Kind: Equatable {
            case advancing(Double)
            case stalled
            case delayed
            case boundary
        }
        let uptime: TimeInterval
        let kind: Kind
    }

    struct Snapshot: Equatable {
        var clockChecks = 0
        var renderClockStalls = 0
        var longObservationGaps = 0
        var output: Output?
        var maxPreparationSeconds: Double?
        var timeline: [Observation] = []
    }

    private struct Point {
        let uptime: TimeInterval
        let playerFrame: Int64
        let epoch: UInt64
        let sampleRate: Double
    }

    var isEnabled: Bool { snapshot != nil }
    private(set) var snapshot: Snapshot?
    private(set) var generation: UInt64 = 0
    private var previous: Point?
    private var inStall = false

    mutating func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else { return }
        generation &+= 1
        snapshot = enabled ? Snapshot() : nil
        boundary()
    }

    mutating func boundary(uptime: TimeInterval? = nil) {
        if let previous, let uptime, uptime.isFinite, uptime >= previous.uptime {
            append(.boundary, at: uptime)
        }
        previous = nil
        inStall = false
    }

    mutating func recordOutput(_ output: Output) {
        snapshot?.output = output
    }

    mutating func recordPreparation(_ seconds: Double, generation: UInt64) {
        guard generation == self.generation, let existing = snapshot,
              seconds.isFinite, seconds >= 0 else { return }
        snapshot?.maxPreparationSeconds = max(existing.maxPreparationSeconds ?? 0, seconds)
    }

    /// A stable, actively playing epoch gets a baseline and later clock checks.
    /// Missing/inactive timestamps and end proximity are ineligible, not evidence of a stall.
    private mutating func append(_ kind: Observation.Kind, at uptime: TimeInterval) {
        guard snapshot != nil else { return }
        if snapshot?.timeline.count == Self.timelineCapacity { snapshot?.timeline.removeFirst() }
        snapshot?.timeline.append(Observation(uptime: uptime, kind: kind))
    }

    mutating func observe(uptime: TimeInterval, playerFrame: Int64?, epoch: UInt64, sampleRate: Double = 48_000) {
        guard isEnabled else { return }
        guard uptime.isFinite, let playerFrame, playerFrame >= 0, sampleRate.isFinite, sampleRate > 0 else {
            boundary(uptime: uptime)
            return
        }
        let current = Point(uptime: uptime, playerFrame: playerFrame, epoch: epoch, sampleRate: sampleRate)
        guard let baseline = previous, baseline.epoch == epoch, baseline.sampleRate == sampleRate,
              uptime >= baseline.uptime, playerFrame >= baseline.playerFrame else {
            boundary(uptime: uptime)
            previous = current
            return
        }
        let elapsed = uptime - baseline.uptime
        if elapsed < 0.8 { return }
        previous = current
        if elapsed > 2.5 {
            snapshot?.longObservationGaps += 1
            append(.delayed, at: uptime)
            inStall = false
            return
        }
        snapshot?.clockChecks += 1
        if playerFrame == baseline.playerFrame {
            if !inStall { snapshot?.renderClockStalls += 1 }
            append(.stalled, at: uptime)
            inStall = true
        } else {
            let pace = Double(playerFrame - baseline.playerFrame) / sampleRate / elapsed
            if pace.isFinite { append(.advancing(pace), at: uptime) }
            inStall = false
        }
    }
}
