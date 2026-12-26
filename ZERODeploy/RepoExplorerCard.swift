import SwiftUI

struct RepoExplorerCard: View {
    @ObservedObject var vm: DeployViewModel

    @State private var searchText = ""
    @State private var showCreateRepo = false
    @State private var newRepoName = ""
    @State private var newRepoPrivate = true
    @State private var confirmDeleteFile: GitHubContentItem? = nil
    @State private var showFileTrash = false
    @State private var confirmMakePublicRepo: GitHubRepo? = nil

    private var filteredRepos: [GitHubRepo] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return vm.repos }
        return vm.repos.filter { $0.fullName.lowercased().contains(q) }
    }

    var body: some View {
        VStack(spacing: 12) {
            if let activeRepo = vm.explorerRepo {
                fileBrowserView(repo: activeRepo)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .move(edge: .trailing)),
                        removal: .opacity
                    ))
            } else {
                repoListView
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .move(edge: .leading)),
                        removal: .opacity
                    ))
            }
        }
        .padding(14)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(ZeroTheme.borderInner.opacity(0.65), lineWidth: 1)
        )
        .sheet(item: $vm.pendingExplorerShare) { item in
            ShareSheet(items: [item.url])
        }
    }

    // MARK: - Danh sách Kho / Thư viện GitHub

    private var repoListView: some View {
        VStack(spacing: 11) {
            HStack {
                Text("THƯ VIỆN GITHUB (\(vm.repos.count))")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(ZeroTheme.cyan)
                Spacer()
                SafeDeleteLockButton(locked: vm.safeDeleteLockEnabled) {
                    vm.toggleSafeDeleteLock()
                }
                Button(action: {
                    ZeroHaptics.light()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                        showCreateRepo.toggle()
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: showCreateRepo ? "xmark" : "plus")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(showCreateRepo ? "Đóng" : "Tạo kho")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.green)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(ZeroTheme.badgeGreenBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            if showCreateRepo {
                VStack(spacing: 9) {
                    TextField("Tên kho mới (vd: admin-core)...", text: $newRepoName)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .tint(ZeroTheme.cyan)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 10)
                        .frame(height: 40)
                        .background(ZeroTheme.bgInputActive)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                    Toggle(isOn: $newRepoPrivate) {
                        Text("Kho Riêng Tư (Private)")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(ZeroTheme.textPrimary)
                    }
                    .tint(ZeroTheme.cyan)

                    Button(action: {
                        vm.createNewRepo(name: newRepoName, isPrivate: newRepoPrivate) {
                            newRepoName = ""
                            withAnimation(.easeOut(duration: 0.2)) {
                                showCreateRepo = false
                            }
                        }
                    }) {
                        HStack(spacing: 6) {
                            if vm.isMutatingRepo {
                                LiveSpinArc(color: ZeroTheme.green, size: 12)
                            }
                            Text("Khởi Tạo Kho Ngay")
                                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(ZeroTheme.green)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(ZeroTheme.badgeGreenBg)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                    .disabled(vm.isMutatingRepo)
                }
                .padding(11)
                .background(ZeroTheme.bgOuter.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(ZeroTheme.green.opacity(0.35), lineWidth: 1))
            }

            // Tìm nhanh kho
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundColor(ZeroTheme.textMuted)
                TextField("Tìm tên kho...", text: $searchText)
                    .font(.system(size: 13, design: .monospaced))
                    .foregroundColor(ZeroTheme.textWhite)
                    .tint(ZeroTheme.cyan)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 38)
            .background(ZeroTheme.bgInput)
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            if let pubTarget = confirmMakePublicRepo {
                makePublicConfirmBanner(repo: pubTarget)
            }

            if vm.lastDownloadedExplorerFileURL != nil {
                downloadedFileBanner
            }

            if filteredRepos.isEmpty {
                Text(vm.isLoadingRepos ? "Đang tải danh sách kho..." : "Chưa có kho nào khớp")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
                    .padding(.vertical, 18)
            } else {
                VStack(spacing: 8) {
                    ForEach(filteredRepos) { repo in
                        let isToggling = vm.togglingVisibilityRepoId == repo.id
                        let isDownloadingThis = vm.downloadingRepoZipId == repo.id

                        HStack(spacing: 7) {
                            Button(action: { vm.openRepoExplorer(repo) }) {
                                HStack(spacing: 8) {
                                    Image(systemName: repo.isPrivate ? "lock.fill" : "globe")
                                        .font(.system(size: 13))
                                        .foregroundColor(repo.isPrivate ? ZeroTheme.amber : ZeroTheme.green)
                                        .frame(width: 18)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(repo.name)
                                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                            .foregroundColor(ZeroTheme.textWhite)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                        Text("\(repo.defaultBranch) · \(repo.isPrivate ? "Private" : "Public")")
                                            .font(.system(size: 10.2, design: .monospaced))
                                            .foregroundColor(repo.isPrivate ? ZeroTheme.textMuted : ZeroTheme.green)
                                    }

                                    Spacer(minLength: 2)
                                }
                            }
                            .buttonStyle(.plain)

                            // Nút đổi nhanh Private <-> Public
                            Button(action: {
                                if repo.isPrivate {
                                    ZeroHaptics.light()
                                    withAnimation(.easeOut(duration: 0.18)) {
                                        confirmMakePublicRepo = repo
                                    }
                                } else {
                                    confirmMakePublicRepo = nil
                                    vm.toggleRepoVisibility(repo)
                                }
                            }) {
                                Group {
                                    if isToggling {
                                        LiveSpinArc(color: ZeroTheme.cyan, size: 10.5)
                                    } else {
                                        Text(repo.isPrivate ? "Public" : "Khóa")
                                            .font(.system(size: 9.8, weight: .bold, design: .monospaced))
                                    }
                                }
                                .foregroundColor(repo.isPrivate ? ZeroTheme.green : ZeroTheme.amber)
                                .padding(.horizontal, 7.5)
                                .frame(height: 28)
                                .background(repo.isPrivate ? ZeroTheme.badgeGreenBg : ZeroTheme.badgeAmberBg)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .stroke((repo.isPrivate ? ZeroTheme.green : ZeroTheme.amber).opacity(0.45), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(vm.togglingVisibilityRepoId != nil)

                            // Nút tải cả kho .zip trực tiếp ngay ngoài danh sách
                            Button(action: {
                                vm.downloadExplorerRepoZip(repo)
                            }) {
                                Group {
                                    if isDownloadingThis {
                                        LiveSpinArc(color: ZeroTheme.cyan, size: 11)
                                    } else {
                                        Image(systemName: "arrow.down.circle.fill")
                                            .font(.system(size: 13))
                                            .foregroundColor(ZeroTheme.cyan)
                                    }
                                }
                                .frame(width: 30, height: 28)
                                .background(ZeroTheme.badgeCyanBg)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .stroke(ZeroTheme.cyan.opacity(0.4), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(vm.isDownloadingRepoZip || vm.downloadingFilePath != nil)

                            if !vm.safeDeleteLockEnabled {
                                Button(action: {
                                    vm.requestDestructiveDelete(.githubRepo(repo))
                                }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(ZeroTheme.red.opacity(0.9))
                                        .frame(width: 28, height: 28)
                                        .background(ZeroTheme.badgeRedBg.opacity(0.75))
                                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            } else {
                                Button(action: { vm.openRepoExplorer(repo) }) {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundColor(ZeroTheme.textMuted)
                                        .frame(width: 16, height: 28)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 9)
                        .background(ZeroTheme.bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(ZeroTheme.hairline, lineWidth: 1)
                        )
                    }
                }
            }
        }
    }

    // MARK: - Duyệt, Xóa & Khôi Phục Tệp bên trong Kho

    private func fileBrowserView(repo: GitHubRepo) -> some View {
        let repoTrash = vm.deletedGitHubFiles.filter { $0.repoFullName == repo.fullName }
        return VStack(spacing: 10) {
            HStack(spacing: 8) {
                Button(action: { vm.navigateExplorerUp() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                        Text(vm.explorerPath.isEmpty ? "Kho" : "Lên")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.cyan)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(ZeroTheme.bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)

                Text(vm.explorerPath.isEmpty ? repo.name : "\(repo.name)/\(vm.explorerPath)")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(ZeroTheme.textWhite)
                    .lineLimit(1)
                    .truncationMode(.head)

                Spacer()

                SafeDeleteLockButton(locked: vm.safeDeleteLockEnabled) {
                    vm.toggleSafeDeleteLock()
                }

                Button(action: { vm.loadExplorerContents() }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(ZeroTheme.textMuted)
                }
                .buttonStyle(.plain)
            }

            // Thanh chuyển đổi nhanh Private <-> Public ngay trong kho
            HStack(spacing: 8) {
                Image(systemName: repo.isPrivate ? "lock.fill" : "globe")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(repo.isPrivate ? ZeroTheme.amber : ZeroTheme.green)
                VStack(alignment: .leading, spacing: 1) {
                    Text(repo.isPrivate ? "Kho Private (Tốn phút build)" : "Kho Public (Đúc miễn phí)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                    Text(repo.isPrivate ? "Bật Public để mở đúc iOS không giới hạn" : "Ai cũng có thể xem mã nguồn kho này")
                        .font(.system(size: 9.8, design: .monospaced))
                        .foregroundColor(ZeroTheme.textMuted)
                }
                Spacer(minLength: 4)
                Button(action: {
                    if repo.isPrivate {
                        ZeroHaptics.light()
                        withAnimation(.easeOut(duration: 0.18)) {
                            confirmMakePublicRepo = repo
                        }
                    } else {
                        confirmMakePublicRepo = nil
                        vm.toggleRepoVisibility(repo)
                    }
                }) {
                    HStack(spacing: 4) {
                        if vm.togglingVisibilityRepoId == repo.id {
                            LiveSpinArc(color: ZeroTheme.cyan, size: 10.5)
                        }
                        Text(repo.isPrivate ? "Bật Public" : "Khóa Private")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(repo.isPrivate ? ZeroTheme.green : ZeroTheme.amber)
                    .padding(.horizontal, 9)
                    .frame(height: 29)
                    .background(repo.isPrivate ? ZeroTheme.badgeGreenBg : ZeroTheme.badgeAmberBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke((repo.isPrivate ? ZeroTheme.green : ZeroTheme.amber).opacity(0.5), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .disabled(vm.togglingVisibilityRepoId != nil)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(ZeroTheme.bgInput)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke((repo.isPrivate ? ZeroTheme.amber : ZeroTheme.green).opacity(0.32), lineWidth: 1)
            )

            if let pubTarget = confirmMakePublicRepo, pubTarget.id == repo.id {
                makePublicConfirmBanner(repo: pubTarget)
            }

            // Gán nhanh kho này làm đích Server hoặc iOS
            HStack(spacing: 8) {
                Button(action: {
                    vm.selectIOSRepo(repo.fullName)
                    vm.selectedTab = .iosBuild
                    vm.showToast("✓ Đặt \(repo.name) làm kho Đúc IPA", kind: .ok)
                }) {
                    Text("Dùng Đúc IPA")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.cyan)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(ZeroTheme.bgBtnPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: {
                    vm.selectServerRepo(repo.fullName)
                    vm.selectedTab = .serverPush
                    vm.showToast("✓ Đặt \(repo.name) làm kho Server", kind: .ok)
                }) {
                    Text("Dùng Đẩy Server")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.green)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(ZeroTheme.badgeGreenBg)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            // Tải cả kho về .zip HOẶC Xuất thẳng toàn bộ mã nguồn ra .txt gửi AI
            HStack(spacing: 8) {
                Button(action: { vm.downloadExplorerRepoZip(repo) }) {
                    HStack(spacing: 5) {
                        if vm.isDownloadingRepoZip {
                            LiveSpinArc(color: ZeroTheme.cyan, size: 11.5)
                            Text("Đang tải...")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        } else {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 12))
                            Text("Tải .zip")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        }
                    }
                    .foregroundColor(ZeroTheme.cyan)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(ZeroTheme.badgeCyanBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(ZeroTheme.cyan.opacity(0.38), lineWidth: 1)
                    )
                }
                .buttonStyle(ZeroScaleButtonStyle())
                .disabled(vm.isDownloadingRepoZip || vm.downloadingFilePath != nil || vm.isExportingSourceTxt)

                Button(action: { vm.exportExplorerRepoToTxt(repo) }) {
                    HStack(spacing: 5) {
                        if vm.isExportingSourceTxt {
                            LiveSpinArc(color: ZeroTheme.green, size: 11.5)
                            Text("Đang xuất...")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                        } else {
                            Image(systemName: "doc.text.fill")
                                .font(.system(size: 11.5))
                            Text("Xuất .txt (AI)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                        }
                    }
                    .foregroundColor(ZeroTheme.green)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(ZeroTheme.badgeGreenBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(ZeroTheme.green.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(ZeroScaleButtonStyle())
                .disabled(vm.isDownloadingRepoZip || vm.downloadingFilePath != nil || vm.isExportingSourceTxt)
            }

            // Thanh tệp vừa tải xong để mở lại Chia sẻ / Lưu ra Tệp
            if vm.lastDownloadedExplorerFileURL != nil {
                downloadedFileBanner
            }

            // Khôi phục tệp vừa xóa trong kho này
            if !repoTrash.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Button(action: {
                        ZeroHaptics.light()
                        withAnimation(.easeOut(duration: 0.2)) { showFileTrash.toggle() }
                    }) {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.uturn.backward.circle.fill")
                                .font(.system(size: 12))
                                .foregroundColor(ZeroTheme.amber)
                            Text("Khôi phục tệp vừa xóa (\(repoTrash.count))")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(ZeroTheme.amber)
                            Spacer()
                            Image(systemName: showFileTrash ? "chevron.up" : "chevron.down")
                                .font(.system(size: 10))
                                .foregroundColor(ZeroTheme.amber)
                        }
                    }
                    .buttonStyle(.plain)

                    if showFileTrash {
                        ForEach(repoTrash) { rec in
                            HStack(spacing: 8) {
                                Text(rec.path)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(ZeroTheme.textPrimary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer()
                                Button(action: { vm.restoreDeletedGitHubFile(rec) }) {
                                    Text("↩ Khôi phục")
                                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(ZeroTheme.green)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(ZeroTheme.badgeGreenBg)
                                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
                .padding(9)
                .background(ZeroTheme.badgeAmberBg.opacity(0.45))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.amber.opacity(0.4), lineWidth: 1))
            }

            Rectangle()
                .fill(ZeroTheme.hairline)
                .frame(height: 1)

            if let delFile = confirmDeleteFile {
                HStack(spacing: 8) {
                    Text("Xóa \(delFile.name)? (Có thể khôi phục)")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.red)
                        .lineLimit(1)
                    Spacer()
                    Button(action: {
                        confirmDeleteFile = nil
                        vm.deleteExplorerFile(delFile)
                    }) {
                        Text("Xóa")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.red)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(ZeroTheme.badgeRedBg)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button(action: { confirmDeleteFile = nil }) {
                        Text("Hủy")
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundColor(ZeroTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(ZeroTheme.bgBtnMuted)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(9)
                .background(ZeroTheme.bgInput)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }

            if vm.isLoadingContents {
                HStack(spacing: 8) {
                    LiveSpinArc(color: ZeroTheme.cyan, size: 14)
                    Text("Đang đọc cây thư mục...")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundColor(ZeroTheme.textMuted)
                }
                .padding(.vertical, 20)
            } else if vm.explorerItems.isEmpty {
                Text("○ Thư mục đang trống")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
                    .padding(.vertical, 20)
            } else {
                VStack(spacing: 7) {
                    ForEach(vm.explorerItems) { item in
                        HStack(spacing: 9) {
                            Button(action: {
                                if item.isDirectory {
                                    vm.navigateExplorerFolder(item.path)
                                }
                            }) {
                                HStack(spacing: 8) {
                                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.text")
                                        .font(.system(size: 13))
                                        .foregroundColor(item.isDirectory ? ZeroTheme.amber : ZeroTheme.cyan)
                                        .frame(width: 18)
                                    Text(item.name)
                                        .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                                        .foregroundColor(ZeroTheme.textPrimary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    if item.isDirectory {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(ZeroTheme.textMuted)
                                    } else {
                                        Text(ByteFormatter.format(item.size))
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .monospacedDigit()
                                            .foregroundColor(ZeroTheme.textMuted)
                                    }
                                }
                            }
                            .buttonStyle(.plain)

                            if !item.isDirectory {
                                let isThisDownloading = vm.downloadingFilePath == item.path
                                Button(action: {
                                    vm.downloadExplorerFile(item)
                                }) {
                                    Group {
                                        if isThisDownloading {
                                            LiveSpinArc(color: ZeroTheme.cyan, size: 11.5)
                                        } else {
                                            Image(systemName: "arrow.down.to.line")
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundColor(ZeroTheme.cyan)
                                        }
                                    }
                                    .frame(width: 28, height: 28)
                                    .background(ZeroTheme.badgeCyanBg.opacity(0.85))
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .stroke(ZeroTheme.cyan.opacity(0.35), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                                .disabled(vm.downloadingFilePath != nil || vm.isDownloadingRepoZip)
                            }

                            if !item.isDirectory && !vm.safeDeleteLockEnabled {
                                Button(action: {
                                    ZeroHaptics.light()
                                    confirmDeleteFile = item
                                }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 11.5))
                                        .foregroundColor(ZeroTheme.red.opacity(0.85))
                                        .frame(width: 28, height: 28)
                                        .background(ZeroTheme.badgeRedBg.opacity(0.6))
                                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(ZeroTheme.bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                }
            }
        }
    }

    private func makePublicConfirmBanner(repo: GitHubRepo) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 12))
                    .foregroundColor(ZeroTheme.amber)
                Text("Mở Public cho '\(repo.name)'?")
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundColor(ZeroTheme.textWhite)
                    .lineLimit(1)
            }
            Text("Kho Public được đúc iOS miễn phí không giới hạn phút, nhưng mã nguồn sẽ hiển thị công khai (tránh bật với kho chứa mật khẩu/backend).")
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(ZeroTheme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(action: {
                    confirmMakePublicRepo = nil
                    vm.toggleRepoVisibility(repo)
                }) {
                    Text("Xác nhận bật Public")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.green)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(ZeroTheme.badgeGreenBg)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(ZeroTheme.green.opacity(0.55), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button(action: { confirmMakePublicRepo = nil }) {
                    Text("Hủy")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: 32)
                        .background(ZeroTheme.bgBtnMuted)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(ZeroTheme.badgeAmberBg.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.amber.opacity(0.48), lineWidth: 1))
    }

    @ViewBuilder
    private var downloadedFileBanner: some View {
        if let downloadedURL = vm.lastDownloadedExplorerFileURL {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundColor(ZeroTheme.green)
                VStack(alignment: .leading, spacing: 1) {
                    Text(downloadedURL.lastPathComponent)
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("Đã lưu Tệp · \(ByteFormatter.format(vm.lastDownloadedExplorerFileSize))")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(ZeroTheme.green)
                }
                Spacer(minLength: 4)
                Button(action: { vm.shareLastDownloadedExplorerFile() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("Chia sẻ")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.green)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(ZeroTheme.badgeGreenBg)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(ZeroTheme.green.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)

                Button(action: { vm.dismissLastDownloadedExplorerFile() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(ZeroTheme.textMuted)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(ZeroTheme.badgeGreenBg.opacity(0.4))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(ZeroTheme.green.opacity(0.4), lineWidth: 1)
            )
        }
    }
}
