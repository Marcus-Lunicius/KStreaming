import SwiftUI

struct FloatingReactionBubble: View {
    let item: ActiveReaction
    let onComplete: () -> Void

    @State private var floatUp = false
    @State private var fadeOut = false

    var body: some View {
        AnimatedSVGView(svgMarkup: item.reaction.svgMarkup)
            .frame(width: 68, height: 68)
            .offset(x: item.xOffset, y: floatUp ? -280 : 0)
            .scaleEffect(floatUp ? 1.15 : 0.6)
            .opacity(fadeOut ? 0 : 1)
            .onAppear {
                withAnimation(.easeOut(duration: 2.2)) {
                    floatUp = true
                }
                withAnimation(.easeIn(duration: 0.6).delay(1.6)) {
                    fadeOut = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.25) {
                    onComplete()
                }
            }
    }
}

struct KStreamingReactionsOverlay: View {
    @State private var showReactionList = false
    @State private var activeReactions: [ActiveReaction] = []
    let reactions = StreamReaction.defaults

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            // Floating animated SVGs
            ZStack(alignment: .bottom) {
                ForEach(activeReactions) { item in
                    FloatingReactionBubble(item: item) {
                        activeReactions.removeAll { $0.id == item.id }
                    }
                }
            }
            .frame(width: 140, height: 340)
            .padding(.bottom, 76)
            .padding(.trailing, 16)
            .allowsHitTesting(false)

            // Bottom Reaction Bar
            VStack(alignment: .trailing, spacing: 10) {
                if showReactionList {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(reactions) { reaction in
                                Button {
                                    triggerReaction(reaction)
                                } label: {
                                    VStack(spacing: 4) {
                                        Text(reaction.emoji)
                                            .font(.title2)
                                        Text(reaction.label)
                                            .font(.caption2)
                                            .foregroundStyle(.white)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                    }
                    .frame(maxWidth: 300)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                // Happy Face Emoji Toggle Button
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        showReactionList.toggle()
                    }
                } label: {
                    Text("(:])")
                        .font(.title2)
                        .frame(width: 48, height: 48)
                        .background(.ultraThinMaterial, in: Circle())
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.25), lineWidth: 1)
                        )
                        .shadow(radius: 4)
                }
                .accessibilityLabel("Show reactions")
            }
            .padding(16)
        }
    }

    private func triggerReaction(_ reaction: StreamReaction) {
        let randomX = CGFloat.random(in: -35...35)
        let active = ActiveReaction(reaction: reaction, xOffset: randomX)
        activeReactions.append(active)
    }
}
