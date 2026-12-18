import SwiftUI

struct SettingsView: View {
    @ObservedObject var vm: AppViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("設定與環境狀態")
                    .font(.title2.bold())

                // Dependency Status
                GroupBox("核心引擎狀態 (ADB & scrcpy)") {
                    VStack(alignment: .leading, spacing: 12) {
                        statusRow(name: "ADB (Android Debug Bridge)", path: vm.toolPaths.adbPath)
                        statusRow(name: "scrcpy (投屏與鍵鼠控制引擎)", path: vm.toolPaths.scrcpyPath)

                        Divider()

                        Text("自訂路徑（選填，留空將自動偵測 ~/.android-cast/bin 與 Homebrew）")
                            .font(.caption)
                            .foregroundColor(.secondary)

                        HStack {
                            TextField("自訂 adb 路徑", text: $vm.customADBPath)
                                .textFieldStyle(.roundedBorder)
                            TextField("自訂 scrcpy 路徑", text: $vm.customScrcpyPath)
                                .textFieldStyle(.roundedBorder)
                            Button("套用並重新偵測") {
                                vm.saveCustomToolPaths()
                            }
                            .buttonStyle(.borderedProminent)
                        }

                        if !vm.toolPaths.isReady {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("快速安裝指令（在終端機 Terminal 執行即可自動安裝）：")
                                    .font(.caption.bold())
                                Text("bash ~/.../android-cast-mac/scripts/setup-deps.sh")
                                    .font(.caption.monospaced())
                                    .textSelection(.enabled)
                                    .padding(8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color.black.opacity(0.08))
                                    .cornerRadius(6)
                            }
                        }
                    }
                    .padding(6)
                }

                // Video & Audio Settings
                GroupBox("畫面與音訊設定") {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("最高解析度")
                                .frame(width: 110, alignment: .leading)
                            Picker("", selection: $vm.settings.maxResolution) {
                                ForEach(VideoResolution.allCases) { res in
                                    Text(res.label).tag(res)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 220)
                        }

                        HStack {
                            Text("視訊編碼")
                                .frame(width: 110, alignment: .leading)
                            Picker("", selection: $vm.settings.videoCodec) {
                                ForEach(VideoCodec.allCases) { codec in
                                    Text(codec.label).tag(codec)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 260)
                        }

                        HStack {
                            Text("畫面幀率 FPS")
                                .frame(width: 110, alignment: .leading)
                            Picker("", selection: $vm.settings.maxFPS) {
                                Text("30 FPS").tag(30)
                                Text("60 FPS（推薦）").tag(60)
                                Text("120 FPS").tag(120)
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: 260)
                        }

                        HStack {
                            Text("位元率 \(vm.settings.bitRateMbps) Mbps")
                                .frame(width: 110, alignment: .leading)
                            Slider(
                                value: Binding(
                                    get: { Double(vm.settings.bitRateMbps) },
                                    set: { vm.settings.bitRateMbps = Int($0) }
                                ),
                                in: 2...24,
                                step: 2
                            )
                            .frame(width: 260)
                        }

                        Toggle("顯示手機觸控點 (Show Touches)", isOn: $vm.settings.showTouches)
                    }
                    .padding(6)
                    .onChange(of: vm.settings) { _ in
                        vm.persistSettings()
                    }
                }

                // Premium About Author Card
                aboutAuthorCard

                // One-Click Diagnostic Report Card
                diagnosticReportCard

                // Logs
                GroupBox("系統記錄 (Logs)") {
                    if vm.logs.isEmpty {
                        Text("尚無記錄")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(6)
                    } else {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(vm.logs.prefix(20)) { entry in
                                Text("[\(formattedTime(entry.timestamp))] \(entry.message)")
                                    .font(.caption.monospaced())
                                    .foregroundColor(colorForLevel(entry.level))
                                    .textSelection(.enabled)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6)
                    }
                }
            }
            .padding(24)
        }
    }

    private var aboutAuthorCard: some View {
        let brandGradient = LinearGradient(
            colors: [
                Color(red: 0.08, green: 0.36, blue: 0.92),
                Color(red: 0.04, green: 0.68, blue: 0.66)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 16) {
                ZStack {
                    Circle()
                        .fill(brandGradient)
                        .frame(width: 66, height: 66)
                        .shadow(color: Color.blue.opacity(0.28), radius: 10, x: 0, y: 5)
                    Text("樂")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text("阿樂")
                            .font(.title2.bold())
                        Text("作者 / 開發者")
                            .font(.caption.bold())
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.15))
                            .foregroundColor(.accentColor)
                            .clipShape(Capsule())
                        Text("v1.3.1")
                            .font(.caption2.bold())
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.teal.opacity(0.16))
                            .foregroundColor(.teal)
                            .clipShape(Capsule())
                    }

                    Text("致力於打造輕量、無廣告、超低延遲的跨平台 Android 控機工具，讓你在 Mac 與 Windows 上都能流暢操作手機。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }

            Divider()

            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "envelope.fill")
                        .foregroundColor(.accentColor)
                    Text("aajkshi@gmail.com")
                        .font(.subheadline.monospaced().weight(.medium))
                        .textSelection(.enabled)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color(nsColor: .windowBackgroundColor))
                .cornerRadius(9)
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.primary.opacity(0.08), lineWidth: 1))

                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("aajkshi@gmail.com", forType: .string)
                    vm.showBanner("已複製作者信箱：aajkshi@gmail.com")
                } label: {
                    Label("複製信箱", systemImage: "doc.on.doc")
                }
                .buttonStyle(.bordered)

                Button {
                    if let url = URL(string: "mailto:aajkshi@gmail.com?subject=AndroidCast%20%E4%BD%BF%E7%94%A8%E5%9B%9E%E9%A5%8B") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Label("寫信給阿樂", systemImage: "paperplane.fill")
                }
                .buttonStyle(.borderedProminent)

                Spacer()
            }

            HStack(spacing: 14) {
                Label("macOS & Windows 雙平台", systemImage: "laptopcomputer")
                Label("核心引擎：ADB + scrcpy 3.1", systemImage: "cpu")
                Spacer()
                Text("© 2026 阿樂")
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
        .padding(20)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    LinearGradient(
                        colors: [Color.blue.opacity(0.35), Color.teal.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.2
                )
        )
        .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 3)
    }

    private var diagnosticReportCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "ant.circle.fill")
                        .font(.title3)
                        .foregroundColor(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("錯誤回報與診斷日誌 (LOG)")
                            .font(.headline)
                        Text("本軟體預設不收集任何日誌。開啟後僅在本機暫存，絕不自動上傳，僅於你主動點選寄信時由你親自寄出。")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                Toggle(
                    "同意收集本機錯誤診斷日誌 (LOG)（預設關閉，關閉時會立即清空日誌）",
                    isOn: Binding(
                        get: { vm.allowLogCollection },
                        set: { vm.setLogCollectionConsent($0) }
                    )
                )
                .toggleStyle(.switch)

                TextField("選填：簡單描述遇到的問題（例如：投屏黑畫面、無法點擊、Wi-Fi 配對失敗）", text: $vm.bugReportNote)
                    .textFieldStyle(.roundedBorder)
                    .disabled(!vm.allowLogCollection)

                HStack(spacing: 10) {
                    Button {
                        vm.sendDiagnosticReportEmail()
                    } label: {
                        Label("一鍵寄信回報給阿樂", systemImage: "envelope.badge.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .disabled(!vm.allowLogCollection)

                    Button {
                        vm.copyDiagnosticReport()
                    } label: {
                        Label("複製診斷日誌", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                    .disabled(!vm.allowLogCollection)

                    Spacer()
                    Text(vm.allowLogCollection ? "已記錄 \(vm.logs.count) 筆日誌" : "目前未收集日誌")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding(8)
        }
    }

    private func statusRow(name: String, path: String?) -> some View {
        HStack {
            Image(systemName: path != nil ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundColor(path != nil ? .green : .red)
            Text(name)
                .fontWeight(.medium)
            Spacer()
            Text(path ?? "未安裝")
                .font(.caption.monospaced())
                .foregroundColor(.secondary)
                .lineLimit(1)
        }
    }

    private func formattedTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }

    private func colorForLevel(_ level: LogLevel) -> Color {
        switch level {
        case .info: return .secondary
        case .success: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}
