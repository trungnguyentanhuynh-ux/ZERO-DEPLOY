import SwiftUI
import UIKit

struct ActionLogViewerSheet: View {
    @ObservedObject var vm: DeployViewModel
    let onShareZip: (URL) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var searchText: String = ""
    @State private var errorsOnly: Bool = true

    private var sourceLines: [String] {
        if errorsOnly && !vm.extractedErrorLines.isEmpty {
            return vm.extractedErrorLines
        }
        return vm.fullBuildLogText.components(separatedBy: .newlines)
    }

    private var filteredLines: [String] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return sourceLines }
        return sourceLines.filter { $0.lowercased().contains(q) }
    }

    var body: some View {
        NavigationView {
            ZStack {
                ZeroTheme.bgOuter.ignoresSafeArea()
                VStack(spacing: 10) {
                    // Header info + Mode Switch
                    HStack(spacing: 8) {
                        Button(action: { ZeroHaptics.selection(); errorsOnly = true }) {
                            Text("Chỉ Lỗi (\(vm.extractedErrorLines.count))")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(errorsOnly ? ZeroTheme.red : ZeroTheme.textMuted)
                                .frame(maxWidth: .infinity).frame(height: 34)
                                .background(errorsOnly ? ZeroTheme.badgeRedBg : ZeroTheme.bgInner)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(errorsOnly ? ZeroTheme.red.opacity(0.6) : ZeroTheme.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)

                        Button(action: { ZeroHaptics.selection(); errorsOnly = false }) {
                            Text("Toàn Bộ Log")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(!errorsOnly ? ZeroTheme.cyan : ZeroTheme.textMuted)
                                .frame(maxWidth: .infinity).frame(height: 34)
                                .background(!errorsOnly ? ZeroTheme.bgBtnPrimary : ZeroTheme.bgInner)
                                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(!errorsOnly ? ZeroTheme.cyan.opacity(0.6) : ZeroTheme.hairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 8)

                    // Search Bar
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                            .foregroundColor(ZeroTheme.textMuted)
                        TextField("Tìm trong log (error:, .swift, warning...)", text: $searchText)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(ZeroTheme.textWhite)
                            .autocorrectionDisabled(true)
                            .textInputAutocapitalization(.never)
                        if !searchText.isEmpty {
                            Button(action: { searchText = "" }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(ZeroTheme.textMuted)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 11)
                    .frame(height: 36)
                    .background(ZeroTheme.bgInner)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                    .padding(.horizontal, 14)

                    // Log Content
                    ScrollView(showsIndicators: true) {
                        LazyVStack(alignment: .leading, spacing: 5) {
                            ForEach(Array(filteredLines.enumerated()), id: \.offset) { idx, line in
                                Text(line)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(lineColor(line))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .textSelection(.enabled)
                                    .id(idx)
                            }
                        }
                        .padding(12)
                    }
                    .background(ZeroTheme.bgInner)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
                    .padding(.horizontal, 14)

                    // Bottom Action Bar
                    HStack(spacing: 9) {
                        Button(action: {
                            let payload = filteredLines.joined(separator: "\n")
                            UIPasteboard.general.string = payload
                            ZeroHaptics.success()
                            vm.showToast("✓ Đã copy \(filteredLines.count) dòng log!", kind: .ok)
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: "doc.on.doc.fill").font(.system(size: 11.5))
                                Text("Copy Đang Xem").font(.system(size: 12, weight: .bold, design: .monospaced))
                            }
                            .foregroundColor(ZeroTheme.green)
                            .frame(maxWidth: .infinity).frame(height: 40)
                            .background(ZeroTheme.badgeGreenBg)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.green.opacity(0.5), lineWidth: 1))
                        }
                        .buttonStyle(.plain)

                        if let zipURL = vm.latestActionLogsZipURL {
                            Button(action: {
                                ZeroHaptics.light()
                                dismiss()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                    onShareZip(zipURL)
                                }
                            }) {
                                HStack(spacing: 6) {
                                    Image(systemName: "square.and.arrow.up").font(.system(size: 11.5))
                                    Text("Gửi .zip").font(.system(size: 12, weight: .bold, design: .monospaced))
                                }
                                .foregroundColor(ZeroTheme.cyan)
                                .padding(.horizontal, 14).frame(height: 40)
                                .background(ZeroTheme.bgBtnPrimary)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(ZeroTheme.cyan.opacity(0.5), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                }
            }
            .navigationTitle("Log Phiên #\(vm.latestActionRunId ?? 0)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Đóng") { dismiss() }
                        .foregroundColor(ZeroTheme.cyan)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func lineColor(_ line: String) -> Color {
        let low = line.lowercased()
        if low.contains("error:") || low.contains("build failed") || low.contains("##[error]") {
            return ZeroTheme.red
        }
        if low.contains("warning:") || low.contains("note:") {
            return ZeroTheme.amber
        }
        if low.contains("succeeded") || low.contains("✓") {
            return ZeroTheme.green
        }
        return ZeroTheme.textPrimary
    }
}

struct ActionRunsHistorySheet: View {
    @ObservedObject var vm: DeployViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ZStack {
                ZeroTheme.bgOuter.ignoresSafeArea()
                VStack(spacing: 10) {
                    HStack {
                        Text(vm.iosSelectedRepo?.fullName ?? "Chưa chọn kho")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .foregroundColor(ZeroTheme.cyan)
                            .lineLimit(1)
                        Spacer()
                        Button(action: { vm.loadRecentWorkflowRuns() }) {
                            HStack(spacing: 4) {
                                if vm.isLoadingRecentRuns {
                                    LiveSpinArc(color: ZeroTheme.cyan, size: 11)
                                } else {
                                    Image(systemName: "arrow.clockwise").font(.system(size: 11, weight: .semibold))
                                }
                                Text("Làm mới").font(.system(size: 11, design: .monospaced))
                            }
                            .foregroundColor(ZeroTheme.cyan)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 10)

                    if vm.isLoadingRecentRuns && vm.recentWorkflowRuns.isEmpty {
                        Spacer()
                        HStack(spacing: 8) {
                            LiveSpinArc(color: ZeroTheme.cyan, size: 14)
                            Text("Đang tải lịch sử Actions...")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(ZeroTheme.textMuted)
                        }
                        Spacer()
                    } else if vm.recentWorkflowRuns.isEmpty {
                        Spacer()
                        Text("Chưa có phiên đúc nào trên kho này")
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(ZeroTheme.textMuted)
                        Spacer()
                    } else {
                        ScrollView(showsIndicators: false) {
                            LazyVStack(spacing: 9) {
                                ForEach(vm.recentWorkflowRuns) { run in
                                    runRowCard(run)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.bottom, 18)
                        }
                    }
                }
            }
            .navigationTitle("Lịch Sử Phiên Đúc")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Đóng") { dismiss() }
                        .foregroundColor(ZeroTheme.cyan)
                }
            }
            .onAppear {
                vm.loadRecentWorkflowRuns()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func runRowCard(_ run: GitHubWorkflowRun) -> some View {
        let isOK = run.status == "completed" && run.conclusion == "success"
        let isRunning = run.status != "completed"
        let statusColor: Color = isRunning ? ZeroTheme.amber : (isOK ? ZeroTheme.green : ZeroTheme.red)
        let statusText: String = isRunning ? run.status.uppercased() : (run.conclusion.isEmpty ? "DONE" : run.conclusion.uppercased())
        let shortSha = String(run.headSha.prefix(7))

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text("#\(run.id) · \(run.name)")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(ZeroTheme.textWhite)
                        .lineLimit(1)
                    Text("Commit \(shortSha) · \(shortTime(run.createdAt))")
                        .font(.system(size: 10.2, design: .monospaced))
                        .foregroundColor(ZeroTheme.textMuted)
                }
                Spacer()
                Text(statusText)
                    .font(.system(size: 9.8, weight: .bold, design: .monospaced))
                    .foregroundColor(statusColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(statusColor.opacity(0.15))
                    .clipShape(Capsule())
            }

            HStack(spacing: 7) {
                if !isRunning {
                    Button(action: {
                        dismiss()
                        vm.fetchActionLogs(forRunId: run.id)
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.text.magnifyingglass").font(.system(size: 10.5))
                            Text("Tải Log").font(.system(size: 10.8, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(ZeroTheme.amber)
                        .frame(maxWidth: .infinity).frame(height: 32)
                        .background(ZeroTheme.badgeAmberBg)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                if isOK || isRunning {
                    Button(action: {
                        dismiss()
                        vm.fetchIPAFromSpecificRun(run)
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: isRunning ? "eye.fill" : "icloud.and.arrow.down").font(.system(size: 10.5))
                            Text(isRunning ? "Theo dõi" : "Tải IPA").font(.system(size: 10.8, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(ZeroTheme.cyan)
                        .frame(maxWidth: .infinity).frame(height: 32)
                        .background(ZeroTheme.bgBtnPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                if !isRunning {
                    Button(action: {
                        dismiss()
                        vm.rerunWorkflowRun(runId: run.id)
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise").font(.system(size: 10.5))
                            Text("Đúc Lại").font(.system(size: 10.8, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(ZeroTheme.green)
                        .frame(maxWidth: .infinity).frame(height: 32)
                        .background(ZeroTheme.badgeGreenBg)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(11)
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(ZeroTheme.hairline, lineWidth: 1))
    }

    private func shortTime(_ iso: String) -> String {
        let clean = iso.replacingOccurrences(of: "T", with: " ").replacingOccurrences(of: "Z", with: "")
        return String(clean.prefix(16))
    }
}
