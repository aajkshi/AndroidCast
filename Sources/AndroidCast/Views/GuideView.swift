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
                        Text("如何開啟 Android「USB 偵錯 (USB Debugging)」")
                            .font(.title2.bold())
                        Text("第一次使用只需設定一次，約 30 秒就能完成！之後插線或掃 QR Code 就能直接控手機。")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }

                // Universal 4 Steps
                GroupBox {
                    VStack(alignment: .leading, spacing: 14) {
                        Label("通用 4 步驟（適用所有 Android 手機）", systemImage: "list.number")
                            .font(.headline)

                        stepRow(num: "1", title: "開啟「開發人員模式」", detail: "打開手機 設定 (Settings) → 關於手機 / 關於裝置 → 連續點擊「版本號碼 (Build Number)」7 次，直到出現「您已成為開發人員」（可能需要輸入解鎖密碼）。")
                        Divider()
                        stepRow(num: "2", title: "開啟「USB 偵錯」", detail: "回到 設定 → 系統 / 系統設定 / 其他設定 → 進入「開發人員選項 (Developer Options)」→ 打開「USB 偵錯 (USB Debugging)」。")
                        Divider()
                        stepRow(num: "3", title: "切換為「傳輸檔案」模式", detail: "用可傳輸資料的 USB 線接上電腦 → 從手機頂端往下滑開通知欄 → 點「透過 USB 充電中」→ 改成「傳輸檔案 / Android Auto」。")
                        Divider()
                        stepRow(num: "4", title: "在手機上按「允許」", detail: "手機螢幕會跳出「允許 USB 偵錯嗎？」→ 勾選「一律允許透過這台電腦進行」→ 點選「允許 (Allow)」，完成！")
                    }
                    .padding(10)
                }

                // Brand-Specific Important Tips
                GroupBox {
                    VStack(alignment: .leading, spacing: 14) {
                        Label("各品牌必開設定（沒開可能會滑鼠點不動！）", systemImage: "exclamationmark.shield.fill")
                            .font(.headline)
                            .foregroundColor(.orange)

                        brandCard(
                            brand: "realme / OPPO / OnePlus",
                            tip: "開發人員選項滑到最底部，務必打開「停用權限監控 (Disable Permission Monitoring)」，否則畫面看得到但滑鼠會無法點擊！"
                        )
                        brandCard(
                            brand: "小米 / 紅米 / POCO (MIUI / HyperOS)",
                            tip: "除了「USB 偵錯」，務必同時開啟下方的「USB 偵錯（安全設定）」與「透過 USB 安裝」，才能正常使用滑鼠與鍵盤控制。"
                        )
                        brandCard(
                            brand: "Samsung 三星 / Google Pixel / Sony / ASUS",
                            tip: "依照上方通用 4 步驟開啟即可！三星手機的「版本號碼」位於「關於手機 → 軟體資訊」內。"
                        )
                    }
                    .padding(10)
                }

                // Troubleshooting Quick Actions
                GroupBox {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("插上線還是沒反應？試試這 2 招", systemImage: "stethoscope")
                                .font(.headline)
                            Text("1. 確認使用的是「資料傳輸線」而非純充電線。\n2. 有時候瀏覽器（如 Chrome）會佔用 USB，點右側按鈕「重啟 ADB」就能立刻喚醒連線！")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        VStack(spacing: 8) {
                            Button {
                                Task { await vm.restartADBAndRefresh() }
                            } label: {
                                Label("一鍵重啟 ADB", systemImage: "bolt.horizontal.circle.fill")
                                    .frame(width: 140)
                            }
                            .buttonStyle(.borderedProminent)

                            Button {
                                vm.selectedTab = .wireless
                            } label: {
                                Label("改用 QR 無線連", systemImage: "qrcode")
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
