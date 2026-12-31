import SwiftUI
import UIKit
import AVFoundation

@main
struct LibreTVGlassApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var settings = SettingsStore()
    @StateObject private var tuning = TuningStore()

    init() {
        // 启动首帧优先：钥匙串迁移与音频会话设置都延后到首帧之后，
        // 不堵主线程，避免进 App 时长时间白屏
        DispatchQueue.global(qos: .utility).async {
            KeychainStore.migrateProxyPassword()
        }
        DispatchQueue.main.async {
            // 播放时尊重静音开关之外的正常音频会话；切后台暂停由系统处理
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(settings)
                .environmentObject(tuning)
                .tint(tuning.c("accentColor", fallback: settings.accent))
                .preferredColorScheme(settings.appearance.colorScheme)
        }
    }
}

enum AppTab: String, CaseIterable, Identifiable {
    case home, search, favorites, history, mine
    var id: String { rawValue }
    var title: String {
        switch self {
        case .home: return "首页"
        case .search: return "搜索"
        case .favorites: return "收藏"
        case .history: return "历史"
        case .mine: return "我的"
        }
    }
    var icon: String {
        switch self {
        case .home: return "house"
        case .search: return "magnifyingglass"
        case .favorites: return "heart"
        case .history: return "clock.arrow.circlepath"
        case .mine: return "person.crop.circle"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    @State private var tab: AppTab = .home

    var body: some View {
        // 本地数据异步加载完成前先显示自然风格加载界面，不白屏
        if store.isLoaded {
            mainTabs
        } else {
            launchLoadingView
        }
    }

    private var launchLoadingView: some View {
        ZStack {
            NatureBackground()
            VStack(spacing: tuning.v("launchSpacing")) {
                Image(systemName: "tv")
                    .font(.system(size: tuning.v("launchIconSize"),
                                  weight: tuning.weight("launchIconWeight")))
                    .foregroundStyle(tuning.c("launchIconColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                Text("LibreTV Glass")
                    .font(.system(size: tuning.v("launchTitleSize"),
                                  weight: tuning.weight("launchTitleWeight")))
                    .foregroundStyle(tuning.c("launchTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                if tuning.b("showLaunchProgress") {
                    ProgressView()
                }
            }
        }
    }

    private var mainTabs: some View {
        // iOS 26 系统原生液态玻璃标签栏；低版本为系统标准标签栏。
        // 不再自绘滑块/手势，选中态、拖动与形变全部交给系统。
        TabView(selection: $tab) {
            NavigationStack {
                HomeView()
                    .navigationDestination(for: VideoItem.self) { item in
                        DetailView(item: item)
                    }
            }
            .tabItem { tabLabel(.home) }
            .tag(AppTab.home)

            NavigationStack {
                SearchView()
                    .navigationDestination(for: VideoItem.self) { item in
                        DetailView(item: item)
                    }
            }
            .tabItem { tabLabel(.search) }
            .tag(AppTab.search)

            NavigationStack { FavoritesView() }
                .tabItem { tabLabel(.favorites) }
                .tag(AppTab.favorites)

            NavigationStack { HistoryView() }
                .tabItem { tabLabel(.history) }
                .tag(AppTab.history)

            NavigationStack { MineView() }
                .tabItem { tabLabel(.mine) }
                .tag(AppTab.mine)
        }
        .tint(tuning.c("tabSelectedColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
    }

    /// 底栏图标统一空心描边：预渲染为模板 UIImage 再交给 tabItem，
    /// 系统标签栏无法把它换成 fill 变体（symbolVariant(.none) 压不住
    /// 标签栏环境强制的填充变体），选中/未选中只靠 tint 颜色区分
    private func tabLabel(_ tab: AppTab) -> some View {
        Label {
            if tuning.b("showTabLabels") {
                Text(tab.title)
            }
        } icon: {
            Image(uiImage: Self.tabIconImage(tab.icon, size: tuning.v("tabIconSize"),
                                             weight: tuning.choice("tabIconWeight")))
        }
        .onAppear { applyTabUnselectedColor() }
        .onChange(of: tuning.colorValues["tabUnselectedColor"]) { _, _ in
            applyTabUnselectedColor()
        }
    }

    /// 底栏未选中色无 SwiftUI API，走 UITabBar 外观；未覆盖时恢复系统默认
    private func applyTabUnselectedColor() {
        if let rgba = tuning.colorValues["tabUnselectedColor"], rgba.count == 4 {
            UITabBar.appearance().unselectedItemTintColor = UIColor(
                red: rgba[0], green: rgba[1], blue: rgba[2], alpha: rgba[3])
        } else {
            UITabBar.appearance().unselectedItemTintColor = nil
        }
    }

    private static var tabIconCache: [String: UIImage] = [:]

    private static func tabIconImage(_ name: String, size: CGFloat, weight: Int) -> UIImage {
        let cacheKey = "\(name)-\(Int(size * 2))-\(weight)"
        if let cached = tabIconCache[cacheKey] { return cached }
        let weights: [UIImage.SymbolWeight] = [.ultraLight, .thin, .light, .regular,
                                               .medium, .semibold, .bold, .heavy, .black]
        let config = UIImage.SymbolConfiguration(
            pointSize: size,
            weight: weights.indices.contains(weight) ? weights[weight] : .regular)
        let image = UIImage(systemName: name, withConfiguration: config)?
            .withRenderingMode(.alwaysTemplate) ?? UIImage()
        tabIconCache[cacheKey] = image
        return image
    }
}
