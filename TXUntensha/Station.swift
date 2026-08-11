import Foundation

struct Station: Identifiable, Hashable {
    let id: String
    let name: String
    let km: Double?
    /// 駅に電車が入る時間
    let enterTime: TimeInterval
    /// 実際に停車してドアを扱う時間（通過駅は nil）
    let doorTime: TimeInterval?
    let isStop: Bool
    var isTerminal: Bool = false

    /// キロてい補間など、路線上の位置の基準（入駅時刻）
    var time: TimeInterval { enterTime }

    /// 到着・ドア開閉の基準時刻
    var haltTime: TimeInterval { doorTime ?? enterTime }
}

enum TXRoute {
    static let stations: [Station] = [
        Station(id: "TX01", name: "あきはばら", km: 0, enterTime: 36, doorTime: 36, isStop: true),
        Station(id: "TX02", name: "しんおかちまち", km: 1.6, enterTime: 147, doorTime: 170, isStop: true),
        Station(id: "TX03", name: "あさくさ", km: 3.1, enterTime: 304, doorTime: 325, isStop: true),
        Station(id: "TX04", name: "みなみせんじゅ", km: 5.6, enterTime: 486, doorTime: 508, isStop: true),
        Station(id: "TX05", name: "きたせんじゅ", km: 7.5, enterTime: 636, doorTime: 657, isStop: true),
        Station(id: "TX06", name: "あおい", km: 10.6, enterTime: 834, doorTime: nil, isStop: false),
        Station(id: "TX07", name: "ろくちょう", km: 12, enterTime: 882, doorTime: nil, isStop: false),
        Station(id: "TX08", name: "やしお", km: 15.6, enterTime: 1028, doorTime: nil, isStop: false),
        Station(id: "TX09", name: "みさとちゅうおう", km: 19.3, enterTime: 1138, doorTime: nil, isStop: false),
        Station(id: "TX10", name: "みなみながれやま", km: 22.1, enterTime: 1240, doorTime: 1268, isStop: true),
        Station(id: "TX11", name: "ながれやまセントラルパーク", km: nil, enterTime: 1398, doorTime: nil, isStop: false),
        Station(id: "TX12", name: "ながれやまおおたかのもり", km: 26.5, enterTime: 1471, doorTime: 1493, isStop: true),
        Station(id: "TX13", name: "かしわのはキャンパス", km: nil, enterTime: 1649, doorTime: nil, isStop: false),
        Station(id: "TX14", name: "かしわたなか", km: 32, enterTime: 1707, doorTime: nil, isStop: false),
        Station(id: "TX15", name: "もりや", km: 37.7, enterTime: 1880, doorTime: 1902, isStop: true),
        Station(id: "TX16", name: "みらいだいら", km: 44.3, enterTime: 2150, doorTime: nil, isStop: false),
        Station(id: "TX17", name: "みどりの", km: 48.6, enterTime: 2275, doorTime: nil, isStop: false),
        Station(id: "TX18", name: "ばんぱくきねんこうえん", km: 51.8, enterTime: 2367, doorTime: nil, isStop: false),
        Station(id: "TX19", name: "けんきゅうがくえん", km: 55.6, enterTime: 2478, doorTime: nil, isStop: false),
        Station(id: "TX20", name: "つくば", km: 58.3, enterTime: 2593, doorTime: 2616, isStop: true, isTerminal: true),
    ]

    static let warnBefore: TimeInterval = 28
    /// 停車時刻を過ぎてから到着判定できる余裕
    static let stopWindow: TimeInterval = 12
}
