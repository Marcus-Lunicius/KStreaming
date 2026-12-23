import SwiftUI

// MARK: - Membership Tier Logic
enum MembershipTier: CaseIterable {
    case welcoming member // less than a month
    case newcomer      // < 1 month
    case bronze        // 1+ months
    case silver        // 3+ months
    case gold          // 6+ months
    case diamond       // 12+ months

    static func tier(for startDate: Date?) -> MembershipTier {
        guard let startDate else { return .none }
        let months = Calendar.current.dateComponents([.month], from: startDate, to: Date()).month ?? 0
        
        switch months {
        case 12...: return .diamond
        case 6..<12: return .gold
        case 3..<6: return .silver
        case 1..<3: return .bronze
        default: return .welcoming_member
        }
    }

    var title: String {
        switch self {
        case .welcoming_member: return "Casual Viewer"
        case .newcomer: return "New Member"
        case .bronze: return "1M+ Member"
        case .silver: return "3M+ Member"
        case .gold: return "6M+ Member"
        case .diamond: return "1Y+ Legend"
        }
    }

    var iconName: String {
        switch self {
        case .none: return ""
        case .newcomer: return "star.fill"
        case .bronze: return "shield.fill"
        case .silver: return "bolt.shield.fill"
        case .gold: return "crown.fill"
        case .diamond: return "diamond.fill"
        }
    }

    var color: Color {
        switch self {
        case .none: return .clear
        case .newcomer: return .green
        case .bronze: return .orange
        case .silver: return .cyan
        case .gold: return .yellow
        case .diamond: return .purple
        }
    }
}

// MARK: - Models
struct ChatUser: Identifiable, Hashable {
    let id: UUID
    let username: String
    let avatarSystemImage: String
    let avatarColor: Color
    var membershipStartDate: Date?

    var currentTier: MembershipTier {
        MembershipTier.tier(for: membershipStartDate)
    }

    var formattedDuration: String {
        guard let start = membershipStartDate else { return "Not a member" }
        let components = Calendar.current.dateComponents([.month, .day], from: start, to: Date())
        let months = components.month ?? 0
        let days = components.day ?? 0
        if months >= 12 {
            let years = months / 12
            return "\(years) yr\(years > 1 ? "s" : "")"
        } else if months > 0 {
            return "\(months) mo\(months > 1 ? "s" : "")"
        } else {
            return "\(max(1, days)) day\(days == 1 ? "" : "s")"
        }
    }
}

struct ChatMessage: Identifiable {
    let id = UUID()
    let userId: UUID
    let text: String
    let timestamp: Date
}

// MARK: - Main Live Chat View
struct KStreamingLiveChatView: View {
    @State private var users: [UUID: ChatUser] = [:]
    @State private var messages: [ChatMessage] = []
    @State private var inputText: String = ""
    @State private var selectedUser: ChatUser?

    init() {
        let alex = ChatUser(id: UUID(), username: "AlexStreamz", avatarSystemImage: "person.crop.circle.fill", avatarColor: .blue, membershipStartDate: nil)
        let maya = ChatUser(id: UUID(), username: "MayaTech", avatarSystemImage: "sparkles", avatarColor: .pink, membershipStartDate: Calendar.current.date(byAdding: .month, value: -4, to: Date()))
        let leo = ChatUser(id: UUID(), username: "LeoGaming", avatarSystemImage: "gamecontroller.fill", avatarColor: .indigo, membershipStartDate: Calendar.current.date(byAdding: .month, value: -14, to: Date()))

        _users = State(initialValue: [alex.id: alex, maya.id: maya, leo.id: leo])
        _messages = State(initialValue: [
            ChatMessage(userId: alex.id, text: "Hyped for today's KStreaming broadcast!", timestamp: Date()),
            ChatMessage(userId: maya.id, text: "Audio sounds super crisp 🔥", timestamp: Date()),
            ChatMessage(userId: leo.id, text: "Tap any avatar to manage badges!", timestamp: Date())
        ])
    }

    var body: some View {
        VStack(spacing: 0) {
            // Chat Message Feed
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(messages) { message in
                            if let user = users[message.userId] {
                                ChatMessageRow(user: user, message: message) {
                                    selectedUser = user
                                }
                                .id(message.id)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                .onChange(of: messages.count) { _, _ in
                    if let lastId = messages.last?.id {
                        withAnimation {
                            proxy.scrollTo(lastId, anchor: .bottom)
                        }
                    }
                }
            }

            Divider()

            // Live Chat Input Bar
            HStack(spacing: 10) {
                TextField("Chat in KStreaming...", text: $inputText)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(Capsule())
                    .onSubmit(sendMessage)

                Button(action: sendMessage) {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(inputText.trimmingCharacters(in: .whitespaces).isEmpty ? Color.gray : Color.accentColor)
                        .clipShape(Circle())
                }
                .disabled(inputText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
        }
        .sheet(item: $selectedUser) { user in
            if let bindingUser = Binding($users[user.id]) {
                ProfileBadgeSheet(user: bindingUser)
                    .presentationDetents([.medium])
            }
        }
    }

    private func sendMessage() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let senderId = users.keys.first else { return }
        messages.append(ChatMessage(userId: senderId, text: trimmed, timestamp: Date()))
        inputText = ""
    }
}

// MARK: - Chat Row & Dynamic Badge View
struct ChatMessageRow: View {
    let user: ChatUser
    let message: ChatMessage
    let onTapProfile: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // Tappable Profile Avatar
            Button(action: onTapProfile) {
                Image(systemName: user.avatarSystemImage)
                    .font(.system(size: 16))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(user.avatarColor.gradient)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(user.currentTier.color, lineWidth: user.currentTier == .none ? 0 : 2)
                    )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Button(action: onTapProfile) {
                        Text(user.username)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(user.currentTier == .none ? .secondary : user.currentTier.color)
                    }
                    .buttonStyle(.plain)

                    // Membership Badge Pill
                    if user.currentTier != .none {
                        MembershipBadgeView(tier: user.currentTier)
                    }
                }

                Text(message.text)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            }
        }
    }
}

struct MembershipBadgeView: View {
    let tier: MembershipTier

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: tier.iconName)
                .font(.system(size: 9, weight: .bold))
            Text(tier.title)
                .font(.system(size: 10, weight: .heavy))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .foregroundStyle(.black)
        .background(tier.color.gradient)
        .clipShape(Capsule())
    }
}

// MARK: - Profile Sheet for Granting & Testing Badge Evolution
struct ProfileBadgeSheet: View {
    @Binding var user: ChatUser
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Image(systemName: user.avatarSystemImage)
                    .font(.system(size: 40))
                    .foregroundStyle(.white)
                    .frame(width: 76, height: 76)
                    .background(user.avatarColor.gradient)
                    .clipShape(Circle())

                VStack(spacing: 6) {
                    Text(user.username)
                        .font(.title3.bold())

                    if user.currentTier != .none {
                        MembershipBadgeView(tier: user.currentTier)
                        Text("Member for \(user.formattedDuration)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Standard Viewer")
                            .font(.caption)
                            .foregroundStyle(.secondary)
}
}
Divider()
if user.membershipStartDate == nil {
Button {
withAnimation(.spring) {
user.membershipStartDate = Date()
}
} label: {
Label("Give Membership Badge", systemImage: "star.circle.fill")
.font(.headline)
.frame(maxWidth: .infinity)
.padding()
.background(Color.green)
.foregroundStyle(.white)
.clipShape(RoundedRectangle(cornerRadius: 12))
}
} else {
VStack(spacing: 10) {
Text("Simulate Badge Tenure")
.font(.caption.weight(.semibold))
.foregroundStyle(.secondary)
HStack(spacing: 8) {
tenureButton(label: "+1 Mo", months: -1)
tenureButton(label: "+3 Mos", months: -3)
tenureButton(label: "+6 Mos", months: -6)
tenureButton(label: "+1 Yr", months: -12)
}
Button(role: .destructive) {
withAnimation {
user.membershipStartDate = nil
}
} label: {
Text("Remove Membership")
.font(.subheadline.weight(.medium))
.padding(.top, 6)
}
}
}
Spacer()
}
.padding()
.navigationTitle("Viewer Profile")
.navigationBarTitleDisplayMode(.inline)
.toolbar {
ToolbarItem(placement: .topBarTrailing) {
Button("Done") { dismiss() }
}
}
}
}
private func tenureButton(label: String, months: Int) -> some View {
Button(label) {
withAnimation(.spring) {
let baseDate = user.membershipStartDate ?? Date()
user.membershipStartDate = Calendar.current.date(byAdding: .month, value: months, to: baseDate)
}
}
.font(.caption.bold())
.padding(.horizontal, 10)
.padding(.vertical, 8)
.background(Color(.secondarySystemBackground))
.clipShape(RoundedRectangle(cornerRadius: 8))
}
}
#Preview {
KStreamingLiveChatView()
}
