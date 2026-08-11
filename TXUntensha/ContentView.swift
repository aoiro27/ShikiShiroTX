import SwiftUI

struct ContentView: View {
    @StateObject private var model = TrainDriverModel()
    @State private var showStationPicker = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            HStack(spacing: 0) {
                ZStack(alignment: .top) {
                    DoorSplitVideoView(player: model.player, doorsOpen: model.doorsOpen)
                        .id("door-video")
                        .ignoresSafeArea(edges: .top)

                    if model.isSuperBoosting {
                        SuperSpeedEffectView()
                            .transition(.opacity)
                    }

                    treatLayer

                    hudOverlay

                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            ComboDisplayView(combo: model.treatCombo, pulse: model.comboPulse)
                                .padding(.trailing, 8)
                                .padding(.bottom, 12)
                        }
                    }
                    .allowsHitTesting(false)
                    .zIndex(15)

                    if model.bombFlash > 0.01 || model.bombBlindOpacity > 0.01 {
                        BombBlindOverlay(
                            flashProgress: model.bombFlash,
                            blindOpacity: model.bombBlindOpacity
                        )
                        .transition(.opacity)
                    }

                    if let summary = model.arrivalTreatSummary {
                        TreatArrivalSummaryView(summary: summary)
                            .transition(.scale.combined(with: .opacity))
                            .zIndex(20)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeInOut(duration: 0.25), value: model.isSuperBoosting)
                .animation(.spring(response: 0.45, dampingFraction: 0.82), value: model.arrivalTreatSummary != nil)

                rightControlColumn
            }

            if model.phase == .title {
                titleOverlay
            }
        }
        .persistentSystemOverlays(.hidden)
        .sheet(isPresented: $showStationPicker) {
            StationPickerView { station in
                showStationPicker = false
                if model.phase == .title {
                    model.startGame(mode: .normal)
                }
                model.jumpToStation(station)
            }
        }
    }

    private var treatLayer: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: false)) { timeline in
            GeometryReader { geo in
                let now = timeline.date
                ZStack {
                    ForEach(model.floatingTreats) { treat in
                        let yNorm = treat.y(at: now)
                        let treatSize: CGFloat = model.isSuperBoosting ? 110 : 150
                        Button {
                            model.collectTreat(treat.id)
                        } label: {
                            Image(treat.imageName)
                                .resizable()
                                .scaledToFit()
                                .frame(width: treatSize, height: treatSize)
                                .shadow(
                                    color: treat.isBomb ? .orange.opacity(0.55) : .black.opacity(0.4),
                                    radius: treat.isBomb ? 12 : 8,
                                    y: 4
                                )
                        }
                        .buttonStyle(.plain)
                        .position(
                            x: treat.x * geo.size.width,
                            y: yNorm * geo.size.height
                        )
                    }
                }
            }
        }
        .opacity(model.isTreatMode ? 1 : 0)
        .allowsHitTesting(
            model.isTreatMode
                && model.phase == .driving
                && !model.doorsOpen
                && model.bombBlindOpacity < 0.4
        )
    }

    private var hudOverlay: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    metricBadge(label: "スピード", value: "\(model.speedKmh)", unit: "km/h")
                        .allowsHitTesting(false)

                    nextStationBadge

                    metricBadge(label: "きょり", value: model.currentKmText, unit: "km")
                        .allowsHitTesting(false)
                }

                HStack {
                    Spacer()
                    if model.isTreatMode {
                        treatCounter
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .frame(maxHeight: .infinity, alignment: .top)

            if let toast = model.toast {
                Text(toast)
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .background(toastBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 20)
                    .padding(.bottom, 18)
                    .allowsHitTesting(false)
            }
        }
    }

    private var nextStationBadge: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(model.nextLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.7))
                Text(model.nextName)
                    .font(.title2.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(model.nextMeta)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color(red: 0.61, green: 0.43, blue: 0.8))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .allowsHitTesting(false)

            VStack(spacing: 6) {
                auxButton("タイトル") { model.returnToTitle() }
                auxButton("えきへいく") { showStationPicker = true }
            }
        }
        .padding(12)
        .background(badgeBackground)
    }

    private var treatCounter: some View {
        HStack(spacing: 8) {
            Image("Treat5")
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 28)
            Text("\(model.treatCount)")
                .font(.title2.bold().monospacedDigit())
            Text("こ")
                .font(.headline.bold())
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(badgeBackground)
        .allowsHitTesting(false)
    }

    private var rightControlColumn: some View {
        VStack(spacing: 10) {
            NotchControl(
                notch: model.notch,
                notchMin: model.notchMin,
                notchMax: model.notchMax,
                title: model.notchTitle,
                knob: model.notchKnob,
                color: model.notchColor,
                isSuperBoosting: model.isSuperBoosting
            ) { value in
                model.setNotch(value)
            }
            .disabled(model.phase != .driving)
            .opacity(model.phase == .driving ? 1 : 0.45)
            .frame(maxHeight: .infinity)

            doorControlButton
                .frame(height: 150)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .frame(width: 168)
        .frame(maxHeight: .infinity)
        .background(cabConsoleBackground)
    }

    private var doorControlButton: some View {
        Button {
            model.toggleDoor()
        } label: {
            Image(model.doorsOpen ? "BtnDoorClose" : "BtnDoorOpen")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(model.canUseDoor ? 1 : 0.4)
        }
        .buttonStyle(.plain)
        .disabled(!model.canUseDoor)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var cabConsoleBackground: some View {
        LinearGradient(
            colors: [
                Color(red: 0.16, green: 0.14, blue: 0.2),
                Color(red: 0.07, green: 0.07, blue: 0.09),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)
        }
    }

    private var titleOverlay: some View {
        GeometryReader { geo in
            let buttonMaxHeight = min(geo.size.height * 0.36, 240)
            ZStack {
                Image("TitleBackground")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()

                VStack {
                    Spacer(minLength: 0)
                    HStack(spacing: 14) {
                        modeImageButton(imageName: "TitleNormalMode") {
                            model.startGame(mode: .normal)
                        }
                        modeImageButton(imageName: "TitleSuperMode") {
                            model.startGame(mode: .treatHunt)
                        }
                    }
                    .frame(height: buttonMaxHeight)
                    .padding(.horizontal, 24)
                    .padding(.bottom, max(16, geo.safeAreaInsets.bottom + 12))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
    }

    private func modeImageButton(imageName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(imageName)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.55), lineWidth: 3)
                )
                .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func metricBadge(label: String, value: String, unit: String) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.7))
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.title.bold().monospacedDigit())
                Text(unit)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color(red: 0.61, green: 0.43, blue: 0.8))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(badgeBackground)
    }

    private var badgeBackground: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Color.black.opacity(0.72))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
    }

    private var toastBackground: some View {
        Group {
            switch model.toastStyle {
            case .warn:
                Color(red: 0.19, green: 0.13, blue: 0.03).opacity(0.92)
            case .ok:
                Color(red: 0.04, green: 0.16, blue: 0.11).opacity(0.92)
            case .normal:
                Color(red: 0.1, green: 0.06, blue: 0.16).opacity(0.9)
            }
        }
    }

    private func bigButton(title: String, colors: [Color], action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.title2.bold())
                .frame(maxWidth: .infinity, minHeight: 110)
                .foregroundStyle(.white)
                .background(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
        }
        .buttonStyle(.plain)
    }

    private func auxButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline.bold())
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(white: 0.15))
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }
}

struct StationPickerView: View {
    let onSelect: (Station) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(TXRoute.stations) { station in
                        Button {
                            onSelect(station)
                        } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(station.name + "えき")
                                        .font(.title3.bold())
                                        .foregroundStyle(.white)
                                        .multilineTextAlignment(.leading)
                                    Text(kindText(station))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(kindColor(station))
                                }
                                Spacer(minLength: 0)
                                Text(timeText(station.haltTime))
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .background(Color(white: 0.14))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .background(Color(red: 0.08, green: 0.07, blue: 0.1).ignoresSafeArea())
            .navigationTitle("えきへいく")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("とじる") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .preferredColorScheme(.dark)
    }

    private func kindText(_ station: Station) -> String {
        if station.isTerminal { return "しゅうてん・とまる" }
        if station.isStop { return "とまるえき" }
        return "つうかえき"
    }

    private func kindColor(_ station: Station) -> Color {
        if station.isTerminal { return Color(red: 0.61, green: 0.43, blue: 0.8) }
        if station.isStop { return Color(red: 0.24, green: 0.81, blue: 0.56) }
        return Color(white: 0.65)
    }

    private func timeText(_ time: TimeInterval) -> String {
        let total = Int(time.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

#Preview {
    ContentView()
}
