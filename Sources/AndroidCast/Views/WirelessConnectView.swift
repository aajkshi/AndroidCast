import CoreImage.CIFilterBuiltins
import SwiftUI

struct WirelessConnectView: View {
    @ObservedObject var vm: AppViewModel

    private let context = CIContext()
    private let qrFilter = CIFilter.qrCodeGenerator()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("超簡單無線連線 (Wi-Fi)")
                            .font(.title2.bold())
                        Text("免插線、免查 IP！手機與 Mac 連上同一個 Wi-Fi 就能掃碼或一鍵連線。")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button {
                        Task { await vm.scanMDNSServices() }
                    } label: {
                        Label("掃描附近手機", systemImage: "dot.radiowaves.left.and.right")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!vm.toolPaths.isReady || vm.isScanningMDNS)
                }

                // 1. QR Code Instant Pairing Card (Zero Typing!)
                qrCodeCard

                // 2. Nearby Wi-Fi Phones (Auto-discovered via mDNS)
                nearbyPhonesCard

                // 3. Saved Devices
                savedDevicesCard

                // 4. Manual Fallback (Collapsed/Compact)
                manualConnectCard
            }
            .padding(24)
        }
        .onAppear {
            if vm.qrSessionName.isEmpty {
                vm.startQRPairingSession()
            }
            Task { await vm.scanMDNSServices() }
        }
        .onDisappear {
            vm.stopQRPairingSession()
        }
    }

    private var qrCodeCard: some View {
        HStack(alignment: .center, spacing: 22) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.title2)
                        .foregroundColor(.white)
                    Text("掃描 QR Code 秒連（0 打字推薦）")
                        .font(.headline)
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("1. 手機打開 **設定 → 開發人員選項 → 無線偵錯**")
                    Text("2. 點選 **「使用 QR 圖碼配對裝置」**")
                    Text("3. 對準右側 QR Code 掃一下，系統會**自動配對並連線**！")
                }
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.92))

                HStack(spacing: 8) {
                    if vm.isQRWatching {
                        ProgressView()
                            .controlSize(.small)
                            .colorScheme(.dark)
                    }
                    Text(vm.qrStatusText)
                        .font(.caption.weight(.medium))
                        .foregroundColor(.white.opacity(0.95))
                }
                .padding(.top, 4)

                Button {
                    vm.startQRPairingSession()
                } label: {
                    Label("重新產生 QR Code", systemImage: "arrow.clockwise")
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.22))
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }

            Spacer()

            // Crisp White QR Code Box
            VStack(spacing: 6) {
                if let img = generateQRCode(from: vm.qrPayload) {
                    Image(nsImage: img)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 156, height: 156)
                } else {
                    ProgressView().frame(width: 156, height: 156)
                }
                Text("Android 11+ 原生支援")
                    .font(.caption2.bold())
                    .foregroundColor(.secondary)
            }
            .padding(12)
            .background(Color.white)
            .cornerRadius(14)
            .shadow(color: Color.black.opacity(0.2), radius: 10, x: 0, y: 4)
        }
        .padding(22)
        .background(
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.36, blue: 0.92), Color(red: 0.04, green: 0.68, blue: 0.66)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(18)
        .shadow(color: Color.blue.opacity(0.2), radius: 12, x: 0, y: 6)
    }

    private var nearbyPhonesCard: some View {
        let connectable = vm.mdnsServices.filter { $0.kind == .connect }
        let pairable = vm.mdnsServices.filter { $0.kind == .pairing }

        return GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("附近已開啟無線偵錯的手機（免查 IP / Port）", systemImage: "wifi.circle.fill")
                        .font(.headline)
                    Spacer()
                    if vm.isScanningMDNS {
                        ProgressView().controlSize(.small)
                    }
                }

                if connectable.isEmpty && pairable.isEmpty {
                    Text("目前尚未在同一個 Wi-Fi 下發現開啟「無線偵錯」的手機。請先開啟手機的「無線偵錯」開關，再點右上角「掃描附近手機」。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 6)
                } else {
                    ForEach(connectable) { item in
                        HStack {
                            Image(systemName: "iphone.radiowaves.left.and.right")
                                .foregroundColor(.green)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.serviceName)
                                    .font(.body.weight(.medium))
                                Text("可一鍵連線 · \(item.address)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("一鍵連線") {
                                Task { await vm.connectWiFi(address: item.address) }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.green)
                        }
                        .padding(.vertical, 4)
                        Divider()
                    }

                    ForEach(pairable) { item in
                        HStack {
                            Image(systemName: "key.fill")
                                .foregroundColor(.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("待配對裝置 (\(item.address))")
                                    .font(.body.weight(.medium))
                                Text("輸入手機畫面上的 6 位配對碼即可完成配對")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            TextField("6 位配對碼", text: $vm.pairCode)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 110)
                            Button("配對") {
                                vm.pairAddress = item.address
                                Task { await vm.pairWiFi() }
                            }
                            .buttonStyle(.borderedProminent)
                        }
                        .padding(.vertical, 4)
                        Divider()
                    }
                }
            }
            .padding(8)
        }
    }

    private var savedDevicesCard: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("已記住的常用裝置", systemImage: "star.fill")
                        .font(.headline)
                    Spacer()
                    Text("共 \(vm.savedDevices.count) 台")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if vm.savedDevices.isEmpty {
                    Text("尚無記錄。成功透過 Wi-Fi 連線後會自動記住裝置，下次可直接一鍵重連。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 6)
                } else {
                    ForEach(vm.savedDevices) { saved in
                        HStack {
                            Image(systemName: "wifi")
                                .foregroundColor(.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(saved.name)
                                    .font(.body.weight(.medium))
                                Text(saved.address)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("一鍵連線") {
                                Task { await vm.connectWiFi(address: saved.address) }
                            }
                            .buttonStyle(.bordered)
                            Button(role: .destructive) {
                                vm.removeSavedDevice(saved)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 4)
                        Divider()
                    }
                }
            }
            .padding(8)
        }
    }

    private var manualConnectCard: some View {
        DisclosureGroup("進階：手動輸入 IP 與配對碼") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    TextField("連線 IP:Port（例如 192.168.1.50:5555）", text: $vm.connectAddress)
                        .textFieldStyle(.roundedBorder)
                    Button("直接連線") {
                        Task { await vm.connectWiFi() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!vm.toolPaths.isReady)
                }

                HStack {
                    TextField("配對 IP:Port（例 192.168.1.50:37891）", text: $vm.pairAddress)
                        .textFieldStyle(.roundedBorder)
                    TextField("6 位配對碼", text: $vm.pairCode)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 120)
                    Button("手動配對") {
                        Task { await vm.pairWiFi() }
                    }
                    .buttonStyle(.bordered)
                    .disabled(!vm.toolPaths.isReady)
                }
            }
            .padding(.top, 10)
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }

    private func generateQRCode(from string: String) -> NSImage? {
        qrFilter.message = Data(string.utf8)
        qrFilter.correctionLevel = "M"
        guard let outputImage = qrFilter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: 240, height: 240))
    }
}
