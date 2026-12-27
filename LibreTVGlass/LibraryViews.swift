import SwiftUI

// MARK: - 排列方式控件（列表/网格 + 排序，持久化在 SettingsStore）

struct LibraryArrangeBar: View {
    @EnvironmentObject private var settings: SettingsStore
    @Binding var layout: LibraryLayoutOption
    @Binding var sort: LibrarySortOption

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(LibraryLayoutOption.allCases) { option in
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            layout = option
                        }
                    } label: {
                        Image(systemName: option.icon)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(layout == option ? Color.white : Color.primary.opacity(0.65))
                            .frame(width: 38, height: 30)
                            .background(Capsule().fill(layout == option
                                                       ? AnyShapeStyle(settings.accent)
                                                       : AnyShapeStyle(Color.clear)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(option.label)
                }
            }
            .padding(3)
            .glassCard()
            Spacer()
            Menu {
                ForEach(LibrarySortOption.allCases) { option in
                    Button {
                        sort = option
                    } label: {
                        if sort == option {
                            Label(option.label, systemImage: "checkmark")
                        } else {
                            Text(option.label)
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.up.arrow.down")
                    Text(sort.label)
                }
                .font(.system(size: 13 * settings.fontScale, weight: .medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .glassCard(interactive: true)
            }
        }
    }
}

// MARK: - 收藏

struct FavoritesView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @State private var loadingItemID: String? = nil
    @State private var errorText: String? = nil
    @State private var detailItem: VideoItem? = nil
    @State private var playContext: PlayContext? = nil

    private var sortedFavorites: [FavoriteItem] {
        switch settings.favoritesSort {
        case .recent: return store.favorites.sorted { $0.addedAt > $1.addedAt }
        case .nameAZ: return store.favorites.sorted { $0.name < $1.name }
        }
    }

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if store.favorites.isEmpty {
                        EmptyStateView(icon: "heart",
                                       title: "还没有收藏",
                                       message: "在详情页或播放页点爱心，影片会出现在这里。")
                    } else {
                        LibraryArrangeBar(layout: $settings.favoritesLayout,
                                          sort: $settings.favoritesSort)
                        if settings.favoritesLayout == .grid {
                            gridContent
                        } else {
                            listContent
                        }
                    }
                    if let errorText {
                        Text(errorText)
                            .font(.system(size: 13))
                            .foregroundStyle(.red)
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("收藏")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $detailItem) { item in
            DetailView(item: item)
        }
        .fullScreenCover(item: $playContext) { ctx in
            PlayerView(context: ctx)
        }
    }

    /// 整体大框式：全部条目在一个大玻璃卡内，Divider 分隔
    private var listContent: some View {
        VStack(spacing: 0) {
            ForEach(Array(sortedFavorites.enumerated()), id: \.element.id) { index, favorite in
                if index > 0 {
                    Divider().padding(.leading, 86)
                }
                Button {
                    Task { await open(favorite) }
                } label: {
                    HStack(spacing: 12) {
                        PosterImage(urlString: favorite.posterURL, cornerRadius: 10)
                            .frame(width: 54)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(favorite.name)
                                .font(.system(size: 15.5 * settings.fontScale, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                            let subtitle = favoriteSubtitle(favorite)
                            if !subtitle.isEmpty {
                                Text(subtitle)
                                    .font(.system(size: 12.5 * settings.fontScale))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        Spacer()
                        if loadingItemID == favorite.id {
                            ProgressView()
                        } else {
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button(role: .destructive) {
                        store.removeFavorite(favorite)
                    } label: {
                        Label("取消收藏", systemImage: "heart.slash")
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .glassCard()
    }

    private var gridContent: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: CGFloat(settings.gridSpacing), alignment: .top),
                           count: max(2, min(settings.posterColumns, 5))),
            spacing: CGFloat(settings.gridSpacing) + 2
        ) {
            ForEach(sortedFavorites) { favorite in
                Button {
                    Task { await open(favorite) }
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        PosterImage(urlString: favorite.posterURL, cornerRadius: 0)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(favorite.name)
                                .font(.system(size: 13.5 * settings.fontScale, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                                .multilineTextAlignment(favorite.name.count <= 8 ? .center : .leading)
                                .frame(maxWidth: .infinity, alignment: favorite.name.count <= 8 ? .center : .leading)
                            let subtitle = favoriteSubtitle(favorite)
                            if !subtitle.isEmpty {
                                Text(subtitle)
                                    .font(.system(size: 11 * settings.fontScale))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 8)
                    }
                    .glassCard(interactive: true)
                    .clipShape(RoundedRectangle(cornerRadius: settings.radius, style: .continuous))
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button(role: .destructive) {
                        store.removeFavorite(favorite)
                    } label: {
                        Label("取消收藏", systemImage: "heart.slash")
                    }
                }
            }
        }
    }

    private func favoriteSubtitle(_ favorite: FavoriteItem) -> String {
        // 关闭「显示资源来源信息」时不显示源名
        let parts = [settings.showSourceBadge ? favorite.sourceName : "", favorite.remarks]
            .filter { !$0.isEmpty }
        return parts.joined(separator: " · ")
    }

    private func open(_ favorite: FavoriteItem) async {
        // 直达链接收藏：vodID 就是播放地址、没有对应源站，
        // 点击直接进播放器，不能按源站详情去拉（必然打不开）
        if favorite.sourceName == "直达链接"
            || favorite.vodID.hasPrefix("http://")
            || favorite.vodID.hasPrefix("https://") {
            let item = VideoItem(
                sourceID: favorite.sourceID, sourceName: favorite.sourceName,
                vodID: favorite.vodID, name: favorite.name,
                posterURL: favorite.posterURL, remarks: favorite.remarks,
                year: "", area: "", typeName: favorite.typeName ?? "",
                actor: "", director: "", content: "",
                lines: [PlayLine(name: "直达",
                                 episodes: [Episode(name: "播放", url: favorite.vodID)])]
            )
            errorText = nil
            playContext = PlayContext(item: item, line: item.lines[0], episodeIndex: 0)
            return
        }
        guard let source = store.source(by: favorite.sourceID) else {
            errorText = "该收藏的源已被删除，请重新添加源后再试。"
            return
        }
        loadingItemID = favorite.id
        errorText = nil
        defer { loadingItemID = nil }
        do {
            if let item = try await CMSClient().detail(source: source, vodID: favorite.vodID) {
                detailItem = item
            } else {
                errorText = "源站未返回该影片，可能已下架。"
            }
        } catch {
            errorText = "打开失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - 观看历史 / 继续观看

struct HistoryView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @State private var playContext: PlayContext? = nil
    @State private var showClearConfirm = false
    @State private var loadingEntryID: String? = nil

    private var sortedHistory: [HistoryItem] {
        switch settings.historySort {
        case .recent: return store.history.sorted { $0.updatedAt > $1.updatedAt }
        case .nameAZ: return store.history.sorted { $0.name < $1.name }
        }
    }

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if store.history.isEmpty {
                        EmptyStateView(icon: "clock.arrow.circlepath",
                                       title: "还没有观看记录",
                                       message: "看过的影片会出现在这里，点一下就能接着看。")
                    } else {
                        LibraryArrangeBar(layout: $settings.historyLayout,
                                          sort: $settings.historySort)
                        if settings.historyLayout == .grid {
                            gridContent
                        } else {
                            listContent
                        }
                        Button(role: .destructive) {
                            showClearConfirm = true
                        } label: {
                            Text("清空全部历史")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(GlassButtonStyle())
                        .padding(.top, 6)
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("历史")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("确定清空全部观看历史吗？", isPresented: $showClearConfirm,
                            titleVisibility: .visible) {
            Button("清空", role: .destructive) { store.clearHistory() }
            Button("取消", role: .cancel) {}
        }
        .fullScreenCover(item: $playContext) { ctx in
            PlayerView(context: ctx)
        }
    }

    /// 整体大框式：全部条目在一个大玻璃卡内，Divider 分隔
    private var listContent: some View {
        VStack(spacing: 0) {
            ForEach(Array(sortedHistory.enumerated()), id: \.element.id) { index, entry in
                if index > 0 {
                    Divider().padding(.leading, 86)
                }
                Button {
                    Task { await resume(entry) }
                } label: {
                    HStack(spacing: 12) {
                        PosterImage(urlString: entry.posterURL, cornerRadius: 10)
                            .frame(width: 54)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(entry.name)
                                .font(.system(size: 15.5 * settings.fontScale, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                            Text("\(entry.lineName) · \(entry.episodeName)")
                                .font(.system(size: 12.5 * settings.fontScale))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            if entry.progress > 0 {
                                HStack(spacing: 8) {
                                    ProgressView(value: entry.progress)
                                        .tint(settings.accent)
                                    Text(progressLabel(entry))
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        Spacer()
                        if loadingEntryID == entry.id {
                            ProgressView()
                        } else {
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(settings.accent)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button(role: .destructive) {
                        store.removeHistory(entry)
                    } label: {
                        Label("删除记录", systemImage: "trash")
                    }
                }
            }
        }
        .padding(.vertical, 4)
        .glassCard()
    }

    private var gridContent: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: CGFloat(settings.gridSpacing), alignment: .top),
                           count: max(2, min(settings.posterColumns, 5))),
            spacing: CGFloat(settings.gridSpacing) + 2
        ) {
            ForEach(sortedHistory) { entry in
                Button {
                    Task { await resume(entry) }
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        ZStack(alignment: .bottomLeading) {
                            PosterImage(urlString: entry.posterURL, cornerRadius: 0)
                            if entry.progress > 0 {
                                ProgressView(value: entry.progress)
                                    .tint(settings.accent)
                                    .padding(.horizontal, 8)
                                    .padding(.bottom, 6)
                            }
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.name)
                                .font(.system(size: 13.5 * settings.fontScale, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                                .multilineTextAlignment(entry.name.count <= 8 ? .center : .leading)
                                .frame(maxWidth: .infinity, alignment: entry.name.count <= 8 ? .center : .leading)
                            Text("\(entry.episodeName) · \(progressLabel(entry))")
                                .font(.system(size: 11 * settings.fontScale))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 8)
                    }
                    .glassCard(interactive: true)
                    .clipShape(RoundedRectangle(cornerRadius: settings.radius, style: .continuous))
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button(role: .destructive) {
                        store.removeHistory(entry)
                    } label: {
                        Label("删除记录", systemImage: "trash")
                    }
                }
            }
        }
    }

    private func progressLabel(_ entry: HistoryItem) -> String {
        let minutes = Int(entry.positionSeconds) / 60
        let seconds = Int(entry.positionSeconds) % 60
        return String(format: "看到 %d:%02d", minutes, seconds)
    }

    /// 历史续播：先按源 + 片 id 重新拉详情，拿到完整线路/剧集列表
    /// （能选集、连播、换线），定位到上次的线路与集；
    /// 拉不到（源已删/下架/直达链接）才退回单集续播。
    private func resume(_ entry: HistoryItem) async {
        guard loadingEntryID == nil else { return }
        loadingEntryID = entry.id
        defer { loadingEntryID = nil }
        if let source = store.source(by: entry.sourceID),
           let detailed = try? await CMSClient(timeout: settings.requestTimeout)
               .detail(source: source, vodID: entry.vodID),
           !detailed.lines.isEmpty {
            // 优先上次的线路，其次第一条有集数的线路
            let line = detailed.lines.first { $0.name == entry.lineName }
                ?? detailed.lines.first { !$0.episodes.isEmpty }
            if let line, !line.episodes.isEmpty {
                // 优先同集地址，其次同集名，最后第一集
                let index = line.episodes.firstIndex { $0.url == entry.episodeURL }
                    ?? line.episodes.firstIndex { $0.name == entry.episodeName }
                    ?? 0
                playContext = PlayContext(item: detailed, line: line,
                                          episodeIndex: index)
                return
            }
        }
        let item = VideoItem(
            sourceID: entry.sourceID, sourceName: entry.sourceName, vodID: entry.vodID,
            name: entry.name, posterURL: entry.posterURL, remarks: "", year: "", area: "",
            typeName: entry.typeName ?? "", actor: "", director: "", content: "",
            lines: [PlayLine(name: entry.lineName,
                             episodes: [Episode(name: entry.episodeName, url: entry.episodeURL)])]
        )
        playContext = PlayContext(item: item, line: item.lines[0], episodeIndex: 0)
    }
}
