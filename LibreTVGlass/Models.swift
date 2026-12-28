import Foundation

// MARK: - 影视源（Apple CMS V10 接口，用户自填，不内置任何源）

struct MediaSource: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var apiURL: String          // 形如 https://example.invalid/api.php/provide/vod/
    var enabled: Bool = true
    var lastCheckedAt: Date? = nil
    var lastCheckOK: Bool? = nil
    var lastCheckMessage: String? = nil
}

// MARK: - 影片

struct Episode: Identifiable, Hashable {
    var id: String { name + "|" + url }
    var name: String
    var url: String
}

struct PlayLine: Identifiable, Hashable {
    var id: String { name }
    var name: String
    var episodes: [Episode]
}

struct VideoItem: Identifiable, Hashable {
    var id: String { sourceID.uuidString + "|" + vodID }
    var sourceID: UUID
    var sourceName: String
    var vodID: String
    var name: String
    var posterURL: String
    var remarks: String
    var year: String
    var area: String
    var typeName: String
    var className: String = ""   // vod_class 题材标签（如 科幻,动作），子类型匹配用
    var actor: String
    var director: String
    var content: String
    var lines: [PlayLine]

    var subtitle: String {
        [year, area, typeName, remarks]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")
    }

}

// 写在 extension 里，保留默认的逐成员构造器
extension VideoItem {
    /// 只带基本信息和播放线路的条目（直达链接、历史续播用）
    init(sourceID: UUID, sourceName: String, vodID: String, name: String,
         posterURL: String = "", lines: [PlayLine]) {
        self.init(sourceID: sourceID, sourceName: sourceName, vodID: vodID, name: name,
                  posterURL: posterURL, remarks: "", year: "", area: "", typeName: "",
                  actor: "", director: "", content: "", lines: lines)
    }

    static let directSourceName = "直达链接"

    /// 直达链接条目；固定 sourceID，收藏状态才能对得上
    static func direct(link: String, name: String) -> VideoItem {
        VideoItem(sourceID: UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)),
                  sourceName: directSourceName, vodID: link, name: name,
                  lines: [PlayLine(name: "直达", episodes: [Episode(name: "播放", url: link)])])
    }

    /// 按集地址定位某一集，优先在指定线路里找
    func locate(lineName: String, episodeURL: String) -> (line: PlayLine, index: Int)? {
        for line in lines.filter({ $0.name == lineName }) + lines {
            if let index = line.episodes.firstIndex(where: { $0.url == episodeURL }) {
                return (line, index)
            }
        }
        return nil
    }

    var firstPlayableEpisode: Episode? {
        lines.flatMap { $0.episodes }.first { !PlaybackURLClassifier.isWebPage($0.url) }
    }
}

struct CategoryItem: Identifiable, Hashable {
    var id: String
    var name: String
    var parentID: String = ""   // type_pid 父分类 id，子类型精确匹配用
}

// MARK: - 收藏 / 历史（本地持久化）

struct FavoriteItem: Identifiable, Codable, Hashable {
    var id: String { sourceID.uuidString + "|" + vodID }
    var sourceID: UUID
    var sourceName: String
    var vodID: String
    var name: String
    var posterURL: String
    var remarks: String
    var typeName: String? = nil   // 智能推荐的类型偏好（旧数据无此字段，Optional 兼容）
    var addedAt: Date = Date()

    init(item: VideoItem) {
        sourceID = item.sourceID
        sourceName = item.sourceName
        vodID = item.vodID
        name = item.name
        posterURL = item.posterURL
        remarks = item.remarks
        typeName = item.typeName
    }
}

struct HistoryItem: Identifiable, Codable, Hashable {
    var id: String { sourceID.uuidString + "|" + vodID + "|" + episodeURL }
    var sourceID: UUID
    var sourceName: String
    var vodID: String
    var name: String
    var posterURL: String
    var episodeName: String
    var episodeURL: String
    var lineName: String
    var positionSeconds: Double = 0
    var durationSeconds: Double = 0
    var typeName: String? = nil   // 智能推荐的类型偏好（旧数据无此字段，Optional 兼容）
    var updatedAt: Date = Date()

    var progress: Double {
        guard durationSeconds > 0 else { return 0 }
        return min(max(positionSeconds / durationSeconds, 0), 1)
    }
}

// MARK: - Apple CMS V10 响应解析

struct CMSResponse: Decodable {
    var list: [CMSVideo]?
    var `class`: [CMSClass]?
}

private extension KeyedDecodingContainer {
    /// 各源字段类型不统一：字符串、数字都按文本读；缺失、null 或类型异常返回空串，
    /// 单个字段异常不应让整页解析失败
    func text(_ key: Key) -> String {
        if let string = try? decode(String.self, forKey: key) { return string }
        if let number = try? decode(Int.self, forKey: key) { return String(number) }
        return ""
    }
}

struct CMSClass: Decodable {
    var id: String
    var name: String

    var parentID: String

    enum CodingKeys: String, CodingKey { case type_id, type_name, type_pid }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = c.text(.type_id)
        name = c.text(.type_name)
        parentID = c.text(.type_pid)
    }
}

struct CMSVideo: Decodable {
    var vod_id: String
    var vod_name: String
    var vod_pic: String
    var vod_remarks: String
    var vod_year: String
    var vod_area: String
    var type_name: String
    var vod_class: String
    var vod_actor: String
    var vod_director: String
    var vod_content: String
    var vod_play_from: String
    var vod_play_url: String

    enum CodingKeys: String, CodingKey {
        case vod_id, vod_name, vod_pic, vod_remarks, vod_year, vod_area, type_name, vod_class
        case vod_actor, vod_director, vod_content, vod_play_from, vod_play_url
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        vod_id = c.text(.vod_id)
        vod_name = c.text(.vod_name)
        vod_pic = c.text(.vod_pic)
        vod_remarks = c.text(.vod_remarks)
        vod_year = c.text(.vod_year)
        vod_area = c.text(.vod_area)
        type_name = c.text(.type_name)
        vod_class = c.text(.vod_class)
        vod_actor = c.text(.vod_actor)
        vod_director = c.text(.vod_director)
        vod_content = c.text(.vod_content)
        vod_play_from = c.text(.vod_play_from)
        vod_play_url = c.text(.vod_play_url)
    }

    func toVideoItem(source: MediaSource) -> VideoItem {
        let name = vod_name.isEmpty ? "未命名" : vod_name
        return VideoItem(
            sourceID: source.id,
            sourceName: source.name,
            vodID: !vod_id.isEmpty ? vod_id : (vod_name.isEmpty ? UUID().uuidString : vod_name),
            name: name,
            posterURL: vod_pic.hasPrefix("//") ? "https:" + vod_pic : vod_pic,
            remarks: vod_remarks,
            year: vod_year,
            area: vod_area,
            typeName: type_name,
            className: vod_class,
            actor: vod_actor,
            director: vod_director,
            content: Self.stripHTML(vod_content),
            lines: Self.parseLines(from: vod_play_from, urls: vod_play_url)
        )
    }

    /// vod_play_from: "线路1$$$线路2"
    /// vod_play_url : "第1集$url#第2集$url$$$第1集$url#..."
    static func parseLines(from: String, urls: String) -> [PlayLine] {
        let lineNames = from.components(separatedBy: "$$$")
        var result: [PlayLine] = []
        var nameCounts: [String: Int] = [:]
        for (index, chunk) in urls.components(separatedBy: "$$$").enumerated() {
            let episodes = chunk.components(separatedBy: "#").compactMap { episode(from: $0) }
            if episodes.isEmpty { continue }
            var name = index < lineNames.count && !lineNames[index].isEmpty
                ? lineNames[index]
                : "线路\(index + 1)"
            // 线路名是自动换线的标识，重名时加序号区分
            let count = nameCounts[name, default: 0] + 1
            nameCounts[name] = count
            if count > 1 { name += " \(count)" }
            result.append(PlayLine(name: name, episodes: episodes))
        }
        return result
    }

    /// "第1集$url" 或裸 url；非 http(s) 地址丢弃
    private static func episode(from part: String) -> Episode? {
        let pieces = part.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: "$", maxSplits: 1, omittingEmptySubsequences: false)
        guard let last = pieces.last else { return nil }
        let url = last.trimmingCharacters(in: .whitespaces)
        guard url.hasPrefix("http") else { return nil }
        let name = pieces.count > 1 ? String(pieces[0]) : ""
        return Episode(name: name.isEmpty ? "播放" : name, url: url)
    }

    static func stripHTML(_ text: String) -> String {
        var result = text
        result = result.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
        result = result.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (entity, value) in [("&nbsp;", " "), ("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&amp;", "&")] {
            result = result.replacingOccurrences(of: entity, with: value)
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
