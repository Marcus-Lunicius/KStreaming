import SwiftUI
import Security

// MARK: - Secure Keychain Helper for Stream Keys
enum StreamKeychain {
    static func save(_ key: String, for service: String) {
        guard let data = key.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.kstreaming.streamkeys",
            kSecAttrAccount as String: service
        ]
        SecItemDelete(query as CFDictionary)
        
        var newItem = query
        newItem[kSecValueData as String] = data
        SecItemAdd(newItem as CFDictionary, nil)
    }

    static func load(for service: String) -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.kstreaming.streamkeys",
            kSecAttrAccount as String: service,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data,
           let value = String(data: data, encoding: .utf8) {
            return value
        }
        return ""
    }
}

// MARK: - Settings View
struct KStreamingSettingsView: View {
    // Video & Audio Settings
    @AppStorage("videoResolution") private var videoResolution = "1080p"
    @AppStorage("frameRate") private var frameRate = 60
    @AppStorage("videoBitrateKbps") private var videoBitrateKbps = 4500.0
    @AppStorage("audioBitrateKbps") private var audioBitrateKbps = 128
    @AppStorage("hardwareEncoder") private var hardwareEncoder = true
    @AppStorage("adaptiveBitrate") private var adaptiveBitrate = true

    // Stream Destination Toggles
    @AppStorage("enableYouTube") private var enableYouTube = true
    @AppStorage("enableKick") private var enableKick = false
    @AppStorage("enableStreamlabs") private var enableStreamlabs = false

    // Stream Keys (Loaded from Keychain)
    @State private var youtubeStreamKey = StreamKeychain.load(for: "youtube")
    @State private var kickStreamKey = StreamKeychain.load(for: "kick")
    @State private var streamlabsStreamKey = StreamKeychain.load(for: "streamlabs")
    @State private var showStreamKeys = false

    // Chat & Overlay Settings
    @AppStorage("showLiveChatOverlay") private var showLiveChatOverlay = true
    @AppStorage("showMemberBadges") private var showMemberBadges = true
    @AppStorage("enableGoogleSlides") private var enableGoogleSlides = false
    @AppStorage("chatFontSize") private var chatFontSize = 14.0

    // Device & Safety Settings
    @AppStorage("keepScreenAwake") private var keepScreenAwake = true
    @AppStorage("saveLocalRecording") private var saveLocalRecording = false
    @AppStorage("lowBatteryWarning") private var lowBatteryWarning = true

    @State private var showResetAlert = false

    private let resolutions = ["720p", "1080p", "1440p"]
    private let frameRates = [30, 60]
    private let audioBitrates = [96, 128, 192, 256]

    var body: some View {
        NavigationStack {
            Form {
                // 1. Stream Destinations & Keys
                Section {
                    Toggle("YouTube Live", isOn: $enableYouTube)
                    if enableYouTube {
                        streamKeyRow(title: "YouTube Stream Key", text: $youtubeStreamKey, service: "youtube")
                    }

                    Toggle("Kick", isOn: $enableKick)
                    if enableKick {
                        streamKeyRow(title: "Kick Stream Key", text: $kickStreamKey, service: "kick")
                    }

                    Toggle("Streamlabs", isOn: $enableStreamlabs)
                    if enableStreamlabs {
                        streamKeyRow(title: "Streamlabs Key", text: $streamlabsStreamKey, service: "streamlabs")
                    }

                    Toggle("Reveal Stream Keys", isOn: $showStreamKeys)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Destinations")
                } footer: {
                    Text("Stream keys are stored securely in the iOS Keychain.")
                }

                // 2. Video Encoding
                Section("Video & Encoder") {
                    Picker("Resolution", selection: $videoResolution) {
                        ForEach(resolutions, id: \.self) { res in
                            Text(res).tag(res)
                        }
                    }

                    Picker("Frame Rate", selection: $frameRate) {
                        ForEach(frameRates, id: \.self) { fps in
                            Text("\(fps) FPS").tag(fps)
                        }
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Video Bitrate")
                            Spacer()
                            Text("\(Int(videoBitrateKbps)) kbps")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        Slider(value: $videoBitrateKbps, in: 1500...10000, step: 250)
                    }

                    Toggle("Adaptive Bitrate", isOn: $adaptiveBitrate)
                    Toggle("Hardware H.264/HEVC", isOn: $hardwareEncoder)
                }

                // 3. Audio
                Section("Audio") {
                    Picker("Audio Bitrate", selection: $audioBitrateKbps) {
                        ForEach(audioBitrates, id: \.self) { bitrate in
                            Text("\(bitrate) kbps").tag(bitrate)
                        }
                    }
                }

                // 4. Live Chat & Overlays
                Section("Chat & Overlays") {
                    Toggle("Live Chat Overlay", isOn: $showLiveChatOverlay)
                    Toggle("Membership Badges", isOn: $showMemberBadges)
                    Toggle("Google Slides Source", isOn: $enableGoogleSlides)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Chat Text Size")
                            Spacer()
                            Text("\(Int(chatFontSize)) pt")
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $chatFontSize, in: 12...22, step: 1)
                    }
                }

                // 5. Device & Recording
                Section("Device & Recording") {
                    Toggle("Keep Screen Awake", isOn: $keepScreenAwake)
                        .onChange(of: keepScreenAwake) { _, newValue in
                            UIApplication.shared.isIdleTimerDisabled = newValue
                        }
                    Toggle("Save Local MP4 Backup", isOn: $saveLocalRecording)
                    Toggle("Low Battery Alert (15%)", isOn: $lowBatteryWarning)
                }

                // 6. Reset
                Section {
                    Button("Reset All Settings", role: .destructive) {
                        showResetAlert = true
                    }
                }
            }
            .navigationTitle("Settings")
            .alert("Reset Settings?", isPresented: $showResetAlert) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    resetDefaults()
                }
            } message: {
                Text("This restores video, audio, and overlay settings to defaults. Saved stream keys will remain in Keychain.")
            }
        }
    }

    // MARK: - Subviews & Actions
    @ViewBuilder
    private func streamKeyRow(title: String, text: Binding<String>, service: String) -> some View {
        Group {
            if showStreamKeys {
                TextField(title, text: text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } else {
                SecureField(title, text: text)
            }
        }
        .font(.callout.monospaced())
        .onChange(of: text.wrappedValue) { _, newValue in
            StreamKeychain.save(newValue, for: service)
        }
    }

    private func resetDefaults() {
        videoResolution = "1080p"
        frameRate = 60
        videoBitrateKbps = 4500.0
        audioBitrateKbps = 128
        hardwareEncoder = true
        adaptiveBitrate = true
        showLiveChatOverlay = true
        showMemberBadges = true
        enableGoogleSlides = false
        chatFontSize = 14.0
        keepScreenAwake = true
        saveLocalRecording = false
        lowBatteryWarning = true
        UIApplication.shared.isIdleTimerDisabled = true
    }
}

#Preview {
    KStreamingSettingsView()
}
