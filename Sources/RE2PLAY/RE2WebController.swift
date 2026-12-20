import Foundation
import WebKit
import AVFoundation
import AppKit
import UniformTypeIdentifiers
import CryptoKit

public struct RedumpDiscMeta: Sendable {
    public let discNumber: Int
    public let title: String
    public let character: String
    public let canonicalBinName: String
    public let canonicalCueName: String
    public let expectedBinMD5: String
    public let expectedCueMD5: String
    public let expectedSHA1: String
    public let expectedByteSize: Int64
    public let formattedSize: String
}

public enum RE2RedumpRef {
    public static let leon = RedumpDiscMeta(
        discNumber: 1,
        title: "Resident Evil 2 - Leon Kennedy (Disc 1)",
        character: "Leon Kennedy",
        canonicalBinName: "RES2 LEON.bin",
        canonicalCueName: "RES2 LEON.cue",
        expectedBinMD5: "24c61858810833fe6a8de54effa0fd9a",
        expectedCueMD5: "f31e718566cff5d5f1f153f02e0412d8",
        expectedSHA1: "0f27e8f50bf5bfc8702950d025b0b960154afb68",
        expectedByteSize: 758_583_504,
        formattedSize: "758.6 MB"
    )

    public static let claire = RedumpDiscMeta(
        discNumber: 2,
        title: "Resident Evil 2 - Claire Redfield (Disc 2)",
        character: "Claire Redfield",
        canonicalBinName: "RES2 CLAIRE.bin",
        canonicalCueName: "RES2 CLAIRE.cue",
        expectedBinMD5: "5cc0402f324fdc4bf432cd5d35b7f46a",
        expectedCueMD5: "9ebc5b3e43a85badcb4397b0f8f5784f",
        expectedSHA1: "5deeb74d6440bc15355cf6e7e152a4d9ff90ea3a",
        expectedByteSize: 722_626_128,
        formattedSize: "722.6 MB"
    )

    public static func meta(for discNumber: Int) -> RedumpDiscMeta {
        discNumber == 1 ? leon : claire
    }
}

public struct SequenceInfo: Identifiable, Hashable {
    public let url: URL
    public let size: Int
    public let signature: String
    public let header: String
    public var id: String { url.path }
    public var name: String { url.deletingPathExtension().lastPathComponent }
    public var title: String { RE2TrackNames.title(for: name) ?? name }
    public var trackNumber: String {
        let clean = name.uppercased()
            .replacingOccurrences(of: "MAIN", with: "")
            .replacingOccurrences(of: "SUB_", with: "")
            .replacingOccurrences(of: "SUB", with: "")
        return clean.isEmpty ? "--" : clean
    }
    public var isMain: Bool { name.uppercased().hasPrefix("MAIN") }
    public var relativePath: String { url.path.components(separatedBy: "/filesystem/").last ?? url.path }
    public var valid: Bool { signature == "pQES" }

    public init(url: URL, size: Int, signature: String, header: String) {
        self.url = url
        self.size = size
        self.signature = signature
        self.header = header
    }
}

public enum PlaybackMode: String, CaseIterable, Identifiable {
    case bgm = "Synthesized BGM (pQES/VAB)"
    case sap = "Master Recording (SAP)"
    public var id: String { rawValue }
}

@MainActor
final class RE2WebController: NSObject, ObservableObject {
    weak var webView: WKWebView?

    private var root: URL
    private var sequences: [SequenceInfo] = []
    private var sapURLs: [String: URL] = [:]

    private var player: AVAudioPlayer?
    private var previewURL: URL?
    private var progressTimer: Timer?
    private var playbackRequest = RE2PlaybackRequest()
    private var playbackWorker: Task<RenderedPreview, Error>?
    private var inspectionWorker: Task<BGMFile, Error>?
    private var inspectionGeneration = 0
    private var libraryGeneration = 0
    private var isExporting = false

    private var currentItem: SequenceInfo?
    private var playbackMode: PlaybackMode = .bgm
    private var loopEnabled = false
    private var reverbEnabled = true
    private var volume: Float = 0.8
    private var playbackStatus = "Stopped"
    private var isLoading = false

    private var currentLoopStartSeconds: Double = 0
    private var currentLoopEndSeconds: Double = 0
    private var eqGains: [Double] = (UserDefaults.standard.array(forKey: "re2play_eq_gains") as? [Double]) ?? [Double](repeating: 0.0, count: 10)
    private var eqEnabled: Bool = UserDefaults.standard.object(forKey: "re2play_eq_enabled") as? Bool ?? true

    private var activeSamples: [Int16] = []
    private var activeSampleRate: Int = 44100
    private var activeChannels: Int = 2
    private var progressTickCount: Int = 0

    private static var appSupportDirectory: URL {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let re2Dir = appSupport.appendingPathComponent("RE2PLAY", isDirectory: true)
        try? fm.createDirectory(at: re2Dir, withIntermediateDirectories: true)
        return re2Dir
    }

    override init() {
        let fm = FileManager.default
        let userSavedRoot = UserDefaults.standard.string(forKey: "re2play_active_root")
        let leonCached = Self.appSupportDirectory.appendingPathComponent("Discs/RES2 LEON", isDirectory: true)
        let claireCached = Self.appSupportDirectory.appendingPathComponent("Discs/RES2 CLAIRE", isDirectory: true)
        let empty = Self.appSupportDirectory.appendingPathComponent("Audio", isDirectory: true)

        if let saved = userSavedRoot, fm.fileExists(atPath: saved) {
            root = URL(fileURLWithPath: saved)
        } else if fm.fileExists(atPath: leonCached.path) {
            root = leonCached
        } else if fm.fileExists(atPath: claireCached.path) {
            root = claireCached
        } else {
            root = empty
        }
        super.init()
        scanAudioResources()
    }

    func scanAudioResources() {
        let result = RE2AudioLibrary.scan(at: root)
        sequences = result.sequences
        sapURLs = result.sapURLs
    }

    func pushLibraryToWeb() {
        let trackDicts: [[String: Any]] = sequences.map { item in
            let meta = RE2TrackNames.meta(for: item.name)
            let hasSAP = sapURLs[item.name.uppercased()] != nil || sapURLs[item.name.uppercased().replacingOccurrences(of: "_", with: "")] != nil
            return [
                "name": item.name,
                "title": item.title,
                "trackNumber": item.trackNumber,
                "isMain": item.isMain,
                "size": item.size,
                "location": meta.location,
                "mood": meta.mood,
                "notes": meta.notes,
                "hasSAP": hasSAP
            ]
        }

        if let data = try? JSONSerialization.data(withJSONObject: trackDicts, options: []),
           let jsonStr = String(data: data, encoding: .utf8) {
            evaluateJS("window.setLibrary(\(jsonStr));")
        }
    }

    func handleAction(action: String, payload: [String: Any]) {
        switch action {
        case "ready":
            pushLibraryToWeb()
            pushSourceModalStatus()
            if let first = sequences.first {
                inspectTrack(name: first.name)
            }

        case "openSourceModal":
            pushSourceModalStatus()

        case "browseDiscFile", "browseDisc":
            if let discNum = payload["disc"] as? Int {
                browseDiscFile(discNumber: discNum)
            }

        case "validateChecksum":
            if let discNum = payload["disc"] as? Int {
                validateDiscChecksum(discNumber: discNum)
            }

        case "loadDisc", "quickMountDisc":
            if let discNum = payload["disc"] as? Int {
                loadDisc(discNumber: discNum)
            }

        case "browseFolderDirectory", "browseFolder":
            browseFolderDirectory()

        case "loadFolderDirectory":
            loadFolderDirectory()

        case "chooseFolder":
            pushSourceModalStatus()
            evaluateJS("openSourceModal();")

        case "play":
            if let name = payload["name"] as? String,
               let item = sequences.first(where: { $0.name == name }) {
                if let modeStr = payload["mode"] as? String, let m = PlaybackMode(rawValue: modeStr == "bgm" ? PlaybackMode.bgm.rawValue : PlaybackMode.sap.rawValue) {
                    playbackMode = m
                }
                if let r = payload["reverb"] as? Bool { reverbEnabled = r }
                if let l = payload["loop"] as? Bool { loopEnabled = l }
                play(item: item)
            }

        case "togglePlayPause":
            togglePlayPause()

        case "stopPlayback":
            stopPlayback()

        case "playNext":
            playNext()

        case "playPrev":
            playPrevious()

        case "seek":
            if let time = payload["time"] as? Double {
                seek(to: time)
            }

        case "setMode":
            if let modeStr = payload["mode"] as? String {
                let newMode: PlaybackMode = (modeStr == "sap") ? .sap : .bgm
                if newMode != playbackMode {
                    playbackMode = newMode
                    // Seamless A/B switch: keep current playback position
                    if let cur = currentItem, isLoading || player?.isPlaying == true {
                        let savedTime = player?.currentTime ?? 0
                        play(item: cur, resumeTime: savedTime)
                    }
                }
            }

        case "setLoop":
            if let enabled = payload["enabled"] as? Bool {
                loopEnabled = enabled
                player?.numberOfLoops = 0
                pushPlaybackState()
            }

        case "setEQ":
            if let gains = payload["gains"] as? [Double] {
                self.eqGains = gains
                UserDefaults.standard.set(gains, forKey: "re2play_eq_gains")
            }
            if let en = payload["enabled"] as? Bool {
                self.eqEnabled = en
                UserDefaults.standard.set(en, forKey: "re2play_eq_enabled")
            }

        case "setReverb":
            if let enabled = payload["enabled"] as? Bool {
                reverbEnabled = enabled
                if playbackMode == .bgm, let cur = currentItem, isLoading || player?.isPlaying == true {
                    let savedTime = player?.currentTime ?? 0
                    play(item: cur, resumeTime: savedTime)
                }
            }

        case "setVolume":
            if let vol = payload["volume"] as? Double {
                volume = Float(vol)
                player?.volume = volume
            }

        case "inspectTrack":
            if let name = payload["name"] as? String {
                inspectTrack(name: name)
            }

        case "exportFlac", "exportWav":
            if let name = payload["name"] as? String,
               let item = sequences.first(where: { $0.name == name }) {
                exportTrack(item: item)
            }

        case "batchExport":
            batchExportAll()

        default:
            break
        }
    }

    private func inspectTrack(name: String) {
        guard let item = sequences.first(where: { $0.name == name }) else { return }
        inspectionGeneration += 1
        let generation = inspectionGeneration
        inspectionWorker?.cancel()
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            return try BGMParser.parse(url: item.url)
        }
        inspectionWorker = worker
        Task { [weak self] in
            guard let self, let parsed = try? await worker.value,
                  self.inspectionGeneration == generation else { return }
            self.inspectionWorker = nil
            guard let first = parsed.sequences.first else { return }
            var dict: [String: Any] = [
                "bpm": first.bpm,
                "duration": first.durationSeconds,
                "resolution": first.resolution,
                "timeSigNum": first.timeSignatureNumerator,
                "timeSigDen": first.timeSignatureDenominator,
                "eventsCount": first.events.count
            ]

            if let s = first.loopStartTick, let e = first.loopEndTick {
                dict["loopStart"] = s
                dict["loopEnd"] = e
                dict["loopStartSec"] = first.loopStartSeconds ?? 0
                dict["loopEndSec"] = first.loopEndSeconds ?? 0
            }

            if let idx = parsed.index {
                dict["index"] = [
                    "kind": idx.kind,
                    "vhOffset": idx.vhOffset,
                    "vbOffset": idx.vbOffset,
                    "seqOffsets": idx.sequenceOffsets
                ]
            }

            if let vab = parsed.vabs.first {
                let sampleBytes = vab.waveformSizes.reduce(0, +) * 8
                dict["vab"] = [
                    "programs": vab.numPrograms,
                    "vags": vab.numVAGs,
                    "vol": vab.masterVolume,
                    "pan": vab.masterPan,
                    "sampleBytes": sampleBytes
                ]
            }

            if let data = try? JSONSerialization.data(withJSONObject: dict, options: []),
               let jsonStr = String(data: data, encoding: .utf8) {
                self.evaluateJS("window.setBGMInfo(\(jsonStr));")
            }
        }
    }

    private struct RenderedPreview {
        let samples: [Int16]
        let channels: Int
        let sampleRate: Int
        let url: URL
        let loopStart: Double
        let loopEnd: Double
    }

    func play(item: SequenceInfo, resumeTime: TimeInterval = 0) {
        stopPlayback()
        currentItem = item

        let mode = playbackMode
        let loop = loopEnabled
        let reverb = reverbEnabled
        let gains = eqEnabled ? eqGains : []
        let base = item.name.uppercased()
        let sap = sapURLs[base] ?? sapURLs[base.replacingOccurrences(of: "_", with: "")]
        if mode != .bgm, sap == nil {
            playbackStatus = "No SAP master recording available for \(item.name)"
            pushPlaybackState()
            return
        }

        isLoading = true
        playbackStatus = mode == .bgm ? "Synthesizing \(item.name)…" : "Decoding \(item.name)…"
        pushPlaybackState()
        let request = playbackRequest.begin()

        let worker = Task.detached(priority: .userInitiated) { () throws -> RenderedPreview in
            try Task.checkCancellation()
            let pcm: (samples: [Int16], channels: Int, sampleRate: Int)
            let loopStart: Double
            let loopEnd: Double
            if mode == .bgm {
                let parsed = try BGMParser.parse(url: item.url)
                let first = parsed.sequences.first
                loopStart = first?.loopStartSeconds ?? 0
                loopEnd = first?.loopEndSeconds ?? first?.durationSeconds ?? 0
                pcm = try RE2BGMSynthesizer.synthesize(file: parsed, loopCount: loop ? 2 : 1, reverb: reverb)
            } else if let sap {
                pcm = try RE2SAPDecoder.decode(data: Data(contentsOf: sap))
                loopStart = 0
                loopEnd = Double(pcm.samples.count) / Double(max(1, pcm.channels * pcm.sampleRate))
            } else {
                throw CocoaError(.fileNoSuchFile)
            }
            try Task.checkCancellation()
            let samples = RE2Equalizer.filter(samples: pcm.samples, sampleRate: pcm.sampleRate, channels: pcm.channels, gains: gains)
            try Task.checkCancellation()
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("re2play-preview-\(UUID().uuidString).wav")
            do {
                try RE2SAPDecoder.writeWAV(samples: samples, channels: pcm.channels, sampleRate: pcm.sampleRate, to: url)
                try Task.checkCancellation()
                return RenderedPreview(samples: samples, channels: pcm.channels, sampleRate: pcm.sampleRate,
                                       url: url, loopStart: loopStart, loopEnd: loopEnd)
            } catch {
                try? FileManager.default.removeItem(at: url)
                throw error
            }
        }
        playbackWorker = worker

        Task { [weak self] in
            do {
                let preview = try await worker.value
                guard let self, self.playbackRequest.current(request) else {
                    try? FileManager.default.removeItem(at: preview.url)
                    return
                }
                do {
                    let newPlayer = try AVAudioPlayer(contentsOf: preview.url)
                    newPlayer.volume = self.volume
                    newPlayer.delegate = self
                    newPlayer.prepareToPlay()
                    if resumeTime > 0 && resumeTime < newPlayer.duration {
                        newPlayer.currentTime = resumeTime
                    }
                    guard newPlayer.play() else {
                        throw NSError(domain: "RE2PLAY", code: 1, userInfo: [NSLocalizedDescriptionKey: "The audio device did not start playback"])
                    }
                    self.currentLoopStartSeconds = preview.loopStart
                    self.currentLoopEndSeconds = preview.loopEnd
                    self.activeSamples = preview.samples
                    self.activeChannels = preview.channels
                    self.activeSampleRate = preview.sampleRate
                    self.previewURL = preview.url
                    self.player = newPlayer
                    self.playbackWorker = nil
                    self.isLoading = false
                    let engine = mode == .bgm ? "SPU Synthesizer" : "Capcom Master Stream"
                    self.playbackStatus = "Playing \(item.title) [\(engine)]"
                    self.startProgressTimer()
                    self.pushPlaybackState()
                } catch {
                    try? FileManager.default.removeItem(at: preview.url)
                    throw error
                }
            } catch {
                guard let self, self.playbackRequest.current(request) else { return }
                self.playbackWorker = nil
                self.isLoading = false
                let prefix = mode == .bgm ? "Synthesis failed" : "SAP decode failed"
                self.playbackStatus = "\(prefix): \(error.localizedDescription)"
                self.pushPlaybackState()
            }
        }
    }

    func togglePlayPause() {
        guard let p = player else {
            if let curr = currentItem {
                play(item: curr)
            } else if let first = sequences.first {
                play(item: first)
            }
            return
        }
        if p.isPlaying {
            p.pause()
            playbackStatus = "Paused"
            stopProgressTimer()
        } else {
            p.play()
            playbackStatus = "Playing \(currentItem?.title ?? "")"
            startProgressTimer()
        }
        pushPlaybackState()
    }

    func stopPlayback() {
        playbackRequest.invalidate()
        playbackWorker?.cancel()
        playbackWorker = nil
        player?.stop()
        player = nil
        isLoading = false
        activeSamples = []
        if let previewURL { try? FileManager.default.removeItem(at: previewURL) }
        previewURL = nil
        playbackStatus = "Stopped"
        stopProgressTimer()
        pushPlaybackState()
    }

    func playNext() {
        guard !sequences.isEmpty else { return }
        guard let cur = currentItem, let idx = sequences.firstIndex(of: cur), idx < sequences.count - 1 else {
            if let first = sequences.first { play(item: first) }
            return
        }
        play(item: sequences[idx + 1])
    }

    func playPrevious() {
        guard !sequences.isEmpty else { return }
        guard let cur = currentItem, let idx = sequences.firstIndex(of: cur), idx > 0 else {
            if let last = sequences.last { play(item: last) }
            return
        }
        play(item: sequences[idx - 1])
    }

    func seek(to time: TimeInterval) {
        player?.currentTime = time
        pushPlaybackState()
    }

    private func extractWaveformSlice(frameIndex: Int, count: Int = 64) -> [Float] {
        guard !activeSamples.isEmpty else { return [Float](repeating: 0, count: count) }
        let totalFrames = activeSamples.count / max(1, activeChannels)
        let step = max(1, 256 / count)
        var wave = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let f = frameIndex + i * step
            if f < totalFrames {
                let sampleVal: Float
                if activeChannels >= 2 {
                    let left = Float(activeSamples[f * 2]) / 32768.0
                    let right = Float(activeSamples[f * 2 + 1]) / 32768.0
                    sampleVal = (left + right) * 0.5
                } else {
                    sampleVal = Float(activeSamples[f]) / 32768.0
                }
                wave[i] = sampleVal
            }
        }
        return wave
    }

    private func startProgressTimer() {
        stopProgressTimer()
        progressTickCount = 0
        // Sample at 30 fps (~0.033s) for physical FFT spectrograph & oscilloscope
        let timer = Timer.scheduledTimer(withTimeInterval: 0.033, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, let p = self.player, p.isPlaying else { return }

                let curTime = p.currentTime

                // Seamless looping at exact Capcom sequence loop boundary
                if self.loopEnabled && self.currentLoopEndSeconds > 0.5 {
                    if curTime >= (self.currentLoopEndSeconds - 0.04) {
                        p.currentTime = self.currentLoopStartSeconds
                    }
                }

                let frameIndex = Int(p.currentTime * Double(self.activeSampleRate))
                let bands = AudioSpectrumAnalyzer.analyze(
                    samples: self.activeSamples,
                    sampleIndex: frameIndex,
                    channels: self.activeChannels,
                    sampleRate: self.activeSampleRate,
                    eqGains: self.eqEnabled ? self.eqGains : nil
                )
                let wavePoints = self.extractWaveformSlice(frameIndex: frameIndex, count: 64)

                let jsonBands = "[" + bands.map { String(format: "%.3f", $0) }.joined(separator: ",") + "]"
                let jsonWave = "[" + wavePoints.map { String(format: "%.3f", $0) }.joined(separator: ",") + "]"
                self.evaluateJS("window.updateVisualizerData(\(jsonBands), \(jsonWave));")

                self.progressTickCount += 1
                if self.progressTickCount % 3 == 0 {
                    self.pushPlaybackState()
                }
            }
        }
        progressTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
        evaluateJS("window.updateVisualizerData([], []);")
    }

    func pushPlaybackState() {
        let isP = player?.isPlaying ?? false
        let curT = player?.currentTime ?? 0
        let dur = player?.duration ?? 0
        let trackName = currentItem?.name ?? ""
        let modeStr = (playbackMode == .bgm) ? "bgm" : "sap"

        let state: [String: Any] = [
            "isPlaying": isP,
            "isLoading": isLoading,
            "currentTime": curT,
            "duration": dur,
            "trackName": trackName,
            "mode": modeStr,
            "playbackStatus": playbackStatus,
            "loopEnabled": loopEnabled,
            "loopStart": currentLoopStartSeconds,
            "loopEnd": currentLoopEndSeconds,
            "eqEnabled": eqEnabled,
            "eqGains": eqGains
        ]

        if let data = try? JSONSerialization.data(withJSONObject: state, options: []),
           let jsonStr = String(data: data, encoding: .utf8) {
            evaluateJS("window.updatePlaybackState(\(jsonStr));")
        }
    }

    private nonisolated static func renderFLAC(
        item: SequenceInfo, sap: URL?, mode: PlaybackMode, reverb: Bool,
        loopCount: Int, destination: URL
    ) throws {
        let meta = RE2TrackNames.meta(for: item.name)
        let flacMeta = FLACMetadata(
            title: item.title,
            trackNumber: item.trackNumber,
            comment: (mode == .bgm)
                ? "Engine: SPU Synthesizer (pQES/VAB) • Calibrated 44.1kHz 16-Bit Stereo • RE2PLAY (Vanilla Master • Flat EQ)"
                : "Engine: Capcom Studio Master Recording (SAP MS-ADPCM) • 22.05kHz 16-Bit Stereo (Vanilla Master • Flat EQ)",
            location: meta.location, mood: meta.mood, notes: meta.notes
        )
        let wav = FileManager.default.temporaryDirectory.appendingPathComponent("re2play-export-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: wav) }
        let pcm: (samples: [Int16], channels: Int, sampleRate: Int)
        if mode == .bgm {
            let parsed = try BGMParser.parse(url: item.url)
            pcm = try RE2BGMSynthesizer.synthesize(file: parsed, loopCount: loopCount, reverb: reverb)
        } else {
            guard let sap else {
                throw NSError(domain: "RE2PLAY", code: 3, userInfo: [NSLocalizedDescriptionKey: "No SAP master available"])
            }
            pcm = try RE2SAPDecoder.decode(data: Data(contentsOf: sap))
        }
        // Export stays flat and does not alter playback settings.
        try RE2SAPDecoder.writeWAV(samples: pcm.samples, channels: pcm.channels, sampleRate: pcm.sampleRate, to: wav)
        try FLACExporter.encode(wavURL: wav, destinationURL: destination, metadata: flacMeta)
    }

    func exportTrack(item: SequenceInfo) {
        guard !isExporting else { return }
        let panel = NSSavePanel()
        panel.title = "Export Track to FLAC (Level 8 Maximum Compression)"
        panel.nameFieldStringValue = "\(item.name) - \(item.title.replacingOccurrences(of: "/", with: "-")).flac"
        panel.allowedContentTypes = [UTType(filenameExtension: "flac") ?? .audio]

        guard panel.runModal() == .OK, let destination = panel.url else { return }
        let mode = playbackMode
        let reverb = reverbEnabled
        let loopCount = loopEnabled ? 2 : 1
        let base = item.name.uppercased()
        let sap = sapURLs[base] ?? sapURLs[base.replacingOccurrences(of: "_", with: "")]
        isExporting = true
        playbackStatus = "Exporting \(item.name) to FLAC -8…"
        pushPlaybackState()
        Task { [weak self] in
            let worker = Task.detached(priority: .utility) {
                try Self.renderFLAC(item: item, sap: sap, mode: mode, reverb: reverb,
                                    loopCount: loopCount, destination: destination)
            }
            do {
                try await worker.value
                self?.playbackStatus = "Exported to \(destination.lastPathComponent) [FLAC -8 • Vanilla Audio]"
            } catch {
                self?.playbackStatus = "Export failed: \(error.localizedDescription)"
            }
            self?.isExporting = false
            self?.pushPlaybackState()
        }
    }

    func batchExportAll() {
        guard !isExporting else { return }
        let panel = NSOpenPanel()
        panel.title = "Select Output Folder for FLAC Batch Export"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true

        guard panel.runModal() == .OK, let folder = panel.url else { return }
        let mode = playbackMode
        let reverb = reverbEnabled
        let tracks = sequences
        let sources = sapURLs
        isExporting = true
        playbackStatus = "Batch exporting all tracks to FLAC -8…"
        pushPlaybackState()
        Task { [weak self] in
            guard let self else { return }
            var exported = 0
            for (index, item) in tracks.enumerated() {
                let title = item.title.replacingOccurrences(of: "/", with: "-")
                let dest = folder.appendingPathComponent("\(item.name) - \(title).flac")
                let base = item.name.uppercased()
                let sap = sources[base] ?? sources[base.replacingOccurrences(of: "_", with: "")]
                let worker = Task.detached(priority: .utility) {
                    try Self.renderFLAC(item: item, sap: sap, mode: mode, reverb: reverb,
                                        loopCount: 1, destination: dest)
                }
                do {
                    try await worker.value
                    exported += 1
                } catch { /* Keep exporting the other tracks; report the skipped count below. */ }
                self.playbackStatus = "Batch export: \(index + 1)/\(tracks.count) processed, \(exported) saved…"
                self.pushPlaybackState()
            }
            self.isExporting = false
            let skipped = tracks.count - exported
            self.playbackStatus = "Batch export complete: \(exported) saved, \(skipped) skipped"
            self.pushPlaybackState()
        }
    }

    // MARK: - Redump Disc & Source Modal Operations

    nonisolated public static func resolveBinURL(from url: URL) -> URL {
        if url.pathExtension.lowercased() == "cue" {
            if let text = try? String(contentsOf: url, encoding: .utf8) {
                for line in text.components(separatedBy: .newlines) {
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    if trimmed.uppercased().hasPrefix("FILE") {
                        let parts = trimmed.components(separatedBy: "\"")
                        if parts.count >= 2,
                           !parts[1].isEmpty, parts[1] != ".", parts[1] != "..",
                           !parts[1].contains("/"), !parts[1].contains("\\") {
                            let parent = url.deletingLastPathComponent().resolvingSymlinksInPath()
                            let candidate = parent.appendingPathComponent(parts[1]).resolvingSymlinksInPath()
                            if candidate.deletingLastPathComponent().path == parent.path,
                               FileManager.default.fileExists(atPath: candidate.path) {
                                return candidate
                            }
                        }
                    }
                }
            }
            let parent = url.deletingLastPathComponent().resolvingSymlinksInPath()
            for ext in ["bin", "BIN"] {
                let candidate = url.deletingPathExtension().appendingPathExtension(ext).resolvingSymlinksInPath()
                if candidate.deletingLastPathComponent().path == parent.path,
                   FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            }
        }
        return url
    }

    nonisolated public static func computeMD5(for url: URL, progressHandler: (@Sendable (Double) -> Void)? = nil) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = Insecure.MD5()
        let bufferSize = 4 * 1024 * 1024 // 4 MB chunks
        let totalBytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        var readBytes: Int64 = 0

        while true {
            let chunk = try handle.read(upToCount: bufferSize)
            guard let data = chunk, !data.isEmpty else { break }
            hasher.update(data: data)
            readBytes += Int64(data.count)
            if totalBytes > 0 {
                progressHandler?(Double(readBytes) / Double(totalBytes))
            }
        }
        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    func detectDiscURL(for discNumber: Int) -> URL? {
        let fm = FileManager.default
        let savedKey = "re2play_disc\(discNumber)_path"
        if let saved = UserDefaults.standard.string(forKey: savedKey), fm.fileExists(atPath: saved) {
            return URL(fileURLWithPath: saved)
        }
        let targetName = (discNumber == 1) ? "RES2 LEON" : "RES2 CLAIRE"
        let knownFolders = [

            root.deletingLastPathComponent().path,
            fm.currentDirectoryPath
        ]
        for folder in knownFolders {
            let binCandidate = URL(fileURLWithPath: folder).appendingPathComponent("\(targetName).bin")
            if fm.fileExists(atPath: binCandidate.path) { return binCandidate }
            let cueCandidate = URL(fileURLWithPath: folder).appendingPathComponent("\(targetName).cue")
            if fm.fileExists(atPath: cueCandidate.path) { return cueCandidate }
        }
        return nil
    }

    func pushSourceModalStatus() {
        let disc1Meta = RE2RedumpRef.leon
        let disc2Meta = RE2RedumpRef.claire

        let detectedDisc1 = detectDiscURL(for: 1)
        let detectedDisc2 = detectDiscURL(for: 2)

        let leonCache = Self.appSupportDirectory.appendingPathComponent("Discs/RES2 LEON", isDirectory: true)
        let claireCache = Self.appSupportDirectory.appendingPathComponent("Discs/RES2 CLAIRE", isDirectory: true)

        let isLeonMounted = root.path == leonCache.path || root.path.contains("RES2 LEON")
        let isClaireMounted = root.path == claireCache.path || root.path.contains("RES2 CLAIRE")

        let savedDisc1MD5 = UserDefaults.standard.string(forKey: "re2play_disc1_md5") ?? ""
        let savedDisc2MD5 = UserDefaults.standard.string(forKey: "re2play_disc2_md5") ?? ""

        let isDisc1Match = !savedDisc1MD5.isEmpty && savedDisc1MD5.lowercased() == disc1Meta.expectedBinMD5.lowercased()
        let isDisc2Match = !savedDisc2MD5.isEmpty && savedDisc2MD5.lowercased() == disc2Meta.expectedBinMD5.lowercased()

        let customFolder = UserDefaults.standard.string(forKey: "re2play_custom_folder_path")
            ?? (root.path.contains("Discs/") ? Self.appSupportDirectory.appendingPathComponent("Audio", isDirectory: true).path : root.path)

        let payload: [String: Any] = [
            "activeRoot": root.path,
            "activeName": root.lastPathComponent,
            "trackCount": sequences.count,
            "sapCount": sapURLs.count,
            "disc1": [
                "number": 1,
                "name": "Disc 1 (Leon Kennedy)",
                "path": detectedDisc1?.path ?? "",
                "expectedMD5": disc1Meta.expectedBinMD5,
                "calculatedMD5": savedDisc1MD5,
                "isMatch": isDisc1Match,
                "isMounted": isLeonMounted
            ],
            "disc2": [
                "number": 2,
                "name": "Disc 2 (Claire Redfield)",
                "path": detectedDisc2?.path ?? "",
                "expectedMD5": disc2Meta.expectedBinMD5,
                "calculatedMD5": savedDisc2MD5,
                "isMatch": isDisc2Match,
                "isMounted": isClaireMounted
            ],
            "folder": [
                "path": customFolder,
                "isMounted": !isLeonMounted && !isClaireMounted
            ]
        ]

        if let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
           let jsonStr = String(data: data, encoding: .utf8) {
            evaluateJS("window.updateSourceModalStatus(\(jsonStr));")
        }
    }

    func setSourceVerificationProgress(disc: Int, step: String, progress: Double, text: String) {
        let payload: [String: Any] = [
            "disc": disc,
            "step": step,
            "progress": progress,
            "text": text
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
           let jsonStr = String(data: data, encoding: .utf8) {
            evaluateJS("window.setSourceVerificationProgress(\(jsonStr));")
        }
    }

    func browseDiscFile(discNumber: Int) {
        let meta = RE2RedumpRef.meta(for: discNumber)
        let panel = NSOpenPanel()
        panel.title = "Select Disc \(discNumber) (\(meta.character)) - .bin / .iso / .cue"
        panel.prompt = "Select"
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [
            UTType(filenameExtension: "bin") ?? .data,
            UTType(filenameExtension: "iso") ?? .data,
            UTType(filenameExtension: "cue") ?? .data,
            UTType(filenameExtension: "img") ?? .data
        ]
        if panel.runModal() == .OK, let url = panel.url {
            let resolved = Self.resolveBinURL(from: url)
            UserDefaults.standard.set(resolved.path, forKey: "re2play_disc\(discNumber)_path")
            UserDefaults.standard.removeObject(forKey: "re2play_disc\(discNumber)_md5")
            pushSourceModalStatus()
        }
    }

    func validateDiscChecksum(discNumber: Int) {
        guard let url = detectDiscURL(for: discNumber) else {
            browseDiscFile(discNumber: discNumber)
            return
        }
        let binURL = Self.resolveBinURL(from: url)
        let meta = RE2RedumpRef.meta(for: discNumber)

        setSourceVerificationProgress(disc: discNumber, step: "hashing", progress: 0.05, text: "Computing MD5 checksum for \(binURL.lastPathComponent)…")
        playbackStatus = "Calculating MD5 checksum for \(binURL.lastPathComponent)…"
        pushPlaybackState()

        Task {
            do {
                let computed = try await Task.detached(priority: .userInitiated) { () -> String in
                    try Self.computeMD5(for: binURL) { pct in
                        Task { @MainActor in
                            self.setSourceVerificationProgress(
                                disc: discNumber,
                                step: "hashing",
                                progress: pct,
                                text: String(format: "Hashing: %.0f%%…", pct * 100)
                            )
                        }
                    }
                }.value

                let isMatch = computed.lowercased() == meta.expectedBinMD5.lowercased()
                UserDefaults.standard.set(computed, forKey: "re2play_disc\(discNumber)_md5")
                self.setSourceVerificationProgress(disc: discNumber, step: "done", progress: 1.0, text: isMatch ? "✓ Checksum matches Redump DB" : "✕ Hash mismatch")
                self.pushSourceModalStatus()
                self.playbackStatus = isMatch ? "Validated \(meta.character) [MD5 Match]" : "Checksum mismatch for \(meta.character)"
                self.pushPlaybackState()
                let msg = isMatch ? "✓ Disc \(discNumber) MD5 Validated: Positive Redump Match" : "✕ Disc \(discNumber) MD5 does not match expected Redump hash"
                self.evaluateJS("showToast('\(msg)');")
            } catch {
                self.setSourceVerificationProgress(disc: discNumber, step: "error", progress: 0, text: "Error: \(error.localizedDescription)")
                self.playbackStatus = "Checksum failed: \(error.localizedDescription)"
                self.pushPlaybackState()
                self.evaluateJS("showToast('Checksum failed: \(error.localizedDescription)');")
            }
        }
    }

    func loadDisc(discNumber: Int) {
        guard let url = detectDiscURL(for: discNumber) else {
            browseDiscFile(discNumber: discNumber)
            return
        }
        mountDiscImage(url: url, discNumber: discNumber)
    }

    func mountDiscImage(url: URL, discNumber: Int) {
        let binURL = Self.resolveBinURL(from: url)
        let discFolder = (discNumber == 1) ? "RES2 LEON" : "RES2 CLAIRE"
        let cacheDir = Self.appSupportDirectory.appendingPathComponent("Discs/\(discFolder)", isDirectory: true)
        libraryGeneration += 1
        let generation = libraryGeneration

        setSourceVerificationProgress(disc: discNumber, step: "mounting", progress: 0.1, text: "Mounting \(discFolder)…")
        playbackStatus = "Mounting \(binURL.lastPathComponent)…"
        pushPlaybackState()

        Task {
            do {
                let fm = FileManager.default
                let alreadyExtracted = (try? fm.contentsOfDirectory(atPath: cacheDir.path))?.contains(where: { $0.uppercased().hasSuffix(".BGM") || $0.uppercased() == "COMMON" }) ?? false

                if !alreadyExtracted {
                    guard RE2DiscReader.isMode2Image(url: binURL) else {
                        throw NSError(domain: "RE2PLAY", code: 2, userInfo: [NSLocalizedDescriptionKey: "Selected image is not a valid Mode 2 CD-ROM image"])
                    }
                    self.setSourceVerificationProgress(disc: discNumber, step: "extracting", progress: 0.3, text: "Extracting Mode 2 sectors…")
                    _ = try await Task.detached(priority: .userInitiated) {
                        try RE2DiscReader.extractDisc(from: binURL, to: cacheDir) { pct, file in
                            Task { @MainActor in
                                guard self.libraryGeneration == generation else { return }
                                self.setSourceVerificationProgress(
                                    disc: discNumber,
                                    step: "extracting",
                                    progress: pct,
                                    text: String(format: "Extracting: %.0f%% (%@)", pct * 100, file)
                                )
                            }
                        }
                    }.value
                }

                let indexer = Task.detached(priority: .userInitiated) { RE2AudioLibrary.scan(at: cacheDir) }
                let catalog = await indexer.value
                guard self.libraryGeneration == generation else { return }
                guard !catalog.sequences.isEmpty else {
                    throw NSError(domain: "RE2PLAY", code: 4, userInfo: [NSLocalizedDescriptionKey: "No BGM tracks found on this source"])
                }
                self.stopPlayback()
                self.currentItem = nil
                self.inspectionGeneration += 1
                self.inspectionWorker?.cancel()
                self.inspectionWorker = nil
                self.root = cacheDir
                self.sequences = catalog.sequences
                self.sapURLs = catalog.sapURLs
                self.pushLibraryToWeb()
                UserDefaults.standard.set(cacheDir.path, forKey: "re2play_active_root")
                UserDefaults.standard.set(discNumber, forKey: "re2play_active_disc")

                self.setSourceVerificationProgress(disc: discNumber, step: "done", progress: 1.0, text: "Loaded \(discFolder)!")
                self.pushSourceModalStatus()
                self.playbackStatus = "Loaded \(discFolder) (\(self.sequences.count) tracks)"
                self.pushPlaybackState()
                self.evaluateJS("showToast('Loaded \(discFolder) (\(self.sequences.count) tracks)');")
            } catch {
                guard self.libraryGeneration == generation else { return }
                self.setSourceVerificationProgress(disc: discNumber, step: "error", progress: 0, text: "Error: \(error.localizedDescription)")
                self.playbackStatus = "Mount failed: \(error.localizedDescription)"
                self.pushPlaybackState()
                if let json = try? JSONEncoder().encode("Error mounting disc: \(error.localizedDescription)"),
                   let message = String(data: json, encoding: .utf8) {
                    self.evaluateJS("showToast(\(message));")
                }
            }
        }
    }

    func browseFolderDirectory() {
        let panel = NSOpenPanel()
        panel.title = "Select Audio Directory (.BGM / .SAP)"
        panel.prompt = "Select"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        if panel.runModal() == .OK, let u = panel.url {
            UserDefaults.standard.set(u.path, forKey: "re2play_custom_folder_path")
            loadFolderDirectory(url: u)
        }
    }

    func loadFolderDirectory(url: URL? = nil) {
        let targetURL = url ?? {
            if let saved = UserDefaults.standard.string(forKey: "re2play_custom_folder_path") {
                return URL(fileURLWithPath: saved)
            }
            return URL(fileURLWithPath: Self.appSupportDirectory.appendingPathComponent("Audio", isDirectory: true).path)
        }()
        guard FileManager.default.fileExists(atPath: targetURL.path) else {
            browseFolderDirectory()
            return
        }
        libraryGeneration += 1
        let generation = libraryGeneration
        let worker = Task.detached(priority: .userInitiated) { RE2AudioLibrary.scan(at: targetURL) }
        Task { [weak self] in
            let catalog = await worker.value
            guard let self, self.libraryGeneration == generation else { return }
            guard !catalog.sequences.isEmpty else {
                self.playbackStatus = "No BGM tracks in selected folder; kept the current source"
                self.pushPlaybackState()
                return
            }
            self.stopPlayback()
            self.currentItem = nil
            self.inspectionGeneration += 1
            self.inspectionWorker?.cancel()
            self.inspectionWorker = nil
            self.root = targetURL
            self.sequences = catalog.sequences
            self.sapURLs = catalog.sapURLs
            self.pushLibraryToWeb()
            UserDefaults.standard.set(targetURL.path, forKey: "re2play_active_root")
            UserDefaults.standard.removeObject(forKey: "re2play_active_disc")
            self.pushSourceModalStatus()
            self.playbackStatus = "Loaded \(targetURL.lastPathComponent) (\(self.sequences.count) tracks)"
            self.pushPlaybackState()
        }
    }

    func chooseFolder() {
        pushSourceModalStatus()
        evaluateJS("openSourceModal();")
    }

    func loadSource(url: URL) {
        let bin = Self.resolveBinURL(from: url)
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: bin.path, isDirectory: &isDir), !isDir.boolValue {
            let discNumber = bin.lastPathComponent.uppercased().contains("CLAIRE") ? 2 : 1
            mountDiscImage(url: bin, discNumber: discNumber)
        } else {
            loadFolderDirectory(url: url)
        }
    }

    private func evaluateJS(_ script: String) {
        webView?.evaluateJavaScript(script, completionHandler: nil)
    }
}

extension RE2WebController: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard self.player === player else { return }
            if self.loopEnabled {
                self.player?.currentTime = self.currentLoopStartSeconds
                self.player?.play()
                self.startProgressTimer()
                self.pushPlaybackState()
            } else {
                self.playNext()
            }
        }
    }
}
