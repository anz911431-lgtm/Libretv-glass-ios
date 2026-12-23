import SwiftUI
import AVKit
import UIKit

/// 播放上下文：当前影片 + 线路 + 集数下标
struct PlayContext: Identifiable {
    var id: String { item.id + "|" + line.name + "|" + String(episodeIndex) }
    var item: VideoItem
    var line: PlayLine
    var episodeIndex: Int

    var episode: Episode? {
        line.episodes.indices.contains(episodeIndex) ? line.episodes[episodeIndex] : nil
    }
    var hasNext: Bool { episodeIndex + 1 < line.episodes.count }
    var next: PlayContext? {
        hasNext ? PlayContext(item: item, line: line, episodeIndex: episodeIndex + 1) : nil
    }
}

/// AVPlayerLayer 宿主视图：比例容器由 SwiftUI 决定，
/// 填充方式/缩放/偏移通过 layer 的 videoGravity 与 transform 实现。
struct PlayerLayerView: UIViewRepresentable {
    var player: AVPlayer
    var fillMode: FillMode
    var scale: Double
    var offsetX: Double
    var offsetY: Double

    func makeUIView(context: Context) -> PlayerHostView {
        let view = PlayerHostView()
        view.playerLayer.player = player
        view.backgroundColor = .black
        view.clipsToBounds = true
        return view
    }

    func updateUIView(_ view: PlayerHostView, context: Context) {
        view.playerLayer.player = player
        switch fillMode {
        case .fit: view.playerLayer.videoGravity = .resizeAspect
        case .fill: view.playerLayer.videoGravity = .resizeAspectFill
        case .stretch: view.playerLayer.videoGravity = .resize
        }
        let transform = CGAffineTransform(translationX: CGFloat(offsetX), y: CGFloat(offsetY))
            .scaledBy(x: CGFloat(scale), y: CGFloat(scale))
        view.playerLayer.setAffineTransform(transform)
    }
}

final class PlayerHostView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

struct PlayerView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.dismiss) private var dismiss

    @State var context: PlayContext
    @State private var player: AVPlayer? = nil
    @State private var rate: Double = 1.0
    @State private var endObserver: NSObjectProtocol? = nil
    @State private var timeObserver: Any? = nil
    @State private var loadError: String? = nil
    @State private var variants: [StreamVariant] = []
    @State private var activeVariantURL: String? = nil
    @State private var actualSize: CGSize = .zero
    @State private var isPlaying = false
    @State private var longPressing = false
    @State private var qualityNote: String? = nil
    @State private var playlistProbeGeneration = 0

    private let rates: [Double] = [0.75, 1.0, 1.25, 1.5, 2.0, 3.0]

    var body: some View {
        GeometryReader { windowGeo in
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 0) {
                    header
                    videoArea(windowSize: windowGeo.size)
                    controls
                    episodeList
                }
            }
        }
        .onAppear {
            rate = settings.defaultRate
            startPlayback()
        }
        .onDisappear {
            playlistProbeGeneration += 1
            teardown(shouldSaveProgress: true)
        }
    }

    // MARK: 视频区（比例模式）

    private func videoArea(windowSize: CGSize) -> some View {
        let ratio = containerRatio(windowSize: windowSize)
        return ZStack {
            Color.black
            if let player {
                PlayerLayerView(player: player,
                                fillMode: settings.fillMode,
                                scale: settings.videoScale,
                                offsetX: settings.videoOffsetX,
                                offsetY: settings.videoOffsetY)
                    // 明暗/对比/饱和：SwiftUI 滤镜作用于图层宿主视图
                    .brightness(settings.videoBrightness)
                    .contrast(settings.videoContrast)
                    .saturation(settings.videoSaturation)
                    .onTapGesture { togglePlayPause() }
                    .onLongPressGesture(minimumDuration: 0.45, pressing: { pressing in
                        longPressing = pressing
                        player.rate = pressing ? Float(settings.longPressRate) : Float(rate)
                    }, perform: {})
                if settings.showQualityBadge {
                    VStack {
                        HStack {
                            Spacer()
                            Text(qualityBadgeText)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.black.opacity(0.55)))
                                .padding(10)
                        }
                        Spacer()
                    }
                }
                if longPressing {
                    Text("\(String(format: "%g", settings.longPressRate))x")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                }
            } else if let loadError {
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 34))
                        .foregroundStyle(.orange)
                    Text(loadError)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    Text("若开着 VPN 播不了，到「我的 → 网络与 VPN」给播放域名设小火箭 DIRECT 直连。")
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    Button("重试") { startPlayback() }
                        .buttonStyle(GlassButtonStyle(prominent: true))
                }
                .padding(.vertical, 30)
            } else {
                ProgressView().tint(.white)
                    .padding(.vertical, 60)
            }
        }
        .aspectRatio(ratio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private func containerRatio(windowSize: CGSize) -> CGFloat {
        switch settings.aspectMode {
        case .original:
            if actualSize.width > 0, actualSize.height > 0 {
                return actualSize.width / actualSize.height
            }
            return 16.0 / 9.0
        case .device:
            let info = DeviceScreenInfo.current
            return info.ratio > 0 ? info.ratio : 16.0 / 9.0
        case .window:
            return windowSize.height > 0 ? windowSize.width / windowSize.height : 16.0 / 9.0
        case .custom:
            let w = max(settings.customAspectWidth, 0.1)
            let h = max(settings.customAspectHeight, 0.1)
            return CGFloat(w / h)
        default:
            return settings.aspectMode.fixedRatio ?? 16.0 / 9.0
        }
    }

    private var qualityBadgeText: String {
        var parts: [String] = [settings.quality.label]
        if actualSize.width > 0 {
            parts.append("\(Int(actualSize.width))×\(Int(actualSize.height))")
        }
        if variants.count > 1 {
            parts.append("源站 \(variants.count) 档")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: 头部与控制

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.16)))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(context.item.name)
                    .font(.system(size: 16 * settings.fontScale, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("\(context.line.name) · \(context.episode?.name ?? "")")
                    .font(.system(size: 12 * settings.fontScale))
                    .foregroundStyle(Color.white.opacity(0.65))
                    .lineLimit(1)
            }
            Spacer()
            Button {
                store.toggleFavorite(context.item)
            } label: {
                Image(systemName: store.isFavorite(context.item) ? "heart.fill" : "heart")
                    .font(.system(size: 17))
                    .foregroundStyle(store.isFavorite(context.item) ? .pink : .white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.16)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            // 播放/快退快进/下一集
            HStack(spacing: 14) {
                Button { seek(by: -settings.skipSeconds) } label: {
                    Image(systemName: "gobackward")
                        .font(.system(size: 19))
                        .foregroundStyle(.white)
                }
                Button { togglePlayPause() } label: {
                    Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(.white)
                }
                Button { seek(by: settings.skipSeconds) } label: {
                    Image(systemName: "goforward")
                        .font(.system(size: 19))
                        .foregroundStyle(.white)
                }
                Spacer()
                qualityMenu
                aspectMenu
                if context.hasNext {
                    Button {
                        playNext()
                    } label: {
                        Label("下一集", systemImage: "forward.end.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(settings.accent))
                    }
                    .buttonStyle(.plain)
                }
            }
            if let qualityNote {
                Text(qualityNote)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.white.opacity(0.65))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 10) {
                Text("倍速")
                    .font(.system(size: 13 * settings.fontScale))
                    .foregroundStyle(Color.white.opacity(0.75))
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(rates, id: \.self) { value in
                            Button {
                                rate = value
                                if isPlaying { player?.rate = Float(value) }
                            } label: {
                                Text(rateLabel(value))
                                    .font(.system(size: 13, weight: rate == value ? .bold : .regular))
                                    .foregroundStyle(rate == value ? Color.white : Color.white.opacity(0.75))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(rate == value
                                                               ? settings.accent
                                                               : Color.white.opacity(0.14)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            HStack {
                Label(settings.autoPlayNext ? "自动连播开" : "自动连播关",
                      systemImage: "play.square.stack")
                Spacer()
                GlassToggle(isOn: $settings.autoPlayNext)
            }
            .font(.system(size: 13 * settings.fontScale))
            .foregroundStyle(Color.white.opacity(0.85))
        }
        .padding(16)
    }

    private var qualityMenu: some View {
        Menu {
            ForEach(QualityOption.allCases) { option in
                Button {
                    settings.quality = option
                    applyQuality()
                } label: {
                    Label(option.label,
                          systemImage: settings.quality == option ? "checkmark" : "circle")
                }
            }
            if variants.count > 1 {
                Divider()
                Text("源站档位：\(variants.map { $0.label }.joined(separator: " / "))")
            } else if !variants.isEmpty || player != nil {
                Divider()
                Text("单档源：仅限制峰值码率")
            }
        } label: {
            Label(settings.quality.label, systemImage: "slider.horizontal.3")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.white.opacity(0.16)))
        }
    }

    private var aspectMenu: some View {
        Menu {
            ForEach(AspectMode.allCases) { mode in
                Button {
                    settings.aspectMode = mode
                } label: {
                    Label(mode.label,
                          systemImage: settings.aspectMode == mode ? "checkmark" : "rectangle")
                }
            }
            Divider()
            ForEach(FillMode.allCases) { mode in
                Button {
                    settings.fillMode = mode
                } label: {
                    Label("填充：\(mode.label)",
                          systemImage: settings.fillMode == mode ? "checkmark" : "square.dashed")
                }
            }
        } label: {
            Label(settings.aspectMode.label, systemImage: "aspectratio")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.white.opacity(0.16)))
        }
    }

    private var episodeList: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10),
                                     count: max(2, min(settings.episodeColumns, 6))),
                      spacing: 10) {
                ForEach(Array(context.line.episodes.enumerated()), id: \.offset) { index, episode in
                    Button {
                        context = PlayContext(item: context.item, line: context.line, episodeIndex: index)
                        startPlayback()
                    } label: {
                        Text(episode.name)
                            .font(.system(size: 13, weight: index == context.episodeIndex ? .bold : .regular))
                            .foregroundStyle(index == context.episodeIndex ? Color.white : Color.white.opacity(0.8))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(index == context.episodeIndex
                                          ? settings.accent
                                          : Color.white.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
    }

    private func rateLabel(_ value: Double) -> String {
        value == 1.0 ? "1.0x" : String(format: "%gx", value)
    }

    // MARK: 播放控制

    private func startPlayback() {
        playlistProbeGeneration += 1
        let probeGeneration = playlistProbeGeneration
        teardown(shouldSaveProgress: true)
        loadError = nil
        qualityNote = nil
        variants = []
        activeVariantURL = nil
        guard let episode = context.episode,
              URL(string: episode.url) != nil else {
            loadError = "播放地址无效"
            return
        }
        // 先按原地址起播，再异步探测档位/域名，探测到多档后按清晰度偏好切档
        beginPlaying(urlString: episode.url, resume: true)
        if settings.probePlaylist {
            Task {
                let result = await PlaylistProbe.probe(urlString: episode.url)
                await MainActor.run {
                    guard probeGeneration == playlistProbeGeneration,
                          context.episode?.url == episode.url,
                          settings.probePlaylist else { return }
                    store.addDiscoveredHosts(result.hosts)
                    variants = result.variants
                    if result.isMaster {
                        applyQuality()
                    } else if settings.quality != .auto {
                        qualityNote = "该源为单档流，清晰度通过限制峰值码率生效，实际分辨率以源站为准。"
                    }
                }
            }
        }
    }

    private func beginPlaying(urlString: String, resume: Bool, seekTo: Double? = nil) {
        guard let url = URL(string: urlString) else {
            loadError = "播放地址无效"
            return
        }
        let item = AVPlayerItem(url: url)
        item.preferredPeakBitRate = settings.quality.peakBitRate
        let newPlayer = AVPlayer(playerItem: item)
        newPlayer.allowsExternalPlayback = true
        player = newPlayer
        activeVariantURL = urlString

        if let seekTo, seekTo > 0 {
            newPlayer.seek(to: CMTime(seconds: seekTo, preferredTimescale: 600))
        } else if resume, settings.resumePlayback,
                  let episode = context.episode,
                  let entry = store.historyEntry(for: episode.url),
                  entry.positionSeconds > 5,
                  entry.durationSeconds <= 0 || entry.positionSeconds < entry.durationSeconds - 10 {
            newPlayer.seek(to: CMTime(seconds: entry.positionSeconds, preferredTimescale: 600))
        }

        newPlayer.play()
        newPlayer.rate = Float(rate)
        isPlaying = true

        if let episode = context.episode {
            store.recordHistory(item: context.item, line: context.line, episode: episode,
                                position: 0, duration: 0)
        }

        timeObserver = newPlayer.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 5, preferredTimescale: 600),
            queue: .main
        ) { time in
            Task { @MainActor in
                saveProgress(at: time.seconds)
                if let size = player?.currentItem?.presentationSize, size.width > 0 {
                    actualSize = size
                }
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { _ in
            Task { @MainActor in
                isPlaying = false
                if settings.autoPlayNext {
                    playNext()
                }
            }
        }
    }

    /// 按清晰度偏好切档：多档源切 variant（保留进度），单档源调峰值码率
    private func applyQuality() {
        guard let player, let item = player.currentItem else { return }
        item.preferredPeakBitRate = settings.quality.peakBitRate
        guard variants.count > 1 else {
            if settings.quality != .auto {
                qualityNote = "该源为单档流，清晰度通过限制峰值码率生效，实际分辨率以源站为准。"
            } else {
                qualityNote = nil
            }
            return
        }
        let chosen = pickVariant()
        qualityNote = "源站 \(variants.count) 档（\(variants.map { $0.label }.joined(separator: "/"))），当前选 \(chosen.label)。"
        guard chosen.url != activeVariantURL else { return }
        let position = player.currentTime().seconds
        teardown(shouldSaveProgress: false)
        beginPlaying(urlString: chosen.url, resume: false,
                     seekTo: position.isFinite ? position : nil)
    }

    private func pickVariant() -> StreamVariant {
        let sorted = variants.sorted { $0.height > $1.height }
        switch settings.quality {
        case .auto:
            // 自动：选不超过 1080p 的最高档，兼顾清晰与流畅
            return sorted.first { $0.height <= 1080 && $0.height > 0 } ?? sorted[sorted.count / 2]
        case .highest:
            return sorted[0]
        case .saver:
            return sorted[sorted.count - 1]
        default:
            let target = settings.quality.targetHeight ?? 1080
            // 选不超过目标的最高档；没有则选最低档
            return sorted.first { $0.height <= target && $0.height > 0 } ?? sorted[sorted.count - 1]
        }
    }

    private func togglePlayPause() {
        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
            saveProgress(at: player.currentTime().seconds)
        } else {
            player.play()
            player.rate = Float(rate)
            isPlaying = true
        }
    }

    private func seek(by delta: Double) {
        guard let player else { return }
        let target = max(player.currentTime().seconds + delta, 0)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
    }

    private func playNext() {
        guard let next = context.next else { return }
        context = next
        startPlayback()
    }

    private func saveProgress(at seconds: Double) {
        guard let episode = context.episode, let player,
              let item = player.currentItem else { return }
        let duration = item.duration.seconds
        store.recordHistory(
            item: context.item, line: context.line, episode: episode,
            position: seconds,
            duration: duration.isFinite ? duration : 0
        )
    }

    private func teardown(shouldSaveProgress: Bool) {
        if shouldSaveProgress, let player {
            saveProgress(at: player.currentTime().seconds)
        }
        if let timeObserver, let player {
            player.removeTimeObserver(timeObserver)
        }
        timeObserver = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        endObserver = nil
        player?.pause()
        player = nil
        isPlaying = false
    }
}

/// 直达链接播放（粘贴 m3u8/mp4 地址直接播）
struct DirectPlayView: View {
    @EnvironmentObject private var settings: SettingsStore
    @State private var urlText = ""
    @State private var context: PlayContext? = nil
    @State private var errorText: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(text: "直达链接播放")
            Text("粘贴 m3u8 / mp4 播放地址，直接播放。")
                .font(.system(size: 13 * settings.fontScale))
                .foregroundStyle(.secondary)
            TextField("https://…/index.m3u8", text: $urlText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .padding(12)
                .background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            if let errorText {
                Text(errorText)
                    .font(.system(size: 13))
                    .foregroundStyle(.red)
            }
            Button("立即播放") {
                let trimmed = urlText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.hasPrefix("http"), URL(string: trimmed) != nil else {
                    errorText = "请输入有效的 http/https 播放地址"
                    return
                }
                errorText = nil
                let item = VideoItem(
                    sourceID: UUID(), sourceName: "直达链接", vodID: trimmed,
                    name: "直达播放", posterURL: "", remarks: "", year: "", area: "",
                    typeName: "", actor: "", director: "", content: "",
                    lines: [PlayLine(name: "直达", episodes: [Episode(name: "播放", url: trimmed)])]
                )
                context = PlayContext(item: item, line: item.lines[0], episodeIndex: 0)
            }
            .buttonStyle(GlassButtonStyle(prominent: true))
        }
        .padding(18)
        .glassCard()
        .fullScreenCover(item: $context) { ctx in
            PlayerView(context: ctx)
        }
    }
}
