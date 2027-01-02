import SwiftUI
import UIKit
import PhotosUI
import ImageIO

// MARK: - 调参面板（临时工具）
// 用户没有 Mac 无法实时预览，用本面板在真机上拖动滑杆实时调
// 全 App 的视觉/手感数值，调好后复制参数发回，再把数值写死
// 进正式版，届时本文件与各 View 的 tuning 读取可整体移除。
// 每个参数默认值 = 接入前的代码现值，不调时界面与之前一致。

struct TuningParam: Identifiable {
    var key: String
    var group: String
    var name: String
    var defaultValue: Double
    var range: ClosedRange<Double>
    var step: Double
    var id: String { key }

    /// 给作者看的详细说明：这项控制什么、调大调小分别什么效果
    var detail: String {
        let effect: String
        if name.contains("偏移") {
            effect = "调大向右/向下移，调小（负数）向左/向上移，0 为原位"
        } else if name.contains("透明") || name.contains("不透明") {
            effect = "调大更实、更遮背景，调小更透、更融背景"
        } else if name.contains("间距") || name.contains("间隔") {
            effect = "调大元素之间更松散，调小更紧凑"
        } else if name.contains("字号") || name.contains("字体") || name.contains("大小") {
            effect = "调大更醒目但占地方，调小更精致但费眼"
        } else if name.contains("圆角") {
            effect = "调大更圆润柔和，调小更方正利落"
        } else if name.contains("时长") || name.contains("时间") || name.contains("冷却") {
            effect = "调大动画/等待更慢更稳，调小更跟手但可能抖"
        } else if name.contains("阈值") || name.contains("距离") {
            effect = "调大需要滑更远才触发，调小更灵敏"
        } else if name.contains("模糊") {
            effect = "调大背景更虚、前景更突出，调小背景更清晰"
        } else if name.contains("缩放") || name.contains("倍") {
            effect = "调大整体放大，调小整体缩小"
        } else if name.contains("宽") || name.contains("高") || name.contains("粗") || name.contains("厚") {
            effect = "调大更粗壮醒目，调小更纤细轻盈"
        } else if name.contains("弹簧") || name.contains("阻尼") {
            effect = "影响动画弹性手感，调大更弹/更稳，调小更软/更晃"
        } else {
            effect = "调大增强该效果，调小减弱该效果"
        }
        return "「\(group)」分组，控制\(name)。\(effect)。范围 \(range.lowerBound)–\(range.upperBound)，步进 \(step)，默认 \(defaultValue)。"
    }
}


struct TuningColorParam: Identifiable {
    var key: String
    var group: String
    var name: String
    /// 代表性默认值（动态色如强调色/系统文字色以此展示，未覆盖时实际跟随原逻辑）
    var defaultRGBA: [Double]
    var defaultDescription: String
    var id: String { key }
    var defaultColor: Color {
        Color(red: defaultRGBA[0], green: defaultRGBA[1],
              blue: defaultRGBA[2], opacity: defaultRGBA[3])
    }
}

struct TuningBoolParam: Identifiable {
    var key: String
    var group: String
    var name: String
    var defaultValue: Bool
    var id: String { key }
}

struct TuningChoiceParam: Identifiable {
    var key: String
    var group: String
    var name: String
    var options: [String]
    var defaultIndex: Int
    var id: String { key }
}

final class TuningStore: ObservableObject {
    static let baseParams: [TuningParam] = [
        TuningParam(key: "tabIconSize", group: "底栏与顶部", name: "底栏图标大小", defaultValue: 20, range: 8...50, step: 1),
        TuningParam(key: "launchIconSize", group: "底栏与顶部", name: "启动页图标大小", defaultValue: 44, range: 13...88, step: 1),
        TuningParam(key: "launchTitleSize", group: "底栏与顶部", name: "启动页标题字号", defaultValue: 20, range: 6.0...40.0, step: 0.5),
        TuningParam(key: "launchSpacing", group: "底栏与顶部", name: "启动页元素间距", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "navHideThreshold", group: "底栏与顶部", name: "顶部隐藏累计滚动距离", defaultValue: 75, range: 33...220, step: 1),
        TuningParam(key: "navShowThreshold", group: "底栏与顶部", name: "顶部显示位置(距顶)", defaultValue: 10, range: 0...80, step: 1),
        TuningParam(key: "navAnimDuration", group: "底栏与顶部", name: "顶部显隐动画时长(秒)", defaultValue: 0.05, range: 0.05...1.2, step: 0.05),
        TuningParam(key: "navCooldown", group: "底栏与顶部", name: "顶部显隐冷却(秒)", defaultValue: 0.15, range: 0...2, step: 0.05),
        TuningParam(key: "homeSpacing", group: "首页与分类", name: "首页区块间距", defaultValue: 16, range: 4.8...32.0, step: 0.5),
        TuningParam(key: "homeBottomPadding", group: "首页与分类", name: "首页底部留白", defaultValue: 24, range: 7...48, step: 1),
        TuningParam(key: "homeLoadingPadding", group: "首页与分类", name: "首页加载指示上下边距", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "categorySpacing", group: "首页与分类", name: "分类胶囊间距", defaultValue: 8.4, range: 2.4...16.0, step: 0.5),
        TuningParam(key: "categoryFontSize", group: "首页与分类", name: "分类胶囊字号", defaultValue: 13.5, range: 4.0...27.0, step: 0.5),
        TuningParam(key: "categoryPadH", group: "首页与分类", name: "分类胶囊左右内边距", defaultValue: 15, range: 4.5...30.0, step: 0.5),
        TuningParam(key: "categoryPadV", group: "首页与分类", name: "分类胶囊上下内边距", defaultValue: 8, range: 2.4...16.0, step: 0.5),
        TuningParam(key: "categorySelectedScale", group: "首页与分类", name: "分类选中放大倍数", defaultValue: 1.04, range: 0.9...1.3, step: 0.01),
        TuningParam(key: "categoryStrokeOpacity", group: "首页与分类", name: "分类胶囊描边不透明度", defaultValue: 0.4, range: 0...1, step: 0.01),
        TuningParam(key: "categorySpringResponse", group: "首页与分类", name: "分类切换弹簧响应", defaultValue: 0.42, range: 0...1, step: 0.01),
        TuningParam(key: "categorySpringDamping", group: "首页与分类", name: "分类切换弹簧阻尼", defaultValue: 0.78, range: 0...1, step: 0.01),
        TuningParam(key: "categorySelectSpring", group: "首页与分类", name: "选分类弹簧响应", defaultValue: 0.4, range: 0...1, step: 0.01),
        TuningParam(key: "searchPageSpacing", group: "搜索", name: "搜索页区块间距", defaultValue: 16, range: 4.8...32.0, step: 0.5),
        TuningParam(key: "searchBarSpacing", group: "搜索", name: "搜索栏与按钮间距", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "searchBarInnerSpacing", group: "搜索", name: "搜索栏内部间距", defaultValue: 8, range: 2.4...16.0, step: 0.5),
        TuningParam(key: "searchBarPadH", group: "搜索", name: "搜索栏左右内边距", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "searchBarPadV", group: "搜索", name: "搜索栏上下内边距", defaultValue: 12, range: 3.6...24.0, step: 0.5),
        TuningParam(key: "searchHistoryTitleSize", group: "搜索", name: "历史搜索标题字号", defaultValue: 13, range: 3.9...26.0, step: 0.5),
        TuningParam(key: "searchChipFontSize", group: "搜索", name: "历史词胶囊字号", defaultValue: 13, range: 3.9...26.0, step: 0.5),
        TuningParam(key: "searchChipPadH", group: "搜索", name: "历史词左右内边距", defaultValue: 12, range: 3.6...24.0, step: 0.5),
        TuningParam(key: "searchChipPadV", group: "搜索", name: "历史词上下内边距", defaultValue: 7, range: 2.1...14.0, step: 0.5),
        TuningParam(key: "searchChipSpacing", group: "搜索", name: "历史词间距", defaultValue: 8, range: 2.4...16.0, step: 0.5),
        TuningParam(key: "searchSpringResponse", group: "搜索", name: "搜索按钮出现弹簧响应", defaultValue: 0.47, range: 0...1, step: 0.01),
        TuningParam(key: "badgeFontSize", group: "海报卡", name: "角标字号", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "badgePadH", group: "海报卡", name: "角标左右内边距", defaultValue: 7, range: 2.1...14.0, step: 0.5),
        TuningParam(key: "badgePadV", group: "海报卡", name: "角标上下内边距", defaultValue: 3, range: 0.9...6.6, step: 0.01),
        TuningParam(key: "badgeInset", group: "海报卡", name: "角标距卡片边距", defaultValue: 6, range: 1.8...12.0, step: 0.5),
        TuningParam(key: "sourceBadgeOpacity", group: "海报卡", name: "来源角标背景不透明度", defaultValue: 0.45, range: 0...1, step: 0.01),
        TuningParam(key: "remarkBadgeOpacity", group: "海报卡", name: "备注角标背景不透明度", defaultValue: 0.88, range: 0...1, step: 0.01),
        TuningParam(key: "cardTitleSize", group: "海报卡", name: "卡片标题字号", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "cardTitleMinHeight", group: "海报卡", name: "卡片标题区最小高度", defaultValue: 36, range: 11...72, step: 1),
        TuningParam(key: "cardSubtitleSize", group: "海报卡", name: "卡片副标题字号", defaultValue: 11.5, range: 3.4...23.0, step: 0.5),
        TuningParam(key: "cardTextSpacing", group: "海报卡", name: "卡片文字行间距", defaultValue: 4, range: 1.2...8.0, step: 0.5),
        TuningParam(key: "cardTextPadH", group: "海报卡", name: "卡片文字左右内边距", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "cardTextPadTop", group: "海报卡", name: "卡片文字上内边距", defaultValue: 8, range: 2.4...16.0, step: 0.5),
        TuningParam(key: "cardTextPadBottom", group: "海报卡", name: "卡片文字下内边距", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "posterPlaceholderIcon", group: "海报卡", name: "海报占位图标大小", defaultValue: 30, range: 9...60, step: 1),
        TuningParam(key: "gridExtraSpacing", group: "海报卡", name: "网格额外行间距", defaultValue: 2, range: 0...20, step: 1),
        TuningParam(key: "detailSpacing", group: "详情", name: "详情页区块间距", defaultValue: 18, range: 5.4...36.0, step: 0.5),
        TuningParam(key: "detailPadding", group: "详情", name: "详情页边距", defaultValue: 16, range: 4.8...32.0, step: 0.5),
        TuningParam(key: "detailBottomPadding", group: "详情", name: "详情页底部留白", defaultValue: 30, range: 9...60, step: 1),
        TuningParam(key: "detailHeaderSpacing", group: "详情", name: "详情头图与文字间距", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "detailPosterWidth", group: "详情", name: "详情海报宽度", defaultValue: 118, range: 35...236, step: 1),
        TuningParam(key: "detailPosterRadiusFactor", group: "详情", name: "详情海报圆角系数", defaultValue: 0.6, range: 0...1.5, step: 0.05),
        TuningParam(key: "detailTitleSize", group: "详情", name: "详情标题字号", defaultValue: 20, range: 6.0...40.0, step: 0.5),
        TuningParam(key: "detailMetaSize", group: "详情", name: "详情副标题字号", defaultValue: 13, range: 3.9...26.0, step: 0.5),
        TuningParam(key: "detailSubMetaSize", group: "详情", name: "详情演员导演字号", defaultValue: 12.5, range: 3.8...25.0, step: 0.5),
        TuningParam(key: "detailSourceSize", group: "详情", name: "详情小字字号（来源/线路说明）", defaultValue: 12, range: 3.6...24.0, step: 0.5),
        TuningParam(key: "detailTextSpacing", group: "详情", name: "详情文字行间距", defaultValue: 7, range: 2.1...14.0, step: 0.5),
        TuningParam(key: "detailActionSpacing", group: "详情", name: "详情按钮间距", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "detailCardPadding", group: "详情", name: "详情卡片内边距", defaultValue: 16, range: 4.8...32.0, step: 0.5),
        TuningParam(key: "lineSectionSpacing", group: "详情", name: "线路区内部间距", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "episodeSectionSpacing", group: "详情", name: "选集区内部间距", defaultValue: 12, range: 3.6...24.0, step: 0.5),
        TuningParam(key: "episodeCellMinHeight", group: "详情", name: "选集格子最小高度", defaultValue: 46, range: 14...92, step: 1),
        TuningParam(key: "episodeSingleMinHeight", group: "详情", name: "单集框最小高度", defaultValue: 52, range: 16...104, step: 1),
        TuningParam(key: "episodeFontSize", group: "详情", name: "选集字号", defaultValue: 13, range: 3.9...26.0, step: 0.5),
        TuningParam(key: "episodeCellPadV", group: "详情", name: "选集格子上下内边距", defaultValue: 6, range: 1.8...12.0, step: 0.5),
        TuningParam(key: "introFontSize", group: "详情", name: "简介字号", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "introLineSpacing", group: "详情", name: "简介行距", defaultValue: 5, range: 1.5...10.0, step: 0.5),
        TuningParam(key: "introSpacing", group: "详情", name: "简介区内部间距", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "overlayDimOpacity", group: "播放器", name: "控制层背景变暗不透明度", defaultValue: 0.25, range: 0...1, step: 0.01),
        TuningParam(key: "hudIconSize", group: "播放器", name: "音量亮度提示图标大小", defaultValue: 22, range: 7...44, step: 1),
        TuningParam(key: "hudFontSize", group: "播放器", name: "音量亮度提示字号", defaultValue: 13, range: 3.9...26.0, step: 0.5),
        TuningParam(key: "hudPadH", group: "播放器", name: "提示框左右内边距", defaultValue: 18, range: 5.4...36.0, step: 0.5),
        TuningParam(key: "hudPadV", group: "播放器", name: "提示框上下内边距", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "hudRadius", group: "播放器", name: "提示框圆角", defaultValue: 16, range: 4.8...32.0, step: 0.5),
        TuningParam(key: "hudBgOpacity", group: "播放器", name: "提示框背景不透明度", defaultValue: 0.55, range: 0...1, step: 0.01),
        TuningParam(key: "centerButtonSpacing", group: "播放器", name: "中央按钮间距", defaultValue: 34, range: 10...68, step: 1),
        TuningParam(key: "seekIconSize", group: "播放器", name: "快退快进图标大小", defaultValue: 24, range: 7...48, step: 1),
        TuningParam(key: "playIconSize", group: "播放器", name: "播放暂停图标大小", defaultValue: 34, range: 10...68, step: 1),
        TuningParam(key: "nextIconSize", group: "播放器", name: "下一集图标大小", defaultValue: 22, range: 7...44, step: 1),
        TuningParam(key: "backIconSize", group: "播放器", name: "全屏返回箭头大小", defaultValue: 19, range: 5.7...38.0, step: 0.5),
        TuningParam(key: "controlIconSize", group: "播放器", name: "底部控制图标大小", defaultValue: 15, range: 4.5...30.0, step: 0.5),
        TuningParam(key: "controlMinWidth", group: "播放器", name: "控制按钮最小宽", defaultValue: 30, range: 9...60, step: 1),
        TuningParam(key: "controlMinHeight", group: "播放器", name: "控制按钮最小高", defaultValue: 34, range: 10...68, step: 1),
        TuningParam(key: "progressFontSize", group: "播放器", name: "进度时间字号", defaultValue: 11.5, range: 3.4...23.0, step: 0.5),
        TuningParam(key: "progressSpacing", group: "播放器", name: "进度行间距", defaultValue: 8, range: 2.4...16.0, step: 0.5),
        TuningParam(key: "overlayPadFullscreen", group: "播放器", name: "全屏控制层边距", defaultValue: 16, range: 4.8...32.0, step: 0.5),
        TuningParam(key: "overlayPadInline", group: "播放器", name: "内嵌控制层边距", defaultValue: 8, range: 2.4...16.0, step: 0.5),
        TuningParam(key: "volumePanelWidth", group: "播放器", name: "音量面板滑条宽", defaultValue: 36, range: 11...72, step: 1),
        TuningParam(key: "volumePanelHeight", group: "播放器", name: "音量面板滑条高", defaultValue: 110, range: 33...220, step: 1),
        TuningParam(key: "panelRadius", group: "播放器", name: "音量/分辨率面板圆角", defaultValue: 18, range: 5.4...36.0, step: 0.5),
        TuningParam(key: "panelBgOpacity", group: "播放器", name: "面板背景不透明度", defaultValue: 0.55, range: 0...1, step: 0.01),
        TuningParam(key: "qualityFontSize", group: "播放器", name: "分辨率选项字号", defaultValue: 12.5, range: 3.8...25.0, step: 0.5),
        TuningParam(key: "qualityMinWidth", group: "播放器", name: "分辨率选项最小宽", defaultValue: 76, range: 23...152, step: 1),
        TuningParam(key: "qualityMaxHeight", group: "播放器", name: "分辨率面板最大高", defaultValue: 200, range: 60...400, step: 1),
        TuningParam(key: "playerThumbW", group: "播放器", name: "进度滑块头宽", defaultValue: 24, range: 7...48, step: 1),
        TuningParam(key: "playerThumbH", group: "播放器", name: "进度滑块头高", defaultValue: 15, range: 4.5...30.0, step: 0.5),
        TuningParam(key: "playerThumbDragW", group: "播放器", name: "进度滑块头拖动宽", defaultValue: 28, range: 8...56, step: 1),
        TuningParam(key: "playerThumbDragH", group: "播放器", name: "进度滑块头拖动高", defaultValue: 17, range: 5.1...34.0, step: 0.5),
        TuningParam(key: "playerTrackThickness", group: "播放器", name: "进度轨道粗细", defaultValue: 4, range: 1.2...8.0, step: 0.5),
        TuningParam(key: "playerSliderHeight", group: "播放器", name: "进度滑块区域高", defaultValue: 28, range: 8...56, step: 1),
        TuningParam(key: "dragThreshold", group: "播放器", name: "滑动调节触发距离", defaultValue: 28, range: 8...56, step: 1),
        TuningParam(key: "dragDominance", group: "播放器", name: "滑动方向占优倍数", defaultValue: 1.4, range: 1...3, step: 0.1),
        TuningParam(key: "volumeDragRange", group: "播放器", name: "音量滑动全程距离", defaultValue: 220, range: 66...440, step: 1),
        TuningParam(key: "brightnessDragRange", group: "播放器", name: "亮度滑动全程距离", defaultValue: 260, range: 78...520, step: 1),
        TuningParam(key: "longPressDuration", group: "播放器", name: "长按加速触发时长(秒)", defaultValue: 0.45, range: 0.1...1.5, step: 0.05),
        TuningParam(key: "overlayAutoHide", group: "播放器", name: "控制层自动隐藏(秒)", defaultValue: 3, range: 1...10, step: 0.5),
        TuningParam(key: "hudHideDelay", group: "播放器", name: "提示框消失延迟(秒)", defaultValue: 0.8, range: 0.1...3, step: 0.1),
        TuningParam(key: "panelSpringResponse", group: "播放器", name: "面板弹出弹簧响应", defaultValue: 0.32, range: 0...1, step: 0.01),
        TuningParam(key: "blob1Size", group: "玻璃与背景", name: "背景光斑1大小", defaultValue: 340, range: 102...680, step: 1),
        TuningParam(key: "blob2Size", group: "玻璃与背景", name: "背景光斑2大小", defaultValue: 300, range: 90...600, step: 1),
        TuningParam(key: "blob3Size", group: "玻璃与背景", name: "背景光斑3大小", defaultValue: 380, range: 114...760, step: 1),
        TuningParam(key: "blob1Opacity", group: "玻璃与背景", name: "光斑1不透明度(浅色)", defaultValue: 0.32, range: 0...1, step: 0.01),
        TuningParam(key: "blob2Opacity", group: "玻璃与背景", name: "光斑2不透明度(浅色)", defaultValue: 0.35, range: 0...1, step: 0.01),
        TuningParam(key: "blob3Opacity", group: "玻璃与背景", name: "光斑3不透明度(浅色)", defaultValue: 0.3, range: 0...1, step: 0.01),
        TuningParam(key: "blobBlurExtra1", group: "玻璃与背景", name: "光斑1额外模糊", defaultValue: 30, range: 9...60, step: 1),
        TuningParam(key: "blobBlurExtra2", group: "玻璃与背景", name: "光斑2额外模糊", defaultValue: 36, range: 11...72, step: 1),
        TuningParam(key: "blobBlurExtra3", group: "玻璃与背景", name: "光斑3额外模糊", defaultValue: 40, range: 12...80, step: 1),
        TuningParam(key: "mountainFarHeight", group: "玻璃与背景", name: "远山高度", defaultValue: 190, range: 57...380, step: 1),
        TuningParam(key: "mountainNearHeight", group: "玻璃与背景", name: "近山高度", defaultValue: 130, range: 39...260, step: 1),
        TuningParam(key: "glassStrokeOpacity", group: "玻璃与背景", name: "玻璃卡描边高光不透明度", defaultValue: 0.75, range: 0...1, step: 0.01),
        TuningParam(key: "glassShadowRadius", group: "玻璃与背景", name: "玻璃卡阴影半径", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "glassShadowOpacity", group: "玻璃与背景", name: "玻璃卡阴影不透明度(浅色)", defaultValue: 0.1, range: 0...1, step: 0.01),
        TuningParam(key: "glassSliderThumbW", group: "玻璃与背景", name: "设置滑杆头宽", defaultValue: 38, range: 11...76, step: 1),
        TuningParam(key: "glassSliderThumbH", group: "玻璃与背景", name: "设置滑杆头高", defaultValue: 24, range: 7...48, step: 1),
        TuningParam(key: "glassSliderDragW", group: "玻璃与背景", name: "设置滑杆头拖动宽", defaultValue: 44, range: 13...88, step: 1),
        TuningParam(key: "glassSliderDragH", group: "玻璃与背景", name: "设置滑杆头拖动高", defaultValue: 28, range: 8...56, step: 1),
        TuningParam(key: "glassSliderTrack", group: "玻璃与背景", name: "设置滑杆轨道粗细", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "glassSliderHeight", group: "玻璃与背景", name: "设置滑杆区域高", defaultValue: 36, range: 11...72, step: 1),
        TuningParam(key: "toggleWidth", group: "玻璃与背景", name: "开关宽", defaultValue: 56, range: 17...112, step: 1),
        TuningParam(key: "toggleHeight", group: "玻璃与背景", name: "开关高", defaultValue: 32, range: 10...64, step: 1),
        TuningParam(key: "toggleKnob", group: "玻璃与背景", name: "开关圆钮大小", defaultValue: 26, range: 8...52, step: 1),
        TuningParam(key: "segmentedFontSize", group: "玻璃与背景", name: "分段控件字号", defaultValue: 13, range: 3.9...26.0, step: 0.5),
        TuningParam(key: "segmentedPadH", group: "玻璃与背景", name: "分段控件左右内边距", defaultValue: 12, range: 3.6...24.0, step: 0.5),
        TuningParam(key: "segmentedPadV", group: "玻璃与背景", name: "分段控件上下内边距", defaultValue: 7, range: 2.1...14.0, step: 0.5),
        TuningParam(key: "buttonFontSize", group: "玻璃与背景", name: "玻璃按钮字号", defaultValue: 15, range: 4.5...30.0, step: 0.5),
        TuningParam(key: "buttonPadH", group: "玻璃与背景", name: "玻璃按钮左右内边距", defaultValue: 18, range: 5.4...36.0, step: 0.5),
        TuningParam(key: "buttonPadV", group: "玻璃与背景", name: "玻璃按钮上下内边距", defaultValue: 11, range: 3.3...22.0, step: 0.5),
        TuningParam(key: "buttonPressedScale", group: "玻璃与背景", name: "按钮按下缩放", defaultValue: 0.88, range: 0.8...1, step: 0.01),
        TuningParam(key: "sectionTitleSize", group: "玻璃与背景", name: "区块标题字号", defaultValue: 17, range: 5.1...34.0, step: 0.5),
        TuningParam(key: "emptyIconSize", group: "玻璃与背景", name: "空状态图标大小", defaultValue: 44, range: 13...88, step: 1),
        TuningParam(key: "emptyTitleSize", group: "玻璃与背景", name: "空状态标题字号", defaultValue: 17, range: 5.1...34.0, step: 0.5),
        TuningParam(key: "emptyMessageSize", group: "玻璃与背景", name: "空状态说明字号", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "emptySpacing", group: "玻璃与背景", name: "空状态内部间距", defaultValue: 12, range: 3.6...24.0, step: 0.5),
        TuningParam(key: "emptyPadding", group: "玻璃与背景", name: "空状态内边距", defaultValue: 28, range: 8...56, step: 1),
        TuningParam(key: "menuIconSize", group: "我的与设置", name: "菜单行图标大小", defaultValue: 19, range: 5.7...38.0, step: 0.5),
        TuningParam(key: "menuIconBox", group: "我的与设置", name: "菜单行图标框大小", defaultValue: 42, range: 13...84, step: 1),
        TuningParam(key: "menuIconRadius", group: "我的与设置", name: "菜单行图标框圆角", defaultValue: 13, range: 3.9...26.0, step: 0.5),
        TuningParam(key: "menuTitleSize", group: "我的与设置", name: "菜单行标题字号", defaultValue: 16, range: 4.8...32.0, step: 0.5),
        TuningParam(key: "menuRowPadH", group: "我的与设置", name: "菜单行左右内边距", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "menuRowPadV", group: "我的与设置", name: "菜单行上下内边距", defaultValue: 12, range: 3.6...24.0, step: 0.5),
        TuningParam(key: "menuRowSpacing", group: "我的与设置", name: "菜单行内部间距", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "mineSpacing", group: "我的与设置", name: "我的页区块间距", defaultValue: 16, range: 4.8...32.0, step: 0.5),
        TuningParam(key: "statsPadV", group: "我的与设置", name: "统计卡上下内边距", defaultValue: 18, range: 5.4...36.0, step: 0.5),
        TuningParam(key: "statValueSize", group: "我的与设置", name: "统计数字字号", defaultValue: 24, range: 7...48, step: 1),
        TuningParam(key: "statLabelSize", group: "我的与设置", name: "统计标签字号", defaultValue: 12.5, range: 3.8...25.0, step: 0.5),
        TuningParam(key: "statSpacing", group: "我的与设置", name: "统计内部间距", defaultValue: 4, range: 1.2...8.0, step: 0.5),
        TuningParam(key: "footnoteSize", group: "我的与设置", name: "我的页脚注字号", defaultValue: 12, range: 3.6...24.0, step: 0.5),
        TuningParam(key: "settingsCardPadding", group: "我的与设置", name: "设置卡片内边距", defaultValue: 18, range: 5.4...36.0, step: 0.5),
        TuningParam(key: "settingsSectionSpacing", group: "我的与设置", name: "设置卡片内部间距", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "settingsRowTitleSize", group: "我的与设置", name: "设置行标题字号", defaultValue: 14.5, range: 4.3...29.0, step: 0.5),
        TuningParam(key: "settingsRowSubSize", group: "我的与设置", name: "设置行说明字号", defaultValue: 12, range: 3.6...24.0, step: 0.5),
        TuningParam(key: "settingsHubSpacing", group: "我的与设置", name: "设置入口页区块间距", defaultValue: 16, range: 4.8...32.0, step: 0.5),
        TuningParam(key: "libraryPosterWidth", group: "收藏与历史", name: "列表海报宽度", defaultValue: 54, range: 16...108, step: 1),
        TuningParam(key: "libraryTitleSize", group: "收藏与历史", name: "列表标题字号", defaultValue: 15.5, range: 4.6...31.0, step: 0.5),
        TuningParam(key: "libraryRowPadH", group: "收藏与历史", name: "列表行左右内边距", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "libraryRowPadV", group: "收藏与历史", name: "列表行上下内边距", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "libraryCardTitleSize", group: "收藏与历史", name: "网格卡标题字号", defaultValue: 13.5, range: 4.0...27.0, step: 0.5),
        TuningParam(key: "libraryCardSubSize", group: "收藏与历史", name: "网格卡副标题字号", defaultValue: 11, range: 3.3...22.0, step: 0.5),
        TuningParam(key: "layoutButtonW", group: "收藏与历史", name: "排列切换按钮宽", defaultValue: 38, range: 11...76, step: 1),
        TuningParam(key: "layoutButtonH", group: "收藏与历史", name: "排列切换按钮高", defaultValue: 30, range: 9...60, step: 1),
        TuningParam(key: "libraryPageSpacing", group: "收藏与历史", name: "收藏/历史页区块间距", defaultValue: 14, range: 4.2...28.0, step: 0.5),
    ]

    static let extraParams: [TuningParam] = [
        TuningParam(key: "blob1OffsetX", group: "背景位置与形状", name: "光斑1水平偏移", defaultValue: -130, range: -500...500, step: 1),
        TuningParam(key: "blob1OffsetY", group: "背景位置与形状", name: "光斑1垂直偏移", defaultValue: -280, range: -600...600, step: 1),
        TuningParam(key: "blob2OffsetX", group: "背景位置与形状", name: "光斑2水平偏移", defaultValue: 150, range: -500...500, step: 1),
        TuningParam(key: "blob2OffsetY", group: "背景位置与形状", name: "光斑2垂直偏移", defaultValue: -120, range: -600...600, step: 1),
        TuningParam(key: "blob3OffsetX", group: "背景位置与形状", name: "光斑3水平偏移", defaultValue: 60, range: -500...500, step: 1),
        TuningParam(key: "blob3OffsetY", group: "背景位置与形状", name: "光斑3垂直偏移", defaultValue: 320, range: -600...600, step: 1),
        TuningParam(key: "blob1DarkOpacity", group: "背景位置与形状", name: "光斑1不透明度(深色)", defaultValue: 0.28, range: 0...1, step: 0.01),
        TuningParam(key: "blob2DarkOpacity", group: "背景位置与形状", name: "光斑2不透明度(深色)", defaultValue: 0.16, range: 0...1, step: 0.01),
        TuningParam(key: "blob3DarkOpacity", group: "背景位置与形状", name: "光斑3不透明度(深色)", defaultValue: 0.18, range: 0...1, step: 0.01),
        TuningParam(key: "mountainFarSeed", group: "背景位置与形状", name: "远山形状种子", defaultValue: 0.35, range: 0...1, step: 0.01),
        TuningParam(key: "mountainNearSeed", group: "背景位置与形状", name: "近山形状种子", defaultValue: 0.72, range: 0...1, step: 0.01),
        TuningParam(key: "mountainFarAmplitude", group: "背景位置与形状", name: "远山起伏幅度", defaultValue: 1, range: 0.1...2.5, step: 0.05),
        TuningParam(key: "mountainNearAmplitude", group: "背景位置与形状", name: "近山起伏幅度", defaultValue: 1, range: 0.1...2.5, step: 0.05),
        TuningParam(key: "mountainFarBaselineY", group: "背景位置与形状", name: "远山基线垂直偏移", defaultValue: 0, range: -150...150, step: 1),
        TuningParam(key: "mountainNearBaselineY", group: "背景位置与形状", name: "近山基线垂直偏移", defaultValue: 0, range: -150...150, step: 1),
        TuningParam(key: "mountainFarLightOpacity", group: "背景位置与形状", name: "远山不透明度系数(浅色)", defaultValue: 0.16, range: 0...1, step: 0.01),
        TuningParam(key: "mountainFarDarkOpacity", group: "背景位置与形状", name: "远山不透明度系数(深色)", defaultValue: 0.2, range: 0...1, step: 0.01),
        TuningParam(key: "mountainNearLightOpacity", group: "背景位置与形状", name: "近山不透明度系数(浅色)", defaultValue: 0.24, range: 0...1, step: 0.01),
        TuningParam(key: "mountainNearDarkOpacity", group: "背景位置与形状", name: "近山不透明度系数(深色)", defaultValue: 0.3, range: 0...1, step: 0.01),
        TuningParam(key: "gradientStartX", group: "背景位置与形状", name: "渐变起点X(自定义方向)", defaultValue: 0, range: -1...2, step: 0.05),
        TuningParam(key: "gradientStartY", group: "背景位置与形状", name: "渐变起点Y(自定义方向)", defaultValue: 0, range: -1...2, step: 0.05),
        TuningParam(key: "gradientEndX", group: "背景位置与形状", name: "渐变终点X(自定义方向)", defaultValue: 1, range: -1...2, step: 0.05),
        TuningParam(key: "gradientEndY", group: "背景位置与形状", name: "渐变终点Y(自定义方向)", defaultValue: 1, range: -1...2, step: 0.05),
        TuningParam(key: "glassStrokeWidth", group: "玻璃细节", name: "玻璃卡描边粗细", defaultValue: 1, range: 0...6, step: 0.25),
        TuningParam(key: "glassShadowOffsetX", group: "玻璃细节", name: "玻璃卡阴影水平偏移", defaultValue: 0, range: -30...30, step: 1),
        TuningParam(key: "glassShadowOffsetY", group: "玻璃细节", name: "玻璃卡阴影垂直偏移", defaultValue: 6, range: -30...30, step: 1),
        TuningParam(key: "glassShadowDarkOpacity", group: "玻璃细节", name: "玻璃卡阴影不透明度(深色)", defaultValue: 0.35, range: 0...1, step: 0.01),
        TuningParam(key: "liquidCircleStrokeWidth", group: "玻璃细节", name: "玻璃圆钮描边粗细", defaultValue: 0.5, range: 0...4, step: 0.25),
        TuningParam(key: "sliderTrackStrokeWidth", group: "玻璃细节", name: "设置滑杆轨道描边粗细", defaultValue: 0.5, range: 0...4, step: 0.25),
        TuningParam(key: "sliderThumbStrokeWidth", group: "玻璃细节", name: "设置滑杆头描边粗细", defaultValue: 1, range: 0...5, step: 0.25),
        TuningParam(key: "sliderShadowRadius", group: "玻璃细节", name: "设置滑杆头阴影半径", defaultValue: 5, range: 0...30, step: 0.5),
        TuningParam(key: "sliderShadowDragRadius", group: "玻璃细节", name: "设置滑杆头拖动阴影半径", defaultValue: 10, range: 0...40, step: 0.5),
        TuningParam(key: "sliderShadowOffsetY", group: "玻璃细节", name: "设置滑杆头阴影垂直偏移", defaultValue: 3, range: -20...20, step: 0.5),
        TuningParam(key: "toggleStrokeWidth", group: "玻璃细节", name: "开关描边粗细", defaultValue: 0.5, range: 0...4, step: 0.25),
        TuningParam(key: "toggleKnobStrokeWidth", group: "玻璃细节", name: "开关圆钮描边粗细", defaultValue: 1, range: 0...5, step: 0.25),
        TuningParam(key: "toggleShadowRadius", group: "玻璃细节", name: "开关圆钮阴影半径", defaultValue: 4, range: 0...30, step: 0.5),
        TuningParam(key: "toggleKnobPadding", group: "玻璃细节", name: "开关圆钮边距", defaultValue: 3, range: 0...16, step: 0.5),
        TuningParam(key: "segmentedSpacing", group: "玻璃细节", name: "分段控件选项间距", defaultValue: 4, range: 0...24, step: 0.5),
        TuningParam(key: "segmentedContainerPadding", group: "玻璃细节", name: "分段控件容器内边距", defaultValue: 4, range: 0...24, step: 0.5),
        TuningParam(key: "segmentedStrokeWidth", group: "玻璃细节", name: "分段控件描边粗细", defaultValue: 0.5, range: 0...4, step: 0.25),
        TuningParam(key: "buttonStrokeWidth", group: "玻璃细节", name: "玻璃按钮描边粗细", defaultValue: 0.5, range: 0...4, step: 0.25),
        TuningParam(key: "buttonShadowRadius", group: "玻璃细节", name: "玻璃按钮阴影半径", defaultValue: 8, range: 0...40, step: 0.5),
        TuningParam(key: "buttonShadowOffsetY", group: "玻璃细节", name: "玻璃按钮阴影垂直偏移", defaultValue: 4, range: -20...20, step: 0.5),
        TuningParam(key: "sectionTitleTracking", group: "字体与排版", name: "区块标题字距", defaultValue: 0, range: -2...8, step: 0.25),
        TuningParam(key: "emptyMessageLineSpacing", group: "字体与排版", name: "空状态说明行距", defaultValue: 0, range: 0...16, step: 0.5),
        TuningParam(key: "homeContentOffsetX", group: "位置偏移", name: "首页内容水平偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "homeContentOffsetY", group: "位置偏移", name: "首页内容垂直偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "categoryBarOffsetX", group: "位置偏移", name: "分类栏水平偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "categoryBarOffsetY", group: "位置偏移", name: "分类栏垂直偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "categoryStrokeWidth", group: "首页与分类", name: "分类胶囊描边粗细", defaultValue: 0.5, range: 0...4, step: 0.25),
        TuningParam(key: "categoryTracking", group: "字体与排版", name: "分类胶囊字距", defaultValue: 0, range: -2...8, step: 0.25),
        TuningParam(key: "searchBarOffsetX", group: "位置偏移", name: "搜索栏水平偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "searchBarOffsetY", group: "位置偏移", name: "搜索栏垂直偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "searchHistoryOffsetY", group: "位置偏移", name: "历史搜索区垂直偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "badgeOffsetX", group: "海报卡", name: "角标水平偏移", defaultValue: 0, range: -60...60, step: 1),
        TuningParam(key: "badgeOffsetY", group: "海报卡", name: "角标垂直偏移", defaultValue: 0, range: -60...60, step: 1),
        TuningParam(key: "cardTitleTracking", group: "字体与排版", name: "卡片标题字距", defaultValue: 0, range: -2...8, step: 0.25),
        TuningParam(key: "cardSubtitleTracking", group: "字体与排版", name: "卡片副标题字距", defaultValue: 0, range: -2...8, step: 0.25),
        TuningParam(key: "cardTitleLineSpacing", group: "字体与排版", name: "卡片标题行距", defaultValue: 0, range: 0...16, step: 0.5),
        TuningParam(key: "cardContentOffsetX", group: "位置偏移", name: "海报卡内容水平偏移", defaultValue: 0, range: -40...40, step: 1),
        TuningParam(key: "cardContentOffsetY", group: "位置偏移", name: "海报卡内容垂直偏移", defaultValue: 0, range: -40...40, step: 1),
        TuningParam(key: "detailContentOffsetX", group: "位置偏移", name: "详情内容水平偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "detailContentOffsetY", group: "位置偏移", name: "详情内容垂直偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "detailPosterOffsetX", group: "位置偏移", name: "详情海报水平偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "detailPosterOffsetY", group: "位置偏移", name: "详情海报垂直偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "detailTitleTracking", group: "字体与排版", name: "详情标题字距", defaultValue: 0, range: -2...8, step: 0.25),
        TuningParam(key: "detailMetaLineSpacing", group: "字体与排版", name: "详情元信息行距", defaultValue: 0, range: 0...16, step: 0.5),
        TuningParam(key: "introTracking", group: "字体与排版", name: "简介字距", defaultValue: 0, range: -2...8, step: 0.25),
        TuningParam(key: "episodeCellSpacing", group: "详情", name: "选集格子内部间距", defaultValue: 3, range: 0...20, step: 0.5),
        TuningParam(key: "episodeWebLabelSize", group: "详情", name: "选集网页页标签字号", defaultValue: 10, range: 6...24, step: 0.5),
        TuningParam(key: "episodeProgressScaleY", group: "详情", name: "选集进度条纵向缩放", defaultValue: 0.6, range: 0.1...2, step: 0.05),
        TuningParam(key: "detailActionTopPadding", group: "详情", name: "详情按钮上边距", defaultValue: 4, range: 0...32, step: 0.5),
        TuningParam(key: "episodeCellPadH", group: "详情", name: "选集格子左右内边距", defaultValue: 4, range: 0...32, step: 0.5),
        TuningParam(key: "centerButtonsOffsetX", group: "位置偏移", name: "播放器中央按钮水平偏移", defaultValue: 0, range: -160...160, step: 1),
        TuningParam(key: "centerButtonsOffsetY", group: "位置偏移", name: "播放器中央按钮垂直偏移", defaultValue: 0, range: -200...200, step: 1),
        TuningParam(key: "hudOffsetX", group: "位置偏移", name: "音量亮度提示水平偏移", defaultValue: 0, range: -200...200, step: 1),
        TuningParam(key: "hudOffsetY", group: "位置偏移", name: "音量亮度提示垂直偏移", defaultValue: 0, range: -300...300, step: 1),
        TuningParam(key: "hudSpacing", group: "播放器", name: "提示框图标文字间距", defaultValue: 6, range: 0...32, step: 0.5),
        TuningParam(key: "panelVolumeOffsetX", group: "播放器", name: "音量面板水平偏移", defaultValue: -76, range: -220...60, step: 1),
        TuningParam(key: "panelQualityOffsetX", group: "播放器", name: "分辨率面板水平偏移", defaultValue: -38, range: -220...60, step: 1),
        TuningParam(key: "panelOffsetY", group: "播放器", name: "音量/分辨率面板垂直偏移", defaultValue: 0, range: -160...160, step: 1),
        TuningParam(key: "progressRowOffsetY", group: "播放器", name: "进度行垂直偏移", defaultValue: 0, range: -120...120, step: 1),
        TuningParam(key: "backButtonOffsetX", group: "播放器", name: "全屏返回钮水平偏移", defaultValue: 0, range: -120...200, step: 1),
        TuningParam(key: "backButtonOffsetY", group: "播放器", name: "全屏返回钮垂直偏移", defaultValue: 0, range: -120...200, step: 1),
        TuningParam(key: "volumePanelSpacing", group: "播放器", name: "音量面板内部间距", defaultValue: 8, range: 0...40, step: 0.5),
        TuningParam(key: "volumePanelPadH", group: "播放器", name: "音量面板左右内边距", defaultValue: 10, range: 0...48, step: 0.5),
        TuningParam(key: "volumePanelPadV", group: "播放器", name: "音量面板上下内边距", defaultValue: 12, range: 0...48, step: 0.5),
        TuningParam(key: "volumePercentSize", group: "播放器", name: "音量百分比字号", defaultValue: 12, range: 6...32, step: 0.5),
        TuningParam(key: "qualitySpacing", group: "播放器", name: "分辨率选项间距", defaultValue: 4, range: 0...32, step: 0.5),
        TuningParam(key: "qualityPadH", group: "播放器", name: "分辨率选项左右内边距", defaultValue: 12, range: 0...48, step: 0.5),
        TuningParam(key: "qualityPadV", group: "播放器", name: "分辨率选项上下内边距", defaultValue: 7, range: 0...40, step: 0.5),
        TuningParam(key: "qualityContainerPadding", group: "播放器", name: "分辨率面板内边距", defaultValue: 8, range: 0...48, step: 0.5),
        TuningParam(key: "qualityCheckSize", group: "播放器", name: "分辨率对勾大小", defaultValue: 11, range: 6...32, step: 0.5),
        TuningParam(key: "playerThumbStrokeWidth", group: "播放器", name: "播放滑块头描边粗细", defaultValue: 1, range: 0...5, step: 0.25),
        TuningParam(key: "playerThumbShadowRadius", group: "播放器", name: "播放滑块头阴影半径", defaultValue: 4, range: 0...30, step: 0.5),
        TuningParam(key: "playerThumbShadowDragRadius", group: "播放器", name: "播放滑块头拖动阴影半径", defaultValue: 7, range: 0...40, step: 0.5),
        TuningParam(key: "playerPageContentOffsetY", group: "播放器", name: "播放页下方内容垂直偏移", defaultValue: 0, range: -120...120, step: 1),
        TuningParam(key: "menuDividerLeading", group: "我的与设置", name: "菜单分隔线左缩进", defaultValue: 70, range: 0...160, step: 1),
        TuningParam(key: "mineContentOffsetX", group: "位置偏移", name: "我的页内容水平偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "mineContentOffsetY", group: "位置偏移", name: "我的页内容垂直偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "footnotePadH", group: "我的与设置", name: "我的页脚注左右边距", defaultValue: 4, range: 0...48, step: 0.5),
        TuningParam(key: "versionIconSize", group: "我的与设置", name: "版本页图标大小", defaultValue: 40, range: 12...96, step: 1),
        TuningParam(key: "versionTitleSize", group: "我的与设置", name: "版本页标题字号", defaultValue: 20, range: 8...48, step: 0.5),
        TuningParam(key: "versionFeatureSpacing", group: "我的与设置", name: "版本特点行间距", defaultValue: 10, range: 0...40, step: 0.5),
        TuningParam(key: "versionDividerLeading", group: "我的与设置", name: "版本特点分隔线左缩进", defaultValue: 46, range: 0...160, step: 1),
        TuningParam(key: "versionCardPadV", group: "我的与设置", name: "版本页头卡上下内边距", defaultValue: 22, range: 0...64, step: 0.5),
        TuningParam(key: "libraryDividerLeading", group: "收藏与历史", name: "列表分隔线左缩进", defaultValue: 86, range: 0...200, step: 1),
        TuningParam(key: "libraryRowSpacing", group: "收藏与历史", name: "列表行海报文字间距", defaultValue: 12, range: 0...48, step: 0.5),
        TuningParam(key: "libraryDetailSpacing", group: "收藏与历史", name: "列表行文字间距", defaultValue: 5, range: 0...32, step: 0.5),
        TuningParam(key: "libraryGridTextPadH", group: "收藏与历史", name: "网格卡文字左右内边距", defaultValue: 9, range: 0...40, step: 0.5),
        TuningParam(key: "libraryGridTextPadV", group: "收藏与历史", name: "网格卡文字上下内边距", defaultValue: 8, range: 0...40, step: 0.5),
        TuningParam(key: "libraryGridTextSpacing", group: "收藏与历史", name: "网格卡文字间距", defaultValue: 3, range: 0...32, step: 0.5),
        TuningParam(key: "arrangeBarSpacing", group: "收藏与历史", name: "排列栏间距", defaultValue: 10, range: 0...48, step: 0.5),
        TuningParam(key: "arrangeInnerSpacing", group: "收藏与历史", name: "排列按钮间距", defaultValue: 4, range: 0...32, step: 0.5),
        TuningParam(key: "arrangeContainerPadding", group: "收藏与历史", name: "排列栏容器内边距", defaultValue: 3, range: 0...24, step: 0.5),
        TuningParam(key: "sortButtonPadH", group: "收藏与历史", name: "排序按钮左右内边距", defaultValue: 13, range: 0...48, step: 0.5),
        TuningParam(key: "sortButtonPadV", group: "收藏与历史", name: "排序按钮上下内边距", defaultValue: 8, range: 0...40, step: 0.5),
        TuningParam(key: "libraryContentOffsetY", group: "位置偏移", name: "收藏/历史内容垂直偏移", defaultValue: 0, range: -80...80, step: 1),
        TuningParam(key: "guideDividerLeading", group: "使用说明", name: "说明分隔线左缩进", defaultValue: 46, range: 0...160, step: 1),
        TuningParam(key: "guideRowPadding", group: "使用说明", name: "说明主题行内边距", defaultValue: 16, range: 0...48, step: 0.5),
        TuningParam(key: "guideChildSpacing", group: "使用说明", name: "说明子项间距", defaultValue: 12, range: 0...48, step: 0.5),
        TuningParam(key: "guideBodyLineSpacing", group: "字体与排版", name: "说明正文行距", defaultValue: 4, range: 0...20, step: 0.5),
        TuningParam(key: "guideBulletSize", group: "使用说明", name: "说明圆点大小", defaultValue: 6, range: 2...24, step: 0.5),
        TuningParam(key: "guideTitleSize", group: "使用说明", name: "说明主题字号", defaultValue: 16, range: 8...40, step: 0.5),
        TuningParam(key: "guideChildTitleSize", group: "使用说明", name: "说明子标题字号", defaultValue: 14, range: 8...36, step: 0.5),
        TuningParam(key: "guideBodySize", group: "使用说明", name: "说明正文字号", defaultValue: 13.5, range: 8...36, step: 0.5),
        TuningParam(key: "sourceDividerLeading", group: "源管理", name: "源列表分隔线左缩进", defaultValue: 16, range: 0...160, step: 1),
        TuningParam(key: "sourceRowSpacing", group: "源管理", name: "源行内部间距", defaultValue: 10, range: 0...48, step: 0.5),
        TuningParam(key: "sourceStatusDotSize", group: "源管理", name: "源状态圆点大小", defaultValue: 10, range: 3...32, step: 0.5),
        TuningParam(key: "sourceDisabledOpacity", group: "源管理", name: "停用源不透明度", defaultValue: 0.55, range: 0...1, step: 0.01),
        TuningParam(key: "directSpacing", group: "直达链接", name: "直达区内部间距", defaultValue: 14, range: 0...48, step: 0.5),
        TuningParam(key: "directFieldPadding", group: "直达链接", name: "直达输入框内边距", defaultValue: 12, range: 0...48, step: 0.5),
        TuningParam(key: "directFieldRadius", group: "直达链接", name: "直达输入框圆角", defaultValue: 14, range: 0...48, step: 0.5),
        TuningParam(key: "directCardPadding", group: "直达链接", name: "直达卡片内边距", defaultValue: 18, range: 0...64, step: 0.5),
        TuningParam(key: "directTextSize", group: "直达链接", name: "直达说明字号", defaultValue: 13, range: 8...36, step: 0.5),
        TuningParam(key: "bgImageBlur", group: "背景图片", name: "背景图模糊半径", defaultValue: 0, range: 0...60, step: 1),
        TuningParam(key: "bgImageDimOpacity", group: "背景图片", name: "背景图压暗遮罩不透明度", defaultValue: 0, range: 0...0.9, step: 0.01),
        TuningParam(key: "bgImageLightenOpacity", group: "背景图片", name: "背景图提亮遮罩不透明度", defaultValue: 0, range: 0...0.9, step: 0.01),
        TuningParam(key: "bgImageSaturation", group: "背景图片", name: "背景图饱和度", defaultValue: 1, range: 0...2, step: 0.01),
        TuningParam(key: "bgImageScale", group: "背景图片", name: "背景图缩放倍数", defaultValue: 1, range: 0.5...3, step: 0.01),
        TuningParam(key: "bgImageOffsetX", group: "背景图片", name: "背景图水平偏移", defaultValue: 0, range: -300...300, step: 1),
        TuningParam(key: "bgImageOffsetY", group: "背景图片", name: "背景图垂直偏移", defaultValue: 0, range: -300...300, step: 1),
        TuningParam(key: "bgGradientOverlayOpacity", group: "背景图片", name: "原渐变叠加不透明度", defaultValue: 0, range: 0...1, step: 0.01),
    ]
    static let params: [TuningParam] = baseParams + extraParams

    static let colorParams: [TuningColorParam] = [
        TuningColorParam(key: "accentColor", group: "全局颜色", name: "强调色(覆盖主题色)", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随设置主题色"),
        TuningColorParam(key: "primaryTextColor", group: "全局颜色", name: "主文字色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随系统主文字色"),
        TuningColorParam(key: "secondaryTextColor", group: "全局颜色", name: "次文字色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随系统次文字色"),
        TuningColorParam(key: "warningColor", group: "全局颜色", name: "警告色", defaultRGBA: [1, 0.58, 0, 1], defaultDescription: "系统橙"),
        TuningColorParam(key: "dangerColor", group: "全局颜色", name: "危险/错误色", defaultRGBA: [1, 0.23, 0.19, 1], defaultDescription: "系统红"),
        TuningColorParam(key: "favoriteColor", group: "全局颜色", name: "收藏爱心色", defaultRGBA: [1, 0.18, 0.33, 1], defaultDescription: "系统粉"),
        TuningColorParam(key: "dividerColor", group: "全局颜色", name: "分隔线色", defaultRGBA: [0.24, 0.24, 0.26, 0.29], defaultDescription: "系统分隔线"),
        TuningColorParam(key: "bgWatercolorLightStart", group: "背景颜色", name: "水彩渐变起始色(浅色)", defaultRGBA: [0.96, 0.97, 0.92, 1], defaultDescription: ""),
        TuningColorParam(key: "bgWatercolorLightEnd", group: "背景颜色", name: "水彩渐变结束色(浅色)", defaultRGBA: [0.88, 0.94, 0.89, 1], defaultDescription: ""),
        TuningColorParam(key: "bgWatercolorDarkStart", group: "背景颜色", name: "水彩渐变起始色(深色)", defaultRGBA: [0.05, 0.1, 0.09, 1], defaultDescription: ""),
        TuningColorParam(key: "bgWatercolorDarkEnd", group: "背景颜色", name: "水彩渐变结束色(深色)", defaultRGBA: [0.08, 0.14, 0.16, 1], defaultDescription: ""),
        TuningColorParam(key: "bgMeadowLightStart", group: "背景颜色", name: "草地渐变起始色(浅色)", defaultRGBA: [0.9, 0.96, 0.85, 1], defaultDescription: ""),
        TuningColorParam(key: "bgMeadowLightEnd", group: "背景颜色", name: "草地渐变结束色(浅色)", defaultRGBA: [0.78, 0.9, 0.74, 1], defaultDescription: ""),
        TuningColorParam(key: "bgMeadowDarkStart", group: "背景颜色", name: "草地渐变起始色(深色)", defaultRGBA: [0.04, 0.12, 0.06, 1], defaultDescription: ""),
        TuningColorParam(key: "bgMeadowDarkEnd", group: "背景颜色", name: "草地渐变结束色(深色)", defaultRGBA: [0.1, 0.18, 0.1, 1], defaultDescription: ""),
        TuningColorParam(key: "bgMistLightStart", group: "背景颜色", name: "云雾渐变起始色(浅色)", defaultRGBA: [0.94, 0.96, 0.97, 1], defaultDescription: ""),
        TuningColorParam(key: "bgMistLightEnd", group: "背景颜色", name: "云雾渐变结束色(浅色)", defaultRGBA: [0.86, 0.91, 0.93, 1], defaultDescription: ""),
        TuningColorParam(key: "bgMistDarkStart", group: "背景颜色", name: "云雾渐变起始色(深色)", defaultRGBA: [0.08, 0.1, 0.13, 1], defaultDescription: ""),
        TuningColorParam(key: "bgMistDarkEnd", group: "背景颜色", name: "云雾渐变结束色(深色)", defaultRGBA: [0.12, 0.15, 0.18, 1], defaultDescription: ""),
        TuningColorParam(key: "bgNightStart", group: "背景颜色", name: "夜林渐变起始色", defaultRGBA: [0.03, 0.07, 0.08, 1], defaultDescription: ""),
        TuningColorParam(key: "bgNightEnd", group: "背景颜色", name: "夜林渐变结束色", defaultRGBA: [0.06, 0.12, 0.11, 1], defaultDescription: ""),
        TuningColorParam(key: "bgPlainLight", group: "背景颜色", name: "纯净背景色(浅色)", defaultRGBA: [0.98, 0.98, 0.96, 1], defaultDescription: ""),
        TuningColorParam(key: "bgPlainDark", group: "背景颜色", name: "纯净背景色(深色)", defaultRGBA: [0, 0, 0, 1], defaultDescription: ""),
        TuningColorParam(key: "blob1Color", group: "背景颜色", name: "光斑1颜色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "blob2Color", group: "背景颜色", name: "光斑2颜色", defaultRGBA: [0.98, 0.85, 0.55, 1], defaultDescription: ""),
        TuningColorParam(key: "blob3Color", group: "背景颜色", name: "光斑3颜色", defaultRGBA: [0.55, 0.8, 0.72, 1], defaultDescription: ""),
        TuningColorParam(key: "mountainFarColor", group: "背景颜色", name: "远山颜色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "mountainNearColor", group: "背景颜色", name: "近山颜色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "glassBaseLightColor", group: "玻璃颜色", name: "玻璃底色(浅色)", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "glassBaseDarkColor", group: "玻璃颜色", name: "玻璃底色(深色)", defaultRGBA: [0, 0, 0, 1], defaultDescription: ""),
        TuningColorParam(key: "glassStrokeStartColor", group: "玻璃颜色", name: "玻璃描边高光色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "glassStrokeMidColor", group: "玻璃颜色", name: "玻璃描边中间色", defaultRGBA: [1, 1, 1, 0.12], defaultDescription: ""),
        TuningColorParam(key: "glassStrokeAccentColor", group: "玻璃颜色", name: "玻璃描边强调色", defaultRGBA: [0.16, 0.55, 0.36, 0.25], defaultDescription: "跟随强调色25%"),
        TuningColorParam(key: "glassShadowColor", group: "玻璃颜色", name: "玻璃阴影色", defaultRGBA: [0, 0, 0, 1], defaultDescription: ""),
        TuningColorParam(key: "liquidCircleStrokeColor", group: "玻璃颜色", name: "玻璃圆钮描边色", defaultRGBA: [1, 1, 1, 0.5], defaultDescription: ""),
        TuningColorParam(key: "sliderTrackColor", group: "玻璃颜色", name: "设置滑杆轨道色", defaultRGBA: [0, 0, 0, 0.1], defaultDescription: "主文字色10%"),
        TuningColorParam(key: "sliderTrackStrokeColor", group: "玻璃颜色", name: "设置滑杆轨道描边色", defaultRGBA: [1, 1, 1, 0.35], defaultDescription: ""),
        TuningColorParam(key: "sliderFillStartColor", group: "玻璃颜色", name: "设置滑杆填充起始色", defaultRGBA: [0.16, 0.55, 0.36, 0.75], defaultDescription: "跟随强调色75%"),
        TuningColorParam(key: "sliderFillEndColor", group: "玻璃颜色", name: "设置滑杆填充结束色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "sliderThumbHighlightColor", group: "玻璃颜色", name: "设置滑杆头高光色", defaultRGBA: [1, 1, 1, 0.95], defaultDescription: ""),
        TuningColorParam(key: "sliderThumbMidColor", group: "玻璃颜色", name: "设置滑杆头中间色", defaultRGBA: [1, 1, 1, 0.15], defaultDescription: ""),
        TuningColorParam(key: "sliderThumbAccentColor", group: "玻璃颜色", name: "设置滑杆头强调色", defaultRGBA: [0.16, 0.55, 0.36, 0.2], defaultDescription: "跟随强调色20%"),
        TuningColorParam(key: "sliderThumbStrokeColor", group: "玻璃颜色", name: "设置滑杆头描边色", defaultRGBA: [1, 1, 1, 0.85], defaultDescription: ""),
        TuningColorParam(key: "sliderShadowColor", group: "玻璃颜色", name: "设置滑杆头阴影色", defaultRGBA: [0, 0, 0, 0.22], defaultDescription: ""),
        TuningColorParam(key: "toggleOnStartColor", group: "玻璃颜色", name: "开关开渐变起始色", defaultRGBA: [0.16, 0.55, 0.36, 0.8], defaultDescription: "跟随强调色80%"),
        TuningColorParam(key: "toggleOnEndColor", group: "玻璃颜色", name: "开关开渐变结束色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "toggleOffStartColor", group: "玻璃颜色", name: "开关关渐变起始色", defaultRGBA: [0, 0, 0, 0.14], defaultDescription: "主文字色14%"),
        TuningColorParam(key: "toggleOffEndColor", group: "玻璃颜色", name: "开关关渐变结束色", defaultRGBA: [0, 0, 0, 0.1], defaultDescription: "主文字色10%"),
        TuningColorParam(key: "toggleStrokeColor", group: "玻璃颜色", name: "开关描边色", defaultRGBA: [1, 1, 1, 0.4], defaultDescription: ""),
        TuningColorParam(key: "toggleKnobHighlightColor", group: "玻璃颜色", name: "开关圆钮高光色", defaultRGBA: [1, 1, 1, 0.95], defaultDescription: ""),
        TuningColorParam(key: "toggleKnobMidColor", group: "玻璃颜色", name: "开关圆钮中间色", defaultRGBA: [1, 1, 1, 0.2], defaultDescription: ""),
        TuningColorParam(key: "toggleKnobStrokeColor", group: "玻璃颜色", name: "开关圆钮描边色", defaultRGBA: [1, 1, 1, 0.85], defaultDescription: ""),
        TuningColorParam(key: "toggleShadowColor", group: "玻璃颜色", name: "开关圆钮阴影色", defaultRGBA: [0, 0, 0, 0.2], defaultDescription: ""),
        TuningColorParam(key: "segmentedSelectedBgColor", group: "玻璃颜色", name: "分段选中底色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "segmentedSelectedTextColor", group: "玻璃颜色", name: "分段选中字色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "segmentedTextColor", group: "玻璃颜色", name: "分段未选中字色", defaultRGBA: [0, 0, 0, 0.75], defaultDescription: "主文字色75%"),
        TuningColorParam(key: "segmentedStrokeColor", group: "玻璃颜色", name: "分段控件描边色", defaultRGBA: [1, 1, 1, 0.4], defaultDescription: ""),
        TuningColorParam(key: "buttonProminentTextColor", group: "玻璃颜色", name: "主按钮字色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "buttonTextColor", group: "玻璃颜色", name: "普通按钮字色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "buttonGradientStartColor", group: "玻璃颜色", name: "主按钮渐变起始色", defaultRGBA: [0.16, 0.55, 0.36, 0.85], defaultDescription: "跟随强调色85%"),
        TuningColorParam(key: "buttonGradientEndColor", group: "玻璃颜色", name: "主按钮渐变结束色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "buttonStrokeColor", group: "玻璃颜色", name: "玻璃按钮描边色", defaultRGBA: [1, 1, 1, 0.45], defaultDescription: ""),
        TuningColorParam(key: "buttonShadowColor", group: "玻璃颜色", name: "玻璃按钮阴影色", defaultRGBA: [0, 0, 0, 0.14], defaultDescription: ""),
        TuningColorParam(key: "sectionTitleColor", group: "玻璃颜色", name: "区块标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "emptyIconColor", group: "玻璃颜色", name: "空状态图标色", defaultRGBA: [0.16, 0.55, 0.36, 0.75], defaultDescription: "跟随强调色75%"),
        TuningColorParam(key: "emptyTitleColor", group: "玻璃颜色", name: "空状态标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "emptyMessageColor", group: "玻璃颜色", name: "空状态说明色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "tabSelectedColor", group: "底栏与顶部颜色", name: "底栏选中色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "tabUnselectedColor", group: "底栏与顶部颜色", name: "底栏未选中色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "系统灰(未覆盖时系统默认)"),
        TuningColorParam(key: "launchIconColor", group: "底栏与顶部颜色", name: "启动页图标色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "launchTitleColor", group: "底栏与顶部颜色", name: "启动页标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "guideButtonColor", group: "底栏与顶部颜色", name: "使用说明按钮色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色/系统"),
        TuningColorParam(key: "categorySelectedBgColor", group: "首页与分类颜色", name: "分类选中底色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "categorySelectedTextColor", group: "首页与分类颜色", name: "分类选中字色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "categoryTextColor", group: "首页与分类颜色", name: "分类未选中字色", defaultRGBA: [0, 0, 0, 0.8], defaultDescription: "主文字色80%"),
        TuningColorParam(key: "categoryUnselectedBgColor", group: "首页与分类颜色", name: "分类未选中底色", defaultRGBA: [1, 1, 1, 0.35], defaultDescription: "未覆盖时毛玻璃"),
        TuningColorParam(key: "categoryStrokeColor", group: "首页与分类颜色", name: "分类胶囊描边色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "searchIconColor", group: "搜索颜色", name: "搜索图标色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "searchClearIconColor", group: "搜索颜色", name: "搜索清空图标色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "searchHistoryTitleColor", group: "搜索颜色", name: "历史搜索标题色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "searchChipTextColor", group: "搜索颜色", name: "历史词字色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "searchStatusColor", group: "搜索颜色", name: "搜索状态文字色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "posterPlaceholderStartColor", group: "海报卡颜色", name: "海报占位渐变起始色", defaultRGBA: [0.75, 0.85, 0.72, 1], defaultDescription: ""),
        TuningColorParam(key: "posterPlaceholderEndColor", group: "海报卡颜色", name: "海报占位渐变结束色", defaultRGBA: [0.55, 0.72, 0.62, 1], defaultDescription: ""),
        TuningColorParam(key: "posterPlaceholderIconColor", group: "海报卡颜色", name: "海报占位图标色", defaultRGBA: [1, 1, 1, 0.85], defaultDescription: ""),
        TuningColorParam(key: "posterLoadingBgColor", group: "海报卡颜色", name: "海报加载底色", defaultRGBA: [0, 0, 0, 0.06], defaultDescription: "主文字色6%"),
        TuningColorParam(key: "sourceBadgeBgColor", group: "海报卡颜色", name: "来源角标底色", defaultRGBA: [0, 0, 0, 1], defaultDescription: ""),
        TuningColorParam(key: "sourceBadgeTextColor", group: "海报卡颜色", name: "来源角标字色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "remarkBadgeBgColor", group: "海报卡颜色", name: "备注角标底色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "remarkBadgeTextColor", group: "海报卡颜色", name: "备注角标字色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "cardTitleColor", group: "海报卡颜色", name: "卡片标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "cardSubtitleColor", group: "海报卡颜色", name: "卡片副标题色", defaultRGBA: [0, 0, 0, 0.72], defaultDescription: "主文字色72%"),
        TuningColorParam(key: "detailTitleColor", group: "详情颜色", name: "详情标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "detailMetaColor", group: "详情颜色", name: "详情副标题色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "detailSubMetaColor", group: "详情颜色", name: "详情演员导演色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "detailSourceColor", group: "详情颜色", name: "详情来源色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "detailIntroColor", group: "详情颜色", name: "简介文字色", defaultRGBA: [0, 0, 0, 0.85], defaultDescription: "主文字色85%"),
        TuningColorParam(key: "episodeTextColor", group: "详情颜色", name: "选集字色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "episodeDividerColor", group: "详情颜色", name: "选集分隔线色", defaultRGBA: [0.24, 0.24, 0.26, 0.29], defaultDescription: "系统分隔线"),
        TuningColorParam(key: "episodeCellBgColor", group: "详情颜色", name: "选集格子底色", defaultRGBA: [1, 1, 1, 0], defaultDescription: "未覆盖时透明"),
        TuningColorParam(key: "episodeProgressColor", group: "详情颜色", name: "选集进度条色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "playerBackgroundColor", group: "播放器颜色", name: "播放器背景色", defaultRGBA: [0, 0, 0, 1], defaultDescription: ""),
        TuningColorParam(key: "playerTextColor", group: "播放器颜色", name: "播放器文字/图标色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "playerDimColor", group: "播放器颜色", name: "控制层变暗色", defaultRGBA: [0, 0, 0, 1], defaultDescription: ""),
        TuningColorParam(key: "hudBgColor", group: "播放器颜色", name: "提示框底色", defaultRGBA: [0, 0, 0, 1], defaultDescription: ""),
        TuningColorParam(key: "hudTextColor", group: "播放器颜色", name: "提示框字色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "panelBgColor", group: "播放器颜色", name: "音量/分辨率面板底色", defaultRGBA: [0, 0, 0, 1], defaultDescription: ""),
        TuningColorParam(key: "panelTextColor", group: "播放器颜色", name: "面板字色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "qualitySelectedBgColor", group: "播放器颜色", name: "分辨率选中底色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "qualityUnselectedBgColor", group: "播放器颜色", name: "分辨率未选中底色", defaultRGBA: [1, 1, 1, 0.14], defaultDescription: ""),
        TuningColorParam(key: "backButtonBgColor", group: "播放器颜色", name: "全屏返回钮底色", defaultRGBA: [0, 0, 0, 0.35], defaultDescription: ""),
        TuningColorParam(key: "playerSliderTrackColor", group: "播放器颜色", name: "播放滑杆轨道色", defaultRGBA: [1, 1, 1, 0.28], defaultDescription: ""),
        TuningColorParam(key: "playerSliderFillColor", group: "播放器颜色", name: "播放滑杆填充色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "playerThumbHighlightColor", group: "播放器颜色", name: "播放滑块头高光色", defaultRGBA: [1, 1, 1, 0.95], defaultDescription: ""),
        TuningColorParam(key: "playerThumbMidColor", group: "播放器颜色", name: "播放滑块头中间色", defaultRGBA: [1, 1, 1, 0.25], defaultDescription: ""),
        TuningColorParam(key: "playerThumbStrokeColor", group: "播放器颜色", name: "播放滑块头描边色", defaultRGBA: [1, 1, 1, 0.9], defaultDescription: ""),
        TuningColorParam(key: "playerThumbShadowColor", group: "播放器颜色", name: "播放滑块头阴影色", defaultRGBA: [0, 0, 0, 0.3], defaultDescription: ""),
        TuningColorParam(key: "playerChipBgColor", group: "播放器颜色", name: "播放页胶囊底色", defaultRGBA: [1, 1, 1, 0.16], defaultDescription: ""),
        TuningColorParam(key: "playerCardBgColor", group: "播放器颜色", name: "播放页卡片底色", defaultRGBA: [1, 1, 1, 0.1], defaultDescription: ""),
        TuningColorParam(key: "playerPanelBgColor", group: "播放器颜色", name: "诊断面板底色", defaultRGBA: [1, 1, 1, 0.06], defaultDescription: ""),
        TuningColorParam(key: "playerBadgeBgColor", group: "播放器颜色", name: "播放页角标底色", defaultRGBA: [0, 0, 0, 0.55], defaultDescription: ""),
        TuningColorParam(key: "rateSelectedBgColor", group: "播放器颜色", name: "倍速选中底色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "rateUnselectedBgColor", group: "播放器颜色", name: "倍速未选中底色", defaultRGBA: [1, 1, 1, 0.14], defaultDescription: ""),
        TuningColorParam(key: "playerEpisodeSelectedBgColor", group: "播放器颜色", name: "播放页选集选中底色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "playerEpisodeBgColor", group: "播放器颜色", name: "播放页选集底色", defaultRGBA: [1, 1, 1, 0.12], defaultDescription: ""),
        TuningColorParam(key: "menuIconGradientStartColor", group: "我的与设置颜色", name: "菜单图标渐变起始色", defaultRGBA: [0.16, 0.55, 0.36, 0.75], defaultDescription: "跟随强调色75%"),
        TuningColorParam(key: "menuIconGradientEndColor", group: "我的与设置颜色", name: "菜单图标渐变结束色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "menuIconTextColor", group: "我的与设置颜色", name: "菜单图标字色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "menuTitleColor", group: "我的与设置颜色", name: "菜单标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "menuChevronColor", group: "我的与设置颜色", name: "菜单箭头色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "statValueColor", group: "我的与设置颜色", name: "统计数字色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "statLabelColor", group: "我的与设置颜色", name: "统计标签色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "footnoteColor", group: "我的与设置颜色", name: "我的页脚注色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "versionIconColor", group: "我的与设置颜色", name: "版本页图标色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "versionFeatureColor", group: "我的与设置颜色", name: "版本特点文字色", defaultRGBA: [0, 0, 0, 0.88], defaultDescription: "主文字色88%"),
        TuningColorParam(key: "settingsRowTitleColor", group: "我的与设置颜色", name: "设置行标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "settingsRowSubColor", group: "我的与设置颜色", name: "设置行说明色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "themeSwatchStrokeColor", group: "我的与设置颜色", name: "主题色圆描边色", defaultRGBA: [1, 1, 1, 0.8], defaultDescription: ""),
        TuningColorParam(key: "arrangeSelectedBgColor", group: "收藏与历史颜色", name: "排列选中底色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "arrangeSelectedTextColor", group: "收藏与历史颜色", name: "排列选中字色", defaultRGBA: [1, 1, 1, 1], defaultDescription: ""),
        TuningColorParam(key: "arrangeTextColor", group: "收藏与历史颜色", name: "排列未选中字色", defaultRGBA: [0, 0, 0, 0.65], defaultDescription: "主文字色65%"),
        TuningColorParam(key: "sortButtonTextColor", group: "收藏与历史颜色", name: "排序按钮字色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "libraryTitleColor", group: "收藏与历史颜色", name: "列表标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "libraryDetailColor", group: "收藏与历史颜色", name: "列表说明色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "libraryChevronColor", group: "收藏与历史颜色", name: "列表箭头色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "libraryProgressColor", group: "收藏与历史颜色", name: "历史进度条色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "libraryPlayIconColor", group: "收藏与历史颜色", name: "历史播放图标色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "libraryGridTitleColor", group: "收藏与历史颜色", name: "网格卡标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "libraryGridCaptionColor", group: "收藏与历史颜色", name: "网格卡说明色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "guideIconColor", group: "使用说明颜色", name: "说明主题图标色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "guideTitleColor", group: "使用说明颜色", name: "说明主题标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "guideMetaColor", group: "使用说明颜色", name: "说明项数/箭头色", defaultRGBA: [0, 0, 0, 0.55], defaultDescription: "主文字色55%"),
        TuningColorParam(key: "guideBulletColor", group: "使用说明颜色", name: "说明圆点色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "guideChildTitleColor", group: "使用说明颜色", name: "说明子标题色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "guideBodyColor", group: "使用说明颜色", name: "说明正文色", defaultRGBA: [0, 0, 0, 0.82], defaultDescription: "主文字色82%"),
        TuningColorParam(key: "sourceStatusOkColor", group: "源管理颜色", name: "源状态正常色", defaultRGBA: [0.16, 0.78, 0.35, 1], defaultDescription: "系统绿"),
        TuningColorParam(key: "sourceStatusFailColor", group: "源管理颜色", name: "源状态异常色", defaultRGBA: [1, 0.58, 0, 1], defaultDescription: "系统橙"),
        TuningColorParam(key: "sourceStatusUnknownColor", group: "源管理颜色", name: "源状态未知色", defaultRGBA: [0.56, 0.56, 0.58, 0.6], defaultDescription: "系统灰60%"),
        TuningColorParam(key: "sourceStatusDisabledColor", group: "源管理颜色", name: "源状态停用色", defaultRGBA: [0.56, 0.56, 0.58, 1], defaultDescription: "系统灰"),
        TuningColorParam(key: "sourceTitleColor", group: "源管理颜色", name: "源名称色", defaultRGBA: [0, 0, 0, 1], defaultDescription: "跟随主文字色"),
        TuningColorParam(key: "sourceDetailColor", group: "源管理颜色", name: "源说明色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "networkCheckedColor", group: "网络颜色", name: "分流规则已选色", defaultRGBA: [0.16, 0.55, 0.36, 1], defaultDescription: "跟随强调色"),
        TuningColorParam(key: "networkUncheckedColor", group: "网络颜色", name: "分流规则未选色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "networkCodeColor", group: "网络颜色", name: "规则代码字色", defaultRGBA: [0, 0, 0, 0.8], defaultDescription: "主文字色80%"),
        TuningColorParam(key: "directTextColor", group: "直达链接颜色", name: "直达说明色", defaultRGBA: [0.47, 0.47, 0.5, 1], defaultDescription: "跟随次文字色"),
        TuningColorParam(key: "directFieldBgColor", group: "直达链接颜色", name: "直达输入框底色", defaultRGBA: [1, 1, 1, 0.35], defaultDescription: "未覆盖时毛玻璃"),
    ]
    static let boolParams: [TuningBoolParam] = [
        TuningBoolParam(key: "bgImageEnabled", group: "背景图片", name: "显示背景图片", defaultValue: true),
        TuningBoolParam(key: "showBlob1", group: "显隐开关", name: "显示光斑1", defaultValue: true),
        TuningBoolParam(key: "showBlob2", group: "显隐开关", name: "显示光斑2", defaultValue: true),
        TuningBoolParam(key: "showBlob3", group: "显隐开关", name: "显示光斑3", defaultValue: true),
        TuningBoolParam(key: "showMountainsTuning", group: "显隐开关", name: "显示远山(调参总开关)", defaultValue: true),
        TuningBoolParam(key: "showMountainFar", group: "显隐开关", name: "显示远山层", defaultValue: true),
        TuningBoolParam(key: "showMountainNear", group: "显隐开关", name: "显示近山层", defaultValue: true),
        TuningBoolParam(key: "showGlassStroke", group: "显隐开关", name: "玻璃卡显示描边(低版本兜底)", defaultValue: true),
        TuningBoolParam(key: "showGlassShadow", group: "显隐开关", name: "玻璃卡显示阴影(低版本兜底)", defaultValue: true),
        TuningBoolParam(key: "glassInteractiveTuning", group: "显隐开关", name: "玻璃卡交互形变(调参总开关)", defaultValue: true),
        TuningBoolParam(key: "showSliderStroke", group: "显隐开关", name: "设置滑杆显示描边", defaultValue: true),
        TuningBoolParam(key: "showSliderShadow", group: "显隐开关", name: "设置滑杆头显示阴影", defaultValue: true),
        TuningBoolParam(key: "showToggleStroke", group: "显隐开关", name: "开关显示描边", defaultValue: true),
        TuningBoolParam(key: "showToggleShadow", group: "显隐开关", name: "开关圆钮显示阴影", defaultValue: true),
        TuningBoolParam(key: "showSegmentedStroke", group: "显隐开关", name: "分段控件显示描边", defaultValue: true),
        TuningBoolParam(key: "showButtonStroke", group: "显隐开关", name: "玻璃按钮显示描边", defaultValue: true),
        TuningBoolParam(key: "showButtonShadow", group: "显隐开关", name: "玻璃按钮显示阴影", defaultValue: true),
        TuningBoolParam(key: "showEmptyIcon", group: "显隐开关", name: "空状态显示图标", defaultValue: true),
        TuningBoolParam(key: "showCategoryStroke", group: "显隐开关", name: "分类胶囊显示描边", defaultValue: true),
        TuningBoolParam(key: "showSearchHistory", group: "显隐开关", name: "显示历史搜索区", defaultValue: true),
        TuningBoolParam(key: "showPosterPlaceholderIcon", group: "显隐开关", name: "海报占位显示图标", defaultValue: true),
        TuningBoolParam(key: "showSourceBadgeTuning", group: "显隐开关", name: "显示来源角标(调参总开关)", defaultValue: true),
        TuningBoolParam(key: "showRemarkBadgeTuning", group: "显隐开关", name: "显示备注角标(调参总开关)", defaultValue: true),
        TuningBoolParam(key: "showCardSubtitleTuning", group: "显隐开关", name: "显示卡片副标题(调参总开关)", defaultValue: true),
        TuningBoolParam(key: "showDetailPoster", group: "显隐开关", name: "详情显示海报", defaultValue: true),
        TuningBoolParam(key: "showDetailSource", group: "显隐开关", name: "详情显示来源", defaultValue: true),
        TuningBoolParam(key: "showDetailIntro", group: "显隐开关", name: "详情显示简介", defaultValue: true),
        TuningBoolParam(key: "showEpisodeDividers", group: "显隐开关", name: "选集显示分隔线", defaultValue: true),
        TuningBoolParam(key: "showEpisodeProgress", group: "显隐开关", name: "选集显示观看进度", defaultValue: true),
        TuningBoolParam(key: "showCenterButtons", group: "显隐开关", name: "播放器显示中央按钮", defaultValue: true),
        TuningBoolParam(key: "showProgressRow", group: "显隐开关", name: "播放器显示进度行", defaultValue: true),
        TuningBoolParam(key: "showBackButton", group: "显隐开关", name: "全屏显示返回箭头", defaultValue: true),
        TuningBoolParam(key: "showHud", group: "显隐开关", name: "播放器显示音量亮度提示", defaultValue: true),
        TuningBoolParam(key: "showMenuChevron", group: "显隐开关", name: "菜单显示右箭头", defaultValue: true),
        TuningBoolParam(key: "showStatsCard", group: "显隐开关", name: "我的页显示统计卡", defaultValue: true),
        TuningBoolParam(key: "showFootnote", group: "显隐开关", name: "我的页显示脚注", defaultValue: true),
        TuningBoolParam(key: "showLibraryChevron", group: "显隐开关", name: "列表显示右箭头", defaultValue: true),
        TuningBoolParam(key: "showLibraryProgress", group: "显隐开关", name: "历史显示进度条", defaultValue: true),
        TuningBoolParam(key: "showGuideBullet", group: "显隐开关", name: "说明显示圆点", defaultValue: true),
        TuningBoolParam(key: "showSourceStatusDot", group: "显隐开关", name: "源显示状态圆点", defaultValue: true),
        TuningBoolParam(key: "showLaunchProgress", group: "显隐开关", name: "启动页显示加载圈", defaultValue: true),
        TuningBoolParam(key: "showTabLabels", group: "显隐开关", name: "底栏显示文字标签", defaultValue: true),
    ]
    static let choiceParams: [TuningChoiceParam] = [
        TuningChoiceParam(key: "gradientDirection", group: "背景位置与形状", name: "背景渐变方向", options: ["原方向", "上→下", "左上→右下", "左→右", "下→上", "右上→左下", "自定义起止点"], defaultIndex: 0),
        TuningChoiceParam(key: "bgImageContentMode", group: "背景图片", name: "背景图填充方式", options: ["铺满裁剪", "完整显示"], defaultIndex: 0),
        TuningChoiceParam(key: "glassStyle", group: "玻璃细节", name: "玻璃卡样式", options: ["自动(系统)", "原生液态玻璃", "毛玻璃", "纯色"], defaultIndex: 0),
        TuningChoiceParam(key: "sectionTitleWeight", group: "字体与排版", name: "区块标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 6),
        TuningChoiceParam(key: "sectionTitleDesign", group: "字体与排版", name: "区块标题字体设计", options: ["默认", "圆体", "衬线", "等宽"], defaultIndex: 1),
        TuningChoiceParam(key: "sectionTitleAlignment", group: "字体与排版", name: "区块标题对齐", options: ["左", "中", "右"], defaultIndex: 0),
        TuningChoiceParam(key: "emptyTitleWeight", group: "字体与排版", name: "空状态标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "emptyAlignment", group: "字体与排版", name: "空状态对齐", options: ["左", "中", "右"], defaultIndex: 1),
        TuningChoiceParam(key: "buttonWeight", group: "字体与排版", name: "玻璃按钮字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "segmentedSelectedWeight", group: "字体与排版", name: "分段选中字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "segmentedWeight", group: "字体与排版", name: "分段未选中字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 3),
        TuningChoiceParam(key: "categorySelectedWeight", group: "字体与排版", name: "分类选中字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 6),
        TuningChoiceParam(key: "categoryWeight", group: "字体与排版", name: "分类未选中字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 3),
        TuningChoiceParam(key: "searchHistoryTitleWeight", group: "字体与排版", name: "历史搜索标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "badgeWeight", group: "字体与排版", name: "来源角标字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "remarkBadgeWeight", group: "字体与排版", name: "备注角标字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 4),
        TuningChoiceParam(key: "cardTitleWeight", group: "字体与排版", name: "卡片标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "cardSubtitleWeight", group: "字体与排版", name: "卡片副标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 3),
        TuningChoiceParam(key: "cardTextAlignmentMode", group: "字体与排版", name: "卡片文字对齐方式", options: ["短名居中长名左", "全部左对齐", "全部居中", "全部右对齐"], defaultIndex: 0),
        TuningChoiceParam(key: "detailTitleWeight", group: "字体与排版", name: "详情标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 6),
        TuningChoiceParam(key: "detailTitleDesign", group: "字体与排版", name: "详情标题字体设计", options: ["默认", "圆体", "衬线", "等宽"], defaultIndex: 1),
        TuningChoiceParam(key: "detailTitleAlignment", group: "字体与排版", name: "详情标题对齐", options: ["左", "中", "右"], defaultIndex: 0),
        TuningChoiceParam(key: "episodeWeight", group: "字体与排版", name: "选集字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 4),
        TuningChoiceParam(key: "introAlignment", group: "字体与排版", name: "简介对齐", options: ["左", "中", "右"], defaultIndex: 0),
        TuningChoiceParam(key: "hudWeight", group: "字体与排版", name: "播放提示字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "qualityWeight", group: "字体与排版", name: "分辨率选项字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "controlIconWeight", group: "字体与排版", name: "播放控制图标字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "launchIconWeight", group: "字体与排版", name: "启动页图标字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 2),
        TuningChoiceParam(key: "launchTitleWeight", group: "字体与排版", name: "启动页标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "menuTitleWeight", group: "字体与排版", name: "菜单标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "statValueWeight", group: "字体与排版", name: "统计数字字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 6),
        TuningChoiceParam(key: "statValueDesign", group: "字体与排版", name: "统计数字字体设计", options: ["默认", "圆体", "衬线", "等宽"], defaultIndex: 1),
        TuningChoiceParam(key: "libraryTitleWeight", group: "字体与排版", name: "列表标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "libraryGridTitleWeight", group: "字体与排版", name: "网格卡标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "libraryGridAlignmentMode", group: "字体与排版", name: "网格卡文字对齐方式", options: ["短名居中长名左", "全部左对齐", "全部居中", "全部右对齐"], defaultIndex: 0),
        TuningChoiceParam(key: "arrangeIconWeight", group: "字体与排版", name: "排列图标字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "guideTitleWeight", group: "字体与排版", name: "说明主题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "guideChildTitleWeight", group: "字体与排版", name: "说明子标题字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "sourceTitleWeight", group: "字体与排版", name: "源名称字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 5),
        TuningChoiceParam(key: "tabIconWeight", group: "字体与排版", name: "底栏图标字重", options: ["极细", "细", "轻", "常规", "中等", "半粗", "粗", "特粗", "黑"], defaultIndex: 3),
        TuningChoiceParam(key: "homeContentAlignment", group: "字体与排版", name: "首页内容对齐", options: ["左", "中", "右"], defaultIndex: 0),
        TuningChoiceParam(key: "detailContentAlignment", group: "字体与排版", name: "详情内容对齐", options: ["左", "中", "右"], defaultIndex: 0),
        TuningChoiceParam(key: "mineContentAlignment", group: "字体与排版", name: "我的页内容对齐", options: ["左", "中", "右"], defaultIndex: 0),
    ]

    @Published private(set) var values: [String: Double] = [:]
    @Published private(set) var colorValues: [String: [Double]] = [:]
    @Published private(set) var boolValues: [String: Bool] = [:]
    @Published private(set) var choiceValues: [String: Int] = [:]
    /// 用户选的背景图片（降采样后存沙盒文件，全 App 共用同一张缓存图）
    @Published private(set) var backgroundImage: UIImage? = nil
    private let defaultsKey = "tuningValuesV1"
    private let colorKey = "tuningColorsV1"
    private let boolKey = "tuningBoolsV1"
    private let choiceKey = "tuningChoicesV1"

    init() {
        let defaults = UserDefaults.standard
        if let saved = defaults.dictionary(forKey: defaultsKey) as? [String: Double] {
            values = saved
        }
        if let saved = defaults.dictionary(forKey: colorKey) as? [String: [Double]] {
            colorValues = saved
        }
        if let saved = defaults.dictionary(forKey: boolKey) as? [String: Bool] {
            boolValues = saved
        }
        if let saved = defaults.dictionary(forKey: choiceKey) as? [String: Int] {
            choiceValues = saved
        }
        // 背景图文件已是降采样版，后台解码一次缓存，不挡启动首帧
        let url = Self.backgroundImageURL
        if FileManager.default.fileExists(atPath: url.path) {
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let image = UIImage(contentsOfFile: url.path) else { return }
                DispatchQueue.main.async { self?.backgroundImage = image }
            }
        }
    }

    // MARK: 背景图片（沙盒文件存储，不进 UserDefaults / 导出 JSON）

    private static var backgroundImageURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                            in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("tuning-background.jpg")
    }

    var hasBackgroundImage: Bool { backgroundImage != nil }

    /// 选图后调用：先降采样到屏幕级别再存沙盒，避免原图全尺寸反复解码
    @discardableResult
    func setBackgroundImage(data: Data) -> Bool {
        guard let image = Self.downsampledImage(from: data, maxPixelSize: 2048),
              let jpeg = image.jpegData(compressionQuality: 0.85) else { return false }
        let url = Self.backgroundImageURL
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try jpeg.write(to: url, options: .atomic)
        } catch { return false }
        backgroundImage = image
        return true
    }

    func clearBackgroundImage() {
        backgroundImage = nil
        try? FileManager.default.removeItem(at: Self.backgroundImageURL)
    }

    /// 一键只显示背景图：关掉光斑与远山（不强制，之后可在显隐开关里再打开）
    func showOnlyBackgroundImage() {
        setBool("showBlob1", false)
        setBool("showBlob2", false)
        setBool("showBlob3", false)
        setBool("showMountainsTuning", false)
    }

    private static func downsampledImage(from data: Data, maxPixelSize: Int) -> UIImage? {
        let options: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithData(data as CFData, options as CFDictionary) else {
            return UIImage(data: data)
        }
        let thumbOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(
                source, 0, thumbOptions as CFDictionary) else {
            return UIImage(data: data)
        }
        return UIImage(cgImage: cgImage)
    }

    /// CGFloat 读取（尺寸/间距/字号）
    // 默认值做成字典：界面每帧要读几百次，不能每次拼数组再线性查找
    private static let numericDefaults = Dictionary(
        params.map { ($0.key, $0.defaultValue) }, uniquingKeysWith: { first, _ in first })
    private static let boolDefaults = Dictionary(
        boolParams.map { ($0.key, $0.defaultValue) }, uniquingKeysWith: { first, _ in first })
    private static let choiceDefaults = Dictionary(
        choiceParams.map { ($0.key, $0.defaultIndex) }, uniquingKeysWith: { first, _ in first })

    func v(_ key: String) -> CGFloat { CGFloat(d(key)) }
    /// Double 读取（不透明度/时长/倍数）
    func d(_ key: String) -> Double {
        if let value = values[key] { return value }
        return Self.numericDefaults[key] ?? 0
    }

    /// 高品质预设：一键套用整套数值（只改列出的项，其余保持）
    static let presets: [(name: String, desc: String, values: [String: Double])] = [
        ("清新森绿", "默认自然风，间距适中、玻璃轻透",
         ["tabIconSize": 20, "categorySpacing": 8.4, "navHideThreshold": 75]),
        ("大字易读", "字号放大、间距拉开，适合远看",
         ["cardTitleSize": 17, "cardSubtitleSize": 13, "categoryFontSize": 16, "tabIconSize": 24]),
        ("紧凑信息流", "小字密排，一屏看更多",
         ["cardTitleSize": 13, "cardSubtitleSize": 11, "categoryFontSize": 13, "tabIconSize": 18]),
        ("沉浸影院", "顶部更晚隐藏、动画更缓，氛围感强",
         ["navHideThreshold": 110, "navAnimDuration": 0.35, "tabIconSize": 22]),
        ("极简轻盈", "元素缩小、留白增多",
         ["tabIconSize": 18, "categorySpacing": 12, "cardTitleSize": 14]),
    ]

    func applyPreset(_ values: [String: Double]) {
        for (key, value) in values where Self.params.contains(where: { $0.key == key }) {
            self.values[key] = value
        }
        UserDefaults.standard.set(self.values, forKey: defaultsKey)
        objectWillChange.send()
    }

    func set(_ key: String, _ value: Double) {
        values[key] = value
        UserDefaults.standard.set(values, forKey: defaultsKey)
    }

    func isChanged(_ param: TuningParam) -> Bool {
        abs(d(param.key) - param.defaultValue) > 0.0001
    }

    var changedParams: [TuningParam] { Self.params.filter { isChanged($0) } }


    // MARK: 颜色 / 开关 / 枚举

    /// 颜色读取：未覆盖时返回调用处原色（强调色/系统色/深浅色逻辑不变），
    /// 覆盖后用面板选的颜色。保证不调时界面与之前完全一致。
    func c(_ key: String, fallback: Color) -> Color {
        guard let rgba = colorValues[key], rgba.count == 4 else { return fallback }
        return Color(red: rgba[0], green: rgba[1], blue: rgba[2], opacity: rgba[3])
    }

    func hasColorOverride(_ key: String) -> Bool { colorValues[key] != nil }

    func colorForPicker(_ param: TuningColorParam) -> Color {
        c(param.key, fallback: param.defaultColor)
    }

    func setColor(_ key: String, _ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        colorValues[key] = [Double(r), Double(g), Double(b), Double(a)]
        UserDefaults.standard.set(colorValues, forKey: colorKey)
    }

    func clearColor(_ key: String) {
        colorValues.removeValue(forKey: key)
        UserDefaults.standard.set(colorValues, forKey: colorKey)
    }

    func isColorChanged(_ param: TuningColorParam) -> Bool { hasColorOverride(param.key) }

    func b(_ key: String) -> Bool {
        if let value = boolValues[key] { return value }
        return Self.boolDefaults[key] ?? true
    }

    func setBool(_ key: String, _ value: Bool) {
        boolValues[key] = value
        UserDefaults.standard.set(boolValues, forKey: boolKey)
    }

    func isBoolChanged(_ param: TuningBoolParam) -> Bool { b(param.key) != param.defaultValue }

    func choice(_ key: String) -> Int {
        if let value = choiceValues[key] { return value }
        return Self.choiceDefaults[key] ?? 0
    }

    func setChoice(_ key: String, _ value: Int) {
        choiceValues[key] = value
        UserDefaults.standard.set(choiceValues, forKey: choiceKey)
    }

    func isChoiceChanged(_ param: TuningChoiceParam) -> Bool {
        choice(param.key) != param.defaultIndex
    }

    /// 字重枚举（选项顺序与目录 WEIGHTS 一致）
    func weight(_ key: String) -> Font.Weight {
        switch choice(key) {
        case 0: return .ultraLight
        case 1: return .thin
        case 2: return .light
        case 4: return .medium
        case 5: return .semibold
        case 6: return .bold
        case 7: return .heavy
        case 8: return .black
        default: return .regular
        }
    }

    func textAlignment(_ key: String) -> TextAlignment {
        switch choice(key) {
        case 1: return .center
        case 2: return .trailing
        default: return .leading
        }
    }

    func horizontalAlignment(_ key: String) -> HorizontalAlignment {
        switch choice(key) {
        case 1: return .center
        case 2: return .trailing
        default: return .leading
        }
    }

    func frameAlignment(_ key: String) -> Alignment {
        switch choice(key) {
        case 1: return .center
        case 2: return .trailing
        default: return .leading
        }
    }

    func fontDesign(_ key: String) -> Font.Design {
        switch choice(key) {
        case 1: return .rounded
        case 2: return .serif
        case 3: return .monospaced
        default: return .default
        }
    }

    var totalCount: Int {
        Self.params.count + Self.colorParams.count
            + Self.boolParams.count + Self.choiceParams.count
    }

    var totalChangedCount: Int {
        changedParams.count
            + Self.colorParams.filter { isColorChanged($0) }.count
            + Self.boolParams.filter { isBoolChanged($0) }.count
            + Self.choiceParams.filter { isChoiceChanged($0) }.count
    }

    func resetGroup(_ group: String) {
        if group == "背景图片" { clearBackgroundImage() }
        for param in Self.params where param.group == group {
            values.removeValue(forKey: param.key)
        }
        for param in Self.colorParams where param.group == group {
            colorValues.removeValue(forKey: param.key)
        }
        for param in Self.boolParams where param.group == group {
            boolValues.removeValue(forKey: param.key)
        }
        for param in Self.choiceParams where param.group == group {
            choiceValues.removeValue(forKey: param.key)
        }
        persistAll()
    }

    private func persistAll() {
        let defaults = UserDefaults.standard
        defaults.set(values, forKey: defaultsKey)
        defaults.set(colorValues, forKey: colorKey)
        defaults.set(boolValues, forKey: boolKey)
        defaults.set(choiceValues, forKey: choiceKey)
    }

    func resetAll() {
        clearBackgroundImage()
        values = [:]
        colorValues = [:]
        boolValues = [:]
        choiceValues = [:]
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: defaultsKey)
        defaults.removeObject(forKey: colorKey)
        defaults.removeObject(forKey: boolKey)
        defaults.removeObject(forKey: choiceKey)
    }

    private func format(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value))
            : String(format: "%.3f", value).replacingOccurrences(of: "0+$", with: "", options: .regularExpression)
    }

    /// 全部参数文本（分组），供复制发回定版
    func exportText(onlyChanged: Bool) -> String {
        var out = ["LibreTV Glass 调参参数\(onlyChanged ? "（仅改动）" : "")，已改 \(totalChangedCount) / \(totalCount) 项",
                   "背景图片：\(hasBackgroundImage ? "已设置" : "未设置")（图片本身不随参数导出，需单独提供原图；背景图开关/模糊/遮罩等参数在下方）"]
        var lastGroup = ""
        func groupHeader(_ group: String) {
            if group != lastGroup {
                out.append("\n【\(group)】")
                lastGroup = group
            }
        }
        for param in Self.params where !onlyChanged || isChanged(param) {
            groupHeader(param.group)
            let mark = isChanged(param) ? "（原 \(format(param.defaultValue))）" : ""
            out.append("\(param.name) \(param.key) = \(format(d(param.key)))\(mark)")
        }
        for param in Self.colorParams where !onlyChanged || isColorChanged(param) {
            groupHeader(param.group)
            let rgba = colorValues[param.key] ?? param.defaultRGBA
            let mark = isColorChanged(param)
                ? "（原 \(param.defaultDescription.isEmpty ? hex(param.defaultRGBA) : param.defaultDescription)）" : ""
            out.append("\(param.name) \(param.key) = \(hex(rgba)) rgba(\(rgba.map { format($0) }.joined(separator: ",")))\(mark)")
        }
        for param in Self.boolParams where !onlyChanged || isBoolChanged(param) {
            groupHeader(param.group)
            let mark = isBoolChanged(param) ? "（原 \(param.defaultValue ? "开" : "关")）" : ""
            out.append("\(param.name) \(param.key) = \(b(param.key) ? "开" : "关")\(mark)")
        }
        for param in Self.choiceParams where !onlyChanged || isChoiceChanged(param) {
            groupHeader(param.group)
            let value = choice(param.key)
            let label = param.options.indices.contains(value) ? param.options[value] : "\(value)"
            let mark = isChoiceChanged(param)
                ? "（原 \(param.options[param.defaultIndex])）" : ""
            out.append("\(param.name) \(param.key) = \(label)\(mark)")
        }
        if onlyChanged && totalChangedCount == 0 { out.append("（没有改动过的参数）") }
        return out.joined(separator: "\n")
    }

    func hex(_ rgba: [Double]) -> String {
        func byte(_ value: Double) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X%02X",
                      byte(rgba[0]), byte(rgba[1]), byte(rgba[2]), byte(rgba[3]))
    }

    // MARK: JSON 导出 / 导入（自描述：key + 中文名 + 当前值 + 默认值 + 差异清单）

    func exportJSON() -> String {
        var diffs: [[String: Any]] = []
        let numeric: [[String: Any]] = Self.params.map { param in
            let changed = isChanged(param)
            if changed {
                diffs.append(["type": "numeric", "key": param.key, "group": param.group,
                              "name": param.name, "value": d(param.key),
                              "defaultValue": param.defaultValue])
            }
            return ["key": param.key, "group": param.group, "name": param.name,
                    "value": d(param.key), "defaultValue": param.defaultValue,
                    "changed": changed]
        }
        let colors: [[String: Any]] = Self.colorParams.map { param in
            let rgba = colorValues[param.key] ?? param.defaultRGBA
            let changed = isColorChanged(param)
            let value: [String: Any] = ["r": rgba[0], "g": rgba[1], "b": rgba[2],
                                        "a": rgba[3], "hex": hex(rgba)]
            let def: [String: Any] = ["r": param.defaultRGBA[0], "g": param.defaultRGBA[1],
                                      "b": param.defaultRGBA[2], "a": param.defaultRGBA[3],
                                      "hex": hex(param.defaultRGBA)]
            if changed {
                diffs.append(["type": "color", "key": param.key, "group": param.group,
                              "name": param.name, "value": value, "defaultValue": def,
                              "defaultDescription": param.defaultDescription])
            }
            return ["key": param.key, "group": param.group, "name": param.name,
                    "value": value, "defaultValue": def,
                    "defaultDescription": param.defaultDescription,
                    "isOverride": changed, "changed": changed]
        }
        let bools: [[String: Any]] = Self.boolParams.map { param in
            let changed = isBoolChanged(param)
            if changed {
                diffs.append(["type": "bool", "key": param.key, "group": param.group,
                              "name": param.name, "value": b(param.key),
                              "defaultValue": param.defaultValue])
            }
            return ["key": param.key, "group": param.group, "name": param.name,
                    "value": b(param.key), "defaultValue": param.defaultValue,
                    "changed": changed]
        }
        let choices: [[String: Any]] = Self.choiceParams.map { param in
            let value = choice(param.key)
            let changed = isChoiceChanged(param)
            if changed {
                diffs.append(["type": "choice", "key": param.key, "group": param.group,
                              "name": param.name, "value": value,
                              "valueLabel": param.options.indices.contains(value) ? param.options[value] : "",
                              "defaultValue": param.defaultIndex,
                              "defaultLabel": param.options[param.defaultIndex]])
            }
            return ["key": param.key, "group": param.group, "name": param.name,
                    "options": param.options, "value": value,
                    "valueLabel": param.options.indices.contains(value) ? param.options[value] : "",
                    "defaultValue": param.defaultIndex,
                    "defaultLabel": param.options[param.defaultIndex],
                    "changed": changed]
        }
        let root: [String: Any] = [
            "format": "LibreTVGlassTuning",
            "version": 1,
            "appVersion": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "",
            "exportedAt": ISO8601DateFormatter().string(from: Date()),
            "totalCount": totalCount,
            "changedCount": totalChangedCount,
            "numeric": numeric,
            "colors": colors,
            "bools": bools,
            "choices": choices,
            "backgroundImage": [
                "hasImage": hasBackgroundImage,
                "note": "背景图片本身不包含在导出数据中，需单独提供原图；背景图开关/模糊/遮罩/饱和度/缩放/偏移/渐变叠加等参数在 numeric/bools/choices 中",
            ] as [String: Any],
            "diffs": diffs,
        ]
        guard let data = try? JSONSerialization.data(
                withJSONObject: root, options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }

    /// 导入本面板导出的 JSON，返回应用的参数个数；格式不对返回 nil
    func importJSON(_ text: String) -> Int? {
        guard let data = text.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { return nil }
        var applied = 0
        if let numeric = root["numeric"] as? [[String: Any]] {
            for item in numeric {
                guard let key = item["key"] as? String,
                      Self.params.contains(where: { $0.key == key }),
                      let value = (item["value"] as? NSNumber)?.doubleValue else { continue }
                values[key] = value
                applied += 1
            }
        }
        if let colors = root["colors"] as? [[String: Any]] {
            for item in colors {
                guard let key = item["key"] as? String,
                      Self.colorParams.contains(where: { $0.key == key }) else { continue }
                if (item["isOverride"] as? Bool) == false {
                    colorValues.removeValue(forKey: key)
                    applied += 1
                    continue
                }
                guard let value = item["value"] as? [String: Any],
                      let r = (value["r"] as? NSNumber)?.doubleValue,
                      let g = (value["g"] as? NSNumber)?.doubleValue,
                      let b = (value["b"] as? NSNumber)?.doubleValue,
                      let a = (value["a"] as? NSNumber)?.doubleValue else { continue }
                colorValues[key] = [r, g, b, a]
                applied += 1
            }
        }
        if let bools = root["bools"] as? [[String: Any]] {
            for item in bools {
                guard let key = item["key"] as? String,
                      Self.boolParams.contains(where: { $0.key == key }),
                      let value = item["value"] as? Bool else { continue }
                boolValues[key] = value
                applied += 1
            }
        }
        if let choices = root["choices"] as? [[String: Any]] {
            for item in choices {
                guard let key = item["key"] as? String,
                      let param = Self.choiceParams.first(where: { $0.key == key }),
                      let value = (item["value"] as? NSNumber)?.intValue,
                      param.options.indices.contains(value) else { continue }
                choiceValues[key] = value
                applied += 1
            }
        }
        guard applied > 0 else { return nil }
        persistAll()
        return applied
    }

}


// MARK: - 调参面板页

struct TuningPanelView: View {
    @EnvironmentObject private var tuning: TuningStore
    @EnvironmentObject private var settings: SettingsStore
    @State private var searchText = ""
    @State private var message: String? = nil
    @State private var confirmReset = false
    @State private var resetGroupName: String? = nil
    @State private var expandedGroups: Set<String> = []
    @State private var shareFile: ExportFile? = nil
    @State private var showImport = false
    @State private var importText = ""
    @State private var photoItem: PhotosPickerItem? = nil

    private var query: String {
        searchText.trimmingCharacters(in: .whitespaces)
    }

    private func matches(_ name: String, _ key: String, _ group: String) -> Bool {
        query.isEmpty || name.contains(query)
            || key.localizedCaseInsensitiveContains(query)
            || group.contains(query)
    }

    private var visibleNumeric: [TuningParam] {
        TuningStore.params.filter { matches($0.name, $0.key, $0.group) }
    }
    private var visibleColors: [TuningColorParam] {
        TuningStore.colorParams.filter { matches($0.name, $0.key, $0.group) }
    }
    private var visibleBools: [TuningBoolParam] {
        TuningStore.boolParams.filter { matches($0.name, $0.key, $0.group) }
    }
    private var visibleChoices: [TuningChoiceParam] {
        TuningStore.choiceParams.filter { matches($0.name, $0.key, $0.group) }
    }

    private var groups: [String] {
        var seen: [String] = []
        for group in visibleNumeric.map(\.group) + visibleColors.map(\.group)
            + visibleBools.map(\.group) + visibleChoices.map(\.group)
        where !seen.contains(group) {
            seen.append(group)
        }
        return seen
    }

    private var nothingVisible: Bool {
        visibleNumeric.isEmpty && visibleColors.isEmpty
            && visibleBools.isEmpty && visibleChoices.isEmpty
    }

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    headerCard
                    presetCard
                    if query.isEmpty || "背景图片".contains(query)
                        || "background".localizedCaseInsensitiveContains(query) {
                        backgroundImageCard
                    }
                    ForEach(groups, id: \.self) { group in
                        groupCard(group)
                    }
                    if nothingVisible {
                        Text("没有匹配的参数")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    }
                }
                .padding(CGFloat(settings.pagePadding))
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("调参面板")
        .glassNavigationBar()
        .searchable(text: $searchText, prompt: "搜参数名，如：底栏、海报、颜色、字重")
        .alert("恢复全部默认？", isPresented: $confirmReset) {
            Button("恢复默认", role: .destructive) { tuning.resetAll() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("全部数值、颜色、开关与样式回到当前正式版的样子，背景图片也会被清除。")
        }
        .alert("恢复这一组默认？",
               isPresented: Binding(get: { resetGroupName != nil },
                                    set: { if !$0 { resetGroupName = nil } })) {
            Button("恢复本组", role: .destructive) {
                if let resetGroupName { tuning.resetGroup(resetGroupName) }
                resetGroupName = nil
            }
            Button("取消", role: .cancel) { resetGroupName = nil }
        } message: {
            Text("「\(resetGroupName ?? "")」一组回到默认值，其他组不动。")
        }
        .sheet(item: $shareFile) { file in
            TuningShareSheet(items: [file.url])
        }
        .sheet(isPresented: $showImport) { importSheet }
        .onChange(of: photoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                let data = try? await newItem.loadTransferable(type: Data.self)
                await MainActor.run {
                    if let data, tuning.setBackgroundImage(data: data) {
                        message = "背景图片已更换，全 App 页面实时生效"
                    } else {
                        message = "背景图片读取失败，换一张试试"
                    }
                    photoItem = nil
                }
            }
        }
    }

    /// 背景图片卡：选图/清除/只显示背景图；模糊、遮罩等参数在下方「背景图片」分组
    private var backgroundImageCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                SectionTitle(text: "背景图片")
                if tuning.hasBackgroundImage { changedBadge() }
                Spacer()
                Text(tuning.hasBackgroundImage ? "已设置" : "未设置（原渐变背景）")
                    .font(.system(size: 12 * settings.fontScale))
                    .foregroundStyle(.secondary)
            }
            if let image = tuning.backgroundImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 120)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            Text("从相册选一张图做全 App 背景，重启保留。模糊、压暗/提亮、饱和度、缩放、偏移与原渐变叠加在下方「背景图片」分组里调；导出数据不含图片本身，需单独提供原图。")
                .font(.system(size: 12.5 * settings.fontScale))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Text(tuning.hasBackgroundImage ? "更换背景图片" : "选择背景图片")
                        .font(.system(size: tuning.v("buttonFontSize") * settings.fontScale,
                                      weight: tuning.weight("buttonWeight")))
                        .foregroundStyle(.white)
                        .padding(.horizontal, tuning.v("buttonPadH"))
                        .padding(.vertical, tuning.v("buttonPadV"))
                        .background(Capsule().fill(settings.accent))
                }
                if tuning.hasBackgroundImage {
                    Button("清除背景图") {
                        tuning.clearBackgroundImage()
                        message = "已清除背景图片，恢复原渐变背景"
                    }
                    .buttonStyle(GlassButtonStyle())
                }
            }
            if tuning.hasBackgroundImage {
                Button("只显示背景图（关光斑和远山）") {
                    tuning.showOnlyBackgroundImage()
                    message = "已关掉光斑与远山，只显示背景图"
                }
                .buttonStyle(GlassButtonStyle())
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var presetCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(text: "高品质预设（一键套用）")
            ForEach(TuningStore.presets, id: \.name) { preset in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(preset.name).font(.system(size: 14.5 * settings.fontScale, weight: .semibold))
                        Text(preset.desc).font(.system(size: 12 * settings.fontScale))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("套用") {
                        tuning.applyPreset(preset.values)
                        message = "已套用预设「\(preset.name)」"
                    }
                    .buttonStyle(GlassButtonStyle())
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("数值、颜色、位置、形状、字体、显隐与样式全部可调，拖动/选色实时生效。调好后导出数据发回，即可按你的样子定正式版。已改动 \(tuning.totalChangedCount) / \(tuning.totalCount) 项。")
                .font(.system(size: 13 * settings.fontScale))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button("导出调参数据") { exportFile() }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                Button("导入调参数据") {
                    importText = ""
                    showImport = true
                }
                .buttonStyle(GlassButtonStyle())
            }
            HStack(spacing: 10) {
                Button("复制全部参数") { copy(onlyChanged: false) }
                    .buttonStyle(GlassButtonStyle())
                Button("只复制改动的") { copy(onlyChanged: true) }
                    .buttonStyle(GlassButtonStyle())
            }
            HStack(spacing: 10) {
                Button("复制 JSON 数据") {
                    SecureClipboard.copy(tuning.exportJSON())
                    message = "已复制 JSON 调参数据（剪贴板 60 秒内有效）"
                }
                .buttonStyle(GlassButtonStyle())
                Button("恢复默认") { confirmReset = true }
                    .buttonStyle(GlassButtonStyle())
            }
            if let message {
                Text(message)
                    .font(.system(size: 12.5 * settings.fontScale))
                    .foregroundStyle(settings.accent)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func copy(onlyChanged: Bool) {
        SecureClipboard.copy(tuning.exportText(onlyChanged: onlyChanged))
        message = onlyChanged ? "已复制改动过的参数（剪贴板 60 秒内有效）"
                              : "已复制全部参数（剪贴板 60 秒内有效）"
    }

    /// 生成 JSON 文件并调系统分享面板导出（文件/微信/AirDrop 均可）
    private func exportFile() {
        let name = "LibreTVGlass-调参数据.json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try tuning.exportJSON().write(to: url, atomically: true, encoding: .utf8)
            shareFile = ExportFile(url: url)
        } catch {
            message = "导出失败：\(error.localizedDescription)"
        }
    }

    private var importSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("把之前导出的 JSON 调参数据粘贴到下面，点导入即可恢复那套样子（备份/回滚用）。")
                    .font(.system(size: 13 * settings.fontScale))
                    .foregroundStyle(.secondary)
                TextEditor(text: $importText)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(minHeight: 260)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.primary.opacity(0.06)))
                Button("导入并应用") {
                    if let count = tuning.importJSON(importText) {
                        message = "已导入并应用 \(count) 项调参数据"
                        showImport = false
                    } else {
                        message = "导入失败：不是本面板导出的 JSON 数据"
                        showImport = false
                    }
                }
                .buttonStyle(GlassButtonStyle(prominent: true))
                .disabled(importText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Spacer()
            }
            .padding(16)
            .navigationTitle("导入调参数据")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showImport = false }
                }
            }
        }
    }

    private func groupCard(_ group: String) -> some View {
        let numeric = visibleNumeric.filter { $0.group == group }
        let colors = visibleColors.filter { $0.group == group }
        let bools = visibleBools.filter { $0.group == group }
        let choices = visibleChoices.filter { $0.group == group }
        let changed = numeric.filter { tuning.isChanged($0) }.count
            + colors.filter { tuning.isColorChanged($0) }.count
            + bools.filter { tuning.isBoolChanged($0) }.count
            + choices.filter { tuning.isChoiceChanged($0) }.count
        let total = numeric.count + colors.count + bools.count + choices.count
        return DisclosureGroup(
            isExpanded: Binding(
                get: { !query.isEmpty || expandedGroups.contains(group) },
                set: { open in
                    if open { expandedGroups.insert(group) }
                    else { expandedGroups.remove(group) }
                })
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Button("恢复本组默认") { resetGroupName = group }
                    .font(.system(size: 12.5 * settings.fontScale))
                    .foregroundStyle(settings.accent)
                    .buttonStyle(.plain)
                ForEach(numeric) { param in numericRow(param) }
                ForEach(colors) { param in colorRow(param) }
                ForEach(bools) { param in boolRow(param) }
                ForEach(choices) { param in choiceRow(param) }
            }
            .padding(.top, 10)
        } label: {
            HStack(spacing: 8) {
                SectionTitle(text: group)
                Text("\(total) 项")
                    .font(.system(size: 12 * settings.fontScale))
                    .foregroundStyle(.secondary)
                if changed > 0 {
                    Text("已改 \(changed)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(settings.accent))
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func changedBadge() -> some View {
        Text("已改")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(settings.accent))
    }

    private func numericRow(_ param: TuningParam) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(param.name)
                    .font(.system(size: 14 * settings.fontScale,
                                  weight: tuning.isChanged(param) ? .semibold : .regular))
                if tuning.isChanged(param) { changedBadge() }
                Spacer()
                Text(valueText(param))
                    .font(.system(size: 13 * settings.fontScale).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Text(param.detail)
                .font(.system(size: 11.5 * settings.fontScale))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button { tuning.set(param.key, max(param.range.lowerBound, tuning.d(param.key) - param.step)) } label: {
                    Image(systemName: "minus.circle").font(.system(size: 20))
                }.buttonStyle(.plain)
                Slider(value: Binding(get: { tuning.d(param.key) },
                                      set: { tuning.set(param.key, $0) }),
                       in: param.range, step: param.step)
                    .tint(settings.accent)
                    .frame(maxWidth: 190)
                Button { tuning.set(param.key, min(param.range.upperBound, tuning.d(param.key) + param.step)) } label: {
                    Image(systemName: "plus.circle").font(.system(size: 20))
                }.buttonStyle(.plain)
                Spacer()
            }
        }
    }

    private func colorRow(_ param: TuningColorParam) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(param.name)
                        .font(.system(size: 14 * settings.fontScale,
                                      weight: tuning.isColorChanged(param) ? .semibold : .regular))
                    if tuning.isColorChanged(param) { changedBadge() }
                }
                Text(tuning.isColorChanged(param)
                     ? tuning.hex(tuning.colorValues[param.key] ?? param.defaultRGBA)
                     : (param.defaultDescription.isEmpty
                        ? tuning.hex(param.defaultRGBA) : param.defaultDescription))
                    .font(.system(size: 11.5 * settings.fontScale).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if tuning.isColorChanged(param) {
                Button("恢复默认") { tuning.clearColor(param.key) }
                    .font(.system(size: 12 * settings.fontScale))
                    .foregroundStyle(settings.accent)
                    .buttonStyle(.plain)
            }
            ColorPicker("", selection: Binding(
                get: { tuning.colorForPicker(param) },
                set: { tuning.setColor(param.key, $0) }),
                        supportsOpacity: true)
                .labelsHidden()
        }
    }

    private func boolRow(_ param: TuningBoolParam) -> some View {
        HStack(spacing: 10) {
            Text(param.name)
                .font(.system(size: 14 * settings.fontScale,
                              weight: tuning.isBoolChanged(param) ? .semibold : .regular))
            if tuning.isBoolChanged(param) { changedBadge() }
            Spacer()
            Toggle("", isOn: Binding(get: { tuning.b(param.key) },
                                      set: { tuning.setBool(param.key, $0) }))
                .labelsHidden()
                .tint(settings.accent)
        }
    }

    private func choiceRow(_ param: TuningChoiceParam) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(param.name)
                    .font(.system(size: 14 * settings.fontScale,
                                  weight: tuning.isChoiceChanged(param) ? .semibold : .regular))
                if tuning.isChoiceChanged(param) { changedBadge() }
                Spacer()
                Text(param.options.indices.contains(tuning.choice(param.key))
                     ? param.options[tuning.choice(param.key)] : "")
                    .font(.system(size: 12.5 * settings.fontScale))
                    .foregroundStyle(.secondary)
            }
            choicePicker(param)
        }
    }

    @ViewBuilder
    private func choicePicker(_ param: TuningChoiceParam) -> some View {
        let picker = Picker(param.name, selection: Binding(
            get: { tuning.choice(param.key) },
            set: { tuning.setChoice(param.key, $0) })) {
            ForEach(Array(param.options.enumerated()), id: \.offset) { index, option in
                Text(option).tag(index)
            }
        }
        if param.options.count <= 4 {
            picker.pickerStyle(.segmented).labelsHidden()
        } else {
            picker.pickerStyle(.menu).labelsHidden()
        }
    }

    private func valueText(_ param: TuningParam) -> String {
        let value = tuning.d(param.key)
        return value == value.rounded() ? String(Int(value))
            : String(format: "%.2f", value)
    }
}

private struct ExportFile: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

/// 系统分享面板（导出 JSON 文件）
struct TuningShareSheet: UIViewControllerRepresentable {
    var items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
