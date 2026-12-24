import SwiftUI

// MARK: - 首页：最新更新 + 分类浏览

struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore

    @State private var items: [VideoItem] = []
    @State private var categories: [CategoryItem] = []
    @State private var selectedCategory: String? = nil
    @State private var loading = false
    @State private var errorText: String? = nil
    @State private var page = 1
    @State private var canLoadMore = true
    @State private var loadedKey: String? = nil
    @State private var generation = 0

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    if store.enabledSources.isEmpty {
                        EmptyStateView(
                            icon: "antenna.radiowaves.left.and.right",
                            title: "还没有影视源",
                            message: "到「我的 → 源管理」添加你有权使用的 Apple CMS 接口，添加后这里会显示最新更新。"
                        )
                    } else {
                        if settings.showCategories, !categories.isEmpty {
                            categoryBar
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
                .padding(.bottom, 96)
            }
            .refreshable { await reload() }
        }
        .navigationTitle("LibreTV Glass")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    GuideView()
                } label: {
                    Image(systemName: "book")
                }
                .accessibilityLabel("使用说明")
            }
        }
        .task(id: reloadKey) {
            // 从详情页返回、切换标签时保留列表和翻页位置
            if loadedKey == reloadKey, !items.isEmpty { return }
            await reload()
        }
    }

    private var reloadKey: String {
        store.enabledSources.map { $0.id.uuidString + $0.apiURL }.joined()
            + "|\(settings.homeAggregateAll)|\(settings.homeSort)"
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("林间放映室")
                .font(.system(size: 28 * settings.fontScale, weight: .bold, design: .rounded))
            Text(store.enabledSources.isEmpty
                 ? "添加影视源后开始观看"
                 : "来自 \(store.enabledSources.count) 个源的最新更新")
                .font(.system(size: 13.5 * settings.fontScale))
                .foregroundStyle(.secondary)
        }
        .padding(.top, 4)
    }

    private var sourcesToLoad: [MediaSource] {
        settings.homeAggregateAll
            ? store.enabledSources
            : Array(store.enabledSources.prefix(1))
    }

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                categoryChip(id: nil, name: "最新")
                ForEach(categories) { category in
                    categoryChip(id: category.id, name: category.name)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func categoryChip(id: String?, name: String) -> some View {
        Button {
            selectedCategory = id
            items = []
            Task { await reload() }
        } label: {
            Text(name)
                .font(.system(size: 13.5 * settings.fontScale,
                              weight: selectedCategory == id ? .bold : .regular))
                .foregroundStyle(selectedCategory == id ? Color.white : Color.primary.opacity(0.8))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(selectedCategory == id
                                   ? AnyShapeStyle(settings.accent)
                                   : AnyShapeStyle(.ultraThinMaterial))
                )
                .overlay(Capsule().stroke(Color.white.opacity(0.4), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }

    private func reload() async {
        generation += 1
        let current = generation
        let key = reloadKey
        guard let source = store.enabledSources.first else {
            items = []
            categories = []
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
        let categoryID = selectedCategory
        if categories.isEmpty {
            Task {
                let fetched = (try? await client.categories(source: source)) ?? []
                await MainActor.run { if categories.isEmpty { categories = fetched } }
            }
        }
        var perSource: [[VideoItem]] = Array(repeating: [], count: sourcesToLoad.count)
        var firstError: String? = nil
        await withTaskGroup(of: (Int, [VideoItem], String?).self) { group in
            for (index, src) in sourcesToLoad.enumerated() {
                group.addTask {
                    do {
                        let list = try await client.latest(source: src,
                                                           categoryID: categoryID,
                                                           page: 1)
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
        let categoryID = selectedCategory
        let client = CMSClient(timeout: min(settings.requestTimeout, 10), maxAttempts: 2)
        let sources = sourcesToLoad
        var added = 0
        var seen = Set(items.map { $0.name })
        await withTaskGroup(of: [VideoItem].self) { group in
            for src in sources {
                group.addTask {
                    (try? await client.latest(source: src,
                                              categoryID: categoryID,
                                              page: currentPage)) ?? []
                }
            }
            for await list in group {
                guard current == generation else { continue }
                for item in list where !seen.contains(item.name) {
                    seen.insert(item.name)
                    items.append(item)
                    added += 1
                }
            }
        }
        if added == 0, current == generation { canLoadMore = false }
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

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    searchBar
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
                .padding(.bottom, 96)
            }
        }
        .navigationTitle("搜索")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜片名、演员…", text: $keyword)
                    .submitLabel(.search)
                    .onSubmit { Task { await search() } }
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

            Button("搜索") {
                Task { await search() }
            }
            .buttonStyle(GlassButtonStyle(prominent: true))
            .disabled(keyword.trimmingCharacters(in: .whitespaces).isEmpty || searching)
        }
    }

    private func search() async {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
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
