import SwiftUI
import AVFoundation

@main
struct LibreTVGlassApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var settings = SettingsStore()

    init() {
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
        case .mine: return "leaf.fill"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var settings: SettingsStore
    @State private var tab: AppTab = .home
    /// 拖动底部滑块时手指的中心 x（底栏坐标系）；nil 表示未拖动
    @State private var dragCenterX: CGFloat? = nil

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .home:
                    NavigationStack {
                        HomeView()
                            .navigationDestination(for: VideoItem.self) { item in
                                DetailView(item: item)
                            }
                    }
                case .search:
                    NavigationStack {
                        SearchView()
                            .navigationDestination(for: VideoItem.self) { item in
                                DetailView(item: item)
                            }
                    }
                case .favorites:
                    NavigationStack { FavoritesView() }
                case .history:
                    NavigationStack { HistoryView() }
                case .mine:
                    NavigationStack { MineView() }
                }
            }
            glassTabBar
                .padding(.horizontal, 18)
                .padding(.bottom, 10)
        }
    }

    /// 液态玻璃悬浮底栏：选中项后一颗液态玻璃胶囊滑块，
    /// 切页弹簧滑动带液体拉伸；按住左右拖动可拖着滑块切页，松手吸附最近标签。
    private var glassTabBar: some View {
        GeometryReader { geo in
            let count = CGFloat(AppTab.allCases.count)
            let innerWidth = geo.size.width - 12          // 两侧 padding 6
            let itemWidth = (innerWidth - 2 * (count - 1)) / count
            let selectedIndex = AppTab.allCases.firstIndex(of: tab) ?? 0
            let restingCenter = 6 + itemWidth / 2 + CGFloat(selectedIndex) * (itemWidth + 2)
            let center = dragCenterX ?? restingCenter
            let dragging = dragCenterX != nil

            ZStack(alignment: .leading) {
                if settings.tabSliderStyle != .off {
                    sliderCapsule(dragging: dragging)
                        .frame(width: itemWidth, height: geo.size.height - 12)
                        // 拖动时放大变透、横向液体拉伸
                        .scaleEffect(x: dragging ? 1.10 : 1.0,
                                     y: dragging ? 1.12 : 1.0)
                        .opacity(dragging ? 0.82 : 1.0)
                        .offset(x: center - itemWidth / 2, y: 0)   // ZStack 纵向居中，y 偏移会让滑块下沉出栏外
                }
                HStack(spacing: 2) {
                    ForEach(AppTab.allCases) { item in
                        Button {
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
                                tab = item
                            }
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 19, weight: tab == item ? .bold : .regular))
                                if settings.tabBarLabels {
                                    Text(item.title)
                                        .font(.system(size: 10.5, weight: tab == item ? .bold : .regular))
                                }
                            }
                            .foregroundStyle(tab == item
                                             ? (settings.tabSliderStyle == .liquid ? settings.accent : Color.white)
                                             : Color.primary.opacity(0.62))
                            .frame(width: itemWidth)
                            .padding(.vertical, 9)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(6)
            }
            .contentShape(Capsule())
            .simultaneousGesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { gesture in
                        guard settings.tabSliderStyle == .liquid else { return }
                        let minCenter = 6 + itemWidth / 2
                        let maxCenter = geo.size.width - 6 - itemWidth / 2
                        dragCenterX = min(max(gesture.location.x, minCenter), maxCenter)
                    }
                    .onEnded { _ in
                        guard settings.tabSliderStyle == .liquid,
                              let x = dragCenterX else { dragCenterX = nil; return }
                        let raw = (x - 6 - itemWidth / 2) / (itemWidth + 2)
                        let nearest = min(max(Int(raw.rounded()), 0), AppTab.allCases.count - 1)
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) {
                            tab = AppTab.allCases[nearest]
                            dragCenterX = nil
                        }
                    }
            )
        }
        .frame(height: settings.tabBarLabels ? 62 : 50)
        .opacity(settings.tabBarOpacity)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(
            Capsule().stroke(
                LinearGradient(colors: [Color.white.opacity(0.75), Color.white.opacity(0.15)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 18, x: 0, y: 8)
    }

    /// 滑块胶囊本体：液态玻璃（镜面高光 + 边缘折射 + 主题色反光）或柔和色块
    @ViewBuilder
    private func sliderCapsule(dragging: Bool) -> some View {
        if settings.tabSliderStyle == .soft {
            Capsule().fill(
                LinearGradient(colors: [settings.accent.opacity(0.85), settings.accent],
                               startPoint: .topLeading, endPoint: .bottomTrailing))
        } else {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule().fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.55),
                                     settings.accent.opacity(0.28),
                                     settings.accent.opacity(0.12)],
                            startPoint: .topLeading, endPoint: .bottomTrailing))
                )
                .overlay(
                    // 镜面高光
                    Capsule()
                        .fill(LinearGradient(colors: [Color.white.opacity(0.85), Color.clear],
                                             startPoint: .top, endPoint: .center))
                        .padding(.horizontal, 10)
                        .padding(.top, 3)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .allowsHitTesting(false)
                )
                .overlay(
                    Capsule().stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.95),
                                     settings.accent.opacity(0.55),
                                     Color.white.opacity(0.25)],
                            startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1.2)
                )
                .shadow(color: settings.accent.opacity(dragging ? 0.45 : 0.30),
                        radius: dragging ? 14 : 8, x: 0, y: 4)
        }
    }
}
