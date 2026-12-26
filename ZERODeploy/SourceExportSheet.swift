import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum ActiveSourceExportModal: Identifiable {
    case pickZip
    case share([URL])

    var id: String {
        switch self {
        case .pickZip:
            return "pick_zip_for_txt"
        case .share(let urls):
            return "share_txt_\(urls.count)_\(urls.first?.lastPathComponent ?? "")"
        }
    }
}

struct SourceExportSheet: View {
    @ObservedObject var vm: DeployViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var activeModal: ActiveSourceExportModal? = nil

    var body: some View {
        NavigationView {
            ZStack {
                ZeroTheme.bgOuter.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        introBanner
                        sourcePickerSection
                        splitModeSection

                        if vm.isExportingSourceTxt {
                            loadingCard
                        } else if let bundle = vm.sourceExportBundle {
                            resultCard(bundle)
                        } else {
                            emptyHintCard
                        }
                    }
                    .padding(14)
                    .padding(.bottom, 16)
                }
            }
            .navigationTitle("Xuất Mã Nguồn (.txt)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Đóng") { dismiss() }
                        .foregroundColor(ZeroTheme.cyan)
                }
            }
        }
        .navigationViewStyle(.stack)
        .preferredColorScheme(.dark)
        .sheet(item: $activeModal) { modal in
            switch modal {
            case .pickZip:
                ZeroDocumentPicker(
                    contentTypes: [UTType.zip, UTType.archive, UTType.data],
                    allowsMultipleSelection: false
                ) { urls in
                    if let first = urls.first {
                        vm.importZipForSourceExport(url: first)
                    }
                }
                .ignoresSafeArea()
            case .share(let urls):
                ShareSheet(items: urls)
            }
        }
    }

    private var introBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "doc.text.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(ZeroTheme.green)
            VStack(alignment: .leading, spacing: 3) {
                Text("TRÍCH XUẤT TRỌN BỘ CODE RA .TXT")
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundColor(ZeroTheme.textWhite)
                Text("Chọn gói .zip bất kỳ (không cần project.yml) hoặc xuất thẳng từ tab Kho — tự lọc code sạch & chia gọn để AI đọc đủ 100%.")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(ZeroTheme.green.opacity(0.35), lineWidth: 1)
        )
    }

    private var sourcePickerSection: some View {
        VStack(spacing: 8) {
            Button(action: {
                ZeroHaptics.light()
                activeModal = .pickZip
            }) {
                HStack(spacing: 10) {
                    Image(systemName: "doc.zipper")
                        .font(.system(size: 17))
                        .foregroundColor(ZeroTheme.cyan)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Chọn gói .zip bất kỳ từ Tệp")
                            .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                        Text("Hỗ trợ Tải về · iCloud · a-Shell · mọi dự án")
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                    }
                    Spacer()
                    Image(systemName: "folder.badge.plus")
                        .font(.system(size: 14))
                        .foregroundColor(ZeroTheme.cyan)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(ZeroTheme.bgInner)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(ZeroTheme.cyan.opacity(0.45), lineWidth: 1)
                )
            }
            .buttonStyle(ZeroScaleButtonStyle())
            .disabled(vm.isExportingSourceTxt)

            if !vm.iosStagedFiles.isEmpty && !vm.iosZipName.isEmpty {
                Button(action: {
                    vm.exportCurrentStagedIOSZipToTxt()
                }) {
                    HStack(spacing: 7) {
                        Image(systemName: "bolt.circle.fill")
                            .font(.system(size: 13))
                            .foregroundColor(ZeroTheme.green)
                        Text("Xuất gói đang nạp: \(vm.iosZipName)")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(ZeroTheme.green)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                    }
                    .padding(.horizontal, 11)
                    .frame(height: 36)
                    .background(ZeroTheme.badgeGreenBg.opacity(0.75))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(ZeroTheme.green.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(ZeroScaleButtonStyle())
                .disabled(vm.isExportingSourceTxt)
            }
        }
    }

    private var splitModeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("CHẾ ĐỘ XUẤT FILE .TXT")
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundColor(ZeroTheme.textMuted)

            HStack(spacing: 8) {
                ForEach(SourceExportSplitMode.allCases) { mode in
                    let active = vm.sourceExportSplitMode == mode
                    Button(action: {
                        ZeroHaptics.selection()
                        vm.regenerateSourceExport(mode: mode)
                    }) {
                        Text(mode.rawValue)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(active ? ZeroTheme.cyan : ZeroTheme.textMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                            .frame(maxWidth: .infinity)
                            .frame(height: 35)
                            .background(active ? ZeroTheme.bgBtnPrimary : ZeroTheme.bgInner)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .stroke(active ? ZeroTheme.cyan.opacity(0.6) : ZeroTheme.hairline, lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(vm.isExportingSourceTxt)
                }
            }
        }
    }

    private var loadingCard: some View {
        HStack(spacing: 10) {
            LiveSpinArc(color: ZeroTheme.cyan, size: 16)
            Text(vm.sourceExportStatus.isEmpty ? "Đang giải nén & gom mã nguồn..." : vm.sourceExportStatus)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundColor(ZeroTheme.textPrimary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.4), lineWidth: 1))
    }

    private var emptyHintCard: some View {
        VStack(spacing: 6) {
            Image(systemName: "tray")
                .font(.system(size: 22))
                .foregroundColor(ZeroTheme.textMuted)
            Text("Chưa có gói nào được trích xuất")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundColor(ZeroTheme.textPrimary)
            Text("Bấm nút Chọn gói .zip ở trên, hoặc vào tab Kho → bấm 'Xuất .txt (AI)' trên bất kỳ kho GitHub nào.")
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundColor(ZeroTheme.textMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 14)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
    }

    private func resultCard(_ bundle: SourceExportBundle) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 16))
                    .foregroundColor(ZeroTheme.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text(bundle.projectName)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .lineLimit(1)
                    Text("\(bundle.textFileCount) tệp code · \(bundle.binaryFileCount) ảnh/nhị phân · \(ByteFormatter.format(bundle.totalTextBytes))")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(ZeroTheme.green)
                        .lineLimit(1)
                }
                Spacer()
            }

            // Nút Chia sẻ / Lưu tất cả các file .txt cùng lúc
            Button(action: {
                ZeroHaptics.light()
                activeModal = .share(bundle.parts.map { $0.url })
            }) {
                HStack(spacing: 7) {
                    Image(systemName: "square.and.arrow.up.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text(bundle.parts.count == 1
                         ? "Lưu / Gửi file .txt ngay"
                         : "Lưu / Chia sẻ tất cả (\(bundle.parts.count) file .txt)")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .foregroundColor(ZeroTheme.green)
                .frame(maxWidth: .infinity)
                .frame(height: 43)
                .background(ZeroTheme.badgeGreenBg)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(ZeroTheme.green.opacity(0.6), lineWidth: 1)
                )
            }
            .buttonStyle(ZeroScaleButtonStyle())

            // Danh sách từng phần .txt
            VStack(spacing: 8) {
                ForEach(bundle.parts) { part in
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 8) {
                            Image(systemName: "doc.plaintext.fill")
                                .font(.system(size: 13))
                                .foregroundColor(ZeroTheme.cyan)
                            VStack(alignment: .leading, spacing: 1.5) {
                                Text(part.fileName)
                                    .font(.system(size: 11.8, weight: .bold, design: .monospaced))
                                    .foregroundColor(ZeroTheme.textWhite)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text("Phần \(part.partIndex)/\(part.totalParts) · \(part.fileCount) tệp · \(ByteFormatter.format(part.sizeBytes))")
                                    .font(.system(size: 10.2, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundColor(ZeroTheme.textMuted)
                            }
                            Spacer(minLength: 4)
                        }

                        if !part.includedPaths.isEmpty {
                            let previewNames = part.includedPaths.prefix(3).map { ($0 as NSString).lastPathComponent }
                            let extra = part.includedPaths.count - previewNames.count
                            Text(previewNames.joined(separator: ", ") + (extra > 0 ? " + \(extra) tệp" : ""))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(ZeroTheme.textMuted)
                                .lineLimit(2)
                        }

                        HStack(spacing: 8) {
                            Button(action: { vm.copySourceExportPart(part) }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 10.5))
                                    Text("Copy")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                }
                                .foregroundColor(ZeroTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 31)
                                .background(ZeroTheme.bgBtnMuted)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                            }
                            .buttonStyle(ZeroScaleButtonStyle())

                            Button(action: {
                                ZeroHaptics.light()
                                activeModal = .share([part.url])
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.system(size: 10.5, weight: .bold))
                                    Text("Gửi / Lưu")
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                }
                                .foregroundColor(ZeroTheme.cyan)
                                .frame(maxWidth: .infinity)
                                .frame(height: 31)
                                .background(ZeroTheme.bgBtnPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.5), lineWidth: 1))
                            }
                            .buttonStyle(ZeroScaleButtonStyle())
                        }
                    }
                    .padding(10)
                    .background(ZeroTheme.bgOuter.opacity(0.8))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 11))
                    .foregroundColor(ZeroTheme.amber)
                Text("Đã lưu sẵn: Tệp → ZERO DEPLOY → AI_Exports → \(bundle.projectName)")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(ZeroTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, 2)
        }
        .padding(12)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(ZeroTheme.green.opacity(0.45), lineWidth: 1)
        )
    }
}
