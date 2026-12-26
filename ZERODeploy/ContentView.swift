import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var vm = DeployViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            ZeroTheme.bgOuter
                .ignoresSafeArea()
                .onTapGesture {
                    dismissKeyboard()
                }

            VStack(spacing: 10) {
                DeployLogoCard()

                AccountCompactBar(vm: vm)

                // Tầng 3: Thanh đếm ngược 8 giây kèm nút QUAY LẠI đỏ luôn ghim cố định trên đầu
                if let countdown = vm.activeDeleteCountdown {
                    DestructiveCountdownBanner(countdown: countdown) {
                        vm.cancelActiveDeleteCountdown()
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                // Thanh Hoàn Tác 1 chạm cho Biến Render & Tệp GitHub vừa xóa/sửa
                if let undo = vm.undoBanner {
                    UndoActionBanner(
                        banner: undo,
                        onUndo: { vm.performUndoBannerAction() },
                        onDismiss: { vm.dismissUndoBanner() }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                }

                if let toast = vm.toast {
                    ZeroToastBanner(toast: toast)
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                }

                if vm.activeAccount != nil && !vm.showAccountManager {
                    tabBar
                }

                ScrollView(showsIndicators: false) {
                    Group {
                        if vm.activeAccount == nil || vm.showAccountManager {
                            AccountManagerCard(vm: vm)
                                .transition(.asymmetric(
                                    insertion: .opacity.combined(with: .move(edge: .top)),
                                    removal: .opacity
                                ))
                        } else {
                            switch vm.selectedTab {
                            case .iosBuild:
                                IOSBuilderCard(vm: vm)
                                    .transition(.opacity)
                            case .serverPush:
                                ServerDeployCard(vm: vm)
                                    .transition(.opacity)
                            case .render:
                                RenderPanelCard(vm: vm)
                                    .transition(.opacity)
                            case .neon:
                                NeonPanelCard(vm: vm)
                                    .transition(.opacity)
                            case .repos:
                                RepoExplorerCard(vm: vm)
                                    .transition(.opacity)
                            }
                        }
                    }
                    .padding(.bottom, 6)
                }
                .clipped()
                .scrollDismissesKeyboard(.interactively)
            }
            .padding(13)
            .background(ZeroTheme.bgOuter)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(ZeroTheme.borderOuter, lineWidth: 1)
            )
            .padding(.horizontal, 13)
            .padding(.top, 6)
            .padding(.bottom, 10)
        }
        .preferredColorScheme(.dark)
        .background(
            Color.clear
                .sheet(isPresented: $vm.showSourceExportSheet) {
                    SourceExportSheet(vm: vm)
                }
        )
        .sheet(item: $vm.pendingDeleteTarget) { target in
            makeDeleteSheet(for: target)
        }
        .onOpenURL { url in
            vm.handleIncomingExternalURL(url)
        }
        .onChange(of: scenePhase) { newPhase in
            vm.handleScenePhaseChange(newPhase)
        }
    }

    private var tabBar: some View {
        HStack(spacing: 5) {
            ForEach(DeployTab.allCases) { tab in
                let active = vm.selectedTab == tab
                let accent = tab == .neon ? ZeroTheme.green : ZeroTheme.cyan
                Button(action: {
                    ZeroHaptics.selection()
                    dismissKeyboard()
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
                        vm.selectedTab = tab
                    }
                }) {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 11.5, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: active ? .bold : .medium, design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundColor(active ? accent : ZeroTheme.textMuted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(active ? (tab == .neon ? ZeroTheme.badgeGreenBg : ZeroTheme.bgBtnPrimary) : ZeroTheme.bgInner)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(active ? accent.opacity(0.6) : ZeroTheme.borderInner.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func makeDeleteSheet(for target: DestructiveActionTarget) -> some View {
        let suspendAlt: (() -> Void)?
        if case .renderService = target {
            suspendAlt = {
                vm.pendingDeleteTarget = nil
                vm.toggleSuspendSelectedRenderService()
            }
        } else {
            suspendAlt = nil
        }
        return TypeToConfirmDeleteSheet(
            target: target,
            onSuspendAlternative: suspendAlt,
            onConfirmCountdown: {
                vm.confirmAndStartDeleteCountdown(target)
            },
            onCancel: {
                vm.pendingDeleteTarget = nil
            }
        )
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
