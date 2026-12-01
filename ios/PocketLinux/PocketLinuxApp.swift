import SwiftUI
import UIKit
import WebKit

@main
struct PocketLinuxApp: App {
    var body: some Scene {
        WindowGroup {
            PocketLinuxView()
                .ignoresSafeArea()
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
        }
    }
}

struct PocketLinuxView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.backgroundColor = UIColor(red: 8/255, green: 13/255, blue: 20/255, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.isOpaque = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        webView.allowsBackForwardNavigationGestures = false

        // Resolve the bundled entry point directly. A missing resource must show
        // a diagnostic screen instead of silently leaving the app black.
        let bundleRoot = Bundle.main.resourceURL
        let candidates = [
            bundleRoot?.appendingPathComponent("www", isDirectory: true).appendingPathComponent("index.html"),
            Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "www"),
            Bundle.main.url(forResource: "index", withExtension: "html")
        ].compactMap { $0 }

        if let entry = candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }) {
            let readRoot = entry.deletingLastPathComponent()
            webView.loadFileURL(entry, allowingReadAccessTo: readRoot)
        } else {
            let diagnostic = """
            <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
            <style>body{margin:0;background:#080d14;color:#edf3fa;font:16px -apple-system;padding:32px;display:grid;place-items:center;min-height:85vh}main{max-width:520px}h1{font-size:22px}p{color:#a9b8c9;line-height:1.6}</style>
            </head><body><main><h1>PocketLinux could not load its app files</h1>
            <p>The iOS app opened, but the bundled Linux interface (www/index.html) is missing. This is an app packaging issue, not a Linux boot issue. Rebuild and reinstall the latest IPA.</p></main></body></html>
            """
            webView.loadHTMLString(diagnostic, baseURL: Bundle.main.bundleURL)
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
