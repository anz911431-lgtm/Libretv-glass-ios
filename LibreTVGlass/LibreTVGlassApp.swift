import SwiftUI
import AVFoundation

@main
struct LibreTVGlassApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var settings = SettingsStore()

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
                .tint(settings.accent)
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
            VStack(spacing: 14) {
                Image(systemName: "tv")
                    .font(.system(size: 44, weight: .light))
                    .foregroundStyle(settings.accent)
                Text("LibreTV Glass")
                    .font(.system(size: 20, weight: .semibold))
                ProgressView()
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
        .tint(settings.accent)
    }

    /// 底栏图标统一空心描边：显式关掉符号填充变体，
    /// 选中态也不被系统换成实心图标
    private func tabLabel(_ tab: AppTab) -> some View {
        Label {
            Text(tab.title)
        } icon: {
            Image(systemName: tab.icon)
                .symbolVariant(.none)
        }
    }
}
