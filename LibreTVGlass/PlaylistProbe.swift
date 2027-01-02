import Foundation

/// 浏览器式请求头：部分源站拒绝无 UA / 机房 IP 的请求。
/// 原生 App 请求从用户手机本机发出（走小火箭 DIRECT 规则时用用户自己的网络），
/// 再带上浏览器式请求头，可显著降低 403 概率。
enum BrowserHeaders {
    static let userAgents: [String] = [
        "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
        "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) CriOS/126.0.0.0 Mobile/15E148 Safari/604.1",
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
    ]

    /// strategy 0/1/2 对应三套请求头策略，403 时换策略重试
    static func apply(to request: inout URLRequest, strategy: Int, referer: String? = nil) {
        let ua = userAgents[min(max(strategy, 0), userAgents.count - 1)]
        request.setValue(ua, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue("zh-CN,zh;q=0.9,en;q=0.8", forHTTPHeaderField: "Accept-Language")
        if strategy >= 1, let referer, !referer.isEmpty {
            request.setValue(referer, forHTTPHeaderField: "Referer")
        }
    }
}

/// HLS 播放列表探测结果
struct PlaylistProbeResult {
    var variants: [StreamVariant] = []
    var hosts: Set<String> = []
    /// 是否真的拿到了播放列表内容（false = 连不上/被拒，hosts 只有地址本身域名）
    var fetchedPlaylist: Bool = false
    var isMaster: Bool { variants.count > 1 }
}

/// 探测 m3u8：解析 master playlist 的档位，并收集
/// 播放列表 / 子列表 / 分片 / 密钥所在的全部域名（供小火箭分流规则使用）。
/// 只读前若干行、限制递归深度，避免大列表拖慢。
enum PlaylistProbe {
    private static let maxPlaylistBytes = 512 * 1024

    static func probe(urlString: String) async -> PlaylistProbeResult {
        var result = PlaylistProbeResult()
        guard let url = URL(string: urlString) else { return result }
        if let host = url.host { result.hosts.insert(host) }
        guard urlString.lowercased().contains(".m3u8"),
              let text = await fetchText(url: url) else { return result }
        result.fetchedPlaylist = true
        parse(text: text, baseURL: url, into: &result)
        // 主列表里的子列表/密钥/音轨域名，或单档列表里的分片/密钥域名
        collectHosts(text: text, baseURL: url, into: &result.hosts)

        // 再探一层子列表，收集分片/密钥域名
        for sub in result.variants.prefix(3).compactMap({ URL(string: $0.url) }) {
            if let subText = await fetchText(url: sub) {
                collectHosts(text: subText, baseURL: sub, into: &result.hosts)
            }
        }
        // 音轨单独成流时，直接播子列表会没有声音：这类源不提供切档，交给系统自适应
        let hasSeparateAudio = text.components(separatedBy: .newlines).contains {
            $0.hasPrefix("#EXT-X-MEDIA:") && $0.contains("TYPE=AUDIO") && $0.contains("URI=")
        }
        if hasSeparateAudio {
            result.variants = []
        } else {
            result.variants.sort { $0.height > $1.height }
        }
        return result
    }

    /// 只读前 512KB（足够解析档位与首批分片）；不是 m3u8 内容（如错误网页）返回 nil
    private static func fetchText(url: URL) async -> String? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalCacheData   // 播放列表常带时效令牌
        BrowserHeaders.apply(to: &request, strategy: 0)
        guard let (data, response) = try? await URLSession.shared.prefixData(for: request, limit: maxPlaylistBytes),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else { return nil }
        let text = String(decoding: data, as: UTF8.self)
        return text.contains("#EXTM3U") ? text : nil
    }

    private static func parse(text: String, baseURL: URL, into result: inout PlaylistProbeResult) {
        var pending: (width: Int, height: Int, bandwidth: Int)? = nil
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("#EXT-X-STREAM-INF") {
                var width = 0, height = 0, bandwidth = 0
                if let range = line.range(of: "RESOLUTION=") {
                    let parts = line[range.upperBound...]
                        .prefix { $0 != "," && $0 != " " }
                        .split(separator: "x")
                    if parts.count == 2 {
                        width = Int(parts[0]) ?? 0
                        height = Int(parts[1]) ?? 0
                    }
                }
                if let range = line.range(of: "BANDWIDTH=") {
                    bandwidth = Int(line[range.upperBound...].prefix { $0.isNumber }) ?? 0
                }
                pending = (width, height, bandwidth)
            } else if !line.isEmpty, !line.hasPrefix("#"), let p = pending {
                let absolute = URL(string: line, relativeTo: baseURL)?.absoluteString ?? line
                result.variants.append(StreamVariant(url: absolute, width: p.width,
                                                     height: p.height, bandwidth: p.bandwidth))
                pending = nil
            }
        }
    }

    private static func collectHosts(text: String, baseURL: URL, into hosts: inout Set<String>) {
        func insert(_ reference: String) {
            if let host = URL(string: reference, relativeTo: baseURL)?.absoluteURL.host {
                hosts.insert(host)
            }
        }
        for rawLine in text.components(separatedBy: .newlines).prefix(400) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            // 分片行
            if !line.isEmpty, !line.hasPrefix("#") { insert(line) }
            // 密钥 / 初始化片段 URI="..."
            let parts = line.components(separatedBy: "URI=\"")
            if parts.count > 1 { insert(String(parts[1].prefix { $0 != "\"" })) }
        }
    }
}

/// 小火箭（Shadowrocket）分流规则生成
enum ShadowrocketRules {
    /// 常见的两段式公共后缀，避免生成范围过大的规则
    private static let twoPartSuffixes: Set<String> = [
        "com.cn", "net.cn", "org.cn", "gov.cn", "co.uk", "com.hk", "com.tw",
        "co.jp", "co.kr", "com.sg", "com.au", "com.my"
    ]
    private static let allowedCharacters = CharacterSet.alphanumerics
        .union(CharacterSet(charactersIn: "-_."))

    /// 单个域名对应的直连规则。域名来自源站返回的数据，含其他字符的一律丢弃，
    /// 防止借主机名往规则文本里注入内容
    static func rule(for host: String) -> String? {
        let host = host.lowercased()
        guard host.unicodeScalars.allSatisfy({ allowedCharacters.contains($0) }) else { return nil }
        let parts = host.split(separator: ".").map(String.init)
        guard parts.count >= 2 else { return nil }
        // IP 地址不能按域名后缀处理
        if parts.count == 4, parts.allSatisfy({ UInt8($0) != nil }) {
            return "IP-CIDR,\(host)/32,DIRECT"
        }
        let isTwoPart = parts.count >= 3 && twoPartSuffixes.contains(parts.suffix(2).joined(separator: "."))
        return "DOMAIN-SUFFIX,\(parts.suffix(isTwoPart ? 3 : 2).joined(separator: ".")),DIRECT"
    }

    /// 合并同后缀后的规则清单
    static func rules(hosts: [String]) -> [String] {
        Set(hosts.compactMap { rule(for: $0) }).sorted()
    }
}
