import SwiftUI

/// 调参面板：UI 手感参数实时可调，改完立刻生效并持久化，
/// 不用重新构建。调好后「复制参数」发给开发者写死为默认值。
final class TuningStore: ObservableObject {
    static let shared = TuningStore()
    private let defaults = UserDefaults.standard

    @Published var snapEnterRatio: Double { didSet { save(snapEnterRatio, "snapEnterRatio") } }
    @Published var snapExitRatio: Double { didSet { save(snapExitRatio, "snapExitRatio") } }
    @Published var snapSpringResponse: Double { didSet { save(snapSpringResponse, "snapSpringResponse") } }
    @Published var snapSpringDamping: Double { didSet { save(snapSpringDamping, "snapSpringDamping") } }
    @Published var tabSpringResponse: Double { didSet { save(tabSpringResponse, "tabSpringResponse") } }
    @Published var tabSpringDamping: Double { didSet { save(tabSpringDamping, "tabSpringDamping") } }
    @Published var dragScaleX: Double { didSet { save(dragScaleX, "dragScaleX") } }
    @Published var dragScaleY: Double { didSet { save(dragScaleY, "dragScaleY") } }
    @Published var barBackgroundOpacity: Double { didSet { save(barBackgroundOpacity, "barBackgroundOpacity") } }
    @Published var iconDragScale: Double { didSet { save(iconDragScale, "iconDragScale") } }
    @Published var iconRestScale: Double { didSet { save(iconRestScale, "iconRestScale") } }

    private init() {
        snapEnterRatio = Self.load("snapEnterRatio", 0.34)
        snapExitRatio = Self.load("snapExitRatio", 0.55)
        snapSpringResponse = Self.load("snapSpringResponse", 0.28)
        snapSpringDamping = Self.load("snapSpringDamping", 0.78)
        tabSpringResponse = Self.load("tabSpringResponse", 0.42)
        tabSpringDamping = Self.load("tabSpringDamping", 0.72)
        dragScaleX = Self.load("dragScaleX", 1.10)
        dragScaleY = Self.load("dragScaleY", 1.30)
        barBackgroundOpacity = Self.load("barBackgroundOpacity", 0.55)
        iconDragScale = Self.load("iconDragScale", 1.18)
        iconRestScale = Self.load("iconRestScale", 1.08)
    }

    private static func load(_ key: String, _ fallback: Double) -> Double {
        let value = UserDefaults.standard.double(forKey: "tuning." + key)
        return value == 0 ? fallback : value
    }

    private func save(_ value: Double, _ key: String) {
        defaults.set(value, forKey: "tuning." + key)
    }

    func resetToDefaults() {
        snapEnterRatio = 0.34
        snapExitRatio = 0.55
        snapSpringResponse = 0.28
        snapSpringDamping = 0.78
        tabSpringResponse = 0.42
        tabSpringDamping = 0.72
        dragScaleX = 1.10
        dragScaleY = 1.30
        barBackgroundOpacity = 0.55
        iconDragScale = 1.18
        iconRestScale = 1.08
    }

    var exportText: String {
        let pairs: [(String, Double)] = [
            ("snapEnterRatio", snapEnterRatio),
            ("snapExitRatio", snapExitRatio),
            ("snapSpringResponse", snapSpringResponse),
            ("snapSpringDamping", snapSpringDamping),
            ("tabSpringResponse", tabSpringResponse),
            ("tabSpringDamping", tabSpringDamping),
            ("dragScaleX", dragScaleX),
            ("dragScaleY", dragScaleY),
            ("barBackgroundOpacity", barBackgroundOpacity),
            ("iconDragScale", iconDragScale),
            ("iconRestScale", iconRestScale),
        ]
        return pairs.map { "\($0.0)=\(String(format: "%.3f", $0.1))" }
            .joined(separator: "\n")
    }
}

struct TuningView: View {
    @ObservedObject private var tuning = TuningStore.shared
    @State private var copied = false

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("拖动滑杆立刻生效。调完切回首页，拖动底部滑块试手感；满意后点「复制参数」发给我，我写死为默认值。")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)

                    group("滑块磁吸悬停") {
                        row("吸附进入距离", $tuning.snapEnterRatio, 0.1...0.9)
                        row("吸附脱离距离", $tuning.snapExitRatio, 0.1...0.9)
                        row("吸附弹簧速度", $tuning.snapSpringResponse, 0.15...0.8)
                        row("吸附弹簧阻尼", $tuning.snapSpringDamping, 0.4...1.0)
                    }
                    group("切换与拖动") {
                        row("切换弹簧速度", $tuning.tabSpringResponse, 0.15...0.8)
                        row("切换弹簧阻尼", $tuning.tabSpringDamping, 0.4...1.0)
                        row("拖动横向放大", $tuning.dragScaleX, 1.0...1.5)
                        row("拖动纵向放大", $tuning.dragScaleY, 1.0...1.5)
                    }
                    group("外观") {
                        row("底栏背景不透明度", $tuning.barBackgroundOpacity, 0.1...1.0)
                        row("图标拖动放大", $tuning.iconDragScale, 1.0...1.5)
                        row("图标静止放大", $tuning.iconRestScale, 1.0...1.5)
                    }

                    HStack(spacing: 10) {
                        Button(copied ? "已复制" : "复制参数") {
                            SecureClipboard.copy(tuning.exportText)
                            copied = true
                        }
                        .buttonStyle(GlassButtonStyle(prominent: true))
                        Button("恢复默认") {
                            tuning.resetToDefaults()
                            copied = false
                        }
                        .buttonStyle(GlassButtonStyle())
                    }
                }
                .padding(18)
                .padding(.bottom, 96)
            }
        }
        .navigationTitle("调参面板")
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func group<Content: View>(_ title: String,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
            content()
        }
        .padding(16)
        .glassCard()
    }

    private func row(_ title: String, _ value: Binding<Double>,
                     _ range: ClosedRange<Double>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.system(size: 13.5))
                Spacer()
                Text(String(format: "%.3f", value.wrappedValue))
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range)
        }
    }
}
