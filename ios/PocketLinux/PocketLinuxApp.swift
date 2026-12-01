import SwiftUI
import UIKit
import WebKit

final class PocketLinuxBundleScheme: NSObject, WKURLSchemeHandler {
    private let lock = NSLock()
    private var tasks: [ObjectIdentifier: Task<Void, Never>] = [:]

    private let linuxISOURL = URL(string: "https://mirror.slitaz.org/i486/cooking/iso/slitaz-core-i486-cooking.iso")!

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url, url.host == "app" else {
            urlSchemeTask.didFailWithError(URLError(.badURL))
            return
        }

        let taskID = ObjectIdentifier(urlSchemeTask as AnyObject)
        let task = Task { [weak self] in
            guard let self else { return }
            do {
                if url.path == "/assets/slitaz-core.iso" {
                    try await self.serveLinuxISO(urlSchemeTask)
                } else {
                    try self.serveBundledFile(url, task: urlSchemeTask)
                }
            } catch {
                urlSchemeTask.didFailWithError(error)
            }
            self.removeTask(taskID)
        }
        lock.lock()
        tasks[taskID] = task
        lock.unlock()
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        let taskID = ObjectIdentifier(urlSchemeTask as AnyObject)
        lock.lock()
        let task = tasks.removeValue(forKey: taskID)
        lock.unlock()
        task?.cancel()
    }

    private func removeTask(_ id: ObjectIdentifier) {
        lock.lock()
        tasks.removeValue(forKey: id)
        lock.unlock()
    }

    private func serveBundledFile(_ url: URL, task: WKURLSchemeTask) throws {
        let relativePath = String(url.path.dropFirst())
        let components = relativePath.split(separator: "/")
        guard !components.isEmpty, !components.contains(".."),
              let root = Bundle.main.resourceURL?.appendingPathComponent("www", isDirectory: true) else {
            throw URLError(.fileDoesNotExist)
        }
        let fileURL = components.reduce(root) { $0.appendingPathComponent(String($1)) }
        let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
        let mime = mimeType(for: fileURL)
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [
            "Content-Type": mime,
            "Content-Length": String(data.count),
            "Access-Control-Allow-Origin": "*"
        ])!
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    private func serveLinuxISO(_ task: WKURLSchemeTask) async throws {
        let manager = FileManager.default
        let supportRoot = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let cacheRoot = supportRoot.appendingPathComponent("PocketLinuxAssets", isDirectory: true)
        try manager.createDirectory(at: cacheRoot, withIntermediateDirectories: true)
        var directoryValues = URLResourceValues()
        directoryValues.isExcludedFromBackup = true
        var mutableCacheRoot = cacheRoot
        try? mutableCacheRoot.setResourceValues(directoryValues)
        let isoURL = cacheRoot.appendingPathComponent("slitaz-core-i486-cooking.iso")

        if !isValidISO(at: isoURL) {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 180
            configuration.timeoutIntervalForResource = 900
            let session = URLSession(configuration: configuration)
            defer { session.invalidateAndCancel() }

            let (temporaryURL, response) = try await session.download(from: linuxISOURL)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }
            guard isValidISO(at: temporaryURL) else {
                throw NSError(domain: "PocketLinux", code: 2, userInfo: [NSLocalizedDescriptionKey: "The downloaded SliTaz image failed ISO validation."])
            }
            try? manager.removeItem(at: isoURL)
            try manager.moveItem(at: temporaryURL, to: isoURL)
        }

        let attributes = try manager.attributesOfItem(atPath: isoURL.path)
        let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
        let requestURL = task.request.url ?? URL(string: "pocketlinux://app/assets/slitaz-core.iso")!
        let response = HTTPURLResponse(url: requestURL, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [
            "Content-Type": "application/octet-stream",
            "Content-Length": String(size),
            "Accept-Ranges": "bytes",
            "Access-Control-Allow-Origin": "*",
            "Cache-Control": "public, max-age=31536000"
        ])!
        task.didReceive(response)

        let handle = try FileHandle(forReadingFrom: isoURL)
        defer { try? handle.close() }
        while let chunk = try handle.read(upToCount: 256 * 1024), !chunk.isEmpty {
            try Task.checkCancellation()
            task.didReceive(chunk)
        }
        task.didFinish()
    }

    private func isValidISO(at url: URL) -> Bool {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? NSNumber, size.intValue > 40 * 1024 * 1024,
              let handle = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? handle.close() }
        do {
            try handle.seek(toOffset: 32769)
            return try handle.read(upToCount: 5) == Data("CD001".utf8)
        } catch {
            return false
        }
    }

    private func mimeType(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "html": return "text/html"
        case "js": return "application/javascript"
        case "css": return "text/css"
        case "wasm": return "application/wasm"
        case "iso", "img", "bin": return "application/octet-stream"
        case "json": return "application/json"
        case "svg": return "image/svg+xml"
        default: return "application/octet-stream"
        }
    }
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
