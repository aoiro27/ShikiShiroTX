import SwiftUI

/// 運転台の主役：縦型シフトレバー（右サイド用）
struct NotchControl: View {
    let notch: Int
    let notchMin: Int
    let notchMax: Int
    let title: String
    let knob: String
    let color: Color
    var isSuperBoosting: Bool = false
    let onChange: (Int) -> Void

    private var steps: Int { max(1, notchMax - notchMin) }

    var body: some View {
        VStack(spacing: 8) {
            header

            GeometryReader { geo in
                let rail = railMetrics(in: geo.size)
                ZStack {
                    bandColors(rail: rail)

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color.black.opacity(0.9), Color(white: 0.12)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                        .frame(width: 22, height: rail.trackLength + 10)
                        .position(x: rail.centerX, y: rail.midY)

                    ForEach(Array(notchMin...notchMax), id: \.self) { value in
                        tickMark(value: value, rail: rail)
                    }

                    if isSuperBoosting {
                        Capsule()
                            .stroke(Color.orange.opacity(0.75), lineWidth: 3)
                            .frame(width: 30, height: rail.trackLength + 22)
                            .position(x: rail.centerX, y: rail.midY)
                            .shadow(color: .orange.opacity(0.8), radius: 8)
                    }

                    knobView
                        .position(x: rail.centerX, y: yPosition(for: notch, rail: rail))
                        .shadow(
                            color: isSuperBoosting ? Color.orange.opacity(0.9) : color.opacity(0.5),
                            radius: isSuperBoosting ? 16 : 8,
                            y: 2
                        )
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            onChange(notchValue(from: value.location.y, rail: rail))
                        }
                )
            }
        }
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.subheadline.bold())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if isSuperBoosting {
                Text("スーパーかそく")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.orange.opacity(0.22))
                    .clipShape(Capsule())
            }
            Text(knob)
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private struct RailMetrics {
        let size: CGSize
        let top: CGFloat
        let bottom: CGFloat
        var trackLength: CGFloat { bottom - top }
        var midY: CGFloat { (top + bottom) / 2 }
        var centerX: CGFloat { size.width * 0.62 }
    }

    private func railMetrics(in size: CGSize) -> RailMetrics {
        let inset = max(28, size.height * 0.08)
        return RailMetrics(size: size, top: inset, bottom: size.height - inset)
    }

    private func yPosition(for value: Int, rail: RailMetrics) -> CGFloat {
        let t = CGFloat(notchMax - value) / CGFloat(steps)
        return rail.top + t * rail.trackLength
    }

    private func notchValue(from y: CGFloat, rail: RailMetrics) -> Int {
        let clamped = min(rail.bottom, max(rail.top, y))
        let t = (clamped - rail.top) / max(1, rail.trackLength)
        let raw = Double(notchMax) - Double(t) * Double(steps)
        return min(notchMax, max(notchMin, Int(raw.rounded())))
    }

    private func bandColors(rail: RailMetrics) -> some View {
        let w: CGFloat = 12
        return ZStack {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color.red.opacity(0.6), Color.red.opacity(0.12)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: w, height: rail.trackLength * 0.45)
                .position(x: rail.centerX, y: rail.top + rail.trackLength * 0.225)

            Capsule()
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.45, green: 0.3, blue: 0.85).opacity(0.2),
                            Color(red: 0.45, green: 0.3, blue: 0.85).opacity(0.7),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: w, height: rail.trackLength * 0.4)
                .position(x: rail.centerX, y: rail.bottom - rail.trackLength * 0.2)

            Capsule()
                .fill(Color.orange.opacity(isSuperBoosting ? 1 : 0.55))
                .frame(width: w + 2, height: 18)
                .position(x: rail.centerX, y: rail.bottom)
                .shadow(color: .orange.opacity(isSuperBoosting ? 0.95 : 0.35), radius: isSuperBoosting ? 12 : 4)
        }
    }

    private func tickMark(value: Int, rail: RailMetrics) -> some View {
        let y = yPosition(for: value, rail: rail)
        let active = value == notch
        let tickColor = colorFor(value)
        return ZStack {
            Text(tickLabel(value))
                .font(.system(size: active ? 13 : 10, weight: active ? .black : .bold, design: .rounded))
                .foregroundStyle(active ? tickColor : Color.white.opacity(0.42))
                .offset(x: -30)

            RoundedRectangle(cornerRadius: 1)
                .fill(active ? tickColor : Color.white.opacity(0.28))
                .frame(width: active ? 16 : 10, height: active ? 3 : 2)
                .offset(x: -10)
        }
        .position(x: rail.centerX, y: y)
    }

    private func tickLabel(_ value: Int) -> String {
        if value == notchMin { return "と" }
        if value < 0 { return "B\(abs(value))" }
        if value == 0 { return "N" }
        return "P\(value)"
    }

    private func colorFor(_ value: Int) -> Color {
        if value == notchMax { return .orange }
        if value < 0 { return Color(red: 1, green: 0.4, blue: 0.35) }
        if value == 0 { return Color(white: 0.72) }
        return Color(red: 0.65, green: 0.5, blue: 0.95)
    }

    private var knobView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.97), Color(white: 0.78), Color(white: 0.58)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 76, height: 44)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.black.opacity(0.35), lineWidth: 1)
                )

            VStack(spacing: 2) {
                Capsule()
                    .fill(Color.black.opacity(0.22))
                    .frame(width: 40, height: 3)
                Text(knob)
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(Color(white: 0.12))
            }
        }
        .overlay(alignment: .leading) {
            Circle()
                .fill(isSuperBoosting ? Color.orange : color)
                .frame(width: 11, height: 11)
                .shadow(color: (isSuperBoosting ? Color.orange : color).opacity(0.85), radius: 5)
                .offset(x: -3)
        }
    }
}
