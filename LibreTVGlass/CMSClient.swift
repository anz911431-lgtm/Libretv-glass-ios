import Foundation

enum CMSError: LocalizedError {
    case invalidURL
    case httpStatus(Int)
    case emptyResponse
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "接口地址无效"
        case .httpStatus(let code): return code == 403 ? "源站返回 HTTP 403（已换请求头重试仍被拒，多为源站防盗链/地区限制；确认小火箭已给源站域名设 DIRECT 直连，或换个源）" : "源站返回 HTTP \(code)"
        case .emptyResponse: return "源站无响应"
        case .decodingFailed: return "源站数据格式无法解析（需 Apple CMS V10 接口）"
        }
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

        // 原生 App 请求从手机本机直连源站（小火箭 DIRECT 规则下走用户自己的网络）。
        // 带浏览器式请求头；403/429 时换请求头策略重试，共 3 套。
        var lastStatus: Int? = nil
        var data: Data? = nil
        for strategy in 0..<3 {
            var request = URLRequest(url: url)
            request.timeoutInterval = timeout
            BrowserHeaders.apply(to: &request, strategy: strategy, referer: base)
            let (body, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                lastStatus = http.statusCode
                if http.statusCode == 403 || http.statusCode == 429 {
                    continue
                }
                throw CMSError.httpStatus(http.statusCode)
            }
            data = body
            break
        }
        guard let data else {
            throw CMSError.httpStatus(lastStatus ?? 403)
        }
        guard !data.isEmpty else { throw CMSError.emptyResponse }
        do {
            return try JSONDecoder().decode(CMSResponse.self, from: data)
        } catch {
            throw CMSError.decodingFailed
        }
    }

    /// 最新更新 / 分类列表
    func latest(source: MediaSource, categoryID: String? = nil, page: Int = 1) async throws -> [VideoItem] {
        var query = [URLQueryItem(name: "ac", value: "detail"),
                     URLQueryItem(name: "pg", value: String(page))]
        if let categoryID, !categoryID.isEmpty {
            query.append(URLQueryItem(name: "t", value: categoryID))
        }
        let response = try await request(source: source, queryItems: query)
        return (response.list ?? []).map { $0.toVideoItem(source: source) }
    }

    /// 关键词搜索
    func search(source: MediaSource, keyword: String, page: Int = 1) async throws -> [VideoItem] {
        let query = [URLQueryItem(name: "ac", value: "detail"),
                     URLQueryItem(name: "wd", value: keyword),
                     URLQueryItem(name: "pg", value: String(page))]
        let response = try await request(source: source, queryItems: query)
        return (response.list ?? []).map { $0.toVideoItem(source: source) }
    }

    /// 按 id 取详情（补全选集信息）
    func detail(source: MediaSource, vodID: String) async throws -> VideoItem? {
        let query = [URLQueryItem(name: "ac", value: "detail"),
                     URLQueryItem(name: "ids", value: vodID)]
        let response = try await request(source: source, queryItems: query)
        return response.list?.first?.toVideoItem(source: source)
    }

    /// 分类列表
    func categories(source: MediaSource) async throws -> [CategoryItem] {
        let query = [URLQueryItem(name: "ac", value: "list")]
        let response = try await request(source: source, queryItems: query)
        return (response.class ?? []).compactMap { item in
            guard let id = item.type_id, let name = item.type_name, !name.isEmpty else { return nil }
            return CategoryItem(id: String(id.value), name: name)
        }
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
