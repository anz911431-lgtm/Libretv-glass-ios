import SwiftUI

// MARK: - 使用说明（独立页，VPN 说明收纳于此，首页无常驻横幅）

/// 使用说明主题（首页玻璃按钮菜单与说明页共用）
let guideTopicTitles = ["快速上手", "播放与观影体验", "网络说明",
                        "播放常见问题", "个性化与液态玻璃", "安装、更新与续签"]

struct GuideView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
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
        Node(title: "网络说明", icon: "shield.lefthalf.filled", children: [
            ("为什么要分流", "原生 App 请求从手机本机直连源站。源接口域名常需走代理才连得上，播放分片/密钥 CDN 则常拒绝代理出口需直连，两类域名分开走才稳。"),
            ("代理软件关键设置", "① 在代理软件里选按规则/配置分流，不要全局代理；② 分流规则放在列表最上面、兜底规则（FINAL）之前；③ 订阅配置改不了时复制本地副本再改；④ 分片 CDN 域名与源站不同，App 诊断面板会给出要补的规则（DOMAIN-SUFFIX 形式，多数代理软件通用）。"),
            ("接口代理（免开关 VPN）", "「我的 → 设置 → 网络 → 接口代理」填你自己的 SOCKS5/HTTP 代理后，搜片/测活/详情走代理、播放直连，不用再开关代理软件；填完点「测试代理连通性」验证。"),
            ("生成分流规则", "到「我的 → 设置 → 网络」可按当前源自动生成分流规则并逐条复制到代理软件。"),
        ]),
        Node(title: "播放常见问题", icon: "wrench.and.screwdriver.fill", children: [
            ("自动诊断", "播放失败先自动诊断：提取全部集数与每条线路首尾集的分片/密钥 CDN 域名、http 自动升级 https、自动切换能播线路并保留进度（设置里可关）、网页播放页线路自动跳过并标注。"),
            ("诊断面板补规则", "全部线路失败时面板逐条列出 DOMAIN-SUFFIX,域名,DIRECT，复制加进代理软件（最上面、兜底规则之前），再点「已加好规则，重试播放」；也能一键换源搜同名片同集续播。"),
            ("连接被断开 -1005", "网页版正常 App 不行，是手机直连在半路被断。关代理软件测活、不行再全局代理测，哪种通就把该源接口域名改成对应 DIRECT/PROXY，分片 CDN 保持 DIRECT。"),
            ("403 / 连不上源站", "App 已带浏览器式请求头并换策略重试；仍被拒多为防盗链/地区限制，确认分流或换源。"),
            ("有声无画或反之", "源站编码问题，换线路或换源。列表加载失败但能搜：到源管理测活停用坏源。"),
        ]),
        Node(title: "个性化与液态玻璃", icon: "paintpalette.fill", children: [
            ("设置总览", "「我的 → 设置」下按总类进入子页面调节：一键预设、液态玻璃预览、外观、布局与海报、首页与搜索、播放清晰度、画面比例与本机屏幕、播放器行为、备份与重置、网络，实时生效保存在本机。"),
            ("底部标签栏", "使用系统原生标签栏，iOS 26 上为液态玻璃效果。"),
            ("备份与重置", "源、收藏与历史在「源管理」导出/导入（密码加密）；界面偏好在「设置 → 备份与重置」。覆盖安装前建议先导出一份兜底。"),
        ]),
        Node(title: "安装、更新与续签", icon: "iphone", children: [
            ("打开方式", "原生 App，签名安装后从主屏幕图标直接打开，不需要 Safari。"),
            ("检查更新", "「我的 → 检查更新」进入版本页查看当前版本特点并检查 GitHub 最新版，覆盖安装数据保留。"),
            ("7 天续签", "免费 Apple ID 签名 7 天过期，SideStore 可自动续签；续签/更新时需连 SideStore 本地 VPN（StosVPN/WireGuard），与代理软件冲突时先下载 IPA 再切换 VPN 导入安装。"),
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
                            Divider().background(tuning.c("dividerColor", fallback: Color.clear)).padding(.leading, tuning.v("guideDividerLeading"))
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
        .glassNavigationBar()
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
                    Image(systemName: node.icon).foregroundStyle(tuning.c("guideIconColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                    Text(node.title)
                        .font(.system(size: tuning.v("guideTitleSize") * settings.fontScale,
                                      weight: tuning.weight("guideTitleWeight")))
                        .foregroundStyle(tuning.c("guideTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                    Spacer()
                    Text("\(node.children.count) 项")
                        .font(.system(size: 12))
                        .foregroundStyle(tuning.c("guideMetaColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.55)))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tuning.c("guideMetaColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.55)))
                        .rotationEffect(.degrees(isOpen ? 90 : 0))
                }
                .padding(tuning.v("guideRowPadding"))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if isOpen {
                VStack(alignment: .leading, spacing: tuning.v("guideChildSpacing")) {
                    ForEach(Array(node.children.enumerated()), id: \.offset) { _, child in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 7) {
                                if tuning.b("showGuideBullet") {
                                    Circle().fill(tuning.c("guideBulletColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
                                        .frame(width: tuning.v("guideBulletSize"), height: tuning.v("guideBulletSize"))
                                }
                                Text(child.0)
                                    .font(.system(size: tuning.v("guideChildTitleSize") * settings.fontScale,
                                                  weight: tuning.weight("guideChildTitleWeight")))
                                    .foregroundStyle(tuning.c("guideChildTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                            }
                            Text(child.1)
                                .font(.system(size: tuning.v("guideBodySize") * settings.fontScale))
                                .foregroundStyle(tuning.c("guideBodyColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.82)))
                                .lineSpacing(tuning.v("guideBodyLineSpacing"))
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
