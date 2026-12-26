import SwiftUI
import UniformTypeIdentifiers

private enum ActiveIOSSheet: Identifiable {
    case pickZip
    case shareFile(URL)
    case viewFullLog
    case runsHistory

    var id: String {
        switch self {
        case .pickZip:           return "pick_zip"
        case .shareFile(let u):  return "share_\(u.lastPathComponent)"
        case .viewFullLog:       return "view_full_log"
        case .runsHistory:       return "runs_history"
        }
    }
}

struct IOSBuilderCard: View {
    @ObservedObject var vm: DeployViewModel
    @State private var activeSheet: ActiveIOSSheet? = nil
    @State private var confirmCancelRemote: Bool = false
    @State private var confirmMakeIOSRepoPublic: Bool = false

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "hammer.fill")
                        .font(.system(size: 12))
                        .foregroundColor(ZeroTheme.cyan)
                    Text("ĐÚC FILE .IPA TỰ ĐỘNG")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                }
                Spacer()
                if vm.isBuildingIPA {
                    Text("\(vm.iosElapsedSec)s")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundColor(ZeroTheme.amber)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(ZeroTheme.badgeAmberBg)
                        .clipShape(Capsule())
                }
            }

            Rectangle()
                .fill(ZeroTheme.hairline)
                .frame(height: 1)

            // 1. Chọn kho GitHub iOS đích
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Kho GitHub đúc iOS")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textMuted)
                    Spacer()
                    Button(action: { vm.loadRepos() }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("Làm mới")
                                .font(.system(size: 11, design: .monospaced))
                        }
                        .foregroundColor(ZeroTheme.cyan)
                    }
                    .buttonStyle(.plain)
                }

                Menu {
                    ForEach(vm.repos) { repo in
                        Button(action: { vm.selectIOSRepo(repo.fullName) }) {
                            Label(
                                "\(repo.fullName) (\(repo.defaultBranch))",
                                systemImage: repo.isPrivate ? "lock.fill" : "globe"
                            )
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: vm.iosSelectedRepo?.isPrivate == true ? "lock.fill" : "shippingbox.fill")
                            .font(.system(size: 12))
                            .foregroundColor(ZeroTheme.cyan)
                        Text(vm.iosSelectedRepo?.fullName ?? "Chạm chọn kho GitHub...")
                            .font(.system(size: 13, weight: .medium, design: .monospaced))
                            .foregroundColor(vm.iosSelectedRepo != nil ? ZeroTheme.textWhite : ZeroTheme.placeholder)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        if let br = vm.iosSelectedRepo?.defaultBranch {
                            Text(br)
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(ZeroTheme.textMuted)
                        }
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 11))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 42)
                    .background(ZeroTheme.bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(ZeroTheme.hairline, lineWidth: 1)
                    )
                }

                if let repo = vm.iosSelectedRepo {
                    HStack(spacing: 6) {
                        Image(systemName: repo.isPrivate ? "lock.fill" : "globe")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(repo.isPrivate ? ZeroTheme.amber : ZeroTheme.green)
                        Text(repo.isPrivate ? "Private · Tính x10 phút Mac" : "Public · Đúc miễn phí không giới hạn")
                            .font(.system(size: 10.2, design: .monospaced))
                            .foregroundColor(repo.isPrivate ? ZeroTheme.textMuted : ZeroTheme.green)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer(minLength: 4)
                        if confirmMakeIOSRepoPublic && repo.isPrivate {
                            Button(action: {
                                confirmMakeIOSRepoPublic = false
                                vm.toggleRepoVisibility(repo)
                            }) {
                                Text("Bật thật")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(ZeroTheme.green)
                                    .padding(.horizontal, 8)
                                    .frame(height: 24)
                                    .background(ZeroTheme.badgeGreenBg)
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            Button(action: { confirmMakeIOSRepoPublic = false }) {
                                Text("Hủy")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(ZeroTheme.textMuted)
                                    .padding(.horizontal, 6)
                                    .frame(height: 24)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button(action: {
                                if repo.isPrivate {
                                    ZeroHaptics.light()
                                    confirmMakeIOSRepoPublic = true
                                } else {
                                    vm.toggleRepoVisibility(repo)
                                }
                            }) {
                                Group {
                                    if vm.togglingVisibilityRepoId == repo.id {
                                        LiveSpinArc(color: ZeroTheme.cyan, size: 10)
                                    } else {
                                        Text(repo.isPrivate ? "Đổi Public" : "Khóa Private")
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    }
                                }
                                .foregroundColor(repo.isPrivate ? ZeroTheme.green : ZeroTheme.amber)
                                .padding(.horizontal, 8)
                                .frame(height: 24)
                                .background(repo.isPrivate ? ZeroTheme.badgeGreenBg : ZeroTheme.badgeAmberBg)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(vm.togglingVisibilityRepoId != nil)
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 2)
                }
            }

            // 2. Chọn gói .zip mã nguồn từ Tệp (asCopy: true — đọc mượt cả a-Shell & iCloud)
            Button(action: {
                ZeroHaptics.light()
                activeSheet = .pickZip
            }) {
                HStack(spacing: 10) {
                    Image(systemName: vm.iosStagedFiles.isEmpty ? "doc.zipper" : "checkmark.seal.fill")
                        .font(.system(size: 18))
                        .foregroundColor(vm.iosStagedFiles.isEmpty ? ZeroTheme.cyan : ZeroTheme.green)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(vm.iosStagedFiles.isEmpty ? "Chọn gói .zip mã nguồn iOS" : vm.iosZipName)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(vm.iosStagedFiles.isEmpty
                             ? "Chạm để mở Tệp · Hỗ trợ a-Shell / iCloud"
                             : "\(vm.iosStagedFiles.count) tệp · \(ByteFormatter.format(vm.iosZipSize)) · Chạm đổi gói")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                    Spacer()
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 14))
                        .foregroundColor(ZeroTheme.cyan)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(ZeroTheme.bgInput)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(vm.iosStagedFiles.isEmpty ? ZeroTheme.cyan.opacity(0.35) : ZeroTheme.green.opacity(0.45), lineWidth: 1)
                )
            }
            .buttonStyle(ZeroScaleButtonStyle())
            .disabled(vm.isBuildingIPA)

            // Chọn nhanh các file .zip đặt sẵn trong thư mục Tệp -> ZERO DEPLOY (nếu có)
            if !vm.localInboxZips.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Có sẵn trong thư mục ZERO DEPLOY")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                        Spacer()
                        Button(action: { vm.scanLocalInboxZips() }) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 10.5))
                                .foregroundColor(ZeroTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(vm.localInboxZips.prefix(6), id: \.path) { zipURL in
                                let isLoaded = vm.iosZipName == zipURL.lastPathComponent && !vm.iosStagedFiles.isEmpty
                                Button(action: {
                                    vm.importIOSZip(url: zipURL)
                                }) {
                                    HStack(spacing: 5) {
                                        Image(systemName: isLoaded ? "checkmark.circle.fill" : "doc.zipper")
                                            .font(.system(size: 11))
                                            .foregroundColor(isLoaded ? ZeroTheme.green : ZeroTheme.cyan)
                                        Text(zipURL.lastPathComponent)
                                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                                            .foregroundColor(ZeroTheme.textPrimary)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 6)
                                    .background(isLoaded ? ZeroTheme.badgeGreenBg : ZeroTheme.bgOuter)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(isLoaded ? ZeroTheme.green.opacity(0.5) : ZeroTheme.hairline, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .disabled(vm.isBuildingIPA)
                            }
                        }
                    }
                }
            }

            // Tùy chọn đẩy & tự bắt log lỗi
            VStack(spacing: 8) {
                Toggle(isOn: $vm.iosReplaceAll) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Thay sạch nhánh khi đẩy")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(ZeroTheme.textPrimary)
                        Text("Xóa file thừa cũ, chỉ giữ đúng tệp trong gói .zip")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                }
                .tint(ZeroTheme.cyan)

                Toggle(isOn: $vm.iosTurboBuildEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bơm Đúc Siêu Tốc (Turbo)")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(ZeroTheme.textPrimary)
                        Text("Tự bật singlefile · -Onone · đa nhân · đẩy 6 luồng")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                }
                .tint(ZeroTheme.green)

                Toggle(isOn: $vm.autoFetchLogsOnFailure) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tự tải & lọc log khi đúc lỗi")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundColor(ZeroTheme.textPrimary)
                        Text("Tự lưu logs.zip + trích sẵn dòng error để Copy")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                }
                .tint(ZeroTheme.amber)
            }
            .padding(.horizontal, 4)

            // 3. Nút Đẩy & Đúc IPA + Tiện ích Tải Log / Lịch Sử
            VStack(spacing: 8) {
                HStack(spacing: 9) {
                    if vm.isBuildingIPA {
                        Button(action: {
                            confirmCancelRemote = false
                            vm.cancelIOSBuild()
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "stop.fill").font(.system(size: 11))
                                Text("Dừng Theo Dõi").font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            }
                            .foregroundColor(ZeroTheme.amber)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(ZeroTheme.badgeAmberBg)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(ZeroTheme.amber.opacity(0.5), lineWidth: 1))
                        }
                        .buttonStyle(ZeroScaleButtonStyle())

                        Button(action: {
                            if confirmCancelRemote {
                                confirmCancelRemote = false
                                vm.cancelRemoteRunOnGitHub()
                            } else {
                                ZeroHaptics.medium()
                                confirmCancelRemote = true
                            }
                        }) {
                            VStack(spacing: 2) {
                                Image(systemName: "xmark.octagon.fill").font(.system(size: 12.5))
                                Text(confirmCancelRemote ? "Hủy thật?" : "Hủy Cloud")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            }
                            .foregroundColor(ZeroTheme.red)
                            .frame(width: 78, height: 44)
                            .background(ZeroTheme.badgeRedBg)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(ZeroTheme.red.opacity(0.6), lineWidth: 1))
                        }
                        .buttonStyle(ZeroScaleButtonStyle())
                    } else {
                        Button(action: { vm.startIOSBuild() }) {
                            HStack(spacing: 7) {
                                Image(systemName: "bolt.fill").font(.system(size: 12.5))
                                Text("Đẩy & Đúc IPA Ngay").font(.system(size: 13.5, weight: .bold, design: .monospaced))
                            }
                            .foregroundColor(ZeroTheme.green)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(ZeroTheme.badgeGreenBg)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(ZeroTheme.green.opacity(0.5), lineWidth: 1))
                        }
                        .buttonStyle(ZeroScaleButtonStyle())

                        Button(action: { vm.fetchLatestIPAFromActions() }) {
                            VStack(spacing: 2) {
                                Image(systemName: "icloud.and.arrow.down").font(.system(size: 13.5, weight: .semibold))
                                Text("Tải IPA").font(.system(size: 10, weight: .semibold, design: .monospaced))
                            }
                            .foregroundColor(ZeroTheme.cyan)
                            .frame(width: 68, height: 44)
                            .background(ZeroTheme.bgBtnPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.45), lineWidth: 1))
                        }
                        .buttonStyle(ZeroScaleButtonStyle())
                    }
                }

                // Thanh tiện ích 1 chạm: Tải Log Actions + Lịch Sử Phiên
                HStack(spacing: 8) {
                    Button(action: { vm.fetchActionLogs(forRunId: nil) }) {
                        HStack(spacing: 5) {
                            if vm.isFetchingActionLogs {
                                LiveSpinArc(color: ZeroTheme.amber, size: 11)
                            } else {
                                Image(systemName: "doc.text.magnifyingglass").font(.system(size: 11, weight: .semibold))
                            }
                            Text(vm.isFetchingActionLogs ? "Đang tải log..." : "Tải Log Gần Nhất")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .lineLimit(1)
                        }
                        .foregroundColor(ZeroTheme.amber)
                        .frame(maxWidth: .infinity).frame(height: 34)
                        .background(ZeroTheme.badgeAmberBg.opacity(0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.amber.opacity(0.45), lineWidth: 1))
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                    .disabled(vm.isFetchingActionLogs)

                    Button(action: {
                        ZeroHaptics.light()
                        activeSheet = .runsHistory
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: "clock.arrow.circlepath").font(.system(size: 11, weight: .semibold))
                            Text("Lịch Sử Phiên")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .lineLimit(1)
                        }
                        .foregroundColor(ZeroTheme.textPrimary)
                        .frame(maxWidth: .infinity).frame(height: 34)
                        .background(ZeroTheme.bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                }

                // Nút 1 chạm xuất toàn bộ mã nguồn .zip -> .txt gửi AI
                Button(action: {
                    ZeroHaptics.light()
                    vm.openSourceExporterFromCurrentIOSZip()
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(vm.iosStagedFiles.isEmpty
                             ? "Xuất Toàn Bộ Mã Nguồn (.zip → .txt)"
                             : "Xuất .txt từ \(vm.iosZipName)")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .foregroundColor(ZeroTheme.cyan)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(ZeroTheme.badgeCyanBg)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(ZeroTheme.cyan.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(ZeroScaleButtonStyle())
            }

            // 4. Tiến trình & Log trực tiếp
            if vm.isBuildingIPA || vm.iosProgress > 0 || !vm.iosLogs.isEmpty {
                VStack(spacing: 8) {
                    HStack {
                        HStack(spacing: 6) {
                            if vm.isBuildingIPA {
                                LiveSpinArc(color: ZeroTheme.cyan, size: 11)
                            }
                            Text(vm.iosStatusLabel)
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .foregroundColor(vm.iosProgress >= 1 ? ZeroTheme.green : ZeroTheme.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        Spacer()
                        Text("\(Int(round(vm.iosProgress * 100)))%")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .monospacedDigit()
                            .foregroundColor(vm.iosProgress >= 1 ? ZeroTheme.green : ZeroTheme.cyan)
                    }

                    SmoothProgressBar(
                        progress: vm.iosProgress,
                        color: vm.iosProgress >= 1 ? ZeroTheme.green : ZeroTheme.cyan,
                        shimmering: vm.isBuildingIPA
                    )

                    if !vm.iosLogs.isEmpty {
                        DeployLogBox(logs: vm.iosLogs)
                    }
                }
            }

            // 4B. Thẻ Chẩn Đoán Lỗi & File Logs Actions (Tự tải khi đúc lỗi hoặc bấm Tải Log)
            if vm.latestActionLogsZipURL != nil || !vm.extractedErrorLines.isEmpty {
                actionLogDiagnosticCard
            }

            // 5. Thẻ IPA sẵn sàng chia sẻ sang ESign / SideStore / AltStore / TrollStore
            if let ipaURL = vm.builtIPAURL {
                VStack(spacing: 9) {
                    HStack(spacing: 8) {
                        Image(systemName: "app.badge.checkmark.fill")
                            .font(.system(size: 18))
                            .foregroundColor(ZeroTheme.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ipaURL.lastPathComponent)
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundColor(ZeroTheme.textWhite)
                                .lineLimit(1)
                            Text("Đã lưu sẵn trong Tệp · \(ByteFormatter.format(vm.builtIPASize))")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(ZeroTheme.textMuted)
                        }
                        Spacer()
                    }

                    Button(action: {
                        ZeroHaptics.light()
                        activeSheet = .shareFile(ipaURL)
                    }) {
                        HStack(spacing: 7) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 13, weight: .bold))
                            Text("Cài / Chia Sẻ sang ESign · SideStore")
                                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .foregroundColor(ZeroTheme.textWhite)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(ZeroTheme.bgBtnPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(ZeroTheme.cyan.opacity(0.6), lineWidth: 1)
                        )
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                }
                .padding(12)
                .background(ZeroTheme.badgeGreenBg.opacity(0.45))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(ZeroTheme.green.opacity(0.45), lineWidth: 1)
                )
            }
        }
        .padding(14)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(ZeroTheme.borderInner.opacity(0.65), lineWidth: 1)
        )
        .onAppear {
            vm.scanLocalInboxZips()
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .pickZip:
                ZeroDocumentPicker(
                    contentTypes: [UTType.zip, UTType.archive, UTType.data],
                    allowsMultipleSelection: false
                ) { urls in
                    if let first = urls.first {
                        vm.importIOSZip(url: first)
                    }
                }
                .ignoresSafeArea()
            case .shareFile(let url):
                ShareSheet(items: [url])
            case .viewFullLog:
                ActionLogViewerSheet(vm: vm) { url in
                    activeSheet = .shareFile(url)
                }
            case .runsHistory:
                ActionRunsHistorySheet(vm: vm)
            }
        }
    }

    private var actionLogDiagnosticCard: some View {
        let hasErrors = vm.extractedErrorCount > 0
        let accent: Color = hasErrors ? ZeroTheme.red : ZeroTheme.amber
        let bgTint: Color = hasErrors ? ZeroTheme.badgeRedBg.opacity(0.45) : ZeroTheme.badgeAmberBg.opacity(0.45)

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: hasErrors ? "exclamationmark.triangle.fill" : "doc.text.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text(hasErrors
                         ? "PHÁT HIỆN \(vm.extractedErrorCount) LỖI · #\(vm.latestActionRunId ?? 0)"
                         : "LOG PHIÊN #\(vm.latestActionRunId ?? 0)")
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .lineLimit(1)
                    if let zURL = vm.latestActionLogsZipURL {
                        Text("\(zURL.lastPathComponent) · \(ByteFormatter.format(vm.latestActionLogsZipSize))")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                Spacer()
                Button(action: { vm.clearActionLogsCard() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(ZeroTheme.textMuted)
                }
                .buttonStyle(.plain)
            }

            if !vm.extractedErrorLines.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(vm.extractedErrorLines.prefix(6).enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.system(size: 10.2, design: .monospaced))
                            .foregroundColor(line.lowercased().contains("error") ? ZeroTheme.red : ZeroTheme.textPrimary)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if vm.extractedErrorLines.count > 6 {
                        Text("... còn \(vm.extractedErrorLines.count - 6) dòng nữa — bấm 'Xem Full'")
                            .font(.system(size: 9.8, design: .monospaced))
                            .foregroundColor(ZeroTheme.amber)
                    }
                }
                .padding(9)
                .background(ZeroTheme.bgOuter.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
            }

            HStack(spacing: 7) {
                Button(action: { vm.copyExtractedErrorSummary() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.doc.fill").font(.system(size: 10.5))
                        Text("Copy Lỗi").font(.system(size: 10.8, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.green)
                    .frame(maxWidth: .infinity).frame(height: 34)
                    .background(ZeroTheme.badgeGreenBg)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.green.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(ZeroScaleButtonStyle())

                Button(action: {
                    ZeroHaptics.light()
                    activeSheet = .viewFullLog
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "eye.fill").font(.system(size: 10.5))
                        Text("Xem Full").font(.system(size: 10.8, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.cyan)
                    .frame(maxWidth: .infinity).frame(height: 34)
                    .background(ZeroTheme.bgBtnPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(ZeroScaleButtonStyle())

                if let zipURL = vm.latestActionLogsZipURL {
                    Button(action: {
                        ZeroHaptics.light()
                        activeSheet = .shareFile(zipURL)
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "square.and.arrow.up").font(.system(size: 10.5))
                            Text("Gửi .zip").font(.system(size: 10.8, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(ZeroTheme.amber)
                        .frame(maxWidth: .infinity).frame(height: 34)
                        .background(ZeroTheme.badgeAmberBg)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.amber.opacity(0.5), lineWidth: 1))
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                }
            }

            if let rid = vm.latestActionRunId, !vm.isBuildingIPA {
                Button(action: { vm.rerunWorkflowRun(runId: rid) }) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.clockwise").font(.system(size: 10.5, weight: .bold))
                        Text("Đúc Lại Phiên #\(rid) (Không cần đẩy lại .zip)")
                            .font(.system(size: 10.8, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                    .foregroundColor(ZeroTheme.textPrimary)
                    .frame(maxWidth: .infinity).frame(height: 33)
                    .background(ZeroTheme.bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                }
                .buttonStyle(ZeroScaleButtonStyle())
            }
        }
        .padding(11)
        .background(bgTint)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(accent.opacity(0.55), lineWidth: 1)
        )
    }
}

struct DeployLogBox: View {
    let logs: [DeployLogLine]

    var body: some View {
        let visible = Array(logs.suffix(6))
        VStack(alignment: .leading, spacing: 4) {
            ForEach(visible) { line in
                HStack(alignment: .top, spacing: 6) {
                    Text(line.time)
                        .font(.system(size: 10.5, design: .monospaced))
                        .monospacedDigit()
                        .foregroundColor(ZeroTheme.textMuted)
                    Text(line.text)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(colorFor(line.level))
                        .lineLimit(2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(ZeroTheme.bgInput)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(ZeroTheme.hairline, lineWidth: 1)
        )
    }

    private func colorFor(_ level: DeployLogLevel) -> Color {
        switch level {
        case .info:  return ZeroTheme.textPrimary
        case .ok:    return ZeroTheme.green
        case .warn:  return ZeroTheme.amber
        case .error: return ZeroTheme.red
        }
    }
}
