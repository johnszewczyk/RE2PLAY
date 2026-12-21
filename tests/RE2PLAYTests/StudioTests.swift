import XCTest
import WebKit
@testable import RE2PLAY

final class StudioTests: XCTestCase {
    func testFlagByteIsNotAudio() throws {
        let wave = try RE2VABDecoder.decodeSPUWaveform([0, 7] + Array(repeating: 0, count: 14))
        XCTAssertEqual(wave.samples, Array(repeating: 0, count: 28))
        XCTAssertTrue(wave.isLooping)
        XCTAssertEqual(wave.loopEnd, 28)
    }

    func testLocalBankCoverage() throws {
        guard let dir = ProcessInfo.processInfo.environment["RE2PLAY_TEST_BGM_DIR"] else {
            throw XCTSkip("Requires the clean PC audio collection")
        }
        let root = URL(fileURLWithPath: dir)
        let catalog = RE2AudioLibrary.scan(at: root)
        let item = try XCTUnwrap(catalog.sequences.first { $0.name == "SUB_00" })
        let file = try BGMParser.parse(url: item.url)
        XCTAssertEqual(file.missingProgramNotes, 93)
        XCTAssertEqual(file.primarySequence?.noteCount, 93)
        XCTAssertThrowsError(try RE2Render.load(item: item, sap: catalog.sapURLs["SUB00"],
                                              mode: .bgm, reverb: false, loopCount: 1))
        let secure = try BGMParser.parse(url: root.appendingPathComponent("MAIN0C.BGM"))
        XCTAssertEqual(secure.missingProgramNotes, 0)
    }

    func testRejectsTruncatedSequence() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("pQES".utf8).write(to: url)
        XCTAssertThrowsError(try BGMParser.parse(url: url))
    }

    func testMalformedSAPAndMonoBlock() throws {
        var data = Data(repeating: 0, count: 8)
        data.append(contentsOf: "RIFF".utf8)
        data.append(contentsOf: [44, 0, 0, 0])
        data.append(contentsOf: "WAVEfmt ".utf8)
        data.append(contentsOf: [16,0,0,0, 2,0, 1,0, 34,86,0,0, 0,0,0,0, 8,0, 4,0])
        data.append(contentsOf: "data".utf8)
        data.append(contentsOf: [8,0,0,0, 0,16,0, 8,0, 4,0, 0x1f])
        XCTAssertEqual(try RE2SAPDecoder.decode(data: data).samples, [4,8,24,8])
        for (index, value) in [(52,255), (40,1), (20,0)] {
            var bad = data
            bad[index] = UInt8(value)
            XCTAssertThrowsError(try RE2SAPDecoder.decode(data: bad))
        }
        XCTAssertThrowsError(try RE2SAPDecoder.decode(data: data.dropLast()))
    }

    @MainActor
    func testPausedSampleSwapKeepsSeekAndLoop() throws {
        let player = try RE2PlaybackTransport(samples: [1,1,2,2,3,3,4,4], channels: 2, sampleRate: 44100,
                                              loop: 1..<4, offline: true) { XCTFail() }
        defer { player.stop() }
        try player.seek(to: 2.0 / 44100)
        try player.replaceSamples([10,10,20,20,30,30,40,40])
        XCTAssertFalse(player.isPlaying)
        XCTAssertThrowsError(try player.replaceSamples([1]))
        try player.play()
        XCTAssertEqual(try player.renderOffline(frames: 5), [30,40,20,30,40].map { Float($0) / 32768 })
    }

    @MainActor
    func testStudioAndPlaylistInWebKit() async throws {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 960, height: 620), configuration: config)
        view.loadHTMLString(WebContent.html(), baseURL: nil)
        try await waitFor(view, "typeof window.setLibrary === 'function' && document.readyState === 'complete'")
        let checks = try await view.evaluateJavaScript(#"""
        (() => {
          const messages = [];
          send = (action, data) => messages.push(action);
          setLibrary([{name:'MAIN05',title:'Hall',trackNumber:'05',size:100,hasSAP:true,isMain:true},
                      {name:'MAIN09',title:'Other',trackNumber:'09',size:100,hasSAP:false,isMain:true}]);
          const result = [];
          const by = id => document.getElementById(id);
          for (const theme of ['original','spc']) for (const layout of ['full','playlist']) {
            applyAppearance(theme, layout);
            const rows = document.querySelectorAll('.track-row');
            rows[0].dispatchEvent(new KeyboardEvent('keydown',{code:'Enter',bubbles:true}));
            result.push(rows.length === 2 && messages.at(-1) === 'play');
          }
          applyAppearance('original','full');
          updatePlaybackState({isPlaying:false,isLoading:false,mode:'sap',trackName:'MAIN05',
            sampleRate:22050,channels:1,currentTime:3,duration:17,playbackStatus:'Paused'});
          result.push(by('cardFormat').textContent.includes('mono'),by('reverbToggle').disabled);
          by('inspectPlay').click();
          result.push(messages.at(-1)==='togglePlayPause');
          document.querySelectorAll('.track-row')[1].click();
          result.push(by('inspectPlay').disabled,by('exportButton').disabled,by('nowTitle').textContent==='Hall');
          setBGMInfo({name:'MAIN05',bpm:111,duration:20});
          result.push(by('cardBpm').textContent==='—');
          by('inspectPlaying').click();
          by('stopButton').click();
          result.push(messages.at(-1)==='stopPlayback');
          updatePlaybackState({mode:'bgm',trackName:'',duration:0,isPlaying:false,playbackStatus:'Stopped'});
          result.push(by('scrubber').disabled,by('nowTitle').textContent==='No track');
          return result;
        })()
        """#)
        XCTAssertEqual(checks as? [Bool], Array(repeating: true, count: 14))
        view.frame = CGRect(x: 0, y: 0, width: 320, height: 320)
        let fits = try await view.evaluateJavaScript("""
          [...document.querySelectorAll('footer button, #scrubber')].every(el => {
            const rect = el.getBoundingClientRect();
            return rect.width > 0 && rect.left >= 0 && rect.right <= innerWidth && rect.bottom <= innerHeight;
          })
          """)
        XCTAssertEqual(fits as? Bool, true)
        guard let directory = ProcessInfo.processInfo.environment["RE2PLAY_TEST_BGM_DIR"] else { return }
        let root = URL(fileURLWithPath: directory)
        let item = try XCTUnwrap(RE2AudioLibrary.scan(at: root).sequences.first { $0.name == "MAIN0C" })
        let controller = RE2WebController(libraryRoot: root)
        controller.webView = view
        controller.pushLibraryToWeb()
        controller.play(item: item, resumeTime: 3, autoplay: false)
        try await waitFor(view, "lastPlaybackSync.duration > 0 && !isPlaying && lastPlaybackSync.time === 3")
        controller.handleAction(action: "setMode", payload: ["mode":"sap"])
        try await waitFor(view, "currentMode === 'sap' && !isPlaying && lastPlaybackSync.time === 3 && cardFormat.textContent.includes('22.05')")
        controller.stopPlayback()
        try await waitFor(view, "currentTrack === null && scrubber.disabled")
        controller.handleAction(action: "setStudy", payload: ["enabled": true])
        try await waitFor(view, "tracks.length === 78 && selectedTrack.name === 'SUB_00-S1' && !subStudy.disabled")
        let study = try await view.evaluateJavaScript("""
          trackNotes.textContent.includes('MAIN01.BGM') && trackNotes.textContent.includes('SUB00.SAP')
            && subStudy.getAttribute('aria-pressed') === 'true'
            && tracks.filter(t => t.source === 'SUB_0F').length === 2
          """)
        XCTAssertEqual(study as? Bool, true)
        let companion = try await view.evaluateJavaScript("""
          selectTrack(tracks.find(t => t.name === 'SUB_1D-S1'));
          document.getElementById('relatedCue').click();
          selectedTrack.name
          """)
        XCTAssertEqual(companion as? String, "SUB_36-S1")
        view.frame = CGRect(x: 0, y: 0, width: 960, height: 640)
        _ = try await view.evaluateJavaScript("applyAppearance('original','full')")
        controller.handleAction(action: "setRooms", payload: ["enabled": true])
        try await waitFor(view, "tracks.some(t => t.name==='R101-41C0')")
        _ = try await view.evaluateJavaScript("selectTrack(tracks.find(t => t.name==='R101-41C0'))")
        controller.handleAction(action:"inspectTrack",payload:["name":"R101-41C0"])
        try await waitFor(view, "roomPanel.textContent.includes('Bank 5 · MAIN01') && mixReference.value==='SUB00'")
        _ = try await view.evaluateJavaScript("liveScenes.click()")
        controller.handleAction(action:"openScenes",payload:[:])
        try await waitFor(view,"scenes.open && !sceneBody.hidden && sceneLevels.textContent.includes('Silent entry')")
        let transitions = try await view.evaluateJavaScript("""
          (() => {
            sceneEvents.children[2].click();
            sceneCuts.children[3].click();
            if (!sceneLevels.textContent.includes('SUB_00')) return false;
            sceneTour.click();
            if (scenePlay.textContent!=='Pause') return false;
            sceneCuts.children[8].click();
            if (sceneTour.textContent!=='Start tour' || !sceneLevels.textContent.includes('40/64')) return false;
            sceneRooms.children[2].click();
            sceneCuts.children[5].click();
            sceneClose.click();
            return !scenes.open && sceneLevels.textContent.includes('60/64');
          })()
          """)
        XCTAssertEqual(transitions as? Bool,true)
        controller.handleAction(action:"closeScenes",payload:[:])
        let edit = try await view.evaluateJavaScript("""
          (() => { let message; send = (act,data) => message=data;
            layer1p6volume.value=48;layer1p6volume.dispatchEvent(new Event('change'));return message; })()
          """)
        controller.handleAction(action:"mix",payload:try XCTUnwrap(edit as? [String:Any]))
        try await waitFor(view,"trackNotes.textContent.includes('Edited') && layer1p6volume.value==='48'")
        controller.handleAction(action:"mix",payload:["name":"R101-41C0","preset":-1])
        try await waitFor(view,"roomPanel.textContent.includes('Silent snapshot') && inspectPlay.disabled")
        controller.handleAction(action: "setRooms", payload: ["enabled": false])
        try await waitFor(view, "tracks.length === 116 && subStudy.getAttribute('aria-pressed') === 'false'")
    }

    @MainActor
    private func waitFor(_ view: WKWebView, _ expression: String) async throws {
        for _ in 0..<200 {
            if try await view.evaluateJavaScript(expression) as? Bool == true { return }
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTFail("Timeout waiting for \(expression)")
    }
}
