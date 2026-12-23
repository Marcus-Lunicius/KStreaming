import AVFoundation
import Foundation
import HaishinKit
import SwiftUI
import VideoToolbox

enum StreamingPlatform: String, CaseIterable, Identifiable {
    case youtube = "YouTube"
    case kick = "Kick"
    case streamlabs = "Streamlabs"
    
    var id: String { rawValue }
    
    // Default ingest URLs (Kick & Streamlabs use RTMPS / custom endpoints)
    var defaultIngestURL: String {
        switch self {
        case .youtube:
            return "rtmp://https://youtube.com"
        case .kick:
            // Kick provides a user-specific RTMPS ingest URL in Creator Dashboard > Settings > Stream
            return "rtmps://fa723fc1b171.global-contribute.live-video.net/app"
        case .streamlabs:
            // Streamlabs Custom RTMP / Multistream ingest URL
            return "rtmp://https://streamlabs.com"
        }
    }
}

struct PlatformDestination: Identifiable {
    let id = UUID()
    let platform: StreamingPlatform
    var ingestURL: String
    var streamKey: String
    var isEnabled: Bool
    var status: String = "Idle"
}

@MainActor
final class MultiPlatformStreamManager: ObservableObject {
    @Published var destinations: [PlatformDestination] = [
        PlatformDestination(
            platform: .youtube,
            ingestURL: StreamingPlatform.youtube.defaultIngestURL,
            streamKey: "",
            isEnabled: true
        ),
        PlatformDestination(
            platform: .kick,
            ingestURL: StreamingPlatform.kick.defaultIngestURL,
            streamKey: "",
            isEnabled: false
        ),
        PlatformDestination(
            platform: .streamlabs,
            ingestURL: StreamingPlatform.streamlabs.defaultIngestURL,
            streamKey: "",
            isEnabled: false
        )
    ]
    
    @Published var isBroadcasting = false
    
    // Primary capture stream used for local preview & shared media frames
    private let previewConnection = RTMPConnection()
    lazy var previewStream = RTMPStream(connection: previewConnection)
    
    // Active connections mapped by platform
    private var activeConnections: [StreamingPlatform: (RTMPConnection, RTMPStream)] = [:]
    
    init() {
        setupAudioSession()
        configureCaptureDevices()
    }
    
    private func setupAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)
        } catch {
            print("Audio session error: \(error.localizedDescription)")
        }
    }
    
    private func configureCaptureDevices() {
        previewStream.videoSettings = VideoCodecSettings(
            videoSize: .init(width: 1280, height: 720), // 720p keeps bandwidth safe when multistreaming
            bitRate: 2_500_000, // 2.5 Mbps per active destination
            profileLevel: kVTProfileLevel_H264_High_AutoLevel as String,
            maxKeyFrameIntervalDuration: 2
        )
        previewStream.audioSettings = AudioCodecSettings(bitRate: 128_000)
        
        previewStream.attachAudio(AVCaptureDevice.default(for: .audio))
        previewStream.attachCamera(AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back))
    }
    
    // Start streaming to all enabled platforms simultaneously
    func startMultistream() {
        let enabledTargets = destinations.filter { $0.isEnabled && !$0.streamKey.isEmpty }
        guard !enabledTargets.isEmpty else { return }
        
        isBroadcasting = true
        
        for target in enabledTargets {
            let connection = RTMPConnection()
            let stream = RTMPStream(connection: connection)
            
            // Match encoding settings
            stream.videoSettings = previewStream.videoSettings
            stream.audioSettings = previewStream.audioSettings
            stream.attachAudio(AVCaptureDevice.default(for: .audio))
            stream.attachCamera(AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back))
            
            updateStatus(for: target.platform, status: "Connecting...")
            
            connection.connect(target.ingestURL)
            stream.publish(target.streamKey)
            
            activeConnections[target.platform] = (connection, stream)
            updateStatus(for: target.platform, status: "LIVE")
        }
    }
    
    func stopMultistream() {
        for (platform, pair) in activeConnections {
            pair.0.close()
            updateStatus(for: platform, status: "Stopped")
        }
        activeConnections.removeAll()
        isBroadcasting = false
    }
    
    private func updateStatus(for platform: StreamingPlatform, status: String) {
        if let index = destinations.firstIndex(where: { $0.platform == platform }) {
            destinations[index].status = status
        }
    }
}
