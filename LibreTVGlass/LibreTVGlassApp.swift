import SwiftUI
import UIKit
import AVFoundation

@main
struct LibreTVGlassApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var settings = SettingsStore()
    @StateObject private var tuning = TuningStore()

    init() {
        // 加大缓存，来回滚动时海报少重复下载（AsyncImage 走 URLCache.shared）
        URLCache.shared = URLCache(memoryCapacity: 48 << 20, diskCapacity: 256 << 20)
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

    /// 底栏图标统一空心描边：自绘描边模板 UIImage 交给 tabItem，
    /// 无填充变体可被系统换上，启动首帧即全空心；
    /// 选中/未选中只靠 tint 颜色区分
    private func tabLabel(_ tab: AppTab) -> some View {
        Label {
            if tuning.b("showTabLabels") {
                Text(tab.title)
            }
        } icon: {
            Image(uiImage: Self.tabIconImage(tab, size: tuning.v("tabIconSize"),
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

    /// 五个底栏图标全部自绘描边模板图：SF Symbol 的 house 门、
    /// person.crop.circle 头与身子本身就是实心填充，换任何变体
    /// 都不空心；且系统标签栏在启动首帧/选中态可能套用填充变体，
    /// 出现「刚打开不是空心、点一下才变空心」。自绘描边图没有
    /// 填充变体可换，启动即全空心，选中只靠 tint 颜色区分。
    private static func tabIconImage(_ tab: AppTab, size: CGFloat, weight: Int) -> UIImage {
        let cacheKey = "\(tab.rawValue)-\(Int(size * 2))-\(weight)"
        if let cached = tabIconCache[cacheKey] { return cached }
        let lineWidths: [CGFloat] = [1.0, 1.15, 1.3, 1.5, 1.7, 1.9, 2.1, 2.3, 2.6]
        let lineWidth = (lineWidths.indices.contains(weight) ? lineWidths[weight] : 1.5)
            * max(size, 8) / 20
        // 除首页（门需空心，系统 house 门实心）外全部用系统空心符号：
        // person 本身就是空心头+肩，不用 person.crop.circle 的实心版
        let systemSymbol: String? = switch tab {
        case .home: "house"
        case .search: "magnifyingglass"
        case .favorites: "heart"
        case .history: "clock.arrow.circlepath"
        case .mine: "person"
        }
        if let systemSymbol,
           let symbol = UIImage(systemName: systemSymbol,
                                withConfiguration: UIImage.SymbolConfiguration(
                                    pointSize: max(size, 8), weight: .regular)) {
            // 渲染成普通位图再用：直接给系统符号图，标签栏首帧会
            // 自动套用 .fill 填充变体（收藏/我的实心，点一下才空心）
            let format = UIGraphicsImageRendererFormat()
            format.opaque = false
            let rendered = UIGraphicsImageRenderer(size: symbol.size, format: format)
                .image { _ in symbol.draw(at: .zero) }
            let image = rendered.withRenderingMode(.alwaysTemplate)
            tabIconCache[cacheKey] = image
            return image
        }
        let canvas = max(size, 8) * 1.3
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: canvas, height: canvas), format: format)
        let image = renderer.image { _ in
            UIColor.black.setStroke()
            let path = UIBezierPath()
            path.lineWidth = lineWidth
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            // 单位坐标（0...1）映射到画布，留描边边距
            let inset = canvas * 0.08
            let unit = canvas - inset * 2
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: inset + x * unit, y: inset + y * unit)
            }
            func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) {
                path.append(UIBezierPath(
                    arcCenter: pt(cx, cy), radius: r * unit,
                    startAngle: 0, endAngle: .pi * 2, clockwise: true))
            }
            switch tab {
            case .home:
                // 房顶 + 墙体轮廓
                path.move(to: pt(0.08, 0.46))
                path.addLine(to: pt(0.50, 0.10))
                path.addLine(to: pt(0.92, 0.46))
                path.move(to: pt(0.20, 0.36))
                path.addLine(to: pt(0.20, 0.90))
                path.addLine(to: pt(0.80, 0.90))
                path.addLine(to: pt(0.80, 0.36))
                // 门：空心轮廓（圆拱顶），无填充
                path.move(to: pt(0.40, 0.90))
                path.addLine(to: pt(0.40, 0.62))
                path.addArc(withCenter: pt(0.50, 0.62), radius: 0.10 * unit,
                            startAngle: .pi, endAngle: 0, clockwise: true)
                path.addLine(to: pt(0.60, 0.90))
            case .search:
                circle(0.42, 0.42, 0.30)
                path.move(to: pt(0.64, 0.64))
                path.addLine(to: pt(0.90, 0.90))
            case .favorites:
                path.move(to: pt(0.50, 0.88))
                path.addCurve(to: pt(0.10, 0.42),
                              controlPoint1: pt(0.28, 0.68),
                              controlPoint2: pt(0.08, 0.55))
                path.addCurve(to: pt(0.50, 0.30),
                              controlPoint1: pt(0.10, 0.16),
                              controlPoint2: pt(0.38, 0.10))
                path.addCurve(to: pt(0.90, 0.42),
                              controlPoint1: pt(0.62, 0.10),
                              controlPoint2: pt(0.90, 0.16))
                path.addCurve(to: pt(0.50, 0.88),
                              controlPoint1: pt(0.92, 0.55),
                              controlPoint2: pt(0.72, 0.68))
            case .history:
                // 左侧缺口的圆弧 + 左上箭头（箭头尖与弧端相接）+ 时钟指针
                path.addArc(withCenter: pt(0.50, 0.52), radius: 0.38 * unit,
                            startAngle: -.pi * 0.78, endAngle: .pi * 0.78,
                            clockwise: true)
                path.move(to: pt(0.20, 0.08))
                path.addLine(to: pt(0.21, 0.28))
                path.addLine(to: pt(0.38, 0.20))
                path.move(to: pt(0.50, 0.52))
                path.addLine(to: pt(0.50, 0.34))
                path.addLine(to: pt(0.64, 0.60))
            case .mine:
                // 外圈 + 空心头（圆圈）+ 空心身子（肩弧线），均无填充
                circle(0.50, 0.50, 0.44)
                circle(0.50, 0.36, 0.14)
                path.move(to: pt(0.20, 0.82))
                path.addArc(withCenter: pt(0.50, 0.82), radius: 0.30 * unit,
                            startAngle: .pi, endAngle: 0,
                            clockwise: true)
            }
            path.stroke()
        }.withRenderingMode(.alwaysTemplate)
        tabIconCache[cacheKey] = image
        return image
    }
}
