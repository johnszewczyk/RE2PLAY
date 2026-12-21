import Foundation

public enum PlaybackMode: String, CaseIterable, Identifiable {
    case bgm = "Synthesized BGM (pQES/VAB)"
    case sap = "Recorded Audio (SAP)"
    public var id: String { rawValue }
}

struct RenderedPreview {
    let source: RE2Render
    let samples: [Int16]
}

/// The shared PCM boundary for playback and export, before preview EQ and seam smoothing.
struct RE2Render {
    let samples: [Int16]
    let channels: Int
    let sampleRate: Int
    let nativeLoop: Range<Int>?

    static func load(item: SequenceInfo, sap: URL?, mode: PlaybackMode,
                     reverb: Bool, loopCount: Int) throws -> RE2Render {
        try Task.checkCancellation()
        switch mode {
        case .bgm:
            if let room = item.room {
                let mix = try room.render(reverb: reverb, loopCount: loopCount)
                return RE2Render(samples: mix.samples, channels: 2, sampleRate: 44100, nativeLoop: mix.loop)
            }
            let file = try item.playbackFile()
            let sequence = file.primarySequence
            if let sequence, sequence.noteCount > 0, file.missingProgramNotes == sequence.noteCount {
                let hint = sap == nil ? "" : " Select SAP to hear the recording."
                throw NSError(domain: "RE2PLAY", code: 5, userInfo: [
                    NSLocalizedDescriptionKey: "No requested programs in this cue’s bank." + hint
                ])
            }
            let pcm = try RE2BGMSynthesizer.synthesize(file: file, loopCount: loopCount, reverb: reverb,
                                                       pitchModel: item.study == nil ? .standard : .study)
            let region = RE2LoopPlan.markedRange(start: sequence?.loopStartSeconds,
                                                 end: sequence?.loopEndSeconds, rate: pcm.sampleRate,
                                                 frames: pcm.samples.count / pcm.channels)
            return RE2Render(samples: pcm.samples, channels: pcm.channels,
                             sampleRate: pcm.sampleRate, nativeLoop: region)
        case .sap:
            guard let sap else { throw CocoaError(.fileNoSuchFile) }
            let pcm = try RE2SAPDecoder.decode(data: Data(contentsOf: sap))
            return RE2Render(samples: pcm.samples, channels: pcm.channels,
                             sampleRate: pcm.sampleRate, nativeLoop: nil)
        }
    }
}
