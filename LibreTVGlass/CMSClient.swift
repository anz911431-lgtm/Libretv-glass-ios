import Foundation

enum CMSError: LocalizedError {
    case invalidURL
    case httpStatus(Int)
    case emptyResponse
    case decodingFailed
    case network(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "接口地址无效"
        case .httpStatus(let code): return code == 403 ? "源站返回 HTTP 403（已换请求头重试仍被拒，多为源站防盗链/地区限制；确认小火箭已给源站域名设 DIRECT 直连，或换个源）" : "源站返回 HTTP \(code)"
        case .emptyResponse: return "源站无响应"
        case .decodingFailed: return "源站数据格式无法解析（需 Apple CMS V10 接口）"
        case .network(let message): return message
        }
    }
}

extension URLSession {
    /// 最多读取 limit 字节，超出部分丢弃并中断连接，避免异常源返回超大内容撑爆内存
    func prefixData(for request: URLRequest, limit: Int) async throws -> (Data, URLResponse) {
        let (stream, response) = try await bytes(for: request)
        defer { stream.task.cancel() }
        var buffer: [UInt8] = []
        buffer.reserveCapacity(min(max(Int(response.expectedContentLength), 0), limit))
        for try await byte in stream {
            buffer.append(byte)
            if buffer.count >= limit { break }
        }
        return (Data(buffer), response)
    }
}

/// Apple CMS V10 接口客户端。
/// 标准调用方式：
///   最新/列表： {api}?ac=detail&pg=1            （可加 t=分类id）
///   搜索：      {api}?ac=detail&wd=关键词&pg=1
///   详情：      {api}?ac=detail&ids=影片id
///   分类：      {api}?ac=list
struct CMSClient {
    var timeout: TimeInterval = 15
    /// 最大尝试轮数：首页聚合多源时调小，避免坏源拖住整页
    var maxAttempts: Int = 4

    /// 独立会话：不复用共享连接池里已被源站断开的坏连接。
    /// 若用户在「网络」里配了接口代理，搜片/测活/详情请求走该
    /// HTTP/SOCKS5 代理，播放分片仍由 AVPlayer 直连，两条路互不干扰，
    /// 这样就不用为了加载源站而开着系统代理、播放时又关掉。
    static func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        config.waitsForConnectivity = false
        config.httpMaximumConnectionsPerHost = 4
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        if let proxy = APIProxySettings.current {
            config.connectionProxyDictionary = proxy.dictionary
        }
        return URLSession(configuration: config)
    }

    /// 单次接口响应的体积上限（超出部分截断，按解析失败处理）
    private static let maxResponseBytes = 16 * 1024 * 1024

    private static func isRetryable(_ error: URLError) -> Bool {
        switch error.code {
        case .networkConnectionLost, .timedOut, .cannotConnectToHost,
             .cannotFindHost, .dnsLookupFailed, .notConnectedToInternet,
             .secureConnectionFailed, .badServerResponse:
            return true
        default:
            return false
        }
    }

    private static func describe(_ error: URLError, host: String?) -> String {
        let domain = host ?? "源站域名"
        switch error.code {
        case .networkConnectionLost:
            return "连接被中途断开（-1005，已自动重试）。网页版是服务器代请求，App 是手机直连，多为小火箭把 \(domain) 走了不通的路：关小火箭测一次，或把该域名规则在 DIRECT / PROXY 间切换再测活。"
        case .timedOut:
            return "连接源站超时（已自动重试）。确认小火箭分流让 \(domain) 走能通的路（DIRECT / PROXY 切换试），或换个网络再测活。"
        case .cannotFindHost, .dnsLookupFailed:
            return "解析不到源站域名 \(domain)（DNS 失败）。多为直连时 DNS 被干扰，试把该域名规则改 PROXY，或换网络。"
        case .secureConnectionFailed:
            return "与源站的 TLS 安全连接失败。多为直连被干扰，试把 \(domain) 规则改 PROXY；确认该源只支持 http 时，可在源管理把地址改成 http://。"
        case .notConnectedToInternet:
            return "手机当前无网络连接，联网后再测活。"
        default:
            return "连接源站失败（\(error.code.rawValue)）：\(error.localizedDescription)"
        }
    }

    private func request(source: MediaSource, queryItems: [URLQueryItem]) async throws -> CMSResponse {
        let base = source.apiURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var components = URLComponents(string: base),
              components.scheme == "http" || components.scheme == "https" else {
            throw CMSError.invalidURL
        }
        var items = components.queryItems ?? []
        items.append(contentsOf: queryItems)
        components.queryItems = items
        guard let url = components.url else { throw CMSError.invalidURL }

        // 原生 App 请求从手机本机直连源站（小火箭 DIRECT 规则下走用户自己的网络），
        // 不像网页版有服务器代请求。带浏览器式请求头；403/429 换请求头策略重试；
        // 连接被中途断开（-1005）等网络错误也重试；http 源最后一轮自动改试 https。
        // 只升级不降级：https 源绝不回退明文，避免搜索词外泄和播放地址被篡改。
        let session = Self.makeSession()
        defer { session.finishTasksAndInvalidate() }
        let attempts = max(1, maxAttempts)
        var lastStatus: Int? = nil
        var lastNetworkError: URLError? = nil
        var data: Data? = nil
        for strategy in 0..<attempts {
            try Task.checkCancellation()
            var requestURL = url
            if strategy == attempts - 1, attempts > 1,
               let upgraded = PlaybackURLClassifier.upgradedToHTTPS(url.absoluteString),
               let upgradedURL = URL(string: upgraded) {
                requestURL = upgradedURL
            }
            var request = URLRequest(url: requestURL)
            request.timeoutInterval = timeout
            BrowserHeaders.apply(to: &request, strategy: strategy, referer: base)
            do {
                let (body, response) = try await session.prefixData(for: request, limit: Self.maxResponseBytes)
                if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                    lastStatus = http.statusCode
                    if http.statusCode == 403 || http.statusCode == 429 {
                        continue
                    }
                    throw CMSError.httpStatus(http.statusCode)
                }
                data = body
                break
            } catch let error as URLError where Self.isRetryable(error) {
                lastNetworkError = error
                if strategy < attempts - 1 {
                    try await Task.sleep(nanoseconds: UInt64(600_000_000 * (strategy + 1)))
                }
            }
        }
        guard let data else {
            if let lastStatus { throw CMSError.httpStatus(lastStatus) }
            if let lastNetworkError {
                throw CMSError.network(Self.describe(lastNetworkError, host: url.host))
            }
            throw CMSError.emptyResponse
        }
        guard !data.isEmpty else { throw CMSError.emptyResponse }
        do {
            return try JSONDecoder().decode(CMSResponse.self, from: data)
        } catch {
            throw CMSError.decodingFailed
        }
    }

    private func videos(source: MediaSource, _ query: [URLQueryItem]) async throws -> [VideoItem] {
        let response = try await request(source: source, queryItems: [URLQueryItem(name: "ac", value: "detail")] + query)
        return (response.list ?? []).map { $0.toVideoItem(source: source) }
    }

    /// 最新更新 / 分类列表
    func latest(source: MediaSource, categoryID: String? = nil, page: Int = 1) async throws -> [VideoItem] {
        var query = [URLQueryItem(name: "pg", value: String(page))]
        if let categoryID, !categoryID.isEmpty {
            query.append(URLQueryItem(name: "t", value: categoryID))
        }
        return try await videos(source: source, query)
    }

    /// 关键词搜索
    func search(source: MediaSource, keyword: String, page: Int = 1) async throws -> [VideoItem] {
        try await videos(source: source, [URLQueryItem(name: "wd", value: keyword),
                                          URLQueryItem(name: "pg", value: String(page))])
    }

    /// 按 id 取详情（补全选集信息）
    func detail(source: MediaSource, vodID: String) async throws -> VideoItem? {
        try await videos(source: source, [URLQueryItem(name: "ids", value: vodID)]).first
    }

    /// 分类列表
    func categories(source: MediaSource) async throws -> [CategoryItem] {
        let query = [URLQueryItem(name: "ac", value: "list")]
        let response = try await request(source: source, queryItems: query)
        return (response.class ?? [])
            .filter { !$0.id.isEmpty && !$0.name.isEmpty }
            .map { CategoryItem(id: $0.id, name: $0.name, parentID: $0.parentID) }
    }

    /// 测活：能拿到列表数据即视为可用
    func test(source: MediaSource) async -> (ok: Bool, message: String) {
        do {
            let items = try await latest(source: source, page: 1)
            return (true, "可用，返回 \(items.count) 条数据")
        } catch {
            return (false, error.localizedDescription)
        }
    }
}

/// 接口代理设置（仅 CMS 接口请求走代理，播放直连）。
/// 存 UserDefaults，键名与「网络」页的 @AppStorage 一致。
struct APIProxySettings {
    var type: String   // "socks5" 或 "http"
    var host: String
    var port: Int
    var user: String
    var password: String

    static var current: APIProxySettings? {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: "apiProxyEnabled") else { return nil }
        let host = (defaults.string(forKey: "apiProxyHost") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // 界面默认值 1080 不会自动写入 UserDefaults，这里要给同样的默认值，否则代理会静默失效
        let port = defaults.object(forKey: "apiProxyPort") as? Int ?? 1080
        guard !host.isEmpty, port > 0, port < 65536 else { return nil }
        return APIProxySettings(
            type: defaults.string(forKey: "apiProxyType") ?? "socks5",
            host: host, port: port,
            user: defaults.string(forKey: "apiProxyUser") ?? "",
            password: KeychainStore.get(key: "apiProxyPassword"))
    }

    var dictionary: [AnyHashable: Any] {
        if type == "http" {
            var dict: [AnyHashable: Any] = [
                "HTTPEnable": 1, "HTTPProxy": host, "HTTPPort": port,
                "HTTPSEnable": 1, "HTTPSProxy": host, "HTTPSPort": port
            ]
            if !user.isEmpty {
                dict["HTTPProxyUsername"] = user
                dict["HTTPProxyPassword"] = password
                dict["HTTPSProxyUsername"] = user
                dict["HTTPSProxyPassword"] = password
            }
            return dict
        }
        var dict: [AnyHashable: Any] = [
            "SOCKSEnable": 1, "SOCKSProxy": host, "SOCKSPort": port
        ]
        if !user.isEmpty {
            dict["SOCKSUser"] = user
            dict["SOCKSPassword"] = password
        }
        return dict
    }
}
