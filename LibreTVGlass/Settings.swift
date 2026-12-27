import SwiftUI

// MARK: - 主题色

enum ThemeColorOption: String, CaseIterable, Identifiable {
    case forest   // 森绿
    case lake     // 湖蓝
    case sakura   // 樱粉
    case sunset   // 晚霞橙
    case lavender // 薰衣草
    case ink      // 墨青

    var id: String { rawValue }

    var label: String {
        switch self {
        case .forest: return "森绿"
        case .lake: return "湖蓝"
        case .sakura: return "樱粉"
        case .sunset: return "晚霞"
        case .lavender: return "薰衣草"
        case .ink: return "墨青"
        }
    }

    var color: Color {
        switch self {
        case .forest: return Color(red: 0.16, green: 0.55, blue: 0.36)
        case .lake: return Color(red: 0.12, green: 0.45, blue: 0.72)
        case .sakura: return Color(red: 0.92, green: 0.45, blue: 0.60)
        case .sunset: return Color(red: 0.94, green: 0.52, blue: 0.25)
        case .lavender: return Color(red: 0.55, green: 0.45, blue: 0.85)
        case .ink: return Color(red: 0.10, green: 0.35, blue: 0.38)
        }
    }
}

// MARK: - 背景风格

enum BackgroundStyle: String, CaseIterable, Identifiable {
    case watercolor // 水彩渐变
    case meadow     // 草地
    case mist       // 云雾
    case night      // 夜林
    case plain      // 纯净

    var id: String { rawValue }

    var label: String {
        switch self {
        case .watercolor: return "水彩"
        case .meadow: return "草地"
        case .mist: return "云雾"
        case .night: return "夜林"
        case .plain: return "纯净"
        }
    }
}

/// 底部导航滑块样式（与网页版「底部液态玻璃滑块」一致）
enum TabSliderStyle: String, CaseIterable, Identifiable {
    case liquid // 液态玻璃胶囊，可拖动
    case soft   // 柔和色块
    case off    // 关闭，仅文字/图标变色
    var id: String { rawValue }
    var label: String {
        switch self {
        case .liquid: return "液态玻璃"
        case .soft: return "柔和色块"
        case .off: return "关闭"
        }
    }
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}


// MARK: - 布局 / 首页 / 搜索选项

enum PosterRatioOption: String, CaseIterable, Identifiable {
    case ratio2_3, ratio3_4, ratio1_1, ratio16_9
    var id: String { rawValue }
    var label: String {
        switch self {
        case .ratio2_3: return "2:3"
        case .ratio3_4: return "3:4"
        case .ratio1_1: return "1:1"
        case .ratio16_9: return "16:9"
        }
    }
    var value: CGFloat {
        switch self {
        case .ratio2_3: return 2.0 / 3.0
        case .ratio3_4: return 3.0 / 4.0
        case .ratio1_1: return 1.0
        case .ratio16_9: return 16.0 / 9.0
        }
    }
}

/// 收藏/历史排列方式
enum LibraryLayoutOption: String, CaseIterable, Identifiable {
    case list, grid
    var id: String { rawValue }
    var label: String { self == .list ? "列表" : "网格" }
    var icon: String { self == .list ? "list.bullet" : "square.grid.2x2" }
}

enum LibrarySortOption: String, CaseIterable, Identifiable {
    case recent, nameAZ
    var id: String { rawValue }
    var label: String { self == .recent ? "最近" : "名称" }
}

enum HomeSortOption: String, CaseIterable, Identifiable {
    case sourceOrder, nameAZ, yearDesc
    var id: String { rawValue }
    var label: String {
        switch self {
        case .sourceOrder: return "源顺序"
        case .nameAZ: return "片名"
        case .yearDesc: return "年份新→旧"
        }
    }
}

/// 一键预设
enum SettingsPreset: String, CaseIterable, Identifiable {
    case forestMorning, mistLake, sakuraSpring, sunsetField, nightForest, minimalInk, cinema
    var id: String { rawValue }
    var label: String {
        switch self {
        case .forestMorning: return "森绿清晨"
        case .mistLake: return "云雾湖畔"
        case .sakuraSpring: return "樱色春日"
        case .sunsetField: return "晚霞原野"
        case .nightForest: return "森夜影院"
        case .minimalInk: return "极简墨青"
        case .cinema: return "大屏影院"
        }
    }
    var icon: String {
        switch self {
        case .forestMorning: return "leaf.fill"
        case .mistLake: return "cloud.fog.fill"
        case .sakuraSpring: return "camera.macro"
        case .sunsetField: return "sunset.fill"
        case .nightForest: return "moon.stars.fill"
        case .minimalInk: return "circle.lefthalf.filled"
        case .cinema: return "film.fill"
        }
    }
}

// MARK: - 个性化设置（UserDefaults 持久化，修改实时生效）

@MainActor
final class SettingsStore: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var themeColor: ThemeColorOption { didSet { defaults.set(themeColor.rawValue, forKey: "themeColor") } }
    @Published var backgroundStyle: BackgroundStyle { didSet { defaults.set(backgroundStyle.rawValue, forKey: "backgroundStyle") } }
    @Published var appearance: AppearanceMode { didSet { defaults.set(appearance.rawValue, forKey: "appearance") } }
    /// 玻璃透明度 0.1 ... 1.0（越大越不透明）
    @Published var glassOpacity: Double { didSet { defaults.set(glassOpacity, forKey: "glassOpacity") } }
    /// 背景模糊/柔光强度 0 ... 40
    @Published var blurRadius: Double { didSet { defaults.set(blurRadius, forKey: "blurRadius") } }
    /// 卡片圆角 8 ... 36
    @Published var cornerRadius: Double { didSet { defaults.set(cornerRadius, forKey: "cornerRadius") } }
    /// 字体缩放 0.85 ... 1.3
    @Published var fontScale: Double { didSet { defaults.set(fontScale, forKey: "fontScale") } }
    /// 海报列数 2 ... 5
    @Published var posterColumns: Int { didSet { defaults.set(posterColumns, forKey: "posterColumns") } }
    /// 默认倍速
    @Published var defaultRate: Double { didSet { defaults.set(defaultRate, forKey: "defaultRate") } }
    @Published var autoPlayNext: Bool { didSet { defaults.set(autoPlayNext, forKey: "autoPlayNext") } }
    @Published var resumePlayback: Bool { didSet { defaults.set(resumePlayback, forKey: "resumePlayback") } }
    @Published var showSourceBadge: Bool { didSet { defaults.set(showSourceBadge, forKey: "showSourceBadge") } }
    @Published var glassInteractive: Bool { didSet { defaults.set(glassInteractive, forKey: "glassInteractive") } }

    // 外观进阶
    @Published var mountainOpacity: Double { didSet { defaults.set(mountainOpacity, forKey: "mountainOpacity") } }
    @Published var showMountains: Bool { didSet { defaults.set(showMountains, forKey: "showMountains") } }
    @Published var tabBarOpacity: Double { didSet { defaults.set(tabBarOpacity, forKey: "tabBarOpacity") } }
    @Published var tabBarLabels: Bool { didSet { defaults.set(tabBarLabels, forKey: "tabBarLabels") } }
    @Published var tabSliderStyle: TabSliderStyle { didSet { defaults.set(tabSliderStyle.rawValue, forKey: "tabSliderStyle") } }
    // 布局海报
    @Published var gridSpacing: Double { didSet { defaults.set(gridSpacing, forKey: "gridSpacing") } }
    @Published var pagePadding: Double { didSet { defaults.set(pagePadding, forKey: "pagePadding") } }
    @Published var posterRatio: PosterRatioOption { didSet { defaults.set(posterRatio.rawValue, forKey: "posterRatio") } }
    @Published var showRemarks: Bool { didSet { defaults.set(showRemarks, forKey: "showRemarks") } }
    @Published var showSubtitle: Bool { didSet { defaults.set(showSubtitle, forKey: "showSubtitle") } }
    @Published var cardPadding: Double { didSet { defaults.set(cardPadding, forKey: "cardPadding") } }
    // 首页与搜索
    @Published var homeSort: HomeSortOption { didSet { defaults.set(homeSort.rawValue, forKey: "homeSort") } }
    @Published var homeAggregateAll: Bool { didSet { defaults.set(homeAggregateAll, forKey: "homeAggregateAll") } }
    @Published var showCategories: Bool { didSet { defaults.set(showCategories, forKey: "showCategories") } }
    @Published var searchDedupe: Bool { didSet { defaults.set(searchDedupe, forKey: "searchDedupe") } }
    @Published var searchTimeout: Double { didSet { defaults.set(searchTimeout, forKey: "searchTimeout") } }
    @Published var requestTimeout: Double { didSet { defaults.set(requestTimeout, forKey: "requestTimeout") } }
    // 播放清晰度与比例
    @Published var quality: QualityOption { didSet { defaults.set(quality.rawValue, forKey: "quality") } }
    @Published var aspectMode: AspectMode { didSet { defaults.set(aspectMode.rawValue, forKey: "aspectMode") } }
    @Published var customAspectWidth: Double { didSet { defaults.set(customAspectWidth, forKey: "customAspectWidth") } }
    @Published var customAspectHeight: Double { didSet { defaults.set(customAspectHeight, forKey: "customAspectHeight") } }
    @Published var fillMode: FillMode { didSet { defaults.set(fillMode.rawValue, forKey: "fillMode") } }
    @Published var videoScale: Double { didSet { defaults.set(videoScale, forKey: "videoScale") } }
    @Published var videoOffsetX: Double { didSet { defaults.set(videoOffsetX, forKey: "videoOffsetX") } }
    @Published var videoOffsetY: Double { didSet { defaults.set(videoOffsetY, forKey: "videoOffsetY") } }
    @Published var videoBrightness: Double { didSet { defaults.set(videoBrightness, forKey: "videoBrightness") } }
    @Published var videoContrast: Double { didSet { defaults.set(videoContrast, forKey: "videoContrast") } }
    @Published var videoSaturation: Double { didSet { defaults.set(videoSaturation, forKey: "videoSaturation") } }
    // 播放器行为
    @Published var episodeColumns: Int { didSet { defaults.set(episodeColumns, forKey: "episodeColumns") } }
    @Published var longPressRate: Double { didSet { defaults.set(longPressRate, forKey: "longPressRate") } }
    @Published var skipSeconds: Double { didSet { defaults.set(skipSeconds, forKey: "skipSeconds") } }
    @Published var showQualityBadge: Bool { didSet { defaults.set(showQualityBadge, forKey: "showQualityBadge") } }
    @Published var probePlaylist: Bool { didSet { defaults.set(probePlaylist, forKey: "probePlaylist") } }
    /// 播放失败自动探测并切换到能播的其他线路（保留进度），默认开
    @Published var autoSwitchLineOnFailure: Bool { didSet { defaults.set(autoSwitchLineOnFailure, forKey: "autoSwitchLineOnFailure") } }
    // 收藏/历史排列
    @Published var favoritesLayout: LibraryLayoutOption { didSet { defaults.set(favoritesLayout.rawValue, forKey: "favoritesLayout") } }
    @Published var favoritesSort: LibrarySortOption { didSet { defaults.set(favoritesSort.rawValue, forKey: "favoritesSort") } }
    @Published var historyLayout: LibraryLayoutOption { didSet { defaults.set(historyLayout.rawValue, forKey: "historyLayout") } }
    @Published var historySort: LibrarySortOption { didSet { defaults.set(historySort.rawValue, forKey: "historySort") } }

    init() {
        let d = UserDefaults.standard
        themeColor = ThemeColorOption(rawValue: d.string(forKey: "themeColor") ?? "") ?? .forest
        backgroundStyle = BackgroundStyle(rawValue: d.string(forKey: "backgroundStyle") ?? "") ?? .watercolor
        appearance = AppearanceMode(rawValue: d.string(forKey: "appearance") ?? "") ?? .system
        glassOpacity = d.object(forKey: "glassOpacity") as? Double ?? 0.55
        blurRadius = d.object(forKey: "blurRadius") as? Double ?? 18
        cornerRadius = d.object(forKey: "cornerRadius") as? Double ?? 22
        fontScale = d.object(forKey: "fontScale") as? Double ?? 1.0
        posterColumns = d.object(forKey: "posterColumns") as? Int ?? 3
        defaultRate = d.object(forKey: "defaultRate") as? Double ?? 1.0
        autoPlayNext = d.object(forKey: "autoPlayNext") as? Bool ?? true
        resumePlayback = d.object(forKey: "resumePlayback") as? Bool ?? true
        showSourceBadge = d.object(forKey: "showSourceBadge") as? Bool ?? true
        glassInteractive = d.object(forKey: "glassInteractive") as? Bool ?? true

        mountainOpacity = d.object(forKey: "mountainOpacity") as? Double ?? 0.5
        showMountains = d.object(forKey: "showMountains") as? Bool ?? true
        tabBarOpacity = d.object(forKey: "tabBarOpacity") as? Double ?? 1.0
        tabBarLabels = d.object(forKey: "tabBarLabels") as? Bool ?? true
        tabSliderStyle = TabSliderStyle(rawValue: d.string(forKey: "tabSliderStyle") ?? "") ?? .liquid
        gridSpacing = d.object(forKey: "gridSpacing") as? Double ?? 12
        pagePadding = d.object(forKey: "pagePadding") as? Double ?? 16
        posterRatio = PosterRatioOption(rawValue: d.string(forKey: "posterRatio") ?? "") ?? .ratio2_3
        showRemarks = d.object(forKey: "showRemarks") as? Bool ?? true
        showSubtitle = d.object(forKey: "showSubtitle") as? Bool ?? true
        cardPadding = d.object(forKey: "cardPadding") as? Double ?? 9
        homeSort = HomeSortOption(rawValue: d.string(forKey: "homeSort") ?? "") ?? .sourceOrder
        homeAggregateAll = d.object(forKey: "homeAggregateAll") as? Bool ?? true
        showCategories = d.object(forKey: "showCategories") as? Bool ?? true
        searchDedupe = d.object(forKey: "searchDedupe") as? Bool ?? true
        searchTimeout = d.object(forKey: "searchTimeout") as? Double ?? 15
        requestTimeout = d.object(forKey: "requestTimeout") as? Double ?? 15
        quality = QualityOption(rawValue: d.string(forKey: "quality") ?? "") ?? .auto
        aspectMode = AspectMode(rawValue: d.string(forKey: "aspectMode") ?? "") ?? .original
        customAspectWidth = d.object(forKey: "customAspectWidth") as? Double ?? 16
        customAspectHeight = d.object(forKey: "customAspectHeight") as? Double ?? 9
        fillMode = FillMode(rawValue: d.string(forKey: "fillMode") ?? "") ?? .fit
        videoScale = d.object(forKey: "videoScale") as? Double ?? 1.0
        videoOffsetX = d.object(forKey: "videoOffsetX") as? Double ?? 0
        videoOffsetY = d.object(forKey: "videoOffsetY") as? Double ?? 0
        videoBrightness = d.object(forKey: "videoBrightness") as? Double ?? 0
        videoContrast = d.object(forKey: "videoContrast") as? Double ?? 1.0
        videoSaturation = d.object(forKey: "videoSaturation") as? Double ?? 1.0
        episodeColumns = d.object(forKey: "episodeColumns") as? Int ?? 4
        longPressRate = d.object(forKey: "longPressRate") as? Double ?? 2.0
        skipSeconds = d.object(forKey: "skipSeconds") as? Double ?? 10
        showQualityBadge = d.object(forKey: "showQualityBadge") as? Bool ?? true
        probePlaylist = d.object(forKey: "probePlaylist") as? Bool ?? true
        autoSwitchLineOnFailure = d.object(forKey: "autoSwitchLineOnFailure") as? Bool ?? true
        favoritesLayout = LibraryLayoutOption(rawValue: d.string(forKey: "favoritesLayout") ?? "") ?? .list
        favoritesSort = LibrarySortOption(rawValue: d.string(forKey: "favoritesSort") ?? "") ?? .recent
        historyLayout = LibraryLayoutOption(rawValue: d.string(forKey: "historyLayout") ?? "") ?? .list
        historySort = LibrarySortOption(rawValue: d.string(forKey: "historySort") ?? "") ?? .recent
    }

    func resetAll() {
        themeColor = .forest
        backgroundStyle = .watercolor
        appearance = .system
        glassOpacity = 0.55
        blurRadius = 18
        cornerRadius = 22
        fontScale = 1.0
        posterColumns = 3
        defaultRate = 1.0
        autoPlayNext = true
        resumePlayback = true
        showSourceBadge = true
        glassInteractive = true

        mountainOpacity = 0.5; showMountains = true; tabBarOpacity = 1.0; tabBarLabels = true; tabSliderStyle = .liquid
        gridSpacing = 12; pagePadding = 16; posterRatio = .ratio2_3
        showRemarks = true; showSubtitle = true; cardPadding = 9
        homeSort = .sourceOrder; homeAggregateAll = true; showCategories = true
        searchDedupe = true; searchTimeout = 15; requestTimeout = 15
        quality = .auto; aspectMode = .original
        customAspectWidth = 16; customAspectHeight = 9; fillMode = .fit
        videoScale = 1.0; videoOffsetX = 0; videoOffsetY = 0
        videoBrightness = 0; videoContrast = 1.0; videoSaturation = 1.0
        episodeColumns = 4; longPressRate = 2.0; skipSeconds = 10
        showQualityBadge = true; probePlaylist = true; autoSwitchLineOnFailure = true
        favoritesLayout = .list; favoritesSort = .recent; historyLayout = .list; historySort = .recent
    }


    // MARK: 预设 / 备份

    func applyPreset(_ preset: SettingsPreset) {
        switch preset {
        case .forestMorning:
            themeColor = .forest; backgroundStyle = .watercolor; appearance = .light
            glassOpacity = 0.55; blurRadius = 18; cornerRadius = 22; showMountains = true; mountainOpacity = 0.5
        case .mistLake:
            themeColor = .lake; backgroundStyle = .mist; appearance = .system
            glassOpacity = 0.45; blurRadius = 26; cornerRadius = 26; showMountains = true; mountainOpacity = 0.35
        case .sakuraSpring:
            themeColor = .sakura; backgroundStyle = .watercolor; appearance = .light
            glassOpacity = 0.5; blurRadius = 22; cornerRadius = 28; showMountains = true; mountainOpacity = 0.4
        case .sunsetField:
            themeColor = .sunset; backgroundStyle = .meadow; appearance = .light
            glassOpacity = 0.6; blurRadius = 16; cornerRadius = 20; showMountains = true; mountainOpacity = 0.55
        case .nightForest:
            themeColor = .forest; backgroundStyle = .night; appearance = .dark
            glassOpacity = 0.4; blurRadius = 20; cornerRadius = 22; showMountains = true; mountainOpacity = 0.6
        case .minimalInk:
            themeColor = .ink; backgroundStyle = .plain; appearance = .system
            glassOpacity = 0.7; blurRadius = 8; cornerRadius = 14; showMountains = false
        case .cinema:
            themeColor = .forest; backgroundStyle = .night; appearance = .dark
            posterColumns = 2; quality = .highest; aspectMode = .ratio16_9; fillMode = .fit
            glassOpacity = 0.35; cornerRadius = 18; showMountains = true; mountainOpacity = 0.45
        }
    }

    /// 全部设置键（导出/导入共用同一白名单，键集一致；
    /// 新增设置项时同步加到这里，reloadFromDefaults 也要补）
    static let allKeys: [String] = [
        "themeColor", "backgroundStyle", "appearance", "glassOpacity",
        "blurRadius", "cornerRadius", "fontScale", "posterColumns",
        "defaultRate", "autoPlayNext", "resumePlayback", "showSourceBadge",
        "glassInteractive", "mountainOpacity", "showMountains", "tabBarOpacity",
        "tabBarLabels", "tabSliderStyle", "gridSpacing", "pagePadding",
        "posterRatio", "showRemarks", "showSubtitle", "cardPadding",
        "homeSort", "homeAggregateAll", "showCategories", "searchDedupe",
        "searchTimeout", "requestTimeout", "quality", "aspectMode",
        "customAspectWidth", "customAspectHeight", "fillMode", "videoScale",
        "videoOffsetX", "videoOffsetY", "videoBrightness", "videoContrast",
        "videoSaturation", "episodeColumns", "longPressRate", "skipSeconds",
        "showQualityBadge", "probePlaylist", "autoSwitchLineOnFailure", "favoritesLayout",
        "favoritesSort", "historyLayout", "historySort"
    ]

    /// 导出全部设置为 JSON 文本（备份）
    func exportJSON() -> String {
        var dict: [String: Any] = [:]
        for key in Self.allKeys {
            if let value = defaults.object(forKey: key) { dict[key] = value }
        }
        if let data = try? JSONSerialization.data(withJSONObject: dict,
                                                  options: [.prettyPrinted, .sortedKeys]),
           let text = String(data: data, encoding: .utf8) {
            return text
        }
        return "{}"
    }

    /// 从 JSON 文本导入设置，返回是否成功
    @discardableResult
    func importJSON(_ text: String) -> Bool {
        guard let data = text.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              !dict.isEmpty else { return false }
        // 只导入白名单内的设置键，且值只能是字符串/数字/布尔，
        // 剪贴板里的任意键（如源、历史、代理配置）一律不写入
        let whitelist = Set(Self.allKeys)
        var imported = 0
        for (key, value) in dict where whitelist.contains(key) {
            guard value is String || value is NSNumber else { continue }
            defaults.set(value, forKey: key)
            imported += 1
        }
        guard imported > 0 else { return false }
        reloadFromDefaults()
        return true
    }

    private func reloadFromDefaults() {
        let d = defaults
        themeColor = ThemeColorOption(rawValue: d.string(forKey: "themeColor") ?? "") ?? themeColor
        backgroundStyle = BackgroundStyle(rawValue: d.string(forKey: "backgroundStyle") ?? "") ?? backgroundStyle
        appearance = AppearanceMode(rawValue: d.string(forKey: "appearance") ?? "") ?? appearance
        glassOpacity = d.object(forKey: "glassOpacity") as? Double ?? glassOpacity
        blurRadius = d.object(forKey: "blurRadius") as? Double ?? blurRadius
        cornerRadius = d.object(forKey: "cornerRadius") as? Double ?? cornerRadius
        fontScale = d.object(forKey: "fontScale") as? Double ?? fontScale
        posterColumns = d.object(forKey: "posterColumns") as? Int ?? posterColumns
        defaultRate = d.object(forKey: "defaultRate") as? Double ?? defaultRate
        autoPlayNext = d.object(forKey: "autoPlayNext") as? Bool ?? autoPlayNext
        resumePlayback = d.object(forKey: "resumePlayback") as? Bool ?? resumePlayback
        showSourceBadge = d.object(forKey: "showSourceBadge") as? Bool ?? showSourceBadge
        glassInteractive = d.object(forKey: "glassInteractive") as? Bool ?? glassInteractive
        mountainOpacity = d.object(forKey: "mountainOpacity") as? Double ?? mountainOpacity
        showMountains = d.object(forKey: "showMountains") as? Bool ?? showMountains
        tabBarOpacity = d.object(forKey: "tabBarOpacity") as? Double ?? tabBarOpacity
        tabBarLabels = d.object(forKey: "tabBarLabels") as? Bool ?? tabBarLabels
        tabSliderStyle = TabSliderStyle(rawValue: d.string(forKey: "tabSliderStyle") ?? "") ?? tabSliderStyle
        gridSpacing = d.object(forKey: "gridSpacing") as? Double ?? gridSpacing
        pagePadding = d.object(forKey: "pagePadding") as? Double ?? pagePadding
        posterRatio = PosterRatioOption(rawValue: d.string(forKey: "posterRatio") ?? "") ?? posterRatio
        showRemarks = d.object(forKey: "showRemarks") as? Bool ?? showRemarks
        showSubtitle = d.object(forKey: "showSubtitle") as? Bool ?? showSubtitle
        cardPadding = d.object(forKey: "cardPadding") as? Double ?? cardPadding
        homeSort = HomeSortOption(rawValue: d.string(forKey: "homeSort") ?? "") ?? homeSort
        homeAggregateAll = d.object(forKey: "homeAggregateAll") as? Bool ?? homeAggregateAll
        showCategories = d.object(forKey: "showCategories") as? Bool ?? showCategories
        searchDedupe = d.object(forKey: "searchDedupe") as? Bool ?? searchDedupe
        searchTimeout = d.object(forKey: "searchTimeout") as? Double ?? searchTimeout
        requestTimeout = d.object(forKey: "requestTimeout") as? Double ?? requestTimeout
        quality = QualityOption(rawValue: d.string(forKey: "quality") ?? "") ?? quality
        aspectMode = AspectMode(rawValue: d.string(forKey: "aspectMode") ?? "") ?? aspectMode
        customAspectWidth = d.object(forKey: "customAspectWidth") as? Double ?? customAspectWidth
        customAspectHeight = d.object(forKey: "customAspectHeight") as? Double ?? customAspectHeight
        fillMode = FillMode(rawValue: d.string(forKey: "fillMode") ?? "") ?? fillMode
        videoScale = d.object(forKey: "videoScale") as? Double ?? videoScale
        videoOffsetX = d.object(forKey: "videoOffsetX") as? Double ?? videoOffsetX
        videoOffsetY = d.object(forKey: "videoOffsetY") as? Double ?? videoOffsetY
        videoBrightness = d.object(forKey: "videoBrightness") as? Double ?? videoBrightness
        videoContrast = d.object(forKey: "videoContrast") as? Double ?? videoContrast
        videoSaturation = d.object(forKey: "videoSaturation") as? Double ?? videoSaturation
        episodeColumns = d.object(forKey: "episodeColumns") as? Int ?? episodeColumns
        longPressRate = d.object(forKey: "longPressRate") as? Double ?? longPressRate
        skipSeconds = d.object(forKey: "skipSeconds") as? Double ?? skipSeconds
        showQualityBadge = d.object(forKey: "showQualityBadge") as? Bool ?? showQualityBadge
        probePlaylist = d.object(forKey: "probePlaylist") as? Bool ?? probePlaylist
        autoSwitchLineOnFailure = d.object(forKey: "autoSwitchLineOnFailure") as? Bool ?? autoSwitchLineOnFailure
        favoritesLayout = LibraryLayoutOption(rawValue: d.string(forKey: "favoritesLayout") ?? "") ?? favoritesLayout
        favoritesSort = LibrarySortOption(rawValue: d.string(forKey: "favoritesSort") ?? "") ?? favoritesSort
        historyLayout = LibraryLayoutOption(rawValue: d.string(forKey: "historyLayout") ?? "") ?? historyLayout
        historySort = LibrarySortOption(rawValue: d.string(forKey: "historySort") ?? "") ?? historySort
    }

    var accent: Color { themeColor.color }
    var radius: CGFloat { CGFloat(cornerRadius) }
}
