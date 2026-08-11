import SwiftUI

/// 格闘ゲーム風の COMBO 表示
struct ComboDisplayView: View {
    let combo: Int
    let pulse: Int

    @State private var punchScale: CGFloat = 1
    @State private var flashOpacity: Double = 0
    @State private var slant: Double = -8

    private var accent: Color {
        switch combo {
        case 0..<5: return Color(red: 1, green: 0.92, blue: 0.35)
        case 5..<10: return Color(red: 1, green: 0.7, blue: 0.2)
        case 10..<20: return Color(red: 1, green: 0.4, blue: 0.2)
        default: return Color(red: 1, green: 0.2, blue: 0.45)
        }
    }

    private var titleText: String {
        switch combo {
        case 0..<5: return "COMBO!"
        case 5..<10: return "GREAT COMBO!"
        case 10..<20: return "SUPER COMBO!"
        default: return "HYPER COMBO!"
        }
    }

    var body: some View {
        Group {
            if combo >= 2 {
                VStack(alignment: .trailing, spacing: -4) {
                    Text(titleText)
                        .font(.system(size: combo >= 10 ? 22 : 18, weight: .black, design: .rounded))
                        .foregroundStyle(accent)
                        .shadow(color: accent.opacity(0.9), radius: 6)
                        .shadow(color: .black.opacity(0.7), radius: 2, y: 1)

                    HStack(alignment: .lastTextBaseline, spacing: 2) {
                        Text("\(combo)")
                            .font(.system(size: 72, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [.white, accent],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .shadow(color: accent.opacity(0.95), radius: 10)
                            .shadow(color: .black.opacity(0.85), radius: 3, y: 2)
                            .overlay {
                                Text("\(combo)")
                                    .font(.system(size: 72, weight: .black, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.clear)
                                    .shadow(color: .white.opacity(flashOpacity), radius: 0)
                            }

                        Text("HIT")
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white.opacity(0.9))
                            .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
                            .padding(.bottom, 12)
                    }
                    .scaleEffect(punchScale, anchor: .bottomTrailing)
                }
                .rotationEffect(.degrees(slant))
                .padding(.trailing, 10)
                .padding(.bottom, 28)
                .allowsHitTesting(false)
                .transition(.scale.combined(with: .opacity))
                .onChange(of: pulse) { _, _ in
                    punch()
                }
                .onAppear {
                    punch()
                }
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.55), value: combo >= 2)
    }

    private func punch() {
        punchScale = 1.35
        flashOpacity = 1
        slant = Double.random(in: -12...(-4))
        withAnimation(.spring(response: 0.28, dampingFraction: 0.45)) {
            punchScale = 1
        }
        withAnimation(.easeOut(duration: 0.25)) {
            flashOpacity = 0
        }
    }
}
