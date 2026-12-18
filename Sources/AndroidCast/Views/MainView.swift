import SwiftUI

struct MainView: View {
    @ObservedObject var vm: AppViewModel

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 230, ideal: 252, max: 285)
        } detail: {
            VStack(spacing: 0) {
                if let banner = vm.statusBanner {
                    HStack(spacing: 10) {
                        Image(systemName: vm.statusIsError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                        Text(banner)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(2)
                        Spacer()
                        Button {
                            vm.statusBanner = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption.bold())
                        }
                        .buttonStyle(.plain)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(vm.statusIsError ? Color.red.opacity(0.92) : Color(red: 0.08, green: 0.45, blue: 0.90))
                }

                switch vm.selectedTab {
                case .mirror:
                    MirrorDashboardView(vm: vm)
                case .wireless:
                    WirelessConnectView(vm: vm)
                case .files:
                    FileTransferView(vm: vm)
                case .guide:
                    GuideView(vm: vm)
                case .settings:
                    SettingsView(vm: vm)
                }
            }
            .frame(minWidth: 680, minHeight: 560)
        }
        .toolbar {
            ToolbarItemGroup(placement: .automatic) {
                Menu {
                    ForEach(AppLanguage.allCases) { lang in
                        Button {
                            vm.setLanguage(lang)
                        } label: {
                            HStack {
                                Text(lang.displayName)
                                if vm.language == lang {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    Label(vm.language.displayName, systemImage: "globe")
                }
                .help(vm.t("settings.language"))

                Button {
                    Task { await vm.refreshDevices() }
                } label: {
                    Label(vm.t("toolbar.refresh"), systemImage: "arrow.clockwise")
                }

                Button {
                    Task { await vm.restartADBAndRefresh() }
                } label: {
                    Label(vm.t("toolbar.restartADB"), systemImage: "bolt.horizontal.circle")
                }

                Button {
                    vm.sendDiagnosticReportEmail()
                } label: {
                    Label(vm.t("toolbar.bugReport"), systemImage: "ant.fill")
                }

                if let device = vm.selectedDevice, device.state.isReady {
                    Button {
                        vm.toggleMirroring(for: device)
                    } label: {
                        Label(
                            vm.isMirroring(device) ? vm.t("toolbar.stop") : vm.t("toolbar.start"),
                            systemImage: vm.isMirroring(device) ? "stop.circle.fill" : "play.circle.fill"
                        )
                    }
                }
            }
        }
    }

    private var sidebarContent: some View {
        VStack(spacing: 0) {
            // Brand Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(
                            LinearGradient(
                                colors: [Color(red: 0.08, green: 0.42, blue: 0.96), Color(red: 0.04, green: 0.76, blue: 0.68)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 36, height: 36)
                    Image(systemName: "iphone.and.arrow.forward")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("AndroidCast")
                        .font(.headline.bold())
                    Text(vm.t("app.subtitle"))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Text("v1.4")
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.14))
                    .foregroundColor(.accentColor)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider()

            List {
                Section(vm.t("nav.section.menu")) {
                    ForEach(SidebarTab.allCases) { tab in
                        Button {
                            vm.selectedTab = tab
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: tab.iconName)
                                    .frame(width: 20)
                                    .foregroundColor(vm.selectedTab == tab ? .white : tabColor(tab))
                                Text(tabTitle(tab))
                                    .font(.subheadline.weight(vm.selectedTab == tab ? .semibold : .regular))
                                    .foregroundColor(vm.selectedTab == tab ? .white : .primary)
                                Spacer()
                                if tab == .settings && !vm.toolPaths.isReady {
                                    Circle()
                                        .fill(Color.orange)
                                        .frame(width: 8, height: 8)
                                }
                            }
                            .padding(.vertical, 6)
                            .padding(.horizontal, 10)
                            .background(
                                vm.selectedTab == tab
                                    ? LinearGradient(
                                        colors: [Color(red: 0.08, green: 0.42, blue: 0.96), Color(red: 0.06, green: 0.62, blue: 0.78)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                    : LinearGradient(colors: [.clear, .clear], startPoint: .leading, endPoint: .trailing)
                            )
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Section("\(vm.t("nav.section.devices")) (\(vm.devices.count))") {
                    if vm.devices.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "iphone.slash")
                                .foregroundColor(.secondary)
                            Text(vm.t("nav.noDevice"))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 4)
                    } else {
                        ForEach(vm.devices) { device in
                            Button {
                                vm.selectedDeviceID = device.id
                                vm.selectedTab = .mirror
                            } label: {
                                HStack(spacing: 8) {
                                    ZStack {
                                        Circle()
                                            .fill((device.state.isReady ? Color.green : Color.orange).opacity(0.16))
                                            .frame(width: 28, height: 28)
                                        Image(systemName: device.connectionType.iconName)
                                            .font(.caption.bold())
                                            .foregroundColor(device.state.isReady ? .green : .orange)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(device.displayName)
                                            .font(.subheadline.weight(.medium))
                                            .lineLimit(1)
                                        Text(vm.isMirroring(device) ? "● 投屏控制中" : device.state.displayText)
                                            .font(.caption2)
                                            .foregroundColor(vm.isMirroring(device) ? .green : .secondary)
                                    }
                                    Spacer()
                                    if device.connectionType == .wifi {
                                        Button {
                                            Task { await vm.disconnectWiFi(device) }
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .foregroundColor(.secondary)
                                        }
                                        .buttonStyle(.plain)
                                        .help("中斷無線連線")
                                    }
                                }
                                .padding(.vertical, 5)
                                .padding(.horizontal, 8)
                                .background(
                                    vm.selectedDevice?.id == device.id
                                        ? Color.accentColor.opacity(0.14)
                                        : Color.clear
                                )
                                .cornerRadius(8)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()

            // Author Credit Footer (clickable)
            Button {
                vm.selectedTab = .settings
            } label: {
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.08, green: 0.42, blue: 0.96), Color(red: 0.04, green: 0.76, blue: 0.68)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 30, height: 30)
                        Text("樂")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(vm.t("author.label"))
                            .font(.caption.bold())
                            .foregroundColor(.primary)
                        Text("aajkshi@gmail.com")
                            .font(.caption2.monospaced())
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color(nsColor: .controlBackgroundColor).opacity(0.7))
            }
            .buttonStyle(.plain)
            .help("查看關於作者與聯絡方式")
        }
    }

    private func tabTitle(_ tab: SidebarTab) -> String {
        switch tab {
        case .mirror: return vm.t("nav.mirror")
        case .wireless: return vm.t("nav.wireless")
        case .files: return vm.t("nav.files")
        case .guide: return vm.t("nav.guide")
        case .settings: return vm.t("nav.settings")
        }
    }

    private func tabColor(_ tab: SidebarTab) -> Color {
        switch tab {
        case .mirror: return .blue
        case .wireless: return .teal
        case .files: return .indigo
        case .guide: return .orange
        case .settings: return .gray
        }
    }
}
