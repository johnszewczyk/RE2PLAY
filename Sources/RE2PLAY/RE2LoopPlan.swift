import Foundation

/// A playback plan in rendered PCM frames. Loop ranges never include the end frame.
struct RE2LoopPlan: Equatable {
    let prefix: Range<Int>
    let loop: Range<Int>?

    init(frames: Int, start: Int, loop: Range<Int>?) {
        let limit = max(0, frames)
        let requested = max(0, min(start, limit))
        if let loop, loop.lowerBound >= 0, loop.upperBound <= limit, !loop.isEmpty {
            let initial = requested < loop.upperBound ? requested : loop.lowerBound
            prefix = initial..<loop.upperBound
            self.loop = loop
        } else {
            prefix = requested..<limit
            self.loop = nil
        }
    }

    func frame(after elapsed: Int) -> Int {
        let elapsed = max(0, elapsed)
        if elapsed < prefix.count { return prefix.lowerBound + elapsed }
        guard let loop else { return prefix.upperBound }
        return loop.lowerBound + (elapsed - prefix.count) % loop.count
    }

    static func markedRange(start: Double?, end: Double?, rate: Int, frames: Int) -> Range<Int>? {
        guard rate > 0, frames > 0, let start, let end, start.isFinite, end.isFinite,
              start >= 0, end > start else { return nil }
        let scaledStart = (start * Double(rate)).rounded()
        let scaledEnd = (end * Double(rate)).rounded()
        guard scaledStart >= 0, scaledEnd <= Double(frames), scaledEnd > scaledStart else { return nil }
        return Int(scaledStart)..<Int(scaledEnd)
    }
}
