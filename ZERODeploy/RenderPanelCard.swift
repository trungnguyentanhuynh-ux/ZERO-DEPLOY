import SwiftUI
import UIKit

struct RenderPanelCard: View {
    @ObservedObject var vm: DeployViewModel

    @State private var apiKeyInput: String = ""
    @State private var showRenderSafari: Bool = false
    @State private var revealedKeys: Set<String> = []
    @State private var showAllEnvVars: Bool = false

    // Thêm / Sửa biến môi trường
    @State private var showEnvEditor: Bool = false
    @State private var editingEnvKey: String = ""
    @State private var editingEnvValue: String = ""
    @State private var isEditingExistingKey: Bool = false
    @State private var redeployAfterEnvSave: Bool = true
    @State private var showEnvTrash: Bool = false

    // Logs
    @State private var showLogsBox: Bool = false

    // Tạo Web Service mới
    @State private var newWebName: String = ""
    @State private var newWebRepoFullName: String = ""
    @State private var newWebRegion: String = "singapore"
    @State private var newWebBuildCmd: String = "pip install -r requirements.txt"
    @State private var newWebStartCmd: String = "uvicorn server:app --host 0.0.0.0 --port $PORT"
    @State private var newWebAdminKey: String = ""
    @State private var newWebAppSecret: String = ""
    @State private var newWebDatabaseURL: String = ""

    private static let renderKeysURL = URL(string: "https://dashboard.render.com/u/settings#api-keys")!

    private static let renderRegions: [(id: String, label: String)] = [
        ("singapore", "Singapore (Free)"),
        ("oregon", "Oregon (US West)"),
        ("ohio", "Ohio (US East)"),
        ("frankfurt", "Frankfurt (EU)")
    ]

    private var displayedPrimaryEnvs: [RenderEnvVar] {
        let pri = vm.renderEnvVars.filter { $0.isZeroSecret }
        return pri.isEmpty ? Array(vm.renderEnvVars.prefix(4)) : pri
    }

    private var displayedSecondaryEnvs: [RenderEnvVar] {
        let pri = vm.renderEnvVars.filter { $0.isZeroSecret }
        return pri.isEmpty ? Array(vm.renderEnvVars.dropFirst(4)) : vm.renderEnvVars.filter { !$0.isZeroSecret }
    }

    private var isSelectedRenderSuspended: Bool {
        vm.selectedRenderService?.suspended == true
    }

    private var selectedCreateRepo: GitHubRepo? {
        vm.repos.first(where: { $0.fullName == newWebRepoFullName })
            ?? vm.serverSelectedRepo
            ?? vm.repos.first
    }

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "bolt.horizontal.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(ZeroTheme.cyan)
                    Text("RENDER CLOUD")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                }

                Spacer()

                if vm.hasRenderKey {
                    HStack(spacing: 6) {
                        SafeDeleteLockButton(locked: vm.safeDeleteLockEnabled) {
                            vm.toggleSafeDeleteLock()
                        }

                        Button(action: {
                            ZeroHaptics.light()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                                vm.showRenderKeyEditor.toggle()
                            }
                        }) {
                            Text(vm.showRenderKeyEditor ? "Đóng" : "Key")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundColor(ZeroTheme.textPrimary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(ZeroTheme.bgBtnMuted)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button(action: { vm.loadRenderServices() }) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(ZeroTheme.cyan)
                                .frame(width: 28, height: 26)
                                .background(ZeroTheme.bgInput)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(ZeroScaleButtonStyle())
                        .disabled(vm.isLoadingRender)
                    }
                }
            }

            Rectangle()
                .fill(ZeroTheme.hairline)
                .frame(height: 1)

            if !vm.hasRenderKey || vm.showRenderKeyEditor {
                renderKeySetupBlock
            } else {
                renderConnectedBody
            }

            Rectangle()
                .fill(ZeroTheme.hairline)
                .frame(height: 1)

            quickPingBlock
        }
        .padding(14)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(ZeroTheme.borderInner.opacity(0.65), lineWidth: 1)
        )
        .onAppear {
            syncPrefillIfNeeded()
        }
        .onChange(of: vm.prefillRenderDatabaseURL) { newVal in
            if !newVal.isEmpty {
                newWebDatabaseURL = newVal
            }
        }
        .sheet(isPresented: $showRenderSafari, onDismiss: {
            autoCatchRenderKeyFromClipboard()
        }) {
            SafariSheet(url: Self.renderKeysURL) {
                showRenderSafari = false
            }
            .ignoresSafeArea()
        }
    }

    private func syncPrefillIfNeeded() {
        if newWebRepoFullName.isEmpty, let r = vm.serverSelectedRepo ?? vm.repos.first {
            newWebRepoFullName = r.fullName
            if newWebName.isEmpty { newWebName = r.name }
        }
        if !vm.prefillRenderDatabaseURL.isEmpty && newWebDatabaseURL.isEmpty {
            newWebDatabaseURL = vm.prefillRenderDatabaseURL
        }
        if newWebAppSecret.isEmpty {
            newWebAppSecret = NeonURIHelper.generateSecret(length: 32)
        }
    }

    // MARK: - Gắn Render API Key

    private var renderKeySetupBlock: some View {
        VStack(alignment: .leading, spacing: 9) {
            Button(action: {
                ZeroHaptics.light()
                showRenderSafari = true
            }) {
                HStack(spacing: 9) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(ZeroTheme.cyan)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lấy Render API Key Nhanh")
                            .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                        Text("Create API Key → Copy rnd_ → Đóng là tự nạp")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(ZeroTheme.cyan.opacity(0.9))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 13))
                        .foregroundColor(ZeroTheme.cyan)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(ZeroTheme.bgBtnPrimary)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(ZeroTheme.cyan.opacity(0.55), lineWidth: 1)
                )
            }
            .buttonStyle(ZeroScaleButtonStyle())

            HStack(spacing: 8) {
                ZStack(alignment: .leading) {
                    if apiKeyInput.isEmpty {
                        Text("Hoặc dán rnd_...")
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundColor(ZeroTheme.placeholder)
                            .allowsHitTesting(false)
                    }
                    SecureField("", text: $apiKeyInput)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .tint(ZeroTheme.cyan)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                }
                .frame(maxWidth: .infinity, minHeight: 38)

                Button(action: {
                    if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !clip.isEmpty {
                        ZeroHaptics.light()
                        apiKeyInput = clip
                        if clip.count >= 16 && clip.hasPrefix("rnd_") {
                            vm.saveAndConnectRenderKey(clip) {
                                apiKeyInput = ""
                            }
                        }
                    } else {
                        ZeroHaptics.error()
                        vm.showToast("Bộ nhớ tạm đang trống", kind: .info, duration: 1.5)
                    }
                }) {
                    Text("Dán")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.cyan)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(ZeroTheme.bgBtnPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .background(ZeroTheme.bgInputActive)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))

            Button(action: {
                vm.saveAndConnectRenderKey(apiKeyInput) {
                    apiKeyInput = ""
                }
            }) {
                HStack(spacing: 7) {
                    if vm.isLoadingRender {
                        LiveSpinArc(color: ZeroTheme.green, size: 12)
                    } else {
                        Image(systemName: "key.fill")
                            .font(.system(size: 11.5))
                    }
                    Text(vm.isLoadingRender ? "Đang kết nối Render..." : "Lưu Key & Kết Nối Render")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                }
                .foregroundColor(ZeroTheme.green)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(ZeroTheme.badgeGreenBg)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.green.opacity(0.5), lineWidth: 1))
            }
            .buttonStyle(ZeroScaleButtonStyle())
            .disabled(vm.isLoadingRender)

            if vm.hasRenderKey {
                Button(action: { vm.disconnectRenderKey() }) {
                    Text("Gỡ Render Key (\(vm.maskedRenderKey))")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.red)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background(ZeroTheme.badgeRedBg.opacity(0.65))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Đã kết nối Render

    private var renderConnectedBody: some View {
        VStack(spacing: 11) {
            // Hàng chọn dịch vụ + nút + Tạo Web
            HStack(spacing: 8) {
                Menu {
                    ForEach(vm.renderServices) { svc in
                        Button(action: { vm.selectRenderService(svc.id) }) {
                            Label(
                                svc.suspended ? "\(svc.name) (Tạm dừng)" : svc.name,
                                systemImage: svc.suspended ? "pause.circle" : "server.rack"
                            )
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        LivePulseDot(color: vm.selectedRenderService?.suspended == true ? ZeroTheme.amber : deployBadgeColor, size: 7.5)
                        Text(vm.selectedRenderService?.name ?? "Chọn dịch vụ Render...")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                            .lineLimit(1)
                        Spacer()
                        if vm.selectedRenderService?.suspended == true {
                            Text("TẠM DỪNG")
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(ZeroTheme.amber)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(ZeroTheme.badgeAmberBg)
                                .clipShape(Capsule())
                        } else if !vm.renderDeployStatus.isEmpty {
                            Text(deployBadgeText)
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(deployBadgeColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(deployBadgeBg)
                                .clipShape(Capsule())
                        }
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 10.5))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                    .padding(.horizontal, 11)
                    .frame(height: 41)
                    .background(ZeroTheme.bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                }

                Button(action: {
                    ZeroHaptics.light()
                    syncPrefillIfNeeded()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                        vm.showCreateRenderService.toggle()
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: vm.showCreateRenderService ? "xmark" : "plus")
                            .font(.system(size: 11, weight: .bold))
                        Text(vm.showCreateRenderService ? "Đóng" : "Tạo Web")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.green)
                    .padding(.horizontal, 9)
                    .frame(height: 41)
                    .background(ZeroTheme.badgeGreenBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.green.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            // Form Tạo Web Service Mới
            if vm.showCreateRenderService {
                createWebServiceForm
            }

            // Hàng 1: Restart + Deploy Lại
            HStack(spacing: 8) {
                Button(action: { vm.restartSelectedRenderService() }) {
                    HStack(spacing: 5) {
                        if vm.isMutatingRender {
                            LiveSpinArc(color: ZeroTheme.amber, size: 11)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 11.5, weight: .bold))
                        }
                        Text("Restart")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.amber)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(ZeroTheme.badgeAmberBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.amber.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(ZeroScaleButtonStyle())
                .disabled(vm.isMutatingRender || vm.selectedRenderService == nil)

                Button(action: { vm.redeploySelectedRenderService() }) {
                    HStack(spacing: 5) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("Deploy Lại")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.green)
                    .frame(maxWidth: .infinity)
                    .frame(height: 38)
                    .background(ZeroTheme.badgeGreenBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.green.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(ZeroScaleButtonStyle())
                .disabled(vm.isMutatingRender || vm.selectedRenderService == nil)
            }

            // Hàng 2: Tạm Dừng / Bật Lại + Xem Logs
            HStack(spacing: 8) {
                Button(action: { vm.toggleSuspendSelectedRenderService() }) {
                    HStack(spacing: 5) {
                        Image(systemName: isSelectedRenderSuspended ? "play.circle.fill" : "pause.circle.fill")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(isSelectedRenderSuspended ? "Bật Lại Web" : "Tạm Dừng")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    }
                    .foregroundColor(isSelectedRenderSuspended ? ZeroTheme.green : ZeroTheme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(isSelectedRenderSuspended ? ZeroTheme.badgeGreenBg : ZeroTheme.bgBtnMuted)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                }
                .buttonStyle(ZeroScaleButtonStyle())
                .disabled(vm.isMutatingRender || vm.selectedRenderService == nil)

                Button(action: {
                    ZeroHaptics.light()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                        showLogsBox.toggle()
                    }
                    if showLogsBox {
                        vm.loadRenderLogs()
                    }
                }) {
                    HStack(spacing: 5) {
                        if vm.isLoadingRenderLogs {
                            LiveSpinArc(color: ZeroTheme.cyan, size: 11)
                        } else {
                            Image(systemName: "terminal.fill")
                                .font(.system(size: 11))
                        }
                        Text(showLogsBox ? "Ẩn Logs" : "Xem Logs")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.cyan)
                    .frame(maxWidth: .infinity)
                    .frame(height: 34)
                    .background(ZeroTheme.bgBtnPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(ZeroScaleButtonStyle())
                .disabled(vm.selectedRenderService == nil)
            }

            // Hộp Render Logs trực tiếp
            if showLogsBox {
                renderLogsSection
            }

            // Biến môi trường (Env Vars) + Thêm / Sửa / Xóa / Khôi phục biến cũ
            envVarsSection

            // Vùng Xóa Web Service (chỉ hiện khi đã mở Khóa Xóa An Toàn -> yêu cầu gõ tên + đếm ngược 8s)
            if !vm.safeDeleteLockEnabled, let svc = vm.selectedRenderService {
                Button(action: {
                    vm.requestDestructiveDelete(.renderService(svc))
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 11.5))
                        Text("Xóa Web '\(svc.name)' (Xác nhận 2 lớp)")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                    }
                    .foregroundColor(ZeroTheme.red)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(ZeroTheme.badgeRedBg)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.red.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(ZeroScaleButtonStyle())
            }
        }
    }

    // MARK: - Form Tạo Web Service Mới

    private var createWebServiceForm: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("TẠO WEB SERVICE MỚI (PYTHON · FREE)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(ZeroTheme.green)

            // Chọn kho GitHub
            Menu {
                ForEach(vm.repos) { repo in
                    Button(action: {
                        newWebRepoFullName = repo.fullName
                        if newWebName.isEmpty || vm.repos.contains(where: { $0.name == newWebName }) {
                            newWebName = repo.name
                        }
                    }) {
                        Label("\(repo.fullName) (\(repo.defaultBranch))", systemImage: repo.isPrivate ? "lock.fill" : "globe")
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "folder.fill")
                        .font(.system(size: 11.5))
                        .foregroundColor(ZeroTheme.cyan)
                    Text(selectedCreateRepo?.fullName ?? "Chọn kho GitHub...")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10))
                        .foregroundColor(ZeroTheme.textMuted)
                }
                .padding(.horizontal, 10)
                .frame(height: 37)
                .background(ZeroTheme.bgInputActive)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }

            HStack(spacing: 8) {
                TextField("Tên service (vd: admin-core)", text: $newWebName)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(ZeroTheme.textWhite)
                    .tint(ZeroTheme.cyan)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 10)
                    .frame(height: 37)
                    .background(ZeroTheme.bgInputActive)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                Menu {
                    ForEach(Self.renderRegions, id: \.id) { r in
                        Button(r.label) { newWebRegion = r.id }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(newWebRegion.capitalized)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(ZeroTheme.cyan)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9.5))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                    .padding(.horizontal, 9)
                    .frame(height: 37)
                    .background(ZeroTheme.bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }

            // Build & Start Commands (mặc định FastAPI)
            TextField("Build command", text: $newWebBuildCmd)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(ZeroTheme.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(ZeroTheme.bgInput)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            TextField("Start command", text: $newWebStartCmd)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(ZeroTheme.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(ZeroTheme.bgInput)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            // Env cài sẵn lúc tạo Web
            HStack(spacing: 6) {
                TextField("ADMIN_KEY (tùy chọn)", text: $newWebAdminKey)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(ZeroTheme.textWhite)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 9)
                    .frame(height: 35)
                    .background(ZeroTheme.bgInputActive)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                Button(action: {
                    ZeroHaptics.light()
                    newWebAdminKey = "Admin@" + NeonURIHelper.generateSecret(length: 14)
                }) {
                    Text("Tạo")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.cyan)
                        .padding(.horizontal, 9)
                        .frame(height: 35)
                        .background(ZeroTheme.bgBtnPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                TextField("APP_SECRET (tự tạo)", text: $newWebAppSecret)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(ZeroTheme.textWhite)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 9)
                    .frame(height: 35)
                    .background(ZeroTheme.bgInputActive)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                Button(action: {
                    ZeroHaptics.light()
                    newWebAppSecret = NeonURIHelper.generateSecret(length: 32)
                }) {
                    Text("Đổi")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.cyan)
                        .padding(.horizontal, 9)
                        .frame(height: 35)
                        .background(ZeroTheme.bgBtnPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                TextField("DATABASE_URL (tự gọt sạch)", text: $newWebDatabaseURL)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(ZeroTheme.textWhite)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 9)
                    .frame(height: 35)
                    .background(ZeroTheme.bgInputActive)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                if !vm.neonConnectionURI.isEmpty {
                    Button(action: {
                        ZeroHaptics.light()
                        newWebDatabaseURL = vm.neonConnectionURI
                        vm.showToast("✓ Đã nạp link Neon sạch", kind: .ok, duration: 1.8)
                    }) {
                        Text("Neon")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.green)
                            .padding(.horizontal, 9)
                            .frame(height: 35)
                            .background(ZeroTheme.badgeGreenBg)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            Button(action: {
                guard let repo = selectedCreateRepo else {
                    vm.showToast("Chọn kho GitHub trước khi tạo Web", kind: .error)
                    return
                }
                vm.createRenderWebService(
                    name: newWebName,
                    repo: repo,
                    region: newWebRegion,
                    buildCommand: newWebBuildCmd,
                    startCommand: newWebStartCmd,
                    adminKey: newWebAdminKey,
                    appSecret: newWebAppSecret,
                    databaseURL: newWebDatabaseURL
                ) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        vm.showCreateRenderService = false
                        vm.prefillRenderDatabaseURL = ""
                    }
                }
            }) {
                HStack(spacing: 6) {
                    if vm.isMutatingRender {
                        LiveSpinArc(color: ZeroTheme.green, size: 12)
                    } else {
                        Image(systemName: "rocket.fill")
                            .font(.system(size: 12))
                    }
                    Text(vm.isMutatingRender ? "Đang khởi tạo Web..." : "Tạo & Deploy Web Service Ngay")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                }
                .foregroundColor(ZeroTheme.green)
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(ZeroTheme.badgeGreenBg)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.green.opacity(0.55), lineWidth: 1))
            }
            .buttonStyle(ZeroScaleButtonStyle())
            .disabled(vm.isMutatingRender)
        }
        .padding(11)
        .background(ZeroTheme.bgOuter.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(ZeroTheme.green.opacity(0.4), lineWidth: 1))
    }

    // MARK: - Render Logs

    private var renderLogsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("NHẬT KÝ SERVER (LOGS)")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(ZeroTheme.cyan)
                Spacer()
                Button(action: { vm.loadRenderLogs() }) {
                    Text("Tải lại")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.cyan)
                }
                .buttonStyle(.plain)
            }

            if vm.isLoadingRenderLogs && vm.renderLogs.isEmpty {
                HStack(spacing: 6) {
                    LiveSpinArc(color: ZeroTheme.cyan, size: 11)
                    Text("Đang kéo logs từ Render...")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(ZeroTheme.textMuted)
                }
                .padding(.vertical, 10)
            } else if vm.renderLogs.isEmpty {
                Text("Chưa có dòng log nào")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
                    .padding(.vertical, 8)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(vm.renderLogs.prefix(25)) { entry in
                            HStack(alignment: .top, spacing: 5) {
                                if !entry.shortTime.isEmpty {
                                    Text(entry.shortTime)
                                        .font(.system(size: 9.5, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundColor(ZeroTheme.textMuted)
                                }
                                Text(entry.message)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(entry.isError ? ZeroTheme.amber : ZeroTheme.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 165)
            }
        }
        .padding(10)
        .background(ZeroTheme.bgOuter.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.3), lineWidth: 1))
    }

    // MARK: - Biến Môi Trường + Thêm / Sửa / Xóa / Thùng Rác Khôi Phục

    private var envVarsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("BIẾN MÔI TRƯỜNG (\(vm.renderEnvVars.count))")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(ZeroTheme.cyan)
                Spacer()

                if !vm.envTrash.isEmpty {
                    Button(action: {
                        ZeroHaptics.light()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            showEnvTrash.toggle()
                        }
                    }) {
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.uturn.backward.circle")
                                .font(.system(size: 10.5, weight: .bold))
                            Text("Khôi phục (\(vm.envTrash.count))")
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(ZeroTheme.amber)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(ZeroTheme.badgeAmberBg)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Button(action: {
                    ZeroHaptics.light()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                        if showEnvEditor && !isEditingExistingKey {
                            showEnvEditor = false
                        } else {
                            isEditingExistingKey = false
                            editingEnvKey = ""
                            editingEnvValue = ""
                            showEnvEditor = true
                        }
                    }
                }) {
                    HStack(spacing: 3) {
                        Image(systemName: (showEnvEditor && !isEditingExistingKey) ? "xmark" : "plus")
                            .font(.system(size: 10.5, weight: .bold))
                        Text((showEnvEditor && !isEditingExistingKey) ? "Đóng" : "Biến")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.green)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(ZeroTheme.badgeGreenBg)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(vm.selectedRenderService == nil)
            }

            // Form Thêm / Sửa biến môi trường
            if showEnvEditor {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(isEditingExistingKey ? "SỬA BIẾN \(editingEnvKey)" : "THÊM BIẾN MỚI")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.green)
                        Spacer()
                        Button(action: {
                            withAnimation(.easeOut(duration: 0.2)) { showEnvEditor = false }
                        }) {
                            Text("Đóng")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(ZeroTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }

                    // Nút điền nhanh tên biến hay dùng
                    if !isEditingExistingKey {
                        HStack(spacing: 6) {
                            ForEach(["DATABASE_URL", "ADMIN_KEY", "APP_SECRET"], id: \.self) { preset in
                                Button(action: {
                                    ZeroHaptics.selection()
                                    editingEnvKey = preset
                                    if preset == "DATABASE_URL", !vm.neonConnectionURI.isEmpty {
                                        editingEnvValue = vm.neonConnectionURI
                                    } else if preset == "APP_SECRET" {
                                        editingEnvValue = NeonURIHelper.generateSecret(length: 32)
                                    }
                                }) {
                                    Text(preset)
                                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(editingEnvKey == preset ? ZeroTheme.textWhite : ZeroTheme.cyan)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 4)
                                        .background(editingEnvKey == preset ? ZeroTheme.bgBtnPrimary : ZeroTheme.bgInput)
                                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    TextField("Key (vd: DATABASE_URL)", text: $editingEnvKey)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .tint(ZeroTheme.cyan)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled(true)
                        .disabled(isEditingExistingKey)
                        .padding(.horizontal, 10)
                        .frame(height: 36)
                        .background(ZeroTheme.bgInputActive)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    HStack(spacing: 6) {
                        TextField("Value (DATABASE_URL tự gọt sạch)", text: $editingEnvValue)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                            .tint(ZeroTheme.cyan)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                            .padding(.horizontal, 10)
                            .frame(height: 36)
                            .background(ZeroTheme.bgInputActive)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        Button(action: {
                            if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                               !clip.isEmpty {
                                ZeroHaptics.light()
                                editingEnvValue = editingEnvKey.uppercased() == "DATABASE_URL"
                                    ? NeonURIHelper.sanitizeDatabaseURL(clip)
                                    : clip
                            }
                        }) {
                            Text("Dán")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(ZeroTheme.cyan)
                                .padding(.horizontal, 9)
                                .frame(height: 36)
                                .background(ZeroTheme.bgBtnPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    if editingEnvKey.uppercased() == "DATABASE_URL" {
                        Text("✓ Tự động gỡ 'psql' và '&channel_binding=require', giữ '?sslmode=require'")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(ZeroTheme.green)
                    }

                    Toggle(isOn: $redeployAfterEnvSave) {
                        Text("Deploy lại server ngay sau khi lưu")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                    .tint(ZeroTheme.cyan)

                    Button(action: {
                        vm.upsertRenderEnvVar(
                            key: editingEnvKey,
                            value: editingEnvValue,
                            redeployAfter: redeployAfterEnvSave
                        ) {
                            withAnimation(.easeOut(duration: 0.2)) {
                                showEnvEditor = false
                                editingEnvKey = ""
                                editingEnvValue = ""
                            }
                        }
                    }) {
                        HStack(spacing: 6) {
                            if vm.isMutatingRender {
                                LiveSpinArc(color: ZeroTheme.green, size: 12)
                            }
                            Text(redeployAfterEnvSave ? "Lưu Biến & Deploy Lại" : "Lưu Biến")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(ZeroTheme.green)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(ZeroTheme.badgeGreenBg)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.green.opacity(0.5), lineWidth: 1))
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                    .disabled(vm.isMutatingRender)
                }
                .padding(10)
                .background(ZeroTheme.bgOuter.opacity(0.88))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.green.opacity(0.35), lineWidth: 1))
            }

            // Thùng rác / Khôi phục biến cũ đã xóa hoặc sửa đè (lưu trong Keychain)
            if showEnvTrash && !vm.envTrash.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("KHÔI PHỤC BIẾN CŨ (KEYCHAIN)")
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.amber)
                        Spacer()
                        Button(action: { vm.clearEnvTrash() }) {
                            Text("Dọn sạch")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(ZeroTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }

                    ForEach(vm.envTrash.prefix(8)) { rec in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(rec.key) · \(rec.serviceName)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(ZeroTheme.textWhite)
                                    .lineLimit(1)
                                Text("\(rec.actionLabel) · \(rec.maskedValue)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(ZeroTheme.textMuted)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Button(action: { vm.restoreEnvVarFromBackup(rec) }) {
                                Text("↩ Khôi phục")
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(ZeroTheme.green)
                                    .padding(.horizontal, 8)
                                    .frame(height: 28)
                                    .background(ZeroTheme.badgeGreenBg)
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(8)
                        .background(ZeroTheme.bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
                .padding(10)
                .background(ZeroTheme.badgeAmberBg.opacity(0.45))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.amber.opacity(0.4), lineWidth: 1))
            }

            if vm.renderEnvVars.isEmpty {
                Text(vm.isLoadingRender ? "Đang tải biến từ Render..." : "Chưa có biến môi trường nào")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
                    .background(ZeroTheme.bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                VStack(spacing: 6) {
                    ForEach(displayedPrimaryEnvs) { env in
                        envVarRow(env)
                    }

                    if !displayedSecondaryEnvs.isEmpty {
                        Button(action: {
                            ZeroHaptics.light()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                                showAllEnvVars.toggle()
                            }
                        }) {
                            HStack(spacing: 4) {
                                Text(showAllEnvVars ? "Thu gọn biến khác" : "Xem thêm \(displayedSecondaryEnvs.count) biến khác")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                Image(systemName: showAllEnvVars ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .foregroundColor(ZeroTheme.textMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                        }
                        .buttonStyle(.plain)

                        if showAllEnvVars {
                            ForEach(displayedSecondaryEnvs) { env in
                                envVarRow(env)
                            }
                        }
                    }
                }
            }
        }
    }

    private func envVarRow(_ env: RenderEnvVar) -> some View {
        let isShown = revealedKeys.contains(env.key)
        return HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text(env.key)
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(env.isZeroSecret ? ZeroTheme.gold : ZeroTheme.textPrimary)
                    .lineLimit(1)
                Text(isShown ? env.value : env.maskedValue)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 4)

            Button(action: {
                ZeroHaptics.light()
                if isShown {
                    revealedKeys.remove(env.key)
                } else {
                    revealedKeys.insert(env.key)
                }
            }) {
                Image(systemName: isShown ? "eye.slash" : "eye")
                    .font(.system(size: 11))
                    .foregroundColor(ZeroTheme.textMuted)
                    .frame(width: 26, height: 26)
                    .background(ZeroTheme.bgBtnMuted)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)

            Button(action: {
                ZeroHaptics.light()
                isEditingExistingKey = true
                editingEnvKey = env.key
                editingEnvValue = env.value
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    showEnvEditor = true
                }
            }) {
                Image(systemName: "pencil")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(ZeroTheme.amber)
                    .frame(width: 26, height: 26)
                    .background(ZeroTheme.badgeAmberBg)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)

            Button(action: {
                UIPasteboard.general.string = env.value
                ZeroHaptics.success()
                vm.showToast("✓ Đã copy \(env.key)", kind: .ok, duration: 2.0)
            }) {
                Text("Copy")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(ZeroTheme.cyan)
                    .padding(.horizontal, 7)
                    .frame(height: 26)
                    .background(ZeroTheme.bgBtnPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)

            if !vm.safeDeleteLockEnabled {
                Button(action: {
                    vm.deleteRenderEnvVar(env)
                }) {
                    Image(systemName: "trash")
                        .font(.system(size: 10.5))
                        .foregroundColor(ZeroTheme.red)
                        .frame(width: 26, height: 26)
                        .background(ZeroTheme.badgeRedBg)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(ZeroTheme.bgInput)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(env.isZeroSecret ? ZeroTheme.gold.opacity(0.28) : ZeroTheme.hairline, lineWidth: 1)
        )
    }

    // MARK: - Ping nhanh URL Server

    private var quickPingBlock: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("PING SERVER")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
                Spacer()
                renderHealthBadge
            }

            HStack(spacing: 8) {
                TextField("https://...", text: $vm.renderURL)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(ZeroTheme.textPrimary)
                    .tint(ZeroTheme.cyan)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .background(ZeroTheme.bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))

                Button(action: { vm.checkRenderServer() }) {
                    Text("Ping")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.cyan)
                        .frame(width: 60, height: 36)
                        .background(ZeroTheme.bgBtnPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(ZeroScaleButtonStyle())
            }
        }
    }

    @ViewBuilder
    private var renderHealthBadge: some View {
        switch vm.renderHealth {
        case .idle:
            Text("Chưa kiểm")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(ZeroTheme.textMuted)
        case .checking:
            HStack(spacing: 4) {
                LiveSpinArc(color: ZeroTheme.cyan, size: 10)
                Text("Đang gọi...")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(ZeroTheme.cyan)
            }
        case .online(let ms, let ver):
            Text("ONLINE · \(ver) · \(ms)ms")
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundColor(ZeroTheme.green)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(ZeroTheme.badgeGreenBg)
                .clipShape(Capsule())
        case .maintenance(let notice):
            Text("BẢO TRÌ · \(notice)")
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundColor(ZeroTheme.amber)
                .lineLimit(1)
        case .failed(let reason):
            Text(reason)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundColor(ZeroTheme.red)
                .lineLimit(1)
        }
    }

    private var deployBadgeText: String {
        switch vm.renderDeployStatus {
        case "live": return "LIVE"
        case "build_in_progress", "update_in_progress": return "BUILDING"
        case "restarting": return "RESTART"
        case "build_failed", "update_failed", "deactivated": return "LỖI"
        default: return vm.renderDeployStatus.uppercased()
        }
    }

    private var deployBadgeColor: Color {
        switch vm.renderDeployStatus {
        case "live": return ZeroTheme.green
        case "build_in_progress", "update_in_progress", "restarting": return ZeroTheme.amber
        case "build_failed", "update_failed": return ZeroTheme.red
        default: return ZeroTheme.cyan
        }
    }

    private var deployBadgeBg: Color {
        switch vm.renderDeployStatus {
        case "live": return ZeroTheme.badgeGreenBg
        case "build_in_progress", "update_in_progress", "restarting": return ZeroTheme.badgeAmberBg
        case "build_failed", "update_failed": return ZeroTheme.badgeRedBg
        default: return ZeroTheme.badgeCyanBg
        }
    }

    private func autoCatchRenderKeyFromClipboard() {
        guard let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              clip.count >= 16,
              clip.hasPrefix("rnd_") else {
            return
        }
        apiKeyInput = clip
        vm.showToast("✓ Đã tự bắt Render Key — Đang kết nối...", kind: .info, duration: 2.0)
        vm.saveAndConnectRenderKey(clip) {
            apiKeyInput = ""
        }
    }
}
