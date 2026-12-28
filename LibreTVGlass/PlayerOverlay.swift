import SwiftUI
import AVKit
import UIKit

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
    // 滑动手势：上下调 App 音量、左右调屏幕亮度（带防误触阈值）
    private enum DragAxis { case volume, brightness }
    @State private var dragAxis: DragAxis? = nil
    @State private var dragStartVolume: Float = 1
    @State private var dragStartBrightness: CGFloat = 0.5
    @State private var hudIcon: String? = nil
    @State private var hudText: String = ""
    @State private var hudTask: Task<Void, Never>? = nil
    @State private var volumeTick = 0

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
                // 滑动调节：位移超过 28pt 且方向占优（1.4 倍）才触发，
                // 手指轻碰/手滑不改音量亮度；与单击、双击、长按并行不冲突
                .simultaneousGesture(
                    DragGesture(minimumDistance: 28)
                        .onChanged { value in handleDrag(value) }
                        .onEnded { _ in
                            dragAxis = nil
                            scheduleHUDHide()
                        }
                )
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

            if let hudIcon {
                VStack(spacing: 6) {
                    Image(systemName: hudIcon)
                        .font(.system(size: 22, weight: .semibold))
                    Text(hudText)
                        .font(.system(size: 13, weight: .semibold).monospacedDigit())
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.black.opacity(0.55)))
                .allowsHitTesting(false)
                .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }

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
                    if panel != nil {
                        HStack {
                            Spacer()
                            if panel == .volume { volumePanel }
                            if panel == .quality { qualityPanel }
                        }
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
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

    /// 音量竖向面板：竖排滑条（上大下小）+ 百分比，
    /// App 本身播放音量（player.volume），不是手机系统音量
    private var volumePanel: some View {
        VStack(spacing: 8) {
            Image(systemName: "speaker.wave.3.fill")
            Slider(value: Binding(
                get: { _ = volumeTick; return Double(player.volume) },
                set: { player.volume = Float($0); volumeTick += 1 }
            ), in: 0...1)
            .tint(accent)
            .frame(width: 100)
            .rotationEffect(.degrees(-90))
            .frame(width: 36, height: 110)
            Image(systemName: "speaker.fill")
            Text("\(Int(player.volume * 100))%")
                .font(.system(size: 12).monospacedDigit())
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color.black.opacity(0.55)))
    }

    /// 分辨率竖向列表：逐行排列，当前档高亮，超出高度可滚动
    private var qualityPanel: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 4) {
                ForEach(QualityOption.allCases) { option in
                    Button {
                        onQuality(option)
                        panel = nil
                        scheduleHide()
                    } label: {
                        HStack(spacing: 6) {
                            if option == quality {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            Text(option.label)
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(minWidth: 76)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(option == quality
                                                   ? accent
                                                   : Color.white.opacity(0.14)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
        }
        .frame(maxHeight: 200)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color.black.opacity(0.55)))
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
        withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
            panel = panel == target ? nil : target
        }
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

    private func handleDrag(_ value: DragGesture.Value) {
        let w = value.translation.width
        let h = value.translation.height
        if dragAxis == nil {
            // 防误触：位移够大且一个方向明显占优才锁定轴向
            if abs(h) > 28, abs(h) > abs(w) * 1.4 {
                dragAxis = .volume
                dragStartVolume = player.volume
            } else if abs(w) > 28, abs(w) > abs(h) * 1.4 {
                dragAxis = .brightness
                dragStartBrightness = UIScreen.main.brightness
            } else {
                return
            }
        }
        switch dragAxis {
        case .volume:
            // 上滑增大、下滑减小，约 220pt 走满全程
            let volume = min(max(dragStartVolume - Float(h) / 220, 0), 1)
            player.volume = volume
            volumeTick += 1
            showHUD(icon: volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill",
                    text: "音量 \(Int(volume * 100))%")
        case .brightness:
            // 右滑增亮、左滑变暗，约 260pt 走满全程；退出播放恢复原亮度
            let brightness = min(max(dragStartBrightness + w / 260, 0.02), 1)
            UIScreen.main.brightness = brightness
            showHUD(icon: "sun.max.fill",
                    text: "亮度 \(Int(brightness * 100))%")
        case nil:
            break
        }
    }

    private func showHUD(icon: String, text: String) {
        hudTask?.cancel()
        withAnimation(.easeOut(duration: 0.15)) {
            hudIcon = icon
            hudText = text
        }
    }

    private func scheduleHUDHide() {
        hudTask?.cancel()
        hudTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.25)) { hudIcon = nil }
        }
    }

    /// 暂停或拖动进度时常驻；打开音量/清晰度面板时多留几秒
    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if panel != nil {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
            guard !Task.isCancelled, isPlayingNow, scrubbing == nil else { return }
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

