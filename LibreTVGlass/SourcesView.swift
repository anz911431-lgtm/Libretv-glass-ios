import SwiftUI
import UniformTypeIdentifiers

struct SourcesView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore

    @State private var editingSource: MediaSource? = nil
    @State private var showingAdd = false
    @State private var testingID: UUID? = nil
    @State private var showingImporter = false
    @State private var backupMessage: String? = nil
    @State private var exportPassword = ""
    @State private var showingExportPassword = false
    @State private var exportFileURL: URL? = nil
    @State private var pendingImportData: Data? = nil
    @State private var importPassword = ""

    var body: some View {
        ZStack {
            NatureBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("填入你有权使用的 Apple CMS V10 接口地址，形如 https://example.invalid/api.php/provide/vod/ 。本 App 不内置任何影视源。")
                        .font(.system(size: 13 * settings.fontScale))
                        .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))

                    // 整体大玻璃框：源列表、添加与备份都在一个大框内，
                    // 条目之间以分隔线分开
                    VStack(spacing: 0) {
                        if store.sources.isEmpty {
                            EmptyStateView(icon: "antenna.radiowaves.left.and.right",
                                           title: "还没有源",
                                           message: "点右上角 + 添加第一个接口。")
                                .padding(.vertical, 8)
                        } else {
                            ForEach(Array(store.sources.enumerated()), id: \.element.id) { index, source in
                                if index > 0 {
                                    Divider().background(tuning.c("dividerColor", fallback: Color.clear)).padding(.leading, tuning.v("sourceDividerLeading"))
                                }
                                sourceRow(source)
                            }
                        }
                        Divider().background(tuning.c("dividerColor", fallback: Color.clear)).padding(.leading, tuning.v("sourceDividerLeading"))
                        Button {
                            showingAdd = true
                        } label: {
                            Label("添加影视源", systemImage: "plus.circle.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(GlassButtonStyle(prominent: true))
                        .padding(14)
                        Divider().background(tuning.c("dividerColor", fallback: Color.clear)).padding(.leading, tuning.v("sourceDividerLeading"))
                        HStack(spacing: 10) {
                            Button {
                                exportPassword = ""
                                showingExportPassword = true
                            } label: {
                                Label("导出备份", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(GlassButtonStyle())
                            Button {
                                showingImporter = true
                            } label: {
                                Label("导入备份", systemImage: "square.and.arrow.down")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(GlassButtonStyle())
                        }
                        .padding(14)
                    }
                    .padding(.vertical, 4)
                    .glassCard()
                    Text("备份包含全部源、收藏与观看历史，导出时用密码加密。换签名或重装前先导出，装好后导入即可恢复。")
                        .font(.system(size: 12))
                        .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .dismissKeyboardOnTap()
        .navigationTitle("源管理")
        .glassNavigationBar()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAdd) {
            SourceEditView(source: nil)
        }
        .sheet(item: $editingSource) { source in
            SourceEditView(source: source)
        }
        .fileImporter(isPresented: $showingImporter,
                      allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    if BackupCrypto.isEncrypted(data) {
                        pendingImportData = data
                        importPassword = ""
                    } else if let summary = store.importBackup(data: data) {
                        backupMessage = summary
                    } else {
                        backupMessage = "导入失败：文件不是有效的备份"
                    }
                } else {
                    backupMessage = "导入失败：读不到文件"
                }
            case .failure(let error):
                backupMessage = "导入失败：\(error.localizedDescription)"
            }
        }
        .alert("数据备份", isPresented: Binding(
            get: { backupMessage != nil },
            set: { if !$0 { backupMessage = nil } })) {
            Button("好", role: .cancel) {}
        } message: {
            Text(backupMessage ?? "")
        }
        .alert("设置备份密码", isPresented: $showingExportPassword) {
            SecureField("密码（导入时需要）", text: $exportPassword)
            Button("取消", role: .cancel) {}
            Button("导出") {
                if exportPassword.count < 6 {
                    backupMessage = "密码至少 6 位"
                } else {
                    exportFileURL = makeExportFile(password: exportPassword)
                    if exportFileURL == nil { backupMessage = "导出失败" }
                }
            }
        } message: {
            Text("备份文件将用此密码加密，忘记密码无法恢复。")
        }
        .alert("输入备份密码", isPresented: Binding(
            get: { pendingImportData != nil },
            set: { if !$0 { pendingImportData = nil } })) {
            SecureField("备份密码", text: $importPassword)
            Button("取消", role: .cancel) { pendingImportData = nil }
            Button("导入") {
                if let data = pendingImportData,
                   let plain = BackupCrypto.decrypt(data, password: importPassword),
                   let summary = store.importBackup(data: plain) {
                    backupMessage = summary
                } else {
                    backupMessage = "导入失败：密码错误或文件损坏"
                }
                pendingImportData = nil
            }
        }
        .sheet(isPresented: Binding(
            get: { exportFileURL != nil },
            set: { if !$0 { exportFileURL = nil } })) {
            VStack(spacing: 16) {
                Text("加密备份已生成").font(.headline)
                if let url = exportFileURL {
                    ShareLink(item: url) {
                        Label("保存或分享备份文件", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(GlassButtonStyle(prominent: true))
                }
            }
            .padding(24)
            .presentationDetents([.height(180)])
        }
    }

    private func makeExportFile(password: String) -> URL? {
        guard let plain = store.makeBackupData(),
              let data = BackupCrypto.encrypt(plain, password: password) else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("LibreTVGlass-backup.json")
        do {
            try data.write(to: url, options: [.completeFileProtection])
            return url
        } catch {
            return nil
        }
    }

    private func sourceRow(_ source: MediaSource) -> some View {
        VStack(alignment: .leading, spacing: tuning.v("sourceRowSpacing")) {
            HStack(spacing: 10) {
                if tuning.b("showSourceStatusDot") {
                    Circle()
                        .fill(statusColor(source))
                        .frame(width: tuning.v("sourceStatusDotSize"),
                               height: tuning.v("sourceStatusDotSize"))
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(source.name)
                        .font(.system(size: 15.5 * settings.fontScale,
                                      weight: tuning.weight("sourceTitleWeight")))
                        .foregroundStyle(tuning.c("sourceTitleColor", fallback: tuning.c("primaryTextColor", fallback: .primary)))
                    Text(source.apiURL)
                        .font(.system(size: 12))
                        .foregroundStyle(tuning.c("sourceDetailColor", fallback: tuning.c("secondaryTextColor", fallback: .secondary)))
                        .lineLimit(1)
                    if let message = source.lastCheckMessage {
                        Text(message)
                            .font(.system(size: 11.5))
                            .foregroundStyle(source.lastCheckOK == true ? tuning.c("accentColor", fallback: settings.accent) : tuning.c("sourceStatusFailColor", fallback: Color.orange))
                            .lineLimit(2)
                    }
                }
                Spacer()
                GlassToggle(isOn: Binding(
                    get: { source.enabled },
                    set: { newValue in
                        var updated = source
                        updated.enabled = newValue
                        store.updateSource(updated)
                    }
                ))
            }
            HStack(spacing: 10) {
                Button {
                    Task { await test(source) }
                } label: {
                    if testingID == source.id {
                        ProgressView().scaleEffect(0.85)
                    } else {
                        Label("测活", systemImage: "waveform.path.ecg")
                    }
                }
                .buttonStyle(GlassButtonStyle())
                .disabled(testingID != nil)

                Button {
                    editingSource = source
                } label: {
                    Label("编辑", systemImage: "pencil")
                }
                .buttonStyle(GlassButtonStyle())

                Spacer()

                Button(role: .destructive) {
                    store.deleteSource(source)
                } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(GlassButtonStyle())
            }
        }
        .padding(14)
        .opacity(source.enabled ? 1 : tuning.d("sourceDisabledOpacity"))
    }

    private func statusColor(_ source: MediaSource) -> Color {
        guard source.enabled else {
            return tuning.c("sourceStatusDisabledColor", fallback: Color.gray)
        }
        switch source.lastCheckOK {
        case .some(true):
            return tuning.c("sourceStatusOkColor", fallback: Color.green)
        case .some(false):
            return tuning.c("sourceStatusFailColor", fallback: Color.orange)
        case .none:
            return tuning.c("sourceStatusUnknownColor", fallback: Color.gray.opacity(0.6))
        }
    }

    private func test(_ source: MediaSource) async {
        testingID = source.id
        defer { testingID = nil }
        let result = await CMSClient().test(source: source)
        // 测活要等几秒，期间可能被编辑、停用或删除，以最新数据为准
        guard var updated = store.source(by: source.id), updated.apiURL == source.apiURL else { return }
        updated.lastCheckedAt = Date()
        updated.lastCheckOK = result.ok
        updated.lastCheckMessage = result.message
        store.updateSource(updated)
    }
}

struct SourceEditView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var tuning: TuningStore
    @Environment(\.dismiss) private var dismiss

    var source: MediaSource?
    @State private var name = ""
    @State private var apiURL = ""
    @State private var testing = false
    @State private var testMessage: String? = nil
    @State private var testOK: Bool? = nil

    var body: some View {
        NavigationStack {
            ZStack {
                NatureBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        field(title: "源名称", placeholder: "例如：我的影视源", text: $name)
                        field(title: "接口地址（Apple CMS V10）",
                              placeholder: "https://example.invalid/api.php/provide/vod/",
                              text: $apiURL, isURL: true)
                        if let testMessage {
                            Label(testMessage,
                                  systemImage: testOK == true ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                                .font(.system(size: 13.5))
                                .foregroundStyle(testOK == true ? tuning.c("accentColor", fallback: settings.accent) : tuning.c("sourceStatusFailColor", fallback: Color.orange))
                        }
                        HStack(spacing: 12) {
                            Button {
                                Task { await runTest() }
                            } label: {
                                if testing {
                                    ProgressView()
                                } else {
                                    Text("测试连接")
                                }
                            }
                            .buttonStyle(GlassButtonStyle())
                            .disabled(!isValid || testing)

                            Button(source == nil ? "添加" : "保存") {
                                save()
                            }
                            .buttonStyle(GlassButtonStyle(prominent: true))
                            .disabled(!isValid)
                        }
                        Text("提示：接口地址通常以 /api.php/provide/vod/ 结尾。请只添加你有权使用的接口。")
                            .font(.system(size: 12.5))
                            .foregroundStyle(tuning.c("secondaryTextColor", fallback: .secondary))
                    }
                    .padding(18)
                }
            }
            .navigationTitle(source == nil ? "添加源" : "编辑源")
            .glassNavigationBar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear {
                if let source {
                    name = source.name
                    apiURL = source.apiURL
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var isValid: Bool {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedURL = apiURL.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedName.isEmpty
            && (trimmedURL.hasPrefix("http://") || trimmedURL.hasPrefix("https://"))
            && URL(string: trimmedURL) != nil
    }

    private func field(title: String, placeholder: String,
                       text: Binding<String>, isURL: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 14 * settings.fontScale, weight: .semibold))
            TextField(placeholder, text: text)
                .textInputAutocapitalization(isURL ? .never : .words)
                .autocorrectionDisabled(isURL)
                .keyboardType(isURL ? .URL : .default)
                .padding(13)
                .background(.ultraThinMaterial,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func runTest() async {
        testing = true
        testMessage = nil
        defer { testing = false }
        let probe = MediaSource(name: name, apiURL: apiURL.trimmingCharacters(in: .whitespacesAndNewlines))
        let result = await CMSClient().test(source: probe)
        testOK = result.ok
        testMessage = result.message
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var trimmedURL = apiURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedURL.hasSuffix("/") && !trimmedURL.contains("?") {
            trimmedURL += "/"
        }
        if var existing = source {
            if existing.apiURL != trimmedURL {
                // 地址变了，旧的测活结果不再有效
                existing.lastCheckedAt = nil
                existing.lastCheckOK = nil
                existing.lastCheckMessage = nil
            }
            existing.name = trimmedName
            existing.apiURL = trimmedURL
            store.updateSource(existing)
        } else {
            store.addSource(name: trimmedName, apiURL: trimmedURL)
        }
        dismiss()
    }
}
