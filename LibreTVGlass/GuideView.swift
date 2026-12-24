import SwiftUI
import UIKit

// MARK: - 使用说明（独立页，VPN 说明收纳于此，首页无常驻横幅）

struct GuideView: View {
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    guideCard(icon: "play.circle.fill", title: "快速上手") {
                        guideText("1. 到「我的 → 源管理」添加你有权使用的 Apple CMS V10 接口，地址形如 https://example.invalid/api.php/provide/vod/ ，可先点「测试连接」。本 App 不内置任何影视源。")
                        guideText("2. 首页聚合所有启用源的最新更新，搜索页跨源并发搜索并合并同名结果。")
                        guideText("3. 详情页可选线路、选集；播放页支持倍速、清晰度、画面比例、自动连播与断点续播。")
                        guideText("4. 搜索页底部可粘贴 m3u8/mp4 直达链接直接播放。")
                    }
                    guideCard(icon: "shield.lefthalf.filled", title: "VPN 与小火箭分流") {
                        guideText("原生 App 的请求从你的手机本机直连源站，不经过任何服务器。若开着 VPN 播放不了、关了又打不开其他页面，通常是源站拒绝代理出口 IP：给源站与播放 CDN 域名在小火箭里设 DIRECT 直连即可，开着 VPN 也能播，不用再来回开关。")
                        guideText("关键点：① 小火箭「全局路由」必须选「配置」，不能选「代理」，否则规则不生效；② 直连规则要放在规则列表最上面、FINAL 之前；③ 订阅配置文件改不了时，先复制一份本地副本再改；④ 视频分片和密钥常在另一个 CDN 域名上，只直连源站域名不够，本 App 打开详情/播放时会自动探测并收集这些域名。")
                        NavigationLink {
                            NetworkRulesView()
                        } label: {
                            Label("去生成小火箭分流规则", systemImage: "list.bullet.clipboard")
                        }
                        .buttonStyle(GlassButtonStyle(prominent: true))
                    }
                    guideCard(icon: "wrench.and.screwdriver.fill", title: "播放不了时排查") {
                        guideText("播放失败时 App 会先自动诊断再处理，不用你先猜：① 提取这部片全部集数、每条线路首尾集实际用到的分片/密钥 CDN 域名；② http 地址自动升级 https 重试；③ 自动切换到能播的其他线路并保留进度（「我的 → 个性化设置 → 播放器行为」里可关）；④ 网页播放页线路（如 /share/ 类地址）自动识别跳过，详情页线路列表会标「网页页」。")
                        guideText("全部线路都失败时会出现诊断面板：还没进小火箭规则的域名会逐条列出 DOMAIN-SUFFIX,域名,DIRECT，点「复制」逐条加进小火箭（规则列表最上面、FINAL 之前，全局路由选「配置」），加好后点「已加好规则，重试播放」。面板里还能一键换源搜同名片、同集续播。")
                        guideText("· 分流没问题、个别源播不了：多半是这部片的分片/密钥落在没进规则的 CDN 域名上，按诊断面板补规则即可；面板提示播放列表连不上也是这个原因。")
                        guideText("· 连接不到源站 / 源站返回 403：App 已带浏览器式请求头并换策略重试；仍被拒多为源站防盗链/地区限制，确认小火箭已给该域名设 DIRECT，或在诊断面板换源。")
                        guideText("· 提示 The network connection was lost（-1005）：网页版正常、App 不行，是因为网页版由服务器代请求，App 是手机直连，连接在半路被断。先关小火箭测活；不行再开小火箭改全局代理测。哪种能通，就把该源站域名规则改成对应的 DIRECT 或 PROXY（播放分片 CDN 仍保持 DIRECT）。App 已自动重试并互换 http/https 再试。")
                        guideText("· 有声音没画面或反之：源站编码问题，换线路或换源。")
                        guideText("· 列表加载失败但能搜：单个源接口异常，到源管理里测活，停用坏源。")
                    }
                    guideCard(icon: "rectangle.inset.filled", title: "清晰度与画面比例") {
                        guideText("清晰度：自动/最高/2160p–360p/最省流，在「我的 → 个性化设置」设默认值，播放页也能随时切换并显示当前实际分辨率与源站档位。多档源会切到对应档位播放；单档源只能限制峰值码率，界面会如实提示。")
                        guideText("画面比例：原画、1:2、4:3、16:9、21:9、9:16、1:1、本机屏幕、当前窗口、任意自定义宽高；设置里可查看本机屏幕分辨率、倍率与比例。填充方式（完整/铺满/拉伸）、缩放、偏移、亮度/对比度/饱和度也都能调。")
                    }
                    guideCard(icon: "paintpalette.fill", title: "个性化设置") {
                        guideText("「我的 → 个性化设置」：一键预设、设置搜索、实时预览；外观、布局海报、首页搜索、播放清晰度、画面比例与本机屏幕、播放器行为、备份重置共 7 组，能调的都在里面，全部实时生效并保存在本机。")
                        guideText("底部导航是液态玻璃滑块：选中项后一颗玻璃胶囊，切页弹簧滑动；按住底栏左右拖动可以拖着滑块切换页面，松手吸附到最近的标签。在个性化设置里可换成柔和色块或关闭。")
                    }
                    guideCard(icon: "iphone", title: "在手机上打开本站") {
                        guideText("这是原生 App，签名安装后从主屏幕图标直接打开即可，不需要 Safari，也不会跳到 Muse 网页版。免费 Apple ID 签名 7 天过期需续签（AltStore/SideStore 可自动续签）。")
                    }
                }
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 96)
            }
        }
        .navigationTitle("使用说明")
    }

    private func guideCard<Content: View>(icon: String, title: String,
                                          @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: icon).foregroundStyle(settings.accent)
                SectionTitle(text: title)
            }
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func guideText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13.5 * settings.fontScale))
            .foregroundStyle(.primary.opacity(0.85))
            .lineSpacing(4)
    }
}

// MARK: - 网络与 VPN（小火箭分流规则生成）

struct NetworkRulesView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @State private var copiedRule: String? = nil
    @State private var checkedRules: Set<String> = []
    @State private var probing = false
    @State private var probeMessage: String? = nil
    @AppStorage("apiProxyEnabled") private var apiProxyEnabled = false
    @AppStorage("apiProxyType") private var apiProxyType = "socks5"
    @AppStorage("apiProxyHost") private var apiProxyHost = ""
    @AppStorage("apiProxyPort") private var apiProxyPort = 1080
    @AppStorage("apiProxyUser") private var apiProxyUser = ""
    @AppStorage("apiProxyPassword") private var apiProxyPassword = ""
    @State private var proxyTesting = false
    @State private var proxyTestMessage: String? = nil

    private var rules: [String] {
        ShadowrocketRules.suffixRules(hosts: store.directHosts)
    }

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    apiProxyCard
                    stepsCard
                    rulesCard
                    hostsCard
                }
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 96)
            }
        }
        .navigationTitle("网络与 VPN")
    }

    private var apiProxyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "接口代理（推荐，免开关 VPN）")
            Text("源站接口直连常被断开、播放分片却要直连，这是来回开关代理的根源。开启后只有搜片/测活/详情请求走你填的 HTTP/SOCKS5 代理，播放始终直连，小火箭可以一直关着。需要一个能直连访问的代理端点（如自建服务器的 SOCKS5/HTTP 服务）；订阅节点的 SS/VMess 等协议 App 本身不支持。")
                .font(.system(size: 13 * settings.fontScale))
                .foregroundStyle(.secondary)
            Toggle("启用接口代理", isOn: $apiProxyEnabled)
                .font(.system(size: 14.5 * settings.fontScale))
            if apiProxyEnabled {
                Picker("类型", selection: $apiProxyType) {
                    Text("SOCKS5").tag("socks5")
                    Text("HTTP").tag("http")
                }
                .pickerStyle(.segmented)
                TextField("代理主机（IP 或域名）", text: $apiProxyHost)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Text("端口").font(.system(size: 14 * settings.fontScale))
                    TextField("1080", value: $apiProxyPort, format: .number)
                        .keyboardType(.numberPad)
                        .textFieldStyle(.roundedBorder)
                }
                TextField("用户名（可选）", text: $apiProxyUser)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                SecureField("密码（可选）", text: $apiProxyPassword)
                    .textFieldStyle(.roundedBorder)
                HStack(spacing: 10) {
                    Button {
                        Task { await testAPIProxy() }
                    } label: {
                        if proxyTesting {
                            HStack(spacing: 6) { ProgressView(); Text("测试中…") }
                        } else {
                            Text("测试代理连通性")
                        }
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                    .disabled(proxyTesting)
                    if let proxyTestMessage {
                        Text(proxyTestMessage)
                            .font(.system(size: 12.5 * settings.fontScale))
                            .foregroundStyle(.secondary)
                    }
                }
                Text("测试会经代理请求一次出口 IP 接口；通过后再去「源管理」测活。密码只存在本机。")
                    .font(.system(size: 12 * settings.fontScale))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(15)
        .glassCard()
    }

    private func testAPIProxy() async {
        proxyTesting = true
        defer { proxyTesting = false }
        guard let proxy = APIProxySettings.current else {
            proxyTestMessage = "先填主机和端口"
            return
        }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 12
        config.connectionProxyDictionary = proxy.dictionary
        let session = URLSession(configuration: config)
        let start = Date()
        do {
            let (data, response) = try await session.data(
                from: URL(string: "https://api.ipify.org?format=json")!)
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            if let http = response as? HTTPURLResponse, http.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let ip = json["ip"] as? String {
                proxyTestMessage = "通，出口 IP \(ip)，\(ms)ms"
            } else {
                proxyTestMessage = "代理返回异常，检查类型/端口"
            }
        } catch {
            proxyTestMessage = "不通：\(error.localizedDescription)"
        }
    }

    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "小火箭分流（逐步指引）")
            stepText("1. 打开小火箭，「全局路由」选「配置」，不要选「代理」。")
            stepText("2. 进入你正在用的配置文件 → 规则；订阅文件改不了时，先复制一份本地副本再改。")
            stepText("3. 把下面逐条规则添加进去，拖到规则列表最上面（FINAL 之前）。")
            stepText("4. 回到本 App 随便打开一部影片详情，App 会自动探测播放分片/密钥 CDN 域名并补进清单；有新规则时再补加一次。")
            stepText("5. 之后开着 VPN 就能直接播放，不用再来回开关。")
            Button {
                Task { await probeAllSources() }
            } label: {
                if probing {
                    HStack(spacing: 8) { ProgressView(); Text("正在探测…") }
                } else {
                    Label("探测全部源的播放域名", systemImage: "antenna.radiowaves.left.and.right")
                }
            }
            .buttonStyle(GlassButtonStyle(prominent: true))
            .disabled(probing || store.enabledSources.isEmpty)
            if let probeMessage {
                Text(probeMessage)
                    .font(.system(size: 12.5 * settings.fontScale))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var rulesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle(text: "直连规则清单")
                Spacer()
                Text("\(rules.count) 条")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
            if rules.isEmpty {
                Text("还没有可生成规则的域名。先添加影视源，并打开任意影片详情，App 会自动收集源站与播放 CDN 域名。")
                    .font(.system(size: 13 * settings.fontScale))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(rules, id: \.self) { rule in
                    HStack(spacing: 10) {
                        Button {
                            if checkedRules.contains(rule) {
                                checkedRules.remove(rule)
                            } else {
                                checkedRules.insert(rule)
                            }
                        } label: {
                            Image(systemName: checkedRules.contains(rule)
                                  ? "checkmark.square.fill" : "square")
                                .foregroundStyle(checkedRules.contains(rule)
                                                 ? settings.accent : .secondary)
                        }
                        .buttonStyle(.plain)
                        Text(rule)
                            .font(.system(size: 12.5, design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Spacer()
                        Button(copiedRule == rule ? "已复制" : "复制") {
                            UIPasteboard.general.string = rule
                            copiedRule = rule
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(settings.accent)
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 4)
                }
                Button {
                    UIPasteboard.general.string = rules.joined(separator: "\n")
                    copiedRule = "__all__"
                } label: {
                    Label(copiedRule == "__all__" ? "已复制全部" : "复制全部规则（粘到 [Rule] 正下方）",
                          systemImage: "doc.on.doc")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(GlassButtonStyle())
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var hostsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(text: "已收集域名")
                Spacer()
                if !store.discoveredHosts.isEmpty {
                    Button("清空探测记录") { store.clearDiscoveredHosts() }
                        .font(.system(size: 12.5))
                        .foregroundStyle(.orange)
                        .buttonStyle(.plain)
                }
            }
            if store.directHosts.isEmpty {
                Text("暂无。添加源后这里会出现源站域名，打开详情/播放后会补上分片与密钥 CDN 域名。")
                    .font(.system(size: 13 * settings.fontScale))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(store.directHosts, id: \.self) { host in
                    Text(host)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(.primary.opacity(0.8))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func stepText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13.5 * settings.fontScale))
            .foregroundStyle(.primary.opacity(0.85))
            .lineSpacing(4)
    }

    /// 对每个启用源取第一部影片的第一集做播放列表探测，收集 CDN 域名
    private func probeAllSources() async {
        probing = true
        probeMessage = nil
        defer { probing = false }
        let client = CMSClient(timeout: settings.requestTimeout)
        var found = 0
        for source in store.enabledSources {
            if let items = try? await client.latest(source: source, page: 1),
               let first = items.first {
                var item = first
                if item.lines.isEmpty,
                   let detailed = try? await client.detail(source: source, vodID: first.vodID) {
                    item = detailed
                }
                if let episode = item.lines.first?.episodes.first {
                    let result = await PlaylistProbe.probe(urlString: episode.url)
                    store.addDiscoveredHosts(result.hosts)
                    found += result.hosts.count
                }
            }
        }
        probeMessage = found > 0
            ? "探测完成，清单已更新。把新增规则补进小火箭即可。"
            : "没探到播放域名（源可能暂时连不上），打开任意影片详情时也会自动收集。"
    }
}
