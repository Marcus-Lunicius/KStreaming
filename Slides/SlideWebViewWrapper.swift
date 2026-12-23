import SwiftUI
import WebKit

struct SlideWebViewWrapper: UIViewRepresentable {
    let webView: WKWebView

    func makeUIView(context: Context) -> WKWebView {
        webView.isUserInteractionEnabled = false
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct GoogleSlidesStreamView: View {
    @StateObject private var slidesManager = GoogleSlidesManager()
    @State private var urlInput = ""
    @State private var isBroadcastingSlides = false

    var body: some View {
        VStack(spacing: 16) {
            // URL Input Bar
            HStack {
                TextField("Paste Google Slides link...", text: $urlInput)
                    .textFieldStyle(.roundedBorder)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)

                Button("Load") {
                    slidesManager.loadPresentation(from: urlInput)
                }
                .buttonStyle(.borderedProminent)
                .disabled(urlInput.isEmpty)
            }

            // 16:9 Live Slide Preview
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black)

                SlideWebViewWrapper(webView: slidesManager.webView)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                if !slidesManager.isLoaded {
                    Text(slidesManager.errorMessage ?? "No presentation loaded")
                        .foregroundColor(.secondary)
                        .font(.callout)
                }
            }
            .aspectRatio(16 / 9, contentMode: .fit)

            // Live Stream Slide Controls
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

            // Toggle Sending Slide Frames to Stream Pipeline
            Toggle("Send Slides to Live Stream", isOn: $isBroadcastingSlides)
                .tint(.red)
                .disabled(!slidesManager.isLoaded)
                .onChange(of: isBroadcastingSlides) { _, active in
                    if active {
                        slidesManager.startCapturingFrames(fps: 30)
                    } else {
                        slidesManager.stopCapturingFrames()
                    }
                }
        }
        .padding()
        .onAppear {
            // Hook this closure into your RTMP / AVFoundation video mixer
            slidesManager.onFrameCaptured = { pixelBuffer in
                // Pass pixelBuffer to your active stream compositor
            }
        }
    }
}
