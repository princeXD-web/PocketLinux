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
        webView.isOpaque = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        webView.allowsBackForwardNavigationGestures = false

        if let webRoot = Bundle.main.resourceURL?.appendingPathComponent("www", isDirectory: true),
           let entry = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "www") {
            webView.loadFileURL(entry, allowingReadAccessTo: webRoot)
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
