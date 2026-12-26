import SwiftUI
import UIKit

struct AccountCompactBar: View {
    @ObservedObject var vm: DeployViewModel

    var body: some View {
        HStack(spacing: 10) {
            if let acc = vm.activeAccount {
                HStack(spacing: 8) {
                    LivePulseDot(color: ZeroTheme.green, size: 7.5)
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text("@\(acc.login)")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                            .lineLimit(1)
                        HStack(spacing: 5) {
                            Text("\(vm.repos.count) kho")
                                .foregroundColor(ZeroTheme.textMuted)
                            Text("·")
                                .foregroundColor(ZeroTheme.barTrack)
                            Button(action: {
                                ZeroHaptics.selection()
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                                    vm.showAccountManager = false
                                    vm.selectedTab = .render
                                }
                            }) {
                                Text(vm.hasRenderKey ? "Render" : "Render-")
                                    .foregroundColor(vm.hasRenderKey ? ZeroTheme.cyan : ZeroTheme.amber)
                            }
                            .buttonStyle(.plain)
                            Text("·")
                                .foregroundColor(ZeroTheme.barTrack)
                            Button(action: {
                                ZeroHaptics.selection()
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                                    vm.showAccountManager = false
                                    vm.selectedTab = .neon
                                }
                            }) {
                                Text(vm.hasNeonKey ? "Neon" : "Neon-")
                                    .foregroundColor(vm.hasNeonKey ? ZeroTheme.green : ZeroTheme.amber)
                            }
                            .buttonStyle(.plain)
                        }
                        .font(.system(size: 10.5, design: .monospaced))
                        .monospacedDigit()
                    }
                }
            } else {
                HStack(spacing: 8) {
                    Circle()
                        .fill(ZeroTheme.amber)
                        .frame(width: 7.5, height: 7.5)
                    Text("Chưa gắn GitHub Token")
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.amber)
                }
            }

            Spacer(minLength: 6)

            if vm.isLoadingRepos {
                LiveSpinArc(color: ZeroTheme.cyan, size: 12)
            }

            Button(action: {
                ZeroHaptics.light()
                vm.openSourceExporterFromAnywhere()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text("TXT")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                }
                .foregroundColor(ZeroTheme.green)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(ZeroTheme.badgeGreenBg)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(ZeroTheme.green.opacity(0.45), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Button(action: {
                ZeroHaptics.light()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    vm.showAccountManager.toggle()
                }
            }) {
                HStack(spacing: 5) {
                    Image(systemName: vm.showAccountManager ? "xmark" : "person.2.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(ZeroTheme.cyan)
                    Text(vm.showAccountManager ? "Đóng" : "Tài khoản")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(vm.showAccountManager ? ZeroTheme.bgBtnPrimary : ZeroTheme.bgBtnMuted)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(vm.showAccountManager ? ZeroTheme.cyan.opacity(0.55) : ZeroTheme.hairline, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(ZeroTheme.borderInner.opacity(0.65), lineWidth: 1)
        )
    }
}

struct AccountManagerCard: View {
    @ObservedObject var vm: DeployViewModel
    @State private var tokenInput: String = ""
    @State private var revealToken: Bool = false
    @State private var showGitHubTokenSafari: Bool = false
    @State private var confirmRemoveAccount: GitHubAccount? = nil

    private static let quickTokenURL = URL(
        string: "https://github.com/settings/tokens/new?description=ZERO-DEPLOY&scopes=repo,workflow,delete_repo"
    )!

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("TÀI KHOẢN GITHUB")
                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                    .foregroundColor(ZeroTheme.cyan)
                Spacer()
                if !vm.accounts.isEmpty {
                    Text("\(vm.accounts.count) TK · Keychain")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(ZeroTheme.textMuted)
                }
            }

            Rectangle()
                .fill(ZeroTheme.hairline)
                .frame(height: 1)

            // Danh sách tài khoản đã lưu (chạm 1 lần để đổi tài khoản ngay)
            if !vm.accounts.isEmpty {
                VStack(spacing: 7) {
                    ForEach(vm.accounts) { acc in
                        let isActive = vm.activeAccount?.id == acc.id
                        HStack(spacing: 10) {
                            Button(action: { vm.switchAccount(acc) }) {
                                HStack(spacing: 9) {
                                    Circle()
                                        .fill(isActive ? ZeroTheme.green : ZeroTheme.barTrack)
                                        .frame(width: 8, height: 8)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("@\(acc.login)")
                                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                            .foregroundColor(isActive ? ZeroTheme.textWhite : ZeroTheme.textPrimary)
                                        Text(acc.maskedToken)
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundColor(ZeroTheme.textMuted)
                                    }
                                    Spacer()
                                    if isActive {
                                        Text("Đang dùng")
                                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                                            .foregroundColor(ZeroTheme.green)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(ZeroTheme.badgeGreenBg)
                                            .clipShape(Capsule())
                                    }
                                }
                            }
                            .buttonStyle(.plain)

                            Button(action: { ZeroHaptics.light(); confirmRemoveAccount = acc }) {
                                Image(systemName: "trash")
                                    .font(.system(size: 12))
                                    .foregroundColor(ZeroTheme.red.opacity(0.9))
                                    .frame(width: 30, height: 30)
                                    .background(ZeroTheme.badgeRedBg.opacity(0.75))
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(isActive ? ZeroTheme.bgInputActive : ZeroTheme.bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(isActive ? ZeroTheme.green.opacity(0.45) : ZeroTheme.hairline, lineWidth: 1)
                        )
                    }
                }

                if let rem = confirmRemoveAccount {
                    HStack(spacing: 8) {
                        Text("Gỡ @\(rem.login)?")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(ZeroTheme.red)
                        Spacer()
                        Button(action: {
                            confirmRemoveAccount = nil
                            vm.removeAccount(rem)
                        }) {
                            Text("Gỡ")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(ZeroTheme.red)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(ZeroTheme.badgeRedBg)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        Button(action: { confirmRemoveAccount = nil }) {
                            Text("Hủy")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(ZeroTheme.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(ZeroTheme.bgBtnMuted)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(9)
                    .background(ZeroTheme.bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }

                Rectangle()
                    .fill(ZeroTheme.hairline)
                    .frame(height: 1)
            }

            // Cách A: Nút mở thẳng trang tạo Token đã tích sẵn 3 quyền (repo + workflow + delete_repo)
            VStack(alignment: .leading, spacing: 8) {
                Button(action: {
                    ZeroHaptics.light()
                    showGitHubTokenSafari = true
                }) {
                    HStack(spacing: 9) {
                        Image(systemName: "wand.and.stars")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(ZeroTheme.cyan)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Lấy Token Nhanh (Tích sẵn quyền)")
                                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                .foregroundColor(ZeroTheme.textWhite)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Text("Generate → Copy → Đóng cửa sổ là tự nạp")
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

                // Hoặc dán thủ công
                HStack(spacing: 8) {
                    ZStack(alignment: .leading) {
                        if tokenInput.isEmpty {
                            Text("Hoặc dán ghp_... / github_pat_...")
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundColor(ZeroTheme.placeholder)
                                .allowsHitTesting(false)
                        }
                        if revealToken {
                            TextField("", text: $tokenInput)
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundColor(ZeroTheme.textWhite)
                                .tint(ZeroTheme.cyan)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled(true)
                        } else {
                            SecureField("", text: $tokenInput)
                                .font(.system(size: 12.5, design: .monospaced))
                                .foregroundColor(ZeroTheme.textWhite)
                                .tint(ZeroTheme.cyan)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled(true)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: 38)

                    if tokenInput.isEmpty {
                        Button(action: {
                            if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                               !clip.isEmpty {
                                ZeroHaptics.light()
                                tokenInput = clip
                                if clip.count >= 20 && (clip.hasPrefix("ghp_") || clip.hasPrefix("github_pat_")) {
                                    connectToken(clip)
                                }
                            } else {
                                ZeroHaptics.error()
                                vm.showToast("Bộ nhớ tạm đang trống", kind: .info, duration: 1.6)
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
                    } else {
                        Button(action: {
                            ZeroHaptics.light()
                            revealToken.toggle()
                        }) {
                            Image(systemName: revealToken ? "eye.slash" : "eye")
                                .font(.system(size: 13))
                                .foregroundColor(ZeroTheme.textMuted)
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 10)
                .background(ZeroTheme.bgInputActive)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(ZeroTheme.hairline, lineWidth: 1)
                )

                Button(action: {
                    connectToken(tokenInput)
                }) {
                    HStack(spacing: 7) {
                        if vm.isVerifyingAccount {
                            LiveSpinArc(color: ZeroTheme.green, size: 13)
                        } else {
                            Image(systemName: "key.fill")
                                .font(.system(size: 12))
                        }
                        Text(vm.isVerifyingAccount ? "Đang xác thực..." : "Lưu & Kết Nối GitHub")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.green)
                    .frame(maxWidth: .infinity)
                    .frame(height: 41)
                    .background(ZeroTheme.badgeGreenBg)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(ZeroTheme.green.opacity(0.5), lineWidth: 1)
                    )
                }
                .buttonStyle(ZeroScaleButtonStyle())
                .disabled(vm.isVerifyingAccount)
            }

            Rectangle()
                .fill(ZeroTheme.hairline)
                .frame(height: 1)

            // Quản lý bộ nhớ & dọn sạch file ẩn/tạm trên iPhone
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    HStack(spacing: 5) {
                        Image(systemName: "internaldrive.fill")
                            .font(.system(size: 11.5))
                            .foregroundColor(ZeroTheme.cyan)
                        Text("BỘ NHỚ & FILE TẠM")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.cyan)
                    }
                    Spacer()
                    Text("\(ByteFormatter.format(vm.storageStats.totalBytes)) · \(vm.storageStats.fileCount) tệp")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundColor(vm.storageStats.totalBytes > 25 * 1024 * 1024 ? ZeroTheme.amber : ZeroTheme.green)
                }

                Text("Tạm: \(ByteFormatter.format(vm.storageStats.tempBytes)) · Log: \(ByteFormatter.format(vm.storageStats.logsBytes)) · TXT: \(ByteFormatter.format(vm.storageStats.exportsBytes)) · Kho: \(ByteFormatter.format(vm.storageStats.downloadsBytes)) · IPA: \(ByteFormatter.format(vm.storageStats.ipaBytes))")
                    .font(.system(size: 9.8, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button(action: { vm.cleanAppStorage(keepLatestIPA: true) }) {
                        HStack(spacing: 5) {
                            if vm.isCleaningStorage {
                                LiveSpinArc(color: ZeroTheme.cyan, size: 11)
                            } else {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            Text("Dọn Rác (Giữ .ipa)")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .foregroundColor(ZeroTheme.cyan)
                        .frame(maxWidth: .infinity)
                        .frame(height: 35)
                        .background(ZeroTheme.bgBtnPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.45), lineWidth: 1))
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                    .disabled(vm.isCleaningStorage)

                    Button(action: { vm.cleanAppStorage(keepLatestIPA: false) }) {
                        Text("Dọn Hết")
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.amber)
                            .padding(.horizontal, 12)
                            .frame(height: 35)
                            .background(ZeroTheme.badgeAmberBg)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.amber.opacity(0.45), lineWidth: 1))
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                    .disabled(vm.isCleaningStorage)
                }

                Text("✓ Tự động xóa file tạm sau khi nạp .zip & giữ tối đa 2 bản log/.txt/.ipa cũ (không mất Token).")
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
            }
        }
        .onAppear {
            vm.refreshStorageStats()
        }
        .padding(14)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(ZeroTheme.borderInner.opacity(0.65), lineWidth: 1)
        )
        .sheet(isPresented: $showGitHubTokenSafari, onDismiss: {
            autoCatchGitHubTokenFromClipboard()
        }) {
            SafariSheet(url: Self.quickTokenURL) {
                showGitHubTokenSafari = false
            }
            .ignoresSafeArea()
        }
    }

    private func connectToken(_ raw: String) {
        vm.addAccount(rawToken: raw) {
            tokenInput = ""
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                vm.showAccountManager = false
            }
        }
    }

    private func autoCatchGitHubTokenFromClipboard() {
        guard let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              clip.count >= 20,
              (clip.hasPrefix("ghp_") || clip.hasPrefix("github_pat_")) else {
            return
        }
        tokenInput = clip
        let alreadyActive = vm.activeAccount?.token == clip
        if !alreadyActive {
            vm.showToast("✓ Đã tự bắt Token mới — Đang kết nối...", kind: .info, duration: 2.0)
            connectToken(clip)
        } else {
            vm.showToast("✓ Đã tự điền Token từ bộ nhớ tạm", kind: .ok, duration: 2.0)
        }
    }
}
