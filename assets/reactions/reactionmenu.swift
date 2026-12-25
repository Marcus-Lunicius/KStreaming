import Foundation

struct StreamReaction: Identifiable, Hashable {
    let id: String
    let label: String
    let emoji: String
    let svgMarkup: String
}

struct ActiveReaction: Identifiable {
    let id = UUID()
    let reaction: StreamReaction
    let xOffset: CGFloat
}

extension StreamReaction {
    static let defaults: [StreamReaction] = [
        StreamReaction(
            id: "scratch_cat",
            label: "Cat",
            emoji: "",
            svgMarkup: """
            <svg viewBox="0 0 100 100" xmlns="http://w3.org">
              <g>
                <animateTransform attributeName="transform" type="scale" values="0.8;1.15;1" dur="0.45s" repeatCount="indefinite" additive="sum"/>
                <circle cx="50" cy="54" r="34" fill="#FFAB19" stroke="#000" stroke-width="3"/>
                <polygon points="22,30 16,8 40,22" fill="#FFAB19" stroke="#000" stroke-width="3"/>
                <polygon points="78,30 84,8 60,22" fill="#FFAB19" stroke="#000" stroke-width="3"/>
                <ellipse cx="38" cy="48" rx="5" ry="7" fill="#FFF" stroke="#000" stroke-width="2"/>
                <ellipse cx="62" cy="48" rx="5" ry="7" fill="#FFF" stroke="#000" stroke-width="2"/>
                <circle cx="39" cy="48" r="2.5" fill="#000"/>
                <circle cx="61" cy="48" r="2.5" fill="#000"/>
                <polygon points="46,56 54,56 50,61" fill="#FF6680"/>
                <path d="M 38 66 Q 50 78 62 66" fill="none" stroke="#000" stroke-width="3" stroke-linecap="round"/>
              </g>
            </svg>
            """
        ),
        StreamReaction(
            id: "heart",
            label: "Love",
            emoji: "",
            svgMarkup: """
            <svg viewBox="0 0 100 100" xmlns="http://w3.org">
              <path d="M50 85 C20 62 10 42 10 28 A20 20 0 0 1 50 24 A20 20 0 0 1 90 28 C90 42 80 62 50 85 Z" fill="#FF2D55">
                <animateTransform attributeName="transform" type="scale" values="0.85;1.15;0.95;1.1;0.85" dur="0.8s" repeatCount="indefinite" transform-origin="50 50"/>
              </path>
            </svg>
            """
        ),
        StreamReaction(
            id: "fire",
            label: "Hype",
            emoji: "",
            svgMarkup: """
            <svg viewBox="0 0 100 100" xmlns="http://w3.org">
              <path d="M50 10 C68 32 82 46 82 66 A32 32 0 0 1 18 66 C18 48 30 36 38 26 C36 38 44 42 46 34 C44 24 48 16 50 10 Z" fill="#FF9500">
                <animate attributeName="fill" values="#FF9500;#FF3B30;#FFCC00;#FF9500" dur="0.7s" repeatCount="indefinite"/>
              </path>
              <path d="M50 42 C60 54 66 62 66 72 A16 16 0 0 1 34 72 C34 62 42 52 50 42 Z" fill="#FFF066"/>
            </svg>
            """
        ),
        StreamReaction(
            id: "star",
            label: "Star",
            emoji: "",
            svgMarkup: """
            <svg viewBox="0 0 100 100" xmlns="http://w3.org">
              <polygon points="50,8 63,36 94,40 71,61 77,92 50,77 23,92 29,61 6,40 37,36" fill="#FFD60A" stroke="#FF9F0A" stroke-width="3">
                <animateTransform attributeName="transform" type="rotate" from="0 50 50" to="360 50 50" dur="2s" repeatCount="indefinite"/>
              </polygon>
            </svg>
            """
        )
    ]
}
