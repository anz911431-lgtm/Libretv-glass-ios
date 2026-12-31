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
                            tuning.c("posterLoadingBgColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.06))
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
            LinearGradient(colors: [tuning.c("posterPlaceholderStartColor", fallback: Color(red: 0.75, green: 0.85, blue: 0.72)),
                                    tuning.c("posterPlaceholderEndColor", fallback: Color(red: 0.55, green: 0.72, blue: 0.62))],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            if tuning.b("showPosterPlaceholderIcon") {
                Image(systemName: "leaf.fill")
                    .font(.system(size: tuning.v("posterPlaceholderIcon")))
                    .foregroundStyle(tuning.c("posterPlaceholderIconColor", fallback: Color.white.opacity(0.85)))
            }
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
                if settings.showSourceBadge && tuning.b("showSourceBadgeTuning") {
                    Text(item.sourceName)
                        .font(.system(size: tuning.v("badgeFontSize"),
                                      weight: tuning.weight("badgeWeight")))
                        .lineLimit(1)
                        .foregroundStyle(tuning.c("sourceBadgeTextColor", fallback: Color.white))
                        .padding(.horizontal, tuning.v("badgePadH"))
                        .padding(.vertical, tuning.v("badgePadV"))
                        .background(Capsule().fill(tuning.c("sourceBadgeBgColor", fallback: Color.black).opacity(tuning.d("sourceBadgeOpacity"))))
                        .padding(tuning.v("badgeInset"))
                        .offset(x: tuning.v("badgeOffsetX"), y: tuning.v("badgeOffsetY"))
                }
                if settings.showRemarks, tuning.b("showRemarkBadgeTuning"), !item.remarks.isEmpty {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Text(item.remarks)
                                .font(.system(size: tuning.v("badgeFontSize"),
                                              weight: tuning.weight("remarkBadgeWeight")))
                                .foregroundStyle(tuning.c("remarkBadgeTextColor", fallback: Color.white))
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .padding(.horizontal, tuning.v("badgePadH"))
                                .padding(.vertical, tuning.v("badgePadV"))
                                .background(Capsule().fill(tuning.c("remarkBadgeBgColor", fallback: tuning.c("accentColor", fallback: settings.accent)).opacity(tuning.d("remarkBadgeOpacity"))))
                                .padding(tuning.v("badgeInset"))
                                .offset(x: tuning.v("badgeOffsetX"), y: tuning.v("badgeOffsetY"))
                        }
                    }
                }
            }
            // 标题固定两行高、副标题固定一行高，所有卡片等高对齐；
            // 短名居中，长名左对齐默认排版
            VStack(alignment: .leading, spacing: tuning.v("cardTextSpacing")) {
                Text(item.name)
                    .font(.system(size: tuning.v("cardTitleSize") * settings.fontScale,
                                  weight: tuning.weight("cardTitleWeight")))
                    .tracking(tuning.v("cardTitleTracking"))
                    .lineSpacing(tuning.v("cardTitleLineSpacing"))
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .multilineTextAlignment(cardTextAlignment)
                    .foregroundStyle(tuning.c("cardTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                    .frame(maxWidth: .infinity, minHeight: tuning.v("cardTitleMinHeight") * settings.fontScale,
                           alignment: cardFrameAlignment)
                if settings.showSubtitle && tuning.b("showCardSubtitleTuning") {
                    Text(item.subtitle.isEmpty ? " " : item.subtitle)
                        .font(.system(size: tuning.v("cardSubtitleSize") * settings.fontScale,
                                      weight: tuning.weight("cardSubtitleWeight")))
                        .tracking(tuning.v("cardSubtitleTracking"))
                        .foregroundStyle(tuning.c("cardSubtitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.72)))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .multilineTextAlignment(cardTextAlignment)
                        .frame(maxWidth: .infinity, alignment: cardFrameAlignment)
                }
            }
            .padding(.horizontal, tuning.v("cardTextPadH"))
            .padding(.top, tuning.v("cardTextPadTop"))
            .padding(.bottom, tuning.v("cardTextPadBottom"))
        }
        // 卡片用普通玻璃不用 interactive：同屏十几张 interactive
        // 液态玻璃一起滚动合成开销大，是首页滚动卡顿主因之一；
        // 按压反馈由 NavigationLink 本身提供
        .offset(x: tuning.v("cardContentOffsetX"), y: tuning.v("cardContentOffsetY"))
        .glassCard(interactive: false)
        .clipShape(RoundedRectangle(cornerRadius: settings.radius, style: .continuous))
    }

    private var cardTextAlignment: TextAlignment {
        switch tuning.choice("cardTextAlignmentMode") {
        case 1: return .leading
        case 2: return .center
        case 3: return .trailing
        default: return item.name.count <= 8 ? .center : .leading
        }
    }

    private var cardFrameAlignment: Alignment {
        switch tuning.choice("cardTextAlignmentMode") {
        case 1: return .topLeading
        case 2: return .top
        case 3: return .topTrailing
        default: return item.name.count <= 8 ? .top : .topLeading
        }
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
