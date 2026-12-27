import SwiftUI
import UIKit

// MARK: - 使用说明（独立页，VPN 说明收纳于此，首页无常驻横幅）

/// 使用说明主题（首页玻璃按钮菜单与说明页共用）
let guideTopicTitles = ["快速上手", "播放与观影体验", "网络与分流",
                        "播放不了时排查", "个性化与液态玻璃", "安装、更新与续签"]

struct GuideView: View {
    @EnvironmentObject private var settings: SettingsStore
    @State private var expanded: Set<String>   // 默认全部收起；从菜单选主题进入则展开该主题

    init(initialNode: String? = nil) {
        _expanded = State(initialValue: initialNode.map { [$0] } ?? [])
    }

    private struct Node: Identifiable {
        let title: String
        let icon: String
        let children: [(String, String)]   // 子节点标题, 内容
        var id: String { title }
    }

    private var nodes: [Node] {[
        Node(title: "快速上手", icon: "play.circle.fill", children: [
            ("添加影视源", "到「我的 → 源管理」添加你有权使用的 Apple CMS V10 接口，地址形如 https://example.invalid/api.php/provide/vod/ ，可先点「测试连接」。本 App 不内置任何影视源。"),
            ("首页与搜索", "首页聚合所有启用源的最新更新并增量加载；搜索页跨源并发搜索并合并同名结果。"),
            ("详情与播放", "详情页可选线路、选集；播放页支持倍速、清晰度、画面比例、全屏横屏、自动连播与断点续播。"),
            ("直达链接", "搜索页底部可粘贴视频链接直接播放（自动从整段文字里提取网址），支持 m3u8/mp4/mov/m4v；mkv/avi/flv 等格式系统播放器不支持，会如实提示。"),
        ]),
        Node(title: "播放与观影体验", icon: "play.rectangle.fill", children: [
            ("全屏 / 横屏", "播放页控制栏点全屏按钮进入横屏全屏，点右上角按钮退出回竖屏；全屏里可暂停、快退快进、下一集。"),
            ("清晰度", "自动/最高/2160p–360p/最省流，设置里设默认值、播放页随时切换并显示实际分辨率。多档源切对应档位；单档源只能限制峰值码率，界面会如实提示。"),
            ("画面比例", "原画、1:2、4:3、16:9、21:9、9:16、1:1、本机屏幕、当前窗口、任意自定义宽高；填充方式（完整/铺满/拉伸）、缩放、偏移、亮度/对比度/饱和度都能调。"),
            ("倍速与连播", "0.75–3 倍速、长按倍速、自动连播下一集、断点续播都在播放页与设置「播放器行为」里。"),
        ]),
        Node(title: "网络与分流", icon: "shield.lefthalf.filled", children: [
            ("为什么要分流", "原生 App 请求从手机本机直连源站。源接口域名常需走代理才连得上，播放分片/密钥 CDN 则常拒绝代理出口需直连，两类域名分开走才稳。"),
            ("小火箭关键设置", "① 全局路由选「配置」不能选「代理」；② 分流规则放在列表最上面、FINAL 之前；③ 订阅配置改不了时复制本地副本再改；④ 分片 CDN 域名与源站不同，App 诊断面板会给出要补的规则。"),
            ("接口代理（免开关 VPN）", "「我的 → 设置 → 网络 → 接口代理」填你自己的 SOCKS5/HTTP 代理后，搜片/测活/详情走代理、播放直连，不用再开关小火箭；填完点「测试代理连通性」验证。"),
            ("生成分流规则", "到「我的 → 设置 → 网络」可按当前源自动生成小火箭规则并逐条复制。"),
        ]),
        Node(title: "播放不了时排查", icon: "wrench.and.screwdriver.fill", children: [
            ("自动诊断", "播放失败先自动诊断：提取全部集数与每条线路首尾集的分片/密钥 CDN 域名、http 自动升级 https、自动切换能播线路并保留进度（设置里可关）、网页播放页线路自动跳过并标注。"),
            ("诊断面板补规则", "全部线路失败时面板逐条列出 DOMAIN-SUFFIX,域名,DIRECT，复制加进小火箭（最上面、FINAL 之前），再点「已加好规则，重试播放」；也能一键换源搜同名片同集续播。"),
            ("连接被断开 -1005", "网页版正常 App 不行，是手机直连在半路被断。关小火箭测活、不行再全局代理测，哪种通就把该源接口域名改成对应 DIRECT/PROXY，分片 CDN 保持 DIRECT。"),
            ("403 / 连不上源站", "App 已带浏览器式请求头并换策略重试；仍被拒多为防盗链/地区限制，确认分流或换源。"),
            ("有声无画或反之", "源站编码问题，换线路或换源。列表加载失败但能搜：到源管理测活停用坏源。"),
        ]),
        Node(title: "个性化与液态玻璃", icon: "paintpalette.fill", children: [
            ("设置总览", "「我的 → 设置」下按总类进入子页面调节：一键预设、液态玻璃预览、外观、布局与海报、首页与搜索、播放清晰度、画面比例与本机屏幕、播放器行为、备份与重置、网络，实时生效保存在本机。"),
            ("底部液态玻璃滑块", "选中项后一颗玻璃胶囊，静止时仅选中项高亮；按住底栏拖动可拖着滑块切页，拖动中图标按距离放大、镜片按速度拉伸，松手吸附最近标签。设置里可换柔和色块或关闭。"),
            ("备份与重置", "设置里可导出/导入源与偏好备份，覆盖安装前建议先导出一份兜底。"),
        ]),
        Node(title: "安装、更新与续签", icon: "iphone", children: [
            ("打开方式", "原生 App，签名安装后从主屏幕图标直接打开，不需要 Safari。"),
            ("检查更新", "「我的 → 检查更新」进入版本页查看当前版本特点并检查 GitHub 最新版，覆盖安装数据保留。"),
            ("7 天续签", "免费 Apple ID 签名 7 天过期，SideStore 可自动续签；续签/更新时需连 SideStore 本地 VPN（StosVPN/WireGuard），与小火箭冲突时先下载 IPA 再切换 VPN 导入安装。"),
            ("证书注意", "Sideloadly、iloader、SideStore 各占一张开发证书会互相吊销，只保留 iloader + SideStore 一条链。"),
        ]),
    ]}

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                // 大玻璃框 + 分隔线：全部主题在一个大框内
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(nodes.enumerated()), id: \.element.id) { index, node in
                        nodeCard(node)
                        if index < nodes.count - 1 {
                            Divider().padding(.leading, 46)
                        }
                    }
                }
                .padding(.vertical, 4)
                .glassCard()
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("使用说明")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func nodeCard(_ node: Node) -> some View {
        let isOpen = expanded.contains(node.title)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.85)) {
                    if isOpen { expanded.remove(node.title) }
                    else { expanded.insert(node.title) }
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: node.icon).foregroundStyle(settings.accent)
                    Text(node.title)
                        .font(.system(size: 16 * settings.fontScale, weight: .semibold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Text("\(node.children.count) 项")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.primary.opacity(0.55))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.primary.opacity(0.55))
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                }
                .padding(16)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isOpen {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(node.children.enumerated()), id: \.offset) { _, child in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 7) {
                                Circle().fill(settings.accent).frame(width: 6, height: 6)
                                Text(child.0)
                                    .font(.system(size: 14 * settings.fontScale, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }
                            Text(child.1)
                                .font(.system(size: 13.5 * settings.fontScale))
                                .foregroundStyle(Color.primary.opacity(0.82))
                                .lineSpacing(4)
                                .padding(.leading, 13)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 网络（小火箭分流规则生成）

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
    @State private var apiProxyPassword = KeychainStore.get(key: "apiProxyPassword")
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
                .padding(.bottom, 24)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .dismissKeyboardOnTap()
        .navigationTitle("网络")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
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
                SecureField("密码（可选，存钥匙串）", text: $apiProxyPassword)
                    .onChange(of: apiProxyPassword) { _, v in
                        KeychainStore.set(v, key: "apiProxyPassword")
                    }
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
                Text("测试会经代理请求一次出口 IP 接口；通过后再去「源管理」测活。密码存系统钥匙串，不进备份。")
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
                            SecureClipboard.copy(rule)
                            copiedRule = rule
                        }
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(settings.accent)
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 4)
                }
                Button {
                    SecureClipboard.copy(rules.joined(separator: "\n"))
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
