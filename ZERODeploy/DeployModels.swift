import Foundation

enum DeployTab: String, CaseIterable, Identifiable {
    case iosBuild   = "IPA"
    case serverPush = "Server"
    case render     = "Render"
    case neon       = "Neon"
    case repos      = "Kho"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .iosBuild:   return "hammer.fill"
        case .serverPush: return "arrow.up.doc.fill"
        case .render:     return "bolt.horizontal.circle.fill"
        case .neon:       return "cylinder.split.1x2.fill"
        case .repos:      return "folder.fill"
        }
    }
}

enum DeployToastKind: Equatable {
    case ok
    case info
    case error
}

struct DeployToast: Equatable {
    let message: String
    let kind: DeployToastKind
}

struct GitHubAccount: Identifiable, Codable, Equatable {
    let id: String
    var login: String
    var name: String
    var token: String
    var scopes: String
    var addedAt: Date

    var maskedToken: String {
        guard token.count > 10 else { return "••••••" }
        return "\(token.prefix(6))••••\(token.suffix(4))"
    }
}

struct GitHubRepo: Identifiable, Equatable, Hashable, Sendable {
    let id: Int
    let owner: String
    let name: String
    let fullName: String
    let isPrivate: Bool
    let defaultBranch: String
    let updatedAt: String
    let descriptionText: String
    let canPush: Bool

    var cloneHTTPSURL: String {
        "https://github.com/\(fullName)"
    }

    static func parse(_ dict: [String: Any]) -> GitHubRepo? {
        guard let id = dict["id"] as? Int,
              let name = dict["name"] as? String,
              let fullName = dict["full_name"] as? String else {
            return nil
        }
        let ownerDict = dict["owner"] as? [String: Any]
        let owner = (ownerDict?["login"] as? String) ?? fullName.split(separator: "/").first.map(String.init) ?? ""
        let isPrivate = (dict["private"] as? Bool) ?? false
        let branch = (dict["default_branch"] as? String) ?? "main"
        let updated = (dict["updated_at"] as? String) ?? ""
        let desc = (dict["description"] as? String) ?? ""
        let perms = dict["permissions"] as? [String: Any]
        let canPush = (perms?["push"] as? Bool) ?? true
        return GitHubRepo(
            id: id,
            owner: owner,
            name: name,
            fullName: fullName,
            isPrivate: isPrivate,
            defaultBranch: branch,
            updatedAt: updated,
            descriptionText: desc,
            canPush: canPush
        )
    }
}

struct GitHubContentItem: Identifiable, Equatable {
    let id: String
    let name: String
    let path: String
    let type: String // "file" | "dir"
    let sha: String
    let size: Int

    var isDirectory: Bool { type == "dir" }

    static func parse(_ dict: [String: Any]) -> GitHubContentItem? {
        guard let name = dict["name"] as? String,
              let path = dict["path"] as? String,
              let type = dict["type"] as? String,
              let sha = dict["sha"] as? String else {
            return nil
        }
        let size = (dict["size"] as? Int) ?? 0
        return GitHubContentItem(id: path, name: name, path: path, type: type, sha: sha, size: size)
    }
}

struct GitHubWorkflowRun: Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
    let path: String
    let status: String
    let conclusion: String
    let headSha: String
    let htmlURL: String
    let createdAt: String

    var isLikelyIPABuild: Bool {
        let joined = "\(name) \(path)".lowercased()
        return joined.contains("ipa") || joined.contains("ios") || joined.contains("build")
    }

    static func parse(_ dict: [String: Any]) -> GitHubWorkflowRun? {
        guard let id = dict["id"] as? Int else { return nil }
        return GitHubWorkflowRun(
            id: id,
            name: (dict["name"] as? String) ?? "Workflow",
            path: (dict["path"] as? String) ?? "",
            status: (dict["status"] as? String) ?? "",
            conclusion: (dict["conclusion"] as? String) ?? "",
            headSha: (dict["head_sha"] as? String) ?? "",
            htmlURL: (dict["html_url"] as? String) ?? "",
            createdAt: (dict["created_at"] as? String) ?? ""
        )
    }
}

struct GitHubArtifact: Identifiable, Equatable, Sendable {
    let id: Int
    let name: String
    let sizeInBytes: Int
    let downloadURL: String
    let expired: Bool

    static func parse(_ dict: [String: Any]) -> GitHubArtifact? {
        guard let id = dict["id"] as? Int,
              let name = dict["name"] as? String,
              let url = dict["archive_download_url"] as? String else {
            return nil
        }
        let size = (dict["size_in_bytes"] as? Int) ?? 0
        let expired = (dict["expired"] as? Bool) ?? false
        return GitHubArtifact(id: id, name: name, sizeInBytes: size, downloadURL: url, expired: expired)
    }
}

struct StagedFile: Identifiable, Equatable, Sendable {
    let id: String
    let relativePath: String
    let data: Data

    var sizeText: String {
        ByteFormatter.format(data.count)
    }
}

enum DeployLogLevel: Equatable {
    case info
    case ok
    case warn
    case error
}

struct DeployLogLine: Identifiable, Equatable {
    let id: UUID
    let time: String
    let text: String
    let level: DeployLogLevel
}

enum RenderHealthState: Equatable {
    case idle
    case checking
    case online(pingMs: Int, version: String)
    case maintenance(notice: String)
    case failed(reason: String)
}

// MARK: - Render Cloud API Models

struct RenderOwnerItem: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let email: String
    let type: String

    static func parse(_ raw: [String: Any]) -> RenderOwnerItem? {
        let dict = (raw["owner"] as? [String: Any]) ?? raw
        guard let id = dict["id"] as? String else { return nil }
        let name = (dict["name"] as? String) ?? id
        let email = (dict["email"] as? String) ?? ""
        let type = (dict["type"] as? String) ?? "user"
        return RenderOwnerItem(id: id, name: name, email: email, type: type)
    }
}

struct RenderServiceItem: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let type: String
    let url: String
    let suspended: Bool
    let ownerId: String
    let region: String
    let plan: String
    let repoURL: String
    let branch: String

    static func parse(_ raw: [String: Any]) -> RenderServiceItem? {
        let dict = (raw["service"] as? [String: Any]) ?? raw
        guard let id = dict["id"] as? String,
              let name = dict["name"] as? String else {
            return nil
        }
        let type = (dict["type"] as? String) ?? "web_service"
        let details = dict["serviceDetails"] as? [String: Any]
        let url = (details?["url"] as? String) ?? ""
        let region = (details?["region"] as? String) ?? ""
        let plan = (details?["plan"] as? String) ?? ""
        let ownerId = (dict["ownerId"] as? String) ?? ""
        let repoURL = (dict["repo"] as? String) ?? ""
        let branch = (dict["branch"] as? String) ?? "main"
        let suspStr = ((dict["suspended"] as? String) ?? "not_suspended").lowercased()
        let suspended = suspStr == "suspended"
        return RenderServiceItem(
            id: id,
            name: name,
            type: type,
            url: url,
            suspended: suspended,
            ownerId: ownerId,
            region: region,
            plan: plan,
            repoURL: repoURL,
            branch: branch
        )
    }
}

struct RenderEnvVar: Identifiable, Equatable {
    var id: String { key }
    let key: String
    let value: String

    var isZeroSecret: Bool {
        let up = key.uppercased()
        return up == "ADMIN_KEY"
            || up == "APP_SECRET"
            || up == "DATABASE_URL"
            || up == "ZERO_ADMIN_KEY"
            || up == "ZERO_HMAC_SECRET"
    }

    var maskedValue: String {
        guard value.count > 8 else { return "••••••••" }
        return "\(value.prefix(4))••••••\(value.suffix(3))"
    }

    static func parse(_ raw: [String: Any]) -> RenderEnvVar? {
        let dict = (raw["envVar"] as? [String: Any]) ?? raw
        guard let key = dict["key"] as? String else { return nil }
        let value = (dict["value"] as? String) ?? ""
        return RenderEnvVar(key: key, value: value)
    }
}

struct RenderLogEntry: Identifiable, Equatable {
    let id: String
    let timestamp: String
    let message: String
    let isError: Bool

    var shortTime: String {
        if timestamp.count >= 19, let tIdx = timestamp.firstIndex(of: "T") {
            let after = timestamp.index(after: tIdx)
            let end = timestamp.index(after, offsetBy: 8, limitedBy: timestamp.endIndex) ?? timestamp.endIndex
            return String(timestamp[after..<end])
        }
        return ""
    }

    static func parse(_ dict: [String: Any], index: Int) -> RenderLogEntry? {
        let msg = (dict["message"] as? String)?.trimmingCharacters(in: .newlines) ?? ""
        guard !msg.isEmpty else { return nil }
        let id = (dict["id"] as? String) ?? "log_\(index)_\(msg.hashValue)"
        let ts = (dict["timestamp"] as? String) ?? ""
        let low = msg.lowercased()
        let isErr = low.contains("error") || low.contains("warn") || low.contains("traceback") || low.contains("failed") || low.contains("exception")
        return RenderLogEntry(id: id, timestamp: ts, message: msg, isError: isErr)
    }
}

// MARK: - Neon PostgreSQL API Models

struct NeonOrganization: Identifiable, Equatable, Hashable {
    let id: String
    let name: String

    static func parse(_ dict: [String: Any]) -> NeonOrganization? {
        guard let id = dict["id"] as? String else { return nil }
        let name = (dict["name"] as? String) ?? id
        return NeonOrganization(id: id, name: name)
    }
}

struct NeonProjectItem: Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let regionId: String
    let orgId: String
    let pgVersion: Int
    let createdAt: String

    var regionShortLabel: String {
        switch regionId {
        case "aws-ap-southeast-1": return "Singapore"
        case "aws-us-east-1": return "US East"
        case "aws-us-east-2": return "US Ohio"
        case "aws-us-west-2": return "US West"
        case "aws-eu-central-1": return "Frankfurt"
        default: return regionId
        }
    }

    static func parse(_ dict: [String: Any]) -> NeonProjectItem? {
        guard let id = dict["id"] as? String,
              let name = dict["name"] as? String else {
            return nil
        }
        let region = (dict["region_id"] as? String) ?? "aws-ap-southeast-1"
        let orgId = (dict["org_id"] as? String) ?? ""
        let pg = (dict["pg_version"] as? Int) ?? 16
        let created = (dict["created_at"] as? String) ?? ""
        return NeonProjectItem(
            id: id,
            name: name,
            regionId: region,
            orgId: orgId,
            pgVersion: pg,
            createdAt: created
        )
    }
}

// MARK: - Safety Guard, Undo & Trash Records

struct EnvVarBackupRecord: Identifiable, Codable, Equatable {
    let id: String
    let serviceId: String
    let serviceName: String
    let key: String
    let value: String
    let actionLabel: String
    let savedAt: Date

    var maskedValue: String {
        guard value.count > 8 else { return "••••••••" }
        return "\(value.prefix(4))••••••\(value.suffix(3))"
    }
}

struct DeletedGitHubFileRecord: Identifiable, Equatable {
    let id: String
    let repoFullName: String
    let owner: String
    let repoName: String
    let branch: String
    let path: String
    let fileName: String
    let data: Data
    let deletedAt: Date
}

enum DestructiveActionTarget: Identifiable, Equatable {
    case renderService(RenderServiceItem)
    case neonProject(NeonProjectItem)
    case githubRepo(GitHubRepo)

    var id: String {
        switch self {
        case .renderService(let s): return "render_\(s.id)"
        case .neonProject(let p):   return "neon_\(p.id)"
        case .githubRepo(let r):    return "repo_\(r.id)"
        }
    }

    var exactName: String {
        switch self {
        case .renderService(let s): return s.name
        case .neonProject(let p):   return p.name
        case .githubRepo(let r):    return r.name
        }
    }

    var categoryLabel: String {
        switch self {
        case .renderService: return "Web Service Render"
        case .neonProject:   return "Database Neon"
        case .githubRepo:    return "Kho GitHub"
        }
    }

    var warningDetail: String {
        switch self {
        case .renderService:
            return "Thao tác này sẽ xóa vĩnh viễn Web Service trên Render. Nếu chỉ muốn tắt tạm để bật lại sau, hãy chọn Tạm dừng (Suspend)."
        case .neonProject:
            return "Toàn bộ bảng và dữ liệu PostgreSQL trong dự án Neon này sẽ mất vĩnh viễn sau khi hết đếm ngược 8 giây."
        case .githubRepo:
            return "Toàn bộ mã nguồn và lịch sử commit của kho GitHub này sẽ bị xóa vĩnh viễn sau khi hết đếm ngược 8 giây."
        }
    }
}

struct PendingDestructiveCountdown: Equatable {
    let target: DestructiveActionTarget
    var secondsLeft: Int
    let totalSeconds: Int
}

enum UndoActionKind: Equatable {
    case restoreEnvVar(EnvVarBackupRecord)
    case restoreGitHubFile(DeletedGitHubFileRecord)
}

struct UndoBannerState: Equatable {
    let id: UUID
    let message: String
    let buttonTitle: String
    let action: UndoActionKind
}

struct ShareFileItem: Identifiable, Equatable {
    let id = UUID()
    let url: URL
}

enum ByteFormatter {
    static func format(_ bytes: Int) -> String {
        let b = max(0, bytes)
        if b < 1024 { return "\(b) B" }
        if b < 1024 * 1024 {
            return String(format: "%.1f KB", Double(b) / 1024.0)
        }
        return String(format: "%.2f MB", Double(b) / (1024.0 * 1024.0))
    }
}
