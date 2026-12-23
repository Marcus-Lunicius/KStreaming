import SwiftUI
import WebKit
import AVFoundation
import Combine

@MainActor
final class GoogleSlidesManager: NSObject, ObservableObject, WKNavigationDelegate {
    @Published var isLoaded = false
    @Published var currentSlideIndex = 1
    @Published var errorMessage: String?

    let webView: WKWebView
    private var captureTimer: Timer?
    var onFrameCaptured: ((CVPixelBuffer) -> Void)?

    override init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        
        // 16:9 1080p virtual canvas for clean stream output
        let frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        self.webView = WKWebView(frame: frame, configuration: config)
        
        super.init()
        self.webView.navigationDelegate = self
        self.webView.isOpaque = true
        self.webView.backgroundColor = .black
    }

    /// Accepts either a standard sharing URL or a "Publish to the web" embed URL
    func loadPresentation(from rawURL: String) {
        errorMessage = nil
        isLoaded = false
        currentSlideIndex = 1

        guard let formattedURL = formatEmbedURL(from: rawURL) else {
            errorMessage = "Invalid Google Slides URL."
            return
        }

        webView.load(URLRequest(url: formattedURL))
    }

    private func formatEmbedURL(from input: String) -> URL? {
        // Converts standard edit/view links into clean presentation embed links
        // Example: https://google.com{ID}/edit -> .../embed?start=false&loop=false&rm=minimal
        if input.contains("/embed") {
            return URL(string: input)
        }
        if let range = input.range(of: "/d/") {
            let afterD = input[range.upperBound...]
            if let slashIndex = afterD.firstIndex(of: "/") {
                let presentationID = String(afterD[..<slashIndex])
                return URL(string: "https://google.com")
            }
        }
        return URL(string: input)
    }

    // MARK: - Slide Navigation via DOM Events

    func nextSlide() {
        let js = """
        document.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowRight', keyCode: 39, which: 39, bubbles: true }));
        """
        webView.evaluateJavaScript(js) { [weak self] _, error in
            if error == nil {
                Task { @MainActor in self?.currentSlideIndex += 1 }
            }
        }
    }

    func previousSlide() {
        guard currentSlideIndex > 1 else { return }
        let js = """
        document.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowLeft', keyCode: 37, which: 37, bubbles: true }));
        """
        webView.evaluateJavaScript(js) { [weak self] _, error in
            if error == nil {
                Task { @MainActor in self?.currentSlideIndex -= 1 }
            }
        }
    }

    // MARK: - Stream Frame Capture (30 FPS)

    func startCapturingFrames(fps: Double = 30.0) {
        stopCapturingFrames()
        captureTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / fps, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.captureCurrentSlideFrame()
            }
        }
    }

    func stopCapturingFrames() {
        captureTimer?.invalidate()
        captureTimer = nil
    }

    private func captureCurrentSlideFrame() {
        let config = WKSnapshotConfiguration()
        config.rect = CGRect(x: 0, y: 0, width: 1920, height: 1080)

        webView.takeSnapshot(with: config) { [weak self] image, _ in
            guard let image, let pixelBuffer = image.toCVPixelBuffer() else { return }
            self?.onFrameCaptured?(pixelBuffer)
        }
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoaded = true
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        errorMessage = error.localizedDescription
    }
}
