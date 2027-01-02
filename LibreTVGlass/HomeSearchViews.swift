import SwiftUI

extension Sequence {
    /// 按键去重，保留首次出现的顺序
    func uniqued<Key: Hashable>(by key: (Element) -> Key) -> [Element] {
        var seen = Set<Key>()
        return filter { seen.insert(key($0)).inserted }
    }
}

// MARK: - 首页固定分类

/// 首页固定分类：与源站分类表按名称匹配到分类 id 后精确拉取；
/// 子类型同样优先匹配源站子分类 id（按资源类型），匹配不到才用
/// 子类型词关键词搜索兜底并按类型字段过滤。
struct FixedCategory: Identifiable {
    var name: String
    var keywords: [String]
    var subtypes: [String]
    var id: String { name }
}

let fixedCategories: [FixedCategory] = [
    FixedCategory(name: "电影", keywords: ["电影", "影片"],
                  subtypes: ["动作", "科幻", "喜剧", "剧情", "爱情", "悬疑", "恐怖", "战争", "历史", "武侠", "冒险", "纪录"]),
    FixedCategory(name: "电视剧", keywords: ["电视剧", "连续剧", "剧集"],
                  subtypes: ["剧情", "爱情", "悬疑", "古装", "都市", "战争", "武侠", "家庭", "犯罪", "历史"]),
    FixedCategory(name: "动漫", keywords: ["动漫", "国产动漫", "日本动漫", "国漫", "日漫"],
                  subtypes: ["国产动漫", "日本动漫", "热血", "恋爱", "搞笑", "冒险", "科幻", "玄幻", "治愈", "校园", "悬疑"]),
    FixedCategory(name: "动画片", keywords: ["动画片", "动画电影", "动漫电影"],
                  subtypes: ["冒险", "喜剧", "家庭", "奇幻", "动作", "治愈"]),
    FixedCategory(name: "综艺", keywords: ["综艺"],
                  subtypes: ["真人秀", "脱口秀", "音乐", "搞笑", "访谈", "选秀", "美食", "旅行"]),
    FixedCategory(name: "赛事", keywords: ["赛事", "体育", "比赛"],
                  subtypes: ["足球", "篮球", "电竞", "格斗", "赛车", "网球"]),
]

// MARK: - 首页：最新更新 + 分类浏览

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore

    @State private var items: [VideoItem] = []
    @State private var categoriesByAPI: [String: [CategoryItem]] = [:]   // 按接口地址缓存，改地址后自动重拉
    @State private var selectedFixed: String? = nil
    @State private var selectedSubtype: String? = nil
    @Namespace private var chipNamespace
    @State private var loading = false
    @State private var errorText: String? = nil
    @State private var page = 1
    @State private var canLoadMore = true
    @State private var loadedKey: String? = nil
    @State private var generation = 0
    @State private var navBarHidden = false   // 上翻时系统导航栏自动隐藏
    @State private var navToggleLockedUntil = Date.distantPast   // 显隐翻转后的冷却截止时间，防临界点反馈环
    @StateObject private var scrollTracker = HomeScrollTracker()   // 方向累计（非 @Published，不逐帧重绘）
    @State private var showBackToTop = false   // 离开顶部后显示回滚初始界面按钮
    @State private var guideTopic: String? = nil
    @State private var showGuide = false

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: tuning.horizontalAlignment("homeContentAlignment"), spacing: tuning.v("homeSpacing")) {
                    Color.clear.frame(height: 1).id("homeTopAnchor")
                        .padding(.bottom, -tuning.v("homeSpacing"))
                    if store.enabledSources.isEmpty {
                        EmptyStateView(
                            icon: "antenna.radiowaves.left.and.right",
                            title: "还没有影视源",
                            message: "到「我的 → 源管理」添加你有权使用的 Apple CMS 接口，添加后这里会显示最新更新。"
                        )
                    } else {
                        if settings.showCategories {
                            categoryBar
                                .offset(x: tuning.v("categoryBarOffsetX"),
                                        y: tuning.v("categoryBarOffsetY"))
                        }
                        if let errorText, items.isEmpty {
                            EmptyStateView(icon: "wifi.exclamationmark",
                                           title: "加载失败",
                                           message: errorText)
                        }
                        if settings.homeLayout == .list {
                            VideoList(items: items)
                        } else {
                            VideoGrid(items: items)
                        }
                        if loading {
                            HStack(spacing: 8) { Spacer(); ProgressView()
                                Text(items.isEmpty ? "正在加载资源…" : "加载中…")
                                    .font(.system(size: 13 * settings.fontScale))
                                    .foregroundStyle(.secondary)
                                Spacer() }
                                .padding(.vertical, tuning.v("homeLoadingPadding"))
                        } else if canLoadMore, !items.isEmpty {
                            Button("加载更多") {
                                Task { await loadMore() }
                            }
                            .buttonStyle(GlassButtonStyle())
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, tuning.v("homeBottomPadding"))
                .offset(x: tuning.v("homeContentOffsetX"), y: tuning.v("homeContentOffsetY"))
            }
            .homeScrollTracking { scrolled in
                handleHomeScroll(scrolled)
            }
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await reload() }
            // 回滚初始界面：离开顶部后右下角（底栏上方）出现玻璃三角按钮
            .overlay(alignment: .bottomTrailing) {
                if showBackToTop {
                    Button {
                        withAnimation(.easeInOut(duration: 0.45)) {
                            proxy.scrollTo("homeTopAnchor", anchor: .top)
                        }
                    } label: {
                        Image(systemName: "triangle.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(tuning.c("accentColor", fallback: settings.accent))
                            .frame(width: 46, height: 46)
                            .liquidGlassCircle()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("回到顶部")
                    .padding(.trailing, 18)
                    .padding(.bottom, 86)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.38, dampingFraction: 0.78), value: showBackToTop)
            }
        }
        // 顶部区域整体自绘在内容层：显隐只改透明度/位移，
        // safeAreaInset 高度恒定，列表位置不随显隐跳动；
        // 隐藏时标题、说明按钮、毛玻璃层一起彻底消失
        .safeAreaInset(edge: .top) {
            homeTopBar
                .frame(height: 44)
                .opacity(navBarHidden ? 0 : 1)
                .offset(y: navBarHidden ? -44 : 0)
                .allowsHitTesting(!navBarHidden)
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $showGuide) {
            GuideView(initialNode: guideTopic)
        }
        .task(id: reloadKey) {
            // 从详情页返回、切换标签时保留列表和翻页位置
            if loadedKey == reloadKey, !items.isEmpty { return }
            await reload()
        }
    }


    /// 首页顶部区域（标题 + 使用说明 + 毛玻璃），整体随显隐一起动
    private var homeTopBar: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
                .ignoresSafeArea(edges: .top)
            Text("LibreTV Glass")
                .font(.system(size: 17, weight: .semibold))
            HStack {
                Spacer()
                        Menu {
                            ForEach(guideTopicTitles, id: \.self) { topic in
                                Button(topic) {
                                    guideTopic = topic
                                    showGuide = true
                                }
                            }
                            Divider().background(tuning.c("dividerColor", fallback: Color.clear))
                            Button("全部说明") {
                                guideTopic = nil
                                showGuide = true
                            }
                        } label: {
                            Image(systemName: "book")
                                .font(.system(size: 21))
                                .foregroundStyle(tuning.c("guideButtonColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(.ultraThinMaterial))
                        }
                        .accessibilityLabel("使用说明")
            }
            .padding(.horizontal, 16)
        }
    }

    // MARK: 顶部导航栏自动隐藏（平滑显隐 + 防临界点反馈环）

    /// 方向式显隐（类似 YouTube）：内容向上滚动（往上翻）累计超过
    /// navHideThreshold 才隐藏顶部，往下翻累计超过其一半才显示；
    /// 滚回顶部附近（navShowThreshold 内）立即显示。方向累计在
    /// HomeScrollTracker 里（非 @Published），逐帧回调不触发整表重绘，
    /// 只有显隐翻转与回顶按钮显隐才更新状态。方向反转即清零累计，
    /// 临界点慢速反复滑动不会反复翻转；翻转后的冷却见下方。
    private func handleHomeScroll(_ scrolled: Double) {
        let tracker = scrollTracker
        let rawDelta = scrolled - tracker.lastOffset
        tracker.lastOffset = scrolled

        let shouldShowBackToTop = scrolled > 600
        if shouldShowBackToTop != showBackToTop {
            showBackToTop = shouldShowBackToTop
        }

        // 顶部区域内不隐藏，滚回立即显示
        if scrolled <= tuning.d("navShowThreshold") {
            tracker.accumulated = 0
            if navBarHidden { applyNavBarHidden(false) }
            return
        }
        // 翻转锁定期间完全忽略累计：导航栏显隐改变 contentInsets/安全区，
        // offset 随之跳变（约一个导航栏高度），若把跳变当滚动计入方向累计，
        // 会立刻反向触发显隐、再跳变、再触发，形成反复显隐的反馈环
        // （上一版冷却只有 0.15 秒且冷却后补执行暂缓请求，正是反复的来源）。
        if Date() < navToggleLockedUntil {
            tracker.accumulated = 0
            return
        }
        guard rawDelta != 0 else { return }
        // 单帧位移封顶：inset 跳变是瞬间大位移，正常滚动单帧远小于此，
        // 封顶后跳变最多计入 20pt，不足以单独触发任一方向翻转
        let delta = min(max(rawDelta, -20), 20)
        if (delta > 0) != (tracker.accumulated > 0) {
            tracker.accumulated = 0   // 方向反转，清零重新累计
        }
        tracker.accumulated += delta
        // 双向阈值都须大于 inset 跳变量级（约 44–50pt），否则跳变本身
        // 就能凑满反向阈值；显示阈值不再取隐藏的一半
        let hideDistance = max(tuning.d("navHideThreshold"), 56)
        let showDistance = max(tuning.d("navHideThreshold") * 0.85, 56)
        if !navBarHidden, tracker.accumulated > hideDistance,
           scrolled > hideDistance + 40 {
            tracker.accumulated = 0
            applyNavBarHidden(true)
        } else if navBarHidden, tracker.accumulated < -showDistance {
            tracker.accumulated = 0
            applyNavBarHidden(false)
        }
    }

    /// 只在状态翻转这一刻用 navAnimDuration 时长 easeInOut 驱动显隐；
    /// 翻转后锁定 max(navCooldown, 动画时长+0.25) 秒，锁定期间滚动
    /// 不计入方向累计（见 handleHomeScroll），动画与 inset 跳变全部
    /// 落定后才重新累计，且反向翻转须重新凑满完整阈值，不反复。
    private func applyNavBarHidden(_ hidden: Bool) {
        guard hidden != navBarHidden else { return }
        let anim = tuning.d("navAnimDuration")
        navToggleLockedUntil = Date().addingTimeInterval(
            max(tuning.d("navCooldown"), anim + 0.25))
        scrollTracker.accumulated = 0
        withAnimation(.easeInOut(duration: anim)) {
            navBarHidden = hidden
        }
    }

    // MARK: 首页智能排序（纯本地：历史搜索 + 观看时长 + 收藏）

    /// 类型偏好权重：观看时长越长权重越高（长优先、短靠后），
    /// 收藏加权；全部只在本机计算，不上传任何数据
    private var typeWeights: [String: Double] {
        var weights: [String: Double] = [:]
        let watched = store.history.sorted { $0.positionSeconds > $1.positionSeconds }
        for (index, entry) in watched.enumerated() {
            guard let type = entry.typeName, !type.isEmpty else { continue }
            let durationWeight = min(entry.positionSeconds / 600.0, 6.0)  // 看满 10 分钟起高权重
            let rankWeight = 1.0 / Double(index + 1)
            weights[type, default: 0] += durationWeight * rankWeight + rankWeight
        }
        for favorite in store.favorites {
            if let type = favorite.typeName, !type.isEmpty {
                weights[type, default: 0] += 2.0
            }
        }
        return weights
    }

    private func homeScore(_ item: VideoItem, weights: [String: Double]) -> Double {
        var score = weights[item.typeName] ?? 0
        // 历史搜索词命中片名/类型/演员/导演，越近搜的权重越高
        for (index, word) in store.searchHistory.enumerated() {
            let fields = [item.name, item.typeName, item.actor, item.director]
            if fields.contains(where: { $0.contains(word) }) {
                score += 3.0 / Double(index + 1)
            }
        }
        return score
    }

    /// 首页展示排序：智能算法直接作用于首页列表本身（不另设推荐区）。
    /// 按历史搜索、观看时长（长优先、短靠后）、收藏类型给已加载影片
    /// 打分，高分优先；同时保留类型打散——相邻位置尽量不同类型，
    /// 避免同类扎堆。没有偏好数据时退化为纯随机打散。
    /// 纯本地计算，不上传任何数据。
    private func arrangedForHome(_ list: [VideoItem]) -> [VideoItem] {
        let hasPreference = !store.history.isEmpty || !store.favorites.isEmpty
            || !store.searchHistory.isEmpty
        guard hasPreference else { return diversified(list) }
        // 先随机洗牌再按分数稳定排序：同分（多为 0 分）顺序随机，
        // 每次刷新不完全一样，保留随机展示感
        let weights = typeWeights   // 计算属性要排序整份历史，不能逐片重复算
        let scored = list.shuffled()
            .map { (item: $0, score: homeScore($0, weights: weights)) }
            .sorted { $0.score > $1.score }
        var remaining = scored.map { $0.item }
        var result: [VideoItem] = []
        var lastType: String? = nil
        while !remaining.isEmpty {
            // 取剩余中分数最高、且与上一部类型不同的一部；
            // 实在只剩同类时才连续放同类
            let index = remaining.firstIndex { $0.typeName != lastType } ?? 0
            let next = remaining.remove(at: index)
            result.append(next)
            lastType = next.typeName
        }
        return result
    }

    /// 随机打散：按类型分组、组内与组序随机、轮流取片，
    /// 避免整屏同类型；每次刷新顺序不同
    private func diversified(_ list: [VideoItem]) -> [VideoItem] {
        var groups: [String: [VideoItem]] = [:]
        for item in list {
            groups[item.typeName.isEmpty ? "其他" : item.typeName, default: []].append(item)
        }
        var queues = groups.values.map { $0.shuffled() }.shuffled()
        var result: [VideoItem] = []
        while !queues.isEmpty {
            for index in queues.indices.reversed() {
                result.append(queues[index].removeFirst())
                if queues[index].isEmpty { queues.remove(at: index) }
            }
        }
        return result
    }

    private var reloadKey: String {
        store.enabledSources.map { $0.id.uuidString + $0.apiURL }.joined()
            + "|\(settings.homeAggregateAll)|\(settings.homeSort)"
    }

    private var sourcesToLoad: [MediaSource] {
        settings.homeAggregateAll
            ? store.enabledSources
            : Array(store.enabledSources.prefix(1))
    }

    /// 分类区：点分类胶囊弹出 iOS 原生 Menu，细分竖条排列（与历史页
    /// 名称选项同样的系统菜单效果）；菜单首项「全部」选分类本身，
    /// 选细分后加载，再点已选分类选「全部」即取消细分。
    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: tuning.v("categorySpacing")) {
                categoryChip(name: "最新", selected: selectedFixed == nil) {
                    withAnimation(.spring(response: tuning.d("categorySpringResponse"), dampingFraction: tuning.d("categorySpringDamping"))) {
                        selectedFixed = nil
                        selectedSubtype = nil
                    }
                    items = []
                    Task { await reload() }
                }
                ForEach(fixedCategories) { fixed in
                    categoryMenu(fixed)
                }
            }
            .padding(.vertical, 2)
            .padding(.horizontal, 2)
        }
    }

    /// 分类胶囊 + 原生 Menu：细分竖向列出，选中项带勾
    private func categoryMenu(_ fixed: FixedCategory) -> some View {
        let isSelected = selectedFixed == fixed.name
        return Menu {
            Button {
                selectCategory(fixed, subtype: nil)
            } label: {
                if isSelected && selectedSubtype == nil {
                    Label("全部\(fixed.name)", systemImage: "checkmark")
                } else {
                    Text("全部\(fixed.name)")
                }
            }
            Divider().background(tuning.c("dividerColor", fallback: Color.clear))
            ForEach(fixed.subtypes, id: \.self) { subtype in
                Button {
                    selectCategory(fixed, subtype: subtype)
                } label: {
                    if isSelected && selectedSubtype == subtype {
                        Label(subtype, systemImage: "checkmark")
                    } else {
                        Text(subtype)
                    }
                }
            }
        } label: {
            chipLabel(name: isSelected && selectedSubtype != nil
                        ? "\(fixed.name) · \(selectedSubtype!)"
                        : fixed.name,
                      selected: isSelected)
        }
    }

    private func selectCategory(_ fixed: FixedCategory, subtype: String?) {
        withAnimation(.spring(response: tuning.d("categorySelectSpring"), dampingFraction: 0.82)) {
            selectedFixed = fixed.name
            selectedSubtype = subtype
        }
        items = []
        Task { await reload() }
    }

    private func categoryChip(name: String, selected: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            chipLabel(name: name, selected: selected)
        }
        .buttonStyle(.plain)
    }

    /// 分类胶囊外观：选中实色 accent + 白色粗体字在最上层，
    /// 不用 glassEffect tint，避免绿字被绿玻璃混合看不清
    private func chipLabel(name: String, selected: Bool) -> some View {
        Text(name)
            .font(.system(size: tuning.v("categoryFontSize") * settings.fontScale,
                          weight: selected ? tuning.weight("categorySelectedWeight")
                                           : tuning.weight("categoryWeight")))
            .tracking(tuning.v("categoryTracking"))
            .foregroundStyle(selected
                             ? tuning.c("categorySelectedTextColor", fallback: Color.white)
                             : tuning.c("categoryTextColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.8)))
            .padding(.horizontal, tuning.v("categoryPadH"))
            .padding(.vertical, tuning.v("categoryPadV"))
            .background {
                if selected {
                    Capsule().fill(tuning.c("categorySelectedBgColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                        .matchedGeometryEffect(id: "categoryHighlight",
                                               in: chipNamespace)
                } else if tuning.hasColorOverride("categoryUnselectedBgColor") {
                    Capsule().fill(tuning.c("categoryUnselectedBgColor", fallback: Color.clear))
                } else {
                    Capsule().fill(.ultraThinMaterial)
                }
            }
            .overlay(Capsule().stroke(tuning.b("showCategoryStroke") ? tuning.c("categoryStrokeColor", fallback: Color.white).opacity(tuning.d("categoryStrokeOpacity")) : Color.clear, lineWidth: tuning.v("categoryStrokeWidth")))
            .scaleEffect(selected ? tuning.v("categorySelectedScale") : 1.0)
    }

    /// 按固定分类在某源的分类表里找匹配的源分类 id
    private func matchedCategoryID(for source: MediaSource,
                                   fixed: FixedCategory?) -> String? {
        guard let fixed else { return nil }
        let cats = categoriesByAPI[source.apiURL] ?? []
        // 先精确/包含关键词匹配，避开「国产动漫」误配「动漫」大类等情况：
        // 优先名称最短的命中（更接近大类本身）
        let hits = cats.filter { cat in
            fixed.keywords.contains { cat.name.contains($0) }
        }
        return hits.sorted { $0.name.count < $1.name.count }.first?.id
    }

    /// 子类型在某源分类表里找精确匹配的分类 id：
    /// 优先父分类就是当前大类、且名称等于/包含子类型的分类
    /// （如电影下的「科幻片」），其次名称精确相等，再次名称包含且最短。
    private func matchedSubtypeID(for source: MediaSource,
                                  fixed: FixedCategory?,
                                  subtype: String?) -> String? {
        guard let subtype, !subtype.isEmpty else { return nil }
        let cats = categoriesByAPI[source.apiURL] ?? []
        let parentID = matchedCategoryID(for: source, fixed: fixed)
        let hits = cats.filter { $0.name.contains(subtype) }
        // 源站给了父级信息时只认当前大类下的子分类，
        // 避免把电影的「剧情」误配给电视剧-剧情；没有就走类型过滤兜底
        let hasParentInfo = cats.contains { !$0.parentID.isEmpty && $0.parentID != "0" }
        if hasParentInfo, let parentID {
            return hits.filter { $0.parentID == parentID }
                .sorted { $0.name.count < $1.name.count }.first?.id
        }
        if let exact = hits.first(where: { $0.name == subtype }) {
            return exact.id
        }
        // 无父级信息时只认「子类型/子类型片/子类型剧」这类名称，
        // 避免把无关分类误配进来
        let named = hits.filter {
            $0.name == subtype + "片" || $0.name == subtype + "剧"
                || $0.name.hasSuffix(subtype)
        }
        return named.sorted { $0.name.count < $1.name.count }.first?.id
    }

    /// 首页聚合：单源超时压到 10 秒、只试 2 轮，坏源不拖住整页
    private var homeClient: CMSClient {
        CMSClient(timeout: min(settings.requestTimeout, 10), maxAttempts: 2)
    }

    private func reload() async {
        generation += 1
        let current = generation
        let key = reloadKey
        guard !store.enabledSources.isEmpty else {
            items = []
            categoriesByAPI = [:]
            return
        }
        loading = true
        errorText = nil
        page = 1
        canLoadMore = true
        defer { if current == generation { loading = false } }
        // 并发请求全部启用源，谁先回来谁先上屏
        let client = homeClient
        let sources = sourcesToLoad
        // 选了固定分类时，先并发拉各源分类表做名称匹配（只拉一次并缓存）
        if selectedFixed != nil {
            let missing = sources.filter { categoriesByAPI[$0.apiURL] == nil }
            if !missing.isEmpty {
                await withTaskGroup(of: (String, [CategoryItem]).self) { group in
                    for src in missing {
                        group.addTask {
                            let categories = (try? await client.categories(source: src)) ?? []
                            return (src.apiURL, categories)
                        }
                    }
                    for await (api, cats) in group {
                        if !cats.isEmpty { categoriesByAPI[api] = cats }
                    }
                }
            }
        }
        let fixed = fixedCategories.first { $0.name == selectedFixed }
        let subtype = selectedSubtype
        let matchedIDs = sources.map { matchedCategoryID(for: $0, fixed: fixed) }
        let subtypeIDs = sources.map {
            matchedSubtypeID(for: $0, fixed: fixed, subtype: subtype)
        }
        var perSource: [[VideoItem]] = Array(repeating: [], count: sources.count)
        var firstError: String? = nil
        var shown: [VideoItem] = []   // 本次已上屏的内容
        var lastPublish = Date.distantPast
        await withTaskGroup(of: (Int, [VideoItem], String?).self) { group in
            for (index, src) in sources.enumerated() {
                let matchedID = matchedIDs[index]
                let subtypeID = subtypeIDs[index]
                group.addTask {
                    do {
                        let list = try await Self.fetchPage(
                            client: client, source: src, page: 1,
                            fixed: fixed, subtype: subtype,
                            matchedID: matchedID, subtypeID: subtypeID)
                        return (index, list, nil)
                    } catch {
                        return (index, [], "\(src.name)：\(error.localizedDescription)")
                    }
                }
            }
            for await (index, list, error) in group {
                guard current == generation else { continue }
                perSource[index] = list
                if firstError == nil { firstError = error }
                // 增量上屏节流：首批立即上屏，之后至多每 0.5 秒整表
                // 赋值一次，避免源逐个回来时反复整表重绘卡住滚动/首帧
                let now = Date()
                if items.isEmpty || now.timeIntervalSince(lastPublish) > 0.5 {
                    publish(perSource, into: &shown)
                    lastPublish = now
                }
            }
        }
        guard current == generation else { return }
        // 收尾：节流期间未上屏的源结果在这里补齐
        publish(perSource, into: &shown)
        loadedKey = key
        if items.isEmpty { errorText = firstError ?? "源站暂无数据" }
    }

    /// 「源站顺序」下已上屏的卡片保持原位，新结果只往后追加，避免加载中整表换位；
    /// 按名称/年份排序时整表重排
    private func publish(_ perSource: [[VideoItem]], into shown: inout [VideoItem]) {
        let merged = perSource.flatMap { $0 }.uniqued { $0.name }
        if settings.homeSort == .sourceOrder {
            var seen = Set(shown.map { $0.name })
            shown.append(contentsOf: arrangedForHome(merged.filter { seen.insert($0.name).inserted }))
        } else {
            shown = sortedItems(merged)
        }
        if !shown.isEmpty { items = shown }
    }

    private func loadMore() async {
        guard !loading else { return }
        loading = true
        let current = generation
        defer { if current == generation { loading = false } }
        page += 1
        let currentPage = page
        let client = homeClient
        let sources = sourcesToLoad
        let fixed = fixedCategories.first { $0.name == selectedFixed }
        let subtype = selectedSubtype
        let matchedIDs = sources.map { matchedCategoryID(for: $0, fixed: fixed) }
        let subtypeIDs = sources.map {
            matchedSubtypeID(for: $0, fixed: fixed, subtype: subtype)
        }
        var fetched: [VideoItem] = []
        var succeeded = 0
        await withTaskGroup(of: [VideoItem]?.self) { group in
            for (index, src) in sources.enumerated() {
                let matchedID = matchedIDs[index]
                let subtypeID = subtypeIDs[index]
                group.addTask {
                    try? await Self.fetchPage(
                        client: client, source: src, page: currentPage,
                        fixed: fixed, subtype: subtype,
                        matchedID: matchedID, subtypeID: subtypeID)
                }
            }
            for await list in group {
                guard let list else { continue }
                succeeded += 1
                fetched.append(contentsOf: list)
            }
        }
        // 加载期间切了分类或下拉刷新：整批丢弃，不能混进新列表
        guard current == generation else { return }
        var seen = Set(items.map { $0.name })
        let fresh = fetched.filter { seen.insert($0.name).inserted }
        items.append(contentsOf: settings.homeSort == .sourceOrder ? arrangedForHome(fresh) : fresh)
        if succeeded == 0 {
            page -= 1
        } else if fresh.isEmpty {
            canLoadMore = false
        }
    }

    /// 单源一页数据：子类型优先用源站子分类 id 精确拉取（按资源类型，
    /// 如电影-科幻只出科幻类型）；源站没有对应子分类时才用子类型词
    /// 关键词搜索兜底，且结果按 type_name / vod_class 类型字段过滤，
    /// 标题带关键词但类型不对的不展示。固定分类同理优先分类 id。
    private static func fetchPage(client: CMSClient, source: MediaSource,
                                  page: Int, fixed: FixedCategory?,
                                  subtype: String?,
                                  matchedID: String?,
                                  subtypeID: String?) async throws -> [VideoItem] {
        if let subtype {
            if let subtypeID {
                return try await client.latest(source: source,
                                               categoryID: subtypeID, page: page)
            }
            let hits = try await client.search(source: source, keyword: subtype, page: page)
            return hits.filter {
                $0.typeName.contains(subtype) || $0.className.contains(subtype)
            }
        }
        if let fixed {
            if let matchedID {
                return try await client.latest(source: source,
                                               categoryID: matchedID, page: page)
            }
            return try await client.search(source: source, keyword: fixed.name, page: page)
        }
        return try await client.latest(source: source, page: page)
    }

    private func sortedItems(_ list: [VideoItem]) -> [VideoItem] {
        switch settings.homeSort {
        case .sourceOrder: return list
        case .nameAZ: return list.sorted { $0.name < $1.name }
        case .yearDesc: return list.sorted { $0.year > $1.year }
        }
    }
}

// MARK: - 跨源聚合搜索

struct SearchView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore

    @State private var keyword = ""
    @State private var results: [VideoItem] = []
    @State private var searching = false
    @State private var report: [String] = []
    @State private var hasSearched = false
    @State private var searchGeneration = 0
    @FocusState private var searchFocused: Bool

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: tuning.v("searchPageSpacing")) {
                    searchBar
                        .offset(x: tuning.v("searchBarOffsetX"), y: tuning.v("searchBarOffsetY"))
                    if tuning.b("showSearchHistory"), !hasSearched, !store.searchHistory.isEmpty {
                        searchHistorySection
                            .offset(y: tuning.v("searchHistoryOffsetY"))
                    }
                    if store.enabledSources.isEmpty {
                        EmptyStateView(icon: "antenna.radiowaves.left.and.right",
                                       title: "还没有影视源",
                                       message: "先到「我的 → 源管理」添加接口，再回来搜索。")
                    } else if searching && results.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("正在 \(store.enabledSources.count) 个源中搜索…")
                                .font(.system(size: 14 * settings.fontScale))
                                .foregroundStyle(tuning.c("searchStatusColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 30)
                    } else if hasSearched && results.isEmpty {
                        EmptyStateView(icon: "magnifyingglass",
                                       title: "没有找到",
                                       message: report.isEmpty
                                           ? "换个关键词试试。"
                                           : report.joined(separator: "\n"))
                    } else {
                        if searching {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("还在搜索其余源…")
                                    .font(.system(size: 12 * settings.fontScale))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        if !report.isEmpty {
                            Text(report.joined(separator: " · "))
                                .font(.system(size: 12 * settings.fontScale))
                                .foregroundStyle(tuning.c("searchStatusColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                        }
                        VideoGrid(items: results)
                    }
                    DirectPlayView()
                }
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .dismissKeyboardOnTap()
        }
        .navigationTitle("搜索")
        .glassNavigationBar()
    }

    /// 搜索栏默认占满整行向右延长；聚焦（点击）后搜索按钮自动出现
    private var searchBar: some View {
        HStack(spacing: tuning.v("searchBarSpacing")) {
            HStack(spacing: tuning.v("searchBarInnerSpacing")) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(tuning.c("searchIconColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                TextField("搜片名、演员…", text: $keyword)
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .onSubmit { dismissKeyboard(); Task { await search() } }
                if !keyword.isEmpty {
                    Button {
                        keyword = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(tuning.c("searchClearIconColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, tuning.v("searchBarPadH"))
            .padding(.vertical, tuning.v("searchBarPadV"))
            .glassCard(interactive: true)

            if searchFocused {
                Button("搜索") {
                    dismissKeyboard()
                    Task { await search() }
                }
                .buttonStyle(GlassButtonStyle(prominent: true))
                .disabled(keyword.trimmingCharacters(in: .whitespaces).isEmpty || searching)
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.spring(response: tuning.d("searchSpringResponse"), dampingFraction: 0.85), value: searchFocused)
    }

    private var searchHistorySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("历史搜索")
                    .font(.system(size: tuning.v("searchHistoryTitleSize") * settings.fontScale,
                                  weight: tuning.weight("searchHistoryTitleWeight")))
                    .foregroundStyle(tuning.c("searchHistoryTitleColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                Spacer()
                Button("清空") { store.clearSearchHistory() }
                    .font(.system(size: 12 * settings.fontScale))
                    .foregroundStyle(tuning.c("searchStatusColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                    .buttonStyle(.plain)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: tuning.v("searchChipSpacing")) {
                    ForEach(store.searchHistory, id: \.self) { word in
                        Button(word) {
                            keyword = word
                            Task { await search() }
                        }
                        .font(.system(size: tuning.v("searchChipFontSize") * settings.fontScale))
                        .foregroundStyle(tuning.c("searchChipTextColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                        .padding(.horizontal, tuning.v("searchChipPadH"))
                        .padding(.vertical, tuning.v("searchChipPadV"))
                        .glassCard(interactive: true)
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func search() async {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.recordSearch(trimmed)
        searchGeneration += 1
        let generation = searchGeneration
        searching = true
        hasSearched = true
        results = []
        report = []
        defer {
            if generation == searchGeneration { searching = false }
        }

        let client = CMSClient(timeout: min(settings.searchTimeout, 12), maxAttempts: 2)
        let sources = store.enabledSources
        var succeeded: [Int: [VideoItem]] = [:]   // 源下标 → 结果
        var arrived: [[VideoItem]] = []
        // 并发跨源搜索
        await withTaskGroup(of: (Int, [VideoItem]?).self) { group in
            for (index, source) in sources.enumerated() {
                group.addTask {
                    let list = try? await client.search(source: source, keyword: trimmed)
                    return (index, list)
                }
            }
            for await (index, list) in group {
                guard let list else { continue }
                succeeded[index] = list
                arrived.append(list)
                // 增量上屏：先回来的源先显示，不等全部源
                let partial = merge(arrived)
                if !partial.isEmpty, generation == searchGeneration { results = partial }
            }
        }

        guard generation == searchGeneration else { return }
        var merged = merge(sources.indices.compactMap { succeeded[$0] })
        // 容错：结果太少（多半拼写有误，如「熊能出没」）时，
        // 用去字/换序变体跨源重试，补回本该命中的片
        if merged.count < 3 {
            let variants = FuzzySearch.variants(of: trimmed)
            if !variants.isEmpty {
                var extra: [[VideoItem]] = []
                await withTaskGroup(of: [VideoItem].self) { group in
                    for source in sources {
                        for variant in variants {
                            group.addTask {
                                (try? await client.search(source: source, keyword: variant)) ?? []
                            }
                        }
                    }
                    for await list in group { extra.append(list) }
                }
                guard generation == searchGeneration else { return }
                merged = merge([merged] + extra)
            }
        }
        // 按相关度排序：片名越贴近搜索词越靠前
        results = FuzzySearch.ranked(merged, query: trimmed, dedupe: settings.searchDedupe)
        report = sources.indices.map { index in
            succeeded[index].map { "\(sources[index].name) \($0.count) 条" } ?? "\(sources[index].name) 失败"
        }
    }

    private func merge(_ lists: [[VideoItem]]) -> [VideoItem] {
        let all = lists.flatMap { $0 }
        return settings.searchDedupe ? all.uniqued { $0.name + "|" + $0.year } : all
    }
}


// MARK: - 搜索容错（拼写错误也能找到）

/// 本地模糊匹配：变体重试（去一字/相邻换序）+ 相关度评分排序
/// （精确包含、子序列、编辑距离、共同字）。纯本地计算。
enum FuzzySearch {
    /// 容错变体：逐个去掉一个字（多打字，如「熊能出没」→「熊出没」），
    /// 再相邻两字换序（打反顺序）。最多 4 个（每个变体都要请求全部源）。
    static func variants(of query: String) -> [String] {
        let chars = Array(query)
        guard chars.count >= 3 else { return [] }
        var result: [String] = []
        for index in chars.indices {
            var copy = chars
            copy.remove(at: index)
            let variant = String(copy)
            if !result.contains(variant) { result.append(variant) }
        }
        for index in 0..<(chars.count - 1) {
            var copy = chars
            copy.swapAt(index, index + 1)
            let variant = String(copy)
            if variant != query, !result.contains(variant) { result.append(variant) }
        }
        return Array(result.prefix(4))
    }

    /// 按相关度排序并去重合并：同名（+同年份）不同源只保留一条，
    /// 优先保留信息更全（有海报/简介/线路多）的那条；出现源数越多
    /// 说明越热门，额外加权。分数相同保持原顺序（源顺序优先）。
    static func ranked(_ items: [VideoItem], query: String, dedupe: Bool) -> [VideoItem] {
        var best: [String: (offset: Int, item: VideoItem, count: Int)] = [:]
        var order: [String] = []
        for (offset, item) in items.enumerated() {
            // 关掉去重时按条目 id 区分（变体重试会带回重复条目，仍需合并）
            let key = dedupe ? normalized(item.name) + "|" + item.year : "\(item.id)"
            if let existing = best[key] {
                let richer = richness(item) > richness(existing.item)
                best[key] = (offset: existing.offset,
                             item: richer ? item : existing.item,
                             count: existing.count + 1)
            } else {
                best[key] = (offset, item, 1)
                order.append(key)
            }
        }
        return order.compactMap { best[$0] }
            .map { (offset: $0.offset, item: $0.item,
                    score: score(item: $0.item, query: query)
                        + Double(min($0.count - 1, 5)) * 2) }
            .sorted { $0.score != $1.score ? $0.score > $1.score : $0.offset < $1.offset }
            .map { $0.item }
    }

    private static func richness(_ item: VideoItem) -> Int {
        (item.posterURL.isEmpty ? 0 : 2) + (item.content.isEmpty ? 0 : 1)
            + (item.actor.isEmpty ? 0 : 1) + min(item.lines.count, 3)
    }

    /// 综合评分：标题权重最高，其次主演/导演、类型/年份命中；
    /// 拼音全拼与首字母、同音字（拼音相同）都算命中。
    static func score(item: VideoItem, query: String) -> Double {
        var value = score(name: item.name, query: query)
        let q = normalized(query)
        // 拼音容错：搜拼音/首字母（如 xcm）或同音错字（熊出没→雄出没）
        let namePinyin = pinyin(of: item.name)
        let queryPinyin = pinyin(of: query)
        if !queryPinyin.full.isEmpty {
            if namePinyin.full == queryPinyin.full { value = max(value, 88) }
            else if namePinyin.full.contains(queryPinyin.full) { value = max(value, 72) }
            else if namePinyin.initials == queryPinyin.full
                        || namePinyin.initials.hasPrefix(queryPinyin.full) {
                value = max(value, 66)
            }
        }
        // 字段加权：搜演员/导演/年份/类型也能把对的片顶上来
        if !q.isEmpty {
            if normalized(item.actor).contains(q) { value += 18 }
            if normalized(item.director).contains(q) { value += 14 }
            if item.year == query.trimmingCharacters(in: .whitespaces) { value += 12 }
            if normalized(item.typeName).contains(q)
                || normalized(item.className).contains(q) { value += 10 }
            if normalized(item.area).contains(q) { value += 5 }
        }
        // 有海报、年份新的略靠前（同分时的品质感排序）
        if !item.posterURL.isEmpty { value += 1 }
        if let year = Int(item.year), year >= 2020 { value += 1 }
        return value
    }

    /// 汉字转拼音（无声调）：全拼连写 + 首字母串。用系统 CFStringTransform，
    /// 纯本地、无词库依赖；同音字拼音相同，天然容错。
    static func pinyin(of text: String) -> (full: String, initials: String) {
        let mutable = NSMutableString(string: text)
        CFStringTransform(mutable, nil, kCFStringTransformToLatin, false)
        CFStringTransform(mutable, nil, kCFStringTransformStripDiacritics, false)
        let syllables = (mutable as String).lowercased()
            .split(whereSeparator: { !$0.isLetter })
            .map(String.init)
        return (syllables.joined(), syllables.compactMap { $0.first }.map(String.init).joined())
    }

    static func score(name: String, query: String) -> Double {
        let n = normalized(name)
        let q = normalized(query)
        guard !n.isEmpty, !q.isEmpty else { return 0 }
        if n == q { return 100 }
        if n.contains(q) { return 80 + Double(q.count) / Double(n.count) * 10 }
        if q.contains(n) { return 70 + Double(n.count) / Double(q.count) * 10 }
        var value = 0.0
        if isSubsequence(q, of: n) { value += 45 }
        if isSubsequence(n, of: q) { value += 40 }
        // 共同字占比（多重集交集）
        var pool = Array(n)
        var common = 0
        for ch in q {
            if let index = pool.firstIndex(of: ch) {
                pool.remove(at: index)
                common += 1
            }
        }
        value += Double(common) / Double(max(q.count, 1)) * 30
        // 编辑距离越小越贴近
        let distance = editDistance(Array(n), Array(q))
        value += max(0, 20 - Double(distance) * 6)
        return value
    }

    private static func normalized(_ text: String) -> String {
        text.lowercased().filter { !$0.isWhitespace && !$0.isPunctuation }
    }

    private static func isSubsequence(_ needle: String, of haystack: String) -> Bool {
        var iterator = haystack.makeIterator()
        for ch in needle {
            var found = false
            while let next = iterator.next() {
                if next == ch { found = true; break }
            }
            if !found { return false }
        }
        return true
    }

    private static func editDistance(_ a: [Character], _ b: [Character]) -> Int {
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1,
                                 current[j - 1] + 1,
                                 previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }
}

/// 首页滚动方向累计器：普通引用类型、无 @Published，
/// 逐帧写入不触发 SwiftUI 重绘（防滚动卡顿的关键）。
final class HomeScrollTracker: ObservableObject {
    var lastOffset: Double = 0
    var accumulated: Double = 0
}

extension View {
    /// 首页滚动位置监听（顶部方向式显隐 + 回顶按钮用）。
    /// iOS 18+ 用系统 onScrollGeometryChange 直接读 contentOffset，
    /// 可靠跟手；旧系统不监听（顶部保持显示、无回顶按钮）。
    /// 回调只写 HomeScrollTracker 并在状态翻转时更新 @State，
    /// 不逐帧重绘整表。方向累计与防抖见 handleHomeScroll。
    @ViewBuilder
    func homeScrollTracking(_ action: @escaping (Double) -> Void) -> some View {
        if #available(iOS 18.0, *) {
            self.onScrollGeometryChange(for: Double.self) { geometry in
                Double(geometry.contentOffset.y + geometry.contentInsets.top)
            } action: { _, scrolled in
                action(scrolled)
            }
        } else {
            self
        }
    }
}
