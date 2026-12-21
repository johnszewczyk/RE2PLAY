import SwiftUI
import WebKit
import AppKit

struct WebPlayerView: NSViewRepresentable {
    @ObservedObject var controller: RE2WebController

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let userContent = WKUserContentController()
        userContent.add(context.coordinator, name: "re2play")
        let defaults = UserDefaults.standard
        let theme = defaults.string(forKey: "re2TrialTheme") == "spc" ? "spc" : "original"
        let layout = ["listening", "playlist"].contains(defaults.string(forKey: "re2TrialLayout") ?? "") ? "playlist" : "full"
        let columns = defaults.object(forKey: "re2PlayPlaylistColumns") as? Bool ?? true
        let cursor = defaults.bool(forKey: "re2PlaySlidingCursor")
        let loop = defaults.object(forKey: "re2TrialLoop") as? Bool ?? true
        userContent.addUserScript(WKUserScript(
            source: "window.re2TrialAppearance = { theme: '\(theme)', layout: '\(layout)', loop: \(loop), cursor: \(cursor), columns: \(columns) };",
            injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController = userContent
        config.preferences.setValue(true, forKey: "developerExtrasEnabled")

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground") // Seamless obsidian background
        context.coordinator.webView = webView
        controller.webView = webView

        let html = WebContent.html()
        webView.loadHTMLString(html, baseURL: URL(string: "http://localhost/re2play/"))
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller)
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        weak var controller: RE2WebController?
        weak var webView: WKWebView?

        init(controller: RE2WebController) {
            self.controller = controller
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let dict = message.body as? [String: Any],
                  let action = dict["action"] as? String else { return }
            controller?.handleAction(action: action, payload: dict)
        }
    }
}

private struct TrialWindowMinimum: NSViewRepresentable {
    final class Anchor: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            DispatchQueue.main.async { [weak self, weak window] in
                guard let window, self?.window === window else { return }
                window.minSize = NSSize(width: 320, height: 320)
            }
        }
    }

    func makeNSView(context: Context) -> Anchor { Anchor() }
    func updateNSView(_ nsView: Anchor, context: Context) {}
}

private struct TrialOptionsCommands: Commands {
    @ObservedObject var controller: RE2WebController
    @AppStorage("re2TrialLoop") private var loop = true
    @Environment(\.openWindow) private var openWindow
    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Options…") { openWindow(id: "trial-options") }
                .keyboardShortcut(",", modifiers: .command)
        }
        CommandMenu("Playback") {
            Button("Play / Pause") { controller.handleAction(action: "togglePlayPause", payload: [:]) }
            Button("Stop") { controller.handleAction(action: "stopPlayback", payload: [:]) }
            Divider()
            Button("Previous Track") { controller.handleAction(action: "playPrev", payload: [:]) }
            Button("Next Track") { controller.handleAction(action: "playNext", payload: [:]) }
            Divider()
            Toggle("Loop", isOn: Binding(get: { loop }, set: {
                controller.handleAction(action: "setLoop", payload: ["enabled": $0])
            }))
        }
    }
}

private struct TrialOptionsView: View {
    @Environment(\.openWindow) private var openWindow
    @ObservedObject var controller: RE2WebController
    @AppStorage("re2TrialTheme") private var theme = "original"
    @AppStorage("re2TrialLayout") private var layout = "full"
    @AppStorage("re2PlayPlaylistColumns") private var columns = true
    @AppStorage("re2PlayReverb") private var reverb = true
    @AppStorage("re2PlaySlidingCursor") private var cursor = false
    @AppStorage("re2play_preview_declick") private var deClick = false

    var body: some View {
        Form {
            Picker("Theme", selection: $theme) {
                Text("Original").tag("original")
                Text("SPC Boy").tag("spc")
            }
            .onChange(of: theme) { value in
                controller.handleAction(action: "applyAppearance", payload: ["theme": value, "layout": layout])
            }
            Picker("Layout", selection: $layout) {
                Text("Full Studio").tag("full")
                Text("Playlist Mode").tag("playlist")
            }
            .onChange(of: layout) { value in
                controller.handleAction(action: "applyAppearance", payload: ["theme": theme, "layout": value])
            }
            Toggle("Multi-column Playlist", isOn: $columns)
                .onChange(of: columns) { value in
                    controller.handleAction(action: "setPlaylistColumns", payload: ["enabled": value])
                }
            Toggle("Synthesized BGM Reverb", isOn: $reverb)
                .onChange(of: reverb) { value in
                    controller.handleAction(action: "setReverb", payload: ["enabled": value])
                }
            Toggle("Sliding Cursor", isOn: $cursor)
                .onChange(of: cursor) { value in
                    controller.handleAction(action: "setSlidingCursor", payload: ["enabled": value])
                }
            Toggle("De-click loop seams", isOn: $deClick)
                .onChange(of: deClick) { value in
                    controller.handleAction(action: "setDeClick", payload: ["enabled": value])
                }
            Button("Performance…") { openWindow(id: "performance") }
            Text("Smooths up to 4 ms at each loop seam in playback. Exports are unchanged.")
                .foregroundStyle(.secondary)
                .font(.caption)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(width: 300, alignment: .leading)
    }
}

private struct RE2PlaybackTimeline: View {
    let observations: [RE2PerformanceDiagnostics.Observation]

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("Playback clock").font(.headline)
            Text("Player seconds per real second · 1× is expected")
                .foregroundStyle(.secondary)
            if observations.isEmpty {
                Text("Waiting for steady playback.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 85)
                    .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
            } else {
                HStack(spacing: 6) {
                    VStack {
                        Text("2×+")
                        Spacer(minLength: 0)
                        Text("1×")
                        Spacer(minLength: 0)
                        Text("0×")
                    }
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(.secondary)
                    Canvas { context, size in
                        let xInset: CGFloat = 5, yInset: CGFloat = 6
                        let width = max(0, size.width - 2 * xInset)
                        let height = max(0, size.height - 2 * yInset)
                        let first = observations.first?.uptime ?? 0
                        let last = observations.last?.uptime ?? first
                        let elapsed = max(1, last - first)
                        func y(_ rate: Double) -> CGFloat {
                            yInset + height * (1 - CGFloat(max(0, min(2, rate))) / 2)
                        }
                        for level in [0.0, 1.0, 2.0] {
                            var line = Path()
                            line.move(to: .init(x: xInset, y: y(level)))
                            line.addLine(to: .init(x: xInset + width, y: y(level)))
                            context.stroke(line, with: .color(.secondary.opacity(level == 1 ? 0.65 : 0.25)),
                                           style: StrokeStyle(lineWidth: 1, dash: level == 1 ? [3, 3] : []))
                        }

                        var prior: CGPoint?
                        for event in observations {
                            let x = xInset + width * CGFloat((event.uptime - first) / elapsed)
                            switch event.kind {
                            case .advancing(let rate):
                                let point = CGPoint(x: x, y: y(rate))
                                if let prior {
                                    var line = Path()
                                    line.move(to: prior); line.addLine(to: point)
                                    context.stroke(line, with: .color(.accentColor), lineWidth: 1.5)
                                }
                                context.fill(Path(ellipseIn: CGRect(x: point.x - 1.6, y: point.y - 1.6, width: 3.2, height: 3.2)), with: .color(.accentColor))
                                prior = point
                            case .stalled:
                                prior = nil
                                let square = CGRect(x: x - 2.25, y: y(0) - 2.25, width: 4.5, height: 4.5)
                                context.fill(Path(square), with: .color(.red))
                            case .delayed, .boundary:
                                prior = nil
                                let delayed = event.kind == .delayed
                                var mark = Path()
                                mark.move(to: .init(x: x, y: y(2))); mark.addLine(to: .init(x: x, y: y(0)))
                                context.stroke(mark, with: .color(delayed ? .orange : .secondary.opacity(0.75)),
                                               style: StrokeStyle(lineWidth: 1.3, dash: delayed ? [4, 2] : [1, 2]))
                            }
                        }
                    }
                    .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 6))
                    .accessibilityHidden(true)
                }
                .frame(height: 88)
                let seconds = (observations.last?.uptime ?? 0) - (observations.first?.uptime ?? 0)
                let stalls = observations.filter { $0.kind == .stalled }.count
                let delays = observations.filter { $0.kind == .delayed }.count
                let boundaries = observations.filter { $0.kind == .boundary }.count
                Text("\(observations.count) observations · \(Int(max(0, seconds).rounded())) s elapsed")
                    .foregroundStyle(.secondary)
                Text("■ No advance: \(stalls) · ┆ Delayed: \(delays) · ╎ Boundary: \(boundaries)")
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct RE2PerformanceView: View {
    @ObservedObject var monitor: RE2PerformanceMonitor

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Toggle("Collect performance diagnostics", isOn: Binding(
                    get: { monitor.snapshot != nil }, set: { monitor.setEnabled($0) }))
                Text("Off by default. Numbers are kept only in memory and cleared when you turn diagnostics off or close this window.")
                    .foregroundStyle(.secondary)
                Divider()
                metric("Audio-device underruns", "Unavailable")
                Text("macOS does not expose an underrun count through this audio player.")
                    .foregroundStyle(.secondary)
                if let data = monitor.snapshot {
                    RE2PlaybackTimeline(observations: data.timeline)
                    metric("Player-clock checks", String(data.clockChecks))
                    metric("Observed player-clock stalls", data.clockChecks == 0 ? "Not sampled" : String(data.renderClockStalls))
                    metric("Long observation gaps", String(data.longObservationGaps))
                    metric("Engine output format", data.output.map { "\(Int($0.sampleRate.rounded())) Hz · \($0.channels) ch" } ?? "Not sampled")
                    metric("Scheduled PCM", data.output.map { "\($0.queuedBuffers) buffers · \($0.scheduledFrames) frames" } ?? "Not sampled")
                    metric("Slowest playback preparation", data.maxPreparationSeconds.map {
                        String(format: "%.0f ms", $0 * 1000)
                    } ?? "Not sampled")
                    Text("A stall means the player’s frame clock stopped advancing during eligible checks. Delays over 2.5 s are counted separately as observation gaps, not audio faults. Start, pause, stop, seek, and planned endings are excluded.")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(18)
            .font(.system(size: 12))
        }
        .frame(minWidth: 300, idealWidth: 400, minHeight: 150, idealHeight: 465)
        .onDisappear { monitor.setEnabled(false) }
    }

    private func metric(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
            Spacer(minLength: 12)
            Text(value).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}

@main
struct RE2PLAYApp: App {
    @StateObject private var controller = RE2WebController()

    var body: some Scene {
        WindowGroup {
            WebPlayerView(controller: controller)
                .background(TrialWindowMinimum())
                .background(Color(red: 0.06, green: 0.06, blue: 0.07))
        }
        .commands { TrialOptionsCommands(controller: controller) }
        .windowStyle(.titleBar)
        .defaultSize(width: 960, height: 620)
        Window("Performance", id: "performance") {
            RE2PerformanceView(monitor: controller.performance)
        }
        .defaultSize(width: 420, height: 465)
        Window("Options", id: "trial-options") {
            TrialOptionsView(controller: controller)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}
