import SwiftUI
import AVKit
import UIKit

/// 视频画面上的控制层：单击显示/隐藏，双击切换全屏，播放中 3 秒自动隐藏。
/// 内嵌播放页与全屏共用。
struct PlayerOverlay: View {
    @EnvironmentObject private var tuning: TuningStore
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
    var edgeInsets = EdgeInsets()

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
            tuning.c("playerDimColor", fallback: Color.black).opacity(visible ? tuning.d("overlayDimOpacity") : 0.001)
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
                    DragGesture(minimumDistance: tuning.v("dragThreshold"))
                        .onChanged { value in handleDrag(value) }
                        .onEnded { _ in
                            dragAxis = nil
                            scheduleHUDHide()
                        }
                )
                .onLongPressGesture(minimumDuration: tuning.d("longPressDuration"), perform: {
                    guard isPlaying else { return }
                    boosting = true
                    onBoost(true)
                }, onPressingChanged: { pressing in
                    if !pressing, boosting {
                        boosting = false
                        onBoost(false)
                    }
                })

            if tuning.b("showHud"), let hudIcon {
                VStack(spacing: tuning.v("hudSpacing")) {
                    Image(systemName: hudIcon)
                        .font(.system(size: tuning.v("hudIconSize"),
                                      weight: tuning.weight("hudWeight")))
                    Text(hudText)
                        .font(.system(size: tuning.v("hudFontSize"),
                                      weight: tuning.weight("hudWeight")).monospacedDigit())
                }
                .foregroundStyle(tuning.c("hudTextColor", fallback: Color.white))
                .offset(x: tuning.v("hudOffsetX"), y: tuning.v("hudOffsetY"))
                .padding(.horizontal, tuning.v("hudPadH"))
                .padding(.vertical, tuning.v("hudPadV"))
                .background(RoundedRectangle(cornerRadius: tuning.v("hudRadius"), style: .continuous)
                    .fill(tuning.c("hudBgColor", fallback: Color.black).opacity(tuning.d("hudBgOpacity"))))
                .allowsHitTesting(false)
                .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }

            if visible {
                if tuning.b("showCenterButtons") {
                    centerButtons
                        .offset(x: tuning.v("centerButtonsOffsetX"),
                                y: tuning.v("centerButtonsOffsetY"))
                }
                VStack(spacing: 8) {
                    if isFullscreen && tuning.b("showBackButton") {
                        // 退出全屏返回箭头（左上角）
                        HStack {
                            iconButton("chevron.left", size: tuning.v("backIconSize")) { onFullscreen() }
                                .background(Circle().fill(tuning.c("backButtonBgColor", fallback: Color.black.opacity(0.35))))
                                .offset(x: tuning.v("backButtonOffsetX"),
                                        y: tuning.v("backButtonOffsetY"))
                            Spacer()
                        }
                    }
                    Spacer()
                    if panel != nil {
                        // 面板从各自按钮正上方引出：音量键在右数第三、
                        // 分辨率键右数第二，按按钮位置向左偏移对齐
                        HStack {
                            Spacer()
                            Group {
                                if panel == .volume { volumePanel }
                                if panel == .quality { qualityPanel }
                            }
                            .offset(x: panel == .volume ? tuning.v("panelVolumeOffsetX") : tuning.v("panelQualityOffsetX"), y: tuning.v("panelOffsetY"))
                        }
                        .transition(.scale(scale: 0.85, anchor: .bottom)
                            .combined(with: .opacity)
                            .combined(with: .move(edge: .bottom)))
                    }
                    if tuning.b("showProgressRow") {
                        progressRow
                            .offset(y: tuning.v("progressRowOffsetY"))
                    }
                }
                .padding(isFullscreen ? tuning.v("overlayPadFullscreen") : tuning.v("overlayPadInline"))
                .padding(edgeInsets)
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
        HStack(spacing: tuning.v("centerButtonSpacing")) {
            iconButton("gobackward", size: tuning.v("seekIconSize")) { seek(by: -skipSeconds) }
            iconButton(isPlaying ? "pause.fill" : "play.fill", size: tuning.v("playIconSize")) { onPlayPause() }
            iconButton("goforward", size: tuning.v("seekIconSize")) { seek(by: skipSeconds) }
            if hasNext {
                iconButton("forward.end.fill", size: tuning.v("nextIconSize")) { onNext() }
            }
        }
    }

    private var progressRow: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { _ in
            let total = player.currentItem?.duration.seconds ?? 0
            let duration = total.isFinite && total > 0 ? total : 0
            let now = player.currentTime().seconds
            let current = scrubbing ?? (now.isFinite ? max(now, 0) : 0)
            HStack(spacing: tuning.v("progressSpacing")) {
                Text(timeText(current))
                if duration > 0 {
                    PlayerGlassSlider(value: Binding(get: { min(current, duration) },
                                                     set: { scrubbing = $0 }),
                                      range: 0...duration, accent: accent) { editing in
                        if editing {
                            hideTask?.cancel()
                            scrubbing = current
                        } else {
                            finishScrub()
                        }
                    }
                    Text(timeText(duration))
                } else {
                    Spacer()
                }
                iconButton("speaker.wave.2.fill") { toggle(.volume) }
                iconButton("slider.horizontal.3") { toggle(.quality) }
                iconButton(isFullscreen ? "arrow.down.right.and.arrow.up.left"
                                        : "arrow.up.left.and.arrow.down.right") { onFullscreen() }
            }
            .font(.system(size: tuning.v("progressFontSize")).monospacedDigit())
            .foregroundStyle(tuning.c("playerTextColor", fallback: Color.white))
        }
    }

    /// 音量竖向面板：竖排滑条（上大下小）+ 百分比，
    /// App 本身播放音量（player.volume），不是手机系统音量
    private var volumePanel: some View {
        VStack(spacing: tuning.v("volumePanelSpacing")) {
            Image(systemName: "speaker.wave.3.fill")
            PlayerGlassSlider(value: Binding(
                get: { _ = volumeTick; return Double(player.volume) },
                set: { player.volume = Float($0); volumeTick += 1 }
            ), range: 0...1, accent: accent, vertical: true)
            .frame(width: tuning.v("volumePanelWidth"), height: tuning.v("volumePanelHeight"))
            Image(systemName: "speaker.fill")
            Text("\(Int(player.volume * 100))%")
                .font(.system(size: tuning.v("volumePercentSize")).monospacedDigit())
        }
        .foregroundStyle(tuning.c("panelTextColor", fallback: Color.white))
        .padding(.horizontal, tuning.v("volumePanelPadH"))
        .padding(.vertical, tuning.v("volumePanelPadV"))
        .background(RoundedRectangle(cornerRadius: tuning.v("panelRadius"), style: .continuous)
            .fill(tuning.c("panelBgColor", fallback: Color.black).opacity(tuning.d("panelBgOpacity"))))
    }

    /// 分辨率竖向列表：逐行排列，当前档高亮，超出高度可滚动
    private var qualityPanel: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: tuning.v("qualitySpacing")) {
                ForEach(QualityOption.allCases) { option in
                    Button {
                        onQuality(option)
                        panel = nil
                        scheduleHide()
                    } label: {
                        HStack(spacing: 6) {
                            if option == quality {
                                Image(systemName: "checkmark")
                                    .font(.system(size: tuning.v("qualityCheckSize"), weight: .bold))
                            }
                            Text(option.label)
                                .font(.system(size: tuning.v("qualityFontSize"), weight: tuning.weight("qualityWeight")))
                        }
                        .foregroundStyle(tuning.c("panelTextColor", fallback: Color.white))
                        .frame(minWidth: tuning.v("qualityMinWidth"))
                        .padding(.horizontal, tuning.v("qualityPadH"))
                        .padding(.vertical, tuning.v("qualityPadV"))
                        .background(Capsule().fill(option == quality
                                                   ? tuning.c("qualitySelectedBgColor", fallback: accent)
                                                   : tuning.c("qualityUnselectedBgColor", fallback: Color.white.opacity(0.14))))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(tuning.v("qualityContainerPadding"))
        }
        .frame(maxHeight: tuning.v("qualityMaxHeight"))
        .background(RoundedRectangle(cornerRadius: tuning.v("panelRadius"), style: .continuous)
            .fill(tuning.c("panelBgColor", fallback: Color.black).opacity(tuning.d("panelBgOpacity"))))
    }

    private func iconButton(_ name: String, size: CGFloat? = nil,
                            action: @escaping () -> Void) -> some View {
        Button {
            action()
            scheduleHide()
        } label: {
            Image(systemName: name)
                .font(.system(size: size ?? tuning.v("controlIconSize"),
                              weight: tuning.weight("controlIconWeight")))
                .foregroundStyle(tuning.c("playerTextColor", fallback: Color.white))
                .frame(minWidth: tuning.v("controlMinWidth"), minHeight: tuning.v("controlMinHeight"))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func toggle(_ target: Panel) {
        withAnimation(.spring(response: tuning.d("panelSpringResponse"), dampingFraction: 0.85)) {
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
            if abs(h) > tuning.v("dragThreshold"), abs(h) > abs(w) * tuning.v("dragDominance") {
                dragAxis = .volume
                dragStartVolume = player.volume
            } else if abs(w) > tuning.v("dragThreshold"), abs(w) > abs(h) * tuning.v("dragDominance") {
                dragAxis = .brightness
                dragStartBrightness = UIScreen.main.brightness
            } else {
                return
            }
        }
        switch dragAxis {
        case .volume:
            // 上滑增大、下滑减小，约 220pt 走满全程
            let volume = min(max(dragStartVolume - Float(h) / Float(tuning.d("volumeDragRange")), 0), 1)
            player.volume = volume
            volumeTick += 1
            showHUD(icon: volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill",
                    text: "音量 \(Int(volume * 100))%")
        case .brightness:
            // 右滑增亮、左滑变暗，约 260pt 走满全程；退出播放恢复原亮度
            let brightness = min(max(dragStartBrightness + w / tuning.v("brightnessDragRange"), 0.02), 1)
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
            try? await Task.sleep(nanoseconds: UInt64(tuning.d("hudHideDelay") * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.25)) { hudIcon = nil }
        }
    }

    /// 暂停或拖动进度时常驻；打开音量/清晰度面板时多留几秒
    private func scheduleHide() {
        hideTask?.cancel()
        hideTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(tuning.d("overlayAutoHide") * 1_000_000_000))
            if panel != nil {
                try? await Task.sleep(nanoseconds: UInt64(tuning.d("overlayAutoHide") * 1_000_000_000))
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



/// 播放器统一玻璃滑块：进度条与音量条共用同一扁平椭圆滑块头
/// （24×15 玻璃胶囊 + 白边 + 投影）、同一轨道粗细与填充色，样式协调。
/// vertical 时竖向滑动（上大下小），滑块头形状保持一致。
struct PlayerGlassSlider: View {
    @EnvironmentObject private var tuning: TuningStore
    @Binding var value: Double
    var range: ClosedRange<Double>
    var accent: Color
    var vertical: Bool = false
    var onEditingChanged: (Bool) -> Void = { _ in }

    @State private var dragging = false

    private var fraction: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(max((value - range.lowerBound) / span, 0), 1)
    }

    private var thumb: some View {
        Capsule()
            .fill(.ultraThinMaterial)
            .overlay(Capsule().fill(
                RadialGradient(colors: [tuning.c("playerThumbHighlightColor", fallback: Color.white.opacity(0.95)),
                                        tuning.c("playerThumbMidColor", fallback: Color.white.opacity(0.25))],
                               center: UnitPoint(x: 0.35, y: 0.3),
                               startRadius: 1, endRadius: 16)))
            .overlay(Capsule().stroke(tuning.c("playerThumbStrokeColor", fallback: Color.white.opacity(0.9)), lineWidth: tuning.v("playerThumbStrokeWidth")))
            .shadow(color: tuning.c("playerThumbShadowColor", fallback: Color.black.opacity(0.3)), radius: dragging ? tuning.v("playerThumbShadowDragRadius") : tuning.v("playerThumbShadowRadius"), x: 0, y: 2)
            .frame(width: dragging ? tuning.v("playerThumbDragW") : tuning.v("playerThumbW"), height: dragging ? tuning.v("playerThumbDragH") : tuning.v("playerThumbH"))
            .animation(.spring(response: 0.3, dampingFraction: 0.75), value: dragging)
    }

    var body: some View {
        GeometryReader { geo in
            let length = vertical ? geo.size.height : geo.size.width
            let thumbLength: CGFloat = vertical ? tuning.v("playerThumbH") : tuning.v("playerThumbW")
            let travel = max(length - thumbLength, 1)
            ZStack(alignment: vertical ? .bottom : .leading) {
                Capsule().fill(tuning.c("playerSliderTrackColor", fallback: Color.white.opacity(0.28)))
                    .frame(width: vertical ? tuning.v("playerTrackThickness") : nil, height: vertical ? nil : tuning.v("playerTrackThickness"))
                Capsule().fill(tuning.c("playerSliderFillColor", fallback: accent))
                    .frame(width: vertical ? tuning.v("playerTrackThickness") : thumbLength / 2 + travel * fraction,
                           height: vertical ? thumbLength / 2 + travel * fraction : tuning.v("playerTrackThickness"))
                thumb
                    .offset(x: vertical ? 0 : travel * fraction,
                            y: vertical ? -travel * fraction : 0)
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: vertical ? .bottom : .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        if !dragging { onEditingChanged(true) }
                        dragging = true
                        let pos = vertical
                            ? length - gesture.location.y
                            : gesture.location.x
                        let ratio = min(max((pos - thumbLength / 2) / travel, 0), 1)
                        value = range.lowerBound
                            + ratio * (range.upperBound - range.lowerBound)
                    }
                    .onEnded { _ in
                        dragging = false
                        onEditingChanged(false)
                    }
            )
        }
        .frame(height: vertical ? nil : tuning.v("playerSliderHeight"))
    }
}
