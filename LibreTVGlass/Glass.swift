import SwiftUI
import UIKit

// MARK: - 自然气息背景

struct NatureBackground: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            baseGradient
            // 用户背景图片（调参面板选图）：以图片为底，原渐变按混合透明度叠加；
            // 无图或开关关时不渲染，界面与原来完全一致。图片已降采样并缓存，
            // 所有页面共用同一张，不反复解码。
            if tuning.b("bgImageEnabled"), let bgImage = tuning.backgroundImage {
                GeometryReader { geo in
                    Image(uiImage: bgImage)
                        .resizable()
                        .aspectRatio(contentMode: tuning.choice("bgImageContentMode") == 1
                                     ? .fit : .fill)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                        .scaleEffect(tuning.v("bgImageScale"))
                        .offset(x: tuning.v("bgImageOffsetX"),
                                y: tuning.v("bgImageOffsetY"))
                        .blur(radius: tuning.v("bgImageBlur"))
                        .saturation(tuning.d("bgImageSaturation"))
                }
                baseGradient.opacity(tuning.d("bgGradientOverlayOpacity"))
                Color.black.opacity(tuning.d("bgImageDimOpacity"))
                Color.white.opacity(tuning.d("bgImageLightenOpacity"))
            }
            // 柔光色斑，模拟水彩晕染；模糊强度由设置控制
            if tuning.b("showBlob1") {
                Circle()
                    .fill(tuning.c("blob1Color", fallback: tuning.c("accentColor", fallback: settings.accent)).opacity(colorScheme == .dark ? tuning.d("blob1DarkOpacity") : tuning.d("blob1Opacity")))
                    .frame(width: tuning.v("blob1Size"), height: tuning.v("blob1Size"))
                    .offset(x: tuning.v("blob1OffsetX"), y: tuning.v("blob1OffsetY"))
                    .blur(radius: CGFloat(settings.blurRadius) + tuning.v("blobBlurExtra1"))
            }
            if tuning.b("showBlob2") {
                Circle()
                    .fill(tuning.c("blob2Color", fallback: Color(red: 0.98, green: 0.85, blue: 0.55)).opacity(colorScheme == .dark ? tuning.d("blob2DarkOpacity") : tuning.d("blob2Opacity")))
                    .frame(width: tuning.v("blob2Size"), height: tuning.v("blob2Size"))
                    .offset(x: tuning.v("blob2OffsetX"), y: tuning.v("blob2OffsetY"))
                    .blur(radius: CGFloat(settings.blurRadius) + tuning.v("blobBlurExtra2"))
            }
            if tuning.b("showBlob3") {
                Circle()
                    .fill(tuning.c("blob3Color", fallback: Color(red: 0.55, green: 0.80, blue: 0.72)).opacity(colorScheme == .dark ? tuning.d("blob3DarkOpacity") : tuning.d("blob3Opacity")))
                    .frame(width: tuning.v("blob3Size"), height: tuning.v("blob3Size"))
                    .offset(x: tuning.v("blob3OffsetX"), y: tuning.v("blob3OffsetY"))
                    .blur(radius: CGFloat(settings.blurRadius) + tuning.v("blobBlurExtra3"))
            }
            if settings.showMountains && tuning.b("showMountainsTuning") {
                // 森绿远山剪影（两层，近深远浅）
                VStack {
                    Spacer()
                    ZStack(alignment: .bottom) {
                        if tuning.b("showMountainFar") {
                            MountainShape(seed: tuning.v("mountainFarSeed"),
                                          amplitude: tuning.v("mountainFarAmplitude"),
                                          baselineY: tuning.v("mountainFarBaselineY"))
                                .fill(tuning.c("mountainFarColor", fallback: tuning.c("accentColor", fallback: settings.accent)).opacity((colorScheme == .dark ? tuning.d("mountainFarDarkOpacity") : tuning.d("mountainFarLightOpacity")) * settings.mountainOpacity * 2))
                                .frame(height: tuning.v("mountainFarHeight"))
                        }
                        if tuning.b("showMountainNear") {
                            MountainShape(seed: tuning.v("mountainNearSeed"),
                                          amplitude: tuning.v("mountainNearAmplitude"),
                                          baselineY: tuning.v("mountainNearBaselineY"))
                                .fill(tuning.c("mountainNearColor", fallback: tuning.c("accentColor", fallback: settings.accent)).opacity((colorScheme == .dark ? tuning.d("mountainNearDarkOpacity") : tuning.d("mountainNearLightOpacity")) * settings.mountainOpacity * 2))
                                .frame(height: tuning.v("mountainNearHeight"))
                        }
                    }
                }
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .ignoresSafeArea()
    }

    private var baseGradient: LinearGradient {
        let dark = colorScheme == .dark
        let colors: [Color]
        let defaultStart: UnitPoint
        let defaultEnd: UnitPoint
        switch settings.backgroundStyle {
        case .watercolor:
            colors = dark
                ? [tuning.c("bgWatercolorDarkStart", fallback: Color(red: 0.05, green: 0.10, blue: 0.09)),
                   tuning.c("bgWatercolorDarkEnd", fallback: Color(red: 0.08, green: 0.14, blue: 0.16))]
                : [tuning.c("bgWatercolorLightStart", fallback: Color(red: 0.96, green: 0.97, blue: 0.92)),
                   tuning.c("bgWatercolorLightEnd", fallback: Color(red: 0.88, green: 0.94, blue: 0.89))]
            defaultStart = .topLeading; defaultEnd = .bottomTrailing
        case .meadow:
            colors = dark
                ? [tuning.c("bgMeadowDarkStart", fallback: Color(red: 0.04, green: 0.12, blue: 0.06)),
                   tuning.c("bgMeadowDarkEnd", fallback: Color(red: 0.10, green: 0.18, blue: 0.10))]
                : [tuning.c("bgMeadowLightStart", fallback: Color(red: 0.90, green: 0.96, blue: 0.85)),
                   tuning.c("bgMeadowLightEnd", fallback: Color(red: 0.78, green: 0.90, blue: 0.74))]
            defaultStart = .top; defaultEnd = .bottom
        case .mist:
            colors = dark
                ? [tuning.c("bgMistDarkStart", fallback: Color(red: 0.08, green: 0.10, blue: 0.13)),
                   tuning.c("bgMistDarkEnd", fallback: Color(red: 0.12, green: 0.15, blue: 0.18))]
                : [tuning.c("bgMistLightStart", fallback: Color(red: 0.94, green: 0.96, blue: 0.97)),
                   tuning.c("bgMistLightEnd", fallback: Color(red: 0.86, green: 0.91, blue: 0.93))]
            defaultStart = .top; defaultEnd = .bottom
        case .night:
            colors = [tuning.c("bgNightStart", fallback: Color(red: 0.03, green: 0.07, blue: 0.08)),
                      tuning.c("bgNightEnd", fallback: Color(red: 0.06, green: 0.12, blue: 0.11))]
            defaultStart = .topLeading; defaultEnd = .bottomTrailing
        case .plain:
            let plain = dark
                ? tuning.c("bgPlainDark", fallback: Color.black)
                : tuning.c("bgPlainLight", fallback: Color(red: 0.98, green: 0.98, blue: 0.96))
            colors = [plain, plain]
            defaultStart = .top; defaultEnd = .bottom
        }
        let points: (UnitPoint, UnitPoint)
        switch tuning.choice("gradientDirection") {
        case 1: points = (.top, .bottom)
        case 2: points = (.topLeading, .bottomTrailing)
        case 3: points = (.leading, .trailing)
        case 4: points = (.bottom, .top)
        case 5: points = (.topTrailing, .bottomLeading)
        case 6: points = (UnitPoint(x: tuning.v("gradientStartX"), y: tuning.v("gradientStartY")),
                          UnitPoint(x: tuning.v("gradientEndX"), y: tuning.v("gradientEndY")))
        default: points = (defaultStart, defaultEnd)
        }
        return LinearGradient(colors: colors, startPoint: points.0, endPoint: points.1)
    }
}

// MARK: - 液态玻璃卡片
// iOS 26+ 使用原生 glassEffect（Liquid Glass）；低版本用 material + 高光描边兜底。

struct GlassCardModifier: ViewModifier {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    @Environment(\.colorScheme) private var colorScheme
    var interactive: Bool = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: settings.radius, style: .continuous)
        let baseColor = colorScheme == .dark
            ? tuning.c("glassBaseDarkColor", fallback: Color.black)
            : tuning.c("glassBaseLightColor", fallback: Color.white)
        if tuning.choice("glassStyle") == 3 {
            return AnyView(
                content
                    .background(baseColor.opacity(max(settings.glassOpacity, 0.55)), in: shape)
                    .overlay(shape.stroke(tuning.c("glassStrokeStartColor", fallback: Color.white)
                        .opacity(tuning.b("showGlassStroke") ? tuning.d("glassStrokeOpacity") : 0),
                        lineWidth: tuning.v("glassStrokeWidth")))
                    .shadow(color: tuning.c("glassShadowColor", fallback: Color.black)
                        .opacity(tuning.b("showGlassShadow")
                                 ? (colorScheme == .dark ? tuning.d("glassShadowDarkOpacity") : tuning.d("glassShadowOpacity")) : 0),
                        radius: tuning.v("glassShadowRadius"),
                        x: tuning.v("glassShadowOffsetX"), y: tuning.v("glassShadowOffsetY"))
            )
        }
        #if compiler(>=6.2)
        if #available(iOS 26.0, *), tuning.choice("glassStyle") != 2 {
            return AnyView(
                content
                    .background(
                        baseColor
                            .opacity(max(0, settings.glassOpacity - 0.45)),
                        in: shape
                    )
                    .glassEffect(
                        (interactive && settings.glassInteractive && tuning.b("glassInteractiveTuning"))
                            ? Glass.regular.interactive()
                            : Glass.regular,
                        in: shape
                    )
            )
        }
        #endif
        return AnyView(
            content
                .background(.ultraThinMaterial, in: shape)
                .background(
                    baseColor
                        .opacity(settings.glassOpacity * 0.35),
                    in: shape
                )
                .overlay(
                    shape.stroke(
                        LinearGradient(
                            colors: [tuning.c("glassStrokeStartColor", fallback: Color.white).opacity(tuning.b("showGlassStroke") ? tuning.d("glassStrokeOpacity") : 0),
                                     tuning.c("glassStrokeMidColor", fallback: Color.white.opacity(0.12))
                                         .opacity(tuning.b("showGlassStroke") ? 1 : 0),
                                     tuning.c("glassStrokeAccentColor", fallback: tuning.c("accentColor", fallback: settings.accent).opacity(0.25))
                                         .opacity(tuning.b("showGlassStroke") ? 1 : 0)],
                            startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: tuning.v("glassStrokeWidth")
                    )
                )
                .shadow(color: tuning.c("glassShadowColor", fallback: Color.black).opacity(tuning.b("showGlassShadow") ? (colorScheme == .dark ? tuning.d("glassShadowDarkOpacity") : tuning.d("glassShadowOpacity")) : 0),
                        radius: tuning.v("glassShadowRadius"),
                        x: tuning.v("glassShadowOffsetX"), y: tuning.v("glassShadowOffsetY"))
        )
    }
}

extension View {
    func glassCard(interactive: Bool = false) -> some View {
        modifier(GlassCardModifier(interactive: interactive))
    }

    /// 全 App 统一导航栏（小标题）：背景透明，顶部区域直接透出
    /// NatureBackground 自然渐变，与页面背景融合，不再有一块
    /// 突兀的白色/毛玻璃空白带
    func glassNavigationBar() -> some View {
        toolbarBackground(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
    }

    /// iOS 26 原生液态玻璃圆形按钮（interactive 按压形变），低版本 material 兜底
    func liquidGlassCircle() -> some View {
        modifier(LiquidGlassCircleModifier())
    }
}

struct LiquidGlassCircleModifier: ViewModifier {
    @EnvironmentObject private var tuning: TuningStore

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            return AnyView(content.glassEffect(Glass.regular.interactive(), in: Circle()))
        }
        #endif
        return AnyView(
            content.background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(
                    tuning.c("liquidCircleStrokeColor", fallback: Color.white.opacity(0.5)),
                    lineWidth: tuning.v("liquidCircleStrokeWidth")))
        )
    }
}

// MARK: - 液态玻璃滑块

struct GlassSlider: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    @Binding var value: Double
    var range: ClosedRange<Double>
    var step: Double? = nil

    @State private var dragging = false

    private var fraction: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(max((value - range.lowerBound) / span, 0), 1)
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            // 扁平椭圆形滑块头（宽 > 高），拖动时略放大
            let thumbWidth: CGFloat = dragging ? tuning.v("glassSliderDragW") : tuning.v("glassSliderThumbW")
            let thumbHeight: CGFloat = dragging ? tuning.v("glassSliderDragH") : tuning.v("glassSliderThumbH")
            let travel = max(width - thumbWidth, 1)
            ZStack(alignment: .leading) {
                // 轨道
                Capsule()
                    .fill(tuning.c("sliderTrackColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.10)))
                    .frame(height: tuning.v("glassSliderTrack"))
                    .overlay(Capsule().stroke(tuning.b("showSliderStroke") ? tuning.c("sliderTrackStrokeColor", fallback: Color.white.opacity(0.35)) : Color.clear, lineWidth: tuning.v("sliderTrackStrokeWidth")))
                // 已填充部分
                Capsule()
                    .fill(LinearGradient(colors: [tuning.c("sliderFillStartColor", fallback: tuning.c("accentColor", fallback: settings.accent).opacity(0.75)), tuning.c("sliderFillEndColor", fallback: tuning.c("accentColor", fallback: settings.accent))],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: thumbWidth / 2 + travel * fraction, height: tuning.v("glassSliderTrack"))
                // 玻璃滑块头：折射高光 + 边缘光
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Capsule().fill(
                            RadialGradient(
                                colors: [tuning.c("sliderThumbHighlightColor", fallback: Color.white.opacity(0.95)),
                                         tuning.c("sliderThumbMidColor", fallback: Color.white.opacity(0.15)),
                                         tuning.c("sliderThumbAccentColor", fallback: tuning.c("accentColor", fallback: settings.accent).opacity(0.20))],
                                center: UnitPoint(x: 0.32, y: 0.28),
                                startRadius: 1, endRadius: thumbWidth * 0.75)
                        )
                    )
                    .overlay(Capsule().stroke(tuning.b("showSliderStroke") ? tuning.c("sliderThumbStrokeColor", fallback: Color.white.opacity(0.85)) : Color.clear, lineWidth: tuning.v("sliderThumbStrokeWidth")))
                    .shadow(color: tuning.b("showSliderShadow") ? tuning.c("sliderShadowColor", fallback: Color.black.opacity(0.22)) : Color.clear, radius: dragging ? tuning.v("sliderShadowDragRadius") : tuning.v("sliderShadowRadius"), x: 0, y: tuning.v("sliderShadowOffsetY"))
                    .frame(width: thumbWidth, height: thumbHeight)
                    .offset(x: travel * fraction)
                    .animation(.spring(response: 0.32, dampingFraction: 0.72), value: dragging)
            }
            .frame(height: tuning.v("glassSliderHeight"))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        dragging = true
                        let ratio = min(max((gesture.location.x - thumbWidth / 2) / travel, 0), 1)
                        var newValue = range.lowerBound + ratio * (range.upperBound - range.lowerBound)
                        if let step, step > 0 {
                            newValue = (newValue / step).rounded() * step
                        }
                        value = min(max(newValue, range.lowerBound), range.upperBound)
                    }
                    .onEnded { _ in dragging = false }
            )
        }
        .frame(height: tuning.v("glassSliderHeight"))
    }
}

// MARK: - 液态玻璃开关

struct GlassToggle: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    @Binding var isOn: Bool

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.70)) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn
                          ? LinearGradient(colors: [tuning.c("toggleOnStartColor", fallback: tuning.c("accentColor", fallback: settings.accent).opacity(0.80)), tuning.c("toggleOnEndColor", fallback: tuning.c("accentColor", fallback: settings.accent))],
                                           startPoint: .leading, endPoint: .trailing)
                          : LinearGradient(colors: [tuning.c("toggleOffStartColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.14)), tuning.c("toggleOffEndColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.10))],
                                           startPoint: .leading, endPoint: .trailing))
                    .overlay(Capsule().stroke(tuning.b("showToggleStroke") ? tuning.c("toggleStrokeColor", fallback: Color.white.opacity(0.40)) : Color.clear, lineWidth: tuning.v("toggleStrokeWidth")))
                    .frame(width: tuning.v("toggleWidth"), height: tuning.v("toggleHeight"))
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Circle().fill(
                            RadialGradient(colors: [tuning.c("toggleKnobHighlightColor", fallback: Color.white.opacity(0.95)), tuning.c("toggleKnobMidColor", fallback: Color.white.opacity(0.20))],
                                           center: UnitPoint(x: 0.32, y: 0.28),
                                           startRadius: 1, endRadius: 20)
                        )
                    )
                    .overlay(Circle().stroke(tuning.b("showToggleStroke") ? tuning.c("toggleKnobStrokeColor", fallback: Color.white.opacity(0.85)) : Color.clear, lineWidth: tuning.v("toggleKnobStrokeWidth")))
                    .shadow(color: tuning.b("showToggleShadow") ? tuning.c("toggleShadowColor", fallback: Color.black.opacity(0.20)) : Color.clear, radius: tuning.v("toggleShadowRadius"), x: 0, y: 2)
                    .frame(width: tuning.v("toggleKnob"), height: tuning.v("toggleKnob"))
                    .padding(.horizontal, tuning.v("toggleKnobPadding"))
            }
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOn ? "开" : "关")
    }
}

// MARK: - 玻璃分段控件

struct GlassSegmented<T: Hashable>: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var options: [(value: T, label: String)]
    @Binding var selection: T

    var body: some View {
        HStack(spacing: tuning.v("segmentedSpacing")) {
            ForEach(options, id: \.value) { option in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                        selection = option.value
                    }
                } label: {
                    Text(option.label)
                        .font(.system(size: tuning.v("segmentedFontSize") * settings.fontScale, weight: selection == option.value ? tuning.weight("segmentedSelectedWeight") : tuning.weight("segmentedWeight")))
                        .foregroundStyle(selection == option.value ? tuning.c("segmentedSelectedTextColor", fallback: Color.white) : tuning.c("segmentedTextColor", fallback: tuning.c("primaryTextColor", fallback: .primary).opacity(0.75)))
                        .padding(.horizontal, tuning.v("segmentedPadH"))
                        .padding(.vertical, tuning.v("segmentedPadV"))
                        .background(
                            Capsule().fill(selection == option.value
                                           ? tuning.c("segmentedSelectedBgColor", fallback: tuning.c("accentColor", fallback: settings.accent))
                                           : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(tuning.v("segmentedContainerPadding"))
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(tuning.b("showSegmentedStroke") ? tuning.c("segmentedStrokeColor", fallback: Color.white.opacity(0.40)) : Color.clear, lineWidth: tuning.v("segmentedStrokeWidth")))
    }
}

// MARK: - 通用小组件

struct GlassButtonStyle: ButtonStyle {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var prominent: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: tuning.v("buttonFontSize") * settings.fontScale, weight: tuning.weight("buttonWeight")))
            .foregroundStyle(prominent ? tuning.c("buttonProminentTextColor", fallback: Color.white) : tuning.c("buttonTextColor", fallback: tuning.c("accentColor", fallback: settings.accent)))
            .padding(.horizontal, tuning.v("buttonPadH"))
            .padding(.vertical, tuning.v("buttonPadV"))
            .background(
                Capsule().fill(prominent
                               ? AnyShapeStyle(LinearGradient(
                                    colors: [tuning.c("buttonGradientStartColor", fallback: tuning.c("accentColor", fallback: settings.accent).opacity(0.85)), tuning.c("buttonGradientEndColor", fallback: tuning.c("accentColor", fallback: settings.accent))],
                                    startPoint: .leading, endPoint: .trailing))
                               : AnyShapeStyle(.ultraThinMaterial))
            )
            .overlay(Capsule().stroke(tuning.b("showButtonStroke") ? tuning.c("buttonStrokeColor", fallback: Color.white.opacity(0.45)) : Color.clear, lineWidth: tuning.v("buttonStrokeWidth")))
            .shadow(color: tuning.b("showButtonShadow") ? tuning.c("buttonShadowColor", fallback: Color.black.opacity(0.14)) : Color.clear, radius: tuning.v("buttonShadowRadius"), x: 0, y: tuning.v("buttonShadowOffsetY"))
            .scaleEffect(configuration.isPressed ? tuning.v("buttonPressedScale") : 1)
            .animation(.spring(response: 0.30, dampingFraction: 0.70), value: configuration.isPressed)
    }
}

struct SectionTitle: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var text: String
    var body: some View {
        Text(text)
            .font(.system(size: tuning.v("sectionTitleSize") * settings.fontScale,
                          weight: tuning.weight("sectionTitleWeight"),
                          design: tuning.fontDesign("sectionTitleDesign")))
            .tracking(tuning.v("sectionTitleTracking"))
            .multilineTextAlignment(tuning.textAlignment("sectionTitleAlignment"))
            .foregroundStyle(tuning.c("sectionTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
    }
}

struct EmptyStateView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var icon: String
    var title: String
    var message: String

    var body: some View {
        VStack(alignment: tuning.horizontalAlignment("emptyAlignment"),
               spacing: tuning.v("emptySpacing")) {
            if tuning.b("showEmptyIcon") {
                Image(systemName: icon)
                    .font(.system(size: tuning.v("emptyIconSize")))
                    .foregroundStyle(tuning.c("emptyIconColor", fallback: tuning.c("accentColor", fallback: settings.accent).opacity(0.75)))
            }
            Text(title)
                .font(.system(size: tuning.v("emptyTitleSize") * settings.fontScale,
                              weight: tuning.weight("emptyTitleWeight")))
                .foregroundStyle(tuning.c("emptyTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                .multilineTextAlignment(tuning.textAlignment("emptyAlignment"))
            Text(message)
                .font(.system(size: tuning.v("emptyMessageSize") * settings.fontScale))
                .foregroundStyle(tuning.c("emptyMessageColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                .lineSpacing(tuning.v("emptyMessageLineSpacing"))
                .multilineTextAlignment(tuning.textAlignment("emptyAlignment"))
        }
        .padding(tuning.v("emptyPadding"))
        .frame(maxWidth: .infinity)
        .glassCard()
    }
}


/// 远山剪影形状：平滑的山脊曲线
struct MountainShape: Shape {
    var seed: CGFloat = 0.5
    var amplitude: CGFloat = 1
    var baselineY: CGFloat = 0
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        // 起伏幅度以底部为锚缩放，基线整体上下平移；默认 1/0 与原形状一致
        func point(_ x: CGFloat, _ yFraction: CGFloat) -> CGPoint {
            CGPoint(x: w * x, y: h - (h - h * yFraction) * amplitude + baselineY)
        }
        path.move(to: CGPoint(x: 0, y: h))
        path.addLine(to: point(0, 0.55 + seed * 0.1))
        path.addCurve(to: point(0.28, 0.22 + seed * 0.12),
                      control1: point(0.10, 0.45),
                      control2: point(0.18, 0.30))
        path.addCurve(to: point(0.55, 0.48 - seed * 0.08),
                      control1: point(0.38, 0.18),
                      control2: point(0.45, 0.42))
        path.addCurve(to: point(0.82, 0.18 + seed * 0.10),
                      control1: point(0.65, 0.52),
                      control2: point(0.72, 0.26))
        path.addCurve(to: point(1, 0.50),
                      control1: point(0.90, 0.22),
                      control2: point(0.95, 0.40))
        path.addLine(to: CGPoint(x: w, y: h))
        path.closeSubpath()
        return path
    }
}


// MARK: - 键盘收起

extension View {
    /// 点键盘外区域收起键盘（iOS 原生逻辑）：同时手势，不挡按钮点击
    func dismissKeyboardOnTap() -> some View {
        simultaneousGesture(TapGesture().onEnded { dismissKeyboard() })
    }
}

func dismissKeyboard() {
    UIApplication.shared.sendAction(
        #selector(UIResponder.resignFirstResponder),
        to: nil, from: nil, for: nil)
}
