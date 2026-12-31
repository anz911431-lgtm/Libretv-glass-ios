import Foundation

/// 全局数据：源、收藏、历史。JSON 存 UserDefaults，简单可靠。
@MainActor
final class AppStore: ObservableObject {
    @Published var sources: [MediaSource] = [] { didSet { save(sources, key: "sources") } }
    @Published var favorites: [FavoriteItem] = [] { didSet { save(favorites, key: "favorites") } }
    @Published var history: [HistoryItem] = [] { didSet { save(history, key: "history") } }
    /// 播放列表探测到的分片/密钥 CDN 域名（供小火箭分流规则生成）
    @Published var discoveredHosts: [String] = [] { didSet { save(discoveredHosts, key: "discoveredHosts") } }
    /// 历史搜索词（智能推荐用，纯本地保存，不上传）
    @Published var searchHistory: [String] = [] { didSet { save(searchHistory, key: "searchHistory") } }

    /// 本地数据是否已加载完成；完成前界面显示加载页，不白屏
    @Published private(set) var isLoaded = false

    private let defaults = UserDefaults.standard
    private var loading = true

    init() {
        // 首帧先出加载界面，JSON 解码放后台线程，数据就绪再上屏；
        // 同步解码全部源/收藏/历史会堵住首帧造成白屏
        Task { await loadAll() }
    }

    private func loadAll() async {
        let snapshot = await Task.detached(priority: .userInitiated) { () -> (
            [MediaSource], [FavoriteItem], [HistoryItem], [String], [String]
        ) in
            let defaults = UserDefaults.standard
            func decode<T: Decodable>(_ key: String) -> T? {
                guard let data = defaults.data(forKey: key) else { return nil }
                do {
                    return try JSONDecoder().decode(T.self, from: data)
                } catch {
                    defaults.set(data, forKey: key + ".backup")
                    return nil
                }
            }
            return (decode("sources") ?? [], decode("favorites") ?? [],
                    decode("history") ?? [], decode("discoveredHosts") ?? [],
                    decode("searchHistory") ?? [])
        }.value
        sources = snapshot.0
        favorites = snapshot.1
        history = snapshot.2
        discoveredHosts = snapshot.3
        searchHistory = snapshot.4
        loading = false
        isLoaded = true
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        guard !loading else { return }
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }


    var enabledSources: [MediaSource] { sources.filter { $0.enabled } }

    func source(by id: UUID) -> MediaSource? { sources.first { $0.id == id } }

    // MARK: 源管理

    func addSource(name: String, apiURL: String) {
        sources.append(MediaSource(name: name, apiURL: apiURL))
    }

    func updateSource(_ source: MediaSource) {
        if let index = sources.firstIndex(where: { $0.id == source.id }) {
            sources[index] = source
        }
    }

    func deleteSource(_ source: MediaSource) {
        sources.removeAll { $0.id == source.id }
    }

    func moveSource(from offsets: IndexSet, to destination: Int) {
        sources.move(fromOffsets: offsets, toOffset: destination)
    }

    // MARK: 收藏

    func isFavorite(_ item: VideoItem) -> Bool {
        favorites.contains { $0.id == FavoriteItem(item: item).id }
    }

    func toggleFavorite(_ item: VideoItem) {
        let favorite = FavoriteItem(item: item)
        if let index = favorites.firstIndex(where: { $0.id == favorite.id }) {
            favorites.remove(at: index)
        } else {
            favorites.insert(favorite, at: 0)
        }
    }

    func removeFavorite(_ favorite: FavoriteItem) {
        favorites.removeAll { $0.id == favorite.id }
    }

    // MARK: 历史

    func recordHistory(item: VideoItem, line: PlayLine, episode: Episode,
                       position: Double, duration: Double) {
        // NaN/无穷大会让 JSONEncoder 失败（整份历史存不下来），这里统一兜底
        let position = position.isFinite ? max(position, 0) : 0
        let duration = duration.isFinite ? max(duration, 0) : 0
        var entry = HistoryItem(
            sourceID: item.sourceID,
            sourceName: item.sourceName,
            vodID: item.vodID,
            name: item.name,
            posterURL: item.posterURL,
            episodeName: episode.name,
            episodeURL: episode.url,
            lineName: line.name,
            positionSeconds: position,
            durationSeconds: duration,
            typeName: item.typeName,
            updatedAt: Date()
        )
        if let index = history.firstIndex(where: { $0.id == entry.id }) {
            // 保留已记录的更远进度，避免刚打开就把进度清零
            if position <= 0 {
                entry.positionSeconds = history[index].positionSeconds
                entry.durationSeconds = history[index].durationSeconds
            }
            history.remove(at: index)
        }
        history.insert(entry, at: 0)
        if history.count > 200 {
            history = Array(history.prefix(200))
        }
    }

    func historyEntry(for episodeURL: String) -> HistoryItem? {
        history.first { $0.episodeURL == episodeURL }
    }

    func removeHistory(_ entry: HistoryItem) {
        history.removeAll { $0.id == entry.id }
    }

    func clearHistory() { history = [] }

    // MARK: 历史搜索（智能推荐）

    func recordSearch(_ keyword: String) {
        let word = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }
        searchHistory.removeAll { $0 == word }
        searchHistory.insert(word, at: 0)
        if searchHistory.count > 30 {
            searchHistory = Array(searchHistory.prefix(30))
        }
    }

    func clearSearchHistory() { searchHistory = [] }

    // MARK: 分流域名收集

    func addDiscoveredHosts(_ hosts: Set<String>) {
        let merged = Array(Set(discoveredHosts).union(hosts)).sorted()
        if merged != discoveredHosts { discoveredHosts = merged }
    }

    func clearDiscoveredHosts() { discoveredHosts = [] }

    /// 全部需要直连的域名：源站接口域名 + 探测到的 CDN 域名
    var directHosts: [String] {
        var hosts = Set(discoveredHosts)
        for source in sources {
            if let host = URL(string: source.apiURL)?.host { hosts.insert(host) }
        }
        return hosts.sorted()
    }
}

// MARK: 数据备份（导入/导出）

struct AppBackup: Codable {
    var version: Int = 1
    var exportedAt: Date = Date()
    var sources: [MediaSource]
    var favorites: [FavoriteItem]
    var history: [HistoryItem]
    var discoveredHosts: [String]
}

extension AppStore {
    func makeBackupData() -> Data? {
        let backup = AppBackup(sources: sources, favorites: favorites,
                               history: history, discoveredHosts: discoveredHosts)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try? encoder.encode(backup)
    }

    /// 导入备份：源按接口地址去重合并，收藏/历史按 id 合并（备份优先），返回摘要
    func importBackup(data: Data) -> String? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let backup = try? decoder.decode(AppBackup.self, from: data) else { return nil }

        // 本机已有同地址的源时，把备份里的旧源 id 映射过来，否则收藏/历史会找不到源
        var sourceIDs: [UUID: UUID] = [:]
        var addedSources = 0
        for source in backup.sources where Self.isWebURL(source.apiURL) {
            if let existing = sources.first(where: { $0.apiURL == source.apiURL }) {
                sourceIDs[source.id] = existing.id
            } else if !sources.contains(where: { $0.id == source.id }) {
                sources.append(source)
                addedSources += 1
            }
        }
        let importedFavorites = backup.favorites.map { favorite -> FavoriteItem in
            var copy = favorite
            copy.sourceID = sourceIDs[favorite.sourceID] ?? favorite.sourceID
            return copy
        }
        // 丢弃非网页地址和数值异常的记录（备份文件可能被改过）
        let importedHistory = backup.history
            .filter { Self.isWebURL($0.episodeURL) && (0...10_000_000).contains($0.positionSeconds) }
            .map { entry -> HistoryItem in
                var copy = entry
                copy.sourceID = sourceIDs[entry.sourceID] ?? entry.sourceID
                return copy
            }

        favorites = Self.merged(favorites, with: importedFavorites)
        history = Array(Self.merged(history, with: importedHistory)
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(200))
        for host in backup.discoveredHosts where !discoveredHosts.contains(host) {
            discoveredHosts.append(host)
        }
        return "导入完成：新增源 \(addedSources) 个，收藏 \(importedFavorites.count) 条，历史 \(importedHistory.count) 条"
    }

    private static func isWebURL(_ string: String) -> Bool {
        let scheme = URL(string: string)?.scheme?.lowercased()
        return scheme == "http" || scheme == "https"
    }

    /// 同 id 覆盖、原顺序不变，新条目排在后面
    private static func merged<T: Identifiable>(_ local: [T], with incoming: [T]) -> [T] {
        var result = local
        for item in incoming {
            if let index = result.firstIndex(where: { $0.id == item.id }) {
                result[index] = item
            } else {
                result.append(item)
            }
        }
        return result
    }
}
