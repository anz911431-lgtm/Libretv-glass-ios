import SwiftUI

// MARK: - 首页固定分类

/// 首页固定分类：与源站分类按名称关键词匹配；
/// 匹配不到时用分类名跨源关键词搜索兜底。
/// 点细分类型后以细分词跨源关键词搜索（CMS 接口无题材参数，
/// 关键词搜索是唯一可靠的跨源实现，部分源站会匹配类型/演员字段）。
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

    @State private var items: [VideoItem] = []
    @State private var categoriesBySource: [UUID: [CategoryItem]] = [:]
    @State private var selectedFixed: String? = nil
    @State private var selectedSubtype: String? = nil
    @Namespace private var chipNamespace
    @State private var loading = false
    @State private var errorText: String? = nil
    @State private var page = 1
    @State private var canLoadMore = true
    @State private var loadedKey: String? = nil
    @State private var generation = 0
    @State private var headerVisible = true
    @State private var lastScrollOffset: CGFloat = 0
    @State private var guideTopic: String? = nil
    @State private var showGuide = false

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if store.enabledSources.isEmpty {
                        EmptyStateView(
                            icon: "antenna.radiowaves.left.and.right",
                            title: "还没有影视源",
                            message: "到「我的 → 源管理」添加你有权使用的 Apple CMS 接口，添加后这里会显示最新更新。"
                        )
                    } else {
                        if settings.showCategories {
                            categorySection
                        }
                        if selectedFixed == nil, !recommendedItems.isEmpty {
                            recommendationSection
                        }
                        if let errorText, items.isEmpty {
                            EmptyStateView(icon: "wifi.exclamationmark",
                                           title: "加载失败",
                                           message: errorText)
                        }
                        VideoGrid(items: items)
                        if loading {
                            HStack { Spacer(); ProgressView(); Spacer() }
                                .padding(.vertical, 10)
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
                .padding(.top, 58)
                .padding(.bottom, 24)
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: HomeScrollOffsetKey.self,
                            value: geo.frame(in: .named("homeScroll")).minY)
                    }
                )
            }
            .coordinateSpace(name: "homeScroll")
            .onPreferenceChange(HomeScrollOffsetKey.self) { offset in
                updateHeaderVisibility(offset: offset)
            }
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await reload() }
            // 顶部区域（标题 + 使用说明）：向下翻阅自动隐藏，上拉/回顶恢复
            VStack(spacing: 0) {
                homeHeader
                Spacer()
            }
            .opacity(headerVisible ? 1 : 0)
            .offset(y: headerVisible ? 0 : -70)
            .allowsHitTesting(headerVisible)
        }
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

    /// 顶部栏：标题 + 使用说明玻璃按钮（点开原生菜单选主题）
    private var homeHeader: some View {
        HStack(spacing: 12) {
            Text("LibreTV Glass")
                .font(.system(size: 19 * settings.fontScale, weight: .bold))
                .foregroundStyle(.primary)
            Spacer()
            Menu {
                ForEach(guideTopicTitles, id: \.self) { topic in
                    Button(topic) {
                        guideTopic = topic
                        showGuide = true
                    }
                }
                Divider()
                Button("全部说明") {
                    guideTopic = nil
                    showGuide = true
                }
            } label: {
                Image(systemName: "book")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(settings.accent)
                    .frame(width: 42, height: 42)
                    .liquidGlassCircle()
            }
            .accessibilityLabel("使用说明")
        }
        .padding(.horizontal, CGFloat(settings.pagePadding))
        .padding(.vertical, 8)
        .background(.ultraThinMaterial.opacity(0.55))
    }

    /// 向下翻阅隐藏顶部栏，上拉或回到顶部恢复，平滑过渡
    private func updateHeaderVisibility(offset: CGFloat) {
        let delta = offset - lastScrollOffset
        lastScrollOffset = offset
        let target: Bool
        if offset > -50 {
            target = true            // 接近顶部
        } else if delta < -10 {
            target = false           // 向下翻阅
        } else if delta > 10 {
            target = true            // 上拉回看
        } else {
            return
        }
        if target != headerVisible {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                headerVisible = target
            }
        }
    }

    // MARK: 智能推荐（纯本地：历史搜索 + 观看时长 + 收藏）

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

    private func recommendationScore(_ item: VideoItem) -> Double {
        var score = typeWeights[item.typeName] ?? 0
        // 历史搜索词命中片名/类型/演员/导演，越近搜的权重越高
        for (index, word) in store.searchHistory.enumerated() {
            let fields = [item.name, item.typeName, item.actor, item.director]
            if fields.contains(where: { $0.contains(word) }) {
                score += 3.0 / Double(index + 1)
            }
        }
        return score
    }

    private var recommendedItems: [VideoItem] {
        guard !store.history.isEmpty || !store.favorites.isEmpty
                || !store.searchHistory.isEmpty else { return [] }
        let watchedNames = Set(store.history.map { $0.name })
        return items
            .filter { !watchedNames.contains($0.name) }
            .map { (item: $0, score: recommendationScore($0)) }
            .filter { $0.score > 0 }
            .sorted { $0.score > $1.score }
            .prefix(8)
            .map { $0.item }
    }

    private var recommendationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles").foregroundStyle(settings.accent)
                Text("猜你喜欢")
                    .font(.system(size: 16 * settings.fontScale, weight: .bold))
                Text("根据你的观看与搜索")
                    .font(.system(size: 12 * settings.fontScale))
                    .foregroundStyle(.secondary)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(recommendedItems) { item in
                        NavigationLink(value: item) {
                            VideoCard(item: item)
                                .frame(width: 128)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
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
    private var categorySection: some View {
        categoryBar
    }

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                categoryChip(name: "最新", selected: selectedFixed == nil) {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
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
            Divider()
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
        withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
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
            .font(.system(size: 13.5 * settings.fontScale,
                          weight: selected ? .bold : .regular))
            .foregroundStyle(selected ? Color.white : Color.primary.opacity(0.8))
            .zIndex(1)
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            .background {
                if selected {
                    Capsule().fill(settings.accent)
                        .matchedGeometryEffect(id: "categoryHighlight",
                                               in: chipNamespace)
                } else {
                    Capsule().fill(.ultraThinMaterial)
                }
            }
            .overlay(Capsule().stroke(Color.white.opacity(0.4), lineWidth: 0.5))
            .scaleEffect(selected ? 1.04 : 1.0)
    }

    /// 按固定分类在某源的分类表里找匹配的源分类 id
    private func matchedCategoryID(for source: MediaSource,
                                   fixed: FixedCategory) -> String? {
        let cats = categoriesBySource[source.id] ?? []
        // 先精确/包含关键词匹配，避开「国产动漫」误配「动漫」大类等情况：
        // 优先名称最短的命中（更接近大类本身）
        let hits = cats.filter { cat in
            fixed.keywords.contains { cat.name.contains($0) }
        }
        return hits.sorted { $0.name.count < $1.name.count }.first?.id
    }

    private func reload() async {
        generation += 1
        let current = generation
        let key = reloadKey
        guard store.enabledSources.first != nil else {
            items = []
            categoriesBySource = [:]
            return
        }
        loading = true
        errorText = nil
        page = 1
        canLoadMore = true
        defer { if current == generation { loading = false } }
        // 首页聚合：并发请求全部启用源，谁先回来谁先上屏，
        // 单源超时压到 10 秒、只试 2 轮，坏源不再拖住整页（16 个源串行曾要等几分钟）
        let client = CMSClient(timeout: min(settings.requestTimeout, 10), maxAttempts: 2)
        let sourcesToLoad = self.sourcesToLoad
        // 选了固定分类时，先并发拉各源分类表做名称匹配（只拉一次并缓存）
        if selectedFixed != nil {
            let missing = sourcesToLoad.filter { categoriesBySource[$0.id] == nil }
            if !missing.isEmpty {
                await withTaskGroup(of: (UUID, [CategoryItem]).self) { group in
                    for src in missing {
                        group.addTask {
                            (src.id, (try? await client.categories(source: src)) ?? [])
                        }
                    }
                    for await (id, cats) in group {
                        if !cats.isEmpty { categoriesBySource[id] = cats }
                    }
                }
            }
        }
        let fixed = fixedCategories.first { $0.name == selectedFixed }
        let subtype = selectedSubtype
        let matchedIDs: [UUID: String?] = Dictionary(
            uniqueKeysWithValues: sourcesToLoad.map { src in
                (src.id, fixed.flatMap { matchedCategoryID(for: src, fixed: $0) })
            })
        var perSource: [[VideoItem]] = Array(repeating: [], count: sourcesToLoad.count)
        var firstError: String? = nil
        await withTaskGroup(of: (Int, [VideoItem], String?).self) { group in
            for (index, src) in sourcesToLoad.enumerated() {
                group.addTask {
                    do {
                        let list = try await Self.fetchPage(
                            client: client, source: src, page: 1,
                            fixed: fixed, subtype: subtype,
                            matchedID: matchedIDs[src.id] ?? nil)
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
                // 增量上屏：按源的原始顺序合并已回来的结果，同名去重
                var merged: [VideoItem] = []
                var seen = Set<String>()
                for part in perSource {
                    for item in part where !seen.contains(item.name) {
                        seen.insert(item.name)
                        merged.append(item)
                    }
                }
                if !merged.isEmpty { items = sortedItems(merged) }
            }
        }
        guard current == generation else { return }
        if settings.homeSort == .sourceOrder, !items.isEmpty {
            withAnimation(.easeInOut(duration: 0.3)) {
                items = diversified(items)
            }
        }
        loadedKey = key
        if items.isEmpty { errorText = firstError ?? "源站暂无数据" }
    }

    private func loadMore() async {
        guard !loading else { return }
        loading = true
        let current = generation
        defer { if current == generation { loading = false } }
        page += 1
        let currentPage = page
        let client = CMSClient(timeout: min(settings.requestTimeout, 10), maxAttempts: 2)
        let sources = sourcesToLoad
        let fixed = fixedCategories.first { $0.name == selectedFixed }
        let subtype = selectedSubtype
        let matchedIDs: [UUID: String?] = Dictionary(
            uniqueKeysWithValues: sources.map { src in
                (src.id, fixed.flatMap { matchedCategoryID(for: src, fixed: $0) })
            })
        var added = 0
        var succeeded = 0
        var seen = Set(items.map { $0.name })
        await withTaskGroup(of: [VideoItem]?.self) { group in
            for src in sources {
                group.addTask {
                    (try? await Self.fetchPage(
                        client: client, source: src, page: currentPage,
                        fixed: fixed, subtype: subtype,
                        matchedID: matchedIDs[src.id] ?? nil))
                }
            }
            var fresh: [VideoItem] = []
            for await result in group {
                guard current == generation, let list = result else { continue }
                succeeded += 1
                for item in list where !seen.contains(item.name) {
                    seen.insert(item.name)
                    fresh.append(item)
                    added += 1
                }
            }
            items.append(contentsOf: settings.homeSort == .sourceOrder
                         ? diversified(fresh) : fresh)
        }
        guard current == generation else { return }
        if succeeded == 0 {
            page -= 1
        } else if added == 0 {
            canLoadMore = false
        }
    }

    /// 单源一页数据：细分类型走关键词搜索；固定分类优先用匹配到的源分类，
    /// 匹配不到用分类名关键词搜索兜底；未选分类走最新更新。
    private static func fetchPage(client: CMSClient, source: MediaSource,
                                  page: Int, fixed: FixedCategory?,
                                  subtype: String?,
                                  matchedID: String?) async throws -> [VideoItem] {
        if let subtype {
            return try await client.search(source: source, keyword: subtype, page: page)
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
                VStack(alignment: .leading, spacing: 16) {
                    searchBar
                    if !hasSearched, !store.searchHistory.isEmpty {
                        searchHistorySection
                    }
                    if store.enabledSources.isEmpty {
                        EmptyStateView(icon: "antenna.radiowaves.left.and.right",
                                       title: "还没有影视源",
                                       message: "先到「我的 → 源管理」添加接口，再回来搜索。")
                    } else if searching {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("正在 \(store.enabledSources.count) 个源中搜索…")
                                .font(.system(size: 14 * settings.fontScale))
                                .foregroundStyle(.secondary)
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
                        if !report.isEmpty {
                            Text(report.joined(separator: " · "))
                                .font(.system(size: 12 * settings.fontScale))
                                .foregroundStyle(.secondary)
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
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// 搜索栏默认占满整行向右延长；聚焦（点击）后搜索按钮自动出现
    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜片名、演员…", text: $keyword)
                    .focused($searchFocused)
                    .submitLabel(.search)
                    .onSubmit { dismissKeyboard(); Task { await search() } }
                if !keyword.isEmpty {
                    Button {
                        keyword = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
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
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: searchFocused)
    }

    private var searchHistorySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("历史搜索")
                    .font(.system(size: 13 * settings.fontScale, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("清空") { store.clearSearchHistory() }
                    .font(.system(size: 12 * settings.fontScale))
                    .foregroundStyle(.secondary)
                    .buttonStyle(.plain)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.searchHistory, id: \.self) { word in
                        Button(word) {
                            keyword = word
                            Task { await search() }
                        }
                        .font(.system(size: 13 * settings.fontScale))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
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
        // 并发跨源搜索
        let outcomes = await withTaskGroup(of: (UUID, [VideoItem], String?).self) { group in
            for source in sources {
                group.addTask {
                    do {
                        let list = try await client.search(source: source, keyword: trimmed)
                        return (source.id, list, nil)
                    } catch {
                        return (source.id, [], error.localizedDescription)
                    }
                }
            }
            var collected: [(UUID, [VideoItem], String?)] = []
            for await outcome in group {
                collected.append(outcome)
                // 增量上屏：先回来的源先显示，不等全部源
                var partial: [VideoItem] = []
                var partialSeen = Set<String>()
                for entry in collected {
                    for item in entry.1 {
                        let key = item.name + "|" + item.year
                        if !settings.searchDedupe || !partialSeen.contains(key) {
                            partialSeen.insert(key)
                            partial.append(item)
                        }
                    }
                }
                if !partial.isEmpty, generation == searchGeneration { results = partial }
            }
            return collected
        }

        guard generation == searchGeneration else { return }
        var merged: [VideoItem] = []
        var seen = Set<String>()
        var lines: [String] = []
        // 保持源的原始顺序展示报告
        for source in sources {
            guard let outcome = outcomes.first(where: { $0.0 == source.id }) else { continue }
            if let error = outcome.2 {
                lines.append("\(source.name) 失败")
                _ = error
            } else {
                lines.append("\(source.name) \(outcome.1.count) 条")
                for item in outcome.1 {
                    let key = item.name + "|" + item.year
                    if !settings.searchDedupe || !seen.contains(key) {
                        seen.insert(key)
                        merged.append(item)
                    }
                }
            }
        }
        results = merged
        report = lines
    }
}


/// 首页滚动偏移（顶部栏自动隐藏用）
private struct HomeScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
