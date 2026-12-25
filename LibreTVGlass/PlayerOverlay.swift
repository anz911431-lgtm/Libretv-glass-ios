import SwiftUI
import AVKit
import MediaPlayer

/// 视频画面上的控制层：单击显示/隐藏，双击切换全屏，播放中 3 秒自动隐藏。
/// 内嵌播放页与全屏共用。
struct PlayerOverlay: View {
    var player: AVPlayer
    var isPlaying: Bool
    var isFullscreen: Bool
    var hasNext: Bool
    var skipSeconds: Double
    var accent: Color
    var quality: QualityOption
    var onPlayPause: () -> Void
    var onNext: () -> Void
    var onFullscreen: () -> Void
    var onQuality: (QualityOption) -> Void
    var onBoost: (Bool) -> Void

    private enum Panel { case volume, quality }

    @State private var visible = true
    @State private var panel: Panel? = nil
    @State private var scrubbing: Double? = nil
    @State private var boosting = false
    @State private var hideTask: Task<Void, Never>? = nil

    var body: some View {
        ZStack {
            // 手势层：垫在按钮下面
            Color.black.opacity(visible ? 0.25 : 0.001)
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { onFullscreen() }
                .onTapGesture {
                    visible.toggle()
                    panel = nil
                    scheduleHide()
                }
                .onLongPressGesture(minimumDuration: 0.45, perform: {
                    guard isPlaying else { return }
                    boosting = true
                    onBoost(true)
                }, onPressingChanged: { pressing in
                    if !pressing, boosting {
                        boosting = false
                        onBoost(false)
                    }
                })

            if visible {
                centerButtons
                VStack(spacing: 8) {
                    if isFullscreen {
                        HStack {
                            Spacer()
                            iconButton("xmark") { onFullscreen() }
                        }
                    }
                    Spacer()
                    if panel == .volume {
                        SystemVolumeSlider()
                            .frame(height: 30)
                            .padding(.horizontal, 12)
                            .background(Capsule().fill(Color.black.opacity(0.55)))
                    }
                    if panel == .quality { qualityRow }
                    progressRow
                }
                .padding(isFullscreen ? 16 : 8)
            }
        }
        .onAppear { scheduleHide() }
        .onDisappear {
            hideTask?.cancel()
            if boosting { onBoost(false) }
        }
        .onChange(of: isPlaying) { _, _ in
            visible = true
            scheduleHide()
        }
    }

    private var centerButtons: some View {
        HStack(spacing: 34) {
            iconButton("gobackward", size: 24) { seek(by: -skipSeconds) }
            iconButton(isPlaying ? "pause.fill" : "play.fill", size: 34) { onPlayPause() }
            iconButton("goforward", size: 24) { seek(by: skipSeconds) }
            if hasNext {
                iconButton("forward.end.fill", size: 22) { onNext() }
            }
        }
    }

    private var progressRow: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let total = player.currentItem?.duration.seconds ?? 0
            let duration = total.isFinite && total > 0 ? total : 0
            let now = player.currentTime().seconds
            let current = scrubbing ?? (now.isFinite ? max(now, 0) : 0)
            HStack(spacing: 8) {
                Text(timeText(current))
                if duration > 0 {
                    Slider(value: Binding(get: { min(current, duration) },
                                          set: { scrubbing = $0 }),
                           in: 0...duration) { editing in
                        if editing {
                            hideTask?.cancel()
                            scrubbing = current
                        } else {
                            finishScrub()
                        }
                    }
                    .tint(accent)
                    Text(timeText(duration))
                } else {
                    Spacer()
                }
                iconButton("speaker.wave.2.fill") { toggle(.volume) }
                iconButton("slider.horizontal.3") { toggle(.quality) }
                iconButton(isFullscreen ? "arrow.down.right.and.arrow.up.left"
                                        : "arrow.up.left.and.arrow.down.right") { onFullscreen() }
            }
            .font(.system(size: 11.5).monospacedDigit())
            .foregroundStyle(.white)
        }
    }

    private var qualityRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(QualityOption.allCases) { option in
                    Button {
                        onQuality(option)
                        panel = nil
                        scheduleHide()
                    } label: {
                        Text(option.label)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(option == quality ? accent : Color.black.opacity(0.55)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func iconButton(_ name: String, size: CGFloat = 15,
                            action: @escaping () -> Void) -> some View {
        Button {
            action()
            scheduleHide()
        } label: {
            Image(systemName: name)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(.white)
                .frame(minWidth: 30, minHeight: 34)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggle(_ target: Panel) {
        panel = panel == target ? nil : target
    }

    private func seek(by delta: Double) {
        let target = max(player.currentTime().seconds + delta, 0)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
    }

    private func finishScrub() {
        guard let target = scrubbing else { return }
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600)) { _ in
            Task { @MainActor in scrubbing = nil }
        }
        scheduleHide()
    }

    /// 暂停或拖动进度时常驻；打开音量/清晰度面板时多留几秒
    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if panel != nil {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
            // 音量面板由系统滑块接管触摸，感知不到拖动，所以点画面才收起
            guard !Task.isCancelled, isPlayingNow, scrubbing == nil, panel != .volume else { return }
            visible = false
            panel = nil
        }
    }

    /// 直接读播放器，避免闭包里拿到旧的 isPlaying
    private var isPlayingNow: Bool { player.timeControlStatus != .paused }

    private func timeText(_ seconds: Double) -> String {
        let s = Int(seconds)
        return s >= 3600
            ? String(format: "%d:%02d:%02d", s / 3600, s % 3600 / 60, s % 60)
            : String(format: "%02d:%02d", s / 60, s % 60)
    }
}

/// iOS 不允许 App 直接设置系统音量，只能用系统提供的滑块
struct SystemVolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView { MPVolumeView(frame: .zero) }
    func updateUIView(_ view: MPVolumeView, context: Context) {}
}
