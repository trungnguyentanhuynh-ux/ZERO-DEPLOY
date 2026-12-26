import Foundation

struct RenderAPIError: Error {
    let statusCode: Int
    let message: String
}

final class RenderAPIClient {
    static let shared = RenderAPIClient()
    private static let apiBase = "https://api.render.com/v1"

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 50
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        cfg.urlCache = nil
        cfg.tlsMinimumSupportedProtocolVersion = .TLSv12
        return URLSession(configuration: cfg)
    }()

    private init() {}

    private func request(
        apiKey: String,
        method: String,
        path: String,
        queryItems: [URLQueryItem]? = nil,
        body: Any? = nil,
        retries: Int = 1
    ) async -> (code: Int, json: Any) {
        guard var comps = URLComponents(string: Self.apiBase + path) else {
            return (0, ["message": "URL Render không hợp lệ"])
        }
        if let queryItems = queryItems, !queryItems.isEmpty {
            comps.queryItems = queryItems
        }
        guard let url = comps.url else {
            return (0, ["message": "URL Render không hợp lệ"])
        }

        let maxAttempts = max(1, retries)
        var lastRes: (code: Int, json: Any) = (0, ["message": "Kết nối Render không ổn định"])

        for attempt in 1...maxAttempts {
            if Task.isCancelled {
                return (0, ["message": "Đã hủy yêu cầu"])
            }
            var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
            req.httpMethod = method.uppercased()
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue("ZERO-Deploy-iOS/1.2", forHTTPHeaderField: "User-Agent")
            if let body = body {
                req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
                req.httpBody = try? JSONSerialization.data(withJSONObject: body)
            }
            do {
                let (data, response) = try await session.data(for: req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                let parsed: Any = data.isEmpty ? [:] : ((try? JSONSerialization.jsonObject(with: data)) ?? [:])
                lastRes = (code, parsed)
                if (code != 0 && !(500...599).contains(code)) || attempt == maxAttempts {
                    return lastRes
                }
            } catch {
                lastRes = (0, ["message": "Kết nối Render không ổn định"])
                if attempt == maxAttempts {
                    return lastRes
                }
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        return lastRes
    }

    private func mapError(_ code: Int, _ json: Any, fallback: String) -> RenderAPIError {
        if code == 401 || code == 403 {
            return RenderAPIError(statusCode: code, message: "Render API Key không hợp lệ hoặc hết hạn")
        }
        if code == 429 {
            return RenderAPIError(statusCode: code, message: "Gọi Render quá nhanh, chờ vài giây")
        }
        if let dict = json as? [String: Any], let m = dict["message"] as? String, !m.isEmpty {
            return RenderAPIError(statusCode: code, message: m)
        }
        return RenderAPIError(statusCode: code, message: fallback)
    }

    // MARK: - Owners & Services

    func listOwners(apiKey: String) async -> Result<[RenderOwnerItem], RenderAPIError> {
        let res = await request(apiKey: apiKey, method: "GET", path: "/owners", queryItems: [URLQueryItem(name: "limit", value: "20")], retries: 2)
        guard res.code == 200, let arr = res.json as? [[String: Any]] else {
            return .failure(mapError(res.code, res.json, fallback: "Không tải được workspace Render"))
        }
        return .success(arr.compactMap { RenderOwnerItem.parse($0) })
    }

    func listServices(apiKey: String) async -> Result<[RenderServiceItem], RenderAPIError> {
        let res = await request(apiKey: apiKey, method: "GET", path: "/services", queryItems: [URLQueryItem(name: "limit", value: "50")], retries: 2)
        guard res.code == 200, let arr = res.json as? [[String: Any]] else {
            return .failure(mapError(res.code, res.json, fallback: "Không tải được danh sách Render"))
        }
        return .success(arr.compactMap { RenderServiceItem.parse($0) })
    }

    func createWebService(
        apiKey: String,
        ownerId: String,
        name: String,
        repoURL: String,
        branch: String,
        region: String = "singapore",
        plan: String = "free",
        buildCommand: String = "pip install -r requirements.txt",
        startCommand: String = "uvicorn server:app --host 0.0.0.0 --port $PORT",
        envVars: [(key: String, value: String)] = []
    ) async -> Result<RenderServiceItem, RenderAPIError> {
        let envPayload: [[String: String]] = envVars
            .filter { !$0.key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map { ["key": $0.key.trimmingCharacters(in: .whitespacesAndNewlines), "value": $0.value] }

        var details: [String: Any] = [
            "runtime": "python",
            "plan": plan,
            "region": region,
            "envSpecificDetails": [
                "buildCommand": buildCommand,
                "startCommand": startCommand
            ]
        ]

        var payload: [String: Any] = [
            "type": "web_service",
            "name": name,
            "ownerId": ownerId,
            "repo": repoURL,
            "branch": branch,
            "autoDeploy": "yes",
            "serviceDetails": details
        ]
        if !envPayload.isEmpty {
            payload["envVars"] = envPayload
        }

        var res = await request(apiKey: apiKey, method: "POST", path: "/services", body: payload)

        if res.code == 400, let dict = res.json as? [String: Any],
           let msg = (dict["message"] as? String)?.lowercased(),
           msg.contains("env") || msg.contains("runtime") {
            details.removeValue(forKey: "runtime")
            details["env"] = "python"
            payload["serviceDetails"] = details
            res = await request(apiKey: apiKey, method: "POST", path: "/services", body: payload)
        }

        guard (200...299).contains(res.code), let dict = res.json as? [String: Any] else {
            let err = mapError(res.code, res.json, fallback: "Không tạo được Web Service mới")
            let low = err.message.lowercased()
            if low.contains("repo") || low.contains("access") || low.contains("permission") || low.contains("not found") {
                return .failure(RenderAPIError(
                    statusCode: err.statusCode,
                    message: "Render chưa có quyền đọc kho Private này — vào GitHub → Settings → Applications → Render bật 'All repositories' nhé"
                ))
            }
            return .failure(err)
        }

        if let parsed = RenderServiceItem.parse(dict) {
            return .success(parsed)
        }
        return .failure(RenderAPIError(statusCode: res.code, message: "Đã tạo dịch vụ — bấm làm mới để xem"))
    }

    // MARK: - Environment Variables

    func listEnvVars(apiKey: String, serviceId: String) async -> Result<[RenderEnvVar], RenderAPIError> {
        let res = await request(
            apiKey: apiKey,
            method: "GET",
            path: "/services/\(serviceId)/env-vars",
            queryItems: [URLQueryItem(name: "limit", value: "100")],
            retries: 2
        )
        guard res.code == 200, let arr = res.json as? [[String: Any]] else {
            return .failure(mapError(res.code, res.json, fallback: "Không tải được biến môi trường"))
        }
        let parsed = arr.compactMap { RenderEnvVar.parse($0) }
        let sorted = parsed.sorted { a, b in
            if a.isZeroSecret != b.isZeroSecret { return a.isZeroSecret }
            return a.key.localizedCaseInsensitiveCompare(b.key) == .orderedAscending
        }
        return .success(sorted)
    }

    func upsertEnvVar(apiKey: String, serviceId: String, key: String, value: String) async -> Result<Void, RenderAPIError> {
        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else {
            return .failure(RenderAPIError(statusCode: 0, message: "Tên biến không được để trống"))
        }
        let encodedKey = cleanKey.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? cleanKey
        let res = await request(
            apiKey: apiKey,
            method: "PUT",
            path: "/services/\(serviceId)/env-vars/\(encodedKey)",
            body: ["value": value],
            retries: 2
        )
        if (200...299).contains(res.code) {
            return .success(())
        }
        if res.code == 404 || res.code == 405 {
            guard case .success(var current) = await listEnvVars(apiKey: apiKey, serviceId: serviceId) else {
                return .failure(mapError(res.code, res.json, fallback: "Không cập nhật được biến \(cleanKey)"))
            }
            current.removeAll { $0.key == cleanKey }
            current.append(RenderEnvVar(key: cleanKey, value: value))
            let arrBody = current.map { ["key": $0.key, "value": $0.value] }
            let bulkRes = await request(
                apiKey: apiKey,
                method: "PUT",
                path: "/services/\(serviceId)/env-vars",
                body: arrBody,
                retries: 1
            )
            if (200...299).contains(bulkRes.code) {
                return .success(())
            }
            return .failure(mapError(bulkRes.code, bulkRes.json, fallback: "Không lưu được biến \(cleanKey)"))
        }
        return .failure(mapError(res.code, res.json, fallback: "Không lưu được biến \(cleanKey)"))
    }

    func deleteEnvVar(apiKey: String, serviceId: String, key: String) async -> Result<Void, RenderAPIError> {
        let cleanKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let encodedKey = cleanKey.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? cleanKey
        let res = await request(
            apiKey: apiKey,
            method: "DELETE",
            path: "/services/\(serviceId)/env-vars/\(encodedKey)",
            retries: 1
        )
        guard (200...299).contains(res.code) else {
            return .failure(mapError(res.code, res.json, fallback: "Không xóa được biến \(cleanKey)"))
        }
        return .success(())
    }

    // MARK: - Deploys, Logs & Lifecycle

    func latestDeployStatus(apiKey: String, serviceId: String) async -> String {
        let res = await request(
            apiKey: apiKey,
            method: "GET",
            path: "/services/\(serviceId)/deploys",
            queryItems: [URLQueryItem(name: "limit", value: "1")],
            retries: 2
        )
        guard res.code == 200, let arr = res.json as? [[String: Any]], let first = arr.first else {
            return ""
        }
        let dep = (first["deploy"] as? [String: Any]) ?? first
        return ((dep["status"] as? String) ?? "").lowercased()
    }

    func fetchServiceLogs(apiKey: String, ownerId: String, serviceId: String, limit: Int = 50) async -> Result<[RenderLogEntry], RenderAPIError> {
        var q: [URLQueryItem] = [
            URLQueryItem(name: "resource", value: serviceId),
            URLQueryItem(name: "limit", value: "\(limit)"),
            URLQueryItem(name: "direction", value: "backward")
        ]
        if !ownerId.isEmpty {
            q.append(URLQueryItem(name: "ownerId", value: ownerId))
        }
        let res = await request(apiKey: apiKey, method: "GET", path: "/logs", queryItems: q, retries: 1)
        guard res.code == 200 else {
            return .failure(mapError(res.code, res.json, fallback: "Chưa tải được nhật ký Render"))
        }
        var rawList: [[String: Any]] = []
        if let dict = res.json as? [String: Any], let arr = dict["logs"] as? [[String: Any]] {
            rawList = arr
        } else if let arr = res.json as? [[String: Any]] {
            rawList = arr
        }
        let parsed = rawList.enumerated().compactMap { RenderLogEntry.parse($0.element, index: $0.offset) }
        return .success(parsed)
    }

    func restartService(apiKey: String, serviceId: String) async -> Result<Void, RenderAPIError> {
        let res = await request(apiKey: apiKey, method: "POST", path: "/services/\(serviceId)/restart")
        guard (200...299).contains(res.code) else {
            return .failure(mapError(res.code, res.json, fallback: "Không thể khởi động lại dịch vụ"))
        }
        return .success(())
    }

    func triggerDeploy(apiKey: String, serviceId: String) async -> Result<Void, RenderAPIError> {
        let res = await request(
            apiKey: apiKey,
            method: "POST",
            path: "/services/\(serviceId)/deploys",
            body: ["clearCache": "do_not_clear"]
        )
        guard (200...299).contains(res.code) else {
            return .failure(mapError(res.code, res.json, fallback: "Không thể kích hoạt Deploy mới"))
        }
        return .success(())
    }

    func suspendService(apiKey: String, serviceId: String) async -> Result<Void, RenderAPIError> {
        let res = await request(apiKey: apiKey, method: "POST", path: "/services/\(serviceId)/suspend")
        guard (200...299).contains(res.code) else {
            return .failure(mapError(res.code, res.json, fallback: "Không thể tạm dừng dịch vụ"))
        }
        return .success(())
    }

    func resumeService(apiKey: String, serviceId: String) async -> Result<Void, RenderAPIError> {
        let res = await request(apiKey: apiKey, method: "POST", path: "/services/\(serviceId)/resume")
        guard (200...299).contains(res.code) else {
            return .failure(mapError(res.code, res.json, fallback: "Không thể bật lại dịch vụ"))
        }
        return .success(())
    }

    func deleteService(apiKey: String, serviceId: String) async -> Result<Void, RenderAPIError> {
        let res = await request(apiKey: apiKey, method: "DELETE", path: "/services/\(serviceId)")
        guard (200...299).contains(res.code) else {
            return .failure(mapError(res.code, res.json, fallback: "Không thể xóa dịch vụ Render"))
        }
        return .success(())
    }
}
