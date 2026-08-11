import AVFoundation
import SwiftUI

/// AVPlayerViewController より軽い、AVPlayerLayer 直結の表示。
struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspectFill
        view.backgroundColor = .black
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
    }
}

final class PlayerContainerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
    }
}

/// ドア開閉：ライブ映像を中央から左右に割る（スナップショット不要で毎回動く）
struct DoorSplitVideoView: View {
    let player: AVPlayer
    let doorsOpen: Bool

    @State private var progress: CGFloat = 0

    private let animationDuration: Double = 1.15

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            // 1.0 で左右の扉が画面外まで完全に開く
            let gap = progress * w

            ZStack {
                interiorView
                    .opacity(Double(min(1, progress * 1.25)))

                PlayerLayerView(player: player)
                    .mask {
                        HStack(spacing: gap) {
                            Rectangle()
                            Rectangle()
                        }
                        .frame(width: w, height: geo.size.height)
                    }
                    .opacity(progress >= 0.98 ? 0 : 1)
                    .overlay {
                        // 切れ目の影
                        HStack(spacing: gap) {
                            doorSeam(isLeft: true)
                            doorSeam(isLeft: false)
                        }
                        .frame(width: w, height: geo.size.height)
                        .allowsHitTesting(false)
                        .opacity(progress > 0.02 && progress < 0.98 ? 1 : 0)
                    }
            }
            .frame(width: w, height: geo.size.height)
            .clipped()
        }
        .onAppear {
            progress = doorsOpen ? 1 : 0
        }
        .onChange(of: doorsOpen) { _, open in
            withAnimation(.easeInOut(duration: animationDuration)) {
                progress = open ? 1 : 0
            }
        }
    }

    private func doorSeam(isLeft: Bool) -> some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: isLeft
                        ? [Color.black.opacity(0.0), Color.black.opacity(0.45)]
                        : [Color.black.opacity(0.45), Color.black.opacity(0.0)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(width: 14)
            .frame(maxWidth: .infinity, alignment: isLeft ? .trailing : .leading)
    }

    private var interiorView: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.12, green: 0.12, blue: 0.16),
                    Color(red: 0.24, green: 0.2, blue: 0.3),
                    Color(red: 0.1, green: 0.1, blue: 0.14),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            VStack {
                Spacer()
                Rectangle()
                    .fill(Color(red: 0.95, green: 0.82, blue: 0.2))
                    .frame(height: 10)
                    .padding(.bottom, 40)
            }
            Text("ホーム")
                .font(.system(size: 44, weight: .heavy, design: .rounded))
                .foregroundStyle(.white.opacity(0.2))
        }
    }
}
