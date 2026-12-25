import SwiftUI
import AVKit
import AVFoundation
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
    // v1.1.2 播放诊断 / 自动换线
    @State private var statusObservation: NSKeyValueObservation? = nil
    @State private var timeControlObservation: NSKeyValueObservation? = nil
    @State private var stalledObserver: NSObjectProtocol? = nil
    @State private var isBuffering = false
    @State private var failedObserver: NSObjectProtocol? = nil
    @State private var watchdogTask: Task<Void, Never>? = nil
    @State private var triedLineNames: Set<String> = []
    @State private var triedHTTPSUpgrade = false
    @State private var currentAttemptURL: String? = nil
    @State private var failureHandledForAttempt = false
    @State private var switchNote: String? = nil
    @State private var preservedPosition: Double = 0
    @State private var diagnosis: PlaybackDiagnosis? = nil
    @State private var diagnosisForItemID: String? = nil
    @State private var diagnosing = false
    @State private var copiedRule: String? = nil
    @State private var crossSourceCandidates: [VideoItem] = []
    @State private var crossSourceSearching = false
    @State private var crossSourceMessage: String? = nil
    @State private var playlistProbeGeneration = 0
    @State private var isFullscreen = false
    @State private var stallTask: Task<Void, Never>? = nil
    @State private var userPaused = false

    private let rates: [Double] = [0.75, 1.0, 1.25, 1.5, 2.0, 3.0]

    var body: some View {
        GeometryReader { windowGeo in
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 0) {
                    header
                    if player == nil, loadError != nil {
                        diagnosisPanel
                    } else {
                        videoArea(windowSize: windowGeo.size)
                    }
                    controls
                    episodeList
                }
            }
        }
        .fullScreenCover(isPresented: $isFullscreen) {
            ZStack {
                Color.black.ignoresSafeArea()
                if let player {
                    PlayerLayerView(player: player,
                                    fillMode: settings.fillMode,
                                    scale: settings.videoScale,
                                    offsetX: settings.videoOffsetX,
                                    offsetY: settings.videoOffsetY)
                        .brightness(settings.videoBrightness)
                        .contrast(settings.videoContrast)
                        .saturation(settings.videoSaturation)
                        .ignoresSafeArea()
                    if isBuffering {
                        ProgressView().tint(.white).scaleEffect(1.4)
                            .offset(y: -60)
                            .allowsHitTesting(false)
                    }
                    playerOverlay(player, fullscreen: true)
                    if longPressing { boostBadge }
                } else {
                    Button("退出全屏") { toggleFullscreen() }
                        .foregroundStyle(.white)
                }
            }
            .statusBarHidden(true)
        }
        .onChange(of: loadError) { _, error in
            if error != nil, isFullscreen {
                isFullscreen = false
                setLandscape(false)
            }
        }
        .onAppear {
            rate = settings.defaultRate
            startPlayback()
        }
        .onDisappear {
            playlistProbeGeneration += 1
            teardown(saveProgress: true)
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
                if isBuffering {
                    VStack(spacing: 10) {
                        ProgressView().tint(.white)
                        Text("正在连接播放源…")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color.white.opacity(0.8))
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.black.opacity(0.55)))
                    .allowsHitTesting(false)
                }
                if settings.showQualityBadge {
                    VStack {
                        HStack {
                            Text(qualityBadgeText)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.black.opacity(0.55)))
                                .padding(10)
                            Spacer()
                        }
                        Spacer()
                    }
                }
                playerOverlay(player, fullscreen: false)
                if longPressing { boostBadge }
            } else if let loadError {
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 34))
                        .foregroundStyle(.orange)
                    Text(loadError)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    Text("若开着 VPN 播不了，到「我的 → 网络配置」给播放域名设小火箭 DIRECT 直连。")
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

    private func playerOverlay(_ player: AVPlayer, fullscreen: Bool) -> some View {
        PlayerOverlay(player: player,
                      isPlaying: isPlaying,
                      isFullscreen: fullscreen,
                      hasNext: context.hasNext,
                      skipSeconds: settings.skipSeconds,
                      accent: settings.accent,
                      quality: settings.quality,
                      onPlayPause: { togglePlayPause() },
                      onNext: { playNext() },
                      onFullscreen: { toggleFullscreen() },
                      onQuality: { option in
                          settings.quality = option
                          applyQuality()
                      },
                      onBoost: { on in
                          longPressing = on
                          if isPlaying {
                              self.player?.rate = Float(on ? settings.longPressRate : rate)
                          }
                      })
    }

    private var boostBadge: some View {
        Text("\(String(format: "%g", settings.longPressRate))x")
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Capsule().fill(Color.black.opacity(0.55)))
            .allowsHitTesting(false)
    }

    private func toggleFullscreen() {
        isFullscreen.toggle()
        setLandscape(isFullscreen)
    }

    private func setLandscape(_ landscape: Bool) {
        guard let scene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene
        else { return }
        scene.requestGeometryUpdate(
            .iOS(interfaceOrientations: landscape ? .landscape : .portrait))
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


    // MARK: 播放诊断面板（v1.1.2：全部线路失败时出现）

    private var diagnosisPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "stethoscope")
                        .font(.system(size: 22))
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("播放诊断")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                        Text(loadError ?? "播放失败")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color.white.opacity(0.75))
                    }
                    Spacer()
                }
                if let switchNote {
                    Text(switchNote)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.orange.opacity(0.9))
                }
                if diagnosing {
                    HStack(spacing: 10) {
                        ProgressView().tint(.white)
                        Text("正在提取这部片全部集数与每条线路首尾集的分片/密钥域名…")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color.white.opacity(0.75))
                    }
                } else if let diagnosis {
                    diagnosisContent(diagnosis)
                }
                HStack(spacing: 10) {
                    Button("已加好规则，重试播放") {
                        startPlayback(resumePosition: preservedPosition)
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                    Button(crossSourceSearching ? "正在换源搜索…" : "换源搜同名片同集续播") {
                        searchCrossSource()
                    }
                    .buttonStyle(GlassButtonStyle())
                    .disabled(crossSourceSearching)
                }
                if let crossSourceMessage {
                    Text(crossSourceMessage)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.white.opacity(0.75))
                }
                ForEach(crossSourceCandidates) { candidate in
                    Button {
                        switchToCrossSource(candidate)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .foregroundStyle(settings.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(candidate.name)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text("来源：\(candidate.sourceName)\(candidate.lines.isEmpty ? "" : " · \(candidate.lines.count) 条线路")")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color.white.opacity(0.65))
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text("同集续播")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(settings.accent)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .frame(maxHeight: 460)
        .background(Color.white.opacity(0.06))
    }

    @ViewBuilder
    private func diagnosisContent(_ diagnosis: PlaybackDiagnosis) -> some View {
        Text("这部片共涉及 \(diagnosis.hosts.count) 个域名（深探了 \(diagnosis.probedPlaylists) 条播放列表：每条线路首集+尾集）。")
            .font(.system(size: 12.5))
            .foregroundStyle(Color.white.opacity(0.75))
        if diagnosis.unreachablePlaylists > 0 {
            Text("其中 \(diagnosis.unreachablePlaylists) 条播放列表连不上，多为小火箭分流没覆盖下面的域名，或源站拒绝代理出口。")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.orange.opacity(0.9))
        }
        if !diagnosis.webPageLines.isEmpty {
            Text("网页播放页线路（已跳过）：\(diagnosis.webPageLines.joined(separator: "、"))")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.white.opacity(0.75))
        }
        if diagnosis.missingRules.isEmpty {
            Text("这部片的域名已在 App 的直连清单里。若小火箭里还没加，按下面全部规则逐条核对补加（放规则列表最上面、FINAL 之前，全局路由选「配置」）：")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.white.opacity(0.75))
            ruleRows(diagnosis.allRules)
        } else {
            Text("下面 \(diagnosis.missingRules.count) 条还没进直连清单，逐条复制加进小火箭（放规则列表最上面、FINAL 之前，全局路由选「配置」），加好后点「已加好规则，重试播放」：")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.white.opacity(0.85))
            ruleRows(diagnosis.missingRules)
            Button(copiedRule == "__missing__" ? "已复制全部缺失规则" : "复制全部缺失规则") {
                SecureClipboard.copy(diagnosis.missingRules.joined(separator: "\n"))
                copiedRule = "__missing__"
            }
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(settings.accent)
            .buttonStyle(.plain)
        }
    }

    private func ruleRows(_ rules: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rules, id: \.self) { rule in
                HStack(spacing: 10) {
                    Text(rule)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Spacer()
                    Button(copiedRule == rule ? "已复制" : "复制") {
                        SecureClipboard.copy(rule)
                        copiedRule = rule
                    }
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(settings.accent)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(0.10)))
            }
        }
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
            // 清晰度 / 画面比例 / 全屏 / 下一集：等宽等高横排，文字不竖排
            HStack(spacing: 10) {
                qualityMenu
                aspectMenu
                Button {
                    toggleFullscreen()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(Capsule().fill(Color.white.opacity(0.16)))
                }
                .buttonStyle(.plain)
                if context.hasNext {
                    Button {
                        playNext()
                    } label: {
                        Label("下一集", systemImage: "forward.end.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(Capsule().fill(settings.accent))
                    }
                    .buttonStyle(.plain)
                }
            }
            if let switchNote {
                    Text(switchNote)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.orange.opacity(0.9))
                }
                if diagnosing {
                    HStack(spacing: 10) {
                        ProgressView().tint(.white)
                        Text("正在提取这部片全部集数与每条线路首尾集的分片/密钥域名…")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color.white.opacity(0.75))
                    }
                } else if let diagnosis {
                    diagnosisContent(diagnosis)
                }
                HStack(spacing: 10) {
                    Button("已加好规则，重试播放") {
                        startPlayback(resumePosition: preservedPosition)
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                    Button(crossSourceSearching ? "正在换源搜索…" : "换源搜同名片同集续播") {
                        searchCrossSource()
                    }
                    .buttonStyle(GlassButtonStyle())
                    .disabled(crossSourceSearching)
                }
                if let crossSourceMessage {
                    Text(crossSourceMessage)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.white.opacity(0.75))
                }
                ForEach(crossSourceCandidates) { candidate in
                    Button {
                        switchToCrossSource(candidate)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .foregroundStyle(settings.accent)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(candidate.name)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                Text("来源：\(candidate.sourceName)\(candidate.lines.isEmpty ? "" : " · \(candidate.lines.count) 条线路")")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color.white.opacity(0.65))
                                    .lineLimit(1)
                            }
                            Spacer()
                            Text("同集续播")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(settings.accent)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .frame(maxHeight: 460)
        .background(Color.white.opacity(0.06))
    }

    @ViewBuilder
    private func diagnosisContent(_ diagnosis: PlaybackDiagnosis) -> some View {
        Text("这部片共涉及 \(diagnosis.hosts.count) 个域名（深探了 \(diagnosis.probedPlaylists) 条播放列表：每条线路首集+尾集）。")
            .font(.system(size: 12.5))
            .foregroundStyle(Color.white.opacity(0.75))
        if diagnosis.unreachablePlaylists > 0 {
            Text("其中 \(diagnosis.unreachablePlaylists) 条播放列表连不上，多为小火箭分流没覆盖下面的域名，或源站拒绝代理出口。")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.orange.opacity(0.9))
        }
        if !diagnosis.webPageLines.isEmpty {
            Text("网页播放页线路（已跳过）：\(diagnosis.webPageLines.joined(separator: "、"))")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.white.opacity(0.75))
        }
        if diagnosis.missingRules.isEmpty {
            Text("这部片的域名已在 App 的直连清单里。若小火箭里还没加，按下面全部规则逐条核对补加（放规则列表最上面、FINAL 之前，全局路由选「配置」）：")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.white.opacity(0.75))
            ruleRows(diagnosis.allRules)
        } else {
            Text("下面 \(diagnosis.missingRules.count) 条还没进直连清单，逐条复制加进小火箭（放规则列表最上面、FINAL 之前，全局路由选「配置」），加好后点「已加好规则，重试播放」：")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.white.opacity(0.85))
            ruleRows(diagnosis.missingRules)
            Button(copiedRule == "__missing__" ? "已复制全部缺失规则" : "复制全部缺失规则") {
                SecureClipboard.copy(diagnosis.missingRules.joined(separator: "\n"))
                copiedRule = "__missing__"
            }
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(settings.accent)
            .buttonStyle(.plain)
        }
    }

    private func ruleRows(_ rules: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rules, id: \.self) { rule in
                HStack(spacing: 10) {
                    Text(rule)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                    Spacer()
                    Button(copiedRule == rule ? "已复制" : "复制") {
                        SecureClipboard.copy(rule)
                        copiedRule = rule
                    }
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(settings.accent)
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(0.10)))
            }
        }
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
                Button {
                    toggleFullscreen()
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(Color.white.opacity(0.16)))
                }
                .buttonStyle(.plain)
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
            if let switchNote {
                Text(switchNote)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.orange.opacity(0.9))
                    .frame(maxWidth: .infinity, alignment: .leading)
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
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .frame(maxWidth: .infinity, minHeight: 36)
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
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .frame(maxWidth: .infinity, minHeight: 36)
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
                        teardown(saveProgress: true)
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

    private func startPlayback(resumePosition: Double = 0) {
        playlistProbeGeneration += 1
        teardown(saveProgress: true)
        loadError = nil
        qualityNote = nil
        switchNote = nil
        variants = []
        activeVariantURL = nil
        triedLineNames = []
        triedHTTPSUpgrade = false
        preservedPosition = resumePosition
        diagnosis = nil
        diagnosisForItemID = nil
        crossSourceCandidates = []
        crossSourceMessage = nil
        attemptCurrentLine(seekTo: resumePosition > 0 ? resumePosition : nil)
    }

    /// 尝试播放当前线路当前集；网页播放页直接判失败走换线/诊断流程
    private func attemptCurrentLine(seekTo: Double? = nil) {
        loadError = nil
        variants = []
        activeVariantURL = nil
        guard let episode = context.episode,
              URL(string: episode.url) != nil else {
            loadError = "播放地址无效"
            runDiagnosis()
            return
        }
        triedLineNames.insert(context.line.name)
        if PlaybackURLClassifier.isWebPage(episode.url) {
            currentAttemptURL = episode.url
            failureHandledForAttempt = false
            handleFailure(reason: "「\(context.line.name)」是网页播放页地址（如 /share/ 类），不是可直接播放的媒体流。")
            return
        }
        // 先按原地址起播，再异步探测档位/域名，探测到多档后按清晰度偏好切档
        beginPlaying(urlString: episode.url, resume: seekTo == nil, seekTo: seekTo)
        if settings.probePlaylist {
            let episodeURL = episode.url
            playlistProbeGeneration += 1
            let probeGeneration = playlistProbeGeneration
            Task {
                let result = await PlaylistProbe.probe(urlString: episodeURL)
                await MainActor.run {
                    // 期间可能已换线/换集/退出，旧探测结果不覆盖
                    guard probeGeneration == playlistProbeGeneration,
                          context.episode?.url == episodeURL,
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

    /// 播放失败处理（v1.1.2）：先诊断收集域名，再依次
    /// http 升级 https 重试 → 自动换其他线路（保留进度）→ 全部失败出诊断面板。
    private func handleFailure(reason: String) {
        guard !failureHandledForAttempt else { return }
        failureHandledForAttempt = true
        watchdogTask?.cancel()
        watchdogTask = nil
        let position = player?.currentTime().seconds ?? 0
        if position.isFinite, position > preservedPosition {
            preservedPosition = position
        }
        // 失败先诊断：后台提取这部片全部域名进直连清单（面板稍后复用同一结果）
        runDiagnosis()

        // 0) 切过清晰度档位后失败：先回退到原始地址，不急着换线
        if let attempt = currentAttemptURL,
           let original = context.episode?.url,
           attempt != original,
           variants.contains(where: { $0.url == attempt }) {
            variants = []
            qualityNote = "所选清晰度播不了，已回退到源站默认档。"
            teardown(saveProgress: false)
            beginPlaying(urlString: original, resume: false,
                         seekTo: preservedPosition > 0 ? preservedPosition : nil)
            return
        }

        // 1) http 地址升级 https 再试一次
        if let attempt = currentAttemptURL,
           !triedHTTPSUpgrade,
           !PlaybackURLClassifier.isWebPage(attempt),
           let upgraded = PlaybackURLClassifier.upgradedToHTTPS(attempt) {
            triedHTTPSUpgrade = true
            switchNote = "http 播放地址已自动升级 https 重试…"
            teardown(saveProgress: false)
            beginPlaying(urlString: upgraded, resume: false,
                         seekTo: preservedPosition > 0 ? preservedPosition : nil)
            return
        }

        // 2) 自动探测并切换到能播的其他线路，保留进度（设置里可关）
        if settings.autoSwitchLineOnFailure, let nextLine = nextPlayableLine() {
            switchNote = "「\(context.line.name)」播不了，已自动切换到「\(nextLine.name)」继续播放（进度保留）。"
            context = PlayContext(item: context.item, line: nextLine,
                                  episodeIndex: matchingEpisodeIndex(in: nextLine))
            triedHTTPSUpgrade = false
            teardown(saveProgress: false)
            attemptCurrentLine(seekTo: preservedPosition > 0 ? preservedPosition : nil)
            return
        }

        // 3) 全部线路失败：停播，出诊断面板（含缺失分流规则与换源入口）
        teardown(saveProgress: false)
        loadError = reason
    }

    /// 还没试过、且当前集不是网页播放页的下一条线路
    private func nextPlayableLine() -> PlayLine? {
        context.item.lines.first { line in
            guard !triedLineNames.contains(line.name),
                  !PlaybackURLClassifier.isWebPageLine(line) else { return false }
            let index = matchingEpisodeIndex(in: line)
            guard line.episodes.indices.contains(index) else { return false }
            return !PlaybackURLClassifier.isWebPage(line.episodes[index].url)
        }
    }

    /// 在另一条线路里定位同一集：优先同下标，其次同集名，最后钳到范围内
    private func matchingEpisodeIndex(in line: PlayLine) -> Int {
        if line.episodes.indices.contains(context.episodeIndex) {
            return context.episodeIndex
        }
        if let currentName = context.episode?.name,
           let byName = line.episodes.firstIndex(where: { $0.name == currentName }) {
            return byName
        }
        return max(0, min(context.episodeIndex, line.episodes.count - 1))
    }

    /// 运行播放诊断（同一部片只算一次缺失规则，避免域名入库后缺失清单被洗掉）
    private func runDiagnosis(force: Bool = false) {
        if !force, diagnosisForItemID == context.item.id,
           diagnosis != nil || diagnosing {
            return
        }
        diagnosing = true
        let item = context.item
        diagnosisForItemID = item.id
        let knownHosts = store.directHosts
        Task {
            let result = await PlaybackDiagnoser.diagnose(item: item, knownHosts: knownHosts)
            await MainActor.run {
                diagnosing = false
                // 期间换了片则丢弃旧结果
                guard context.item.id == item.id else { return }
                diagnosis = result
                diagnosisForItemID = item.id
                store.addDiscoveredHosts(Set(result.hosts))
            }
        }
    }

    /// 全部线路失败时换源：跨其他启用源搜同名片，选后同集续播
    private func searchCrossSource() {
        let title = context.item.name
        let currentSourceID = context.item.sourceID
        let sources = store.enabledSources.filter { $0.id != currentSourceID }
        crossSourceCandidates = []
        crossSourceMessage = nil
        guard !sources.isEmpty else {
            crossSourceMessage = "没有其他启用的源可换。先到「我的 → 源管理」多添加几个源。"
            return
        }
        crossSourceSearching = true
        let timeout = settings.searchTimeout
        Task {
            let client = CMSClient(timeout: timeout)
            let outcomes = await withTaskGroup(of: [VideoItem].self) { group in
                for source in sources {
                    group.addTask {
                        (try? await client.search(source: source, keyword: title)) ?? []
                    }
                }
                var collected: [[VideoItem]] = []
                for await list in group {
                    collected.append(list)
                }
                return collected
            }
            await MainActor.run {
                crossSourceSearching = false
                var seen = Set<String>()
                var merged: [VideoItem] = []
                for list in outcomes {
                    for item in list
                    where item.name == title || item.name.contains(title) || title.contains(item.name) {
                        if seen.insert(item.id).inserted {
                            merged.append(item)
                        }
                    }
                }
                // 完全同名排前面
                crossSourceCandidates = merged.sorted {
                    ($0.name == title ? 0 : 1) < ($1.name == title ? 0 : 1)
                }
                if merged.isEmpty {
                    crossSourceMessage = "其他源没搜到同名片，确认源都启用且能连上，或稍后再试。"
                }
            }
        }
    }

    /// 换源续播：补详情后选第一条可播线路的同集，保留进度
    private func switchToCrossSource(_ candidate: VideoItem) {
        let position = preservedPosition
        let episodeIndex = context.episodeIndex
        let episodeName = context.episode?.name
        Task {
            var item = candidate
            if item.lines.isEmpty, let source = store.source(by: item.sourceID),
               let detailed = try? await CMSClient(timeout: settings.requestTimeout)
                   .detail(source: source, vodID: item.vodID) {
                item = detailed
            }
            await MainActor.run {
                guard let line = item.lines.first(where: {
                    !$0.episodes.isEmpty && !PlaybackURLClassifier.isWebPageLine($0)
                }) else {
                    crossSourceMessage = "「\(item.sourceName)」这部片只有网页播放页线路，播不了，换一个试试。"
                    return
                }
                var index = max(0, min(episodeIndex, line.episodes.count - 1))
                if !line.episodes.indices.contains(episodeIndex),
                   let episodeName,
                   let byName = line.episodes.firstIndex(where: { $0.name == episodeName }) {
                    index = byName
                }
                context = PlayContext(item: item, line: line, episodeIndex: index)
                startPlayback(resumePosition: position)
                switchNote = "已换源到「\(item.sourceName)」同集续播（进度保留）。"
            }
        }
    }

    private func beginPlaying(urlString: String, resume: Bool, seekTo: Double? = nil) {
        guard let url = URL(string: urlString) else {
            loadError = "播放地址无效"
            return
        }
        // AVPlayer 默认不带浏览器请求头，不少源站 CDN 会因此拒绝分片，
        // 表现为黑屏无声无报错。带上 UA + Referer 与网页版/探测请求一致。
        var headers: [String: String] = [
            "User-Agent": BrowserHeaders.userAgents[0],
            "Accept": "*/*"
        ]
        if let scheme = url.scheme, let host = url.host {
            headers["Referer"] = "\(scheme)://\(host)/"
        }
        // 用字符串键而非 SDK 常量 AVURLAssetHTTPHeaderFieldsKey：
        // Xcode 26 工具链下该常量不在作用域内（Copilot 修复 f9e6490），
        // 两者等价，常量的原始值就是这个字符串。
        let asset = AVURLAsset(url: url,
                               options: ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let item = AVPlayerItem(asset: asset)
        item.preferredPeakBitRate = settings.quality.peakBitRate
        try? AVAudioSession.sharedInstance().setActive(true)
        let newPlayer = AVPlayer(playerItem: item)
        newPlayer.allowsExternalPlayback = true
        player = newPlayer
        activeVariantURL = urlString
        currentAttemptURL = urlString
        failureHandledForAttempt = false
        loadError = nil

        var startPosition: Double = 0
        if let seekTo, seekTo > 0 {
            startPosition = seekTo
            newPlayer.seek(to: CMTime(seconds: seekTo, preferredTimescale: 600))
        } else if resume, settings.resumePlayback,
                  let episode = context.episode,
                  let entry = store.historyEntry(for: episode.url),
                  entry.positionSeconds > 5,
                  entry.durationSeconds <= 0 || entry.positionSeconds < entry.durationSeconds - 10 {
            startPosition = entry.positionSeconds
            newPlayer.seek(to: CMTime(seconds: entry.positionSeconds, preferredTimescale: 600))
        }

        preservedPosition = max(preservedPosition, startPosition)
        userPaused = false
        isBuffering = true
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

        // 失败检测（v1.1.2）：item 状态变 failed / 播放中途失败通知 / 起播超时
        statusObservation = item.observe(\.status, options: [.new]) { observed, _ in
            guard observed.status == .failed else { return }
            Task { @MainActor in
                guard player?.currentItem === observed else { return }
                handleFailure(reason: "播放失败：\(observed.error?.localizedDescription ?? "连接不到源站或播放 CDN")")
            }
        }
        failedObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { notification in
            let error = notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
            Task { @MainActor in
                guard player?.currentItem === item else { return }
                handleFailure(reason: "播放中断：\(error?.localizedDescription ?? "源站连接中断")")
            }
        }
        timeControlObservation = newPlayer.observe(\.timeControlStatus, options: [.new]) { observed, _ in
            Task { @MainActor in
                guard player === observed else { return }
                switch observed.timeControlStatus {
                case .playing:
                    isBuffering = false
                    isPlaying = true
                    stallTask?.cancel()
                    stallTask = nil
                case .waitingToPlayAtSpecifiedRate:
                    isBuffering = true
                    guard stallTask == nil else { return }
                    stallTask = Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 30_000_000_000)
                        guard !Task.isCancelled, player === observed,
                              observed.timeControlStatus == .waitingToPlayAtSpecifiedRate else { return }
                        handleFailure(reason: "缓冲超过 30 秒仍未恢复，线路可能已失效或网络中断。")
                    }
                case .paused:
                    // 来电、拔耳机等系统暂停
                    isBuffering = false
                    isPlaying = false
                    stallTask?.cancel()
                    stallTask = nil
                @unknown default:
                    break
                }
            }
        }
        stalledObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemPlaybackStalled,
            object: item,
            queue: .main
        ) { _ in
            Task { @MainActor in
                guard player?.currentItem === item else { return }
                isBuffering = true
            }
        }
        watchdogTask?.cancel()
        watchdogTask = Task {
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard player?.currentItem === item, !userPaused else { return }
                // 黑屏无声也算失败：15 秒进度没前进且不在播放状态，
                // 不再无限黑下去，走诊断/自动换线
                let advanced = item.currentTime().seconds - startPosition
                if item.status == .failed
                    || (advanced <= 1 && newPlayer.timeControlStatus != .playing) {
                    handleFailure(reason: "播放源连接超时（15 秒未出画面），多为分流未覆盖播放 CDN 域名、源站拒绝或该线路已失效。")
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
        teardown(saveProgress: false)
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
            userPaused = true
            player.pause()
            isPlaying = false
            saveProgress(at: player.currentTime().seconds)
        } else {
            userPaused = false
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
        teardown(saveProgress: true)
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

    private func teardown(saveProgress shouldSaveProgress: Bool) {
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
        if let failedObserver {
            NotificationCenter.default.removeObserver(failedObserver)
        }
        failedObserver = nil
        statusObservation?.invalidate()
        statusObservation = nil
        timeControlObservation?.invalidate()
        timeControlObservation = nil
        if let stalledObserver {
            NotificationCenter.default.removeObserver(stalledObserver)
        }
        stalledObserver = nil
        isBuffering = false
        watchdogTask?.cancel()
        watchdogTask = nil
        stallTask?.cancel()
        stallTask = nil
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
                .submitLabel(.go)
                .onSubmit { dismissKeyboard() }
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
