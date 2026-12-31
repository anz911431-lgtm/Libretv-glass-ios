import SwiftUI

/// 直达链接播放（万能播放器入口）：从粘贴的整段文字里提取网址，
/// 识别系统播放器可播格式后带浏览器 UA/Referer 播放（PlayerView 内已处理）；
/// mkv/avi/flv 等 AVPlayer 不支持的格式如实提示，不假装能播。
struct DirectPlayView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    @State private var urlText = ""
    @State private var context: PlayContext? = nil
    @State private var errorText: String? = nil

    /// AVPlayer 可直接播放的格式
    private static let playableFormats: Set<String> = ["m3u8", "mp4", "mov", "m4v", "mp3", "aac", "wav"]
    /// 常见但 AVPlayer 不支持的格式
    private static let unsupportedFormats: Set<String> = [
        "mkv", "avi", "flv", "wmv", "rmvb", "rm", "webm", "mpg", "mpeg", "3gp", "ts", "m2ts", "vob", "asf", "f4v",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: tuning.v("directSpacing")) {
            SectionTitle(text: "直达链接播放")
            Text("粘贴视频链接直接播放，整段分享文字也能自动提取网址。支持 m3u8 / mp4 / mov / m4v 等系统可播格式；mkv / avi / flv 等格式系统播放器不支持，会明确提示。")
                .font(.system(size: tuning.v("directTextSize") * settings.fontScale))
                .foregroundStyle(tuning.c("directTextColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
            TextField("https://…/index.m3u8", text: $urlText, axis: .vertical)
                .lineLimit(1...3)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.go)
                .onSubmit { dismissKeyboard(); play() }
                .padding(tuning.v("directFieldPadding"))
                .background(tuning.hasColorOverride("directFieldBgColor")
                            ? AnyShapeStyle(tuning.c("directFieldBgColor", fallback: Color.clear))
                            : AnyShapeStyle(.ultraThinMaterial),
                            in: RoundedRectangle(cornerRadius: tuning.v("directFieldRadius"), style: .continuous))
            if let errorText {
                Text(errorText)
                    .font(.system(size: 13))
                    .foregroundStyle(tuning.c("dangerColor", fallback: .red))
            }
            Button("立即播放") { play() }
                .buttonStyle(GlassButtonStyle(prominent: true))
        }
        .padding(tuning.v("directCardPadding"))
        .glassCard()
        .fullScreenCover(item: $context) { ctx in
            PlayerView(context: ctx)
        }
    }

    /// 从粘贴文本中提取第一个 http/https 网址（容忍前后带标题、空格与标点）
    private static func extractURL(from text: String) -> URL? {
        let pattern = #"https?://[^\s<>"'，。；：、）】》]+"#
        guard let range = text.range(of: pattern, options: .regularExpression) else { return nil }
        var raw = String(text[range])
        while let last = raw.last, ".,;:!?)]}\u{3002}".contains(last) {
            raw.removeLast()
        }
        return URL(string: raw)
    }

    private func play() {
        dismissKeyboard()
        guard let url = Self.extractURL(from: urlText) else {
            errorText = "没找到有效的 http/https 链接，请粘贴完整的视频网址。"
            return
        }
        let ext = url.pathExtension.lowercased()
        let looksLikeHLS = url.absoluteString.lowercased().contains(".m3u8")
        if Self.unsupportedFormats.contains(ext) {
            errorText = "「.\(ext)」格式系统播放器不支持，无法直接播放；请换 m3u8 / mp4 / mov / m4v 链接。"
            return
        }
        guard Self.playableFormats.contains(ext) || looksLikeHLS else {
            errorText = ext.isEmpty
                ? "无法识别这个链接的视频格式（网址里没有扩展名），请确认是 m3u8 / mp4 / mov / m4v 直链。"
                : "无法识别「.\(ext)」格式，请确认是 m3u8 / mp4 / mov / m4v 直链。"
            return
        }
        errorText = nil
        let title = url.deletingPathExtension().lastPathComponent
        let item = VideoItem.direct(link: url.absoluteString, name: title.isEmpty ? "直达播放" : title)
        context = PlayContext(item: item, line: item.lines[0], episodeIndex: 0)
    }
}
