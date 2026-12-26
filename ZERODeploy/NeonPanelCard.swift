import SwiftUI
import UIKit

struct NeonPanelCard: View {
    @ObservedObject var vm: DeployViewModel

    @State private var apiKeyInput: String = ""
    @State private var showNeonSafari: Bool = false
    @State private var showCreateForm: Bool = false
    @State private var newDBName: String = ""
    @State private var selectedRegion: String = "aws-ap-southeast-1"
    @State private var revealURI: Bool = false
    @State private var autoRedeployOnPush: Bool = true

    private static let neonKeysURL = URL(string: "https://console.neon.tech/app/settings/api-keys")!

    private static let regionOptions: [(id: String, label: String)] = [
        ("aws-ap-southeast-1", "Singapore (Gần VN)"),
        ("aws-us-east-1", "US East (Virginia)"),
        ("aws-us-west-2", "US West (Oregon)"),
        ("aws-eu-central-1", "Europe (Frankfurt)")
    ]

    private var maskedURI: String {
        let u = vm.neonConnectionURI
        guard u.count > 26 else { return u }
        return "\(u.prefix(18))••••••\(u.suffix(18))"
    }

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "cylinder.split.1x2.fill")
                        .font(.system(size: 12.5))
                        .foregroundColor(ZeroTheme.green)
                    Text("NEON POSTGRESQL")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                }

                Spacer()

                if vm.hasNeonKey {
                    HStack(spacing: 6) {
                        SafeDeleteLockButton(locked: vm.safeDeleteLockEnabled) {
                            vm.toggleSafeDeleteLock()
                        }

                        Button(action: {
                            ZeroHaptics.light()
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                                vm.showNeonKeyEditor.toggle()
                            }
                        }) {
                            Text(vm.showNeonKeyEditor ? "Đóng" : "Key")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundColor(ZeroTheme.textPrimary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(ZeroTheme.bgBtnMuted)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button(action: { vm.loadNeonProjects() }) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(ZeroTheme.green)
                                .frame(width: 28, height: 26)
                                .background(ZeroTheme.bgInput)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        .buttonStyle(ZeroScaleButtonStyle())
                        .disabled(vm.isLoadingNeon)
                    }
                }
            }

            Rectangle()
                .fill(ZeroTheme.hairline)
                .frame(height: 1)

            if !vm.hasNeonKey || vm.showNeonKeyEditor {
                neonKeySetupBlock
            } else {
                neonConnectedBody
            }
        }
        .padding(14)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(ZeroTheme.borderInner.opacity(0.65), lineWidth: 1)
        )
        .sheet(isPresented: $showNeonSafari, onDismiss: {
            autoCatchNeonKeyFromClipboard()
        }) {
            SafariSheet(url: Self.neonKeysURL) {
                showNeonSafari = false
            }
            .ignoresSafeArea()
        }
    }

    // MARK: - Gắn Neon API Key (Safari mini -> Create API Key -> Copy -> Đóng là tự nạp)

    private var neonKeySetupBlock: some View {
        VStack(alignment: .leading, spacing: 9) {
            Button(action: {
                ZeroHaptics.light()
                showNeonSafari = true
            }) {
                HStack(spacing: 9) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(ZeroTheme.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lấy Neon API Key Nhanh")
                            .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                        Text("Create new API key → Copy → Đóng là tự nạp")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(ZeroTheme.green.opacity(0.9))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 13))
                        .foregroundColor(ZeroTheme.green)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(ZeroTheme.badgeGreenBg)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(ZeroTheme.green.opacity(0.55), lineWidth: 1)
                )
            }
            .buttonStyle(ZeroScaleButtonStyle())

            HStack(spacing: 8) {
                ZStack(alignment: .leading) {
                    if apiKeyInput.isEmpty {
                        Text("Hoặc dán napi_...")
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundColor(ZeroTheme.placeholder)
                            .allowsHitTesting(false)
                    }
                    SecureField("", text: $apiKeyInput)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .tint(ZeroTheme.green)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                }
                .frame(maxWidth: .infinity, minHeight: 38)

                Button(action: {
                    if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !clip.isEmpty {
                        ZeroHaptics.light()
                        apiKeyInput = clip
                        if clip.count >= 16 && clip.hasPrefix("napi_") {
                            vm.saveAndConnectNeonKey(clip) {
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
                        .foregroundColor(ZeroTheme.green)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(ZeroTheme.badgeGreenBg)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .background(ZeroTheme.bgInputActive)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))

            Button(action: {
                vm.saveAndConnectNeonKey(apiKeyInput) {
                    apiKeyInput = ""
                }
            }) {
                HStack(spacing: 7) {
                    if vm.isLoadingNeon {
                        LiveSpinArc(color: ZeroTheme.green, size: 12)
                    } else {
                        Image(systemName: "key.fill")
                            .font(.system(size: 11.5))
                    }
                    Text(vm.isLoadingNeon ? "Đang kết nối Neon..." : "Lưu Key & Tải Danh Sách DB")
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
            .disabled(vm.isLoadingNeon)

            if vm.hasNeonKey {
                Button(action: { vm.disconnectNeonKey() }) {
                    Text("Gỡ Neon Key (\(vm.maskedNeonKey))")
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

    // MARK: - Đã kết nối Neon: Tạo DB mới + Lấy link sạch + Bắn thẳng sang Render

    private var neonConnectedBody: some View {
        VStack(spacing: 11) {
            // Hàng chọn DB + nút + Tạo DB
            HStack(spacing: 8) {
                Menu {
                    ForEach(vm.neonProjects) { proj in
                        Button(action: { vm.selectNeonProject(proj.id) }) {
                            Label("\(proj.name) (\(proj.regionShortLabel))", systemImage: "cylinder.fill")
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        LivePulseDot(color: vm.selectedNeonProject != nil ? ZeroTheme.green : ZeroTheme.amber, size: 7.5)
                        Text(vm.selectedNeonProject?.name ?? "Chưa có Neon DB...")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                            .lineLimit(1)
                        Spacer()
                        if let p = vm.selectedNeonProject {
                            Text(p.regionShortLabel)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(ZeroTheme.green)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(ZeroTheme.badgeGreenBg)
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
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                        showCreateForm.toggle()
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: showCreateForm ? "xmark" : "plus")
                            .font(.system(size: 11, weight: .bold))
                        Text(showCreateForm ? "Đóng" : "Tạo DB")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.green)
                    .padding(.horizontal, 10)
                    .frame(height: 41)
                    .background(ZeroTheme.badgeGreenBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.green.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            // Form Tạo Neon DB Mới
            if showCreateForm {
                VStack(spacing: 9) {
                    TextField("Tên DB mới (vd: admin-core-db)...", text: $newDBName)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .tint(ZeroTheme.green)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 10)
                        .frame(height: 39)
                        .background(ZeroTheme.bgInputActive)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

                    HStack(spacing: 8) {
                        Menu {
                            ForEach(Self.regionOptions, id: \.id) { opt in
                                Button(opt.label) { selectedRegion = opt.id }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "globe.asia.australia.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(ZeroTheme.cyan)
                                Text(Self.regionOptions.first(where: { $0.id == selectedRegion })?.label ?? selectedRegion)
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundColor(ZeroTheme.textWhite)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 10))
                                    .foregroundColor(ZeroTheme.textMuted)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 36)
                            .background(ZeroTheme.bgInput)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }

                        if !vm.neonOrganizations.isEmpty {
                            Menu {
                                ForEach(vm.neonOrganizations) { org in
                                    Button(org.name) { vm.selectedNeonOrgId = org.id }
                                }
                                Button("Cá nhân (không Org)") { vm.selectedNeonOrgId = "" }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(vm.neonOrganizations.first(where: { $0.id == vm.selectedNeonOrgId })?.name ?? "Cá nhân")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(ZeroTheme.textPrimary)
                                        .lineLimit(1)
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 9.5))
                                        .foregroundColor(ZeroTheme.textMuted)
                                }
                                .padding(.horizontal, 9)
                                .frame(height: 36)
                                .background(ZeroTheme.bgInput)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                        }
                    }

                    Button(action: {
                        let org = vm.selectedNeonOrgId.isEmpty ? nil : vm.selectedNeonOrgId
                        vm.createNeonProject(name: newDBName, regionId: selectedRegion, orgId: org) {
                            newDBName = ""
                            withAnimation(.easeOut(duration: 0.2)) {
                                showCreateForm = false
                            }
                        }
                    }) {
                        HStack(spacing: 6) {
                            if vm.isMutatingNeon {
                                LiveSpinArc(color: ZeroTheme.green, size: 12)
                            } else {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 12))
                            }
                            Text(vm.isMutatingNeon ? "Đang tạo PostgreSQL..." : "Khởi Tạo DB & Lấy Link Sạch")
                                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(ZeroTheme.green)
                        .frame(maxWidth: .infinity)
                        .frame(height: 39)
                        .background(ZeroTheme.badgeGreenBg)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.green.opacity(0.5), lineWidth: 1))
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                    .disabled(vm.isMutatingNeon)
                }
                .padding(11)
                .background(ZeroTheme.bgOuter.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(ZeroTheme.green.opacity(0.4), lineWidth: 1))
            }

            // Khối Connection String Sạch (tự bỏ channel_binding, giữ sslmode=require)
            if let proj = vm.selectedNeonProject {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("DATABASE_URL SẠCH (POOLED)")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.cyan)
                        Spacer()
                        Text("PG \(proj.pgVersion) · ?sslmode=require")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(ZeroTheme.green)
                    }

                    if vm.isLoadingNeon && vm.neonConnectionURI.isEmpty {
                        HStack(spacing: 8) {
                            LiveSpinArc(color: ZeroTheme.cyan, size: 12)
                            Text("Đang lấy link kết nối từ Neon...")
                                .font(.system(size: 11.5, design: .monospaced))
                                .foregroundColor(ZeroTheme.textMuted)
                        }
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 12)
                        .background(ZeroTheme.bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    } else if vm.neonConnectionURI.isEmpty {
                        Button(action: { vm.fetchSelectedNeonURI() }) {
                            Text("Chạm để kéo DATABASE_URL")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(ZeroTheme.cyan)
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .background(ZeroTheme.bgBtnPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    } else {
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                Text(revealURI ? vm.neonConnectionURI : maskedURI)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(ZeroTheme.textPrimary)
                                    .lineLimit(revealURI ? 4 : 1)
                                    .truncationMode(.middle)
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                Button(action: {
                                    ZeroHaptics.light()
                                    revealURI.toggle()
                                }) {
                                    Image(systemName: revealURI ? "eye.slash" : "eye")
                                        .font(.system(size: 12))
                                        .foregroundColor(ZeroTheme.textMuted)
                                        .frame(width: 28, height: 28)
                                        .background(ZeroTheme.bgBtnMuted)
                                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                }
                                .buttonStyle(.plain)

                                Button(action: {
                                    UIPasteboard.general.string = vm.neonConnectionURI
                                    ZeroHaptics.success()
                                    vm.showToast("✓ Đã copy DATABASE_URL sạch!", kind: .ok, duration: 2.0)
                                }) {
                                    Text("Copy")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(ZeroTheme.cyan)
                                        .padding(.horizontal, 9)
                                        .frame(height: 28)
                                        .background(ZeroTheme.bgBtnPrimary)
                                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(10)
                            .background(ZeroTheme.bgInput)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.green.opacity(0.3), lineWidth: 1))

                            Toggle(isOn: $autoRedeployOnPush) {
                                Text("Tự Deploy lại Render sau khi bắn DB")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(ZeroTheme.textMuted)
                            }
                            .tint(ZeroTheme.cyan)

                            // 1 chạm đẩy thẳng vào Render đang chọn
                            Button(action: {
                                vm.pushNeonURIToRender(redeployAfter: autoRedeployOnPush)
                            }) {
                                HStack(spacing: 6) {
                                    if vm.isMutatingRender {
                                        LiveSpinArc(color: ZeroTheme.cyan, size: 12)
                                    } else {
                                        Image(systemName: "bolt.horizontal.fill")
                                            .font(.system(size: 12))
                                    }
                                    Text("Đẩy DATABASE_URL → \(vm.selectedRenderService?.name ?? "Render")")
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.85)
                                }
                                .foregroundColor(ZeroTheme.cyan)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(ZeroTheme.bgBtnPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.55), lineWidth: 1))
                            }
                            .buttonStyle(ZeroScaleButtonStyle())
                            .disabled(vm.isMutatingRender)

                            // Hoặc nạp sẵn để tạo Web Service mới trên Render
                            Button(action: { vm.useNeonURIForNewWebService() }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "plus.app.fill")
                                        .font(.system(size: 11.5))
                                    Text("Dùng link này tạo Web Service mới")
                                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                }
                                .foregroundColor(ZeroTheme.green)
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                                .background(ZeroTheme.badgeGreenBg.opacity(0.75))
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                            .buttonStyle(ZeroScaleButtonStyle())
                        }
                    }

                    // Vùng xóa Neon DB (được bảo vệ bởi Khóa Xóa An Toàn + gõ tên + đếm ngược 8s)
                    if !vm.safeDeleteLockEnabled {
                        Button(action: {
                            vm.requestDestructiveDelete(.neonProject(proj))
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "trash.fill")
                                    .font(.system(size: 11.5))
                                Text("Xóa Neon DB '\(proj.name)' (Xác nhận 2 lớp)")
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
                        .padding(.top, 4)
                    }
                }
            }
        }
    }

    private func autoCatchNeonKeyFromClipboard() {
        guard let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              clip.count >= 16,
              clip.hasPrefix("napi_") else {
            return
        }
        apiKeyInput = clip
        vm.showToast("✓ Đã tự bắt Neon API Key — Đang kết nối...", kind: .info, duration: 2.0)
        vm.saveAndConnectNeonKey(clip) {
            apiKeyInput = ""
        }
    }
}
