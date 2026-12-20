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
                        Text(vm.t("wireless.title"))
                            .font(.title2.bold())
                        Text(vm.t("wireless.sub"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button {
                        Task { await vm.scanMDNSServices() }
                    } label: {
                        Label(vm.t("wireless.scanNearby"), systemImage: "dot.radiowaves.left.and.right")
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
                    Text(vm.t("wireless.qrTitle"))
                        .font(.headline)
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(vm.t("wireless.qrStep1"))
                    Text(vm.t("wireless.qrStep2"))
                    Text(vm.t("wireless.qrStep3"))
                }
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.92))

                HStack(spacing: 8) {
                    if vm.isQRWatching {
                        ProgressView()
                            .controlSize(.small)
                            .colorScheme(.dark)
                    }
                    Text(vm.qrStatusText.text(vm.language))
                        .font(.caption.weight(.medium))
                        .foregroundColor(.white.opacity(0.95))
                }
                .padding(.top, 4)

                Button {
                    vm.startQRPairingSession()
                } label: {
                    Label(vm.t("wireless.regenQR"), systemImage: "arrow.clockwise")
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
                Text(vm.t("wireless.os"))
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
                    Label(vm.t("wireless.nearbyTitle"), systemImage: "wifi.circle.fill")
                        .font(.headline)
                    Spacer()
                    if vm.isScanningMDNS {
                        ProgressView().controlSize(.small)
                    }
                }

                if connectable.isEmpty && pairable.isEmpty {
                    Text(vm.t("wireless.empty"))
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
                                Text(vm.t("wireless.ready", ["address":item.address]))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Button(vm.t("wireless.oneClickConnect")) {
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
                                Text(vm.t("wireless.pending", ["address":item.address]))
                                    .font(.body.weight(.medium))
                                Text(vm.t("wireless.hint"))
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            TextField(vm.t("wireless.code"), text: $vm.pairCode)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 110)
                            Button(vm.t("wireless.pair")) {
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
                    Label(vm.t("wireless.savedTitle"), systemImage: "star.fill")
                        .font(.headline)
                    Spacer()
                    Text(vm.t("wireless.count", ["count":String(vm.savedDevices.count)]))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if vm.savedDevices.isEmpty {
                    Text(vm.t("wireless.none"))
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
                            Button(vm.t("wireless.oneClickConnect")) {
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
        DisclosureGroup(vm.t("wireless.manualTitle")) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    TextField(vm.t("wireless.addr", ["example":"192.168.1.50:5555"]), text: $vm.connectAddress)
                        .textFieldStyle(.roundedBorder)
                    Button(vm.t("wireless.direct")) {
                        Task { await vm.connectWiFi() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!vm.toolPaths.isReady)
                }

                HStack {
                    TextField(vm.t("wireless.pairAddr", ["example":"192.168.1.50:37891"]), text: $vm.pairAddress)
                        .textFieldStyle(.roundedBorder)
                    TextField(vm.t("wireless.code"), text: $vm.pairCode)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 120)
                    Button(vm.t("wireless.manual")) {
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
