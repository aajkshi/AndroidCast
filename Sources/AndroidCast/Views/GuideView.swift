import SwiftUI

struct GuideView: View {
    @ObservedObject var vm: AppViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header Banner
                HStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.08, green: 0.36, blue: 0.92), Color(red: 0.04, green: 0.68, blue: 0.66)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 56, height: 56)
                        Image(systemName: "wrench.and.screwdriver.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(vm.t("guide.title"))
                            .font(.title2.bold())
                        Text(vm.t("guide.sub"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }

                // Universal 4 Steps
                GroupBox {
                    VStack(alignment: .leading, spacing: 14) {
                        Label(vm.t("guide.universalTitle"), systemImage: "list.number")
                            .font(.headline)

                        stepRow(num: "1", title: vm.t("guide.dev"), detail: vm.t("guide.devBody"))
                        Divider()
                        stepRow(num: "2", title: vm.t("guide.debug"), detail: vm.t("guide.debugBody"))
                        Divider()
                        stepRow(num: "3", title: vm.t("guide.usb"), detail: vm.t("guide.usbBody"))
                        Divider()
                        stepRow(num: "4", title: vm.t("guide.allow"), detail: vm.t("guide.allowBody"))
                    }
                    .padding(10)
                }

                // Brand-Specific Important Tips
                GroupBox {
                    VStack(alignment: .leading, spacing: 14) {
                        Label(vm.t("guide.brandTitle"), systemImage: "exclamationmark.shield.fill")
                            .font(.headline)
                            .foregroundColor(.orange)

                        brandCard(
                            brand: "realme / OPPO / OnePlus",
                            tip: vm.t("guide.oppo")
                        )
                        brandCard(
                            brand: "Xiaomi / Redmi / POCO (MIUI / HyperOS)",
                            tip: vm.t("guide.mi")
                        )
                        brandCard(
                            brand: "Samsung / Google Pixel / Sony / ASUS",
                            tip: vm.t("guide.other", ["brands":"Samsung / Pixel / Sony / ASUS"])
                        )
                    }
                    .padding(10)
                }

                // Troubleshooting Quick Actions
                GroupBox {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Label(vm.t("guide.troubleTitle"), systemImage: "stethoscope")
                                .font(.headline)
                            Text(vm.t("guide.help"))
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        VStack(spacing: 8) {
                            Button {
                                Task { await vm.restartADBAndRefresh() }
                            } label: {
                                Label(vm.t("toolbar.restartADB"), systemImage: "bolt.horizontal.circle.fill")
                                    .frame(width: 140)
                            }
                            .buttonStyle(.borderedProminent)

                            Button {
                                vm.selectedTab = .wireless
                            } label: {
                                Label(vm.t("guide.qr"), systemImage: "qrcode")
                                    .frame(width: 140)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(10)
                }
            }
            .padding(24)
        }
    }

    private func stepRow(num: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 28, height: 28)
                Text(num)
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func brandCard(brand: String, tip: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(brand)
                .font(.subheadline.bold())
            Text(tip)
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .windowBackgroundColor))
        .cornerRadius(10)
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }
}
