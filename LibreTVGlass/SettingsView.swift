import SwiftUI
import UIKit

/// 极度个性化设置：预设 + 搜索 + 实时预览 + 7 组细调，全部实时生效并持久化
struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @State private var showResetConfirm = false
    @State private var searchText = ""
    @State private var backupText = ""
    @State private var backupMessage: String? = nil
    @State private var expandedSections: Set<String> = []   // 子设置默认全部折叠

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    searchBar
                    // 整体大玻璃框：全部子设置在一个大框内，分隔线分开，
                    // 每组默认折叠，点标题展开调节（搜索时自动展开命中的组）
                    VStack(alignment: .leading, spacing: 0) {
                        if matches("预设 主题 背景 玻璃 预览") { previewCard }
                        if matches("预设 一键 森绿 云雾 樱 晚霞 森夜 极简 影院") { presetSection }
                        if matches("外观 主题色 背景 远山 底栏 滑块 液态玻璃 深色 浅色 玻璃 透明 模糊 圆角") { appearanceSection }
                        if matches("布局 海报 列数 间距 边距 比例 角标 备注 副标题 字体") { layoutSection }
                        if matches("首页 搜索 分类 排序 聚合 去重 超时") { homeSearchSection }
                        if matches("清晰度 画质 2160 1080 720 省流 码率") { qualitySection }
                        if matches("比例 画面 屏幕 分辨率 自定义 填充 缩放 偏移 滤镜 亮度 对比 饱和") { aspectSection }
                        if matches("播放 倍速 连播 续播 长按 快进 选集 探测 换线 诊断 失败") { playbackSection }
                        if matches("备份 导出 导入 重置 恢复默认") { backupSection }
                    }
                    .padding(.vertical, 4)
                    .glassCard()
                }
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("个性化设置")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("确定恢复全部默认设置吗？", isPresented: $showResetConfirm,
                            titleVisibility: .visible) {
            Button("恢复默认", role: .destructive) {
                withAnimation { settings.resetAll() }
            }
            Button("取消", role: .cancel) {}
        }
    }

    private func matches(_ keywords: String) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        if query.isEmpty { return true }
        return keywords.contains(query)
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("搜索设置，如：清晰度、比例、远山", text: $searchText)
                .autocorrectionDisabled()
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .glassCard(interactive: true)
    }

    // 实时预览（子设置，默认折叠）
    private var previewCard: some View {
        sectionCard(title: "液态玻璃预览") {
            HStack(spacing: 10) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(settings.accent)
                Text("拖动下面的滑块，这里实时变化")
                    .font(.system(size: 12.5 * settings.fontScale))
                    .foregroundStyle(.secondary)
                Spacer()
                GlassToggle(isOn: $settings.glassInteractive)
            }
            GlassSlider(value: $settings.glassOpacity, range: 0.1...1.0)
            HStack {
                Text("玻璃透明度")
                Spacer()
                Text("\(Int(settings.glassOpacity * 100))%")
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 13 * settings.fontScale))
        }
    }

    private var presetSection: some View {
        sectionCard(title: "一键预设") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3),
                      spacing: 10) {
                ForEach(SettingsPreset.allCases) { preset in
                    Button {
                        withAnimation { settings.applyPreset(preset) }
                    } label: {
                        VStack(spacing: 7) {
                            Image(systemName: preset.icon)
                                .font(.system(size: 20))
                                .foregroundStyle(settings.accent)
                            Text(preset.label)
                                .font(.system(size: 12.5 * settings.fontScale, weight: .medium))
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .glassCard(interactive: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var appearanceSection: some View {
        sectionCard(title: "外观") {
            rowLabel("主题色")
            HStack(spacing: 14) {
                ForEach(ThemeColorOption.allCases) { option in
                    Button {
                        withAnimation { settings.themeColor = option }
                    } label: {
                        VStack(spacing: 6) {
                            Circle()
                                .fill(LinearGradient(colors: [option.color.opacity(0.65), option.color],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                                .overlay(Circle().stroke(Color.white.opacity(0.8), lineWidth: 1))
                                .overlay(
                                    Circle().stroke(option.color,
                                                    lineWidth: settings.themeColor == option ? 2.5 : 0)
                                        .padding(-4)
                                )
                                .frame(width: 40, height: 40)
                                .shadow(color: option.color.opacity(0.4), radius: 6, y: 3)
                            Text(option.label)
                                .font(.system(size: 11))
                                .foregroundStyle(settings.themeColor == option ? .primary : .secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
            rowLabel("外观模式（深色为森夜）")
            GlassSegmented(
                options: AppearanceMode.allCases.map { (value: $0, label: $0.label) },
                selection: $settings.appearance
            )
            rowLabel("背景风格")
            ScrollView(.horizontal, showsIndicators: false) {
                GlassSegmented(
                    options: BackgroundStyle.allCases.map { (value: $0, label: $0.label) },
                    selection: $settings.backgroundStyle
                )
            }
            sliderRow(title: "柔光模糊强度", valueText: "\(Int(settings.blurRadius))",
                      value: $settings.blurRadius, range: 0...40, step: 1)
            toggleRow(title: "远山剪影", subtitle: "森绿远山背景层",
                      isOn: $settings.showMountains)
            sliderRow(title: "远山浓度", valueText: "\(Int(settings.mountainOpacity * 100))%",
                      value: $settings.mountainOpacity, range: 0...1, step: 0.01)
            sliderRow(title: "玻璃不透明度", valueText: "\(Int(settings.glassOpacity * 100))%",
                      value: $settings.glassOpacity, range: 0.1...1.0, step: 0.01)
            sliderRow(title: "卡片圆角", valueText: "\(Int(settings.cornerRadius))",
                      value: $settings.cornerRadius, range: 8...36, step: 1)
            toggleRow(title: "玻璃交互反馈", subtitle: "iOS 26 上按压时玻璃形变",
                      isOn: $settings.glassInteractive)
            sliderRow(title: "悬浮底栏不透明度", valueText: "\(Int(settings.tabBarOpacity * 100))%",
                      value: $settings.tabBarOpacity, range: 0.3...1, step: 0.01)
            toggleRow(title: "底栏显示文字", subtitle: "关掉只显示图标",
                      isOn: $settings.tabBarLabels)
            rowLabel("底部滑块样式（旧版保留，原生底栏下不生效）")
            GlassSegmented(
                options: TabSliderStyle.allCases.map { (value: $0, label: $0.label) },
                selection: $settings.tabSliderStyle
            )
        }
    }

    private var layoutSection: some View {
        sectionCard(title: "布局与海报") {
            sliderRow(title: "字体大小", valueText: "\(Int(settings.fontScale * 100))%",
                      value: $settings.fontScale, range: 0.85...1.3, step: 0.01)
            HStack {
                Text("海报列数").font(.system(size: 14.5 * settings.fontScale))
                Spacer()
                GlassSegmented(
                    options: [2, 3, 4, 5].map { (value: $0, label: "\($0) 列") },
                    selection: $settings.posterColumns
                )
            }
            HStack {
                Text("海报比例").font(.system(size: 14.5 * settings.fontScale))
                Spacer()
                GlassSegmented(
                    options: PosterRatioOption.allCases.map { (value: $0, label: $0.label) },
                    selection: $settings.posterRatio
                )
            }
            sliderRow(title: "网格间距", valueText: "\(Int(settings.gridSpacing))",
                      value: $settings.gridSpacing, range: 4...24, step: 1)
            sliderRow(title: "页面边距", valueText: "\(Int(settings.pagePadding))",
                      value: $settings.pagePadding, range: 8...28, step: 1)
            sliderRow(title: "卡片内边距", valueText: "\(Int(settings.cardPadding))",
                      value: $settings.cardPadding, range: 4...18, step: 1)
            toggleRow(title: "显示资源来源信息", subtitle: "海报角标、收藏与详情页显示源名称",
                      isOn: $settings.showSourceBadge)
            toggleRow(title: "显示更新备注", subtitle: "海报右下角如「更新至第44集」",
                      isOn: $settings.showRemarks)
            toggleRow(title: "显示副标题", subtitle: "年份 · 地区 · 类型",
                      isOn: $settings.showSubtitle)
        }
    }

    private var homeSearchSection: some View {
        sectionCard(title: "首页与搜索") {
            toggleRow(title: "首页聚合全部源", subtitle: "关掉只显示第一个启用源",
                      isOn: $settings.homeAggregateAll)
            toggleRow(title: "显示分类栏", subtitle: "首页顶部分类筛选",
                      isOn: $settings.showCategories)
            rowLabel("首页排序")
            GlassSegmented(
                options: HomeSortOption.allCases.map { (value: $0, label: $0.label) },
                selection: $settings.homeSort
            )
            toggleRow(title: "搜索同名去重", subtitle: "跨源同名只保留一条",
                      isOn: $settings.searchDedupe)
            sliderRow(title: "接口超时（秒）", valueText: "\(Int(settings.requestTimeout))",
                      value: $settings.requestTimeout, range: 5...30, step: 1)
            sliderRow(title: "搜索超时（秒）", valueText: "\(Int(settings.searchTimeout))",
                      value: $settings.searchTimeout, range: 5...30, step: 1)
        }
    }

    private var qualitySection: some View {
        sectionCard(title: "播放清晰度") {
            ScrollView(.horizontal, showsIndicators: false) {
                GlassSegmented(
                    options: QualityOption.allCases.map { (value: $0, label: $0.label) },
                    selection: $settings.quality
                )
            }
            Text("多档源切到对应档位播放；单档源限制峰值码率，播放页会显示当前实际分辨率与源站档位。")
                .font(.system(size: 12.5 * settings.fontScale))
                .foregroundStyle(.secondary)
            toggleRow(title: "播放页清晰度角标", subtitle: "右上角显示档位与实际分辨率",
                      isOn: $settings.showQualityBadge)
            toggleRow(title: "探测播放列表", subtitle: "解析档位并收集分片/密钥域名供分流规则",
                      isOn: $settings.probePlaylist)
        }
    }

    private var aspectSection: some View {
        let info = DeviceScreenInfo.current
        return sectionCard(title: "画面比例与本机屏幕") {
            ScrollView(.horizontal, showsIndicators: false) {
                GlassSegmented(
                    options: AspectMode.allCases.map { (value: $0, label: $0.label) },
                    selection: $settings.aspectMode
                )
            }
            if settings.aspectMode == .custom {
                sliderRow(title: "自定义宽", valueText: String(format: "%.1f", settings.customAspectWidth),
                          value: $settings.customAspectWidth, range: 1...32, step: 0.5)
                sliderRow(title: "自定义高", valueText: String(format: "%.1f", settings.customAspectHeight),
                          value: $settings.customAspectHeight, range: 1...32, step: 0.5)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text("本机屏幕：\(info.pixelWidth)×\(info.pixelHeight) 像素 · \(Int(info.pointWidth))×\(Int(info.pointHeight)) pt · @\(String(format: "%g", info.scale))x")
                Text("屏幕比例：\(info.ratioText)，选「本机屏幕」即按此比例排布画面。")
            }
            .font(.system(size: 12.5 * settings.fontScale))
            .foregroundStyle(.secondary)
            rowLabel("填充方式")
            GlassSegmented(
                options: FillMode.allCases.map { (value: $0, label: $0.label) },
                selection: $settings.fillMode
            )
            sliderRow(title: "画面缩放", valueText: "\(Int(settings.videoScale * 100))%",
                      value: $settings.videoScale, range: 0.5...2.0, step: 0.01)
            sliderRow(title: "水平偏移", valueText: "\(Int(settings.videoOffsetX))",
                      value: $settings.videoOffsetX, range: -120...120, step: 1)
            sliderRow(title: "垂直偏移", valueText: "\(Int(settings.videoOffsetY))",
                      value: $settings.videoOffsetY, range: -120...120, step: 1)
            sliderRow(title: "亮度", valueText: String(format: "%.2f", settings.videoBrightness),
                      value: $settings.videoBrightness, range: -0.4...0.4, step: 0.01)
            sliderRow(title: "对比度", valueText: String(format: "%.2f", settings.videoContrast),
                      value: $settings.videoContrast, range: 0.5...1.6, step: 0.01)
            sliderRow(title: "饱和度", valueText: String(format: "%.2f", settings.videoSaturation),
                      value: $settings.videoSaturation, range: 0...2.0, step: 0.01)
        }
    }

    private var playbackSection: some View {
        sectionCard(title: "播放器行为") {
            HStack {
                Text("默认倍速").font(.system(size: 14.5 * settings.fontScale))
                Spacer()
                GlassSegmented(
                    options: [0.75, 1.0, 1.25, 1.5, 2.0].map {
                        (value: $0, label: $0 == 1.0 ? "1.0x" : String(format: "%gx", $0))
                    },
                    selection: $settings.defaultRate
                )
            }
            HStack {
                Text("长按倍速").font(.system(size: 14.5 * settings.fontScale))
                Spacer()
                GlassSegmented(
                    options: [1.5, 2.0, 3.0].map {
                        (value: $0, label: String(format: "%gx", $0))
                    },
                    selection: $settings.longPressRate
                )
            }
            sliderRow(title: "快进/快退秒数", valueText: "\(Int(settings.skipSeconds)) 秒",
                      value: $settings.skipSeconds, range: 5...60, step: 5)
            HStack {
                Text("选集列数").font(.system(size: 14.5 * settings.fontScale))
                Spacer()
                GlassSegmented(
                    options: [3, 4, 5, 6].map { (value: $0, label: "\($0) 列") },
                    selection: $settings.episodeColumns
                )
            }
            toggleRow(title: "自动连播", subtitle: "播完自动播下一集",
                      isOn: $settings.autoPlayNext)
            toggleRow(title: "断点续播", subtitle: "从上次看到的位置继续",
                      isOn: $settings.resumePlayback)
            toggleRow(title: "播放失败自动换线", subtitle: "播不了时自动试其他线路并保留进度，全部失败再出诊断面板",
                      isOn: $settings.autoSwitchLineOnFailure)
        }
    }

    private var backupSection: some View {
        sectionCard(title: "备份与重置") {
            HStack(spacing: 12) {
                Button("复制设置备份") {
                    SecureClipboard.copy(settings.exportJSON())
                    backupMessage = "已复制到剪贴板，粘贴保存即可。"
                }
                .buttonStyle(GlassButtonStyle())
                Button("从剪贴板导入") {
                    if let text = UIPasteboard.general.string,
                       settings.importJSON(text) {
                        backupMessage = "导入成功，设置已生效。"
                    } else {
                        backupMessage = "剪贴板里没有有效的设置备份。"
                    }
                }
                .buttonStyle(GlassButtonStyle())
            }
            if let backupMessage {
                Text(backupMessage)
                    .font(.system(size: 12.5 * settings.fontScale))
                    .foregroundStyle(.secondary)
            }
            Button(role: .destructive) {
                showResetConfirm = true
            } label: {
                Text("恢复默认设置").frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassButtonStyle())
        }
    }

    // MARK: 小组件

    /// 子设置组：大玻璃框内的一段，标题行可点折叠/展开（默认折叠），
    /// 组与组之间以分隔线分开；搜索时命中的组自动展开
    private func sectionCard<Content: View>(title: String,
                                            @ViewBuilder content: () -> Content) -> some View {
        let isOpen = expandedSections.contains(title)
            || !searchText.trimmingCharacters(in: .whitespaces).isEmpty
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.85)) {
                    if expandedSections.contains(title) {
                        expandedSections.remove(title)
                    } else {
                        expandedSections.insert(title)
                    }
                }
            } label: {
                HStack {
                    SectionTitle(text: title)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.primary.opacity(0.55))
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isOpen {
                VStack(alignment: .leading, spacing: 14) {
                    content()
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider().padding(.leading, 18)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func rowLabel(_ text: String) -> some View {
        Text(text).font(.system(size: 14.5 * settings.fontScale))
    }

    private func sliderRow(title: String, valueText: String,
                           value: Binding<Double>,
                           range: ClosedRange<Double>, step: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 14.5 * settings.fontScale))
                Spacer()
                Text(valueText)
                    .font(.system(size: 13.5 * settings.fontScale))
                    .foregroundStyle(.secondary)
            }
            GlassSlider(value: value, range: range, step: step)
        }
    }

    private func toggleRow(title: String, subtitle: String,
                           isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 14.5 * settings.fontScale))
                Text(subtitle)
                    .font(.system(size: 12 * settings.fontScale))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            GlassToggle(isOn: isOn)
        }
    }
}

// MARK: - 我的

struct MineView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.openURL) private var openURL
    @State private var checkingUpdate = false
    @State private var updateMessage: String? = nil
    @State private var latestVersion: String? = nil

    private var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    statsCard
                    // 整体大框式：全部入口在一个大玻璃卡内，Divider 分隔
                    VStack(spacing: 0) {
                        NavigationLink {
                            GuideView()
                        } label: {
                            menuRow(icon: "book.fill",
                                    title: "使用说明")
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 70)
                        NavigationLink {
                            SourcesView()
                        } label: {
                            menuRow(icon: "antenna.radiowaves.left.and.right",
                                    title: "源管理")
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 70)
                        NavigationLink {
                            SettingsHubView()
                        } label: {
                            menuRow(icon: "gearshape.fill",
                                    title: "设置")
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 70)
                        updateCard
                    }
                    .padding(.vertical, 4)
                    .glassCard()

                    Text("LibreTV Glass · 本地收藏与历史只保存在你的手机上。本 App 不内置任何影视源，请只添加你有权使用的接口。")
                        .font(.system(size: 12 * settings.fontScale))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("我的")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var updateCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 14) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 19))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(LinearGradient(colors: [settings.accent.opacity(0.75), settings.accent],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                    )
                VStack(alignment: .leading, spacing: 3) {
                    Text("检查更新")
                        .font(.system(size: 16 * settings.fontScale, weight: .semibold))
                    if let updateMessage {
                        Text(updateMessage)
                            .font(.system(size: 12.5 * settings.fontScale))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if checkingUpdate {
                    ProgressView()
                } else {
                    Button("检查") { Task { await checkForUpdate() } }
                        .buttonStyle(GlassButtonStyle(prominent: true))
                }
            }
            if let latestVersion, latestVersion != currentVersion {
                HStack(spacing: 10) {
                    Button("在 SideStore 更新") {
                        let source = "https://github.com/anz911431-lgtm/Libretv-glass-ios/releases/latest/download/altstore.json"
                        if let encoded = source.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
                           let url = URL(string: "sidestore://source?url=\(encoded)") {
                            openURL(url)
                        }
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                    Button("打开发布页") {
                        if let url = URL(string: "https://github.com/anz911431-lgtm/Libretv-glass-ios/releases/latest") {
                            openURL(url)
                        }
                    }
                    .buttonStyle(GlassButtonStyle())
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func checkForUpdate() async {
        checkingUpdate = true
        defer { checkingUpdate = false }
        guard let url = URL(string: "https://api.github.com/repos/anz911431-lgtm/Libretv-glass-ios/releases/latest") else { return }
        var request = URLRequest(url: url)
        request.setValue("LibreTVGlass", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 12
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else {
                updateMessage = "暂时查不到新版（仓库需公开且已发布 Release）"
                return
            }
            let latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
            latestVersion = latest
            updateMessage = Self.isNewer(latest, than: currentVersion)
                ? "发现新版 v\(latest)，当前 v\(currentVersion)"
                : "已是最新版 v\(currentVersion)"
            if !Self.isNewer(latest, than: currentVersion) { latestVersion = nil }
        } catch {
            updateMessage = "检查失败：\(error.localizedDescription)"
        }
    }

    private static func isNewer(_ a: String, than b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    private var statsCard: some View {
        HStack(spacing: 0) {
            statItem(value: "\(store.sources.count)", label: "影视源")
            statItem(value: "\(store.favorites.count)", label: "收藏")
            statItem(value: "\(store.history.count)", label: "看过")
        }
        .padding(.vertical, 18)
        .glassCard()
    }

    private func statItem(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 24 * settings.fontScale, weight: .bold, design: .rounded))
                .foregroundStyle(settings.accent)
            Text(label)
                .font(.system(size: 12.5 * settings.fontScale))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func menuRow(icon: String, title: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 19))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(LinearGradient(colors: [settings.accent.opacity(0.75), settings.accent],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                )
            Text(title)
                .font(.system(size: 16 * settings.fontScale, weight: .semibold))
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

// MARK: - 设置（总父选项：个性化设置 + 网络设置）

struct SettingsHubView: View {
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(spacing: 0) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        hubRow(icon: "paintpalette.fill", title: "个性化设置")
                    }
                    .buttonStyle(.plain)
                    Divider().padding(.leading, 70)
                    NavigationLink {
                        NetworkRulesView()
                    } label: {
                        hubRow(icon: "shield.lefthalf.filled", title: "网络设置")
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
                .glassCard()
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("设置")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func hubRow(icon: String, title: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 19))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(LinearGradient(colors: [settings.accent.opacity(0.75), settings.accent],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                )
            Text(title)
                .font(.system(size: 16 * settings.fontScale, weight: .semibold))
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}
