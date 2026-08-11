import Foundation
import SwiftUI

struct FloatingTreat: Identifiable, Equatable {
    let id: UUID
    let imageName: String
    let isBomb: Bool
    /// 横位置 0...1
    let x: CGFloat
    let createdAt: Date
    /// 画面上から下まで落ちる秒数
    let fallDuration: TimeInterval

    static let imageNames = ["Treat1", "Treat2", "Treat3", "Treat4", "Treat5"]
    static let bombImageName = "Bomb"

    /// 出現時は画面の少し上から
    private let startY: CGFloat = -0.18

    func y(at date: Date) -> CGFloat {
        let elapsed = max(0, date.timeIntervalSince(createdAt))
        let progress = CGFloat(elapsed / max(0.1, fallDuration))
        return startY + progress * 1.45
    }

    func isOffscreen(at date: Date) -> Bool {
        y(at: date) > 1.2
    }
}

struct ArrivalTreatSummary: Equatable {
    let stationName: String
    let isTerminal: Bool
    /// この区間で取った種類別カウント
    let counts: [String: Int]
    /// ゲーム開始からの合計
    let totalAll: Int

    var legTotal: Int {
        TreatCatalog.imageNames.reduce(0) { $0 + (counts[$1] ?? 0) }
    }

    func count(for imageName: String) -> Int {
        counts[imageName] ?? 0
    }
}

enum TreatCatalog {
    /// たまに爆弾（通常〜12%、スーパー時〜18%）
    static func randomItem(preferBombChance: Double) -> (imageName: String, isBomb: Bool) {
        if Double.random(in: 0...1) < preferBombChance {
            return (FloatingTreat.bombImageName, true)
        }
        return (imageNames.randomElement()!, false)
    }

    static let imageNames = FloatingTreat.imageNames

    static func emptyCounts() -> [String: Int] {
        Dictionary(uniqueKeysWithValues: imageNames.map { ($0, 0) })
    }
}
