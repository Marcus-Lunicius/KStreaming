import HaishinKit
import SwiftUI

struct YouTubeCameraPreview: UIViewRepresentable {
    let stream: RTMPStream
    
    func makeUIView(context: Context) -> MTHKView {
        let view = MTHKView(frame: .zero)
        view.videoGravity = .resizeAspectFill
        view.attachStream(stream)
        return view
    }
    
    func updateUIView(_ uiView: MTHKView, context: Context) {}
}

struct KStreamingYouTubeView: View {
    @StateObject private var streamManager = YouTubeStreamManager()
    @State private var streamKey: String = ""
    
    var body: some View {
        ZStack {
            // Full-screen live camera feed
            YouTubeCameraPreview(stream: streamManager.getStream())
                .ignoresSafeArea()
            
            VStack {
                // Top Status Pill
                Text(streamManager.connectionStatus)
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(streamManager.isStreaming ? Color.red : Color.black.opacity(0.6))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                    .padding(.top, 16)
                
                Spacer()
                
                // Bottom Controls
                VStack(spacing: 12) {
                    if !streamManager.isStreaming {
                        SecureField("Paste YouTube Stream Key", text: $streamKey)
                            .textFieldStyle(.roundedBorder)
                            .padding(.horizontal)
                    }
                    
                    Button(action: {
                        if streamManager.isStreaming {
                            streamManager.stopStreaming()
                        } else {
                            streamManager.startStreaming(streamKey: streamKey)
                        }
                    }) {
                        Text(streamManager.isStreaming ? "End YouTube Stream" : "Go Live on YouTube")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(streamManager.isStreaming ? Color.gray : Color.red)
                            .cornerRadius(12)
                    }
                    .padding(.horizontal)
                }
                .padding(.bottom, 24)
            }
        }
    }
}
