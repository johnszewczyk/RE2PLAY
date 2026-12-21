import AVFoundation
import Foundation

/// Plays the intro/tail once, then queues one native sample buffer with AVAudioPlayerNode.loops.
/// No timer seeks, repeated callbacks, or duplicated synthesized loop audio are needed.
@MainActor
final class RE2PlaybackTransport {
    private let node = AVAudioPlayerNode()
    private let engine = AVAudioEngine()
    private let format: AVAudioFormat
    private var samples: [Int16]
    private let channels: Int
    private let sampleRate: Int
    private let totalFrames: Int
    private let completion: @MainActor () -> Void

    private var scheduleID: UInt64 = 0
    private var scheduled = false
    private var position = 0
    private var plan: RE2LoopPlan
    private var loops: Range<Int>?
    private var deClick: Bool

    init(samples: [Int16], channels: Int, sampleRate: Int, loop: Range<Int>?, deClick: Bool = false, offline: Bool = false, completion: @escaping @MainActor () -> Void) throws {
        guard channels > 0, sampleRate > 0, samples.count >= channels,
              let format = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: AVAudioChannelCount(channels)) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.format = format
        self.samples = samples
        self.channels = channels
        self.sampleRate = sampleRate
        self.totalFrames = samples.count / channels
        self.loops = loop
        self.deClick = deClick
        self.plan = RE2LoopPlan(frames: samples.count / channels, start: 0, loop: loop)
        self.completion = completion
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        if offline { try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 1024) }
    }

    /// Renders through the same scheduling path without opening the system audio output.
    func renderOffline(frames: Int) throws -> [Float] {
        guard engine.isInManualRenderingMode, frames > 0, frames <= 1024,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)) else {
            throw CocoaError(.featureUnsupported)
        }
        let status = try engine.renderOffline(AVAudioFrameCount(frames), to: buffer)
        guard status == .success, let channel = buffer.floatChannelData?.pointee else {
            throw CocoaError(.fileReadUnknown)
        }
        return Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
    }

    var duration: Double { Double(totalFrames) / Double(sampleRate) }
    var isPlaying: Bool { node.isPlaying && scheduled }
    var volume: Float {
        get { node.volume }
        set { node.volume = newValue }
    }

    /// Read on the main actor only while diagnostics are enabled. Never uses the wrapped loop position.
    func performanceClock() -> (frame: Int64?, epoch: UInt64, sampleRate: Double) {
        guard isPlaying, engine.isRunning, let time = node.lastRenderTime,
              let at = node.playerTime(forNodeTime: time), at.isSampleTimeValid, at.sampleTime >= 0 else {
            return (nil, scheduleID, 0)
        }
        // A finite scheduled buffer approaching its natural end may legitimately stop advancing.
        if plan.loop == nil && Int64(plan.prefix.count) - at.sampleTime <= Int64(sampleRate * 3) {
            return (nil, scheduleID, 0)
        }
        return (at.sampleTime, scheduleID, at.sampleRate)
    }

    func performanceOutput() -> RE2PerformanceDiagnostics.Output? {
        guard engine.isRunning, scheduled else { return nil }
        let output = engine.outputNode.outputFormat(forBus: 0)
        guard output.sampleRate > 0, output.channelCount > 0 else { return nil }
        let includesPrefix = plan.loop == nil || deClick || plan.loop != plan.prefix
        let buffers = (includesPrefix ? 1 : 0) + (plan.loop == nil ? 0 : 1)
        let frames = (includesPrefix ? plan.prefix.count : 0) + (plan.loop?.count ?? 0)
        return .init(sampleRate: output.sampleRate, channels: Int(output.channelCount),
                     queuedBuffers: buffers, scheduledFrames: frames)
    }

    var currentTime: Double {
        let frame: Int
        if isPlaying, let time = node.lastRenderTime, let at = node.playerTime(forNodeTime: time),
           at.sampleTime >= 0 {
            frame = plan.frame(after: Int(at.sampleTime))
        } else {
            frame = position
        }
        return Double(frame) / Double(sampleRate)
    }

    func play() throws {
        if isPlaying { return }
        if !engine.isRunning { try engine.start() }
        if !scheduled {
            if position >= totalFrames { position = 0 }
            try queue(from: position)
        }
        node.play()
    }

    func pause() {
        guard isPlaying else { return }
        position = frames(for: currentTime)
        node.pause()
    }

    func stop() {
        scheduleID &+= 1
        scheduled = false
        node.stop()
        engine.stop()
        position = 0
    }

    func replaceSamples(_ replacement: [Int16]) throws {
        guard replacement.count == samples.count else { throw CocoaError(.fileReadCorruptFile) }
        let frame = frames(for: currentTime)
        samples = replacement
        try requeue(from: frame)
    }

    func seek(to time: Double) throws {
        try requeue(from: frames(for: time))
    }

    func setLoop(_ range: Range<Int>?, deClick: Bool) throws {
        guard loops != range || self.deClick != deClick else { return }
        let frame = frames(for: currentTime)
        loops = range
        self.deClick = deClick
        try requeue(from: frame)
    }

    private func frames(for time: Double) -> Int {
        guard time.isFinite else { return 0 }
        return Int((max(0, min(time, duration)) * Double(sampleRate)).rounded())
    }

    private func requeue(from frame: Int) throws {
        let resume = isPlaying
        scheduleID &+= 1
        scheduled = false
        node.stop()
        position = frame
        if resume { try play() }
    }

    private func buffer(for frames: Range<Int>, smoothSeam: Bool = false) throws -> AVAudioPCMBuffer {
        guard !frames.isEmpty, frames.count <= Int(UInt32.max), frames.lowerBound >= 0, frames.upperBound <= totalFrames,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames.count)),
              let dst = buffer.floatChannelData else { throw CocoaError(.fileReadCorruptFile) }
        buffer.frameLength = AVAudioFrameCount(frames.count)
        let up = Float(32768)
        // Preview only: blend from the preceding sample over up to 4 ms, without shifting frame indices.
        // The last sample stays raw and all frames outside this leading window stay unchanged.
        let window = smoothSeam ? min(Int((Double(sampleRate) * 0.004).rounded()), frames.count / 4) : 0
        let weights: [Float] = window >= 2 ? (0..<window).map {
            Float(0.5 - 0.5 * cos(.pi * Double($0) / Double(window - 1)))
        } : []
        samples.withUnsafeBufferPointer { source in
            for c in 0..<channels {
                let target = dst[c]
                var offset = frames.lowerBound * channels + c
                for i in 0..<frames.count {
                    target[i] = Float(source[offset]) / up
                    offset += channels
                }
                if !weights.isEmpty {
                    let last = Float(source[(frames.upperBound - 1) * channels + c]) / up
                    for (i, weight) in weights.enumerated() {
                        target[i] = last * (1 - weight) + target[i] * weight
                    }
                }
            }
        }
        return buffer
    }

    private func queue(from frame: Int) throws {
        let next = RE2LoopPlan(frames: totalFrames, start: frame, loop: loops)
        guard !next.prefix.isEmpty else { return }
        let prefix = try buffer(for: next.prefix)
        let repeating = try next.loop.map { loop in
            if !deClick && loop == next.prefix { return prefix }
            return try buffer(for: loop, smoothSeam: deClick)
        }
        plan = next
        position = next.prefix.lowerBound
        let id = scheduleID
        if let repeating {
            if prefix !== repeating { node.scheduleBuffer(prefix) }
            node.scheduleBuffer(repeating, at: nil, options: [.loops])
        } else {
            node.scheduleBuffer(prefix, completionCallbackType: .dataPlayedBack) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.scheduleID == id, self.scheduled else { return }
                    self.scheduled = false
                    self.position = self.totalFrames
                    self.node.stop()
                    self.completion()
                }
            }
        }
        scheduled = true
    }
}
