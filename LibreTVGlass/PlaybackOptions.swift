import SwiftUI
import UIKit

// MARK: - 清晰度

/// 清晰度偏好。实现方式：
/// - 多档 HLS（master playlist 含多个 variant）：解析档位后切到对应 variant 播放；
/// - 单档源：用 AVPlayerItem.preferredPeakBitRate 限制峰值码率，界面如实提示。
enum QualityOption: String, CaseIterable, Identifiable {
    case auto, highest, p2160, p1440, p1080, p720, p480, p360, saver

    var id: String { rawValue }

    var label: String {
        switch self {
        case .auto: return "自动"
        case .highest: return "最高"
        case .p2160: return "2160p"
        case .p1440: return "1440p"
        case .p1080: return "1080p"
        case .p720: return "720p"
        case .p480: return "480p"
        case .p360: return "360p"
        case .saver: return "最省流"
        }
    }

    /// 目标高度（像素），nil 表示不限制
    var targetHeight: Int? {
        switch self {
        case .auto, .highest: return nil
        case .p2160: return 2160
        case .p1440: return 1440
        case .p1080: return 1080
        case .p720: return 720
        case .p480: return 480
        case .p360: return 360
        case .saver: return 240
        }
    }

    /// preferredPeakBitRate（bps），0 表示不限制
    var peakBitRate: Double {
        switch self {
        case .auto, .highest: return 0
        case .p2160: return 20_000_000
        case .p1440: return 12_000_000
        case .p1080: return 8_000_000
        case .p720: return 4_500_000
        case .p480: return 1_800_000
        case .p360: return 900_000
        case .saver: return 450_000
        }
    }
}

/// HLS master playlist 里的一个档位
struct StreamVariant: Identifiable, Hashable {
    var id: String { url }
    var url: String
    var width: Int
    var height: Int
    var bandwidth: Int

    var label: String {
        if height > 0 { return "\(height)p" }
        if bandwidth > 0 { return "\(bandwidth / 1000)kbps" }
        return "档位"
    }
}

// MARK: - 画面比例

enum AspectMode: String, CaseIterable, Identifiable {
    case original   // 原画
    case ratio1_2   // 1:2
    case ratio4_3   // 4:3
    case ratio16_9  // 16:9
    case ratio21_9  // 21:9
    case ratio9_16  // 9:16
    case ratio1_1   // 1:1
    case device     // 本机屏幕
    case window     // 当前窗口
    case custom     // 自定义宽高

    var id: String { rawValue }

    var label: String {
        switch self {
        case .original: return "原画"
        case .ratio1_2: return "1:2"
        case .ratio4_3: return "4:3"
        case .ratio16_9: return "16:9"
        case .ratio21_9: return "21:9"
        case .ratio9_16: return "9:16"
        case .ratio1_1: return "1:1"
        case .device: return "本机屏幕"
        case .window: return "当前窗口"
        case .custom: return "自定义"
        }
    }

    /// 固定比例的宽/高，nil 表示运行时计算
    var fixedRatio: CGFloat? {
        switch self {
        case .ratio1_2: return 1.0 / 2.0
        case .ratio4_3: return 4.0 / 3.0
        case .ratio16_9: return 16.0 / 9.0
        case .ratio21_9: return 21.0 / 9.0
        case .ratio9_16: return 9.0 / 16.0
        case .ratio1_1: return 1.0
        case .original, .device, .window, .custom: return nil
        }
    }
}

enum FillMode: String, CaseIterable, Identifiable {
    case fit    // 完整显示（黑边）
    case fill   // 铺满裁剪
    case stretch // 拉伸变形

    var id: String { rawValue }
    var label: String {
        switch self {
        case .fit: return "完整"
        case .fill: return "铺满"
        case .stretch: return "拉伸"
        }
    }
}

// MARK: - 本机屏幕参数

struct DeviceScreenInfo {
    var pointWidth: CGFloat
    var pointHeight: CGFloat
    var scale: CGFloat
    var pixelWidth: Int { Int(pointWidth * scale) }
    var pixelHeight: Int { Int(pointHeight * scale) }
    var ratio: CGFloat { pointHeight > 0 ? pointWidth / pointHeight : 0 }
    var ratioText: String {
        guard ratio > 0 else { return "—" }
        // 以竖屏长边为基准显示，如 19.5:9
        let longOverShort = max(pointWidth, pointHeight) / max(min(pointWidth, pointHeight), 1)
        return String(format: "%.2f:1（约 %.1f:9）", Double(longOverShort), Double(longOverShort * 9))
    }

    static var current: DeviceScreenInfo {
        let screen = UIScreen.main
        return DeviceScreenInfo(pointWidth: screen.bounds.width,
                                pointHeight: screen.bounds.height,
                                scale: screen.scale)
    }
}
