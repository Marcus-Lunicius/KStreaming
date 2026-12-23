import SwiftUI

struct BroadcastScreenView: View {
    @State private var cameraManager = CameraAccessManager()
    @State private var isStreaming = false
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            switch cameraManager.permissionStatus {
            case .granted:
                CameraPreviewView(manager: cameraManager)
                    .ignoresSafeArea()
                
                VStack {
                    HStack {
                        Spacer()
                        Button(action: cameraManager.switchCamera) {
                            Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                                .font(.title2)
                                .foregroundStyle(.white)
                                .padding(12)
                                .background(.black.opacity(0.55), in: Circle())
                        }
                    }
                    .padding(.horizontal)
                    
                    Spacer()
                    
                    StreamerBroadcastButton(isStreaming: $isStreaming) { streaming in
                        if streaming {
                            cameraManager.onVideoFrame = { buffer in
                                // Forward CMSampleBuffer to your encoder
                            }
                        } else {
                            cameraManager.onVideoFrame = nil
                        }
                    }
                    .padding(.bottom, 24)
                }
                
            case .denied:
                PermissionDeniedView()
                
            case .unknown:
                ProgressView()
                    .tint(.white)
            }
        }
        .task {
            await cameraManager.checkAndRequestPermissions()
        }
        .onDisappear {
            cameraManager.stopSession()
        }
    }
}

struct PermissionDeniedView: View {
    @Environment(\.openURL) private var openURL
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "video.slash.fill")
                .font(.system(size: 48))
                .foregroundStyle(.red)
            
            Text("Camera & Mic Access Required")
                .font(.title3.bold())
                .foregroundStyle(.white)
            
            Text("Enable camera and microphone permissions in Settings to go live on KStreaming.")
                .font(.subheadline)
                .foregroundStyle(.gray)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            
            Button("Open iOS Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .padding(.top, 8)
        }
    }
}
