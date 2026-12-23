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
        if strategy >= 2 {
            request.setValue("keep-alive", forHTTPHeaderField: "Connection")
            request.cachePolicy = .reloadIgnoringLocalCacheData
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
    static func probe(urlString: String) async -> PlaylistProbeResult {
        var result = PlaylistProbeResult()
        guard let url = URL(string: urlString),
              url.pathExtension.lowercased() == "m3u8" || urlString.contains(".m3u8") else {
            if let host = URL(string: urlString)?.host { result.hosts.insert(host) }
            return result
        }
        if let host = url.host { result.hosts.insert(host) }
        guard let text = await fetchText(url: url) else { return result }
        result.fetchedPlaylist = true
        parse(text: text, baseURL: url, into: &result)

        // 再探一层子列表，收集分片/密钥域名
        let subURLs = result.variants.prefix(3).compactMap { URL(string: $0.url) }
        for sub in subURLs {
            if let host = sub.host { result.hosts.insert(host) }
            if let subText = await fetchText(url: sub) {
                collectHosts(text: subText, baseURL: sub, into: &result.hosts)
            }
        }
        // 单档（media playlist）直接收集分片/密钥域名
        if result.variants.isEmpty {
            collectHosts(text: text, baseURL: url, into: &result.hosts)
        }
        result.variants.sort { $0.height > $1.height }
        return result
    }

    private static func fetchText(url: URL) async -> String? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        BrowserHeaders.apply(to: &request, strategy: 0)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else { return nil }
        // 只取前 512KB 足够解析档位与首批分片
        let slice = data.prefix(512 * 1024)
        return String(data: slice, encoding: .utf8)
    }

    private static func parse(text: String, baseURL: URL, into result: inout PlaylistProbeResult) {
        let lines = text.components(separatedBy: .newlines)
        var pending: (width: Int, height: Int, bandwidth: Int)? = nil
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("#EXT-X-STREAM-INF") {
                var width = 0, height = 0, bandwidth = 0
                if let range = line.range(of: "RESOLUTION=") {
                    let rest = line[range.upperBound...]
                    let res = rest.prefix { $0 != "," && $0 != " " }
                    let parts = res.split(separator: "x")
                    if parts.count == 2 {
                        width = Int(parts[0]) ?? 0
                        height = Int(parts[1]) ?? 0
                    }
                }
                if let range = line.range(of: "BANDWIDTH=") {
                    let rest = line[range.upperBound...]
                    let digits = rest.prefix { $0.isNumber }
                    bandwidth = Int(digits) ?? 0
                }
                pending = (width, height, bandwidth)
            } else if !line.isEmpty, !line.hasPrefix("#") {
                if let p = pending {
                    let absolute = URL(string: line, relativeTo: baseURL)?.absoluteURL.absoluteString ?? line
                    result.variants.append(StreamVariant(url: absolute,
                                                         width: p.width,
                                                         height: p.height,
                                                         bandwidth: p.bandwidth))
                    pending = nil
                }
            }
        }
    }

    private static func collectHosts(text: String, baseURL: URL, into hosts: inout Set<String>) {
        var scanned = 0
        for rawLine in text.components(separatedBy: .newlines) {
            scanned += 1
            if scanned > 400 { break }
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            // 分片行
            if !line.isEmpty, !line.hasPrefix("#") {
                if let host = URL(string: line, relativeTo: baseURL)?.absoluteURL.host {
                    hosts.insert(host)
                }
            }
            // 密钥 / 初始化片段 URI="..."
            if line.contains("URI=\"") {
                let parts = line.components(separatedBy: "URI=\"")
                if parts.count > 1 {
                    let uri = parts[1].prefix { $0 != "\"" }
                    if let host = URL(string: String(uri), relativeTo: baseURL)?.absoluteURL.host {
                        hosts.insert(host)
                    }
                }
            }
        }
    }
}

/// 小火箭（Shadowrocket）分流规则生成
enum ShadowrocketRules {
    /// 单个域名收敛成的后缀（取最后两段，粗略处理 com.cn 等三段公共后缀）
    static func suffix(for host: String) -> String? {
        let parts = host.lowercased().split(separator: ".").map(String.init)
        guard parts.count >= 2 else { return nil }
        let twoPartSuffixes: Set<String> = ["com.cn", "net.cn", "org.cn", "gov.cn", "co.uk", "com.hk", "com.tw"]
        let lastTwo = parts.suffix(2).joined(separator: ".")
        if twoPartSuffixes.contains(lastTwo), parts.count >= 3 {
            return parts.suffix(3).joined(separator: ".")
        }
        return lastTwo
    }

    /// 把域名收敛为后缀规则：去掉常见子域前缀，合并同后缀
    static func suffixRules(hosts: [String]) -> [String] {
        let suffixes = Set(hosts.compactMap { suffix(for: $0) })
        return suffixes.sorted().map { "DOMAIN-SUFFIX,\($0),DIRECT" }
    }
}
