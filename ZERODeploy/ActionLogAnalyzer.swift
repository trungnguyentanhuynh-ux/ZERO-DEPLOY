import Foundation

struct AnalyzedActionLog: Sendable {
    let runId: Int
    let repoFullName: String
    let buildLogFileName: String
    let errorCount: Int
    let errorLines: [String]
    let summaryText: String
    let fullLogText: String
}

enum ActionLogAnalyzer {
    /// Giải nén file logs.zip của GitHub Actions, tự tìm bước biên dịch bị lỗi và trích xuất gọn các dòng error:
    static func analyze(zipData: Data, runId: Int, repoFullName: String) throws -> AnalyzedActionLog {
        let entries = try ZeroZipReader.extractEntries(from: zipData, stripSingleWrapperDir: false)
        let txtEntries = entries.filter { $0.relativePath.lowercased().hasSuffix(".txt") }

        guard !txtEntries.isEmpty else {
            return AnalyzedActionLog(
                runId: runId,
                repoFullName: repoFullName,
                buildLogFileName: "logs.zip",
                errorCount: 0,
                errorLines: ["Không tìm thấy tệp .txt bên trong gói log."],
                summaryText: "[\(repoFullName) #\(runId)] Không tìm thấy tệp .txt trong gói log.",
                fullLogText: ""
            )
        }

        // Ưu tiên tệp log bước Build / Xcode / Compile có chứa lỗi
        let scored = txtEntries.map { entry -> (StagedFile, String, Int) in
            let text = String(data: entry.data, encoding: .utf8)
                ?? String(data: entry.data, encoding: .isoLatin1)
                ?? ""
            let lowName = entry.relativePath.lowercased()
            let lowText = text.lowercased()
            var score = 0
            if lowName.contains("build") || lowName.contains("xcode") || lowName.contains("compile") { score += 50 }
            if lowName.contains("0_") { score -= 10 } // Ưu tiên tệp bước con chi tiết hơn file tổng
            if lowText.contains(": error:") { score += 100 }
            if lowText.contains("** build failed **") { score += 80 }
            if lowText.contains("##[error]") { score += 40 }
            if lowText.contains("xcodegen") && lowText.contains("error") { score += 60 }
            return (entry, text, score)
        }
        .sorted { $0.2 > $1.2 }

        let primary = scored[0]
        let fileName = (primary.0.relativePath as NSString).lastPathComponent
        let rawLines = primary.1.components(separatedBy: .newlines)

        var extracted: [String] = []
        var seen: Set<String> = []
        var primaryErrCount = 0

        for idx in 0..<rawLines.count {
            let clean = stripTimestamp(rawLines[idx])
            let low = clean.lowercased()
            let isSwiftOrXcodeErr = low.contains(": error:")
                || low.contains("error: ")
                || low.contains("##[error]")
                || low.contains("** build failed **")
                || low.contains("xcodegen") && low.contains("error")

            if isSwiftOrXcodeErr {
                let compact = shortenRunnerPath(clean)
                if !compact.isEmpty && seen.insert(compact).inserted {
                    extracted.append(compact)
                    if low.contains(": error:") || low.contains("##[error]") {
                        primaryErrCount += 1
                    }
                }
                // Lấy thêm 1-2 dòng ngữ cảnh (dòng code bị lỗi hoặc note: ngay sau error)
                if low.contains(": error:") {
                    for offset in 1...2 {
                        let nextIdx = idx + offset
                        guard nextIdx < rawLines.count else { break }
                        let nextClean = stripTimestamp(rawLines[nextIdx])
                        let trimmed = nextClean.trimmingCharacters(in: .whitespaces)
                        if trimmed.isEmpty || trimmed.hasPrefix("SwiftCompile ") || trimmed.hasPrefix("CompileSwift ") {
                            break
                        }
                        if trimmed.contains("^") || trimmed.contains("~") {
                            continue
                        }
                        let nextCompact = shortenRunnerPath(nextClean)
                        if nextCompact.count <= 220 && seen.insert("ctx:\(nextCompact)").inserted {
                            extracted.append("  ↳ \(nextCompact)")
                        }
                    }
                }
            }
        }

        // Fallback nếu không bắt được dòng `: error:` rõ ràng -> trích 20 dòng cuối có nội dung
        if extracted.isEmpty {
            let tail = rawLines
                .map { shortenRunnerPath(stripTimestamp($0)) }
                .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                .suffix(20)
            extracted = Array(tail)
        }

        let cappedDisplay = Array(extracted.prefix(40))
        let header = "=== LỖI BUILD \(repoFullName) (#\(runId)) · \(fileName) ==="
        let summary = ([header] + cappedDisplay).joined(separator: "\n")

        // Tạo bản full log đã gọn timestamp (giới hạn 1200 dòng cuối để xem mượt trên iPhone)
        let fullCleanLines = rawLines
            .suffix(1200)
            .map { shortenRunnerPath(stripTimestamp($0)) }
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let fullText = fullCleanLines.joined(separator: "\n")

        return AnalyzedActionLog(
            runId: runId,
            repoFullName: repoFullName,
            buildLogFileName: fileName,
            errorCount: max(primaryErrCount, extracted.isEmpty ? 0 : 1),
            errorLines: cappedDisplay,
            summaryText: summary,
            fullLogText: fullText
        )
    }

    private static func stripTimestamp(_ line: String) -> String {
        // GitHub Actions log bắt đầu bằng: 2026-12-24T11:06:42.6702400Z ...
        guard line.count > 28 else { return line }
        let idx10 = line.index(line.startIndex, offsetBy: 10)
        if line[idx10] == "T", let zSpace = line.range(of: "Z ") {
            let dist = line.distance(from: line.startIndex, to: zSpace.lowerBound)
            if dist >= 19 && dist <= 32 {
                return String(line[zSpace.upperBound...])
            }
        }
        return line
    }

    private static func shortenRunnerPath(_ line: String) -> String {
        if let range = line.range(of: "/Users/runner/work/") {
            let after = line[range.upperBound...]
            let comps = after.split(separator: "/", maxSplits: 2, omittingEmptySubsequences: true)
            if comps.count == 3 {
                return String(line[..<range.lowerBound]) + String(comps[2])
            }
        }
        return line
    }
}
