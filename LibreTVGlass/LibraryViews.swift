import SwiftUI

// MARK: - 排列方式控件（列表/网格 + 排序，持久化在 SettingsStore）

struct LibraryArrangeBar: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    @Binding var layout: LibraryLayoutOption
    @Binding var sort: LibrarySortOption

    var body: some View {
        HStack(spacing: tuning.v("arrangeBarSpacing")) {
            HStack(spacing: tuning.v("arrangeInnerSpacing")) {
                ForEach(LibraryLayoutOption.allCases) { option in
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            layout = option
                        }
                    } label: {
                        Image(systemName: option.icon)
                            .font(.system(size: 14, weight: tuning.weight("arrangeIconWeight")))
                            .foregroundStyle(layout == option
                                             ? tuning.c("arrangeSelectedTextColor", fallback: Color.white)
                                             : tuning.c("arrangeTextColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.65)))
                            .frame(width: tuning.v("layoutButtonW"), height: tuning.v("layoutButtonH"))
                            .background(Capsule().fill(layout == option
                                                       ? AnyShapeStyle(tuning.c("arrangeSelectedBgColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                                                       : AnyShapeStyle(Color.clear)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(option.label)
                }
            }
            .padding(tuning.v("arrangeContainerPadding"))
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
                .foregroundStyle(tuning.c("sortButtonTextColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                .padding(.horizontal, tuning.v("sortButtonPadH"))
                .padding(.vertical, tuning.v("sortButtonPadV"))
                .glassCard(interactive: true)
            }
        }
    }
}

// MARK: - 收藏 / 历史共用的条目样式

/// 列表行：海报 + 标题 + 自定义说明 + 右侧附件
struct LibraryRow<Detail: View, Accessory: View>: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var title: String
    var posterURL: String
    @ViewBuilder var detail: Detail
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(spacing: tuning.v("libraryRowSpacing")) {
            PosterImage(urlString: posterURL, cornerRadius: 10)
                .frame(width: tuning.v("libraryPosterWidth"))
            VStack(alignment: .leading, spacing: tuning.v("libraryDetailSpacing")) {
                Text(title)
                    .font(.system(size: tuning.v("libraryTitleSize") * settings.fontScale,
                                  weight: tuning.weight("libraryTitleWeight")))
                    .foregroundStyle(tuning.c("libraryTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                    .lineLimit(2)
                detail
            }
            Spacer()
            accessory
        }
        .padding(.horizontal, tuning.v("libraryRowPadH"))
        .padding(.vertical, tuning.v("libraryRowPadV"))
        .contentShape(Rectangle())
    }
}

/// 网格卡片：海报（可叠进度条）+ 标题 + 说明
struct LibraryGridCard: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var title: String
    var posterURL: String
    var caption: String
    var progress: Double = 0

    var body: some View {
        let centered = title.count <= 8
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                PosterImage(urlString: posterURL, cornerRadius: 0)
                if progress > 0 && tuning.b("showLibraryProgress") {
                    ProgressView(value: progress)
                        .tint(tuning.c("libraryProgressColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                        .padding(.horizontal, 8)
                        .padding(.bottom, 6)
                }
            }
            VStack(alignment: .leading, spacing: tuning.v("libraryGridTextSpacing")) {
                Text(title)
                    .font(.system(size: tuning.v("libraryCardTitleSize") * settings.fontScale,
                                  weight: tuning.weight("libraryGridTitleWeight")))
                    .foregroundStyle(tuning.c("libraryGridTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                    .lineLimit(2)
                    .multilineTextAlignment(gridTextAlignment(centered: centered))
                    .frame(maxWidth: .infinity, alignment: gridFrameAlignment(centered: centered))
                if !caption.isEmpty {
                    Text(caption)
                        .font(.system(size: tuning.v("libraryCardSubSize") * settings.fontScale))
                        .foregroundStyle(tuning.c("libraryGridCaptionColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, tuning.v("libraryGridTextPadH"))
            .padding(.vertical, tuning.v("libraryGridTextPadV"))
        }
        .glassCard(interactive: true)
        .clipShape(RoundedRectangle(cornerRadius: settings.radius, style: .continuous))
    }

    private func gridTextAlignment(centered: Bool) -> TextAlignment {
        switch tuning.choice("libraryGridAlignmentMode") {
        case 1: return .leading
        case 2: return .center
        case 3: return .trailing
        default: return centered ? .center : .leading
        }
    }

    private func gridFrameAlignment(centered: Bool) -> Alignment {
        switch tuning.choice("libraryGridAlignmentMode") {
        case 1: return .leading
        case 2: return .center
        case 3: return .trailing
        default: return centered ? .center : .leading
        }
    }
}

// MARK: - 收藏

struct FavoritesView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    @State private var loadingItemID: String? = nil
    @State private var errorText: String? = nil
    @State private var detailItem: VideoItem? = nil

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
                VStack(alignment: .leading, spacing: tuning.v("libraryPageSpacing")) {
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
                            .foregroundStyle(tuning.c("dangerColor", fallback: .red))
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
                .offset(y: tuning.v("libraryContentOffsetY"))
            }
        }
        .navigationTitle("收藏")
        .glassNavigationBar()
        .navigationDestination(item: $detailItem) { item in
            DetailView(item: item)
        }
    }

    /// 整体大框式：全部条目在一个大玻璃卡内，Divider 分隔
    private var listContent: some View {
        VStack(spacing: 0) {
            ForEach(Array(sortedFavorites.enumerated()), id: \.element.id) { index, favorite in
                if index > 0 {
                    Divider().background(tuning.c("dividerColor", fallback: Color.clear)).padding(.leading, tuning.v("libraryDividerLeading"))
                }
                Button {
                    Task { await open(favorite) }
                } label: {
                    LibraryRow(title: favorite.name, posterURL: favorite.posterURL) {
                        let subtitle = favoriteSubtitle(favorite)
                        if !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.system(size: 12.5 * settings.fontScale))
                                .foregroundStyle(tuning.c("libraryDetailColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                                .lineLimit(1)
                        }
                    } accessory: {
                        if loadingItemID == favorite.id {
                            ProgressView()
                        } else {
                            if tuning.b("showLibraryChevron") {
                                Image(systemName: "chevron.right")
                                    .foregroundStyle(tuning.c("libraryChevronColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                            }
                        }
                    }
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
        LazyVGrid(columns: settings.posterGrid, spacing: CGFloat(settings.gridSpacing) + tuning.v("gridExtraSpacing")) {
            ForEach(sortedFavorites) { favorite in
                Button {
                    Task { await open(favorite) }
                } label: {
                    LibraryGridCard(title: favorite.name, posterURL: favorite.posterURL,
                                    caption: favoriteSubtitle(favorite))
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
        // 直达链接没有对应的源，直接用链接还原
        if favorite.sourceName == VideoItem.directSourceName {
            errorText = nil
            detailItem = VideoItem.direct(link: favorite.vodID, name: favorite.name)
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
    @EnvironmentObject private var tuning: TuningStore
    @State private var playContext: PlayContext? = nil
    @State private var loadingEntryID: String? = nil
    @State private var showClearConfirm = false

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
                VStack(alignment: .leading, spacing: tuning.v("libraryPageSpacing")) {
                    if store.history.isEmpty {
                        EmptyStateView(icon: "clock.arrow.circlepath",
                                       title: "还没有观看记录",
                                       message: "看过的影片会出现在这里，点一下就能接着看。")
                    } else {
                        LibraryArrangeBar(layout: $settings.historyLayout,
                                          sort: $settings.historySort)
                        // 清空入口紧跟排列选项之后、历史玻璃框上方
                        Button(role: .destructive) {
                            showClearConfirm = true
                        } label: {
                            Text("清空全部历史")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(GlassButtonStyle())
                        if settings.historyLayout == .grid {
                            gridContent
                        } else {
                            listContent
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
                .offset(y: tuning.v("libraryContentOffsetY"))
            }
        }
        .navigationTitle("历史")
        .glassNavigationBar()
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
                    Divider().background(tuning.c("dividerColor", fallback: Color.clear)).padding(.leading, tuning.v("libraryDividerLeading"))
                }
                Button {
                    resume(entry)
                } label: {
                    LibraryRow(title: entry.name, posterURL: entry.posterURL) {
                        Text("\(entry.lineName) · \(entry.episodeName)")
                            .font(.system(size: 12.5 * settings.fontScale))
                            .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
                            .lineLimit(1)
                        if entry.progress > 0 {
                            HStack(spacing: 8) {
                                ProgressView(value: entry.progress)
                                    .tint(tuning.c("libraryProgressColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                                Text(progressLabel(entry))
                                    .font(.system(size: 11))
                                    .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
                            }
                        }
                    } accessory: {
                        if loadingEntryID == entry.id {
                            ProgressView()
                        } else {
                            Image(systemName: "play.circle.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(tuning.c("libraryPlayIconColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                        }
                    }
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
        LazyVGrid(columns: settings.posterGrid, spacing: CGFloat(settings.gridSpacing) + tuning.v("gridExtraSpacing")) {
            ForEach(sortedHistory) { entry in
                Button {
                    resume(entry)
                } label: {
                    LibraryGridCard(title: entry.name, posterURL: entry.posterURL,
                                    caption: "\(entry.episodeName) · \(progressLabel(entry))",
                                    progress: entry.progress)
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

    /// 续播：先向源站补全整部片的线路选集（可选集、连播、换线）；
    /// 拿不到时退回只播记录里的这一集
    private func resume(_ entry: HistoryItem) {
        guard loadingEntryID == nil else { return }
        loadingEntryID = entry.id
        Task {
            defer { loadingEntryID = nil }
            if entry.sourceName != VideoItem.directSourceName,
               let source = store.source(by: entry.sourceID),
               let item = try? await CMSClient(timeout: 6, maxAttempts: 1)
                   .detail(source: source, vodID: entry.vodID),
               let found = item.locate(lineName: entry.lineName, episodeURL: entry.episodeURL) {
                playContext = PlayContext(item: item, line: found.line, episodeIndex: found.index)
                return
            }
            let item = VideoItem(
                sourceID: entry.sourceID, sourceName: entry.sourceName, vodID: entry.vodID,
                name: entry.name, posterURL: entry.posterURL,
                lines: [PlayLine(name: entry.lineName,
                                 episodes: [Episode(name: entry.episodeName, url: entry.episodeURL)])])
            playContext = PlayContext(item: item, line: item.lines[0], episodeIndex: 0)
        }
    }
}
