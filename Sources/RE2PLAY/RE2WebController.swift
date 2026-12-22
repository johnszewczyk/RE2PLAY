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
    var study: SUBStudy?
    var room: RoomMix?
    var baseName: String { url.deletingPathExtension().lastPathComponent }
    public var id: String { url.path + (room?.id ?? "") + (study.map { "#\($0.index)" } ?? "") }
    public var name: String { room?.id ?? (baseName + (study.map { "-S\($0.index + 1)" } ?? "")) }
    public var title: String {
        if let room { return room.title }
        if let study { return "\(baseName) · Sequence \(study.index + 1)" }
        return RE2TrackNames.title(for: name) ?? name
    }
    public var trackNumber: String {
        if let room { return room.id.hasPrefix("R") ? String(room.id.dropFirst().prefix(3)) : "—" }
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

@MainActor
final class RE2PerformanceMonitor: ObservableObject {
    @Published private(set) var snapshot: RE2PerformanceDiagnostics.Snapshot?
    private var probe = RE2PerformanceDiagnostics()
    var isEnabled: Bool { probe.isEnabled }
    var generation: UInt64 { probe.generation }

    func setEnabled(_ enabled: Bool) { probe.setEnabled(enabled); refresh() }
    func boundary() {
        guard probe.isEnabled else { return }
        probe.boundary(uptime: ProcessInfo.processInfo.systemUptime)
        refresh()
    }

    func tick(_ transport: RE2PlaybackTransport) {
        guard probe.isEnabled else { return }
        let clock = transport.performanceClock()
        probe.observe(uptime: ProcessInfo.processInfo.systemUptime, playerFrame: clock.frame, epoch: clock.epoch, sampleRate: clock.sampleRate)
        if let output = transport.performanceOutput() { probe.recordOutput(output) }
        refresh()
    }

    func recordPreparation(_ seconds: Double, generation: UInt64) {
        probe.recordPreparation(seconds, generation: generation)
        refresh()
    }

    private func refresh() {
        if snapshot != probe.snapshot { snapshot = probe.snapshot }
    }
}

@MainActor
final class RE2WebController: NSObject, ObservableObject {
    weak var webView: WKWebView?
    let performance = RE2PerformanceMonitor()

    private var root: URL
    private var library: [SequenceInfo] = []
    private var studyRows: [SequenceInfo]?
    private var studyWorker: Task<[SequenceInfo], Never>?
    private var sequences: [SequenceInfo] { studyRows ?? library }
    private func replaceLibrary(_ files: [SequenceInfo]) {
        studyWorker?.cancel()
        studyWorker = nil
        studyRows = nil
        library = files
    }

    private func setStudy(_ enabled: Bool, rooms: Bool = false) {
        studyWorker?.cancel()
        studyWorker = nil
        if !enabled {
            if studyRows != nil { switchView(to: nil) }
            return
        }
        let files = library, recordings = sapURLs
        evaluateJS("window.studyLoading(true);")
        let worker = Task.detached(priority: .userInitiated) {
            rooms ? RoomMix.rows(files: files, recordings: recordings) : SUBStudy.rows(files: files, recordings: recordings)
        }
        studyWorker = worker
        Task { [weak self] in
            let rows = await worker.value
            guard let self, !worker.isCancelled else { return }
            self.studyWorker = nil
            guard !rows.isEmpty else {
                self.evaluateJS("window.studyLoading(false); showToast('No compatible music found for this view.');")
                return
            }
            self.switchView(to: rows)
        }
    }

    private func switchView(to rows: [SequenceInfo]?) {
        clearTransport()
        playbackMode = .bgm
        inspectionGeneration += 1
        inspectionWorker?.cancel()
        studyRows = rows
        pushLibraryToWeb()
        pushPlaybackState()
    }
    private var sapURLs: [String: URL] = [:]

    private var player: RE2PlaybackTransport?
    private var progressTimer: Timer?
    private var playbackRequest = RE2PlaybackRequest()
    private var playbackWorker: Task<RenderedPreview, Error>?
    private var inspectionWorker: Task<BGMFile, Error>?
    private var inspectionGeneration = 0
    private var libraryGeneration = 0
    private var isExporting = false

    private var currentItem: SequenceInfo?
    private var playbackMode: PlaybackMode = .bgm
    private var loopEnabled = UserDefaults.standard.object(forKey: "re2TrialLoop") as? Bool ?? true
    private var deClickEnabled = UserDefaults.standard.bool(forKey: "re2play_preview_declick")
    private var reverbEnabled = UserDefaults.standard.object(forKey: "re2PlayReverb") as? Bool ?? true
    private var volume = Float(UserDefaults.standard.object(forKey: "re2PlayVolumePercent") as? Int ?? 80) / 100
    private var playbackStatus = "Stopped"
    private var isLoading = false

    private var eqGains = RE2Equalizer.normalizedGains(UserDefaults.standard.array(forKey: "re2play_eq_gains") as? [Double] ?? [])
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

    init(libraryRoot: URL) {
        root = libraryRoot
        super.init()
        scanAudioResources()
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
        replaceLibrary(result.sequences)
        sapURLs = result.sapURLs
    }

    private var playlistDurationTask: Task<Void, Never>?

    func pushLibraryToWeb() {
        let trackDicts: [[String: Any]] = sequences.map { item in
            let meta = RE2TrackNames.meta(for: item.baseName)
            let hasSAP = recording(for: item) != nil
            return [
                "name": item.name,
                "title": item.title,
                "source": item.baseName,
                "reference": item.study?.reference?.lastPathComponent ?? "",
                "room": item.room != nil,
                "study": item.room.map { $0.origin + " " + $0.recordings.keys.sorted().joined(separator: " ") } ?? item.study?.summary ?? "",
                "finding": item.study?.finding ?? "",
                "related": item.study?.related ?? "",
                "trackNumber": item.trackNumber,
                "isMain": item.isMain,
                "size": item.size,
                "location": item.room != nil ? "Room Mixer" : item.study == nil ? meta.location : "SUB study",
                "playlistLocation": meta.isSpecificLocation ? meta.location : "",
                "mood": meta.mood,
                "notes": item.room?.summary ?? item.study?.summary ?? meta.notes,
                "hasSAP": hasSAP
            ]
        }

        if let data = try? JSONSerialization.data(withJSONObject: trackDicts, options: []),
           let jsonStr = String(data: data, encoding: .utf8) {
            evaluateJS("window.setLibrary(\(jsonStr));")
            playlistDurationTask?.cancel()
            guard sequences.first?.room == nil else { return }
            let urls = sequences.map { ($0.name, $0.url, $0.study?.index) }
            let worker = Task.detached(priority: .utility) {
                var durations: [String: [String: Int]] = [:]
                for (name, url, index) in urls {
                    guard !Task.isCancelled else { return [:] as [String: [String: Int]] }
                    if let result = BGMParser.playlistDuration(url: url, sequenceIndex: index) {
                        durations[name] = ["seconds": result.seconds, "loop": result.loopBoundary ? 1 : 0]
                    }
                }
                return durations
            }
            playlistDurationTask = Task { [weak self] in
                let durations = await withTaskCancellationHandler(operation: { await worker.value }, onCancel: { worker.cancel() })
                guard !Task.isCancelled, let self,
                      let data = try? JSONSerialization.data(withJSONObject: durations),
                      let json = String(data: data, encoding: .utf8) else { return }
                self.evaluateJS("window.applyPlaylistDurations(\(json));")
            }
        }
    }

    private var sceneWorker: Task<SceneSet, Error>?
    private var scenePlayer: ScenePlayer?

    private func openScenes() {
        let rooms = studyRows?.compactMap(\.room).filter { SceneSet.rooms.contains($0.id) } ?? []
        guard rooms.count == SceneSet.rooms.count else {
            evaluateJS("window.sceneFailed('Load the complete opening rooms from a verified BGM folder.')")
            return
        }
        stopPlayback()
        let worker = Task.detached(priority: .userInitiated) {
            try SceneSet(rooms, automation: KendoAutomation.local())
        }
        sceneWorker = worker
        Task { [weak self] in
            let result = await worker.result
            guard let self, !worker.isCancelled else { return }
            self.sceneWorker = nil
            do {
                let set = try result.get()
                let json = String(decoding: try JSONEncoder().encode(set.cues), as: UTF8.self)
                let player = ScenePlayer(set)
                player.volume = self.volume
                self.scenePlayer = player
                self.evaluateJS("window.sceneReady(\(json), \(self.volume))")
            } catch {
                self.evaluateJS("window.sceneFailed('Could not prepare the scene audio. Check the BGM folder.')")
            }
        }
    }

    private func closeScenes() {
        guard sceneWorker != nil || scenePlayer != nil else { return }
        sceneWorker?.cancel()
        sceneWorker = nil
        scenePlayer?.stop()
        scenePlayer = nil
        evaluateJS("window.dismissScenes()")
    }

    func handleAction(action: String, payload: [String: Any]) {
        switch action {
        case "openScenes":
            openScenes()
        case "closeScenes":
            closeScenes()
        case "sceneChange":
            guard let room = payload["room"] as? Int, let cue = payload["cue"] as? Int,
                  let playing = payload["playing"] as? Bool else { return }
            do {
                try scenePlayer?.change(room, cue, overlay: payload["overlay"] as? Bool == true,
                                        playing: playing, replay: payload["replay"] as? Int ?? 0)
            } catch {
                evaluateJS("window.sceneFailed('Audio output unavailable. Check your output device and reopen Live Scenes.')")
            }
        case "sceneVolume":
            if let gain = payload["gain"] as? Double, gain.isFinite {
                scenePlayer?.volume = Float(min(1, max(0, gain)))
            }
        case "setPlaylistColumns":
            if let enabled = payload["enabled"] as? Bool {
                UserDefaults.standard.set(enabled, forKey: "re2PlayPlaylistColumns")
                evaluateJS("window.setPlaylistColumns(\(enabled));")
            }

        case "setSlidingCursor":
            if let enabled = payload["enabled"] as? Bool {
                UserDefaults.standard.set(enabled, forKey: "re2PlaySlidingCursor")
                evaluateJS("window.setSlidingCursor(\(enabled));")
            }

        case "applyAppearance":
            let theme = payload["theme"] as? String == "spc" ? "spc" : "original"
            let savedLayout = payload["layout"] as? String
            let layout = savedLayout == "playlist" || savedLayout == "listening" ? "playlist" : "full"
            evaluateJS("applyAppearance('\(theme)', '\(layout)');")

        case "saveAppearance":
            if let theme = payload["theme"] as? String, ["spc", "original"].contains(theme) {
                UserDefaults.standard.set(theme, forKey: "re2TrialTheme")
            }
            if let layout = payload["layout"] as? String, ["full", "playlist"].contains(layout) {
                UserDefaults.standard.set(layout, forKey: "re2TrialLayout")
            }

        case "setRooms":
            if let enabled = payload["enabled"] as? Bool { setStudy(enabled, rooms: true) }
        case "mix":
            guard let name = payload["name"] as? String,
                  let index = studyRows?.firstIndex(where: { $0.name == name }),
                  var item = studyRows?[index], var room = item.room, room.change(payload) else { return }
            item.room = room
            studyRows?[index] = item
            inspectTrack(name: name)
            if currentItem?.name == name {
                let changedReference = currentItem?.room?.reference != room.reference
                let changedLayers = currentItem?.room?.layers != room.layers
                currentItem = item
                if playbackMode == .bgm && !room.audible { stopPlayback() }
                else if playbackMode == .sap ? changedReference : changedLayers { rebuildPreview() }
            }

        case "setStudy":
            if let enabled = payload["enabled"] as? Bool { setStudy(enabled) }

        case "ready":
            pushLibraryToWeb()
            pushSourceModalStatus()
            pushPlaybackState()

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
                guard newMode != playbackMode else { return }
                if newMode == .sap, let item = currentItem, player != nil || isLoading,
                   recording(for: item) == nil {
                    evaluateJS("showToast('No SAP for the current cue. Playback unchanged.');")
                    pushPlaybackState()
                    return
                }
                playbackMode = newMode
                rebuildPreview()
            }

        case "setLoop":
            if let enabled = payload["enabled"] as? Bool {
                loopEnabled = enabled
                UserDefaults.standard.set(enabled, forKey: "re2TrialLoop")
                if let player {
                    do { try player.setLoop(activeLoopRange(enabled: enabled), deClick: deClickEnabled) }
                    catch { stopPlayback(); playbackStatus = "Loop change failed: \(error.localizedDescription)" }
                }
                pushPlaybackState()
            }

        case "setDeClick":
            if let enabled = payload["enabled"] as? Bool {
                deClickEnabled = enabled
                UserDefaults.standard.set(enabled, forKey: "re2play_preview_declick")
                if let player, loopEnabled {
                    do { try player.setLoop(activeLoopRange(enabled: true), deClick: enabled) }
                    catch { stopPlayback(); playbackStatus = "De-click change failed: \(error.localizedDescription)" }
                }
                pushPlaybackState()
            }

        case "setEQ":
            let oldGains = effectiveGains
            if let gains = payload["gains"] as? [Double] {
                self.eqGains = RE2Equalizer.normalizedGains(gains)
                UserDefaults.standard.set(self.eqGains, forKey: "re2play_eq_gains")
            }
            if let en = payload["enabled"] as? Bool {
                self.eqEnabled = en
                UserDefaults.standard.set(en, forKey: "re2play_eq_enabled")
            }

            if oldGains != effectiveGains { refreshEQ() }

        case "setReverb":
            if let enabled = payload["enabled"] as? Bool {
                let changed = reverbEnabled != enabled
                reverbEnabled = enabled
                UserDefaults.standard.set(enabled, forKey: "re2PlayReverb")
                if changed && playbackMode == .bgm { rebuildPreview() }
                else { pushPlaybackState() }
            }

        case "setVolume":
            if let vol = payload["volume"] as? Double, vol.isFinite {
                let percent = Int((max(0, min(1, vol)) * 20).rounded()) * 5
                volume = Float(percent) / 100
                UserDefaults.standard.set(percent, forKey: "re2PlayVolumePercent")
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
            if studyRows == nil { batchExportAll() }

        default:
            break
        }
    }

    private func inspectTrack(name: String) {
        guard let item = sequences.first(where: { $0.name == name }) else { return }
        if let room = item.room {
            var view = room.web
            if let match = RoomMatch.table[room.reference],
               let target = sequences.first(where: { $0.name == match.room })?.room,
               let preset = match.resolve(target, sap: room.reference) {
                view["match"] = ["name": target.id, "label": match.label, "preset": preset,
                                 "score": match.score, "current": match.key == room.stateKey]
            }
            if let data = try? JSONSerialization.data(withJSONObject: view),
               let json = String(data: data, encoding: .utf8) {
                evaluateJS("window.showMix(\(json));")
            }
        }
        inspectionGeneration += 1
        let generation = inspectionGeneration
        inspectionWorker?.cancel()
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            return try item.playbackFile()
        }
        inspectionWorker = worker
        Task { [weak self] in
            let parsed = try? await worker.value
            guard let self, self.inspectionGeneration == generation else { return }
            self.inspectionWorker = nil
            guard let parsed, let first = parsed.primarySequence else {
                self.evaluateJS("showToast('Sequence details unavailable for this cue.');")
                return
            }
            var dict: [String: Any] = [
                "name": item.name,
                "sequenceCount": item.room.map { $0.focus.channel == 0 ? 1 : 2 } ?? item.study?.count ?? parsed.sequences.count,
                "sequenceNumber": (item.room?.focus.index ?? item.study?.index ?? -1) + 1,
                "missingNotes": parsed.missingProgramNotes,
                "noteCount": first.noteCount,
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

    private var unfilteredSamples: [Int16] = []
    private var eqWorker: Task<[Int16], Never>?
    private var pendingTime: TimeInterval = 0
    private var pendingAutoplay = true

    private var effectiveGains: [Double] { eqEnabled ? eqGains : [] }

    // Refilter from the same dry (pre-EQ) PCM. Keep the old transport running
    // until the newest edit is ready, then swap at the actual playback frame.
    private func refreshEQ() {
        eqWorker?.cancel()
        guard let player, !unfilteredSamples.isEmpty else { return }
        let source = unfilteredSamples, rate = activeSampleRate, channels = activeChannels
        let gains = effectiveGains
        let worker = Task.detached(priority: .userInitiated) {
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard !Task.isCancelled else { return source }
            return RE2Equalizer.filter(samples: source, sampleRate: rate, channels: channels, gains: gains)
        }
        eqWorker = worker
        Task { [weak self, weak player] in
            let samples = await worker.value
            guard let self, let player, !worker.isCancelled, self.player === player else { return }
            self.eqWorker = nil
            do {
                try player.replaceSamples(samples)
                self.activeSamples = samples
                self.performance.boundary()
            } catch {
                self.stopPlayback()
                self.playbackStatus = "EQ update failed: \(error.localizedDescription)"
            }
            self.pushPlaybackState()
        }
    }

    private func rebuildPreview() {
        if let item = currentItem, player != nil || isLoading {
            play(item: item, resumeTime: player?.currentTime ?? pendingTime,
                 autoplay: player?.isPlaying ?? pendingAutoplay)
        } else {
            pushPlaybackState()
        }
    }

    private var indexedLoop: Range<Int>?

    private func activeLoopRange(enabled: Bool) -> Range<Int>? {
        guard enabled, activeChannels > 0, !activeSamples.isEmpty else { return nil }
        return indexedLoop ?? (0..<(activeSamples.count / activeChannels))
    }

    private func recording(for item: SequenceInfo) -> URL? {
        item.recording(in: sapURLs)
    }

    func play(item: SequenceInfo, resumeTime: TimeInterval = 0, autoplay: Bool = true) {

        if playbackMode == .bgm && item.room?.audible == false {
            evaluateJS("showToast('This snapshot is silent. Enable a layer and raise its levels.');")
            return
        }
        let mode = playbackMode
        let reverb = reverbEnabled
        let gains = effectiveGains
        let sap = recording(for: item)
        guard mode == .bgm || sap != nil else {
            evaluateJS("showToast('No SAP for this cue. Select Synthesized BGM.');")
            pushPlaybackState()
            return
        }
        clearTransport()
        currentItem = item
        pendingTime = resumeTime
        pendingAutoplay = autoplay
        isLoading = true
        playbackStatus = mode == .bgm ? "Synthesizing \(item.name)…" : "Decoding \(item.name)…"
        pushPlaybackState()
        let request = playbackRequest.begin()
        let performanceStart = performance.isEnabled
            ? (uptime: ProcessInfo.processInfo.systemUptime, generation: performance.generation)
            : nil

        let worker = Task.detached(priority: .userInitiated) { () throws -> RenderedPreview in
            let source = try RE2Render.load(item: item, sap: sap, mode: mode, reverb: reverb, loopCount: 1)
            let samples = RE2Equalizer.filter(samples: source.samples, sampleRate: source.sampleRate,
                                              channels: source.channels, gains: gains)
            try Task.checkCancellation()
            return RenderedPreview(source: source, samples: samples)
        }
        playbackWorker = worker

        Task { [weak self] in
            do {
                let preview = try await worker.value
                guard let self, self.playbackRequest.current(request) else { return }
                self.activeSamples = preview.samples
                self.unfilteredSamples = preview.source.samples
                self.activeChannels = preview.source.channels
                self.activeSampleRate = preview.source.sampleRate
                self.indexedLoop = preview.source.nativeLoop
                let range = self.activeLoopRange(enabled: self.loopEnabled)
                let newPlayer = try RE2PlaybackTransport(
                    samples: preview.samples, channels: preview.source.channels, sampleRate: preview.source.sampleRate, loop: range, deClick: self.deClickEnabled
                ) { [weak self] in
                    guard let self, self.playbackRequest.current(request) else { return }
                    self.playNext()
                }
                newPlayer.volume = self.volume
                if resumeTime > 0 {
                    if item.study != nil || item.room != nil, let loop = preview.source.nativeLoop, self.loopEnabled,
                       resumeTime >= Double(loop.upperBound) / Double(preview.source.sampleRate) {
                        // A long SAP can continue well past the first BGM loop return.
                        let rate = Double(preview.source.sampleRate)
                        let frame = Int((resumeTime * rate).rounded())
                        let wrapped = loop.lowerBound + (frame - loop.lowerBound) % loop.count
                        try newPlayer.seek(to: Double(wrapped) / rate)
                    } else if resumeTime < newPlayer.duration {
                        try newPlayer.seek(to: resumeTime)
                    }
                }
                if autoplay { try newPlayer.play() }
                self.player = newPlayer
                self.playbackWorker = nil
                self.isLoading = false
                self.playbackStatus = autoplay ? "Playing" : "Paused"
                if gains != self.effectiveGains { self.refreshEQ() }
                if let measurement = performanceStart, self.performance.isEnabled {
                    self.performance.recordPreparation(ProcessInfo.processInfo.systemUptime - measurement.uptime,
                                                       generation: measurement.generation)
                }
                if autoplay { self.startProgressTimer() }
                self.pushPlaybackState()
            } catch {
                guard let self, self.playbackRequest.current(request) else { return }
                self.clearTransport()
                let prefix = mode == .bgm ? "Synthesis failed" : "SAP decode failed"
                self.playbackStatus = "\(prefix): \(error.localizedDescription)"
                self.pushPlaybackState()
            }
        }
    }

    func togglePlayPause() {
        if scenePlayer != nil || sceneWorker != nil { evaluateJS("window.toggleScene()"); return }
        if isLoading { stopPlayback(); return }
        guard let p = player else {
            if let curr = currentItem {
                play(item: curr)
            } else {
                playNext()
            }
            return
        }
        if p.isPlaying {
            p.pause()
            playbackStatus = "Paused"
            stopProgressTimer()
        } else {
            do {
                try p.play()
                playbackStatus = "Playing"
                startProgressTimer()
            } catch { playbackStatus = "Could not resume: \(error.localizedDescription)" }
        }
        pushPlaybackState()
    }

    func stopPlayback() {
        clearTransport()
        pushPlaybackState()
    }

    private func clearTransport() {
        closeScenes()
        eqWorker?.cancel()
        eqWorker = nil
        unfilteredSamples = []
        currentItem = nil
        playbackRequest.invalidate()
        playbackWorker?.cancel()
        playbackWorker = nil
        player?.stop()
        player = nil
        isLoading = false
        activeSamples = []
        indexedLoop = nil
        playbackStatus = "Stopped"
        stopProgressTimer()
    }

    func playNext() { advance(by: 1) }
    func playPrevious() { advance(by: -1) }

    private func advance(by step: Int) {
        let queue = sequences.filter {
            playbackMode == .sap ? recording(for: $0) != nil : $0.room?.audible != false
        }
        guard !queue.isEmpty else {
            playbackStatus = playbackMode == .sap ? "No SAP recordings in this source" : "No active layers"
            pushPlaybackState()
            return
        }
        let index = currentItem.flatMap { queue.firstIndex(of: $0) } ?? (step > 0 ? -1 : 0)
        play(item: queue[(index + step + queue.count) % queue.count])
    }

    func seek(to time: TimeInterval) {
        do { try player?.seek(to: time) }
        catch { playbackStatus = "Could not seek: \(error.localizedDescription)" }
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

                let frameIndex = Int(p.currentTime * Double(self.activeSampleRate))
                let bands = AudioSpectrumAnalyzer.analyze(
                    samples: self.activeSamples,
                    sampleIndex: frameIndex,
                    channels: self.activeChannels,
                    sampleRate: self.activeSampleRate
                )
                let wavePoints = self.extractWaveformSlice(frameIndex: frameIndex, count: 64)

                let jsonBands = "[" + bands.map { String(format: "%.3f", $0) }.joined(separator: ",") + "]"
                let jsonWave = "[" + wavePoints.map { String(format: "%.3f", $0) }.joined(separator: ",") + "]"
                self.evaluateJS("window.updateVisualizerData(\(jsonBands), \(jsonWave));")

                self.progressTickCount += 1
                if self.performance.isEnabled && self.progressTickCount % 30 == 0 {
                    self.performance.tick(p)
                }
                if self.progressTickCount % 3 == 0 {
                    // Only the clock changes on a regular tick. Do not repaint controls while dragging.
                    self.evaluateJS("window.syncPlaybackClock(\(p.currentTime));")
                }
            }
        }
        progressTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func stopProgressTimer() {
        performance.boundary()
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
        let loop = activeLoopRange(enabled: loopEnabled)
        let rate = Double(max(1, activeSampleRate))

        let state: [String: Any] = [
            "isPlaying": isP,
            "isLoading": isLoading,
            "currentTime": curT,
            "duration": dur,
            "sampleRate": player == nil ? 0 : activeSampleRate,
            "channels": player == nil ? 0 : activeChannels,
            "trackName": trackName,
            "mode": modeStr,
            "playbackStatus": playbackStatus,
            "loopEnabled": loopEnabled,
            "reverbEnabled": reverbEnabled,
            "volumePercent": Int((volume * 100).rounded()),
            "loopStart": Double(loop?.lowerBound ?? 0) / rate,
            "loopEnd": Double(loop?.upperBound ?? 0) / rate,
            "loopKind": indexedLoop == nil ? "track" : "marked",
            "deClickEnabled": deClickEnabled,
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
        let meta = RE2TrackNames.meta(for: item.baseName)
        let flacMeta = FLACMetadata(
            title: item.title,
            trackNumber: item.trackNumber,
            comment: (item.room.map { $0.exportDescription + " • " } ?? "") + (item.study.map { $0.summary + " • " } ?? "") + ((mode == .bgm)
                ? "Engine: SPU Synthesizer (pQES/VAB) • 44.1kHz 16-Bit Stereo • RE2PLAY (Flat EQ)"
                : "Engine: SAP recording (MS-ADPCM) • RE2PLAY (Flat EQ)"),
            location: item.room != nil ? "Room Mixer" : item.study == nil ? meta.location : "SUB study",
            mood: item.study == nil ? meta.mood : "",
            notes: item.room?.summary ?? item.study?.summary ?? meta.notes
        )
        let wav = FileManager.default.temporaryDirectory.appendingPathComponent("re2play-export-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: wav) }
        let pcm = try RE2Render.load(item: item, sap: sap, mode: mode, reverb: reverb, loopCount: loopCount)
        // Export stays flat and does not alter playback settings.
        try RE2SAPDecoder.writeWAV(samples: pcm.samples, channels: pcm.channels, sampleRate: pcm.sampleRate, to: wav)
        try FLACExporter.encode(wavURL: wav, destinationURL: destination, metadata: flacMeta)
    }

    func exportTrack(item: SequenceInfo) {
        guard !isExporting, playbackMode == .bgm || recording(for: item) != nil else { return }
        let panel = NSSavePanel()
        panel.title = "Export Track to FLAC"
        panel.nameFieldStringValue = "\(item.name) - \(item.title.replacingOccurrences(of: "/", with: "-")).flac"
        panel.allowedContentTypes = [UTType(filenameExtension: "flac") ?? .audio]

        guard panel.runModal() == .OK, let destination = panel.url else { return }
        let mode = playbackMode
        let reverb = reverbEnabled
        let loopCount = loopEnabled ? 2 : 1
        let sap = recording(for: item)
        isExporting = true
        playbackStatus = "Exporting \(item.name) to FLAC…"
        pushPlaybackState()
        Task { [weak self] in
            let worker = Task.detached(priority: .utility) {
                try Self.renderFLAC(item: item, sap: sap, mode: mode, reverb: reverb,
                                    loopCount: loopCount, destination: destination)
            }
            do {
                try await worker.value
                self?.playbackStatus = "Exported to \(destination.lastPathComponent) [FLAC • Flat EQ]"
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
        playbackStatus = "Batch exporting all tracks to FLAC…"
        pushPlaybackState()
        Task { [weak self] in
            guard let self else { return }
            var exported = 0
            for (index, item) in tracks.enumerated() {
                let title = item.title.replacingOccurrences(of: "/", with: "-")
                let dest = folder.appendingPathComponent("\(item.name) - \(title).flac")
                // Batch export has no per-file overwrite confirmation.
                guard !FileManager.default.fileExists(atPath: dest.path) else { continue }
                let sap = item.recording(in: sources)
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
            "trackCount": library.count,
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
                self.inspectionGeneration += 1
                self.inspectionWorker?.cancel()
                self.inspectionWorker = nil
                self.root = cacheDir
                self.replaceLibrary(catalog.sequences)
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
            self.inspectionGeneration += 1
            self.inspectionWorker?.cancel()
            self.inspectionWorker = nil
            self.root = targetURL
            self.replaceLibrary(catalog.sequences)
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
