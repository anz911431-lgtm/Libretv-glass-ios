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

    private let defaults = UserDefaults.standard
    private var loading = true

    init() {
        sources = load(key: "sources") ?? []
        favorites = load(key: "favorites") ?? []
        history = load(key: "history") ?? []
        discoveredHosts = load(key: "discoveredHosts") ?? []
        searchHistory = load(key: "searchHistory") ?? []
        loading = false
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        guard !loading else { return }
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }

    private func load<T: Decodable>(key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            defaults.set(data, forKey: key + ".backup")
            return nil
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
        var addedSources = 0
        for source in backup.sources where !sources.contains(where: { $0.apiURL == source.apiURL }) {
            sources.append(source); addedSources += 1
        }
        // 备份里的同 id 条目覆盖本机；原有顺序不变，新增的排在后面
        var mergedFavorites = favorites
        for fav in backup.favorites {
            if let i = mergedFavorites.firstIndex(where: { $0.id == fav.id }) {
                mergedFavorites[i] = fav
            } else {
                mergedFavorites.append(fav)
            }
        }
        favorites = mergedFavorites
        var mergedHistory = history
        for item in backup.history {
            if let i = mergedHistory.firstIndex(where: { $0.id == item.id }) {
                mergedHistory[i] = item
            } else {
                mergedHistory.append(item)
            }
        }
        history = Array(mergedHistory.sorted { $0.updatedAt > $1.updatedAt }.prefix(200))
        for host in backup.discoveredHosts where !discoveredHosts.contains(host) {
            discoveredHosts.append(host)
        }
        return "导入完成：新增源 \(addedSources) 个，收藏 \(backup.favorites.count) 条，历史 \(backup.history.count) 条"
    }
}
