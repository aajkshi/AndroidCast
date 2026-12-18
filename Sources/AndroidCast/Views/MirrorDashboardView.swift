import SwiftUI

struct MirrorDashboardView: View {
    @ObservedObject var vm: AppViewModel

    private let brandGradient = LinearGradient(
        colors: [
            Color(red: 0.08, green: 0.36, blue: 0.92),
            Color(red: 0.04, green: 0.68, blue: 0.66)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if !vm.toolPaths.isReady {
                    missingToolsBanner
                }

                // Premium Gradient Hero Card
                deviceHeroCard

                // Quick Remote Control Panel
                remoteControlCard

                // Quick Mirror Options (2-column modern cards)
                quickOptionsCard
            }
            .padding(26)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var missingToolsBanner: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.orange.opacity(0.2))
                    .frame(width: 40, height: 40)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title3)
                    .foregroundColor(.orange)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("尚未偵測到 ADB / scrcpy 核心元件")
                    .font(.headline)
                Text("首次使用需安裝免費開源的 scrcpy（內含 adb），安裝後即可開始用 Mac 控制 Android 手機。")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Button("前往設定檢查") {
                vm.selectedTab = .settings
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
        }
        .padding(16)
        .background(Color.orange.opacity(0.1))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.orange.opacity(0.3), lineWidth: 1))
        .cornerRadius(14)
    }

    private var deviceHeroCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(brandGradient)
                .shadow(color: Color.blue.opacity(0.22), radius: 16, x: 0, y: 8)

            // Subtle decorative glow circles
            GeometryReader { geo in
                Circle()
                    .fill(Color.white.opacity(0.10))
                    .frame(width: 220, height: 220)
                    .offset(x: geo.size.width - 130, y: -90)
                Circle()
                    .fill(Color.white.opacity(0.06))
                    .frame(width: 150, height: 150)
                    .offset(x: -40, y: geo.size.height - 60)
            }
            .clipShape(RoundedRectangle(cornerRadius: 20))

            if let device = vm.selectedDevice {
                HStack(alignment: .center, spacing: 18) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 18)
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 72, height: 72)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18)
                                    .stroke(Color.white.opacity(0.35), lineWidth: 1)
                            )
                        Image(systemName: vm.isMirroring(device) ? "iphone.radiowaves.left.and.right" : "iphone.gen3")
                            .font(.system(size: 32, weight: .medium))
                            .foregroundColor(.white)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Text(device.displayName)
                                .font(.system(size: 24, weight: .bold))
                                .foregroundColor(.white)

                            Label(device.connectionType.rawValue, systemImage: device.connectionType.iconName)
                                .font(.caption.bold())
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.22))
                                .clipShape(Capsule())
                        }

                        HStack(spacing: 14) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(device.state.isReady ? Color(red: 0.35, green: 1.0, blue: 0.65) : Color.yellow)
                                    .frame(width: 9, height: 9)
                                    .shadow(color: device.state.isReady ? Color.green.opacity(0.8) : .clear, radius: 4)
                                Text(vm.isMirroring(device) ? "投屏控制中" : device.state.displayText)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundColor(.white.opacity(0.95))
                            }

                            if let battery = device.batteryLevel {
                                Label("\(battery)%", systemImage: batteryIcon(battery))
                                    .font(.subheadline)
                                    .foregroundColor(.white.opacity(0.9))
                            }

                            if let ip = device.ipAddress {
                                Label(ip, systemImage: "network")
                                    .font(.caption.monospaced())
                                    .foregroundColor(.white.opacity(0.85))
                            }
                        }
                    }

                    Spacer()

                    HStack(spacing: 10) {
                        if device.connectionType == .usb && device.state.isReady {
                            Button {
                                Task { await vm.switchUSBDeviceToWiFi(device) }
                            } label: {
                                Label("轉 Wi-Fi", systemImage: "wifi")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color.white.opacity(0.2))
                                    .foregroundColor(.white)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                            .help("啟用無線模式，完成後可拔除 USB 線")
                        }

                        Button {
                            vm.toggleMirroring(for: device)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: vm.isMirroring(device) ? "stop.fill" : "play.fill")
                                Text(vm.isMirroring(device) ? "停止投屏" : "開始控制手機")
                                    .fontWeight(.bold)
                            }
                            .font(.headline)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 11)
                            .background(vm.isMirroring(device) ? Color.red : Color.white)
                            .foregroundColor(vm.isMirroring(device) ? .white : Color(red: 0.06, green: 0.34, blue: 0.85))
                            .cornerRadius(12)
                            .shadow(color: Color.black.opacity(0.18), radius: 8, x: 0, y: 4)
                        }
                        .buttonStyle(.plain)
                        .disabled(!vm.toolPaths.isReady || !device.state.isReady)
                        .opacity((!vm.toolPaths.isReady || !device.state.isReady) ? 0.55 : 1)
                    }
                }
                .padding(24)
            } else {
                HStack(spacing: 18) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 18)
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 68, height: 68)
                        Image(systemName: "cable.connector.horizontal")
                            .font(.system(size: 30))
                            .foregroundColor(.white)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("等待連接 Android 手機")
                            .font(.title2.bold())
                            .foregroundColor(.white)
                        Text("插上 USB 傳輸線（需開啟「USB 偵錯」並切為傳輸檔案），或至左側「無線連線」透過 Wi-Fi 配對。")
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.88))
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            Task { await vm.restartADBAndRefresh() }
                        } label: {
                            Label("重啟 ADB", systemImage: "bolt.horizontal.circle")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.white.opacity(0.2))
                                .foregroundColor(.white)
                                .cornerRadius(10)
                        }
                        .buttonStyle(.plain)

                        Button {
                            Task { await vm.refreshDevices() }
                        } label: {
                            Label("掃描裝置", systemImage: "arrow.clockwise")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Color.white)
                                .foregroundColor(Color(red: 0.06, green: 0.34, blue: 0.85))
                                .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(24)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var remoteControlCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                HStack(spacing: 8) {
                    iconBadge("hand.tap.fill", color: .blue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("快捷遙控與擷取面板")
                            .font(.headline)
                        Text("投屏視窗內可直接滑鼠點擊、滾輪捲動、⌘C / ⌘V 複製貼上")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                HStack(spacing: 10) {
                    Button {
                        vm.openFolder("Pictures/AndroidCast")
                    } label: {
                        Label("截圖資料夾", systemImage: "photo.on.rectangle")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        vm.openFolder("Movies/AndroidCast")
                    } label: {
                        Label("錄影資料夾", systemImage: "film")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            let columns = [GridItem(.adaptive(minimum: 112), spacing: 12)]
            LazyVGrid(columns: columns, spacing: 12) {
                remoteButton("返回 Back", icon: "chevron.backward", tint: .blue) {
                    await vm.sendKey(4, label: "返回")
                }
                remoteButton("首頁 Home", icon: "house.fill", tint: .indigo) {
                    await vm.sendKey(3, label: "首頁")
                }
                remoteButton("多工切換", icon: "square.on.square", tint: .purple) {
                    await vm.sendKey(187, label: "多工切換")
                }
                remoteButton("音量 +", icon: "speaker.wave.3.fill", tint: .teal) {
                    await vm.sendKey(24, label: "音量增加")
                }
                remoteButton("音量 -", icon: "speaker.wave.1.fill", tint: .teal) {
                    await vm.sendKey(25, label: "音量減少")
                }
                remoteButton("靜音 Mute", icon: "speaker.slash.fill", tint: .orange) {
                    await vm.sendKey(164, label: "靜音")
                }
                remoteButton("電源 / 喚醒", icon: "power", tint: .red) {
                    await vm.sendKey(26, label: "電源鍵")
                }
                remoteButton("展開通知欄", icon: "bell.badge.fill", tint: .pink) {
                    await vm.expandNotifications()
                }
                remoteButton("螢幕截圖", icon: "camera.fill", tint: .green) {
                    await vm.takeScreenshot()
                }
                remoteButton("貼上剪貼簿", icon: "doc.on.clipboard.fill", tint: .cyan) {
                    await vm.sendMacClipboardToPhone()
                }
            }
        }
        .padding(20)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.primary.opacity(0.07), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 2)
    }

    private var quickOptionsCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                iconBadge("slider.horizontal.3", color: .teal)
                VStack(alignment: .leading, spacing: 2) {
                    Text("投屏快捷設定")
                        .font(.headline)
                    Text("調整後將於下次點擊「開始控制手機」生效")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(isOn: $vm.settings.enableAudio) {
                        Label("同步手機聲音到 Mac（Android 11+）", systemImage: "waveform")
                    }
                    Toggle(isOn: $vm.settings.autoSyncClipboard) {
                        Label("雙向剪貼簿同步（⌘C / ⌘V）", systemImage: "doc.on.doc")
                    }
                    Toggle(isOn: $vm.settings.recordVideo) {
                        Label("投屏時同步錄影（存為 MP4）", systemImage: "record.circle")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Toggle(isOn: $vm.settings.stayAwake) {
                        Label("保持手機螢幕常亮", systemImage: "sun.max")
                    }
                    Toggle(isOn: $vm.settings.turnScreenOff) {
                        Label("投屏時關閉手機螢幕（省電防偷窺）", systemImage: "moon.zzz")
                    }
                    Toggle(isOn: $vm.settings.alwaysOnTop) {
                        Label("投屏視窗保持最上層", systemImage: "pin")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            .onChange(of: vm.settings) { _ in
                vm.persistSettings()
            }
        }
        .padding(20)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(16)
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.primary.opacity(0.07), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 2)
    }

    private func iconBadge(_ name: String, color: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(color.opacity(0.15))
                .frame(width: 32, height: 32)
            Image(systemName: name)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(color)
        }
    }

    private func remoteButton(_ title: String, icon: String, tint: Color, action: @escaping () async -> Void) -> some View {
        let enabled = vm.selectedDevice?.state.isReady == true
        return Button {
            Task { await action() }
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(enabled ? 0.14 : 0.06))
                        .frame(width: 36, height: 36)
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(enabled ? tint : .secondary)
                }
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundColor(enabled ? .primary : .secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color(nsColor: .windowBackgroundColor).opacity(0.65))
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func batteryIcon(_ level: Int) -> String {
        switch level {
        case 80...100: return "battery.100"
        case 50..<80: return "battery.75"
        case 25..<50: return "battery.50"
        default: return "battery.25"
        }
    }
}
