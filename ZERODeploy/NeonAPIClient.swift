import Foundation
import Security

struct NeonAPIError: Error {
    let statusCode: Int
    let message: String
}

enum NeonURIHelper {
    /// Tự động làm sạch chuỗi DATABASE_URL từ Neon:
    /// - Gỡ bỏ tiền tố `psql '...'`, dấu nháy, xuống dòng
    /// - Gỡ bỏ `channel_binding=require` (hay gây lỗi driver PostgreSQL trên Render)
    /// - Luôn giữ `sslmode=require`
    static func sanitizeDatabaseURL(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return "" }

        if s.lowercased().hasPrefix("psql ") {
            s = String(s.dropFirst(5)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        while (s.hasPrefix("'") && s.hasSuffix("'")) || (s.hasPrefix("\"") && s.hasSuffix("\"")) {
            guard s.count >= 2 else { break }
            s = String(s.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        s = s.replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: " ", with: "")

        if s.lowercased().hasPrefix("postgres://") {
            s = "postgresql://" + String(s.dropFirst("postgres://".count))
        }

        guard s.lowercased().hasPrefix("postgresql://"),
              var comps = URLComponents(string: s) else {
            return s
        }

        var items = comps.queryItems ?? []
        items.removeAll { $0.name.lowercased() == "channel_binding" }
        if !items.contains(where: { $0.name.lowercased() == "sslmode" }) {
            items.append(URLQueryItem(name: "sslmode", value: "require"))
        }
        comps.queryItems = items.isEmpty ? nil : items
        return comps.string ?? s
    }

    static func generateSecret(length: Int = 32) -> String {
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789")
        var bytes = [UInt8](repeating: 0, count: max(12, length))
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status == errSecSuccess {
            return String(bytes.map { chars[Int($0) % chars.count] })
        }
        return String((0..<max(12, length)).map { _ in chars.randomElement() ?? "Z" })
    }
}

final class NeonAPIClient {
    static let shared = NeonAPIClient()
    private static let apiBase = "https://console.neon.tech/api/v2"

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
        body: [String: Any]? = nil,
        retries: Int = 1
    ) async -> (code: Int, json: Any) {
        guard var comps = URLComponents(string: Self.apiBase + path) else {
            return (0, ["message": "URL Neon không hợp lệ"])
        }
        if let queryItems = queryItems, !queryItems.isEmpty {
            comps.queryItems = queryItems
        }
        guard let url = comps.url else {
            return (0, ["message": "URL Neon không hợp lệ"])
        }

        let maxAttempts = max(1, retries)
        var lastRes: (code: Int, json: Any) = (0, ["message": "Kết nối Neon không ổn định"])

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
                lastRes = (0, ["message": "Kết nối Neon không ổn định"])
                if attempt == maxAttempts {
                    return lastRes
                }
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        return lastRes
    }

    private func mapError(_ code: Int, _ json: Any, fallback: String) -> NeonAPIError {
        if code == 401 || code == 403 {
            return NeonAPIError(statusCode: code, message: "Neon API Key không hợp lệ hoặc hết hạn")
        }
        if code == 429 {
            return NeonAPIError(statusCode: code, message: "Gọi Neon quá nhanh, chờ vài giây")
        }
        if let dict = json as? [String: Any], let m = dict["message"] as? String, !m.isEmpty {
            return NeonAPIError(statusCode: code, message: m)
        }
        return NeonAPIError(statusCode: code, message: fallback)
    }

    func listOrganizations(apiKey: String) async -> [NeonOrganization] {
        let res = await request(apiKey: apiKey, method: "GET", path: "/users/me/organizations", retries: 2)
        guard res.code == 200,
              let dict = res.json as? [String: Any],
              let arr = dict["organizations"] as? [[String: Any]] else {
            return []
        }
        return arr.compactMap { NeonOrganization.parse($0) }
    }

    func listProjects(apiKey: String, orgs: [NeonOrganization]) async -> Result<[NeonProjectItem], NeonAPIError> {
        var collected: [NeonProjectItem] = []
        var seenIds: Set<String> = []
        var anySuccess = false
        var lastErr: NeonAPIError? = nil

        for org in orgs {
            let res = await request(
                apiKey: apiKey,
                method: "GET",
                path: "/projects",
                queryItems: [
                    URLQueryItem(name: "org_id", value: org.id),
                    URLQueryItem(name: "limit", value: "50")
                ],
                retries: 2
            )
            if res.code == 200,
               let dict = res.json as? [String: Any],
               let arr = dict["projects"] as? [[String: Any]] {
                anySuccess = true
                for raw in arr {
                    if let p = NeonProjectItem.parse(raw), !seenIds.contains(p.id) {
                        seenIds.insert(p.id)
                        collected.append(p)
                    }
                }
            } else if res.code == 401 || res.code == 403 {
                return .failure(mapError(res.code, res.json, fallback: "Neon API Key không hợp lệ"))
            } else {
                lastErr = mapError(res.code, res.json, fallback: "Không tải được dự án Neon")
            }
        }

        let personalRes = await request(
            apiKey: apiKey,
            method: "GET",
            path: "/projects",
            queryItems: [URLQueryItem(name: "limit", value: "50")],
            retries: 2
        )
        if personalRes.code == 200,
           let dict = personalRes.json as? [String: Any],
           let arr = dict["projects"] as? [[String: Any]] {
            anySuccess = true
            for raw in arr {
                if let p = NeonProjectItem.parse(raw), !seenIds.contains(p.id) {
                    seenIds.insert(p.id)
                    collected.append(p)
                }
            }
        } else if !anySuccess {
            return .failure(mapError(personalRes.code, personalRes.json, fallback: lastErr?.message ?? "Không tải được danh sách Neon DB"))
        }

        return .success(collected)
    }

    func createProject(
        apiKey: String,
        name: String,
        regionId: String = "aws-ap-southeast-1",
        orgId: String? = nil
    ) async -> Result<(project: NeonProjectItem, cleanURI: String), NeonAPIError> {
        var projDict: [String: Any] = [
            "name": name,
            "region_id": regionId
        ]
        if let orgId = orgId, !orgId.isEmpty {
            projDict["org_id"] = orgId
        }

        let res = await request(
            apiKey: apiKey,
            method: "POST",
            path: "/projects",
            body: ["project": projDict],
            retries: 1
        )
        guard (200...299).contains(res.code),
              let dict = res.json as? [String: Any],
              let pDict = dict["project"] as? [String: Any],
              let project = NeonProjectItem.parse(pDict) else {
            return .failure(mapError(res.code, res.json, fallback: "Không tạo được dự án Neon DB"))
        }

        var cleanURI = ""
        if case .success(let pooled) = await fetchPooledConnectionURI(apiKey: apiKey, projectId: project.id),
           !pooled.isEmpty {
            cleanURI = pooled
        } else if let uris = dict["connection_uris"] as? [[String: Any]],
                  let first = uris.first,
                  let rawURI = first["connection_uri"] as? String {
            cleanURI = NeonURIHelper.sanitizeDatabaseURL(rawURI)
        }

        return .success((project, cleanURI))
    }

    func fetchPooledConnectionURI(apiKey: String, projectId: String) async -> Result<String, NeonAPIError> {
        let brRes = await request(apiKey: apiKey, method: "GET", path: "/projects/\(projectId)/branches", retries: 2)
        var branchId = ""
        if brRes.code == 200,
           let dict = brRes.json as? [String: Any],
           let arr = dict["branches"] as? [[String: Any]] {
            if let def = arr.first(where: { (($0["default"] as? Bool) ?? false) || (($0["primary"] as? Bool) ?? false) }),
               let bid = def["id"] as? String {
                branchId = bid
            } else if let first = arr.first, let bid = first["id"] as? String {
                branchId = bid
            }
        }

        var dbName = "neondb"
        var roleName = "neondb_owner"

        if !branchId.isEmpty {
            async let dbReq = request(apiKey: apiKey, method: "GET", path: "/projects/\(projectId)/branches/\(branchId)/databases", retries: 1)
            async let roleReq = request(apiKey: apiKey, method: "GET", path: "/projects/\(projectId)/branches/\(branchId)/roles", retries: 1)
            let (dbRes, roleRes) = await (dbReq, roleReq)

            if dbRes.code == 200,
               let dict = dbRes.json as? [String: Any],
               let arr = dict["databases"] as? [[String: Any]],
               let firstName = (arr.first(where: { ($0["name"] as? String) == "neondb" }) ?? arr.first)?["name"] as? String {
                dbName = firstName
            }
            if roleRes.code == 200,
               let dict = roleRes.json as? [String: Any],
               let arr = dict["roles"] as? [[String: Any]],
               let firstRole = (arr.first(where: { ($0["name"] as? String) == "neondb_owner" }) ?? arr.first)?["name"] as? String {
                roleName = firstRole
            }
        }

        var qItems: [URLQueryItem] = [
            URLQueryItem(name: "database_name", value: dbName),
            URLQueryItem(name: "role_name", value: roleName),
            URLQueryItem(name: "pooled", value: "true")
        ]
        if !branchId.isEmpty {
            qItems.append(URLQueryItem(name: "branch_id", value: branchId))
        }

        let uriRes = await request(
            apiKey: apiKey,
            method: "GET",
            path: "/projects/\(projectId)/connection_uri",
            queryItems: qItems,
            retries: 2
        )
        guard uriRes.code == 200,
              let dict = uriRes.json as? [String: Any],
              let rawURI = dict["uri"] as? String,
              !rawURI.isEmpty else {
            return .failure(mapError(uriRes.code, uriRes.json, fallback: "Không lấy được link DATABASE_URL từ Neon"))
        }

        let cleaned = NeonURIHelper.sanitizeDatabaseURL(rawURI)
        return .success(cleaned)
    }

    func deleteProject(apiKey: String, projectId: String) async -> Result<Void, NeonAPIError> {
        let res = await request(apiKey: apiKey, method: "DELETE", path: "/projects/\(projectId)", retries: 1)
        guard (200...299).contains(res.code) else {
            return .failure(mapError(res.code, res.json, fallback: "Không thể xóa dự án Neon"))
        }
        return .success(())
    }
}
