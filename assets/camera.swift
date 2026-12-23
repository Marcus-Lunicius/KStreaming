import SwiftUI
import AVFoundation

@Observable
final class CameraAccessManager: NSObject {
    enum PermissionStatus {
        case unknown, granted, denied
    }
    
    var permissionStatus: PermissionStatus = .unknown
    var isSessionRunning = false
    var cameraPosition: AVCaptureDevice.Position = .front
    
    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.kstreaming.camera.session")
    private var currentVideoInput: AVCaptureDeviceInput?
    
    func checkAndRequestPermissions() async {
        let videoStatus = AVCaptureDevice.authorizationStatus(for: .video)
        let audioStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        
        if videoStatus == .authorized && audioStatus == .authorized {
            permissionStatus = .granted
            configureSession()
            return
        }
        
        if videoStatus == .denied || videoStatus == .restricted ||
           audioStatus == .denied || audioStatus == .restricted {
            permissionStatus = .denied
            return
        }
        
        let videoGranted = await AVCaptureDevice.requestAccess(for: .video)
        let audioGranted = await AVCaptureDevice.requestAccess(for: .audio)
        
        if videoGranted && audioGranted {
            permissionStatus = .granted
            configureSession()
        } else {
            permissionStatus = .denied
        }
    }
    
    private func configureSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.session.beginConfiguration()
            self.session.sessionPreset = .hd1280x720
            
            // Configure Video Input
            if let videoDevice = self.bestCamera(for: self.cameraPosition),
               let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
               self.session.canAddInput(videoInput) {
                self.session.addInput(videoInput)
                self.currentVideoInput = videoInput
            }
            
            // Configure Audio Input
            if let audioDevice = AVCaptureDevice.default(for: .audio),
               let audioInput = try? AVCaptureDeviceInput(device: audioDevice),
               self.session.canAddInput(audioInput) {
                self.session.addInput(audioInput)
            }
            
            self.session.commitConfiguration()
            self.startSession()
        }
    }
    
    func startSession() {
        sessionQueue.async { [weak self] in
            guard let self, !self.session.isRunning else { return }
            self.session.startRunning()
            DispatchQueue.main.async { self.isSessionRunning = true }
        }
    }
    
    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else { return }
            self.session.stopRunning()
            DispatchQueue.main.async { self.isSessionRunning = false }
        }
    }
    
    func switchCamera() {
        let nextPosition: AVCaptureDevice.Position = (cameraPosition == .front) ? .back : .front
        sessionQueue.async { [weak self] in
            guard let self,
                  let currentInput = self.currentVideoInput,
                  let newDevice = self.bestCamera(for: nextPosition),
                  let newInput = try? AVCaptureDeviceInput(device: newDevice) else { return }
            
            self.session.beginConfiguration()
            self.session.removeInput(currentInput)
            
            if self.session.canAddInput(newInput) {
                self.session.addInput(newInput)
                self.currentVideoInput = newInput
                DispatchQueue.main.async { self.cameraPosition = nextPosition }
            } else {
                self.session.addInput(currentInput)
            }
            
            self.session.commitConfiguration()
        }
    }
    
    private func bestCamera(for position: AVCaptureDevice.Position) -> AVCaptureDevice? {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
    }
}
