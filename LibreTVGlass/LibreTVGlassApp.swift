import SwiftUI
import AVFoundation

@main
struct LibreTVGlassApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var settings = SettingsStore()

    init() {
        KeychainStore.migrateProxyPassword()
        // 播放时尊重静音开关之外的正常音频会话；切后台暂停由系统处理
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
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
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .favorites: return "heart.fill"
        case .history: return "clock.arrow.circlepath"
        case .mine: return "person.crop.circle.fill"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var settings: SettingsStore
    @State private var tab: AppTab = .home

    var body: some View {
        // iOS 26 系统原生液态玻璃标签栏；低版本为系统标准标签栏。
        // 不再自绘滑块/手势，选中态、拖动与形变全部交给系统。
        TabView(selection: $tab) {
            NavigationStack {
                HomeView()
                    .navigationDestination(for: VideoItem.self) { item in
                        DetailView(item: item)
                    }
            }
            .tabItem { Label(AppTab.home.title, systemImage: AppTab.home.icon) }
            .tag(AppTab.home)

            NavigationStack {
                SearchView()
                    .navigationDestination(for: VideoItem.self) { item in
                        DetailView(item: item)
                    }
            }
            .tabItem { Label(AppTab.search.title, systemImage: AppTab.search.icon) }
            .tag(AppTab.search)

            NavigationStack { FavoritesView() }
                .tabItem { Label(AppTab.favorites.title, systemImage: AppTab.favorites.icon) }
                .tag(AppTab.favorites)

            NavigationStack { HistoryView() }
                .tabItem { Label(AppTab.history.title, systemImage: AppTab.history.icon) }
                .tag(AppTab.history)

            NavigationStack { MineView() }
                .tabItem { Label(AppTab.mine.title, systemImage: AppTab.mine.icon) }
                .tag(AppTab.mine)
        }
        .tint(settings.accent)
    }
}
