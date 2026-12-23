import SwiftUI
import Combine

struct StreamerBroadcastButton: View {
    @Binding var isStreaming: Bool
    var onToggleStream: (Bool) -> Void
    
    @State private var elapsedSeconds: Int = 0
    @State private var isConnecting: Bool = false
    @State private var pulseScale: CGFloat = 1.0
    
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    var body: some View {
        VStack(spacing: 10) {
            if isStreaming {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                        .scaleEffect(pulseScale)
                    Text(formattedDuration)
                        .font(.system(.caption, design: .monospaced).bold())
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(.black.opacity(0.65), in: Capsule())
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            
            Button(action: handleTap) {
                HStack(spacing: 10) {
                    if isConnecting {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: isStreaming ? "stop.fill" : "video.fill")
                            .font(.system(size: 16, weight: .bold))
                        Text(isStreaming ? "End Stream" : String(localized: "tab_go_live"))
                            .font(.headline)
                    }
                }
                .foregroundStyle(.white)
                .frame(width: 190, height: 54)
                .background(buttonBackground, in: Capsule())
                .shadow(color: shadowColor, radius: 10, y: 4)
            }
            .disabled(isConnecting)
            .scaleEffect(isConnecting ? 0.96 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isStreaming)
            .animation(.easeInOut(duration: 0.2), value: isConnecting)
        }
        .onReceive(timer) { _ in
            guard isStreaming else { return }
            elapsedSeconds += 1
            withAnimation(.easeInOut(duration: 0.5)) {
                pulseScale = pulseScale == 1.0 ? 1.35 : 1.0
            }
        }
    }
    
    private var buttonBackground: Color {
        if isConnecting { return .gray }
        return isStreaming ? Color(red: 0.18, green: 0.18, blue: 0.20) : .red
    }
    
    private var shadowColor: Color {
        isStreaming ? .black.opacity(0.3) : .red.opacity(0.45)
    }
    
    private var formattedDuration: String {
        let hours = elapsedSeconds / 3600
        let minutes = (elapsedSeconds % 3600) / 60
        let seconds = elapsedSeconds % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
    
    private func handleTap() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        isConnecting = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            isConnecting = false
            isStreaming.toggle()
            if !isStreaming { elapsedSeconds = 0 }
            onToggleStream(isStreaming)
        }
    }
}
