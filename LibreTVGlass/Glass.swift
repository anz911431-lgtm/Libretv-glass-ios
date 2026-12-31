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
            // 柔光色斑，模拟水彩晕染；模糊强度由设置控制
            Circle()
                .fill(settings.accent.opacity(colorScheme == .dark ? 0.28 : tuning.d("blob1Opacity")))
                .frame(width: tuning.v("blob1Size"), height: tuning.v("blob1Size"))
                .offset(x: -130, y: -280)
                .blur(radius: CGFloat(settings.blurRadius) + tuning.v("blobBlurExtra1"))
            Circle()
                .fill(Color(red: 0.98, green: 0.85, blue: 0.55).opacity(colorScheme == .dark ? 0.16 : tuning.d("blob2Opacity")))
                .frame(width: tuning.v("blob2Size"), height: tuning.v("blob2Size"))
                .offset(x: 150, y: -120)
                .blur(radius: CGFloat(settings.blurRadius) + tuning.v("blobBlurExtra2"))
            Circle()
                .fill(Color(red: 0.55, green: 0.80, blue: 0.72).opacity(colorScheme == .dark ? 0.18 : tuning.d("blob3Opacity")))
                .frame(width: tuning.v("blob3Size"), height: tuning.v("blob3Size"))
                .offset(x: 60, y: 320)
                .blur(radius: CGFloat(settings.blurRadius) + tuning.v("blobBlurExtra3"))
            if settings.showMountains {
                // 森绿远山剪影（两层，近深远浅）
                VStack {
                    Spacer()
                    ZStack(alignment: .bottom) {
                        MountainShape(seed: 0.35)
                            .fill(settings.accent.opacity((colorScheme == .dark ? 0.20 : 0.16) * settings.mountainOpacity * 2))
                            .frame(height: tuning.v("mountainFarHeight"))
                        MountainShape(seed: 0.72)
                            .fill(settings.accent.opacity((colorScheme == .dark ? 0.30 : 0.24) * settings.mountainOpacity * 2))
                            .frame(height: tuning.v("mountainNearHeight"))
                    }
                }
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .ignoresSafeArea()
    }

    private var baseGradient: LinearGradient {
        let dark = colorScheme == .dark
        switch settings.backgroundStyle {
        case .watercolor:
            return LinearGradient(
                colors: dark
                    ? [Color(red: 0.05, green: 0.10, blue: 0.09), Color(red: 0.08, green: 0.14, blue: 0.16)]
                    : [Color(red: 0.96, green: 0.97, blue: 0.92), Color(red: 0.88, green: 0.94, blue: 0.89)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
        case .meadow:
            return LinearGradient(
                colors: dark
                    ? [Color(red: 0.04, green: 0.12, blue: 0.06), Color(red: 0.10, green: 0.18, blue: 0.10)]
                    : [Color(red: 0.90, green: 0.96, blue: 0.85), Color(red: 0.78, green: 0.90, blue: 0.74)],
                startPoint: .top, endPoint: .bottom)
        case .mist:
            return LinearGradient(
                colors: dark
                    ? [Color(red: 0.08, green: 0.10, blue: 0.13), Color(red: 0.12, green: 0.15, blue: 0.18)]
                    : [Color(red: 0.94, green: 0.96, blue: 0.97), Color(red: 0.86, green: 0.91, blue: 0.93)],
                startPoint: .top, endPoint: .bottom)
        case .night:
            return LinearGradient(
                colors: [Color(red: 0.03, green: 0.07, blue: 0.08), Color(red: 0.06, green: 0.12, blue: 0.11)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
        case .plain:
            return LinearGradient(
                colors: dark ? [Color.black, Color.black]
                             : [Color(red: 0.98, green: 0.98, blue: 0.96), Color(red: 0.98, green: 0.98, blue: 0.96)],
                startPoint: .top, endPoint: .bottom)
        }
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
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            return AnyView(
                content
                    .background(
                        Color.white
                            .opacity(max(0, settings.glassOpacity - 0.45)),
                        in: shape
                    )
                    .glassEffect(
                        (interactive && settings.glassInteractive)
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
                    (colorScheme == .dark ? Color.black : Color.white)
                        .opacity(settings.glassOpacity * 0.35),
                    in: shape
                )
                .overlay(
                    shape.stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(tuning.d("glassStrokeOpacity")), Color.white.opacity(0.12),
                                     settings.accent.opacity(0.25)],
                            startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1
                    )
                )
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.35 : tuning.d("glassShadowOpacity")),
                        radius: tuning.v("glassShadowRadius"), x: 0, y: 6)
        )
    }
}

extension View {
    func glassCard(interactive: Bool = false) -> some View {
        modifier(GlassCardModifier(interactive: interactive))
    }

    /// 全 App 统一的毛玻璃导航栏（小标题）
    func glassNavigationBar() -> some View {
        toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
    }

    /// iOS 26 原生液态玻璃圆形按钮（interactive 按压形变），低版本 material 兜底
    @ViewBuilder
    func liquidGlassCircle() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(Glass.regular.interactive(), in: Circle())
        } else {
            self.background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.5), lineWidth: 0.5))
        }
        #else
        self.background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().stroke(Color.white.opacity(0.5), lineWidth: 0.5))
        #endif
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
                    .fill(Color.primary.opacity(0.10))
                    .frame(height: tuning.v("glassSliderTrack"))
                    .overlay(Capsule().stroke(Color.white.opacity(0.35), lineWidth: 0.5))
                // 已填充部分
                Capsule()
                    .fill(LinearGradient(colors: [settings.accent.opacity(0.75), settings.accent],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: thumbWidth / 2 + travel * fraction, height: tuning.v("glassSliderTrack"))
                // 玻璃滑块头：折射高光 + 边缘光
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Capsule().fill(
                            RadialGradient(
                                colors: [Color.white.opacity(0.95), Color.white.opacity(0.15),
                                         settings.accent.opacity(0.20)],
                                center: UnitPoint(x: 0.32, y: 0.28),
                                startRadius: 1, endRadius: thumbWidth * 0.75)
                        )
                    )
                    .overlay(Capsule().stroke(Color.white.opacity(0.85), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.22), radius: dragging ? 10 : 5, x: 0, y: 3)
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
                          ? LinearGradient(colors: [settings.accent.opacity(0.80), settings.accent],
                                           startPoint: .leading, endPoint: .trailing)
                          : LinearGradient(colors: [Color.primary.opacity(0.14), Color.primary.opacity(0.10)],
                                           startPoint: .leading, endPoint: .trailing))
                    .overlay(Capsule().stroke(Color.white.opacity(0.40), lineWidth: 0.5))
                    .frame(width: tuning.v("toggleWidth"), height: tuning.v("toggleHeight"))
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Circle().fill(
                            RadialGradient(colors: [Color.white.opacity(0.95), Color.white.opacity(0.20)],
                                           center: UnitPoint(x: 0.32, y: 0.28),
                                           startRadius: 1, endRadius: 20)
                        )
                    )
                    .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.20), radius: 4, x: 0, y: 2)
                    .frame(width: tuning.v("toggleKnob"), height: tuning.v("toggleKnob"))
                    .padding(.horizontal, 3)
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
        HStack(spacing: 4) {
            ForEach(options, id: \.value) { option in
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                        selection = option.value
                    }
                } label: {
                    Text(option.label)
                        .font(.system(size: tuning.v("segmentedFontSize") * settings.fontScale, weight: selection == option.value ? .semibold : .regular))
                        .foregroundStyle(selection == option.value ? Color.white : Color.primary.opacity(0.75))
                        .padding(.horizontal, tuning.v("segmentedPadH"))
                        .padding(.vertical, tuning.v("segmentedPadV"))
                        .background(
                            Capsule().fill(selection == option.value
                                           ? settings.accent
                                           : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.40), lineWidth: 0.5))
    }
}

// MARK: - 通用小组件

struct GlassButtonStyle: ButtonStyle {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var prominent: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: tuning.v("buttonFontSize") * settings.fontScale, weight: .semibold))
            .foregroundStyle(prominent ? Color.white : settings.accent)
            .padding(.horizontal, tuning.v("buttonPadH"))
            .padding(.vertical, tuning.v("buttonPadV"))
            .background(
                Capsule().fill(prominent
                               ? AnyShapeStyle(LinearGradient(
                                    colors: [settings.accent.opacity(0.85), settings.accent],
                                    startPoint: .leading, endPoint: .trailing))
                               : AnyShapeStyle(.ultraThinMaterial))
            )
            .overlay(Capsule().stroke(Color.white.opacity(0.45), lineWidth: 0.5))
            .shadow(color: Color.black.opacity(0.14), radius: 8, x: 0, y: 4)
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
            .font(.system(size: tuning.v("sectionTitleSize") * settings.fontScale, weight: .bold, design: .rounded))
            .foregroundStyle(.primary)
    }
}

struct EmptyStateView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    var icon: String
    var title: String
    var message: String

    var body: some View {
        VStack(spacing: tuning.v("emptySpacing")) {
            Image(systemName: icon)
                .font(.system(size: tuning.v("emptyIconSize")))
                .foregroundStyle(settings.accent.opacity(0.75))
            Text(title)
                .font(.system(size: tuning.v("emptyTitleSize") * settings.fontScale, weight: .semibold))
            Text(message)
                .font(.system(size: tuning.v("emptyMessageSize") * settings.fontScale))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(tuning.v("emptyPadding"))
        .frame(maxWidth: .infinity)
        .glassCard()
    }
}


/// 远山剪影形状：平滑的山脊曲线
struct MountainShape: Shape {
    var seed: CGFloat = 0.5
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: 0, y: h))
        path.addLine(to: CGPoint(x: 0, y: h * (0.55 + seed * 0.1)))
        path.addCurve(to: CGPoint(x: w * 0.28, y: h * (0.22 + seed * 0.12)),
                      control1: CGPoint(x: w * 0.10, y: h * 0.45),
                      control2: CGPoint(x: w * 0.18, y: h * 0.30))
        path.addCurve(to: CGPoint(x: w * 0.55, y: h * (0.48 - seed * 0.08)),
                      control1: CGPoint(x: w * 0.38, y: h * 0.18),
                      control2: CGPoint(x: w * 0.45, y: h * 0.42))
        path.addCurve(to: CGPoint(x: w * 0.82, y: h * (0.18 + seed * 0.10)),
                      control1: CGPoint(x: w * 0.65, y: h * 0.52),
                      control2: CGPoint(x: w * 0.72, y: h * 0.26))
        path.addCurve(to: CGPoint(x: w, y: h * 0.50),
                      control1: CGPoint(x: w * 0.90, y: h * 0.22),
                      control2: CGPoint(x: w * 0.95, y: h * 0.40))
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
