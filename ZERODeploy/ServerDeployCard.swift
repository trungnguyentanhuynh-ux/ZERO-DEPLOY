import SwiftUI
import UniformTypeIdentifiers

struct ServerDeployCard: View {
    @ObservedObject var vm: DeployViewModel
    @State private var showFileImporter = false

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.up.doc.fill")
                        .font(.system(size: 12))
                        .foregroundColor(ZeroTheme.cyan)
                    Text("ĐẨY FILE SERVER")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                }
                Spacer()
                if !vm.serverStagedFiles.isEmpty {
                    Button(action: { vm.clearServerStagedFiles() }) {
                        Text("Xóa hết")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(ZeroTheme.red)
                    }
                    .buttonStyle(.plain)
                }
            }

            Rectangle()
                .fill(ZeroTheme.hairline)
                .frame(height: 1)

            // 1. Chọn kho Server GitHub
            VStack(alignment: .leading, spacing: 6) {
                Text("Kho GitHub Server (Render tự deploy)")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)

                Menu {
                    ForEach(vm.repos) { repo in
                        Button(action: { vm.selectServerRepo(repo.fullName) }) {
                            Label(
                                "\(repo.fullName) (\(repo.defaultBranch))",
                                systemImage: repo.isPrivate ? "lock.fill" : "globe"
                            )
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "server.rack")
                            .font(.system(size: 12))
                            .foregroundColor(ZeroTheme.cyan)
                        Text(vm.serverSelectedRepo?.fullName ?? "Chạm chọn kho Server...")
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundColor(vm.serverSelectedRepo != nil ? ZeroTheme.textWhite : ZeroTheme.placeholder)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        if let br = vm.serverSelectedRepo?.defaultBranch {
                            Text(br)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(ZeroTheme.textMuted)
                        }
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 11))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 41)
                    .background(ZeroTheme.bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                }
            }

            // 2. Chọn file lẻ hoặc gói .zip
            Button(action: {
                ZeroHaptics.light()
                showFileImporter = true
            }) {
                HStack(spacing: 10) {
                    Image(systemName: "doc.badge.plus")
                        .font(.system(size: 17))
                        .foregroundColor(ZeroTheme.cyan)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.serverStagedFiles.isEmpty ? "Chọn file lẻ hoặc gói .zip" : "Thêm / thay file (\(vm.serverStagedFiles.count) tệp)")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                        Text("Hỗ trợ .py, .html, .json, .zip từ Tệp")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(ZeroTheme.textMuted)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(ZeroTheme.bgInput)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(ZeroScaleButtonStyle())
            .disabled(vm.isPushingServer)

            // Danh sách file đang chờ đẩy
            if !vm.serverStagedFiles.isEmpty {
                VStack(spacing: 6) {
                    ForEach(vm.serverStagedFiles.prefix(8)) { file in
                        HStack(spacing: 8) {
                            Image(systemName: "doc.text.fill")
                                .font(.system(size: 11.5))
                                .foregroundColor(ZeroTheme.cyan)
                            Text(file.relativePath)
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                .foregroundColor(ZeroTheme.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Text(file.sizeText)
                                .font(.system(size: 10.5, design: .monospaced))
                                .monospacedDigit()
                                .foregroundColor(ZeroTheme.textMuted)
                            Button(action: { vm.removeServerStagedFile(file) }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 13))
                                    .foregroundColor(ZeroTheme.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(ZeroTheme.bgOuter.opacity(0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    if vm.serverStagedFiles.count > 8 {
                        Text("+ \(vm.serverStagedFiles.count - 8) tệp khác...")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                }
            }

            // Thư mục đích + Lời nhắn Commit
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Thư mục")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(ZeroTheme.textMuted)
                    TextField("Gốc (/)", text: $vm.serverTargetPrefix)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .tint(ZeroTheme.cyan)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 9)
                        .frame(height: 36)
                        .background(ZeroTheme.bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                }
                .frame(width: 102)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Lời nhắn Commit")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(ZeroTheme.textMuted)
                    TextField("Deploy server update", text: $vm.serverCommitMessage)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .tint(ZeroTheme.cyan)
                        .padding(.horizontal, 9)
                        .frame(height: 36)
                        .background(ZeroTheme.bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                }
            }

            Toggle(isOn: $vm.serverReplaceAll) {
                Text("Thay sạch kho (xóa file cũ không chọn)")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
            }
            .tint(ZeroTheme.amber)
            .padding(.horizontal, 2)

            // Nút Đẩy Server
            Button(action: { vm.pushServerFiles() }) {
                HStack(spacing: 7) {
                    if vm.isPushingServer {
                        LiveSpinArc(color: ZeroTheme.green, size: 13)
                    } else {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 12.5))
                    }
                    Text(vm.isPushingServer ? "Đang đẩy lên GitHub..." : "Đẩy Server Ngay")
                        .font(.system(size: 13.5, weight: .bold, design: .monospaced))
                }
                .foregroundColor(ZeroTheme.green)
                .frame(maxWidth: .infinity)
                .frame(height: 43)
                .background(ZeroTheme.badgeGreenBg)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(ZeroTheme.green.opacity(0.5), lineWidth: 1))
            }
            .buttonStyle(ZeroScaleButtonStyle())
            .disabled(vm.isPushingServer)

            if vm.isPushingServer || vm.serverProgress > 0 {
                SmoothProgressBar(
                    progress: vm.serverProgress,
                    color: vm.serverProgress >= 1 ? ZeroTheme.green : ZeroTheme.cyan,
                    shimmering: vm.isPushingServer
                )
            }

            if !vm.serverLogs.isEmpty {
                DeployLogBox(logs: vm.serverLogs)
            }

            // Lối tắt gọn sang tab Render để xem tiến trình deploy / kéo khóa
            Button(action: {
                ZeroHaptics.selection()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                    vm.selectedTab = .render
                }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "bolt.horizontal.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(ZeroTheme.cyan)
                    Text("Mở tab Render để Ping / Restart / Copy Khóa")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(ZeroTheme.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(ZeroTheme.cyan)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 9)
                .background(ZeroTheme.bgOuter.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(ZeroTheme.borderInner.opacity(0.65), lineWidth: 1)
        )
        .sheet(isPresented: $showFileImporter) {
            ZeroDocumentPicker(
                contentTypes: [UTType.item, UTType.data],
                allowsMultipleSelection: true
            ) { urls in
                vm.importServerFiles(urls: urls)
            }
            .ignoresSafeArea()
        }
    }
}
