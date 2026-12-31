import SwiftUI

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
}

final class TuningStore: ObservableObject {
    static let params: [TuningParam] = [
        TuningParam(key: "tabIconSize", group: "底栏与顶部", name: "底栏图标大小", defaultValue: 25, range: 8...50, step: 1),
        TuningParam(key: "launchIconSize", group: "底栏与顶部", name: "启动页图标大小", defaultValue: 44, range: 13...88, step: 1),
        TuningParam(key: "launchTitleSize", group: "底栏与顶部", name: "启动页标题字号", defaultValue: 20, range: 6.0...40.0, step: 0.5),
        TuningParam(key: "launchSpacing", group: "底栏与顶部", name: "启动页元素间距", defaultValue: 14, range: 4.2...28.0, step: 0.5),
        TuningParam(key: "navHideThreshold", group: "底栏与顶部", name: "顶部隐藏触发距离", defaultValue: 110, range: 33...220, step: 1),
        TuningParam(key: "navShowThreshold", group: "底栏与顶部", name: "顶部显示触发距离", defaultValue: 10, range: 0...80, step: 1),
        TuningParam(key: "navAnimDuration", group: "底栏与顶部", name: "顶部显隐动画时长(秒)", defaultValue: 0.4, range: 0.05...1.2, step: 0.05),
        TuningParam(key: "navCooldown", group: "底栏与顶部", name: "顶部显隐冷却(秒)", defaultValue: 0.55, range: 0...2, step: 0.05),
        TuningParam(key: "homeSpacing", group: "首页与分类", name: "首页区块间距", defaultValue: 16, range: 4.8...32.0, step: 0.5),
        TuningParam(key: "homeBottomPadding", group: "首页与分类", name: "首页底部留白", defaultValue: 24, range: 7...48, step: 1),
        TuningParam(key: "homeLoadingPadding", group: "首页与分类", name: "首页加载指示上下边距", defaultValue: 10, range: 3.0...20.0, step: 0.5),
        TuningParam(key: "categorySpacing", group: "首页与分类", name: "分类胶囊间距", defaultValue: 8, range: 2.4...16.0, step: 0.5),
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
        TuningParam(key: "searchSpringResponse", group: "搜索", name: "搜索按钮出现弹簧响应", defaultValue: 0.35, range: 0...1, step: 0.01),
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
        TuningParam(key: "buttonPressedScale", group: "玻璃与背景", name: "按钮按下缩放", defaultValue: 0.96, range: 0.8...1, step: 0.01),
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

    @Published private(set) var values: [String: Double] = [:]
    private let defaultsKey = "tuningValuesV1"

    init() {
        if let saved = UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: Double] {
            values = saved
        }
    }

    /// CGFloat 读取（尺寸/间距/字号）
    func v(_ key: String) -> CGFloat { CGFloat(d(key)) }
    /// Double 读取（不透明度/时长/倍数）
    func d(_ key: String) -> Double {
        if let value = values[key] { return value }
        return Self.params.first { $0.key == key }?.defaultValue ?? 0
    }

    func set(_ key: String, _ value: Double) {
        values[key] = value
        UserDefaults.standard.set(values, forKey: defaultsKey)
    }

    func isChanged(_ param: TuningParam) -> Bool {
        abs(d(param.key) - param.defaultValue) > 0.0001
    }

    var changedParams: [TuningParam] { Self.params.filter { isChanged($0) } }

    func resetAll() {
        values = [:]
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }

    private func format(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value))
            : String(format: "%.3f", value).replacingOccurrences(of: "0+$", with: "", options: .regularExpression)
    }

    /// 全部参数文本（分组），供复制发回定版
    func exportText(onlyChanged: Bool) -> String {
        var out = ["LibreTV Glass 调参参数\(onlyChanged ? "（仅改动）" : "")"]
        var lastGroup = ""
        for param in Self.params where !onlyChanged || isChanged(param) {
            if param.group != lastGroup {
                out.append("\n【\(param.group)】")
                lastGroup = param.group
            }
            let mark = isChanged(param) ? "（原 \(format(param.defaultValue))）" : ""
            out.append("\(param.name) \(param.key) = \(format(d(param.key)))\(mark)")
        }
        if onlyChanged && changedParams.isEmpty { out.append("（没有改动过的参数）") }
        return out.joined(separator: "\n")
    }
}

// MARK: - 调参面板页

struct TuningPanelView: View {
    @EnvironmentObject private var tuning: TuningStore
    @EnvironmentObject private var settings: SettingsStore
    @State private var searchText = ""
    @State private var copiedMessage: String? = nil
    @State private var confirmReset = false

    private var visibleParams: [TuningParam] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        if query.isEmpty { return TuningStore.params }
        return TuningStore.params.filter {
            $0.name.contains(query) || $0.key.localizedCaseInsensitiveContains(query)
                || $0.group.contains(query)
        }
    }

    private var groups: [String] {
        var seen: [String] = []
        for param in visibleParams where !seen.contains(param.group) {
            seen.append(param.group)
        }
        return seen
    }

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    headerCard
                    ForEach(groups, id: \.self) { group in
                        groupCard(group)
                    }
                    if visibleParams.isEmpty {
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
        .searchable(text: $searchText, prompt: "搜参数名，如：底栏、海报、圆角")
        .alert("恢复全部默认？", isPresented: $confirmReset) {
            Button("恢复默认", role: .destructive) { tuning.resetAll() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("所有调参数值回到当前正式版的样子。")
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("拖动滑杆，界面实时变化。调好后复制参数发回，即可把数值定进正式版。已改动 \(tuning.changedParams.count) / \(TuningStore.params.count) 项。")
                .font(.system(size: 13 * settings.fontScale))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button("复制全部参数") { copy(onlyChanged: false) }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                Button("只复制改动的") { copy(onlyChanged: true) }
                    .buttonStyle(GlassButtonStyle())
            }
            Button("恢复默认") { confirmReset = true }
                .buttonStyle(GlassButtonStyle())
            if let copiedMessage {
                Text(copiedMessage)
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
        copiedMessage = onlyChanged ? "已复制改动过的参数（剪贴板 60 秒内有效）"
                                    : "已复制全部参数（剪贴板 60 秒内有效）"
    }

    private func groupCard(_ group: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(text: group)
            ForEach(visibleParams.filter { $0.group == group }) { param in
                paramRow(param)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func paramRow(_ param: TuningParam) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(param.name)
                    .font(.system(size: 14 * settings.fontScale,
                                  weight: tuning.isChanged(param) ? .semibold : .regular))
                if tuning.isChanged(param) {
                    Text("已改")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(settings.accent))
                }
                Spacer()
                Text(valueText(param))
                    .font(.system(size: 13 * settings.fontScale).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: Binding(get: { tuning.d(param.key) },
                                  set: { tuning.set(param.key, $0) }),
                   in: param.range, step: param.step)
                .tint(settings.accent)
        }
    }

    private func valueText(_ param: TuningParam) -> String {
        let value = tuning.d(param.key)
        return value == value.rounded() ? String(Int(value))
            : String(format: "%.2f", value)
    }
}
