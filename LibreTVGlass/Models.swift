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

struct CategoryItem: Identifiable, Hashable {
    var id: String
    var name: String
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
}

// 自定义构造器放 extension，避免 struct 内定义导致默认逐成员构造器消失
extension FavoriteItem {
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
    var code: FlexibleInt?
    var msg: String?
    var page: FlexibleInt?
    var pagecount: FlexibleInt?
    var total: FlexibleInt?
    var list: [CMSVideo]?
    var `class`: [CMSClass]?
}

struct CMSClass: Decodable {
    var type_id: FlexibleInt?
    var type_name: String?
}

struct CMSVideo: Decodable {
    var vod_id: FlexibleInt?
    var vod_name: String?
    var vod_pic: String?
    var vod_remarks: String?
    var vod_year: String?
    var vod_area: String?
    var type_name: String?
    var vod_actor: String?
    var vod_director: String?
    var vod_content: String?
    var vod_play_from: String?
    var vod_play_url: String?

    enum CodingKeys: String, CodingKey {
        case vod_id, vod_name, vod_pic, vod_remarks, vod_year, vod_area, type_name
        case vod_actor, vod_director, vod_content, vod_play_from, vod_play_url
    }

    /// 个别源把年份等返回成数字或 null：单个字段异常不应让整页解析失败
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func text(_ key: CodingKeys) -> String? {
            if let s = try? c.decode(String.self, forKey: key) { return s }
            if let i = try? c.decode(Int.self, forKey: key) { return String(i) }
            return nil
        }
        vod_id = try? c.decode(FlexibleInt.self, forKey: .vod_id)
        vod_name = text(.vod_name)
        vod_pic = text(.vod_pic)
        vod_remarks = text(.vod_remarks)
        vod_year = text(.vod_year)
        vod_area = text(.vod_area)
        type_name = text(.type_name)
        vod_actor = text(.vod_actor)
        vod_director = text(.vod_director)
        vod_content = text(.vod_content)
        vod_play_from = text(.vod_play_from)
        vod_play_url = text(.vod_play_url)
    }

    func toVideoItem(source: MediaSource) -> VideoItem {
        VideoItem(
            sourceID: source.id,
            sourceName: source.name,
            vodID: vod_id.map { String($0.value) } ?? (vod_name ?? UUID().uuidString),
            name: vod_name ?? "未命名",
            posterURL: vod_pic ?? "",
            remarks: vod_remarks ?? "",
            year: vod_year ?? "",
            area: vod_area ?? "",
            typeName: type_name ?? "",
            actor: vod_actor ?? "",
            director: vod_director ?? "",
            content: Self.stripHTML(vod_content ?? ""),
            lines: Self.parseLines(from: vod_play_from ?? "", urls: vod_play_url ?? "")
        )
    }

    /// vod_play_from: "线路1$$$线路2"
    /// vod_play_url : "第1集$url#第2集$url$$$第1集$url#..."
    static func parseLines(from: String, urls: String) -> [PlayLine] {
        let lineNames = from.components(separatedBy: "$$$")
        let lineURLs = urls.components(separatedBy: "$$$")
        var result: [PlayLine] = []
        for (index, chunk) in lineURLs.enumerated() {
            let trimmed = chunk.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }
            let name = index < lineNames.count && !lineNames[index].isEmpty
                ? lineNames[index]
                : "线路\(index + 1)"
            var episodes: [Episode] = []
            for part in trimmed.components(separatedBy: "#") {
                let piece = part.trimmingCharacters(in: .whitespacesAndNewlines)
                if piece.isEmpty { continue }
                if let dollar = piece.firstIndex(of: "$") {
                    let epName = String(piece[..<dollar])
                    let epURL = String(piece[piece.index(after: dollar)...])
                    if epURL.hasPrefix("http") {
                        episodes.append(Episode(name: epName.isEmpty ? "播放" : epName, url: epURL))
                    }
                } else if piece.hasPrefix("http") {
                    episodes.append(Episode(name: "播放", url: piece))
                }
            }
            if !episodes.isEmpty {
                result.append(PlayLine(name: name, episodes: episodes))
            }
        }
        return result
    }

    static func stripHTML(_ text: String) -> String {
        var result = text
        result = result.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
        result = result.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        result = result.replacingOccurrences(of: "&nbsp;", with: " ")
        result = result.replacingOccurrences(of: "&amp;", with: "&")
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

/// 兼容接口把数字返回成 Int 或 String 两种情况
struct FlexibleInt: Decodable {
    var value: Int
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let intValue = try? container.decode(Int.self) {
            value = intValue
        } else if let stringValue = try? container.decode(String.self),
                  let intValue = Int(stringValue) {
            value = intValue
        } else if let doubleValue = try? container.decode(Double.self) {
            value = Int(doubleValue)
        } else {
            value = 0
        }
    }
}
