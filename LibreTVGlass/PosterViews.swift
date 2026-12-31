import SwiftUI

struct PosterImage: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var urlString: String
    var cornerRadius: CGFloat = 14

    var body: some View {
        // 先用透明占位钉死宽高比，再把图片铺满裁剪，
        // 避免 AsyncImage 按原图尺寸撑爆网格列宽导致卡片重叠
        Color.clear
            .aspectRatio(settings.posterRatio.value, contentMode: .fit)
            .overlay {
                AsyncImage(url: URL(string: urlString)) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFill()
                    case .failure:
                        placeholder
                    case .empty:
                        ZStack {
                            Color.primary.opacity(0.06)
                            ProgressView()
                        }
                    @unknown default:
                        placeholder
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.75, green: 0.85, blue: 0.72),
                                    Color(red: 0.55, green: 0.72, blue: 0.62)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: "leaf.fill")
                .font(.system(size: tuning.v("posterPlaceholderIcon")))
                .foregroundStyle(Color.white.opacity(0.85))
        }
    }
}

struct VideoCard: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var item: VideoItem

    var body: some View {
        // 海报左右/顶部贴边不留余白，文字区单独留内边距
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                PosterImage(urlString: item.posterURL, cornerRadius: 0)
                if settings.showSourceBadge {
                    Text(item.sourceName)
                        .font(.system(size: tuning.v("badgeFontSize"), weight: .semibold))
                        .lineLimit(1)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, tuning.v("badgePadH"))
                        .padding(.vertical, tuning.v("badgePadV"))
                        .background(Capsule().fill(Color.black.opacity(tuning.d("sourceBadgeOpacity"))))
                        .padding(tuning.v("badgeInset"))
                }
                if settings.showRemarks, !item.remarks.isEmpty {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Text(item.remarks)
                                .font(.system(size: tuning.v("badgeFontSize"), weight: .medium))
                                .foregroundStyle(Color.white)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .padding(.horizontal, tuning.v("badgePadH"))
                                .padding(.vertical, tuning.v("badgePadV"))
                                .background(Capsule().fill(settings.accent.opacity(tuning.d("remarkBadgeOpacity"))))
                                .padding(tuning.v("badgeInset"))
                        }
                    }
                }
            }
            // 标题固定两行高、副标题固定一行高，所有卡片等高对齐；
            // 短名居中，长名左对齐默认排版
            VStack(alignment: .leading, spacing: tuning.v("cardTextSpacing")) {
                Text(item.name)
                    .font(.system(size: tuning.v("cardTitleSize") * settings.fontScale, weight: .semibold))
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .multilineTextAlignment(item.name.count <= 8 ? .center : .leading)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, minHeight: tuning.v("cardTitleMinHeight") * settings.fontScale,
                           alignment: item.name.count <= 8 ? .top : .topLeading)
                if settings.showSubtitle {
                    Text(item.subtitle.isEmpty ? " " : item.subtitle)
                        .font(.system(size: tuning.v("cardSubtitleSize") * settings.fontScale))
                        .foregroundStyle(Color.primary.opacity(0.72))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .multilineTextAlignment(item.name.count <= 8 ? .center : .leading)
                        .frame(maxWidth: .infinity,
                               alignment: item.name.count <= 8 ? .center : .leading)
                }
            }
            .padding(.horizontal, tuning.v("cardTextPadH"))
            .padding(.top, tuning.v("cardTextPadTop"))
            .padding(.bottom, tuning.v("cardTextPadBottom"))
        }
        // 卡片用普通玻璃不用 interactive：同屏十几张 interactive
        // 液态玻璃一起滚动合成开销大，是首页滚动卡顿主因之一；
        // 按压反馈由 NavigationLink 本身提供
        .glassCard(interactive: false)
        .clipShape(RoundedRectangle(cornerRadius: settings.radius, style: .continuous))
    }
}

struct VideoGrid: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var items: [VideoItem]

    var body: some View {
        LazyVGrid(columns: settings.posterGrid, spacing: CGFloat(settings.gridSpacing) + tuning.v("gridExtraSpacing")) {
            ForEach(items) { item in
                NavigationLink(value: item) {
                    VideoCard(item: item)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
