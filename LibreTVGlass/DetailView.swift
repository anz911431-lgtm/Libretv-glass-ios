import SwiftUI

struct DetailView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore

    @State var item: VideoItem
    @State private var selectedLineIndex = 0
    @State private var loadingDetail = false
    @State private var playContext: PlayContext? = nil

    private var selectedLine: PlayLine? {
        item.lines.indices.contains(selectedLineIndex) ? item.lines[selectedLineIndex] : item.lines.first
    }

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: tuning.v("detailSpacing")) {
                    headerCard
                    if item.lines.count > 1 {
                        linePicker
                    }
                    // 简介紧跟播放线路，选集放最下方
                    if !item.content.isEmpty {
                        introCard
                    }
                    episodeSection
                }
                .padding(tuning.v("detailPadding"))
                .padding(.bottom, tuning.v("detailBottomPadding"))
            }
        }
        .navigationTitle(item.name)
        .glassNavigationBar()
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

    private var headerCard: some View {
        HStack(alignment: .top, spacing: tuning.v("detailHeaderSpacing")) {
            PosterImage(urlString: item.posterURL, cornerRadius: settings.radius * tuning.v("detailPosterRadiusFactor"))
                .frame(width: tuning.v("detailPosterWidth"))
            VStack(alignment: .leading, spacing: tuning.v("detailTextSpacing")) {
                Text(item.name)
                    .font(.system(size: tuning.v("detailTitleSize") * settings.fontScale, weight: .bold, design: .rounded))
                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.system(size: tuning.v("detailMetaSize") * settings.fontScale))
                        .foregroundStyle(.secondary)
                }
                if !item.actor.isEmpty {
                    Text("主演：\(item.actor)")
                        .font(.system(size: tuning.v("detailSubMetaSize") * settings.fontScale))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                if !item.director.isEmpty {
                    Text("导演：\(item.director)")
                        .font(.system(size: tuning.v("detailSubMetaSize") * settings.fontScale))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if settings.showSourceBadge {
                    Text("来源：\(item.sourceName)")
                        .font(.system(size: tuning.v("detailSourceSize") * settings.fontScale))
                        .foregroundStyle(settings.accent)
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
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                    .disabled(selectedLine == nil)

                    Button {
                        store.toggleFavorite(item)
                    } label: {
                        Image(systemName: store.isFavorite(item) ? "heart.fill" : "heart")
                    }
                    .buttonStyle(GlassButtonStyle())
                }
                .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(tuning.v("detailCardPadding"))
        .glassCard()
    }

    private var linePicker: some View {
        VStack(alignment: .leading, spacing: tuning.v("lineSectionSpacing")) {
            SectionTitle(text: "播放线路")
            ScrollView(.horizontal, showsIndicators: false) {
                GlassSegmented(
                    options: item.lines.enumerated().map { index, line in
                        (value: index,
                         label: PlaybackURLClassifier.isWebPageLine(line)
                             ? "\(line.name)（网页页）" : line.name)
                    },
                    selection: $selectedLineIndex
                )
            }
            let webLines = item.lines.filter { PlaybackURLClassifier.isWebPageLine($0) }
            if !webLines.isEmpty {
                Text("标「网页页」的线路是网页播放页地址（如 /share/ 类），App 内播不了，播放时会自动跳过换其他线路。")
                    .font(.system(size: tuning.v("detailSourceSize") * settings.fontScale))
                    .foregroundStyle(.secondary)
            }
        }
    }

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
                        .foregroundStyle(.secondary)
                }
            }
            if let line = selectedLine, line.episodes.count == 1 {
                // 只有一集：不画分隔线，只留高度合适的玻璃框
                episodeCell(line: line, index: 0, episode: line.episodes[0])
                    .frame(minHeight: tuning.v("episodeSingleMinHeight"))
                    .glassCard()
            } else if let line = selectedLine {
                // 玻璃框 + 分隔线：全部选集在一个大玻璃框内，
                // 每行 4 集，行间与列间用分隔线划分，不再是独立小卡片
                VStack(spacing: 0) {
                    let rows = episodeRows(line)
                    ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                        HStack(spacing: 0) {
                            ForEach(Array(row.enumerated()), id: \.offset) { columnIndex, entry in
                                episodeCell(line: line, index: entry.index,
                                            episode: entry.episode)
                                if columnIndex < 3 {
                                    Divider()
                                }
                            }
                            // 最后一行不满 4 集时补齐空格，保持列宽一致
                            if row.count < 4 {
                                ForEach(row.count..<4, id: \.self) { _ in
                                    Divider()
                                    Color.clear.frame(maxWidth: .infinity)
                                }
                            }
                        }
                        if rowIndex < rows.count - 1 {
                            Divider()
                        }
                    }
                }
                .glassCard()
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

    /// 选集按每行 4 集分行
    private func episodeRows(_ line: PlayLine) -> [[(index: Int, episode: Episode)]] {
        let entries = line.episodes.enumerated().map { (index: $0.offset, episode: $0.element) }
        return stride(from: 0, to: entries.count, by: 4).map {
            Array(entries[$0..<min($0 + 4, entries.count)])
        }
    }

    private func episodeCell(line: PlayLine, index: Int, episode: Episode) -> some View {
        Button {
            playContext = PlayContext(item: item, line: line, episodeIndex: index)
        } label: {
            VStack(spacing: 3) {
                Text(episode.name)
                    .font(.system(size: tuning.v("episodeFontSize") * settings.fontScale, weight: .medium))
                    .lineLimit(1)
                if PlaybackURLClassifier.isWebPage(episode.url) {
                    Text("网页页")
                        .font(.system(size: 10 * settings.fontScale))
                        .foregroundStyle(.orange)
                }
                if let entry = store.historyEntry(for: episode.url),
                   entry.progress > 0.02, entry.progress < 0.98 {
                    ProgressView(value: entry.progress)
                        .tint(settings.accent)
                        .scaleEffect(y: 0.6)
                }
            }
            .frame(maxWidth: .infinity, minHeight: tuning.v("episodeCellMinHeight"))
            .padding(.vertical, tuning.v("episodeCellPadV"))
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var introCard: some View {
        VStack(alignment: .leading, spacing: tuning.v("introSpacing")) {
            SectionTitle(text: "简介")
            Text(item.content)
                .font(.system(size: tuning.v("introFontSize") * settings.fontScale))
                .foregroundStyle(.primary.opacity(0.85))
                .lineSpacing(tuning.v("introLineSpacing"))
        }
        .padding(tuning.v("detailCardPadding"))
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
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
