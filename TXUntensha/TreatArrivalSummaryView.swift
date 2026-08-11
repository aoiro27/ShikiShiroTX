import SwiftUI

/// 駅到着（complete.mp3）時のお菓子集計パネル
struct TreatArrivalSummaryView: View {
    let summary: ArrivalTreatSummary

    var body: some View {
        VStack(spacing: 14) {
            Text(summary.isTerminal ? "しゅうてん とうちゃく！" : "えきに とうちゃく！")
                .font(.title2.bold())
                .foregroundStyle(.orange)

            Text("\(summary.stationName) えき")
                .font(.title.bold())

            Text(summary.isTerminal ? "ぜんぶの おやつ" : "このくかんで とった おやつ")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.75))

            HStack(spacing: 10) {
                ForEach(TreatCatalog.imageNames, id: \.self) { name in
                    VStack(spacing: 4) {
                        Image(name)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 52, height: 52)
                        Text("\(summary.count(for: name))")
                            .font(.title3.bold().monospacedDigit())
                        Text("こ")
                            .font(.caption.bold())
                            .foregroundStyle(.white.opacity(0.65))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 4)

            HStack(spacing: 6) {
                Text("ごうけい")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
                Text("\(summary.legTotal)")
                    .font(.largeTitle.bold().monospacedDigit())
                    .foregroundStyle(Color(red: 1, green: 0.85, blue: 0.35))
                Text("こ")
                    .font(.title3.bold())
                if summary.isTerminal == false, summary.totalAll != summary.legTotal {
                    Text("（ぜんぶ \(summary.totalAll) こ）")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .padding(.top, 2)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.black.opacity(0.82))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color.orange.opacity(0.55), lineWidth: 2)
                )
        )
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }
}
