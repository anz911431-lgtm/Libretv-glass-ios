import SwiftUI

/// 「我的」与设置入口共用的菜单行
struct MenuRow: View {
    @EnvironmentObject private var settings: SettingsStore
    var icon: String
    var title: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 19))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(LinearGradient(colors: [settings.accent.opacity(0.75), settings.accent],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                )
            Text(title)
                .font(.system(size: 16 * settings.fontScale, weight: .semibold))
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

// MARK: - 我的

struct MineView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 整体大框式：全部入口在一个大玻璃卡内，Divider 分隔
                    VStack(spacing: 0) {
                        NavigationLink {
                            GuideView()
                        } label: {
                            MenuRow(icon: "book.fill", title: "使用说明")
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 70)
                        NavigationLink {
                            SourcesView()
                        } label: {
                            MenuRow(icon: "antenna.radiowaves.left.and.right", title: "源管理")
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 70)
                        NavigationLink {
                            SettingsHubView()
                        } label: {
                            MenuRow(icon: "gearshape.fill", title: "设置")
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 70)
                        NavigationLink {
                            VersionDetailView()
                        } label: {
                            MenuRow(icon: "arrow.triangle.2.circlepath", title: "检查更新")
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 4)
                    .glassCard()

                    statsCard

                    Text("LibreTV Glass · 本地收藏与历史只保存在你的手机上。本 App 不内置任何影视源，请只添加你有权使用的接口。")
                        .font(.system(size: 12 * settings.fontScale))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("我的")
        .glassNavigationBar()
    }

    private var statsCard: some View {
        HStack(spacing: 0) {
            statItem(value: "\(store.sources.count)", label: "影视源")
            statItem(value: "\(store.favorites.count)", label: "收藏")
            statItem(value: "\(store.history.count)", label: "看过")
        }
        .padding(.vertical, 18)
        .glassCard()
    }

    private func statItem(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 24 * settings.fontScale, weight: .bold, design: .rounded))
                .foregroundStyle(settings.accent)
            Text(label)
                .font(.system(size: 12.5 * settings.fontScale))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 版本详情与检查更新

struct VersionDetailView: View {
    @EnvironmentObject private var settings: SettingsStore
    @Environment(\.openURL) private var openURL
    @State private var checkingUpdate = false
    @State private var updateMessage: String? = nil
    @State private var hasNewer = false

    private var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }
    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
    }

    /// 本版特点（与 CHANGELOG 当前版本小节同步维护）
    private let features: [String] = [
        "历史清空入口上移，详情简介与选集换位，单集选集无分隔线",
        "音量/分辨率面板从按钮正上方引出，进度与音量滑块统一样式",
        "底栏图标统一空心描边，「我的」统计框与入口框换位",
        "搜索支持拼音/首字母/同音字容错与多字段加权，同名去重合并",
        "设置滑块头改扁平椭圆；全屏平滑旋转进出，左上角返回箭头",
    ]

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(spacing: 8) {
                        Image(systemName: "tv.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(settings.accent)
                        Text("LibreTV Glass")
                            .font(.system(size: 20 * settings.fontScale, weight: .bold))
                        Text("当前版本 v\(currentVersion)（构建 \(buildNumber)）")
                            .font(.system(size: 14 * settings.fontScale))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .glassCard()

                    VStack(alignment: .leading, spacing: 0) {
                        Text("本版特点")
                            .font(.system(size: 16 * settings.fontScale, weight: .bold))
                            .padding(.horizontal, 18)
                            .padding(.top, 16)
                            .padding(.bottom, 8)
                        ForEach(Array(features.enumerated()), id: \.offset) { index, feature in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(settings.accent)
                                    .font(.system(size: 14))
                                    .padding(.top, 2)
                                Text(feature)
                                    .font(.system(size: 14 * settings.fontScale))
                                    .foregroundStyle(.primary.opacity(0.88))
                                    .lineSpacing(3)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            if index < features.count - 1 {
                                Divider().padding(.leading, 46)
                            }
                        }
                        Spacer(minLength: 8)
                    }
                    .padding(.bottom, 8)
                    .glassCard()

                    if let updateMessage {
                        Text(updateMessage)
                            .font(.system(size: 13.5 * settings.fontScale))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    Button {
                        Task { await checkForUpdate() }
                    } label: {
                        if checkingUpdate {
                            HStack(spacing: 8) { ProgressView(); Text("正在检查…") }
                                .frame(maxWidth: .infinity)
                        } else {
                            Text("检查更新").frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                    .disabled(checkingUpdate)
                    if hasNewer {
                        Button("打开发布页下载新版") {
                            if let url = URL(string: "https://github.com/anz911431-lgtm/Libretv-glass-ios/releases/latest") {
                                openURL(url)
                            }
                        }
                        .buttonStyle(GlassButtonStyle())
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("检查更新")
        .glassNavigationBar()
    }

    private func checkForUpdate() async {
        checkingUpdate = true
        defer { checkingUpdate = false }
        guard let url = URL(string: "https://api.github.com/repos/anz911431-lgtm/Libretv-glass-ios/releases/latest") else { return }
        var request = URLRequest(url: url)
        request.setValue("LibreTVGlass", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 12
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String else {
                updateMessage = "暂时查不到新版（仓库需公开且已发布 Release）"
                return
            }
            let latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
            hasNewer = Self.isNewer(latest, than: currentVersion)
            updateMessage = hasNewer
                ? "发现新版 v\(latest)，当前 v\(currentVersion)，下载后覆盖安装即可，数据保留。"
                : "已是最新版 v\(currentVersion)"
        } catch {
            updateMessage = "检查失败：\(error.localizedDescription)"
        }
    }

    private static func isNewer(_ a: String, than b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }
}
