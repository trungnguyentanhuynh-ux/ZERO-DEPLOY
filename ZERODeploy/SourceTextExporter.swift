import Foundation

enum SourceExportSplitMode: String, CaseIterable, Identifiable, Sendable {
    case auto220KB = "Chia ~220KB (Chuẩn AI)"
    case singleFile = "Gộp 1 file .txt"

    var id: String { rawValue }
}

struct SourceExportPart: Identifiable, Equatable, Sendable {
    let id: String
    let partIndex: Int
    let totalParts: Int
    let fileName: String
    let url: URL
    let sizeBytes: Int
    let fileCount: Int
    let includedPaths: [String]
}

struct SourceExportBundle: Equatable, Sendable {
    let projectName: String
    let sourceDescription: String
    let totalEntriesInSource: Int
    let textFileCount: Int
    let binaryFileCount: Int
    let totalTextBytes: Int
    let splitMode: SourceExportSplitMode
    let outputFolderURL: URL
    let parts: [SourceExportPart]
}

enum SourceExportError: Error {
    case noReadableSourceFiles
    case writeFailed(String)

    var message: String {
        switch self {
        case .noReadableSourceFiles:
            return "Không tìm thấy tệp mã nguồn văn bản nào trong gói này"
        case .writeFailed(let detail):
            return "Không lưu được tệp .txt: \(detail)"
        }
    }
}

/// Bộ trích xuất toàn bộ mã nguồn dự án (.zip hoặc kho GitHub) thành 1 hoặc nhiều tệp `.txt` sạch chuẩn AI:
/// - Kèm Mục Lục cây thư mục đầy đủ ở đầu phần 1 (gồm cả danh sách ảnh/icon nhị phân)
/// - Tự chia thông minh theo ngưỡng ~220 KB/file để gửi chat AI đọc trọn vẹn 100%, không bao giờ bị cắt ngang
/// - Nếu có 1 tệp đơn lẻ > 220 KB, tự tách theo dòng có gắn nhãn [ĐOẠN 1/N]
enum SourceTextExporter {
    static let defaultChunkByteLimit = 220 * 1024

    private static let knownTextExtensions: Set<String> = [
        "swift", "yml", "yaml", "plist", "json", "py", "js", "jsx", "ts", "tsx",
        "html", "htm", "css", "scss", "less", "md", "markdown", "txt", "sh", "zsh",
        "bash", "env", "toml", "xml", "sql", "rb", "go", "rs", "c", "h", "cpp",
        "cc", "hpp", "m", "mm", "kt", "kts", "java", "gradle", "pbxproj", "xcconfig",
        "entitlements", "strings", "stringsdict", "gitignore", "dockerignore",
        "conf", "cfg", "ini", "svg", "csv", "php", "vue", "svelte", "dart", "lua",
        "r", "makefile", "dockerfile", "podspec", "resolved", "storyboard", "xib"
    ]

    private static let knownExtensionlessNames: Set<String> = [
        "dockerfile", "procfile", "makefile", "gemfile", "podfile", "rakefile",
        "fastfile", "appfile", "license", "readme", "changelog", "notice", "brewfile"
    ]

    private static let binaryExtensions: Set<String> = [
        "png", "jpg", "jpeg", "webp", "gif", "heic", "heif", "ico", "icns", "bmp", "tiff",
        "pdf", "ipa", "zip", "gz", "tar", "7z", "rar", "dmg", "pkg", "deb", "apk",
        "mp3", "wav", "m4a", "aac", "ogg", "mp4", "mov", "avi", "mkv", "webm",
        "ttf", "otf", "woff", "woff2", "eot", "car", "a", "o", "so", "dylib", "dll", "exe",
        "sqlite", "sqlite3", "db", "realm", "bin", "dat", "class", "jar", "pyc", "pyo"
    ]

    private static let ignoredPathFragments: [String] = [
        "__MACOSX/", ".git/", "node_modules/", "Pods/", ".build/", "DerivedData/", ".swiftpm/"
    ]

    static func exportFromZipData(
        _ zipData: Data,
        zipFileName: String,
        splitMode: SourceExportSplitMode
    ) throws -> SourceExportBundle {
        let entries = try ZeroZipReader.extractEntries(from: zipData, stripSingleWrapperDir: true)
        let projectName = cleanProjectBaseName(zipFileName)
        return try export(
            files: entries,
            projectName: projectName,
            sourceDescription: zipFileName,
            splitMode: splitMode
        )
    }

    static func export(
        files: [StagedFile],
        projectName: String,
        sourceDescription: String,
        splitMode: SourceExportSplitMode
    ) throws -> SourceExportBundle {
        let cleanBase = cleanProjectBaseName(projectName)
        let sorted = files.sorted { a, b in
            let pa = sortPriority(a.relativePath)
            let pb = sortPriority(b.relativePath)
            if pa != pb { return pa < pb }
            return a.relativePath.localizedCaseInsensitiveCompare(b.relativePath) == .orderedAscending
        }

        var textEntries: [(path: String, text: String, rawBytes: Int)] = []
        var binaryEntries: [(path: String, bytes: Int)] = []

        for item in sorted {
            let rel = item.relativePath
            if shouldIgnore(rel) { continue }

            if isTextSourceFile(path: rel, data: item.data),
               let content = decodeText(item.data) {
                textEntries.append((path: rel, text: content, rawBytes: item.data.count))
            } else {
                binaryEntries.append((path: rel, bytes: item.data.count))
            }
        }

        guard !textEntries.isEmpty else {
            throw SourceExportError.noReadableSourceFiles
        }

        // Xây dựng khối mã nguồn (tách theo đoạn nếu 1 file đơn lẻ vượt ngưỡng khi ở chế độ chia)
        let softLimit = defaultChunkByteLimit
        var blocks: [(path: String, blockText: String)] = []

        for entry in textEntries {
            let fullBlock = "\n===== \(entry.path) =====\n\(entry.text)\n"
            if splitMode == .auto220KB && fullBlock.utf8.count > softLimit - 6_000 {
                let subBlocks = splitOversizedFile(path: entry.path, text: entry.text, maxBytes: softLimit - 8_000)
                for sb in subBlocks {
                    blocks.append((path: entry.path, blockText: sb))
                }
            } else {
                blocks.append((path: entry.path, blockText: fullBlock))
            }
        }

        // Nhóm các khối vào từng phần .txt
        var rawBuckets: [[(path: String, blockText: String)]] = []
        if splitMode == .singleFile {
            rawBuckets = [blocks]
        } else {
            var current: [(path: String, blockText: String)] = []
            var currentBytes = 0
            // Chừa khoảng 12 KB cho Mục Lục ở Phần 1
            let part1Limit = max(80_000, softLimit - 12_000)

            for blk in blocks {
                let blkBytes = blk.blockText.utf8.count
                let limit = rawBuckets.isEmpty ? part1Limit : softLimit
                if !current.isEmpty && (currentBytes + blkBytes) > limit {
                    rawBuckets.append(current)
                    current = [blk]
                    currentBytes = blkBytes
                } else {
                    current.append(blk)
                    currentBytes += blkBytes
                }
            }
            if !current.isEmpty {
                rawBuckets.append(current)
            }
        }

        let totalParts = rawBuckets.count
        let manifest = buildManifest(
            projectName: cleanBase,
            sourceDescription: sourceDescription,
            textEntries: textEntries,
            binaryEntries: binaryEntries,
            buckets: rawBuckets
        )

        // Chuẩn bị thư mục lưu trong Documents/AI_Exports/<cleanBase>/
        let docsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folderURL = docsURL
            .appendingPathComponent("AI_Exports", isDirectory: true)
            .appendingPathComponent(cleanBase, isDirectory: true)

        do {
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            // Dọn file .txt cũ cùng dự án để tránh lẫn phần cũ
            if let existing = try? FileManager.default.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: nil) {
                for old in existing where old.pathExtension.lowercased() == "txt" {
                    try? FileManager.default.removeItem(at: old)
                }
            }
        } catch {
            throw SourceExportError.writeFailed(error.localizedDescription)
        }

        var parts: [SourceExportPart] = []
        var totalWrittenBytes = 0

        for (idx, bucket) in rawBuckets.enumerated() {
            let partNum = idx + 1
            let fileName: String
            if totalParts == 1 {
                fileName = "\(cleanBase)_full.txt"
            } else {
                fileName = "\(cleanBase)_part\(partNum)_of_\(totalParts).txt"
            }

            var seenPaths: [String] = []
            var seenSet: Set<String> = []
            for b in bucket {
                if seenSet.insert(b.path).inserted {
                    seenPaths.append(b.path)
                }
            }

            var textOut = ""
            if partNum == 1 {
                textOut += manifest
                textOut += "\n"
            } else {
                textOut += "############################################################\n"
                textOut += "# ZERO DEPLOY · AI SOURCE EXPORT (PHẦN \(partNum)/\(totalParts))\n"
                textOut += "# Dự án: \(cleanBase) · Nguồn: \(sourceDescription)\n"
                textOut += "# Các tệp trong phần này (\(seenPaths.count)): \(seenPaths.joined(separator: ", "))\n"
                textOut += "############################################################\n"
            }

            for b in bucket {
                textOut += b.blockText
            }

            guard let outData = textOut.data(using: .utf8) else {
                throw SourceExportError.writeFailed("Lỗi mã hóa UTF-8")
            }

            let fileURL = folderURL.appendingPathComponent(fileName)
            do {
                try outData.write(to: fileURL, options: .atomic)
            } catch {
                throw SourceExportError.writeFailed(error.localizedDescription)
            }

            totalWrittenBytes += outData.count
            parts.append(
                SourceExportPart(
                    id: fileName,
                    partIndex: partNum,
                    totalParts: totalParts,
                    fileName: fileName,
                    url: fileURL,
                    sizeBytes: outData.count,
                    fileCount: seenPaths.count,
                    includedPaths: seenPaths
                )
            )
        }

        ZeroStorageCleaner.pruneOldExports(keeping: 2)

        return SourceExportBundle(
            projectName: cleanBase,
            sourceDescription: sourceDescription,
            totalEntriesInSource: textEntries.count + binaryEntries.count,
            textFileCount: textEntries.count,
            binaryFileCount: binaryEntries.count,
            totalTextBytes: totalWrittenBytes,
            splitMode: splitMode,
            outputFolderURL: folderURL,
            parts: parts
        )
    }

    // MARK: - Helpers

    private static func buildManifest(
        projectName: String,
        sourceDescription: String,
        textEntries: [(path: String, text: String, rawBytes: Int)],
        binaryEntries: [(path: String, bytes: Int)],
        buckets: [[(path: String, blockText: String)]]
    ) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let stamp = df.string(from: Date())

        var pathToPart: [String: Int] = [:]
        for (idx, bucket) in buckets.enumerated() {
            for b in bucket where pathToPart[b.path] == nil {
                pathToPart[b.path] = idx + 1
            }
        }

        var lines: [String] = [
            "############################################################",
            "# ZERO DEPLOY v9 · TRÍCH XUẤT TOÀN BỘ MÃ NGUỒN CHO AI",
            "# Dự án   : \(projectName)",
            "# Nguồn   : \(sourceDescription)",
            "# Thời gian: \(stamp)",
            "# Tổng số : \(textEntries.count) tệp mã nguồn · \(binaryEntries.count) tệp nhị phân/ảnh · \(buckets.count) phần .txt",
            "############################################################",
            "",
            "[MỤC LỤC TỆP MÃ NGUỒN]"
        ]

        for entry in textEntries {
            let pNum = pathToPart[entry.path] ?? 1
            let partTag = buckets.count > 1 ? " [Phần \(pNum)/\(buckets.count)]" : ""
            lines.append("- \(entry.path) (\(ByteFormatter.format(entry.rawBytes)))\(partTag)")
        }

        if !binaryEntries.isEmpty {
            lines.append("")
            lines.append("[TỆP NHỊ PHÂN / ẢNH / ICON TRONG GÓI (không nhúng vào .txt)]")
            for bin in binaryEntries {
                lines.append("- \(bin.path) (\(ByteFormatter.format(bin.bytes)))")
            }
        }

        lines.append("")
        lines.append("============================================================")
        return lines.joined(separator: "\n")
    }

    private static func splitOversizedFile(path: String, text: String, maxBytes: Int) -> [String] {
        let lines = text.components(separatedBy: "\n")
        var chunks: [[String]] = []
        var current: [String] = []
        var curBytes = 0

        for line in lines {
            let b = line.utf8.count + 1
            if !current.isEmpty && (curBytes + b) > maxBytes {
                chunks.append(current)
                current = [line]
                curBytes = b
            } else {
                current.append(line)
                curBytes += b
            }
        }
        if !current.isEmpty {
            chunks.append(current)
        }

        let total = max(1, chunks.count)
        return chunks.enumerated().map { idx, chunkLines in
            "\n===== \(path) [ĐOẠN \(idx + 1)/\(total)] =====\n" + chunkLines.joined(separator: "\n") + "\n"
        }
    }

    private static func shouldIgnore(_ path: String) -> Bool {
        for frag in ignoredPathFragments {
            if path.contains(frag) { return true }
        }
        let base = (path as NSString).lastPathComponent
        if base == ".DS_Store" || base.hasPrefix("._") { return true }
        return false
    }

    private static func isTextSourceFile(path: String, data: Data) -> Bool {
        let base = (path as NSString).lastPathComponent.lowercased()
        let ext = (path as NSString).pathExtension.lowercased()

        if binaryExtensions.contains(ext) {
            return false
        }
        if knownTextExtensions.contains(ext) || knownExtensionlessNames.contains(base) {
            return !containsNullByte(in: data)
        }
        // Fallback: tệp nhỏ < 512KB đọc được UTF-8 và không chứa byte NUL
        if data.count <= 512 * 1024 && !containsNullByte(in: data) {
            return String(data: data, encoding: .utf8) != nil
        }
        return false
    }

    private static func containsNullByte(in data: Data) -> Bool {
        let probeLen = min(data.count, 512)
        guard probeLen > 0 else { return false }
        return data.prefix(probeLen).contains(0)
    }

    private static func decodeText(_ data: Data) -> String? {
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        return String(data: data, encoding: .isoLatin1)
    }

    private static func sortPriority(_ path: String) -> Int {
        let low = path.lowercased()
        if low == "project.yml" { return 0 }
        if low.hasPrefix(".github/workflows/") { return 1 }
        if low.hasSuffix(".plist") || low.hasSuffix(".json") { return 2 }
        if low.contains("/template") { return 4 }
        return 3
    }

    private static func cleanProjectBaseName(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasSuffix(".zip") {
            s = String(s.dropLast(4))
        }
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = s.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let str = String(cleaned).trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        if str.isEmpty { return "ZERO_Source" }
        return String(str.prefix(48))
    }
}
