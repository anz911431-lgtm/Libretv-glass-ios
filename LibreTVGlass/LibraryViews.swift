import SwiftUI

// MARK: - 收藏

struct FavoritesView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @State private var loadingItemID: String? = nil
    @State private var errorText: String? = nil
    @State private var detailItem: VideoItem? = nil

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
                        ForEach(store.favorites) { favorite in
                            Button {
                                Task { await open(favorite) }
                            } label: {
                                HStack(spacing: 12) {
                                    PosterImage(urlString: favorite.posterURL, cornerRadius: 12)
                                        .frame(width: 62)
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(favorite.name)
                                            .font(.system(size: 15.5 * settings.fontScale, weight: .semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                        Text("\(favorite.sourceName)\(favorite.remarks.isEmpty ? "" : " · \(favorite.remarks)")")
                                            .font(.system(size: 12.5 * settings.fontScale))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if loadingItemID == favorite.id {
                                        ProgressView()
                                    } else {
                                        Image(systemName: "chevron.right")
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(12)
                                .glassCard(interactive: true)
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
                    if let errorText {
                        Text(errorText)
                            .font(.system(size: 13))
                            .foregroundStyle(.red)
                    }
                }
                .padding(16)
                .padding(.bottom, 96)
            }
        }
        .navigationTitle("收藏")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $detailItem) { item in
            DetailView(item: item)
        }
    }

    private func open(_ favorite: FavoriteItem) async {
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
                        ForEach(store.history) { entry in
                            Button {
                                resume(entry)
                            } label: {
                                HStack(spacing: 12) {
                                    PosterImage(urlString: entry.posterURL, cornerRadius: 12)
                                        .frame(width: 62)
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(entry.name)
                                            .font(.system(size: 15.5 * settings.fontScale, weight: .semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                        Text("\(entry.lineName) · \(entry.episodeName)")
                                            .font(.system(size: 12.5 * settings.fontScale))
                                            .foregroundStyle(.secondary)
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
                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: 28))
                                        .foregroundStyle(settings.accent)
                                }
                                .padding(12)
                                .glassCard(interactive: true)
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
                .padding(.bottom, 96)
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

    private func progressLabel(_ entry: HistoryItem) -> String {
        let minutes = Int(entry.positionSeconds) / 60
        let seconds = Int(entry.positionSeconds) % 60
        return String(format: "看到 %d:%02d", minutes, seconds)
    }

    private func resume(_ entry: HistoryItem) {
        let item = VideoItem(
            sourceID: entry.sourceID, sourceName: entry.sourceName, vodID: entry.vodID,
            name: entry.name, posterURL: entry.posterURL, remarks: "", year: "", area: "",
            typeName: "", actor: "", director: "", content: "",
            lines: [PlayLine(name: entry.lineName,
                             episodes: [Episode(name: entry.episodeName, url: entry.episodeURL)])]
        )
        playContext = PlayContext(item: item, line: item.lines[0], episodeIndex: 0)
    }
}
