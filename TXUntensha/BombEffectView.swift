import SwiftUI

/// 爆発フラッシュ＋すすで視界がふさがる演出
struct BombBlindOverlay: View {
    let flashProgress: Double
    let blindOpacity: Double

    var body: some View {
        ZStack {
            // すす・煙で画面を覆う
            Color.black.opacity(blindOpacity * 0.92)
            RadialGradient(
                colors: [
                    Color(red: 0.25, green: 0.12, blue: 0.05).opacity(blindOpacity * 0.55),
                    Color.black.opacity(blindOpacity * 0.85),
                ],
                center: .center,
                startRadius: 20,
                endRadius: 520
            )

            if flashProgress > 0.01 {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { timeline in
                    let t = timeline.date.timeIntervalSinceReferenceDate
                    Canvas { context, size in
                        drawBurst(context: context, size: size, progress: flashProgress, time: t)
                    }
                }

                Color.white.opacity(flashProgress * 0.85)
                Color.orange.opacity(flashProgress * 0.35)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func drawBurst(context: GraphicsContext, size: CGSize, progress: Double, time: Double) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.42)
        let radius = max(size.width, size.height) * (0.15 + (1 - progress) * 0.55)
        for i in 0..<16 {
            let angle = Double(i) / 16.0 * .pi * 2 + time * 2
            let len = radius * (0.55 + Double(i % 3) * 0.15)
            var path = Path()
            path.move(to: center)
            path.addLine(
                to: CGPoint(
                    x: center.x + cos(angle) * len,
                    y: center.y + sin(angle) * len
                )
            )
            context.stroke(
                path,
                with: .color(Color.yellow.opacity(0.35 * progress)),
                style: StrokeStyle(lineWidth: 6, lineCap: .round)
            )
        }
        context.fill(
            Path(ellipseIn: CGRect(
                x: center.x - radius * 0.2,
                y: center.y - radius * 0.2,
                width: radius * 0.4,
                height: radius * 0.4
            )),
            with: .color(Color.white.opacity(0.55 * progress))
        )
    }
}
