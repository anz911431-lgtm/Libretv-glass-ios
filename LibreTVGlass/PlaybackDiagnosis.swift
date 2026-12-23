import Foundation

// MARK: - 播放地址分类（v1.1.2 同步网页版播放诊断）

/// 判断一条播放地址是不是「网页播放页」而不是可直接播放的媒体流。
/// 典型形态：…/share/xxxx 、…/vodplay/…-1-1.html 、以 .html/.htm 结尾的页面。
/// 这类地址 AVPlayer 播不了，自动换线时跳过，详情页线路列表会标记。
enum PlaybackURLClassifier {

    /// 是否为网页播放页地址（保守判断：只认强信号，避免误杀无扩展名的 CDN 直链）
    static func isWebPage(_ urlString: String) -> Bool {
        guard let url = URL(string: urlString) else { return false }
        let path = url.path.lowercased()
        // 明确的媒体流扩展名优先放行
        let mediaExtensions: Set<String> = ["m3u8", "mp4", "mov", "m4v", "ts", "mp3", "aac"]
        if mediaExtensions.contains(url.pathExtension.lowercased()) {
            return false
        }
        if path.contains("/share/") || path.hasSuffix("/share") {
            return true
        }
        if path.hasSuffix(".html") || path.hasSuffix(".htm") || path.hasSuffix(".shtml") {
            return true
        }
        // 常见 CMS 网页播放页路径（无媒体扩展名时）
        let pageMarkers = ["/vodplay/", "/play/", "/player/", "/watch/", "/video/play"]
        if pageMarkers.contains(where: { path.contains($0) }) {
            return true
        }
        return false
    }

    /// 一条线路是否整体是网页播放页（全部集数都是网页页才标记，
    /// 混合线路里个别集是网页页时，播放时按集跳过/换线）
    static func isWebPageLine(_ line: PlayLine) -> Bool {
        !line.episodes.isEmpty && line.episodes.allSatisfy { isWebPage($0.url) }
    }

    /// http 播放地址升级为 https（已是 https 或无法解析时原样返回）
    static func upgradedToHTTPS(_ urlString: String) -> String? {
        guard var components = URLComponents(string: urlString),
              components.scheme?.lowercased() == "http" else { return nil }
        components.scheme = "https"
        // http 默认端口 80 升级后应去掉，否则 https 请求会打到 80 端口
        if components.port == 80 { components.port = nil }
        return components.string
    }

    static func isHTTP(_ urlString: String) -> Bool {
        URL(string: urlString)?.scheme?.lowercased() == "http"
    }
}

// MARK: - 播放诊断结果

struct PlaybackDiagnosis {
    /// 这部片实际用到的全部域名（全部集数地址 + 首尾集播放列表里的分片/密钥域名）
    var hosts: [String] = []
    /// 还没进已知直连清单（源站 + 此前探测记录）的后缀规则，可逐条复制进小火箭
    var missingRules: [String] = []
    /// 这部片涉及的全部直连规则（不确定小火箭里加没加时可整组核对）
    var allRules: [String] = []
    /// 实际深探了几条播放列表（每条线路首集 + 尾集）
    var probedPlaylists: Int = 0
    /// 被识别为网页播放页的线路名
    var webPageLines: [String] = []
    /// 诊断时连不上的播放列表条数（多为分流没覆盖或源站拒绝）
    var unreachablePlaylists: Int = 0
}

/// 播放失败诊断引擎：不只采样首集——
/// 1) 全部线路、全部集数的播放地址域名全收；
/// 2) 每条线路的首集与尾集深探播放列表，收分片/密钥 CDN 域名
///    （不同集数可能落在不同 CDN 上，只探首集会漏）；
/// 3) 与已知直连清单比对，算出还没进小火箭规则的域名。
enum PlaybackDiagnoser {

    /// 深探播放列表的并发上限，避免线路很多时一次性打太多请求
    private static let maxConcurrentProbes = 6
    /// 深探总数上限（线路首尾集去重后），超出只收地址域名
    private static let maxProbedPlaylists = 24

    static func diagnose(item: VideoItem, knownHosts: [String]) async -> PlaybackDiagnosis {
        var diagnosis = PlaybackDiagnosis()
        var hosts = Set<String>()

        // 1) 全部集数地址域名 + 网页页线路识别
        var probeCandidates: [String] = []
        var seenProbeURLs = Set<String>()
        for line in item.lines {
            if PlaybackURLClassifier.isWebPageLine(line) {
                diagnosis.webPageLines.append(line.name)
            }
            for episode in line.episodes {
                if let host = URL(string: episode.url)?.host {
                    hosts.insert(host.lowercased())
                }
            }
            // 2) 每条线路首集 + 尾集深探（跳过网页页，探了也只是 HTML）
            let edgeEpisodes = [line.episodes.first, line.episodes.last]
                .compactMap { $0 }
            for episode in edgeEpisodes
            where !PlaybackURLClassifier.isWebPage(episode.url)
                && !seenProbeURLs.contains(episode.url) {
                seenProbeURLs.insert(episode.url)
                probeCandidates.append(episode.url)
            }
        }
        probeCandidates = Array(probeCandidates.prefix(maxProbedPlaylists))

        // 并发深探，但分批控制并发数
        var probed = 0
        var unreachable = 0
        var index = 0
        while index < probeCandidates.count {
            let batch = Array(probeCandidates[index..<min(index + maxConcurrentProbes,
                                                           probeCandidates.count)])
            index += batch.count
            let results = await withTaskGroup(of: (String, PlaylistProbeResult).self) { group in
                for urlString in batch {
                    group.addTask {
                        (urlString, await PlaylistProbe.probe(urlString: urlString))
                    }
                }
                var collected: [(String, PlaylistProbeResult)] = []
                for await result in group {
                    collected.append(result)
                }
                return collected
            }
            for (urlString, result) in results {
                probed += 1
                // m3u8 列表没拿回来 = 连不上源站/CDN（分流未覆盖或被拒），
                // 此时 hosts 里只有地址本身域名，规则仍照常给出。
                // mp4 等直链没有播放列表，不计入连不上。
                if urlString.lowercased().contains(".m3u8"), !result.fetchedPlaylist {
                    unreachable += 1
                }
                hosts.formUnion(result.hosts.map { $0.lowercased() })
            }
        }
        diagnosis.probedPlaylists = probed
        diagnosis.unreachablePlaylists = unreachable
        diagnosis.hosts = hosts.sorted()

        // 3) 与已知直连清单比对：后缀已被覆盖的域名不再重复给规则
        let knownSuffixes = Set(knownHosts.compactMap { ShadowrocketRules.suffix(for: $0) })
        diagnosis.allRules = ShadowrocketRules.suffixRules(hosts: diagnosis.hosts)
        diagnosis.missingRules = diagnosis.allRules.filter { rule in
            // rule 形如 DOMAIN-SUFFIX,example.invalid,DIRECT
            let parts = rule.split(separator: ",")
            guard parts.count == 3 else { return true }
            return !knownSuffixes.contains(String(parts[1]))
        }
        return diagnosis
    }
}
