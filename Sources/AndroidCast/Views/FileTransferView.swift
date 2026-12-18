import SwiftUI
import UniformTypeIdentifiers

struct FileTransferView: View {
    @ObservedObject var vm: AppViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text(vm.t("files.title"))
                        .font(.title2.bold())
                    Spacer()
                    Button {
                        vm.openFolder("Downloads/AndroidCast")
                    } label: {
                        Label(vm.t("files.openDownloads"), systemImage: "folder")
                    }
                    .buttonStyle(.bordered)
                }

                // Drag & Drop Zone
                ZStack {
                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(
                            vm.isDropTargeted ? Color.accentColor : Color.secondary.opacity(0.4),
                            style: StrokeStyle(lineWidth: 2, dash: [8, 6])
                        )
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(vm.isDropTargeted ? Color.accentColor.opacity(0.1) : Color(nsColor: .controlBackgroundColor))
                        )

                    VStack(spacing: 10) {
                        Image(systemName: "arrow.up.doc.on.clipboard")
                            .font(.system(size: 32))
                            .foregroundColor(.accentColor)
                        Text(vm.t("files.dropTitle"))
                            .font(.headline)
                        Text(vm.t("files.dropSub"))
                            .font(.caption)
                            .foregroundColor(.secondary)

                        Button(vm.t("files.pickFiles")) {
                            pickFilesToPush()
                        }
                        .buttonStyle(.bordered)
                        .disabled(vm.selectedDevice?.state.isReady != true)
                    }
                    .padding(28)
                }
                .onDrop(of: [UTType.fileURL], isTargeted: $vm.isDropTargeted) { providers in
                    handleDrop(providers: providers)
                }

                // Remote Phone File Browser
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("瀏覽手機檔案（點一下即可下載到 Mac）", systemImage: "iphone")
                                .font(.headline)
                            Spacer()
                            Button("Download") {
                                Task { await vm.loadRemoteFiles(path: "/sdcard/Download") }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            Button("相簿 Camera") {
                                Task { await vm.loadRemoteFiles(path: "/sdcard/DCIM/Camera") }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)

                            Button {
                                Task { await vm.loadRemoteFiles() }
                            } label: {
                                Image(systemName: "arrow.clockwise")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        Text("目前路徑：\(vm.remotePath)")
                            .font(.caption.monospaced())
                            .foregroundColor(.secondary)

                        if vm.isLoadingFiles {
                            ProgressView("讀取手機檔案中...")
                                .padding(.vertical, 12)
                        } else if vm.remoteFiles.isEmpty {
                            Text("點選上方資料夾按鈕或重新整理以載入手機檔案。")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .padding(.vertical, 10)
                        } else {
                            ForEach(vm.remoteFiles.prefix(30)) { file in
                                HStack {
                                    Image(systemName: file.isDirectory ? "folder.fill" : "doc.fill")
                                        .foregroundColor(file.isDirectory ? .blue : .secondary)
                                    Text(file.name)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(file.sizeText)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Button(file.isDirectory ? "開啟" : "下載") {
                                        Task { await vm.pullRemoteFile(file) }
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                                .padding(.vertical, 2)
                                Divider()
                            }
                        }
                    }
                    .padding(6)
                }

                // Transfer History
                if !vm.transfers.isEmpty {
                    GroupBox("最近傳輸記錄") {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(vm.transfers.prefix(15)) { item in
                                HStack {
                                    Text(item.direction.rawValue)
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.accentColor.opacity(0.15))
                                        .cornerRadius(4)
                                    Text(item.fileName)
                                        .lineLimit(1)
                                    Spacer()
                                    switch item.status {
                                    case .inProgress:
                                        ProgressView().controlSize(.small)
                                    case .success(let msg):
                                        Text(msg).font(.caption).foregroundColor(.green)
                                    case .failed(let err):
                                        Text(err).font(.caption).foregroundColor(.red).lineLimit(1)
                                    }
                                }
                            }
                        }
                        .padding(6)
                    }
                }
            }
            .padding(24)
        }
        .onAppear {
            if vm.remoteFiles.isEmpty && vm.selectedDevice?.state.isReady == true {
                Task { await vm.loadRemoteFiles() }
            }
        }
    }

    private func pickFilesToPush() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        if panel.runModal() == .OK {
            Task { await vm.pushFiles(panel.urls) }
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        var collected: [URL] = []
        let group = DispatchGroup()

        for provider in providers {
            if provider.canLoadObject(ofClass: URL.self) {
                group.enter()
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    if let url {
                        collected.append(url)
                    }
                    group.leave()
                }
            }
        }

        group.notify(queue: .main) {
            if !collected.isEmpty {
                Task { await vm.pushFiles(collected) }
            }
        }
        return true
    }
}
