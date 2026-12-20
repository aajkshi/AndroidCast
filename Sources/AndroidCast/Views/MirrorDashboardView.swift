import SwiftUI

struct MirrorDashboardView: View {
    @ObservedObject var vm: AppViewModel

    private let brandGradient = LinearGradient(
        colors: [
            Color(red: 0.13, green: 0.22, blue: 0.63),
            Color(red: 0.27, green: 0.18, blue: 0.73)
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
                Text(vm.t("tools.missing", ["tools":"ADB / scrcpy"]))
                    .font(.headline)
                Text(vm.t("tools.mac"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Button(vm.t("tools.check")) {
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
                                Text(vm.isMirroring(device) ? vm.t("hero.mirroring") : vm.t(device.state.displayKey))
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
                                Label(vm.t("hero.switchWifi"), systemImage: "wifi")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Color.white.opacity(0.2))
                                    .foregroundColor(.white)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(.plain)
                            .help(vm.t("state.wifiTip"))
                        }

                        Button {
                            vm.toggleMirroring(for: device)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: vm.isMirroring(device) ? "stop.fill" : "play.fill")
                                Text(vm.isMirroring(device) ? vm.t("hero.stopMirror") : vm.t("hero.startControl"))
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
                        Text(vm.t("hero.waitingTitle"))
                            .font(.title2.bold())
                            .foregroundColor(.white)
                        Text(vm.t("hero.waitingSub"))
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.88))
                    }

                    Spacer()

                    HStack(spacing: 8) {
                        Button {
                            Task { await vm.restartADBAndRefresh() }
                        } label: {
                            Label(vm.t("toolbar.restartADB"), systemImage: "bolt.horizontal.circle")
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
                            Label(vm.t("hero.scanDevices"), systemImage: "arrow.clockwise")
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
                        Text(vm.t("remote.title"))
                            .font(.headline)
                        Text(vm.t("remote.sub"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer()
                HStack(spacing: 10) {
                    Button {
                        vm.openFolder("Pictures/AndroidCast")
                    } label: {
                        Label(vm.t("remote.shotsFolder"), systemImage: "photo.on.rectangle")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        vm.openFolder("Movies/AndroidCast")
                    } label: {
                        Label(vm.t("remote.videosFolder"), systemImage: "film")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            let columns = [GridItem(.adaptive(minimum: 112), spacing: 12)]
            LazyVGrid(columns: columns, spacing: 12) {
                remoteButton(vm.t("remote.back"), icon: "chevron.backward", tint: .blue) {
                    await vm.sendKey(4, label: "remote.back")
                }
                remoteButton(vm.t("remote.home"), icon: "house.fill", tint: .indigo) {
                    await vm.sendKey(3, label: "remote.home")
                }
                remoteButton(vm.t("remote.recents"), icon: "square.on.square", tint: .purple) {
                    await vm.sendKey(187, label: "remote.recents")
                }
                remoteButton(vm.t("remote.volUp"), icon: "speaker.wave.3.fill", tint: .teal) {
                    await vm.sendKey(24, label: "remote.volUp")
                }
                remoteButton(vm.t("remote.volDown"), icon: "speaker.wave.1.fill", tint: .teal) {
                    await vm.sendKey(25, label: "remote.volDown")
                }
                remoteButton(vm.t("remote.mute"), icon: "speaker.slash.fill", tint: .orange) {
                    await vm.sendKey(164, label: "remote.mute")
                }
                remoteButton(vm.t("remote.power"), icon: "power", tint: .red) {
                    await vm.sendKey(26, label: "remote.power")
                }
                remoteButton(vm.t("remote.notify"), icon: "bell.badge.fill", tint: .pink) {
                    await vm.expandNotifications()
                }
                remoteButton(vm.t("remote.screenshot"), icon: "camera.fill", tint: .green) {
                    await vm.takeScreenshot()
                }
                remoteButton(vm.t("remote.pasteClip"), icon: "doc.on.clipboard.fill", tint: .cyan) {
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
                    Text(vm.t("options.title"))
                        .font(.headline)
                    Text(vm.t("options.sub"))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(isOn: $vm.settings.enableAudio) {
                        Label(vm.t("options.audio"), systemImage: "waveform")
                    }
                    Toggle(isOn: $vm.settings.autoSyncClipboard) {
                        Label(vm.t("options.clipboard"), systemImage: "doc.on.doc")
                    }
                    Toggle(isOn: $vm.settings.recordVideo) {
                        Label(vm.t("options.record"), systemImage: "record.circle")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Toggle(isOn: $vm.settings.stayAwake) {
                        Label(vm.t("options.stayAwake"), systemImage: "sun.max")
                    }
                    Toggle(isOn: $vm.settings.turnScreenOff) {
                        Label(vm.t("options.screenOff"), systemImage: "moon.zzz")
                    }
                    Toggle(isOn: $vm.settings.alwaysOnTop) {
                        Label(vm.t("options.alwaysOnTop"), systemImage: "pin")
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
                    .lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
            .padding(.vertical, 12)
            .background(Color(nsColor: .controlBackgroundColor))
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(tint.opacity(enabled ? 0.26 : 0.08), lineWidth: 1))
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
