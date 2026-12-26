import Foundation

struct TurboOptimizationReport: Sendable {
    let files: [StagedFile]
    let notes: [String]
}

/// Tự động bơm bộ cờ biên dịch siêu tốc (chuẩn ZERO STUDIO) vào gói .zip iOS trước khi đẩy lên GitHub:
/// - `SWIFT_COMPILATION_MODE=singlefile` (biên dịch song song từng file)
/// - `SWIFT_OPTIMIZATION_LEVEL=-Onone` & `GCC_OPTIMIZATION_LEVEL=0`
/// - `DEBUG_INFORMATION_FORMAT=dwarf` (không tạo gói dSYM thừa)
/// - `-jobs "$(sysctl -n hw.ncpu)"` (tận dụng 100% nhân CPU máy ảo macOS)
/// - `HOMEBREW_NO_AUTO_UPDATE=1` & `zip -qry` (bỏ cập nhật brew & nén siêu nhanh)
enum TurboBuildOptimizer {
    static func optimize(files: [StagedFile]) -> TurboOptimizationReport {
        var output: [StagedFile] = []
        var notes: [String] = []

        for file in files {
            let low = file.relativePath.lowercased()
            if low == "project.yml" {
                let res = optimizeProjectYml(file)
                output.append(res.file)
                if let note = res.note { notes.append(note) }
            } else if low.hasPrefix(".github/workflows/") && (low.hasSuffix(".yml") || low.hasSuffix(".yaml")) {
                let res = optimizeWorkflowYml(file)
                output.append(res.file)
                notes.append(contentsOf: res.notes)
            } else {
                output.append(file)
            }
        }

        return TurboOptimizationReport(files: output, notes: notes)
    }

    private static func optimizeProjectYml(_ file: StagedFile) -> (file: StagedFile, note: String?) {
        guard let text = String(data: file.data, encoding: .utf8) else {
            return (file, nil)
        }
        if text.contains("SWIFT_COMPILATION_MODE") && text.contains("SWIFT_OPTIMIZATION_LEVEL") {
            return (file, nil)
        }

        let lines = text.components(separatedBy: "\n")
        var result: [String] = []
        var inRootSettings = false
        var injected = false

        for line in lines {
            result.append(line)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("settings:") {
                inRootSettings = true
                continue
            }
            if !line.hasPrefix(" ") && !line.hasPrefix("\t") && !trimmed.isEmpty {
                inRootSettings = false
            }
            if inRootSettings && !injected && trimmed == "base:" {
                let indentCount = line.prefix(while: { $0 == " " }).count
                let childIndent = String(repeating: " ", count: indentCount + 2)
                if !text.contains("SWIFT_COMPILATION_MODE") {
                    result.append("\(childIndent)SWIFT_COMPILATION_MODE: singlefile")
                }
                if !text.contains("SWIFT_OPTIMIZATION_LEVEL") {
                    result.append("\(childIndent)SWIFT_OPTIMIZATION_LEVEL: \"-Onone\"")
                }
                if !text.contains("GCC_OPTIMIZATION_LEVEL") {
                    result.append("\(childIndent)GCC_OPTIMIZATION_LEVEL: \"0\"")
                }
                if !text.contains("DEBUG_INFORMATION_FORMAT") {
                    result.append("\(childIndent)DEBUG_INFORMATION_FORMAT: dwarf")
                }
                injected = true
            }
        }

        guard injected, let newData = result.joined(separator: "\n").data(using: .utf8) else {
            return (file, nil)
        }
        let updated = StagedFile(id: file.id, relativePath: file.relativePath, data: newData)
        return (updated, "project.yml (+singlefile/-Onone)")
    }

    private static func optimizeWorkflowYml(_ file: StagedFile) -> (file: StagedFile, notes: [String]) {
        guard var text = String(data: file.data, encoding: .utf8) else {
            return (file, [])
        }
        var notes: [String] = []
        var changed = false

        // 1. Tối ưu bước brew install xcodegen (không tự update Homebrew)
        if text.contains("brew install xcodegen") && !text.contains("HOMEBREW_NO_AUTO_UPDATE") {
            let replaced = text.replacingOccurrences(
                of: "run: brew install xcodegen",
                with: "run: command -v xcodegen >/dev/null 2>&1 || HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 brew install xcodegen"
            )
            if replaced != text {
                text = replaced
                changed = true
                notes.append("Tắt auto-update Brew")
            }
        }

        // 2. Nén .ipa nhanh hơn (zip -r -9 -> zip -qry)
        if text.contains("zip -r -9 ") {
            text = text.replacingOccurrences(of: "zip -r -9 ", with: "zip -qry ")
            changed = true
            notes.append("Nén IPA siêu nhanh")
        }

        // 3. Bơm cờ xcodebuild song song nếu workflow chưa có
        if text.contains("xcodebuild") && !text.contains("SWIFT_COMPILATION_MODE=singlefile") {
            let lines = text.components(separatedBy: "\n")
            var outLines: [String] = []
            var insideXcodebuild = false
            var injectedBuildFlags = false

            for line in lines {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("xcodebuild") {
                    insideXcodebuild = true
                }

                if insideXcodebuild && !injectedBuildFlags && trimmed == "build" {
                    let indent = String(line.prefix(while: { $0 == " " || $0 == "\t" }))
                    if !text.contains("-jobs") {
                        outLines.append("\(indent)-jobs \"$(sysctl -n hw.ncpu)\" \\")
                    }
                    outLines.append("\(indent)SWIFT_COMPILATION_MODE=singlefile \\")
                    outLines.append("\(indent)SWIFT_OPTIMIZATION_LEVEL=-Onone \\")
                    outLines.append("\(indent)GCC_OPTIMIZATION_LEVEL=0 \\")
                    outLines.append("\(indent)DEBUG_INFORMATION_FORMAT=dwarf \\")
                    outLines.append(line)
                    insideXcodebuild = false
                    injectedBuildFlags = true
                    changed = true
                    notes.append("Xcode song song đa nhân")
                    continue
                }

                outLines.append(line)
                if insideXcodebuild && !trimmed.hasSuffix("\\") && !trimmed.hasPrefix("xcodebuild") {
                    insideXcodebuild = false
                }
            }
            if injectedBuildFlags {
                text = outLines.joined(separator: "\n")
            }
        }

        guard changed, let newData = text.data(using: .utf8) else {
            return (file, [])
        }
        return (StagedFile(id: file.id, relativePath: file.relativePath, data: newData), notes)
    }
}
