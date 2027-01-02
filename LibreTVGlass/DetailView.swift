import SwiftUI

struct DetailView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore

    @State var item: VideoItem
    @State private var selectedLineIndex = 0
    @State private var loadingDetail = false
    @State private var playContext: PlayContext? = nil
    @State private var episodesReversed = false

    private var selectedLine: PlayLine? {
        item.lines.indices.contains(selectedLineIndex) ? item.lines[selectedLineIndex] : item.lines.first
    }

    /// 可播线路（网页播放页线路不展示，保留自动跳过逻辑）；
    /// 全部为网页页时退回展示全部但置灰不可选
    private var playableLines: [(index: Int, line: PlayLine)] {
        item.lines.enumerated()
            .filter { !PlaybackURLClassifier.isWebPageLine($0.element) }
            .map { (index: $0.offset, line: $0.element) }
    }

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: tuning.v("detailSpacing")) {
                    headerSection
                    VStack(alignment: .leading, spacing: tuning.v("detailSpacing")) {
                        if item.lines.count > 1 {
                            linePicker
                        }
                        // 简介紧跟播放线路，选集放最下方
                        if tuning.b("showDetailIntro"), !item.content.isEmpty {
                            introSection
                        }
                        episodeSection
                    }
                    .padding(.horizontal, tuning.v("detailPadding"))
                    .offset(x: tuning.v("detailContentOffsetX"), y: tuning.v("detailContentOffsetY"))
                }
                .padding(.bottom, tuning.v("detailBottomPadding"))
            }
            .ignoresSafeArea(edges: .top)
        }
        // 标题只在内容里出现一次，导航栏不重复；顶部透明，
        // 系统返回按钮（iOS 26 玻璃圆形）浮在头图上，侧滑返回保留
        .navigationTitle("")
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await refreshDetailIfNeeded()
            selectFirstPlayableLineIfNeeded()
            await probeHostsIfNeeded()
        }
        .fullScreenCover(item: $playContext) { ctx in
            PlayerView(context: ctx)
        }
    }

    /// 最近看过的那一集（历史按时间倒序）
    private var resumeTarget: (line: PlayLine, index: Int)? {
        guard let entry = store.history.first(where: {
            $0.sourceID == item.sourceID && $0.vodID == item.vodID
        }) else { return nil }
        return item.locate(lineName: entry.lineName, episodeURL: entry.episodeURL)
    }

    // MARK: 头图 + 标题区

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: tuning.v("detailHeaderSpacing")) {
            if tuning.b("showDetailPoster") {
                // 头图：单张海报铺满头图区适度拉伸填充，整张海报
                // 完整可见、不裁切；高度 detailPosterWidth×3.4
                // （默认 118×3.4≈401pt，屏宽 393–440 时宽高比约
                // 0.98–1.10，接近正方形，竖版海报横向拉伸克制），
                // 向下渐隐融入自然背景
                headerPoster
                    .frame(maxWidth: .infinity)
                    .frame(height: tuning.v("detailPosterWidth") * 3.6)
                    .offset(x: tuning.v("detailPosterOffsetX"), y: tuning.v("detailPosterOffsetY"))
            } else {
                Color.clear.frame(height: 60)
            }
            VStack(alignment: .leading, spacing: tuning.v("detailTextSpacing")) {
                Text(item.name)
                    .font(.system(size: tuning.v("detailTitleSize") * settings.fontScale,
                                  weight: tuning.weight("detailTitleWeight"),
                                  design: tuning.fontDesign("detailTitleDesign")))
                    .tracking(tuning.v("detailTitleTracking"))
                    .multilineTextAlignment(tuning.textAlignment("detailTitleAlignment"))
                    .foregroundStyle(tuning.c("detailTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.system(size: tuning.v("detailMetaSize") * settings.fontScale))
                        .lineSpacing(tuning.v("detailMetaLineSpacing"))
                        .foregroundStyle(tuning.c("detailMetaColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                        .lineLimit(1)
                }
                if !item.actor.isEmpty {
                    Text("主演  " + actorLine)
                        .font(.system(size: tuning.v("detailSubMetaSize") * settings.fontScale))
                        .foregroundStyle(tuning.c("detailSubMetaColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                if !subMetaLine.isEmpty {
                    Text(subMetaLine)
                        .font(.system(size: tuning.v("detailSubMetaSize") * settings.fontScale))
                        .foregroundStyle(tuning.c("detailSubMetaColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                        .lineLimit(1)
                }
                HStack(spacing: tuning.v("detailActionSpacing")) {
                    Button {
                        if let resume = resumeTarget {
                            playContext = PlayContext(item: item, line: resume.line, episodeIndex: resume.index)
                        } else if let line = selectedLine, !line.episodes.isEmpty {
                            playContext = PlayContext(item: item, line: line, episodeIndex: 0)
                        }
                    } label: {
                        Label(resumeTarget.map { "续看 " + $0.line.episodes[$0.index].name } ?? "播放",
                              systemImage: "play.fill")
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                    .disabled(selectedLine == nil)

                    Button {
                        store.toggleFavorite(item)
                    } label: {
                        Image(systemName: store.isFavorite(item) ? "heart.fill" : "heart")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(tuning.c("accentColor", fallback: settings.accent))
                            .frame(width: 46, height: 46)
                            .liquidGlassCircle()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(store.isFavorite(item) ? "取消收藏" : "收藏")
                }
                .padding(.top, tuning.v("detailActionTopPadding"))
            }
            .padding(.horizontal, tuning.v("detailPadding"))
        }
    }

    /// 头图海报：单张海报拉伸填充整个头图区（resizable 不加
    /// aspectRatio 即按帧拉伸），整张完整可见、不裁任何部分；
    /// 仅底部约 18% 渐隐融入自然背景
    private var headerPoster: some View {
        GeometryReader { geo in
        AsyncImage(url: URL(string: item.posterURL)) { phase in
            switch phase {
            case .success(let image):
                image.resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height,
                           alignment: .top)
            case .failure:
                headerPlaceholder
            case .empty:
                ZStack {
                    tuning.c("posterLoadingBgColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.06))
                    ProgressView()
                }
            @unknown default:
                headerPlaceholder
            }
        }
        .mask(
            LinearGradient(
                stops: [.init(color: .black, location: 0),
                        .init(color: .black, location: 0.68),
                        .init(color: .black.opacity(0), location: 1)],
                startPoint: .top, endPoint: .bottom)
        )
        .clipped()
        }
    }

    private var headerPlaceholder: some View {
        LinearGradient(
            colors: [tuning.c("posterPlaceholderStartColor", fallback: Color(red: 0.75, green: 0.85, blue: 0.72)),
                     tuning.c("posterPlaceholderEndColor", fallback: Color(red: 0.55, green: 0.72, blue: 0.62))],
            startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 主演一行：源站逗号分隔改「 / 」分隔，超长截断
    private var actorLine: String {
        item.actor
            .components(separatedBy: CharacterSet(charactersIn: ",，、/"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " / ")
    }

    /// 导演与来源低调合并一行（来源受原开关控制）
    private var subMetaLine: String {
        var parts: [String] = []
        if !item.director.isEmpty { parts.append("导演  \(item.director)") }
        if settings.showSourceBadge && tuning.b("showDetailSource") {
            parts.append("来源  \(item.sourceName)")
        }
        return parts.joined(separator: "   ")
    }

    // MARK: 播放线路（人话命名）

    private var linePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: tuning.v("segmentedSpacing")) {
                if playableLines.isEmpty {
                    // 全部是网页播放页：置灰展示、不可选
                    ForEach(Array(item.lines.enumerated()), id: \.offset) { index, _ in
                        lineCapsule(title: lineDisplayName(index), selected: false, enabled: false) {}
                    }
                } else {
                    ForEach(Array(playableLines.enumerated()), id: \.offset) { order, entry in
                        lineCapsule(title: lineDisplayName(order),
                                    selected: selectedLineIndex == entry.index,
                                    enabled: true) {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                                selectedLineIndex = entry.index
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func lineDisplayName(_ order: Int) -> String {
        let numerals = ["一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
        return order < numerals.count ? "线路\(numerals[order])" : "线路\(order + 1)"
    }

    private func lineCapsule(title: String, selected: Bool, enabled: Bool,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: tuning.v("segmentedFontSize") * settings.fontScale,
                              weight: selected ? tuning.weight("segmentedSelectedWeight")
                                               : tuning.weight("segmentedWeight")))
                .foregroundStyle(selected
                                 ? tuning.c("segmentedSelectedTextColor", fallback: Color.white)
                                 : tuning.c("segmentedTextColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.75)))
                .padding(.horizontal, tuning.v("segmentedPadH") + 4)
                .padding(.vertical, tuning.v("segmentedPadV") + 2)
                .background(
                    Capsule().fill(selected
                                   ? AnyShapeStyle(tuning.c("segmentedSelectedBgColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                                   : AnyShapeStyle(.ultraThinMaterial))
                )
                .overlay(Capsule().stroke(
                    tuning.b("showSegmentedStroke")
                        ? tuning.c("segmentedStrokeColor", fallback: Color.white.opacity(0.40))
                        : Color.clear,
                    lineWidth: tuning.v("segmentedStrokeWidth")))
                .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    // MARK: 选集（紧凑胶囊网格）

    private var episodeSection: some View {
        VStack(alignment: .leading, spacing: tuning.v("episodeSectionSpacing")) {
            HStack {
                SectionTitle(text: "选集")
                if loadingDetail {
                    ProgressView().scaleEffect(0.8)
                }
                Spacer()
                if let line = selectedLine {
                    Text("共 \(line.episodes.count) 集")
                        .font(.system(size: tuning.v("detailSubMetaSize") * settings.fontScale))
                        .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
                }
                if let line = selectedLine, line.episodes.count > 1 {
                    Button(episodesReversed ? "倒序 ↓" : "正序 ↑") {
                        episodesReversed.toggle()
                    }
                    .font(.system(size: tuning.v("detailSubMetaSize") * settings.fontScale))
                    .foregroundStyle(tuning.c("accentColor", fallback: settings.accent))
                    .buttonStyle(.plain)
                }
            }
            if let line = selectedLine, !line.episodes.isEmpty {
                let resume = resumeTarget   // 查历史较贵，整个网格只算一次
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8),
                                         count: max(2, min(settings.episodeColumns, 6))),
                          spacing: 8) {
                    ForEach(orderedEpisodes(line), id: \.offset) { index, episode in
                        episodeCapsule(line: line, index: index, episode: episode,
                                       isResume: resume?.line.name == line.name && resume?.index == index)
                    }
                }
            } else {
                EmptyStateView(icon: "play.slash",
                               title: "暂无播放地址",
                               message: "该源未返回可播放的选集信息，换个源或稍后再试。")
                if !loadingDetail {
                    Button("重新加载") {
                        Task { await refreshDetailIfNeeded() }
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func orderedEpisodes(_ line: PlayLine) -> [(offset: Int, element: Episode)] {
        let list = Array(line.episodes.enumerated())
        return episodesReversed ? Array(list.reversed()) : list
    }

    private func episodeCapsule(line: PlayLine, index: Int, episode: Episode,
                                isResume: Bool) -> some View {
        let history = store.historyEntry(for: episode.url)
        let watched = history != nil
        return Button {
            playContext = PlayContext(item: item, line: line, episodeIndex: index)
        } label: {
            Text(episode.name)
                .font(.system(size: tuning.v("episodeFontSize") * settings.fontScale,
                              weight: isResume ? .semibold : tuning.weight("episodeWeight")))
                .foregroundStyle(isResume
                                 ? Color.white
                                 : tuning.c("episodeTextColor", fallback: tuning.c("primaryTextColor", fallback: .primary))
                                    .opacity(watched ? 0.55 : 1))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity,
                       minHeight: max(tuning.v("episodeCellMinHeight") - 8, 32))
                .background(
                    Capsule().fill(isResume
                                   ? AnyShapeStyle(tuning.c("accentColor", fallback: settings.accent))
                                   : (tuning.hasColorOverride("episodeCellBgColor")
                                      ? AnyShapeStyle(tuning.c("episodeCellBgColor", fallback: Color.clear))
                                      : AnyShapeStyle(.ultraThinMaterial)))
                )
                .overlay(alignment: .topTrailing) {
                    // 看过小点 / 网页页橙点
                    if PlaybackURLClassifier.isWebPage(episode.url) {
                        Circle()
                            .fill(tuning.c("warningColor", fallback: Color.orange))
                            .frame(width: 6, height: 6)
                            .padding(5)
                    } else if watched && !isResume {
                        Circle()
                            .fill(tuning.c("accentColor", fallback: settings.accent).opacity(0.7))
                            .frame(width: 6, height: 6)
                            .padding(5)
                    }
                }
                .overlay(alignment: .bottom) {
                    if tuning.b("showEpisodeProgress"),
                       let entry = history,
                       entry.progress > 0.02, entry.progress < 0.98 {
                        GeometryReader { geo in
                            Capsule()
                                .fill(tuning.c("episodeProgressColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                                .frame(width: geo.size.width * entry.progress, height: 3)
                        }
                        .frame(height: 3)
                        .padding(.horizontal, 10)
                        .padding(.bottom, 4)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: 简介（不套框）

    private var introSection: some View {
        VStack(alignment: .leading, spacing: tuning.v("introSpacing")) {
            SectionTitle(text: "简介")
            Text(item.content)
                .font(.system(size: tuning.v("introFontSize") * settings.fontScale))
                .tracking(tuning.v("introTracking"))
                .foregroundStyle(tuning.c("detailIntroColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.85)))
                .lineSpacing(tuning.v("introLineSpacing"))
                .multilineTextAlignment(tuning.textAlignment("introAlignment"))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 当前选中的是网页播放页线路时，默认切到第一条可播线路
    private func selectFirstPlayableLineIfNeeded() {
        guard let current = selectedLine,
              PlaybackURLClassifier.isWebPageLine(current),
              let index = item.lines.firstIndex(where: {
                  !PlaybackURLClassifier.isWebPageLine($0)
              }) else { return }
        selectedLineIndex = index
    }

    /// 打开详情时探测播放列表，收集分片/密钥 CDN 域名供小火箭分流规则
    /// （用首个可播集，跳过网页播放页地址）
    private func probeHostsIfNeeded() async {
        guard settings.probePlaylist, let episode = item.firstPlayableEpisode else { return }
        let result = await PlaylistProbe.probe(urlString: episode.url)
        store.addDiscoveredHosts(result.hosts)
    }

    /// 列表接口有时不带选集，进详情时按 id 补拉一次
    private func refreshDetailIfNeeded() async {
        guard item.lines.isEmpty, let source = store.source(by: item.sourceID) else { return }
        loadingDetail = true
        defer { loadingDetail = false }
        if let detailed = try? await CMSClient(timeout: settings.requestTimeout).detail(source: source, vodID: item.vodID),
           !detailed.lines.isEmpty {
            item = detailed
        }
    }
}
