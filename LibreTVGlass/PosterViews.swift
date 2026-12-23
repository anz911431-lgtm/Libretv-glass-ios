import SwiftUI

struct PosterImage: View {
    @EnvironmentObject private var settings: SettingsStore
    var urlString: String
    var cornerRadius: CGFloat = 14

    var body: some View {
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
        .aspectRatio(settings.posterRatio.value, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var placeholder: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.75, green: 0.85, blue: 0.72),
                                    Color(red: 0.55, green: 0.72, blue: 0.62)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: "leaf.fill")
                .font(.system(size: 30))
                .foregroundStyle(Color.white.opacity(0.85))
        }
    }
}

struct VideoCard: View {
    @EnvironmentObject private var settings: SettingsStore
    var item: VideoItem

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .topLeading) {
                PosterImage(urlString: item.posterURL, cornerRadius: settings.radius * 0.65)
                if settings.showSourceBadge {
                    Text(item.sourceName)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.black.opacity(0.45)))
                        .padding(6)
                }
                if settings.showRemarks, !item.remarks.isEmpty {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Text(item.remarks)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Color.white)
                                .lineLimit(1)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(settings.accent.opacity(0.88)))
                                .padding(6)
                        }
                    }
                }
            }
            Text(item.name)
                .font(.system(size: 14 * settings.fontScale, weight: .semibold))
                .lineLimit(2)
                .foregroundStyle(.primary)
            if settings.showSubtitle, !item.subtitle.isEmpty {
                Text(item.subtitle)
                    .font(.system(size: 11.5 * settings.fontScale))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(CGFloat(settings.cardPadding))
        .glassCard(interactive: true)
    }
}

struct VideoGrid: View {
    @EnvironmentObject private var settings: SettingsStore
    var items: [VideoItem]

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: CGFloat(settings.gridSpacing)),
                           count: max(2, min(settings.posterColumns, 5))),
            spacing: CGFloat(settings.gridSpacing) + 2
        ) {
            ForEach(items) { item in
                NavigationLink(value: item) {
                    VideoCard(item: item)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
