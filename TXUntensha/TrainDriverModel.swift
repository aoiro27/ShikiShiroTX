import AVFoundation
import AudioToolbox
import SwiftUI

@MainActor
final class TrainDriverModel: ObservableObject {
    enum Phase {
        case title
        case driving
        case atStation
        case finished
    }

    enum PlayMode {
        case normal
        case treatHunt
    }

    enum ToastStyle {
        case normal, warn, ok
    }

    @Published var phase: Phase = .title
    @Published var playMode: PlayMode = .normal
    @Published var notch: Int = 0
    @Published var speedKmh: Int = 0
    @Published var currentKmText: String = "0.0"
    @Published var toast: String?
    @Published var toastStyle: ToastStyle = .normal
    @Published var doorsOpen = false
    @Published var canUseDoor = false
    @Published var nextLabel = "つぎのえき"
    @Published var nextName = "—"
    @Published var nextMeta = ""
    @Published var treatCount = 0
    @Published var floatingTreats: [FloatingTreat] = []
    /// 区間（しゅっぱつ〜とうちゃく）ごとの種類別カウント
    @Published var legTreatCounts: [String: Int] = TreatCatalog.emptyCounts()
    /// ゲーム開始からの種類別カウント
    private var totalTreatCounts: [String: Int] = TreatCatalog.emptyCounts()
    @Published var arrivalTreatSummary: ArrivalTreatSummary?
    /// 爆発フラッシュ 1→0
    @Published var bombFlash: Double = 0
    /// すすで見えなくなる度合い 0...1
    @Published var bombBlindOpacity: Double = 0

    let player: AVPlayer
    private var timeObserver: Any?
    private var toastTask: Task<Void, Never>?
    private var treatSpawnTask: Task<Void, Never>?
    private var bombBlindTask: Task<Void, Never>?
    private var arrivalSummaryTask: Task<Void, Never>?
    private let bombBlindSeconds: TimeInterval = 4.0
    private let bombChanceNormal = 0.12
    private let bombChanceSuper = 0.18
    /// 連続でおやつを取った回数（爆弾でリセット）
    @Published var treatCombo = 0
    /// COMBO表示のパンチ用カウンタ
    @Published var comboPulse = 0
    private var lastWarnedId: String?
    private var lastPassedId: String?
    private var celebratedId: String?
    private var currentStation: Station?
    private var appliedRate: Float = -999
    private var smoothedSpeed: Double = 0
    private var lastHudSecond: Int = -1

    /// コンボ3ごとにおよその難易度ランクが上がる
    private var comboRank: Int { treatCombo / 3 }

    private var maxFloatingTreats: Int {
        let base = isSuperBoosting ? 5 : 2
        return min(10, base + comboRank)
    }

    private var spawnIntervalSeconds: Double {
        let base = isSuperBoosting ? 0.22 : 4.0
        let faster = Double(comboRank) * (isSuperBoosting ? 0.02 : 0.45)
        return max(isSuperBoosting ? 0.12 : 1.2, base - faster)
    }

    private var treatsPerSpawn: Int {
        let base = isSuperBoosting ? 3 : 1
        return min(5, base + comboRank / 2)
    }

    private var bombSpawnChance: Double {
        let base = isSuperBoosting ? bombChanceSuper : bombChanceNormal
        return min(0.38, base + Double(comboRank) * 0.035)
    }

    private var maxBombsOnScreen: Int {
        min(4, 1 + comboRank / 2)
    }

    let notchMin = -4
    let notchMax = 4

    /// 再生中のレート切替。最高 3 倍まで。
    private let rates: [Int: Float] = [
        -4: 0,
        -3: 0.5,
        -2: 0.75,
        -1: 1.0,
        0: 1.0,
        1: 1.25,
        2: 1.75,
        3: 2.25,
        4: 3.0,
    ]

    private let speedTable: [Int: Double] = [
        -4: 0,
        -3: 20,
        -2: 35,
        -1: 55,
        0: 30,
        1: 70,
        2: 100,
        3: 140,
        4: 180,
    ]

    init() {
        if let url = Bundle.main.url(forResource: "videoplayback", withExtension: "mp4") {
            let item = AVPlayerItem(url: url)
            item.preferredForwardBufferDuration = 3
            player = AVPlayer(playerItem: item)
        } else {
            player = AVPlayer()
        }
        player.actionAtItemEnd = .pause
        player.automaticallyWaitsToMinimizeStalling = false

        // 10Hz → 4Hz。UI 再描画を抑える
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            self?.handleTime(time.seconds)
        }
    }

    deinit {
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
    }

    var notchTitle: String {
        if notch == notchMin { return "とまる" }
        if notch < 0 { return "ブレーキ B\(abs(notch))" }
        if notch == 0 { return "ニュートラル" }
        return "かそく P\(notch)"
    }

    var notchKnob: String {
        if notch == notchMin { return "と" }
        if notch < 0 { return "B\(abs(notch))" }
        if notch == 0 { return "N" }
        return "P\(notch)"
    }

    var notchColor: Color {
        if notch == notchMin { return Color(red: 1, green: 0.35, blue: 0.35) }
        if notch < 0 { return Color(red: 1, green: 0.56, blue: 0.52) }
        if notch == 0 { return Color(white: 0.66) }
        return Color(red: 0.61, green: 0.43, blue: 0.8)
    }

    var doorButtonTitle: String {
        doorsOpen ? "ドアをとじる" : "ドアをあける"
    }

    var isTreatMode: Bool { playMode == .treatHunt }

    var isSuperBoosting: Bool {
        isTreatMode && phase == .driving && notch >= notchMax
    }

    func startGame(mode: PlayMode) {
        guard let first = TXRoute.stations.first else { return }
        playMode = mode
        phase = .atStation
        currentStation = first
        celebratedId = first.id
        canUseDoor = true
        doorsOpen = false
        notch = notchMin
        seek(to: first.haltTime)
        pausePlayback()
        treatCount = 0
        treatCombo = 0
        floatingTreats = []
        legTreatCounts = TreatCatalog.emptyCounts()
        totalTreatCounts = TreatCatalog.emptyCounts()
        arrivalTreatSummary = nil
        clearBombBlind()
        stopTreatSpawning()
        let tip = mode == .treatHunt
            ? "ドアをとじるとしゅっぱつ！おやつをとって、ばくだんにはきをつけてね"
            : "ドアをとじるとしゅっぱつ！"
        showToast("\(first.name) えきです。\(tip)", style: .ok, seconds: 3.5)
        UIApplication.shared.isIdleTimerDisabled = true
        openDoorsAnimated(after: 0.2)
    }

    func returnToTitle() {
        stopTreatSpawning()
        clearBombBlind()
        clearArrivalTreatSummary()
        floatingTreats = []
        legTreatCounts = TreatCatalog.emptyCounts()
        totalTreatCounts = TreatCatalog.emptyCounts()
        treatCount = 0
        treatCombo = 0
        Sound.stopMuteki()
        pausePlayback()
        phase = .title
        playMode = .normal
        canUseDoor = false
        doorsOpen = false
        currentStation = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }

    func setNotch(_ value: Int) {
        guard phase == .driving else {
            if notch != notchMin {
                notch = notchMin
            }
            Sound.stopMuteki()
            return
        }
        let wasBoosting = isSuperBoosting
        let next = min(notchMax, max(notchMin, value))
        if next != notch {
            notch = next
            applyPlayback()
            Sound.gearchange()
        }
        updateMutekiSound()
        if isTreatMode, isSuperBoosting, !wasBoosting {
            startTreatSpawning()
            burstTreatRain(count: 5)
            showToast("スーパーかそく！！", style: .ok, seconds: 1.5)
        }
    }

    func nudgePower() { setNotch(notch + 1) }
    func nudgeBrake() { setNotch(notch - 1) }

    func activateSuperBoost() {
        guard isTreatMode, phase == .driving else { return }
        setNotch(notchMax)
        showToast("スーパーかそく！！", style: .ok, seconds: 1.5)
    }

    private func updateMutekiSound() {
        if isSuperBoosting {
            Sound.startMuteki()
        } else {
            Sound.stopMuteki()
        }
    }

    func emergencyStop() {
        guard phase == .driving else { return }
        setNotch(notchMin)
        showToast("きゅうていし", style: .warn, seconds: 1.5)
    }

    func toggleDoor() {
        guard canUseDoor else { return }
        doorsOpen.toggle()
        Sound.door()
        if doorsOpen {
            showToast("ドアがあきました", seconds: 1.5)
        } else {
            showToast("ドアがしまりました", seconds: 1.2)
            // とじたら自動しゅっぱつ（しゅうてん以外）
            if phase == .atStation, currentStation?.isTerminal != true {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { [weak self] in
                    self?.depart()
                }
            }
        }
    }

    func depart() {
        guard phase == .atStation else { return }
        if currentStation?.isTerminal == true { return }
        if doorsOpen { return }
        clearArrivalTreatSummary()
        legTreatCounts = TreatCatalog.emptyCounts()
        treatCombo = 0
        phase = .driving
        currentStation = nil
        canUseDoor = false
        doorsOpen = false
        notch = 0
        applyPlayback()
        showToast("しゅっぱつします！", seconds: 1.6)
        Sound.beep()
        if isTreatMode {
            startTreatSpawning()
        }
    }

    /// 任意のえきのタイムコードへジャンプ
    func jumpToStation(_ station: Station) {
        if phase == .title {
            UIApplication.shared.isIdleTimerDisabled = true
        }

        lastWarnedId = station.id
        lastPassedId = station.isStop ? nil : station.id
        celebratedId = station.isStop ? station.id : nil
        notch = notchMin
        smoothedSpeed = 0
        speedKmh = 0
        seek(to: station.isStop ? station.haltTime : station.enterTime)
        pausePlayback()

        if station.isStop {
            currentStation = station
            canUseDoor = true
            doorsOpen = false
            if station.isTerminal {
                phase = .finished
                showToast("しゅうてん \(station.name) えきです", style: .ok, seconds: 2.8)
            } else {
                phase = .atStation
                showToast("\(station.name) えきにきました", style: .ok, seconds: 2.8)
            }
            openDoorsAnimated(after: 0.05)
        } else {
            currentStation = nil
            doorsOpen = false
            canUseDoor = false
            phase = .driving
            showToast("\(station.name)（つうか）にきました。かそくですすんでね", style: .ok, seconds: 2.8)
            if isTreatMode {
                startTreatSpawning()
            }
        }

        lastHudSecond = -1
        updateNextStationUI(station.isStop ? station.haltTime : station.enterTime)
        Sound.beep()
    }

    func collectTreat(_ id: UUID) {
        guard isTreatMode else { return }
        guard let index = floatingTreats.firstIndex(where: { $0.id == id }) else { return }
        let item = floatingTreats[index]
        floatingTreats.remove(at: index)
        if item.isBomb {
            treatCombo = 0
            triggerBombHit()
            return
        }
        treatCount += 1
        treatCombo += 1
        comboPulse += 1
        legTreatCounts[item.imageName, default: 0] += 1
        totalTreatCounts[item.imageName, default: 0] += 1
        Sound.get()
        if treatCount % 5 == 0, treatCombo % 3 != 0 {
            showToast("おやつ \(treatCount) こゲット！", style: .ok, seconds: 1.6)
        }
    }

    private func triggerBombHit() {
        Sound.explosion()
        showToast("ばくはつ！しばらくみえないよ", style: .warn, seconds: 2.0)
        bombFlash = 1
        bombBlindOpacity = 1
        bombBlindTask?.cancel()
        bombBlindTask = Task { @MainActor [weak self] in
            // フラッシュをすばやく減衰
            for step in 0..<8 {
                try? await Task.sleep(nanoseconds: 40_000_000)
                guard let self, !Task.isCancelled else { return }
                self.bombFlash = max(0, 1 - Double(step + 1) / 8)
            }
            self?.bombFlash = 0
            // すすで覆ったまま待つ
            let hold = UInt64(max(0.5, (self?.bombBlindSeconds ?? 4) - 0.8) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: hold)
            guard let self, !Task.isCancelled else { return }
            // 徐々に視界が戻る
            for step in 0..<12 {
                try? await Task.sleep(nanoseconds: 60_000_000)
                guard !Task.isCancelled else { return }
                self.bombBlindOpacity = max(0, 1 - Double(step + 1) / 12)
            }
            self.bombBlindOpacity = 0
        }
    }

    private func clearBombBlind() {
        bombBlindTask?.cancel()
        bombBlindTask = nil
        bombFlash = 0
        bombBlindOpacity = 0
    }

    private func startTreatSpawning() {
        guard isTreatMode else { return }
        treatSpawnTask?.cancel()
        treatSpawnTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled {
                let wait = max(0.05, self.spawnIntervalSeconds)
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self.spawnTreatIfNeeded()
            }
        }
    }

    private func stopTreatSpawning() {
        treatSpawnTask?.cancel()
        treatSpawnTask = nil
        floatingTreats = []
    }

    private func burstTreatRain(count: Int) {
        guard isTreatMode, phase == .driving else { return }
        let now = Date()
        floatingTreats.removeAll { $0.isOffscreen(at: now) }
        for _ in 0..<count {
            guard floatingTreats.count < maxFloatingTreats else { return }
            spawnOneTreat(stagger: Double.random(in: 0...0.35), forceTreat: true)
        }
    }

    private func spawnTreatIfNeeded() {
        guard isTreatMode, phase == .driving else { return }
        let now = Date()
        floatingTreats.removeAll { $0.isOffscreen(at: now) }
        let room = maxFloatingTreats - floatingTreats.count
        guard room > 0 else { return }
        let count = min(treatsPerSpawn, room)
        for i in 0..<count {
            spawnOneTreat(stagger: Double(i) * 0.05)
        }
    }

    private func spawnOneTreat(stagger: Double = 0, forceTreat: Bool = false) {
        guard floatingTreats.count < maxFloatingTreats else { return }
        let bombsOnScreen = floatingTreats.filter(\.isBomb).count
        let canSpawnBomb = bombsOnScreen < maxBombsOnScreen
        let chance: Double
        if forceTreat || !canSpawnBomb {
            chance = 0
        } else {
            chance = bombSpawnChance
        }
        let item = TreatCatalog.randomItem(preferBombChance: chance)
        let now = Date().addingTimeInterval(-stagger)
        let fallDuration: Double
        if isSuperBoosting {
            fallDuration = Double.random(in: 4.0...5.5)
        } else {
            fallDuration = Double.random(in: 4.2...6.0)
        }
        let treat = FloatingTreat(
            id: UUID(),
            imageName: item.imageName,
            isBomb: item.isBomb,
            x: CGFloat.random(in: 0.08...0.92),
            createdAt: now,
            fallDuration: fallDuration
        )
        floatingTreats.append(treat)
    }

    private func pausePlayback() {
        setPlaybackRate(0)
    }

    private func applyPlayback() {
        if phase != .driving {
            setPlaybackRate(0)
            return
        }
        let rate = rates[notch] ?? 0
        if notch <= notchMin || rate <= 0 {
            setPlaybackRate(0)
            return
        }
        setPlaybackRate(rate)
    }

    /// 再生中は rate だけ変える。play() すると一瞬 1.0 倍に戻ってカクつく。
    private func setPlaybackRate(_ rate: Float) {
        if abs(appliedRate - rate) < 0.001, abs(player.rate - rate) < 0.001 {
            return
        }

        if rate <= 0 {
            player.rate = 0
            appliedRate = 0
            return
        }

        let currentlyPlaying = player.timeControlStatus == .playing && player.rate > 0.01
        if currentlyPlaying {
            player.rate = rate
        } else {
            player.playImmediately(atRate: rate)
        }
        appliedRate = rate
    }

    private func seek(to seconds: TimeInterval) {
        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    private func handleTime(_ t: TimeInterval) {
        let target: Double
        if phase == .atStation || phase == .finished || notch <= notchMin {
            target = 0
        } else {
            target = speedTable[notch] ?? 0
        }
        smoothedSpeed += (target - smoothedSpeed) * 0.35
        let roundedSpeed = Int(smoothedSpeed.rounded())
        if roundedSpeed != speedKmh {
            speedKmh = roundedSpeed
        }

        let kmText = String(format: "%.1f", Self.interpolateKm(t))
        if kmText != currentKmText {
            currentKmText = kmText
        }

        // 駅案内は秒が変わったときだけ更新
        let sec = Int(t)
        if sec != lastHudSecond {
            lastHudSecond = sec
            updateNextStationUI(t)
        }

        guard phase == .driving else { return }

        if let nextStop = nextStop(after: t),
           t >= nextStop.enterTime - TXRoute.warnBefore,
           t < nextStop.haltTime,
           lastWarnedId != nextStop.id {
            lastWarnedId = nextStop.id
            let message = nextStop.isTerminal
                ? "しゅうてん \(nextStop.name) です！"
                : "まもなく \(nextStop.name) です！"
            showToast(message, style: .warn, seconds: 3.2)
        }

        for station in TXRoute.stations where !station.isStop {
            if abs(t - station.enterTime) < 1.2, lastPassedId != station.id {
                lastPassedId = station.id
                showToast("\(station.name) をつうか", seconds: 1.8)
            }
        }

        // ドア開閉は「停車時刻」に合わせる（入駅時刻ではない）
        if let arrived = stopStationReached(t) {
            enterStation(arrived)
        }
    }

    private func enterStation(_ station: Station) {
        stopTreatSpawning()
        clearBombBlind()
        Sound.stopMuteki()
        currentStation = station
        celebratedId = station.id
        canUseDoor = true
        doorsOpen = false
        notch = notchMin
        seek(to: station.haltTime)
        pausePlayback()

        if station.isTerminal {
            phase = .finished
            if isTreatMode {
                presentArrivalTreatSummary(station: station, isTerminal: true)
                Sound.complete()
            } else {
                showToast("しゅうてん \(station.name) にとうちゃく！おつかれさま！", style: .ok, seconds: 5)
            }
            UIApplication.shared.isIdleTimerDisabled = false
        } else {
            phase = .atStation
            if isTreatMode {
                presentArrivalTreatSummary(station: station, isTerminal: false)
                Sound.complete()
            } else {
                showToast("\(station.name) にとまりました！ドアをとじるとしゅっぱつ！", style: .ok, seconds: 2.8)
            }
        }
        openDoorsAnimated(after: 0.05)
    }

    private func presentArrivalTreatSummary(station: Station, isTerminal: Bool) {
        let summary = ArrivalTreatSummary(
            stationName: station.name,
            isTerminal: isTerminal,
            counts: isTerminal ? totalTreatCounts : legTreatCounts,
            totalAll: treatCount
        )
        arrivalTreatSummary = summary
        let tip = isTerminal
            ? "しゅうてん \(station.name)！ぜんぶで \(treatCount) こあつめられたよ！"
            : "\(station.name) にとまりました！"
        showToast(tip, style: .ok, seconds: isTerminal ? 5 : 2.8)

        arrivalSummaryTask?.cancel()
        arrivalSummaryTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64((isTerminal ? 8.0 : 5.5) * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            if self.arrivalTreatSummary?.stationName == summary.stationName {
                withAnimation(.easeOut(duration: 0.35)) {
                    self.arrivalTreatSummary = nil
                }
            }
        }
    }

    private func clearArrivalTreatSummary() {
        arrivalSummaryTask?.cancel()
        arrivalSummaryTask = nil
        arrivalTreatSummary = nil
    }

    /// false→true にして、ドア演出の onChange を必ず発火させる
    private func openDoorsAnimated(after delay: TimeInterval) {
        doorsOpen = false
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            guard self.canUseDoor else { return }
            self.doorsOpen = true
            Sound.door()
        }
    }

    /// 動画時刻が「停車時刻」に差し掛かったか（ドア演出の起点）
    private func stopStationReached(_ t: TimeInterval) -> Station? {
        TXRoute.stations.first { station in
            station.isStop
                && station.id != celebratedId
                && t >= station.haltTime
                && t <= station.haltTime + TXRoute.stopWindow
        }
    }

    private func nextStop(after t: TimeInterval) -> Station? {
        TXRoute.stations.first { $0.isStop && $0.haltTime + TXRoute.stopWindow >= t }
    }

    private func nextAny(after t: TimeInterval) -> Station? {
        TXRoute.stations.first { $0.enterTime + TXRoute.stopWindow >= t }
    }

    private func updateNextStationUI(_ t: TimeInterval) {
        guard let focus = nextStop(after: t) ?? nextAny(after: t) else {
            if nextLabel != "しゅうてん" { nextLabel = "しゅうてん" }
            if nextName != "つくば" { nextName = "つくば" }
            if nextMeta != "とうちゃくおめでとう！" { nextMeta = "とうちゃくおめでとう！" }
            return
        }

        let label: String
        let name: String
        let meta: String
        if focus.isStop {
            label = focus.isTerminal ? "しゅうてん" : "つぎのとまるえき"
            name = focus.name + "えき"
            let remain = max(0, focus.haltTime - t)
            meta = remain > 1 ? "あとやく \(Int(ceil(remain))) びょう" : "いまとまるばしょです"
        } else {
            label = "つぎ（つうか）"
            name = focus.name + "えき"
            meta = "とまらなくてだいじょうぶ"
        }
        if nextLabel != label { nextLabel = label }
        if nextName != name { nextName = name }
        if nextMeta != meta { nextMeta = meta }
    }

    func showToast(_ message: String, style: ToastStyle = .normal, seconds: Double = 2.5) {
        toast = message
        toastStyle = style
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if !Task.isCancelled {
                toast = nil
            }
        }
    }

    private static func interpolateKm(_ t: TimeInterval) -> Double {
        let stations = TXRoute.stations
        guard let first = stations.first else { return 0 }
        var prev = first
        for cur in stations.dropFirst() {
            if t < cur.time {
                let prevKm = resolvedKm(prev)
                let curKm = resolvedKm(cur)
                let r = (t - prev.time) / max(1, cur.time - prev.time)
                return prevKm + (curKm - prevKm) * r
            }
            prev = cur
        }
        return resolvedKm(stations.last ?? first)
    }

    private static func resolvedKm(_ station: Station) -> Double {
        if let km = station.km { return km }
        let known = TXRoute.stations.compactMap { s -> (TimeInterval, Double)? in
            guard let km = s.km else { return nil }
            return (s.time, km)
        }
        guard let before = known.last(where: { $0.0 <= station.time }),
              let after = known.first(where: { $0.0 >= station.time }),
              after.0 != before.0 else {
            return known.last(where: { $0.0 <= station.time })?.1
                ?? known.first?.1
                ?? 0
        }
        let r = (station.time - before.0) / (after.0 - before.0)
        return before.1 + (after.1 - before.1) * r
    }
}

enum Sound {
    private static var doorPlayer: AVAudioPlayer?
    private static var getPlayer: AVAudioPlayer?
    private static var completePlayer: AVAudioPlayer?
    private static var gearchangePlayer: AVAudioPlayer?
    private static var explosionPlayer: AVAudioPlayer?
    private static var mutekiPlayer: AVAudioPlayer?

    static func beep() {
        AudioServicesPlaySystemSound(1104)
    }

    static func chime() {
        AudioServicesPlaySystemSound(1117)
    }

    static func door() {
        play(resource: "door", ext: "mp3", into: &doorPlayer)
    }

    static func get() {
        play(resource: "get", ext: "mp3", into: &getPlayer)
    }

    static func complete() {
        play(resource: "complete", ext: "mp3", into: &completePlayer)
    }

    static func gearchange() {
        play(resource: "gearchange", ext: "mp3", into: &gearchangePlayer)
    }

    static func explosion() {
        play(resource: "explosion", ext: "mp3", into: &explosionPlayer, volume: 1.0, boostPlayback: true)
    }

    static func startMuteki() {
        if mutekiPlayer?.isPlaying == true { return }
        guard let url = Bundle.main.url(forResource: "muteki", withExtension: "wav") else {
            beep()
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            mutekiPlayer = try AVAudioPlayer(contentsOf: url)
            mutekiPlayer?.numberOfLoops = -1
            mutekiPlayer?.prepareToPlay()
            mutekiPlayer?.play()
        } catch {
            beep()
        }
    }

    static func stopMuteki() {
        mutekiPlayer?.stop()
        mutekiPlayer = nil
    }

    private static func play(
        resource: String,
        ext: String,
        into player: inout AVAudioPlayer?,
        volume: Float = 1.0,
        boostPlayback: Bool = false
    ) {
        guard let url = Bundle.main.url(forResource: resource, withExtension: ext) else {
            beep()
            return
        }
        do {
            if boostPlayback {
                // 爆発音などは他より大きく聞こえるよう playback で鳴らす
                try AVAudioSession.sharedInstance().setCategory(.playback, options: [.mixWithOthers])
            } else {
                try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            }
            try AVAudioSession.sharedInstance().setActive(true)
            player = try AVAudioPlayer(contentsOf: url)
            player?.volume = volume
            player?.prepareToPlay()
            player?.play()
        } catch {
            beep()
        }
    }
}
