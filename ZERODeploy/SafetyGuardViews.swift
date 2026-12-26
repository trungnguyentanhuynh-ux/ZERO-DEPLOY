import SwiftUI

/// Thanh đếm ngược 8 giây ghim cố định trên đầu màn hình trước khi gửi lệnh DELETE vĩnh viễn.
/// Bấm nút "↩ QUAY LẠI" bất cứ lúc nào sẽ hủy sạch lệnh xóa, không đụng tới máy chủ.
struct DestructiveCountdownBanner: View {
    let countdown: PendingDestructiveCountdown
    let onCancel: () -> Void

    private var progress: Double {
        guard countdown.totalSeconds > 0 else { return 0 }
        return Double(countdown.secondsLeft) / Double(countdown.totalSeconds)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(ZeroTheme.red)

                VStack(alignment: .leading, spacing: 2) {
                    Text("SẮP XÓA \(countdown.target.categoryLabel.uppercased()) TRONG \(countdown.secondsLeft)s")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundColor(ZeroTheme.red)
                        .lineLimit(1)
                    Text(countdown.target.exactName)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button(action: onCancel) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("QUAY LẠI")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                    }
                    .foregroundColor(ZeroTheme.textWhite)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(ZeroTheme.red)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
                .buttonStyle(ZeroScaleButtonStyle())
            }

            SmoothProgressBar(progress: progress, color: ZeroTheme.red, shimmering: true)
        }
        .padding(11)
        .background(ZeroTheme.badgeRedBg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(ZeroTheme.red.opacity(0.75), lineWidth: 1.2)
        )
    }
}

/// Thanh Hoàn Tác 1 chạm ngay sau khi xóa/sửa Biến Render hoặc xóa tệp GitHub.
struct UndoActionBanner: View {
    let banner: UndoBannerState
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "arrow.uturn.backward.circle.fill")
                .font(.system(size: 14))
                .foregroundColor(ZeroTheme.amber)

            Text(banner.message)
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundColor(ZeroTheme.textWhite)
                .lineLimit(2)

            Spacer(minLength: 4)

            Button(action: onUndo) {
                Text(banner.buttonTitle)
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundColor(ZeroTheme.green)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(ZeroTheme.badgeGreenBg)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(ZeroTheme.green.opacity(0.55), lineWidth: 1)
                    )
            }
            .buttonStyle(ZeroScaleButtonStyle())

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(ZeroTheme.textMuted)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .background(ZeroTheme.badgeAmberBg)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(ZeroTheme.amber.opacity(0.55), lineWidth: 1)
        )
    }
}

/// Nút Khóa Xóa An Toàn dùng chung trong Render / Neon / Kho GitHub
struct SafeDeleteLockButton: View {
    let locked: Bool
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 4) {
                Image(systemName: locked ? "lock.shield.fill" : "lock.open.fill")
                    .font(.system(size: 10.5, weight: .bold))
                Text(locked ? "Khóa xóa" : "Đang mở xóa")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
            }
            .foregroundColor(locked ? ZeroTheme.green : ZeroTheme.red)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(locked ? ZeroTheme.badgeGreenBg : ZeroTheme.badgeRedBg)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke((locked ? ZeroTheme.green : ZeroTheme.red).opacity(0.45), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

/// Hộp thoại bắt buộc gõ chính xác tên tài nguyên trước khi kích hoạt đếm ngược 8 giây.
struct TypeToConfirmDeleteSheet: View {
    let target: DestructiveActionTarget
    let onSuspendAlternative: (() -> Void)?
    let onConfirmCountdown: () -> Void
    let onCancel: () -> Void

    @State private var typedName: String = ""

    private var isExactMatch: Bool {
        typedName.trimmingCharacters(in: .whitespacesAndNewlines) == target.exactName
    }

    var body: some View {
        ZStack {
            ZeroTheme.bgOuter.ignoresSafeArea()

            VStack(spacing: 14) {
                HStack {
                    HStack(spacing: 7) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(ZeroTheme.red)
                        Text("XÁC NHẬN XÓA AN TOÀN")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.red)
                    }
                    Spacer()
                    Button(action: onCancel) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 19))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                }

                Rectangle()
                    .fill(ZeroTheme.hairline)
                    .frame(height: 1)

                VStack(alignment: .leading, spacing: 8) {
                    Text(target.categoryLabel.uppercased())
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.amber)
                    Text(target.exactName)
                        .font(.system(size: 15, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                    Text(target.warningDetail)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(ZeroTheme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(ZeroTheme.bgInner)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(ZeroTheme.red.opacity(0.45), lineWidth: 1)
                )

                // Lối thoát an toàn cho Render Service: Tạm dừng thay vì Xóa vĩnh viễn
                if let suspendAction = onSuspendAlternative {
                    Button(action: suspendAction) {
                        HStack(spacing: 7) {
                            Image(systemName: "pause.circle.fill")
                                .font(.system(size: 14))
                            Text("Khuyên dùng: Tạm Dừng (bật lại được)")
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(ZeroTheme.amber)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(ZeroTheme.badgeAmberBg)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(ZeroTheme.amber.opacity(0.55), lineWidth: 1)
                        )
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Gõ chính xác tên '\(target.exactName)' để mở đếm ngược 8 giây:")
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundColor(ZeroTheme.textMuted)

                    TextField(target.exactName, text: $typedName)
                        .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .tint(ZeroTheme.red)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .background(ZeroTheme.bgInputActive)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(isExactMatch ? ZeroTheme.red : ZeroTheme.hairline, lineWidth: 1)
                        )
                }

                Text("Sau khi bấm xóa, app vẫn chờ 8 giây kèm nút QUAY LẠI đỏ trên đầu màn hình để ní hủy kịp nếu đổi ý.")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(ZeroTheme.cyan)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 10) {
                    Button(action: onCancel) {
                        Text("Giữ Lại (Hủy)")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                            .frame(maxWidth: .infinity)
                            .frame(height: 43)
                            .background(ZeroTheme.bgBtnMuted)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(ZeroScaleButtonStyle())

                    Button(action: onConfirmCountdown) {
                        Text("Xóa (Đếm 8s)")
                            .font(.system(size: 13, weight: .bold, design: .monospaced))
                            .foregroundColor(isExactMatch ? ZeroTheme.textWhite : ZeroTheme.textMuted)
                            .frame(maxWidth: .infinity)
                            .frame(height: 43)
                            .background(isExactMatch ? ZeroTheme.red : ZeroTheme.bgInput)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(ZeroScaleButtonStyle())
                    .disabled(!isExactMatch)
                }

                Spacer()
            }
            .padding(18)
        }
        .preferredColorScheme(.dark)
    }
}
