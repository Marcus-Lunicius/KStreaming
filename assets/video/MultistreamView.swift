import HaishinKit
import SwiftUI

struct KStreamingMultistreamView: View {
    @StateObject private var manager = MultiPlatformStreamManager()
    @State private var showingSettings = true
    
    var body: some View {
        ZStack {
            // Live Camera Preview
            YouTubeCameraPreview(stream: manager.previewStream)
                .ignoresSafeArea()
            
            VStack {
                // Active Status Badges
                HStack(spacing: 8) {
                    ForEach(manager.destinations.filter { $0.isEnabled }) { dest in
                        Text("\(dest.platform.rawValue): \(dest.status)")
                            .font(.caption2.bold())
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(dest.status == "LIVE" ? Color.green : Color.black.opacity(0.65))
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                    }
                }
                .padding(.top, 16)
                
                Spacer()
                
                // Destination Configuration Card
                if !manager.isBroadcasting {
                    VStack(spacing: 12) {
                        ForEach($manager.destinations) { $dest in
                            VStack(alignment: .leading, spacing: 6) {
                                Toggle(isOn: $dest.isEnabled) {
                                    Text(dest.platform.rawValue)
                                        .font(.headline)
                                        .foregroundColor(.white)
                                }
                                .tint(.green)
                                
                                if dest.isEnabled {
                                    TextField("Ingest URL", text: $dest.ingestURL)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.caption)
                                        .autocapitalization(.none)
                                    
                                    SecureField("\(dest.platform.rawValue) Stream Key", text: $dest.streamKey)
                                        .textFieldStyle(.roundedBorder)
                                        .font(.caption)
                                }
                            }
                            .padding(10)
                            .background(Color.black.opacity(0.6))
                            .cornerRadius(10)
                        }
                    }
                    .padding(.horizontal)
                }
                
                // Go Live / Stop Button
                Button(action: {
                    if manager.isBroadcasting {
                        manager.stopMultistream()
                    } else {
                        manager.startMultistream()
                    }
                }) {
                    Text(manager.isBroadcasting ? "End All Streams" : "Go Live to Selected Platforms")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(manager.isBroadcasting ? Color.red : Color.green)
                        .cornerRadius(12)
                }
                .padding(.horizontal)
                .padding(.bottom, 24)
            }
        }
    }
}
