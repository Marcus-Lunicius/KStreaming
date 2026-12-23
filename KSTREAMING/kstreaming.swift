import SwiftUI
import WebKit
import AVFoundation
import CoreVideo
import Combine
import UIKit

// MARK: - Module Metadata

public enum KStreamingModule {
    public static let name = "KStreaming"
    public static let version = "1.0.0"
}

// MARK: - Google Slides Manager

@MainActor
public final class GoogleSlidesManager: NSObject, ObservableObject, WKNavigationDelegate {
    @Published public private(set) var isLoaded: Bool = false
    @Published public private(set) var currentSlideIndex: Int = 1
    @Published public private(set) var errorMessage: String?

    public let webView: WKWebView
    public var onFrameCaptured: (@Sendable (CVPixelBuffer) -> Void)?

    private var captureTimer: Timer?
    private let renderSize: CGSize

    public init(renderSize: CGSize = CGSize(width: 1920, height: 1080)) {
        self.renderSize = renderSize

        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true

        let frame = CGRect(origin: .zero, size: renderSize)
        self.webView = WKWebView(frame: frame, configuration: config)

        super.init()

        self.webView.navigationDelegate = self
        self.webView.isOpaque = true
        self.webView.backgroundColor = .black
    }

    deinit {
        captureTimer?.invalidate()
    }

    // MARK: - Presentation Loading

    public func loadPresentation(from rawURL: String) {
        errorMessage = nil
        isLoaded = false
        currentSlideIndex = 1

        guard let formattedURL = formatEmbedURL(from: rawURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            errorMessage = "Invalid Google Slides URL."
            return
        }

        webView.load(URLRequest(url: formattedURL))
    }

    public func formatEmbedURL(from input: String) -> URL? {
        if input.contains("/embed") {
            return URL(string: input)
        }
        if let range = input.range(of: "/d/") {
            let afterD = input[range.upperBound...]
            if let slashIndex = afterD.firstIndex(of: "/") {
                let presentationID = String(afterD[..<slashIndex])
                return URL(string: "https://google.com")
            } else if !afterD.isEmpty {
                let presentationID = String(afterD)
                return URL(string: "https://google.com")
            }
        }
        return URL(string: input)
    }

    // MARK: - Slide Navigation

    public func nextSlide() {
        let js = """
        document.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowRight', keyCode: 39, which: 39, bubbles: true }));
        """
        webView.evaluateJavaScript(js) { [weak self] _, error in
            if error == nil {
                Task { @MainActor in
                    self?.currentSlideIndex += 1
                }
            }
        }
    }

    public func previousSlide() {
        guard currentSlideIndex > 1 else { return }
        let js = """
        document.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowLeft', keyCode: 37, which: 37, bubbles: true }));
        """
        webView.evaluateJavaScript(js) { [weak self] _, error in
            if error == nil {
                Task { @MainActor in
                    self?.currentSlideIndex -= 1
                }
            }
        }
    }

    // MARK: - Frame Capture

    public func startCapturingFrames(fps: Double = 30.0) {
        stopCapturingFrames()
        guard fps > 0 else { return }

        captureTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / fps, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.captureCurrentSlideFrame()
            }
        }
    }

    public func stopCapturingFrames() {
        captureTimer?.invalidate()
        captureTimer = nil
    }

    private func captureCurrentSlideFrame() {
        let config = WKSnapshotConfiguration()
        config.rect = CGRect(origin: .zero, size: renderSize)

        webView.takeSnapshot(with: config) { [weak self] image, _ in
            guard let image, let pixelBuffer = image.toKStreamingPixelBuffer() else { return }
            self?.onFrameCaptured?(pixelBuffer)
        }
    }

    // MARK: - WKNavigationDelegate

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoaded = true
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        errorMessage = error.localizedDescription
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        errorMessage = error.localizedDescription
    }
}

// MARK: - Pixel Buffer Conversion

public extension UIImage {
    func toKStreamingPixelBuffer() -> CVPixelBuffer? {
        let width = Int(size.width)
        let height = Int(size.height)
        guard width > 0, height > 0 else { return nil }

        var pixelBuffer: CVPixelBuffer?
        let attributes: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]

        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32ARGB,
            attributes as CFDictionary,
            &pixelBuffer
        )

        guard status == kCVReturnSuccess, let buffer = pixelBuffer else {
            return nil
        }

        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ), let cgImage = self.cgImage else {
            return nil
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        return buffer
    }
}

// MARK: - SwiftUI Components

public struct SlideWebViewWrapper: UIViewRepresentable {
    public let webView: WKWebView

    public init(webView: WKWebView) {
        self.webView = webView
    }

    public func makeUIView(context: Context) -> WKWebView {
        webView.isUserInteractionEnabled = false
        return webView
    }

    public func updateUIView(_ uiView: WKWebView, context: Context) {}
}

public struct GoogleSlidesStreamView: View {
    @StateObject private var slidesManager: GoogleSlidesManager
    @State private var urlInput: String = ""
    @State private var isBroadcastingSlides: Bool = false

    private let fps: Double
    private let onFrameCaptured: (@Sendable (CVPixelBuffer) -> Void)?

    public init(
        fps: Double = 30.0,
        renderSize: CGSize = CGSize(width: 1920, height: 1080),
        onFrameCaptured: (@Sendable (CVPixelBuffer) -> Void)? = nil
    ) {
        self.fps = fps
        self.onFrameCaptured = onFrameCaptured
        _slidesManager = StateObject(wrappedValue: GoogleSlidesManager(renderSize: renderSize))
    }

    public var body: some View {
        VStack(spacing: 16) {
            HStack {
                TextField("Paste Google Slides link...", text: $urlInput)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)

                Button("Load") {
                    slidesManager.loadPresentation(from: urlInput)
                }
                .buttonStyle(.borderedProminent)
                .disabled(urlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black)

                SlideWebViewWrapper(webView: slidesManager.webView)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                if !slidesManager.isLoaded {
                    Text(slidesManager.errorMessage ?? "No presentation loaded")
                        .foregroundColor(.secondary)
                        .font(.callout)
                        .multilineTextAlignment(.center)
                        .padding()
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)

            HStack(spacing: 24) {
                Button {
                    slidesManager.previousSlide()
                } label: {
                    Label("Previous", systemImage: "chevron.left.circle.fill")
                        .font(.title3)
                }
                .disabled(!slidesManager.isLoaded || slidesManager.currentSlideIndex <= 1)

                Text("Slide \(slidesManager.currentSlideIndex)")
                    .font(.headline)
                    .monospacedDigit()

                Button {
                    slidesManager.nextSlide()
                } label: {
                    Label("Next", systemImage: "chevron.right.circle.fill")
                        .font(.title3)
                }
                .disabled(!slidesManager.isLoaded)
            }

            Toggle("Send Slides to Live Stream", isOn: $isBroadcastingSlides)
                .tint(.red)
                .disabled(!slidesManager.isLoaded)
                .onChange(of: isBroadcastingSlides) { _, active in
                    if active {
                        slidesManager.startCapturingFrames(fps: fps)
                    } else {
                        slidesManager.stopCapturingFrames()
                    }
                }
        }
        .padding()
        .onAppear {
        slidesManager.onFrameCaptured = onFrameCaptured
}
.onDisappear {
slidesManager.stopCapturingFrames()
}
}
}
