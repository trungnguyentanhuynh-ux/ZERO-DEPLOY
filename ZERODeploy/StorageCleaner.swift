import Foundation

struct ZeroStorageStats: Equatable, Sendable {
    let tempBytes: Int
    let logsBytes: Int
    let exportsBytes: Int
    let downloadsBytes: Int
    let ipaBytes: Int
    let totalBytes: Int
    let fileCount: Int

    static let empty = ZeroStorageStats(
        tempBytes: 0,
        logsBytes: 0,
        exportsBytes: 0,
        downloadsBytes: 0,
        ipaBytes: 0,
        totalBytes: 0,
        fileCount: 0
    )
}

/// Quản lý & dọn sạch toàn bộ tệp tạm / file ẩn phát sinh trong quá trình chọn .zip, đúc IPA, tải log và xuất .txt.
/// Tuyệt đối KHÔNG đụng tới Keychain (GitHub / Render / Neon Token) hay cấu hình đã lưu.
enum ZeroStorageCleaner {
    private static var docsURL: URL? {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    }

    private static var tempURL: URL {
        FileManager.default.temporaryDirectory
    }

    /// Xóa ngay bản sao tạm do UIDocumentPicker(asCopy: true) tạo trong `tmp/` sau khi đã đọc xong vào RAM.
    /// Chỉ xóa nếu URL thực sự nằm trong `temporaryDirectory` — tuyệt đối không đụng file người dùng ở `Documents/`.
    static func cleanupTemporaryPickerCopy(_ url: URL) {
        let stdFile = url.standardizedFileURL.resolvingSymlinksInPath().path
        let stdTemp = tempURL.standardizedFileURL.resolvingSymlinksInPath().path
        guard stdFile.hasPrefix(stdTemp) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// Tự động dọn sạch rác ẩn mỗi khi mở app:
    /// - Dọn toàn bộ bản sao thừa trong `tmp/`
    /// - Giữ tối đa 2 file `logs_*.zip`, 2 thư mục `AI_Exports`, 2 file `.ipa` mới nhất
    static func autoCleanupOnLaunch() {
        cleanDirectoryContents(at: tempURL)
        pruneOldActionLogs(keeping: 2)
        pruneOldExports(keeping: 2)
        pruneOldIPAs(keeping: 2)
        pruneOldDownloads(keeping: 3)
    }

    static func pruneOldActionLogs(keeping maxKeep: Int = 2) {
        guard let docs = docsURL else { return }
        let files = listFiles(in: docs).filter {
            let n = $0.lastPathComponent.lowercased()
            return n.hasPrefix("logs_") && n.hasSuffix(".zip")
        }
        removeOlderFiles(files, keeping: maxKeep)
    }

    static func pruneOldIPAs(keeping maxKeep: Int = 2) {
        guard let docs = docsURL else { return }
        let files = listFiles(in: docs).filter {
            $0.pathExtension.lowercased() == "ipa"
        }
        removeOlderFiles(files, keeping: maxKeep)
    }

    static func pruneOldExports(keeping maxKeep: Int = 2) {
        guard let docs = docsURL else { return }
        let root = docs.appendingPathComponent("AI_Exports", isDirectory: true)
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: []
        ) else { return }
        removeOlderFiles(items, keeping: maxKeep)
    }

    static func pruneOldDownloads(keeping maxKeep: Int = 3) {
        guard let docs = docsURL else { return }
        let root = docs.appendingPathComponent("Downloads", isDirectory: true)
        let allFiles = collectAllFilesRecursively(at: root)
        removeOlderFiles(allFiles, keeping: maxKeep)
        removeEmptySubdirectories(in: root)
    }

    /// Quét chính xác dung lượng app đang chiếm trên iPhone theo từng nhóm tệp.
    static func computeStats() -> ZeroStorageStats {
        let fm = FileManager.default
        var tempB = 0
        var logsB = 0
        var expB = 0
        var dlB = 0
        var ipaB = 0
        var count = 0

        let tmpFiles = collectAllFilesRecursively(at: tempURL)
        for f in tmpFiles {
            tempB += fileSize(f)
            count += 1
        }

        if let docs = docsURL {
            let inbox = docs.appendingPathComponent("Inbox", isDirectory: true)
            for f in collectAllFilesRecursively(at: inbox) {
                tempB += fileSize(f)
                count += 1
            }

            let expDir = docs.appendingPathComponent("AI_Exports", isDirectory: true)
            for f in collectAllFilesRecursively(at: expDir) {
                expB += fileSize(f)
                count += 1
            }

            let dlDir = docs.appendingPathComponent("Downloads", isDirectory: true)
            for f in collectAllFilesRecursively(at: dlDir) {
                dlB += fileSize(f)
                count += 1
            }

            if let topItems = try? fm.contentsOfDirectory(
                at: docs,
                includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
                options: []
            ) {
                for item in topItems {
                    let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                    if isDir { continue }
                    let nameLow = item.lastPathComponent.lowercased()
                    let ext = item.pathExtension.lowercased()
                    let sz = fileSize(item)
                    if ext == "ipa" {
                        ipaB += sz
                        count += 1
                    } else if nameLow.hasPrefix("logs_") && ext == "zip" {
                        logsB += sz
                        count += 1
                    } else if ext == "zip" {
                        tempB += sz
                        count += 1
                    }
                }
            }
        }

        let total = tempB + logsB + expB + dlB + ipaB
        return ZeroStorageStats(
            tempBytes: tempB,
            logsBytes: logsB,
            exportsBytes: expB,
            downloadsBytes: dlB,
            ipaBytes: ipaB,
            totalBytes: total,
            fileCount: count
        )
    }

    /// Dọn sạch toàn bộ file tạm, Inbox, log cũ, file .txt đã xuất và gói kho đã tải (có tùy chọn giữ lại 1 file .ipa mới nhất).
    @discardableResult
    static func cleanAllCache(keepLatestIPA: Bool) -> (freedBytes: Int, stats: ZeroStorageStats) {
        let before = computeStats().totalBytes
        let fm = FileManager.default

        cleanDirectoryContents(at: tempURL)

        if let docs = docsURL {
            let inbox = docs.appendingPathComponent("Inbox", isDirectory: true)
            try? fm.removeItem(at: inbox)

            let expDir = docs.appendingPathComponent("AI_Exports", isDirectory: true)
            try? fm.removeItem(at: expDir)

            let dlDir = docs.appendingPathComponent("Downloads", isDirectory: true)
            try? fm.removeItem(at: dlDir)

            let topFiles = listFiles(in: docs)
            for f in topFiles {
                let nameLow = f.lastPathComponent.lowercased()
                let ext = f.pathExtension.lowercased()
                if nameLow.hasPrefix("logs_") && ext == "zip" {
                    try? fm.removeItem(at: f)
                }
            }

            let ipas = topFiles.filter { $0.pathExtension.lowercased() == "ipa" }
            if keepLatestIPA {
                removeOlderFiles(ipas, keeping: 1)
            } else {
                for f in ipas {
                    try? fm.removeItem(at: f)
                }
            }
        }

        let afterStats = computeStats()
        let freed = max(0, before - afterStats.totalBytes)
        return (freedBytes: freed, stats: afterStats)
    }

    // MARK: - Helpers

    private static func listFiles(in dir: URL) -> [URL] {
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey],
            options: []
        ) else { return [] }
        return items.filter {
            ((try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false) == false
        }
    }

    private static func collectAllFilesRecursively(at dir: URL) -> [URL] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: dir.path),
              let enumerator = fm.enumerator(
                at: dir,
                includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey],
                options: []
              ) else { return [] }

        var result: [URL] = []
        for case let url as URL in enumerator {
            let isReg = (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
            if isReg {
                result.append(url)
            }
        }
        return result
    }

    private static func cleanDirectoryContents(at dir: URL) {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: []) else {
            return
        }
        for item in items {
            try? fm.removeItem(at: item)
        }
    }

    private static func removeOlderFiles(_ urls: [URL], keeping maxKeep: Int) {
        guard urls.count > maxKeep else { return }
        let sorted = urls.sorted { a, b in
            let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return da > db
        }
        for old in sorted.dropFirst(max(0, maxKeep)) {
            try? FileManager.default.removeItem(at: old)
        }
    }

    private static func removeEmptySubdirectories(in root: URL) {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: []) else {
            return
        }
        for item in items {
            let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if isDir {
                let children = (try? fm.contentsOfDirectory(atPath: item.path)) ?? []
                if children.isEmpty {
                    try? fm.removeItem(at: item)
                }
            }
        }
    }

    private static func fileSize(_ url: URL) -> Int {
        (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    }
}
