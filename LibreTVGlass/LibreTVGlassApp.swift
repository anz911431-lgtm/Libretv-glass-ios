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
    @ObservedObject private var tuning = TuningStore.shared
    @State private var tab: AppTab = .home
    /// 拖动底部滑块时手指的中心 x（底栏坐标系）；nil 表示未拖动
    @State private var dragCenterX: CGFloat? = nil
    /// 拖动速度（pt/s），驱动镜片速度拉伸（qyin-liquid-glass: 快滑拉长变窄）
    @State private var dragVelocity: CGFloat = 0
    @State private var snappedIndex: Int? = nil   // 拖动中已磁吸悬停的选项
    @State private var lastDragSample: (x: CGFloat, time: Date)? = nil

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
                .padding(.bottom, -14)   // 沉入安全区下缘，像系统标签栏一样贴底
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
                        .frame(width: itemWidth, height: 52)
                        // 拖动时放大变透、横向液体拉伸
                        // 按住原地鼓起溢出栏体；快滑时按速度拉长变窄（qyin 运动参数）
                        .scaleEffect(x: dragging ? tuning.dragScaleX + min(abs(dragVelocity) / 2600, 0.22) : 1.0,
                                     y: dragging ? tuning.dragScaleY - min(abs(dragVelocity) / 5200, 0.12) : 1.0)
                        .opacity(dragging ? 0.92 : 1.0)
                        .offset(x: center - itemWidth / 2, y: 0)   // ZStack 纵向居中，y 偏移会让滑块下沉出栏外
                }
                HStack(spacing: 2) {
                    ForEach(Array(AppTab.allCases.enumerated()), id: \.element.id) { index, item in
                        // 只有滑块悬停覆盖的那一个选项受液态影响（高亮/放大/加粗），
                        // 邻近选项颜色与大小完全不变，不做邻近渐变渲染
                        let rawIndex = (center - 6 - itemWidth / 2) / (itemWidth + 2)
                        let coveredIndex = min(max(Int(rawIndex.rounded()), 0),
                                               AppTab.allCases.count - 1)
                        let covered = index == coveredIndex
                        Button {
                            withAnimation(.spring(response: tuning.tabSpringResponse, dampingFraction: tuning.tabSpringDamping)) {
                                tab = item
                            }
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 19, weight: covered ? .bold : .regular))
                                if settings.tabBarLabels {
                                    Text(item.title)
                                        .font(.system(size: 10.5, weight: covered ? .bold : .regular))
                                }
                            }
                            .foregroundStyle(settings.tabSliderStyle == .soft && covered
                                             ? Color.white
                                             : (covered
                                                ? settings.accent
                                                : Color.primary.opacity(0.62)))
                            .scaleEffect(covered ? (dragging ? tuning.iconDragScale : tuning.iconRestScale) : 1.0)
                            .frame(width: itemWidth, height: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 6)
            }
            .frame(width: geo.size.width, height: 62, alignment: .center)
            .contentShape(Capsule())
            .simultaneousGesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { gesture in
                        guard settings.tabSliderStyle == .liquid else { return }
                        let minCenter = 6 + itemWidth / 2
                        let maxCenter = geo.size.width - 6 - itemWidth / 2
                        let newCenter = min(max(gesture.location.x, minCenter), maxCenter)
                        let now = Date()
                        if let last = lastDragSample {
                            let dt = now.timeIntervalSince(last.time)
                            if dt > 0.004 {
                                dragVelocity = (newCenter - last.x) / CGFloat(dt)
                            }
                        }
                        lastDragSample = (newCenter, now)
                        // 自动悬停（磁吸）：滑块接近某选项中心时，
                        // 不等松手就自动吸附悬停到该选项上并轻震一下；
                        // 手指明显拖离（超过 55% 项宽）才解除吸附继续跟随。
                        let rawIdx = (newCenter - 6 - itemWidth / 2) / (itemWidth + 2)
                        let nearest = min(max(Int(rawIdx.rounded()), 0),
                                          AppTab.allCases.count - 1)
                        let nearestCenter = 6 + itemWidth / 2 + CGFloat(nearest) * (itemWidth + 2)
                        let distance = abs(newCenter - nearestCenter)
                        if let snapped = snappedIndex {
                            let snappedCenter = 6 + itemWidth / 2 + CGFloat(snapped) * (itemWidth + 2)
                            if abs(newCenter - snappedCenter) > itemWidth * tuning.snapExitRatio {
                                snappedIndex = nil
                                dragCenterX = newCenter
                            } else {
                                dragCenterX = snappedCenter
                            }
                        } else if distance < itemWidth * tuning.snapEnterRatio {
                            snappedIndex = nearest
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            withAnimation(.spring(response: tuning.snapSpringResponse, dampingFraction: tuning.snapSpringDamping)) {
                                dragCenterX = nearestCenter
                            }
                        } else {
                            dragCenterX = newCenter
                        }
                    }
                    .onEnded { _ in
                        guard settings.tabSliderStyle == .liquid,
                              let x = dragCenterX else { dragCenterX = nil; return }
                        // 松手判定：滑块中心越过与邻近目标距离的约 1/3，
                        // 就吸附到移动方向的邻近选项并切换；未达到则回弹原选项。
                        // 拖动中不切换页面，松手才切换。
                        if let snapped = snappedIndex {
                            withAnimation(.spring(response: tuning.tabSpringResponse, dampingFraction: tuning.tabSpringDamping)) {
                                tab = AppTab.allCases[snapped]
                                dragCenterX = nil
                                dragVelocity = 0
                                lastDragSample = nil
                                snappedIndex = nil
                            }
                            return
                        }
                        let raw = (x - 6 - itemWidth / 2) / (itemWidth + 2)
                        let current = CGFloat(selectedIndex)
                        var target = selectedIndex
                        if raw - current >= 1.0 / 3.0 {
                            target = max(selectedIndex + 1, Int(raw.rounded()))
                        } else if current - raw >= 1.0 / 3.0 {
                            target = min(selectedIndex - 1, Int(raw.rounded()))
                        }
                        target = min(max(target, 0), AppTab.allCases.count - 1)
                        withAnimation(.spring(response: tuning.tabSpringResponse, dampingFraction: tuning.tabSpringDamping)) {
                            tab = AppTab.allCases[target]
                            dragCenterX = nil
                            dragVelocity = 0
                            lastDragSample = nil
                            snappedIndex = nil
                        }
                    }
            )
        }
        .frame(height: 62)
        .opacity(settings.tabBarOpacity)
        .background {
            // 偏透明底栏：iOS 26 用 clear 液态玻璃，内容透出来；
            // 低版本用更薄的材质 + 低不透明度近似
            if #available(iOS 26.0, *) {
                // regular 玻璃 + 一层薄底色，保证文字可读又保留通透感
                Capsule().fill(Color(uiColor: .systemBackground).opacity(tuning.barBackgroundOpacity))
                    .glassEffect(.regular, in: Capsule())
            } else {
                Capsule().fill(.regularMaterial.opacity(0.92))
            }
        }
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
        } else if #available(iOS 26.0, *) {
            // iOS 26 原生液态玻璃：真实折射 + 交互形变，与系统文件 App 同源效果
            Capsule()
                .fill(Color.clear)
                .glassEffect(.regular.interactive(), in: Capsule())
                .overlay(
                    Capsule().stroke(
                        AngularGradient(colors: [Color.white.opacity(0.9),
                                                 Color.cyan.opacity(0.55),
                                                 settings.accent.opacity(0.6),
                                                 Color.pink.opacity(0.45),
                                                 Color.white.opacity(0.9)],
                                        center: .center),
                        lineWidth: dragging ? 1.6 : 1.0)
                )
                .shadow(color: settings.accent.opacity(dragging ? 0.40 : 0.25),
                        radius: dragging ? 16 : 8, x: 0, y: 5)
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
