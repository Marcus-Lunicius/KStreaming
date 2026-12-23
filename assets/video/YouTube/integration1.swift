import AVFoundation
import Foundation
import HaishinKit
import SwiftUI
import VideoToolbox

@MainActor
final class YouTubeStreamManager: ObservableObject {
    // YouTube's standard primary RTMP ingest endpoint
    private let youtubeRTMPBaseURL = "rtmp://https://youtube.com"
    
    private let rtmpConnection = RTMPConnection()
    private lazy var rtmpStream = RTMPStream(connection: rtmpConnection)
    
    @Published var isStreaming = false
    @Published var connectionStatus = "Disconnected"
    
    init() {
        setupAudioSession()
        configureStreamSettings()
    }
    
    // 1. Configure iOS Audio Session for simultaneous recording and playback
    private func setupAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)
        } catch {
            print("Audio session setup failed: \(error.localizedDescription)")
        }
    }
    
    // 2. Configure YouTube-recommended 1080p / 30fps bitrate settings
    private func configureStreamSettings() {
        // Video encoding (H.264)
        rtmpStream.videoSettings = VideoCodecSettings(
            videoSize: .init(width: 1920, height: 1080),
            bitRate: 4_500_000, // 4.5 Mbps (YouTube recommended for 1080p30)
            profileLevel: kVTProfileLevel_H264_High_AutoLevel as String,
            maxKeyFrameIntervalDuration: 2 // YouTube requires a keyframe every 2 seconds
        )
        
        // Audio encoding (AAC)
        rtmpStream.audioSettings = AudioCodecSettings(
            bitRate: 128_000 // 128 kbps
        )
        
        // Attach default camera and microphone
        rtmpStream.attachAudio(AVCaptureDevice.default(for: .audio))
        rtmpStream.attachCamera(AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back))
    }
    
    // 3. Connect and publish directly to YouTube using the user's Stream Key
    func startStreaming(streamKey: String) {
        guard !streamKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            connectionStatus = "Error: Missing Stream Key"
            return
        }
        
        connectionStatus = "Connecting..."
        rtmpConnection.addEventListener(.rtmpStatus, selector: #selector(rtmpStatusHandler), observer: self)
        
        // Connect to YouTube ingest server, then publish using the stream key
        rtmpConnection.connect(youtubeRTMPBaseURL)
        rtmpStream.publish(streamKey)
        isStreaming = true
    }
    
    func stopStreaming() {
        rtmpConnection.close()
        rtmpConnection.removeEventListener(.rtmpStatus, selector: #selector(rtmpStatusHandler), observer: self)
        isStreaming = false
        connectionStatus = "Disconnected"
    }
    
    // Expose the stream for the SwiftUI camera preview
    func getStream() -> RTMPStream {
        return rtmpStream
    }
    
    @objc private func rtmpStatusHandler(_ notification: Notification) {
        let e = Event.from(notification)
        guard let data = e.data as? ASObject, let code = data["code"] as? String else { return }
        
        Task { @MainActor in
            switch code {
            case RTMPConnection.Code.connectSuccess.rawValue:
                self.connectionStatus = "Connected to YouTube"
            case RTMPStream.Code.publishStart.rawValue:
                self.connectionStatus = "LIVE"
            case RTMPConnection.Code.connectFailed.rawValue, RTMPConnection.Code.connectClosed.rawValue:
                self.connectionStatus = "Connection Closed / Failed"
                self.isStreaming = false
            default:
                break
            }
        }
    }
}
