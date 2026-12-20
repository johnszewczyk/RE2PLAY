import SwiftUI
import WebKit
import AppKit

struct WebPlayerView: NSViewRepresentable {
    @ObservedObject var controller: RE2WebController

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let userContent = WKUserContentController()
        userContent.add(context.coordinator, name: "re2play")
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

@main
struct RE2PLAYApp: App {
    @StateObject private var controller = RE2WebController()

    var body: some Scene {
        WindowGroup {
            WebPlayerView(controller: controller)
                .frame(minWidth: 720, minHeight: 480)
                .background(Color(red: 0.06, green: 0.06, blue: 0.07))
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 960, height: 620)
    }
}
