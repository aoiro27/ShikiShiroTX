import SwiftUI

/// 最高速時の風・画面端スピードライン（素材なし）
struct SuperSpeedEffectView: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                drawEdgeWind(context: context, size: size, time: t, isLeft: true)
                drawEdgeWind(context: context, size: size, time: t, isLeft: false)
                drawCenterStreaks(context: context, size: size, time: t)
            }
        }
        .allowsHitTesting(false)
        .overlay {
            // 左右のビネット（風で視界が流れる感じ）
            HStack(spacing: 0) {
                LinearGradient(
                    colors: [Color.white.opacity(0.18), .clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 56)
                Spacer()
                LinearGradient(
                    colors: [.clear, Color.white.opacity(0.18)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 56)
            }
            .allowsHitTesting(false)
        }
        .overlay(alignment: .top) {
            Text("スーパーかそく")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .shadow(color: .orange.opacity(0.9), radius: 8)
                .padding(.top, 72)
                .opacity(0.9)
        }
    }

    private func drawEdgeWind(context: GraphicsContext, size: CGSize, time: Double, isLeft: Bool) {
        let bandWidth = size.width * 0.22
        let count = 18
        for i in 0..<count {
            let phase = Double(i) / Double(count)
            let speed = 1.6 + Double(i % 5) * 0.35
            let y = (phase + time * speed).truncatingRemainder(dividingBy: 1.0) * (size.height + 40) - 20
            let len = 28 + CGFloat(i % 4) * 16
            let xBase: CGFloat = isLeft ? 8 : size.width - 8 - len
            let wobble = sin(time * 8 + Double(i)) * 4
            let x = xBase + (isLeft ? wobble : -wobble)
            var path = Path()
            path.move(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x + (isLeft ? len : -len), y: y))
            context.stroke(
                path,
                with: .color(Color.white.opacity(0.22 + Double(i % 3) * 0.08)),
                style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
            )
        }

        // 端のぼかし帯
        let rect = CGRect(
            x: isLeft ? 0 : size.width - bandWidth,
            y: 0,
            width: bandWidth,
            height: size.height
        )
        context.fill(
            Path(rect),
            with: .linearGradient(
                Gradient(colors: isLeft
                    ? [Color.cyan.opacity(0.12), .clear]
                    : [.clear, Color.cyan.opacity(0.12)]),
                startPoint: CGPoint(x: rect.minX, y: 0),
                endPoint: CGPoint(x: rect.maxX, y: 0)
            )
        )
    }

    private func drawCenterStreaks(context: GraphicsContext, size: CGSize, time: Double) {
        let count = 10
        for i in 0..<count {
            let phase = Double(i) / Double(count)
            let y = (phase * 1.7 + time * 2.4).truncatingRemainder(dividingBy: 1.0) * size.height
            let midX = size.width * 0.5
            let spread = size.width * (0.15 + Double(i % 3) * 0.05)
            var path = Path()
            path.move(to: CGPoint(x: midX - spread, y: y))
            path.addLine(to: CGPoint(x: midX + spread, y: y))
            context.stroke(
                path,
                with: .color(Color.white.opacity(0.08)),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
            )
        }
    }
}
