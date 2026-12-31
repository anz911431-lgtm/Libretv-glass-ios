import SwiftUI

// MARK: - 网络（小火箭分流规则生成）

struct NetworkRulesView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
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
        ShadowrocketRules.rules(hosts: store.directHosts)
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
        .glassNavigationBar()
    }

    private var apiProxyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "接口代理（推荐，免开关 VPN）")
            Text("源站接口直连常被断开、播放分片却要直连，这是来回开关代理的根源。开启后只有搜片/测活/详情请求走你填的 HTTP/SOCKS5 代理，播放始终直连，小火箭可以一直关着。需要一个能直连访问的代理端点（如自建服务器的 SOCKS5/HTTP 服务）；订阅节点的 SS/VMess 等协议 App 本身不支持。")
                .font(.system(size: 13 * settings.fontScale))
                .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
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
                    TextField("1080", value: $apiProxyPort, format: .number.grouping(.never))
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
                            .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
                    }
                }
                Text("测试会经代理请求一次出口 IP 接口；通过后再去「源管理」测活。密码存系统钥匙串，不进备份。")
                    .font(.system(size: 12 * settings.fontScale))
                    .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
            }
        }
        .padding(15)
        .glassCard()
    }

    private func testAPIProxy() async {
        proxyTesting = true
        defer { proxyTesting = false }
        guard APIProxySettings.current != nil else {
            proxyTestMessage = "先填主机和端口"
            return
        }
        // 与接口请求用同一套会话配置，测的就是实际走的那条路
        let session = CMSClient.makeSession()
        defer { session.finishTasksAndInvalidate() }
        let start = Date()
        do {
            var request = URLRequest(url: URL(string: "https://api.ipify.org?format=json")!)
            request.timeoutInterval = 12
            let (data, response) = try await session.data(for: request)
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            if let http = response as? HTTPURLResponse, http.statusCode == 200,
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let ip = json["ip"] as? String {
                proxyTestMessage = "通，出口 IP \(ip)，\(ms)ms（应是代理服务器的 IP）"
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
                    .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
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
                    .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
            }
            if rules.isEmpty {
                Text("还没有可生成规则的域名。先添加影视源，并打开任意影片详情，App 会自动收集源站与播放 CDN 域名。")
                    .font(.system(size: 13 * settings.fontScale))
                    .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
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
                                                 ? tuning.c("networkCheckedColor", fallback: tuning.c("accentColor", fallback: settings.accent))
                                                 : tuning.c("networkUncheckedColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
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
                        .foregroundStyle(tuning.c("accentColor", fallback: settings.accent))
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
                        .foregroundStyle(tuning.c("warningColor", fallback: .orange))
                        .buttonStyle(.plain)
                }
            }
            if store.directHosts.isEmpty {
                Text("暂无。添加源后这里会出现源站域名，打开详情/播放后会补上分片与密钥 CDN 域名。")
                    .font(.system(size: 13 * settings.fontScale))
                    .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
            } else {
                ForEach(store.directHosts, id: \.self) { host in
                    Text(host)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(tuning.c("networkCodeColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.8)))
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
            .foregroundStyle(tuning.c("primaryTextColor", fallback: .primary).opacity(0.85))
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
                if let episode = item.firstPlayableEpisode {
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
