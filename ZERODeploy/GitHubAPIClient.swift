import Foundation

struct GitHubAPIError: Error, Sendable {
    let statusCode: Int
    let message: String
}

/// Tự gỡ header Authorization khi GitHub chuyển hướng sang máy chủ tải Azure Blob (tránh lỗi 400/401).
private final class StripAuthRedirectDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        var nextReq = request
        let oldHost = task.originalRequest?.url?.host?.lowercased() ?? ""
        let newHost = request.url?.host?.lowercased() ?? ""
        if !oldHost.isEmpty && !newHost.isEmpty && oldHost != newHost {
            nextReq.setValue(nil, forHTTPHeaderField: "Authorization")
        }
        completionHandler(nextReq)
    }
}

final class GitHubAPIClient: @unchecked Sendable {
    static let shared = GitHubAPIClient()
    private static let apiBase = "https://api.github.com"

    private let apiSession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 45
        cfg.timeoutIntervalForResource = 120
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        cfg.tlsMinimumSupportedProtocolVersion = .TLSv12
        return URLSession(configuration: cfg)
    }()

    private let downloadDelegate = StripAuthRedirectDelegate()
    private lazy var downloadSession: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 90
        cfg.timeoutIntervalForResource = 240
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        cfg.tlsMinimumSupportedProtocolVersion = .TLSv12
        return URLSession(configuration: cfg, delegate: downloadDelegate, delegateQueue: nil)
    }()

    private init() {}

    // MARK: - Core JSON Request (+ Auto-Retry cho lỗi mạng chập chờn)

    private func isTransientStatus(_ code: Int) -> Bool {
        code == 0 || code == 429 || (500...599).contains(code)
    }

    private func jsonRequest(
        token: String,
        method: String,
        path: String,
        body: [String: Any]? = nil,
        timeout: TimeInterval = 45,
        retries: Int = 1
    ) async -> (code: Int, json: Any, headers: [AnyHashable: Any]) {
        guard let url = URL(string: Self.apiBase + path) else {
            return (0, ["message": "URL không hợp lệ"], [:])
        }

        let maxAttempts = max(1, retries)
        var lastResult: (code: Int, json: Any, headers: [AnyHashable: Any]) = (0, ["message": "Kết nối không ổn định"], [:])

        for attempt in 1...maxAttempts {
            if Task.isCancelled {
                return (0, ["message": "Đã hủy yêu cầu"], [:])
            }

            var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
            req.httpMethod = method.uppercased()
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
            req.setValue("ZERO-Deploy-iOS/1.1", forHTTPHeaderField: "User-Agent")

            if let body = body {
                req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
                req.httpBody = try? JSONSerialization.data(withJSONObject: body)
            }

            do {
                let (data, response) = try await apiSession.data(for: req)
                let http = response as? HTTPURLResponse
                let code = http?.statusCode ?? 0
                let headers = http?.allHeaderFields ?? [:]
                let parsed: Any = data.isEmpty ? [:] : ((try? JSONSerialization.jsonObject(with: data)) ?? [:])
                lastResult = (code, parsed, headers)

                if !isTransientStatus(code) || attempt == maxAttempts {
                    return lastResult
                }
            } catch {
                if Task.isCancelled {
                    return (0, ["message": "Đã hủy yêu cầu"], [:])
                }
                lastResult = (0, ["message": "Kết nối không ổn định"], [:])
                if attempt == maxAttempts {
                    return lastResult
                }
            }

            let delayNs = UInt64(attempt) * 1_100_000_000
            try? await Task.sleep(nanoseconds: delayNs)
        }

        return lastResult
    }

    private func extractMessage(_ json: Any, fallback: String) -> String {
        if let dict = json as? [String: Any], let m = dict["message"] as? String, !m.isEmpty {
            return m
        }
        return fallback
    }

    // MARK: - Account & Repos

    func verifyToken(_ token: String) async -> Result<(login: String, name: String, scopes: String), GitHubAPIError> {
        let res = await jsonRequest(token: token, method: "GET", path: "/user", retries: 2)
        guard res.code == 200, let dict = res.json as? [String: Any], let login = dict["login"] as? String else {
            let msg = res.code == 401 ? "Token không hợp lệ hoặc đã hết hạn" : extractMessage(res.json, fallback: "Không thể xác thực Token")
            return .failure(GitHubAPIError(statusCode: res.code, message: msg))
        }
        let name = (dict["name"] as? String) ?? ""
        var scopes = ""
        for (k, v) in res.headers {
            if String(describing: k).lowercased() == "x-oauth-scopes" {
                scopes = String(describing: v)
                break
            }
        }
        return .success((login: login, name: name, scopes: scopes))
    }

    func listRepos(token: String) async -> Result<[GitHubRepo], GitHubAPIError> {
        var collected: [GitHubRepo] = []
        var seenIds: Set<Int> = []

        for page in 1...2 {
            let res = await jsonRequest(
                token: token,
                method: "GET",
                path: "/user/repos?per_page=100&page=\(page)&sort=updated&affiliation=owner,collaborator",
                retries: 2
            )
            guard res.code == 200, let arr = res.json as? [[String: Any]] else {
                if page == 1 {
                    let msg = res.code == 401 ? "Token hết hạn, vui lòng cập nhật lại" : extractMessage(res.json, fallback: "Không tải được danh sách kho")
                    return .failure(GitHubAPIError(statusCode: res.code, message: msg))
                }
                break
            }
            for raw in arr {
                if let repo = GitHubRepo.parse(raw), seenIds.insert(repo.id).inserted {
                    collected.append(repo)
                }
            }
            if arr.count < 100 {
                break
            }
        }

        return .success(collected)
    }

    func createRepo(token: String, name: String, isPrivate: Bool, autoInit: Bool = true) async -> Result<GitHubRepo, GitHubAPIError> {
        let res = await jsonRequest(
            token: token,
            method: "POST",
            path: "/user/repos",
            body: [
                "name": name,
                "private": isPrivate,
                "auto_init": autoInit
            ]
        )
        guard res.code == 201, let dict = res.json as? [String: Any], let repo = GitHubRepo.parse(dict) else {
            let raw = extractMessage(res.json, fallback: "Tạo kho thất bại")
            let friendly = res.code == 422 ? "Tên kho đã tồn tại hoặc chưa hợp lệ" : raw
            return .failure(GitHubAPIError(statusCode: res.code, message: friendly))
        }
        return .success(repo)
    }

    func deleteRepo(token: String, owner: String, repo: String) async -> Result<Void, GitHubAPIError> {
        let res = await jsonRequest(token: token, method: "DELETE", path: "/repos/\(owner)/\(repo)")
        guard res.code == 204 || res.code == 200 else {
            let msg = res.code == 403
                ? "Token chưa bật quyền 'delete_repo' để xóa kho"
                : extractMessage(res.json, fallback: "Không thể xóa kho")
            return .failure(GitHubAPIError(statusCode: res.code, message: msg))
        }
        return .success(())
    }

    /// Chuyển đổi chế độ riêng tư Private <-> Public của kho trực tiếp qua GitHub API.
    func updateRepoVisibility(
        token: String,
        owner: String,
        repo: String,
        isPrivate: Bool
    ) async -> Result<GitHubRepo, GitHubAPIError> {
        let res = await jsonRequest(
            token: token,
            method: "PATCH",
            path: "/repos/\(owner)/\(repo)",
            body: ["private": isPrivate],
            retries: 2
        )
        guard res.code == 200,
              let dict = res.json as? [String: Any],
              let updated = GitHubRepo.parse(dict) else {
            let msg: String
            if res.code == 403 {
                msg = "Token chưa đủ quyền 'repo' (quản trị kho) để đổi Public/Private"
            } else if res.code == 404 {
                msg = "Không tìm thấy kho \(owner)/\(repo)"
            } else {
                msg = extractMessage(res.json, fallback: "Không đổi được trạng thái Public/Private")
            }
            return .failure(GitHubAPIError(statusCode: res.code, message: msg))
        }
        return .success(updated)
    }

    // MARK: - Contents Browser & File Deletion

    func listContents(token: String, owner: String, repo: String, path: String, branch: String) async -> Result<[GitHubContentItem], GitHubAPIError> {
        let encodedPath = encodeRepoPath(path)
        let suffix = encodedPath.isEmpty ? "" : "/\(encodedPath)"
        let br = branch.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? branch
        let res = await jsonRequest(
            token: token,
            method: "GET",
            path: "/repos/\(owner)/\(repo)/contents\(suffix)?ref=\(br)",
            retries: 2
        )
        if res.code == 404 {
            return .success([])
        }
        guard res.code == 200 else {
            return .failure(GitHubAPIError(statusCode: res.code, message: extractMessage(res.json, fallback: "Không đọc được thư mục")))
        }
        if let arr = res.json as? [[String: Any]] {
            let items = arr.compactMap { GitHubContentItem.parse($0) }
                .sorted { a, b in
                    if a.isDirectory != b.isDirectory { return a.isDirectory }
                    return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
                }
            return .success(items)
        }
        if let single = res.json as? [String: Any], let item = GitHubContentItem.parse(single) {
            return .success([item])
        }
        return .success([])
    }

    func downloadFileContent(token: String, owner: String, repo: String, path: String, branch: String) async -> Result<Data, GitHubAPIError> {
        let encodedPath = encodeRepoPath(path)
        let br = branch.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? branch
        let res = await jsonRequest(
            token: token,
            method: "GET",
            path: "/repos/\(owner)/\(repo)/contents/\(encodedPath)?ref=\(br)",
            retries: 2
        )
        guard res.code == 200, let dict = res.json as? [String: Any] else {
            return .failure(GitHubAPIError(statusCode: res.code, message: extractMessage(res.json, fallback: "Không sao lưu được tệp")))
        }
        if let b64 = dict["content"] as? String {
            let clean = b64.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")
            if let data = Data(base64Encoded: clean) {
                return .success(data)
            }
        }
        return .failure(GitHubAPIError(statusCode: res.code, message: "Tệp quá lớn để sao lưu cục bộ"))
    }

    /// Tải trực tiếp tệp raw (hỗ trợ cả kho Private và tệp lớn hơn 1 MB).
    func downloadFileRaw(
        token: String,
        owner: String,
        repo: String,
        path: String,
        branch: String
    ) async -> Result<Data, GitHubAPIError> {
        let encodedPath = encodeRepoPath(path)
        let br = branch.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? branch
        guard let url = URL(string: Self.apiBase + "/repos/\(owner)/\(repo)/contents/\(encodedPath)?ref=\(br)") else {
            return .failure(GitHubAPIError(statusCode: 0, message: "Đường dẫn tệp không hợp lệ"))
        }

        let maxAttempts = 3
        var lastErr = GitHubAPIError(statusCode: 0, message: "Tải tệp bị gián đoạn")

        for attempt in 1...maxAttempts {
            if Task.isCancelled {
                return .failure(GitHubAPIError(statusCode: 0, message: "Đã hủy tải tệp"))
            }

            var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 120)
            req.httpMethod = "GET"
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
            req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
            req.setValue("ZERO-Deploy-iOS/1.3", forHTTPHeaderField: "User-Agent")

            do {
                let (data, response) = try await downloadSession.data(for: req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200 {
                    return .success(data)
                }
                if code == 404 {
                    return .failure(GitHubAPIError(statusCode: 404, message: "Không tìm thấy tệp trên nhánh \(branch)"))
                }
                if code == 401 || code == 403 {
                    return .failure(GitHubAPIError(statusCode: code, message: "Token hết hạn hoặc thiếu quyền đọc kho"))
                }
                lastErr = GitHubAPIError(statusCode: code, message: "Tải tệp thất bại (HTTP \(code))")
                if !isTransientStatus(code) || attempt == maxAttempts {
                    return .failure(lastErr)
                }
            } catch {
                if Task.isCancelled {
                    return .failure(GitHubAPIError(statusCode: 0, message: "Đã hủy tải tệp"))
                }
                lastErr = GitHubAPIError(statusCode: 0, message: "Kết nối bị gián đoạn khi tải tệp")
                if attempt == maxAttempts {
                    return .failure(lastErr)
                }
            }

            try? await Task.sleep(nanoseconds: UInt64(attempt) * 1_200_000_000)
        }

        return .failure(lastErr)
    }

    /// Tải toàn bộ mã nguồn của nhánh hiện tại dưới dạng gói .zip (hỗ trợ kho Private).
    func downloadRepoZipball(
        token: String,
        owner: String,
        repo: String,
        branch: String
    ) async -> Result<Data, GitHubAPIError> {
        let encodedBranch = encodeRepoPath(branch.trimmingCharacters(in: .whitespacesAndNewlines))
        let suffix = encodedBranch.isEmpty ? "" : "/\(encodedBranch)"
        guard let url = URL(string: Self.apiBase + "/repos/\(owner)/\(repo)/zipball\(suffix)") else {
            return .failure(GitHubAPIError(statusCode: 0, message: "Đường dẫn tải kho không hợp lệ"))
        }

        let maxAttempts = 3
        var lastErr = GitHubAPIError(statusCode: 0, message: "Tải gói kho bị gián đoạn")

        for attempt in 1...maxAttempts {
            if Task.isCancelled {
                return .failure(GitHubAPIError(statusCode: 0, message: "Đã hủy tải kho"))
            }

            var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 180)
            req.httpMethod = "GET"
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
            req.setValue("ZERO-Deploy-iOS/1.3", forHTTPHeaderField: "User-Agent")

            do {
                let (data, response) = try await downloadSession.data(for: req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200, !data.isEmpty {
                    return .success(data)
                }
                if code == 404 {
                    return .failure(GitHubAPIError(statusCode: 404, message: "Kho đang trống hoặc không thấy nhánh \(branch)"))
                }
                if code == 401 || code == 403 {
                    return .failure(GitHubAPIError(statusCode: code, message: "Token hết hạn hoặc thiếu quyền tải kho"))
                }
                lastErr = GitHubAPIError(statusCode: code, message: "Tải gói .zip thất bại (HTTP \(code))")
                if !isTransientStatus(code) || attempt == maxAttempts {
                    return .failure(lastErr)
                }
            } catch {
                if Task.isCancelled {
                    return .failure(GitHubAPIError(statusCode: 0, message: "Đã hủy tải kho"))
                }
                lastErr = GitHubAPIError(statusCode: 0, message: "Mất kết nối khi tải kho .zip")
                if attempt == maxAttempts {
                    return .failure(lastErr)
                }
            }

            try? await Task.sleep(nanoseconds: UInt64(attempt) * 1_400_000_000)
        }

        return .failure(lastErr)
    }

    func restoreFile(token: String, owner: String, repo: String, path: String, data: Data, branch: String) async -> Result<Void, GitHubAPIError> {
        let encodedPath = encodeRepoPath(path)
        let b64 = data.base64EncodedString()
        let res = await jsonRequest(
            token: token,
            method: "PUT",
            path: "/repos/\(owner)/\(repo)/contents/\(encodedPath)",
            body: [
                "message": "Restore \(path) via ZERO DEPLOY",
                "content": b64,
                "branch": branch
            ],
            retries: 2
        )
        guard res.code == 200 || res.code == 201 else {
            return .failure(GitHubAPIError(statusCode: res.code, message: extractMessage(res.json, fallback: "Khôi phục tệp thất bại")))
        }
        return .success(())
    }

    func deleteFile(token: String, owner: String, repo: String, path: String, sha: String, branch: String) async -> Result<Void, GitHubAPIError> {
        let encodedPath = encodeRepoPath(path)
        let res = await jsonRequest(
            token: token,
            method: "DELETE",
            path: "/repos/\(owner)/\(repo)/contents/\(encodedPath)",
            body: [
                "message": "Delete \(path) via ZERO DEPLOY",
                "sha": sha,
                "branch": branch
            ]
        )
        guard res.code == 200 || res.code == 204 else {
            return .failure(GitHubAPIError(statusCode: res.code, message: extractMessage(res.json, fallback: "Xóa tệp thất bại")))
        }
        return .success(())
    }

    // MARK: - 1-Commit Atomic Multi-File Push (Git Data API + Auto-Retry)

    func pushFiles(
        token: String,
        owner: String,
        repo: String,
        branch: String,
        files: [StagedFile],
        commitMessage: String,
        replaceAll: Bool,
        onProgress: @escaping @Sendable (Int, Int, String) -> Void
    ) async -> Result<String, GitHubAPIError> {
        guard !files.isEmpty else {
            return .failure(GitHubAPIError(statusCode: 0, message: "Chưa có tệp nào để đẩy"))
        }

        let encodedBranch = encodeRepoPath(branch)

        // 1. Lấy ref nhánh hiện tại (tự khởi tạo README nếu kho trống)
        var refRes = await jsonRequest(
            token: token,
            method: "GET",
            path: "/repos/\(owner)/\(repo)/git/ref/heads/\(encodedBranch)",
            retries: 2
        )
        if refRes.code == 401 {
            return .failure(GitHubAPIError(statusCode: 401, message: "Token không hợp lệ hoặc đã hết hạn"))
        }

        if refRes.code == 404 || refRes.code == 409 {
            let readmeB64 = Data("# \(repo)\n".utf8).base64EncodedString()
            let initRes = await jsonRequest(
                token: token,
                method: "PUT",
                path: "/repos/\(owner)/\(repo)/contents/README.md",
                body: [
                    "message": "Init \(repo) via ZERO DEPLOY",
                    "content": readmeB64,
                    "branch": branch
                ],
                retries: 2
            )
            guard initRes.code == 200 || initRes.code == 201 else {
                return .failure(GitHubAPIError(statusCode: initRes.code, message: extractMessage(initRes.json, fallback: "Không khởi tạo được nhánh \(branch)")))
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            refRes = await jsonRequest(
                token: token,
                method: "GET",
                path: "/repos/\(owner)/\(repo)/git/ref/heads/\(encodedBranch)",
                retries: 2
            )
        }

        guard refRes.code == 200,
              let refDict = refRes.json as? [String: Any],
              let objDict = refDict["object"] as? [String: Any],
              let parentCommitSha = objDict["sha"] as? String else {
            return .failure(GitHubAPIError(statusCode: refRes.code, message: extractMessage(refRes.json, fallback: "Không đọc được nhánh \(branch)")))
        }

        let cmRes = await jsonRequest(
            token: token,
            method: "GET",
            path: "/repos/\(owner)/\(repo)/git/commits/\(parentCommitSha)",
            retries: 2
        )
        guard cmRes.code == 200,
              let cmDict = cmRes.json as? [String: Any],
              let treeDict = cmDict["tree"] as? [String: Any],
              let baseTreeSha = treeDict["sha"] as? String else {
            return .failure(GitHubAPIError(statusCode: cmRes.code, message: "Không đọc được commit gốc"))
        }

        // 2. Đẩy song song tối đa 6 tệp/lượt thành blob base64 (tự thử lại 3 lần mỗi tệp, nhanh gấp 4-5x)
        let total = files.count
        let maxConcurrent = min(6, max(1, total))
        var uploadedByIndex: [Int: [String: String]] = [:]
        var doneCount = 0
        var firstError: GitHubAPIError? = nil

        await withTaskGroup(of: (Int, String, Result<String, GitHubAPIError>).self) { group in
            var nextIndex = 0

            while nextIndex < maxConcurrent {
                let idx = nextIndex
                let file = files[idx]
                nextIndex += 1
                group.addTask {
                    let res = await self.uploadSingleBlob(token: token, owner: owner, repo: repo, file: file)
                    return (idx, file.relativePath, res)
                }
            }

            while let (idx, relPath, res) = await group.next() {
                switch res {
                case .success(let sha):
                    uploadedByIndex[idx] = [
                        "path": relPath,
                        "mode": "100644",
                        "type": "blob",
                        "sha": sha
                    ]
                    doneCount += 1
                    onProgress(doneCount, total, relPath)

                    if nextIndex < total && firstError == nil && !Task.isCancelled {
                        let nextIdx = nextIndex
                        let nextFile = files[nextIdx]
                        nextIndex += 1
                        group.addTask {
                            let r = await self.uploadSingleBlob(token: token, owner: owner, repo: repo, file: nextFile)
                            return (nextIdx, nextFile.relativePath, r)
                        }
                    }
                case .failure(let err):
                    if firstError == nil {
                        firstError = err
                    }
                    group.cancelAll()
                }
            }
        }

        if Task.isCancelled {
            return .failure(GitHubAPIError(statusCode: 0, message: "Đã hủy tiến trình đẩy"))
        }
        if let err = firstError {
            return .failure(err)
        }
        let treeItems: [[String: String]] = (0..<total).compactMap { uploadedByIndex[$0] }

        // 3. Tạo Git Tree (replaceAll = true sẽ dọn sạch file cũ không còn trong gói mới)
        var treePayload: [String: Any] = ["tree": treeItems]
        if !replaceAll {
            treePayload["base_tree"] = baseTreeSha
        }
        let treeRes = await jsonRequest(
            token: token,
            method: "POST",
            path: "/repos/\(owner)/\(repo)/git/trees",
            body: treePayload,
            retries: 2
        )
        guard treeRes.code == 201,
              let tDict = treeRes.json as? [String: Any],
              let newTreeSha = tDict["sha"] as? String else {
            return .failure(GitHubAPIError(statusCode: treeRes.code, message: extractMessage(treeRes.json, fallback: "Lỗi tạo cây thư mục Git")))
        }

        // 4. Tạo 1 commit gộp duy nhất
        let newCmRes = await jsonRequest(
            token: token,
            method: "POST",
            path: "/repos/\(owner)/\(repo)/git/commits",
            body: [
                "message": commitMessage,
                "tree": newTreeSha,
                "parents": [parentCommitSha]
            ],
            retries: 2
        )
        guard newCmRes.code == 201,
              let ncDict = newCmRes.json as? [String: Any],
              let newCommitSha = ncDict["sha"] as? String else {
            return .failure(GitHubAPIError(statusCode: newCmRes.code, message: extractMessage(newCmRes.json, fallback: "Lỗi tạo commit")))
        }

        // 5. Cập nhật nhánh (chẩn đoán chính xác lỗi workflow scope vs lệch commit)
        let patchRes = await jsonRequest(
            token: token,
            method: "PATCH",
            path: "/repos/\(owner)/\(repo)/git/refs/heads/\(encodedBranch)",
            body: [
                "sha": newCommitSha,
                "force": false
            ],
            retries: 2
        )
        guard patchRes.code == 200 else {
            let rawMsg = extractMessage(patchRes.json, fallback: "Lỗi cập nhật nhánh \(branch)")
            let low = rawMsg.lowercased()
            var msg = rawMsg
            if low.contains("workflow") || low.contains("refusing to allow") {
                msg = "Token thiếu quyền 'workflow' — bấm Lấy Token Nhanh để cấp đủ quyền"
            } else if low.contains("fast forward") || low.contains("fast-forward") {
                msg = "Nhánh \(branch) vừa thay đổi trên GitHub — bấm đẩy lại để đồng bộ"
            } else if patchRes.code == 403 {
                msg = "Token thiếu quyền ghi hoặc thiếu scope 'workflow'"
            }
            return .failure(GitHubAPIError(statusCode: patchRes.code, message: msg))
        }

        return .success(newCommitSha)
    }

    private func uploadSingleBlob(
        token: String,
        owner: String,
        repo: String,
        file: StagedFile
    ) async -> Result<String, GitHubAPIError> {
        if Task.isCancelled {
            return .failure(GitHubAPIError(statusCode: 0, message: "Đã hủy tiến trình đẩy"))
        }
        let b64 = file.data.base64EncodedString()
        let blobRes = await jsonRequest(
            token: token,
            method: "POST",
            path: "/repos/\(owner)/\(repo)/git/blobs",
            body: [
                "content": b64,
                "encoding": "base64"
            ],
            timeout: 60,
            retries: 3
        )
        guard blobRes.code == 201,
              let bDict = blobRes.json as? [String: Any],
              let sha = bDict["sha"] as? String else {
            let rawMsg = extractMessage(blobRes.json, fallback: "Lỗi đẩy tệp \(file.relativePath)")
            var friendly = rawMsg
            if blobRes.code == 403 {
                friendly = "Token không có quyền ghi vào kho \(repo)"
            } else if blobRes.code == 0 {
                friendly = "Mất mạng khi đẩy tệp \(file.relativePath) — thử lại nhé"
            }
            return .failure(GitHubAPIError(statusCode: blobRes.code, message: friendly))
        }
        return .success(sha)
    }

    // MARK: - GitHub Actions Watch & Artifact Download

    func listWorkflowRuns(token: String, owner: String, repo: String) async -> Result<[GitHubWorkflowRun], GitHubAPIError> {
        let res = await jsonRequest(
            token: token,
            method: "GET",
            path: "/repos/\(owner)/\(repo)/actions/runs?per_page=15",
            retries: 2
        )
        guard res.code == 200,
              let dict = res.json as? [String: Any],
              let runs = dict["workflow_runs"] as? [[String: Any]] else {
            return .failure(GitHubAPIError(statusCode: res.code, message: extractMessage(res.json, fallback: "Không đọc được Actions")))
        }
        return .success(runs.compactMap { GitHubWorkflowRun.parse($0) })
    }

    func getWorkflowRun(token: String, owner: String, repo: String, runId: Int) async -> Result<GitHubWorkflowRun, GitHubAPIError> {
        let res = await jsonRequest(
            token: token,
            method: "GET",
            path: "/repos/\(owner)/\(repo)/actions/runs/\(runId)",
            retries: 2
        )
        guard res.code == 200,
              let dict = res.json as? [String: Any],
              let run = GitHubWorkflowRun.parse(dict) else {
            return .failure(GitHubAPIError(statusCode: res.code, message: "Không đọc được trạng thái phiên đúc"))
        }
        return .success(run)
    }

    func listArtifacts(token: String, owner: String, repo: String, runId: Int) async -> Result<[GitHubArtifact], GitHubAPIError> {
        let res = await jsonRequest(
            token: token,
            method: "GET",
            path: "/repos/\(owner)/\(repo)/actions/runs/\(runId)/artifacts",
            retries: 2
        )
        guard res.code == 200,
              let dict = res.json as? [String: Any],
              let arr = dict["artifacts"] as? [[String: Any]] else {
            return .failure(GitHubAPIError(statusCode: res.code, message: "Không lấy được danh sách gói Artifact"))
        }
        return .success(arr.compactMap { GitHubArtifact.parse($0) })
    }

    func downloadArtifactBinary(token: String, urlString: String) async -> Result<Data, GitHubAPIError> {
        guard let url = URL(string: urlString) else {
            return .failure(GitHubAPIError(statusCode: 0, message: "URL tải Artifact không hợp lệ"))
        }

        let maxAttempts = 3
        var lastErr = GitHubAPIError(statusCode: 0, message: "Tải gói IPA bị gián đoạn")

        for attempt in 1...maxAttempts {
            if Task.isCancelled {
                return .failure(GitHubAPIError(statusCode: 0, message: "Đã hủy tải gói IPA"))
            }

            var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 180)
            req.httpMethod = "GET"
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.setValue("ZERO-Deploy-iOS/1.1", forHTTPHeaderField: "User-Agent")

            do {
                let (data, response) = try await downloadSession.data(for: req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200, !data.isEmpty {
                    return .success(data)
                }
                if code == 410 {
                    return .failure(GitHubAPIError(statusCode: 410, message: "Gói IPA trên GitHub đã hết hạn (quá 30 ngày)"))
                }
                if code == 401 || code == 403 {
                    return .failure(GitHubAPIError(statusCode: code, message: "Token hết hạn hoặc thiếu quyền tải Artifact"))
                }
                lastErr = GitHubAPIError(statusCode: code, message: "Tải gói IPA thất bại (HTTP \(code))")
                if !isTransientStatus(code) || attempt == maxAttempts {
                    return .failure(lastErr)
                }
            } catch {
                if Task.isCancelled {
                    return .failure(GitHubAPIError(statusCode: 0, message: "Đã hủy tải gói IPA"))
                }
                lastErr = GitHubAPIError(statusCode: 0, message: "Tải gói IPA bị gián đoạn — kiểm tra mạng rồi bấm Tải IPA")
                if attempt == maxAttempts {
                    return .failure(lastErr)
                }
            }

            try? await Task.sleep(nanoseconds: UInt64(attempt) * 1_500_000_000)
        }

        return .failure(lastErr)
    }

    func downloadWorkflowRunLogs(token: String, owner: String, repo: String, runId: Int) async -> Result<Data, GitHubAPIError> {
        guard let url = URL(string: "\(Self.apiBase)/repos/\(owner)/\(repo)/actions/runs/\(runId)/logs") else {
            return .failure(GitHubAPIError(statusCode: 0, message: "URL tải Log Actions không hợp lệ"))
        }

        let maxAttempts = 4
        var lastErr = GitHubAPIError(statusCode: 0, message: "Chưa tải được tệp log từ GitHub")

        for attempt in 1...maxAttempts {
            if Task.isCancelled {
                return .failure(GitHubAPIError(statusCode: 0, message: "Đã hủy tải log"))
            }

            var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 90)
            req.httpMethod = "GET"
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            req.setValue("ZERO-Deploy-iOS/1.4", forHTTPHeaderField: "User-Agent")

            do {
                let (data, response) = try await downloadSession.data(for: req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 200, !data.isEmpty {
                    return .success(data)
                }
                if code == 410 {
                    return .failure(GitHubAPIError(statusCode: 410, message: "File log phiên #\(runId) đã hết hạn trên GitHub"))
                }
                if code == 401 || code == 403 {
                    return .failure(GitHubAPIError(statusCode: code, message: "Token thiếu quyền đọc Log Actions (cần quyền actions/repo)"))
                }
                // GitHub đôi khi trả 404 trong vài giây đầu ngay sau khi job vừa kết thúc
                if code == 404 && attempt < maxAttempts {
                    lastErr = GitHubAPIError(statusCode: 404, message: "GitHub đang đóng gói file log phiên #\(runId)...")
                    try? await Task.sleep(nanoseconds: UInt64(attempt) * 2_000_000_000)
                    continue
                }
                lastErr = GitHubAPIError(statusCode: code, message: "Tải log thất bại (HTTP \(code))")
                if !isTransientStatus(code) || attempt == maxAttempts {
                    return .failure(lastErr)
                }
            } catch {
                if Task.isCancelled {
                    return .failure(GitHubAPIError(statusCode: 0, message: "Đã hủy tải log"))
                }
                lastErr = GitHubAPIError(statusCode: 0, message: "Mạng chập chờn khi tải file log Actions")
                if attempt == maxAttempts {
                    return .failure(lastErr)
                }
            }

            try? await Task.sleep(nanoseconds: UInt64(attempt) * 1_800_000_000)
        }

        return .failure(lastErr)
    }

    func rerunWorkflowRun(token: String, owner: String, repo: String, runId: Int, failedOnly: Bool = false) async -> Result<Void, GitHubAPIError> {
        let suffix = failedOnly ? "rerun-failed-jobs" : "rerun"
        let res = await jsonRequest(
            token: token,
            method: "POST",
            path: "/repos/\(owner)/\(repo)/actions/runs/\(runId)/\(suffix)",
            retries: 1
        )
        if (200...299).contains(res.code) {
            return .success(())
        }
        return .failure(GitHubAPIError(statusCode: res.code, message: extractMessage(res.json, fallback: "Không kích hoạt đúc lại được (HTTP \(res.code))")))
    }

    func cancelWorkflowRun(token: String, owner: String, repo: String, runId: Int) async -> Result<Void, GitHubAPIError> {
        let res = await jsonRequest(
            token: token,
            method: "POST",
            path: "/repos/\(owner)/\(repo)/actions/runs/\(runId)/cancel",
            retries: 1
        )
        if (200...299).contains(res.code) {
            return .success(())
        }
        return .failure(GitHubAPIError(statusCode: res.code, message: extractMessage(res.json, fallback: "Không dừng được phiên trên GitHub (HTTP \(res.code))")))
    }

    // MARK: - Render Server Health Probe

    func probeRenderHealth(baseURL: String) async -> RenderHealthState {
        let clean = baseURL.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let pingURL = URL(string: clean + "/ping"),
              let healthURL = URL(string: clean + "/health") else {
            return .failed(reason: "URL Server chưa hợp lệ")
        }

        let start = CFAbsoluteTimeGetCurrent()
        var pingReq = URLRequest(url: pingURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        pingReq.setValue("ZERO-Deploy-iOS/1.1", forHTTPHeaderField: "User-Agent")
        do {
            let (_, resp) = try await apiSession.data(for: pingReq)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200 else {
                return .failed(reason: "Server đang khởi động lại (HTTP \(code))")
            }
        } catch {
            return .failed(reason: "Không kết nối được Server")
        }
        let ms = max(1, Int((CFAbsoluteTimeGetCurrent() - start) * 1000.0))

        var healthReq = URLRequest(url: healthURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        healthReq.setValue("ZERO-Deploy-iOS/1.1", forHTTPHeaderField: "User-Agent")
        do {
            let (data, resp) = try await apiSession.data(for: healthReq)
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200,
                  let dict = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                return .online(pingMs: ms, version: "LIVE")
            }
            let st = ((dict["state"] as? String) ?? "ONLINE").uppercased()
            let ver = (dict["ver"] as? String) ?? "1.0"
            if st == "MAINTENANCE" {
                let notice = (dict["maint_notice"] as? String) ?? "Đang bảo trì"
                return .maintenance(notice: notice)
            }
            return .online(pingMs: ms, version: "v\(ver)")
        } catch {
            return .online(pingMs: ms, version: "LIVE")
        }
    }

    private func encodeRepoPath(_ path: String) -> String {
        path.split(separator: "/")
            .map { seg in
                String(seg).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? String(seg)
            }
            .joined(separator: "/")
    }
}
