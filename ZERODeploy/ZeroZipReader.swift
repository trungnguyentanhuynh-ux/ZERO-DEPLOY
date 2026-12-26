import Foundation
import Compression

enum ZeroZipError: Error {
    case invalidArchive
    case unsupportedCompression(Int)
    case decompressionFailed(String)

    var message: String {
        switch self {
        case .invalidArchive:
            return "File .zip không hợp lệ hoặc bị hỏng"
        case .unsupportedCompression(let method):
            return "Không hỗ trợ định dạng nén ZIP (#\(method))"
        case .decompressionFailed(let name):
            return "Không thể giải nén tệp \(name)"
        }
    }
}

/// Bộ giải nén ZIP thuần Swift (hỗ trợ STORED + DEFLATE bằng Apple Compression, không cần thư viện ngoài).
/// Đọc từ Central Directory để hỗ trợ cả các file ZIP streaming từ GitHub Actions & macOS.
enum ZeroZipReader {
    static func extractEntries(from zipData: Data, stripSingleWrapperDir: Bool = false) throws -> [StagedFile] {
        let bytes = [UInt8](zipData)
        let total = bytes.count
        guard total >= 22 else { throw ZeroZipError.invalidArchive }

        // 1. Tìm End of Central Directory (EOCD: 0x06054b50) từ cuối file
        let minSearch = max(0, total - 65_557)
        var eocdOffset = -1
        var pos = total - 22
        while pos >= minSearch {
            if bytes[pos] == 0x50 && bytes[pos + 1] == 0x4B && bytes[pos + 2] == 0x05 && bytes[pos + 3] == 0x06 {
                eocdOffset = pos
                break
            }
            pos -= 1
        }
        guard eocdOffset >= 0 else { throw ZeroZipError.invalidArchive }

        let entryCount = readU16(bytes, eocdOffset + 10)
        let cdOffset = readU32(bytes, eocdOffset + 16)
        guard cdOffset >= 0 && cdOffset < total else { throw ZeroZipError.invalidArchive }

        // 2. Duyệt từng mục trong Central Directory (0x02014b50)
        var rawPairs: [(String, Data)] = []
        var cursor = cdOffset

        for _ in 0..<entryCount {
            guard cursor + 46 <= total else { break }
            guard bytes[cursor] == 0x50 && bytes[cursor + 1] == 0x4B && bytes[cursor + 2] == 0x01 && bytes[cursor + 3] == 0x02 else {
                throw ZeroZipError.invalidArchive
            }

            let method = readU16(bytes, cursor + 10)
            let compSize = readU32(bytes, cursor + 20)
            let uncompSize = readU32(bytes, cursor + 24)
            let nameLen = readU16(bytes, cursor + 28)
            let extraLen = readU16(bytes, cursor + 30)
            let commentLen = readU16(bytes, cursor + 32)
            let localHeaderOffset = readU32(bytes, cursor + 42)

            let nameStart = cursor + 46
            let nameEnd = nameStart + nameLen
            guard nameEnd <= total else { throw ZeroZipError.invalidArchive }

            let name = String(bytes: bytes[nameStart..<nameEnd], encoding: .utf8)
                ?? String(bytes: bytes[nameStart..<nameEnd], encoding: .isoLatin1)
                ?? ""

            cursor = nameEnd + extraLen + commentLen

            // Bỏ qua thư mục & rác macOS
            if name.isEmpty || name.hasSuffix("/") || name.hasPrefix("__MACOSX/") {
                continue
            }
            let baseName = (name as NSString).lastPathComponent
            if baseName.hasPrefix("._") || baseName == ".DS_Store" {
                continue
            }

            // Đọc Local File Header (0x04034b50) để xác định đúng điểm bắt đầu payload nén
            guard localHeaderOffset + 30 <= total else { throw ZeroZipError.invalidArchive }
            guard bytes[localHeaderOffset] == 0x50 && bytes[localHeaderOffset + 1] == 0x4B
                    && bytes[localHeaderOffset + 2] == 0x03 && bytes[localHeaderOffset + 3] == 0x04 else {
                throw ZeroZipError.invalidArchive
            }

            let localNameLen = readU16(bytes, localHeaderOffset + 26)
            let localExtraLen = readU16(bytes, localHeaderOffset + 28)
            let dataStart = localHeaderOffset + 30 + localNameLen + localExtraLen
            let dataEnd = dataStart + compSize
            guard dataStart >= 0 && dataEnd <= total && dataEnd >= dataStart else {
                throw ZeroZipError.invalidArchive
            }

            let payload: Data
            if method == 0 {
                payload = Data(bytes[dataStart..<dataEnd])
            } else if method == 8 {
                let compSlice = Data(bytes[dataStart..<dataEnd])
                payload = try inflateRawDeflate(compSlice, expectedSize: uncompSize, entryName: name)
            } else {
                throw ZeroZipError.unsupportedCompression(method)
            }

            rawPairs.append((name, payload))
        }

        // 3. Tự gỡ thư mục bọc ngoài nếu giải nén rồi nén lại (chuẩn push_ios.py)
        var stripPrefix = ""
        if stripSingleWrapperDir && !rawPairs.isEmpty {
            let names = rawPairs.map { $0.0 }
            let allHaveSlash = names.allSatisfy { $0.contains("/") }
            if allHaveSlash && !names.contains("project.yml") {
                let firstDirs = Set(names.compactMap { $0.split(separator: "/", maxSplits: 1).first.map(String.init) })
                if firstDirs.count == 1, let onlyDir = firstDirs.first {
                    let cand = onlyDir + "/"
                    if names.contains(cand + "project.yml") || names.contains(where: { $0.hasPrefix(cand) }) {
                        stripPrefix = cand
                    }
                }
            }
        }

        var result: [StagedFile] = []
        var seen: Set<String> = []
        for (rawName, data) in rawPairs {
            var rel = rawName
            if !stripPrefix.isEmpty && rel.hasPrefix(stripPrefix) {
                rel = String(rel.dropFirst(stripPrefix.count))
            }
            while rel.hasPrefix("/") {
                rel.removeFirst()
            }
            if rel.isEmpty || !seen.insert(rel).inserted {
                continue
            }
            result.append(StagedFile(id: rel, relativePath: rel, data: data))
        }

        return result.sorted { $0.relativePath < $1.relativePath }
    }

    private static func inflateRawDeflate(_ compressed: Data, expectedSize: Int, entryName: String) throws -> Data {
        if expectedSize == 0 && compressed.isEmpty {
            return Data()
        }

        var capacity = max(expectedSize + 64, max(compressed.count * 4, 4096))
        let maxCap = 128 * 1024 * 1024 // 128 MB an toàn cho .ipa lớn

        while capacity <= maxCap {
            var dst = Data(count: capacity)
            let decodedCount: Int = dst.withUnsafeMutableBytes { dstRaw in
                compressed.withUnsafeBytes { srcRaw in
                    guard let dstPtr = dstRaw.bindMemory(to: UInt8.self).baseAddress,
                          let srcPtr = srcRaw.bindMemory(to: UInt8.self).baseAddress else {
                        return 0
                    }
                    return compression_decode_buffer(
                        dstPtr,
                        capacity,
                        srcPtr,
                        compressed.count,
                        nil,
                        COMPRESSION_ZLIB
                    )
                }
            }

            if decodedCount == 0 {
                if expectedSize == 0 { return Data() }
                throw ZeroZipError.decompressionFailed(entryName)
            }

            if decodedCount < capacity || (expectedSize > 0 && decodedCount == expectedSize) {
                dst.count = decodedCount
                return dst
            }

            // Buffer đầy -> nhân đôi kích thước và giải nén lại
            capacity *= 2
        }

        throw ZeroZipError.decompressionFailed(entryName)
    }

    private static func readU16(_ b: [UInt8], _ o: Int) -> Int {
        Int(b[o]) | (Int(b[o + 1]) << 8)
    }

    private static func readU32(_ b: [UInt8], _ o: Int) -> Int {
        Int(b[o])
            | (Int(b[o + 1]) << 8)
            | (Int(b[o + 2]) << 16)
            | (Int(b[o + 3]) << 24)
    }
}
