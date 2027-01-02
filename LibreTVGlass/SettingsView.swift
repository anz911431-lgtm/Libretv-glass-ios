import SwiftUI
import UIKit

/// 设置参数总类（「我的 → 设置」下的子选项，各自进入新页面调节）
enum SettingsSection: String, CaseIterable, Identifiable {
    case preview, preset, appearance, layout, homeSearch
    case quality, aspect, playback, backup
    var id: String { rawValue }
    var title: String {
        switch self {
        case .preview: return "液态玻璃预览"
        case .preset: return "一键预设"
        case .appearance: return "外观"
        case .layout: return "布局与海报"
        case .homeSearch: return "首页与搜索"
        case .quality: return "播放清晰度"
        case .aspect: return "画面比例与本机屏幕"
        case .playback: return "播放器行为"
        case .backup: return "备份与重置"
        }
    }
    var icon: String {
        switch self {
        case .preview: return "leaf.fill"
        case .preset: return "wand.and.stars"
        case .appearance: return "paintpalette.fill"
        case .layout: return "rectangle.grid.2x2.fill"
        case .homeSearch: return "house.fill"
        case .quality: return "slider.horizontal.3"
        case .aspect: return "aspectratio"
        case .playback: return "play.rectangle.fill"
        case .backup: return "externaldrive.fill"
        }
    }
    var keywords: String {
        switch self {
        case .preview: return "预览 玻璃 透明"
        case .preset: return "预设 一键 森绿 云雾 樱 晚霞 森夜 极简 影院"
        case .appearance: return "外观 主题色 背景 远山 液态玻璃 深色 浅色 模糊 圆角"
        case .layout: return "布局 海报 列数 间距 边距 比例 角标 备注 副标题 字体"
        case .homeSearch: return "首页 搜索 分类 排序 聚合 去重 超时"
        case .quality: return "清晰度 画质 2160 1080 720 省流 码率"
        case .aspect: return "比例 画面 屏幕 分辨率 自定义 填充 缩放 偏移 滤镜 亮度 对比 饱和"
        case .playback: return "播放 倍速 连播 续播 长按 快进 选集 探测 换线 诊断 失败"
        case .backup: return "备份 导出 导入 重置 恢复默认"
        }
    }
}

/// 单个参数总类的调节页（极度自定义，全部实时生效并持久化）
struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var section: SettingsSection
    @State private var showResetConfirm = false
    @State private var backupText = ""
    @State private var backupMessage: String? = nil

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                sectionContent
                    .padding(CGFloat(settings.pagePadding))
                    .padding(.bottom, 24)
            }
        }
        .navigationTitle(section.title)
        .glassNavigationBar()
        .confirmationDialog("确定恢复全部默认设置吗？", isPresented: $showResetConfirm,
                            titleVisibility: .visible) {
            Button("恢复默认", role: .destructive) {
                withAnimation { settings.resetAll() }
            }
            Button("取消", role: .cancel) {}
        }
    }

    @ViewBuilder
    private var sectionContent: some View {
        switch section {
        case .preview: previewCard
        case .preset: presetSection
        case .appearance: appearanceSection
        case .layout: layoutSection
        case .homeSearch: homeSearchSection
        case .quality: qualitySection
        case .aspect: aspectSection
        case .playback: playbackSection
        case .backup: backupSection
        }
    }

    // 实时预览
    private var previewCard: some View {
        sectionCard(title: "液态玻璃预览") {
            HStack(spacing: 10) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(tuning.c("accentColor", fallback: settings.accent))
                Text("拖动下面的滑块，这里实时变化")
                    .font(.system(size: 12.5 * settings.fontScale))
                    .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
                Spacer()
                GlassToggle(isOn: $settings.glassInteractive)
            }
            GlassSlider(value: $settings.glassOpacity, range: 0.1...1.0)
            HStack {
                Text("玻璃透明度")
                Spacer()
                Text("\(Int(settings.glassOpacity * 100))%")
                    .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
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
                                .foregroundStyle(tuning.c("accentColor", fallback: settings.accent))
                            Text(preset.label)
                                .font(.system(size: 12.5 * settings.fontScale, weight: .medium))
                                .foregroundStyle(tuning.c("primaryTextColor", fallback: .primary))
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
                                .overlay(Circle().stroke(tuning.c("themeSwatchStrokeColor", fallback: Color.white.opacity(0.8)), lineWidth: 1))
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
        }
    }

    private var layoutSection: some View {
        sectionCard(title: "布局与海报") {
            sliderRow(title: "字体大小", valueText: "\(Int(settings.fontScale * 100))%",
                      value: $settings.fontScale, range: 0.85...1.3, step: 0.01)
            HStack {
                Text("首页展示").font(.system(size: 14.5 * settings.fontScale))
                Spacer()
                GlassSegmented(
                    options: HomeLayoutOption.allCases.map { (value: $0, label: $0.label) },
                    selection: $settings.homeLayout
                )
            }
            Text("横向列表：左侧海报，右侧年份、主演·地区、简介与选集备注")
                .font(.system(size: 12 * settings.fontScale))
                .foregroundStyle(.secondary)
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
                .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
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
            .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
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
                    backupMessage = "已复制到剪贴板（仅本机，60 秒后自动清除），请尽快粘贴保存。"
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
                    .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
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

    /// 参数总类内容容器：大玻璃框承载，进入页面直接调节（无折叠）
    private func sectionCard<Content: View>(title: String,
                                            @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: tuning.v("settingsSectionSpacing")) {
            content()
        }
        .padding(tuning.v("settingsCardPadding"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func rowLabel(_ text: String) -> some View {
        Text(text).font(.system(size: tuning.v("settingsRowTitleSize") * settings.fontScale))
            .foregroundStyle(tuning.c("settingsRowTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
    }

    private func sliderRow(title: String, valueText: String,
                           value: Binding<Double>,
                           range: ClosedRange<Double>, step: Double) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: tuning.v("settingsRowTitleSize") * settings.fontScale))
                    .foregroundStyle(tuning.c("settingsRowTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                Spacer()
                Text(valueText)
                    .font(.system(size: 13.5 * settings.fontScale))
                    .foregroundStyle(tuning.c("settingsRowSubColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
            }
            GlassSlider(value: value, range: range, step: step)
        }
    }

    private func toggleRow(title: String, subtitle: String,
                           isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: tuning.v("settingsRowTitleSize") * settings.fontScale))
                    .foregroundStyle(tuning.c("settingsRowTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                Text(subtitle)
                    .font(.system(size: tuning.v("settingsRowSubSize") * settings.fontScale))
                    .foregroundStyle(tuning.c("settingsRowSubColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
            }
            Spacer()
            GlassToggle(isOn: isOn)
        }
    }
}

// MARK: - 设置（父选项：参数总类子选项 + 网络，各自进入新页面）

struct SettingsHubView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    @State private var searchText = ""

    private var visibleSections: [SettingsSection] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        if query.isEmpty { return SettingsSection.allCases }
        return SettingsSection.allCases.filter {
            $0.title.contains(query) || $0.keywords.contains(query)
        }
    }
    private var showNetwork: Bool {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return query.isEmpty || "网络 代理 分流 小火箭 VPN".contains(query)
    }

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: tuning.v("settingsHubSpacing")) {
                    searchBar
                    VStack(spacing: 0) {
                        ForEach(Array(visibleSections.enumerated()), id: \.element.id) { index, section in
                            NavigationLink {
                                SettingsView(section: section)
                            } label: {
                                MenuRow(icon: section.icon, title: section.title)
                            }
                            .buttonStyle(.plain)
                            if index < visibleSections.count - 1 || showNetwork {
                                Divider().background(tuning.c("dividerColor", fallback: Color.clear)).padding(.leading, 70)
                            }
                        }
                        if showNetwork {
                            NavigationLink {
                                NetworkRulesView()
                            } label: {
                                MenuRow(icon: "shield.lefthalf.filled", title: "网络")
                            }
                            .buttonStyle(.plain)
                        }
                        if visibleSections.isEmpty && !showNetwork {
                            Text("没有匹配的设置")
                                .font(.system(size: 14 * settings.fontScale))
                                .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 24)
                        }
                    }
                    .padding(.vertical, 4)
                    .glassCard()
                }
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("设置")
        .glassNavigationBar()
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
            TextField("搜索设置，如：清晰度、比例、网络", text: $searchText)
                .autocorrectionDisabled()
            if !searchText.isEmpty {
                Button { searchText = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .glassCard(interactive: true)
    }
}
