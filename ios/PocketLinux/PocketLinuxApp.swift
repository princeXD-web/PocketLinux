import SwiftUI
import UIKit
import WebKit

final class PocketLinuxBundleScheme: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url,
              url.host == "app" else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }

        let relativePath = String(url.path.dropFirst())
        let components = relativePath.split(separator: "/")
        guard !components.isEmpty,
              !components.contains(".."),
              let root = Bundle.main.resourceURL?.appendingPathComponent("www", isDirectory: true) else {
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }

        let fileURL = components.reduce(root) { partial, component in
            partial.appendingPathComponent(String(component))
        }

        do {
            let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
            let mimeType: String
            switch fileURL.pathExtension.lowercased() {
            case "html": mimeType = "text/html"
            case "js": mimeType = "application/javascript"
            case "css": mimeType = "text/css"
            case "wasm": mimeType = "application/wasm"
            case "iso", "img", "bin": mimeType = "application/octet-stream"
            case "json": mimeType = "application/json"
            case "svg": mimeType = "image/svg+xml"
            default: mimeType = "application/octet-stream"
            }
            // Fetch() requires a successful HTTP-style status. A plain URLResponse
            // on a custom WKURLSchemeHandler URL is exposed to JavaScript as status 0,
            // which makes response.ok false even when the bundled file exists.
            guard let response = HTTPURLResponse(
                url: url,
                statusCode: 200,
                httpVersion: "HTTP/1.1",
                headerFields: [
                    "Content-Type": mimeType,
                    "Content-Length": String(data.count),
                    "Access-Control-Allow-Origin": "*",
                    "Cache-Control": "public, max-age=31536000"
                ]
            ) else {
                throw URLError(.cannotParseResponse)
            }
            urlSchemeTask.didReceive(response)
            urlSchemeTask.didReceive(data)
            urlSchemeTask.didFinish()
        } catch {
            urlSchemeTask.didFailWithError(error)
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}
}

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
        configuration.setURLSchemeHandler(PocketLinuxBundleScheme(), forURLScheme: "pocketlinux")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.backgroundColor = UIColor(red: 8/255, green: 13/255, blue: 20/255, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.isOpaque = true
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        webView.allowsBackForwardNavigationGestures = false

        if let entry = URL(string: "pocketlinux://app/index.html") {
            webView.load(URLRequest(url: entry, cachePolicy: .reloadIgnoringLocalCacheData))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
