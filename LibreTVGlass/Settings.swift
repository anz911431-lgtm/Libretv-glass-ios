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

enum HomeLayoutOption: String, CaseIterable, Identifiable {
    case grid, list
    var id: String { rawValue }
    var label: String { self == .grid ? "海报网格" : "横向列表" }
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
//
// 新增设置项只需两处：声明属性、在 load() 里读取。
// 备份导出/导入/恢复默认所用的键名由 load() 自动登记。

@MainActor
final class SettingsStore: ObservableObject {
    private let defaults = UserDefaults.standard
    private var keys: Set<String> = []
    private var isLoading = false

    @Published var themeColor = ThemeColorOption.forest { didSet { persist(themeColor.rawValue, "themeColor") } }
    @Published var backgroundStyle = BackgroundStyle.watercolor { didSet { persist(backgroundStyle.rawValue, "backgroundStyle") } }
    @Published var appearance = AppearanceMode.system { didSet { persist(appearance.rawValue, "appearance") } }
    /// 玻璃透明度 0.1 ... 1.0（越大越不透明）
    @Published var glassOpacity = 0.55 { didSet { persist(glassOpacity, "glassOpacity") } }
    /// 背景模糊/柔光强度 0 ... 40
    @Published var blurRadius: Double = 18 { didSet { persist(blurRadius, "blurRadius") } }
    /// 卡片圆角 8 ... 36
    @Published var cornerRadius: Double = 22 { didSet { persist(cornerRadius, "cornerRadius") } }
    /// 字体缩放 0.85 ... 1.3
    @Published var fontScale = 1.0 { didSet { persist(fontScale, "fontScale") } }
    /// 海报列数 2 ... 5
    @Published var posterColumns = 3 { didSet { persist(posterColumns, "posterColumns") } }
    /// 默认倍速
    @Published var defaultRate = 1.0 { didSet { persist(defaultRate, "defaultRate") } }
    @Published var autoPlayNext = true { didSet { persist(autoPlayNext, "autoPlayNext") } }
    @Published var resumePlayback = true { didSet { persist(resumePlayback, "resumePlayback") } }
    @Published var showSourceBadge = true { didSet { persist(showSourceBadge, "showSourceBadge") } }
    @Published var glassInteractive = true { didSet { persist(glassInteractive, "glassInteractive") } }
    // 外观进阶
    @Published var mountainOpacity = 0.5 { didSet { persist(mountainOpacity, "mountainOpacity") } }
    @Published var showMountains = true { didSet { persist(showMountains, "showMountains") } }
    // 布局海报
    @Published var gridSpacing: Double = 12 { didSet { persist(gridSpacing, "gridSpacing") } }
    @Published var pagePadding: Double = 16 { didSet { persist(pagePadding, "pagePadding") } }
    @Published var posterRatio = PosterRatioOption.ratio2_3 { didSet { persist(posterRatio.rawValue, "posterRatio") } }
    @Published var showRemarks = true { didSet { persist(showRemarks, "showRemarks") } }
    @Published var showSubtitle = true { didSet { persist(showSubtitle, "showSubtitle") } }
    // 首页与搜索
    @Published var homeLayout = HomeLayoutOption.grid { didSet { persist(homeLayout.rawValue, "homeLayout") } }
    @Published var homeSort = HomeSortOption.sourceOrder { didSet { persist(homeSort.rawValue, "homeSort") } }
    @Published var homeAggregateAll = true { didSet { persist(homeAggregateAll, "homeAggregateAll") } }
    @Published var showCategories = true { didSet { persist(showCategories, "showCategories") } }
    @Published var searchDedupe = true { didSet { persist(searchDedupe, "searchDedupe") } }
    @Published var searchTimeout: Double = 15 { didSet { persist(searchTimeout, "searchTimeout") } }
    @Published var requestTimeout: Double = 15 { didSet { persist(requestTimeout, "requestTimeout") } }
    // 播放清晰度与比例
    @Published var quality = QualityOption.auto { didSet { persist(quality.rawValue, "quality") } }
    @Published var aspectMode = AspectMode.original { didSet { persist(aspectMode.rawValue, "aspectMode") } }
    @Published var customAspectWidth: Double = 16 { didSet { persist(customAspectWidth, "customAspectWidth") } }
    @Published var customAspectHeight: Double = 9 { didSet { persist(customAspectHeight, "customAspectHeight") } }
    @Published var fillMode = FillMode.fit { didSet { persist(fillMode.rawValue, "fillMode") } }
    @Published var videoScale = 1.0 { didSet { persist(videoScale, "videoScale") } }
    @Published var videoOffsetX: Double = 0 { didSet { persist(videoOffsetX, "videoOffsetX") } }
    @Published var videoOffsetY: Double = 0 { didSet { persist(videoOffsetY, "videoOffsetY") } }
    @Published var videoBrightness: Double = 0 { didSet { persist(videoBrightness, "videoBrightness") } }
    @Published var videoContrast = 1.0 { didSet { persist(videoContrast, "videoContrast") } }
    @Published var videoSaturation = 1.0 { didSet { persist(videoSaturation, "videoSaturation") } }
    // 播放器行为
    @Published var episodeColumns = 4 { didSet { persist(episodeColumns, "episodeColumns") } }
    @Published var longPressRate = 2.0 { didSet { persist(longPressRate, "longPressRate") } }
    @Published var skipSeconds: Double = 10 { didSet { persist(skipSeconds, "skipSeconds") } }
    @Published var showQualityBadge = true { didSet { persist(showQualityBadge, "showQualityBadge") } }
    @Published var probePlaylist = true { didSet { persist(probePlaylist, "probePlaylist") } }
    /// 播放失败自动探测并切换到能播的其他线路（保留进度），默认开
    @Published var autoSwitchLineOnFailure = true { didSet { persist(autoSwitchLineOnFailure, "autoSwitchLineOnFailure") } }
    // 收藏/历史排列
    @Published var favoritesLayout = LibraryLayoutOption.list { didSet { persist(favoritesLayout.rawValue, "favoritesLayout") } }
    @Published var favoritesSort = LibrarySortOption.recent { didSet { persist(favoritesSort.rawValue, "favoritesSort") } }
    @Published var historyLayout = LibraryLayoutOption.list { didSet { persist(historyLayout.rawValue, "historyLayout") } }
    @Published var historySort = LibrarySortOption.recent { didSet { persist(historySort.rawValue, "historySort") } }

    init() { load() }

    /// 从 UserDefaults 读取全部设置，没存过的项用默认值（读取期间不回写）
    private func load() {
        isLoading = true
        defer { isLoading = false }
        themeColor = choice("themeColor", .forest)
        backgroundStyle = choice("backgroundStyle", .watercolor)
        appearance = choice("appearance", .system)
        glassOpacity = value("glassOpacity", 0.55)
        blurRadius = value("blurRadius", 18)
        cornerRadius = value("cornerRadius", 22)
        fontScale = value("fontScale", 1.0)
        posterColumns = value("posterColumns", 3)
        defaultRate = value("defaultRate", 1.0)
        autoPlayNext = value("autoPlayNext", true)
        resumePlayback = value("resumePlayback", true)
        showSourceBadge = value("showSourceBadge", true)
        glassInteractive = value("glassInteractive", true)
        mountainOpacity = value("mountainOpacity", 0.5)
        showMountains = value("showMountains", true)
        gridSpacing = value("gridSpacing", 12)
        pagePadding = value("pagePadding", 16)
        posterRatio = choice("posterRatio", .ratio2_3)
        showRemarks = value("showRemarks", true)
        showSubtitle = value("showSubtitle", true)
        homeLayout = choice("homeLayout", .grid)
        homeSort = choice("homeSort", .sourceOrder)
        homeAggregateAll = value("homeAggregateAll", true)
        showCategories = value("showCategories", true)
        searchDedupe = value("searchDedupe", true)
        searchTimeout = value("searchTimeout", 15)
        requestTimeout = value("requestTimeout", 15)
        quality = choice("quality", .auto)
        aspectMode = choice("aspectMode", .original)
        customAspectWidth = value("customAspectWidth", 16)
        customAspectHeight = value("customAspectHeight", 9)
        fillMode = choice("fillMode", .fit)
        videoScale = value("videoScale", 1.0)
        videoOffsetX = value("videoOffsetX", 0)
        videoOffsetY = value("videoOffsetY", 0)
        videoBrightness = value("videoBrightness", 0)
        videoContrast = value("videoContrast", 1.0)
        videoSaturation = value("videoSaturation", 1.0)
        episodeColumns = value("episodeColumns", 4)
        longPressRate = value("longPressRate", 2.0)
        skipSeconds = value("skipSeconds", 10)
        showQualityBadge = value("showQualityBadge", true)
        probePlaylist = value("probePlaylist", true)
        autoSwitchLineOnFailure = value("autoSwitchLineOnFailure", true)
        favoritesLayout = choice("favoritesLayout", .list)
        favoritesSort = choice("favoritesSort", .recent)
        historyLayout = choice("historyLayout", .list)
        historySort = choice("historySort", .recent)
    }

    private func value<T>(_ key: String, _ fallback: T) -> T {
        keys.insert(key)
        return defaults.object(forKey: key) as? T ?? fallback
    }

    private func choice<T: RawRepresentable>(_ key: String, _ fallback: T) -> T where T.RawValue == String {
        keys.insert(key)
        return defaults.string(forKey: key).flatMap { T(rawValue: $0) } ?? fallback
    }

    private func persist(_ value: Any, _ key: String) {
        if !isLoading { defaults.set(value, forKey: key) }
    }

    func resetAll() {
        for key in keys { defaults.removeObject(forKey: key) }
        load()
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

    /// 导出全部设置为 JSON 文本（备份）
    func exportJSON() -> String {
        var dict: [String: Any] = [:]
        for key in keys {
            if let value = defaults.object(forKey: key) { dict[key] = value }
        }
        if let data = try? JSONSerialization.data(withJSONObject: dict,
                                                  options: [.prettyPrinted, .sortedKeys]),
           let text = String(data: data, encoding: .utf8) {
            return text
        }
        return "{}"
    }

    /// 从 JSON 文本导入设置，返回是否成功。
    /// 只接受本类登记过的键，避免剪贴板内容改写代理、影视源等其他数据
    @discardableResult
    func importJSON(_ text: String) -> Bool {
        guard let data = text.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return false }
        let accepted = dict.filter { keys.contains($0.key) && ($0.value is String || $0.value is NSNumber) }
        guard !accepted.isEmpty else { return false }
        for (key, value) in accepted {
            defaults.set(value, forKey: key)
        }
        load()
        return true
    }

    var accent: Color { themeColor.color }
    var radius: CGFloat { CGFloat(cornerRadius) }

    /// 海报网格列定义（首页、搜索、收藏、历史共用）
    var posterGrid: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: CGFloat(gridSpacing), alignment: .top),
              count: max(2, min(posterColumns, 5)))
    }
}
