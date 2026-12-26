import Foundation
import SwiftUI
import UIKit

@MainActor
final class DeployViewModel: ObservableObject {
    // MARK: - Accounts & Repos
    @Published var accounts: [GitHubAccount] = []
    @Published var activeAccountId: String? = nil
    @Published var showAccountManager: Bool = false
    @Published var isVerifyingAccount: Bool = false

    @Published var repos: [GitHubRepo] = []
    @Published var isLoadingRepos: Bool = false
    @Published var selectedTab: DeployTab = .iosBuild
    @Published var toast: DeployToast? = nil

    // MARK: - iOS Builder State
    @Published var iosSelectedRepoFullName: String = ""
    @Published var iosZipName: String = ""
    @Published var iosZipSize: Int = 0
    @Published var iosStagedFiles: [StagedFile] = []
    @Published var iosReplaceAll: Bool = true
    @Published var iosTurboBuildEnabled: Bool = true
    @Published var iosCommitMessage: String = "Build iOS IPA via ZERO DEPLOY"
    @Published var isBuildingIPA: Bool = false
    @Published var iosProgress: Double = 0
    @Published var iosStatusLabel: String = "Sẵn sàng nhận gói .zip"
    @Published var iosElapsedSec: Int = 0
    @Published var iosLogs: [DeployLogLine] = []
    @Published var builtIPAURL: URL? = nil
    @Published var builtIPASize: Int = 0
    @Published var localInboxZips: [URL] = []
    @Published var autoFetchLogsOnFailure: Bool = true
    @Published var isFetchingActionLogs: Bool = false
    @Published var latestActionLogsZipURL: URL? = nil
    @Published var latestActionLogsZipSize: Int = 0
    @Published var latestActionRunId: Int? = nil
    @Published var latestActionRunRepo: String = ""
    @Published var latestActionLogFileName: String = ""
    @Published var extractedErrorCount: Int = 0
    @Published var extractedErrorLines: [String] = []
    @Published var extractedErrorSummary: String = ""
    @Published var fullBuildLogText: String = ""
    @Published var recentWorkflowRuns: [GitHubWorkflowRun] = []
    @Published var isLoadingRecentRuns: Bool = false

    // MARK: - Server Deploy State
    @Published var serverSelectedRepoFullName: String = ""
    @Published var serverStagedFiles: [StagedFile] = []
    @Published var serverTargetPrefix: String = ""
    @Published var serverReplaceAll: Bool = false
    @Published var serverCommitMessage: String = "Deploy server update"
    @Published var isPushingServer: Bool = false
    @Published var serverProgress: Double = 0
    @Published var serverLogs: [DeployLogLine] = []
    @Published var renderURL: String = ""
    @Published var renderHealth: RenderHealthState = .idle

    // MARK: - Render Cloud API State (Kéo khóa Admin & Restart/Deploy)
    @Published var hasRenderKey: Bool = false
    @Published var renderServices: [RenderServiceItem] = []
    @Published var selectedRenderServiceId: String = ""
    @Published var renderEnvVars: [RenderEnvVar] = []
    @Published var renderDeployStatus: String = ""
    @Published var isLoadingRender: Bool = false
    @Published var isMutatingRender: Bool = false
    @Published var showRenderKeyEditor: Bool = false
    @Published var renderOwners: [RenderOwnerItem] = []
    @Published var selectedRenderOwnerId: String = ""
    @Published var renderLogs: [RenderLogEntry] = []
    @Published var isLoadingRenderLogs: Bool = false
    @Published var showCreateRenderService: Bool = false
    @Published var prefillRenderDatabaseURL: String = ""

    // MARK: - Neon PostgreSQL API State
    @Published var hasNeonKey: Bool = false
    @Published var showNeonKeyEditor: Bool = false
    @Published var neonOrganizations: [NeonOrganization] = []
    @Published var selectedNeonOrgId: String = ""
    @Published var neonProjects: [NeonProjectItem] = []
    @Published var selectedNeonProjectId: String = ""
    @Published var neonConnectionURI: String = ""
    @Published var isLoadingNeon: Bool = false
    @Published var isMutatingNeon: Bool = false

    // MARK: - Safety Guard, Undo & Trash State (Chống xóa nhầm 3 tầng)
    @Published var safeDeleteLockEnabled: Bool = true
    @Published var envTrash: [EnvVarBackupRecord] = []
    @Published var deletedGitHubFiles: [DeletedGitHubFileRecord] = []
    @Published var undoBanner: UndoBannerState? = nil
    @Published var pendingDeleteTarget: DestructiveActionTarget? = nil
    @Published var activeDeleteCountdown: PendingDestructiveCountdown? = nil

    // MARK: - Repo Explorer State
    @Published var explorerRepoFullName: String = ""
    @Published var explorerPath: String = ""
    @Published var explorerItems: [GitHubContentItem] = []
    @Published var isLoadingContents: Bool = false
    @Published var isMutatingRepo: Bool = false
    @Published var togglingVisibilityRepoId: Int? = nil
    @Published var downloadingFilePath: String? = nil
    @Published var isDownloadingRepoZip: Bool = false
    @Published var downloadingRepoZipId: Int? = nil
    @Published var storageStats: ZeroStorageStats = .empty
    @Published var isCleaningStorage: Bool = false
    @Published var lastDownloadedExplorerFileURL: URL? = nil
    @Published var lastDownloadedExplorerFileSize: Int = 0
    @Published var pendingExplorerShare: ShareFileItem? = nil

    // MARK: - v8: AI Source Text Exporter (.zip / Repo -> .txt)
    @Published var showSourceExportSheet: Bool = false
    @Published var sourceExportSplitMode: SourceExportSplitMode = .auto220KB
    @Published var isExportingSourceTxt: Bool = false
    @Published var sourceExportStatus: String = ""
    @Published var sourceExportBundle: SourceExportBundle? = nil
    @Published var sourceExportRawFiles: [StagedFile] = []
    @Published var sourceExportProjectName: String = ""
    @Published var sourceExportSourceDesc: String = ""

    // MARK: - Managed Tasks (Hủy sạch khi đổi tài khoản / chuyển màn hình)
    private var toastTask: Task<Void, Never>?
    private var reposTask: Task<Void, Never>?
    private var iosBuildTask: Task<Void, Never>?
    private var iosTimerTask: Task<Void, Never>?
    private var actionLogsTask: Task<Void, Never>?
    private var recentRunsTask: Task<Void, Never>?
    private var serverPushTask: Task<Void, Never>?
    private var explorerTask: Task<Void, Never>?
    private var explorerDownloadTask: Task<Void, Never>?
    private var renderListTask: Task<Void, Never>?
    private var renderDetailTask: Task<Void, Never>?
    private var renderLogsTask: Task<Void, Never>?
    private var neonListTask: Task<Void, Never>?
    private var neonURITask: Task<Void, Never>?
    private var undoBannerTask: Task<Void, Never>?
    private var deleteCountdownTask: Task<Void, Never>?
    private var sourceExportTask: Task<Void, Never>?

    // Theo dõi phiên đúc đang chạy để tự nối lại khi mở khóa màn hình iPhone
    private var activeBuildStartDate: Date? = nil
    private var activeBuildRepo: GitHubRepo? = nil
    private var activeBuildRunId: Int? = nil
    private var activeBuildCommitSha: String? = nil

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    private static let defaultsIOSRepoPrefix = "zero_deploy_ios_repo_"
    private static let defaultsServerRepoPrefix = "zero_deploy_srv_repo_"
    private static let defaultsRenderURLKey = "zero_deploy_render_url"
    private static let defaultsRenderSvcKey = "zero_deploy_render_svc_id"
    private static let defaultsNeonProjKey = "zero_deploy_neon_proj_id"

    init() {
        accounts = DeployKeychain.loadAccounts()
        if let savedId = DeployKeychain.loadActiveAccountId(),
           accounts.contains(where: { $0.id == savedId }) {
            activeAccountId = savedId
        } else {
            activeAccountId = accounts.first?.id
        }
        if let savedRender = UserDefaults.standard.string(forKey: Self.defaultsRenderURLKey), !savedRender.isEmpty {
            renderURL = savedRender
        }
        scanSavedLocalIPA()
        scanLocalInboxZips()
        hasRenderKey = DeployKeychain.loadRenderApiKey() != nil
        if activeAccount != nil {
            loadRepos()
        }
        envTrash = DeployKeychain.loadEnvTrash()
        hasNeonKey = DeployKeychain.loadNeonApiKey() != nil
        if hasRenderKey {
            loadRenderServices(silent: true)
        }
        if hasNeonKey {
            loadNeonProjects(silent: true)
        }
        Task.detached(priority: .utility) { [weak self] in
            ZeroStorageCleaner.autoCleanupOnLaunch()
            let stats = ZeroStorageCleaner.computeStats()
            await MainActor.run {
                self?.storageStats = stats
                self?.scanLocalInboxZips()
                self?.scanSavedLocalIPA()
            }
        }
    }

    var activeAccount: GitHubAccount? {
        guard let id = activeAccountId else { return accounts.first }
        return accounts.first(where: { $0.id == id }) ?? accounts.first
    }

    var iosSelectedRepo: GitHubRepo? {
        repos.first(where: { $0.fullName == iosSelectedRepoFullName })
    }

    var serverSelectedRepo: GitHubRepo? {
        repos.first(where: { $0.fullName == serverSelectedRepoFullName })
    }

    var explorerRepo: GitHubRepo? {
        repos.first(where: { $0.fullName == explorerRepoFullName })
    }

    // MARK: - Scene Phase (Tự nối lại phiên đúc sau khi khóa màn hình / chuyển app)

    func handleScenePhaseChange(_ phase: ScenePhase) {
        guard phase == .active else { return }
        scanLocalInboxZips()

        if isBuildingIPA, let start = activeBuildStartDate {
            iosElapsedSec = max(0, Int(Date().timeIntervalSince(start)))
            // Nếu task theo dõi bị iOS đóng băng lâu hoặc dừng giữa chừng -> tự khởi động lại vòng theo dõi
            if iosBuildTask == nil || iosBuildTask?.isCancelled == true {
                if let acc = activeAccount, let repo = activeBuildRepo {
                    let resumeId = activeBuildRunId
                    let resumeSha = activeBuildCommitSha
                    appendIOSLog("Đã mở lại app — tiếp tục theo dõi phiên đúc...", level: .info)
                    startIOSTimer(from: start)
                    iosBuildTask = Task { [weak self] in
                        guard let self else { return }
                        await self.watchAndFetchIPA(
                            token: acc.token,
                            repo: repo,
                            targetCommitSha: resumeSha,
                            resumeRunId: resumeId
                        )
                    }
                }
            }
        }
    }

    // MARK: - Toast & Logging

    func showToast(_ message: String, kind: DeployToastKind, duration: Double = 2.8) {
        toastTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) {
            toast = DeployToast(message: message, kind: kind)
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            if Task.isCancelled { return }
            withAnimation(.easeIn(duration: 0.2)) {
                self?.toast = nil
            }
        }
    }

    private func appendIOSLog(_ text: String, level: DeployLogLevel = .info) {
        let line = DeployLogLine(id: UUID(), time: Self.timeFormatter.string(from: Date()), text: text, level: level)
        withAnimation(.easeOut(duration: 0.2)) {
            iosLogs.append(line)
            if iosLogs.count > 60 {
                iosLogs.removeFirst(iosLogs.count - 60)
            }
        }
    }

    private func appendServerLog(_ text: String, level: DeployLogLevel = .info) {
        let line = DeployLogLine(id: UUID(), time: Self.timeFormatter.string(from: Date()), text: text, level: level)
        withAnimation(.easeOut(duration: 0.2)) {
            serverLogs.append(line)
            if serverLogs.count > 60 {
                serverLogs.removeFirst(serverLogs.count - 60)
            }
        }
    }

    // MARK: - Account Management (Keychain)

    private func resetGitHubInFlightWork() {
        reposTask?.cancel()
        reposTask = nil
        isLoadingRepos = false

        explorerTask?.cancel()
        explorerTask = nil
        isLoadingContents = false

        explorerDownloadTask?.cancel()
        explorerDownloadTask = nil
        downloadingFilePath = nil
        isDownloadingRepoZip = false
        downloadingRepoZipId = nil

        serverPushTask?.cancel()
        serverPushTask = nil
        isPushingServer = false

        iosBuildTask?.cancel()
        iosBuildTask = nil
        stopIOSTimer()
        isBuildingIPA = false
        clearActiveBuildContext()

        actionLogsTask?.cancel()
        actionLogsTask = nil
        isFetchingActionLogs = false

        recentRunsTask?.cancel()
        recentRunsTask = nil
        isLoadingRecentRuns = false
    }

    func addAccount(rawToken: String, onSuccess: @escaping () -> Void = {}) {
        let tok = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard tok.count >= 16 else {
            ZeroHaptics.error()
            showToast("Dán GitHub Token hợp lệ (ghp_ / github_pat_)", kind: .error)
            return
        }
        guard !isVerifyingAccount else { return }
        isVerifyingAccount = true
        ZeroHaptics.light()

        Task { [weak self] in
            let res = await GitHubAPIClient.shared.verifyToken(tok)
            guard let self else { return }
            self.isVerifyingAccount = false

            switch res {
            case .success(let info):
                self.resetGitHubInFlightWork()
                let loginLow = info.login.lowercased()
                if let idx = self.accounts.firstIndex(where: { $0.login.lowercased() == loginLow }) {
                    self.accounts[idx].token = tok
                    self.accounts[idx].name = info.name
                    self.accounts[idx].scopes = info.scopes
                    self.activeAccountId = self.accounts[idx].id
                } else {
                    let acc = GitHubAccount(
                        id: UUID().uuidString,
                        login: info.login,
                        name: info.name,
                        token: tok,
                        scopes: info.scopes,
                        addedAt: Date()
                    )
                    self.accounts.insert(acc, at: 0)
                    self.activeAccountId = acc.id
                }
                DeployKeychain.saveAccounts(self.accounts)
                DeployKeychain.saveActiveAccountId(self.activeAccountId)
                ZeroHaptics.success()
                self.showToast("✓ Đã kết nối @\(info.login)", kind: .ok)
                self.loadRepos()
                onSuccess()
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.4)
            }
        }
    }

    func switchAccount(_ acc: GitHubAccount) {
        guard acc.id != activeAccountId else {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                showAccountManager = false
            }
            return
        }
        ZeroHaptics.selection()
        resetGitHubInFlightWork()
        activeAccountId = acc.id
        DeployKeychain.saveActiveAccountId(acc.id)
        repos = []
        explorerRepoFullName = ""
        explorerPath = ""
        explorerItems = []
        lastDownloadedExplorerFileURL = nil
        lastDownloadedExplorerFileSize = 0
        pendingExplorerShare = nil
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
            showAccountManager = false
        }
        showToast("✓ Đã chuyển sang @\(acc.login)", kind: .ok, duration: 2.0)
        loadRepos()
    }

    func removeAccount(_ acc: GitHubAccount) {
        ZeroHaptics.medium()
        let removingActive = (activeAccountId == acc.id)
        accounts.removeAll { $0.id == acc.id }
        if removingActive {
            resetGitHubInFlightWork()
            activeAccountId = accounts.first?.id
        }
        DeployKeychain.saveAccounts(accounts)
        DeployKeychain.saveActiveAccountId(activeAccountId)
        if removingActive {
            repos = []
            iosSelectedRepoFullName = ""
            serverSelectedRepoFullName = ""
            explorerRepoFullName = ""
            explorerPath = ""
            explorerItems = []
            lastDownloadedExplorerFileURL = nil
            lastDownloadedExplorerFileSize = 0
            pendingExplorerShare = nil
            if activeAccount != nil {
                loadRepos()
            }
        }
        showToast("Đã gỡ tài khoản @\(acc.login)", kind: .info)
    }

    // MARK: - Repo Listing & Selection Persistence

    func loadRepos(silent: Bool = false) {
        guard let acc = activeAccount else { return }
        reposTask?.cancel()
        isLoadingRepos = true
        let targetAccId = acc.id
        let targetLogin = acc.login
        let token = acc.token

        reposTask = Task { [weak self] in
            let res = await GitHubAPIClient.shared.listRepos(token: token)
            guard let self, !Task.isCancelled, self.activeAccount?.id == targetAccId else { return }
            self.isLoadingRepos = false

            switch res {
            case .success(let list):
                self.repos = list
                self.restoreRepoSelections(for: targetLogin, from: list)
                if !silent && !list.isEmpty {
                    ZeroHaptics.light()
                }
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error)
            }
        }
    }

    private func restoreRepoSelections(for login: String, from list: [GitHubRepo]) {
        let writable = list.filter { $0.canPush }
        let pool = writable.isEmpty ? list : writable

        let savedIOS = UserDefaults.standard.string(forKey: Self.defaultsIOSRepoPrefix + login) ?? ""
        if list.contains(where: { $0.fullName == savedIOS }) {
            iosSelectedRepoFullName = savedIOS
        } else if let iosGuess = pool.first(where: { $0.name.lowercased().contains("ios") || $0.name.lowercased().contains("deploy") }) {
            iosSelectedRepoFullName = iosGuess.fullName
        } else {
            iosSelectedRepoFullName = pool.first?.fullName ?? ""
        }

        let savedSrv = UserDefaults.standard.string(forKey: Self.defaultsServerRepoPrefix + login) ?? ""
        if list.contains(where: { $0.fullName == savedSrv }) {
            serverSelectedRepoFullName = savedSrv
        } else if let srvGuess = pool.first(where: {
            let n = $0.name.lowercased()
            return n.contains("core") || n.contains("server") || n.contains("api") || n.contains("backend")
        }) {
            serverSelectedRepoFullName = srvGuess.fullName
        } else {
            serverSelectedRepoFullName = pool.first?.fullName ?? ""
        }
    }

    func selectIOSRepo(_ fullName: String) {
        ZeroHaptics.selection()
        iosSelectedRepoFullName = fullName
        if let login = activeAccount?.login {
            UserDefaults.standard.set(fullName, forKey: Self.defaultsIOSRepoPrefix + login)
        }
    }

    func selectServerRepo(_ fullName: String) {
        ZeroHaptics.selection()
        serverSelectedRepoFullName = fullName
        if let login = activeAccount?.login {
            UserDefaults.standard.set(fullName, forKey: Self.defaultsServerRepoPrefix + login)
        }
    }

    // MARK: - iOS Builder (.zip -> GitHub -> Actions -> .ipa)

    nonisolated static func readDataSafely(from url: URL) throws -> Data {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        // Đọc trực tiếp trước (nhanh nhất với asCopy: true & thư mục Documents nội bộ)
        if let direct = try? Data(contentsOf: url), !direct.isEmpty {
            return direct
        }

        // Dự phòng qua NSFileCoordinator cho iCloud Drive / File Provider bên thứ ba (a-Shell)
        var coordErr: NSError?
        var readResult: Result<Data, Error>?
        let coordinator = NSFileCoordinator()
        coordinator.coordinate(readingItemAt: url, options: .withoutChanges, error: &coordErr) { coordinatedURL in
            do {
                let data = try Data(contentsOf: coordinatedURL)
                readResult = .success(data)
            } catch {
                readResult = .failure(error)
            }
        }
        if let err = coordErr { throw err }
        switch readResult {
        case .success(let data):
            return data
        case .failure(let err):
            throw err
        case .none:
            return try Data(contentsOf: url)
        }
    }

    func scanLocalInboxZips() {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            localInboxZips = []
            return
        }
        var found: [URL] = []
        let dirsToCheck = [docs, docs.appendingPathComponent("Inbox")]
        for dir in dirsToCheck {
            guard let items = try? FileManager.default.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.contentModificationDateKey],
                options: .skipsHiddenFiles
            ) else { continue }
            found.append(contentsOf: items.filter { $0.pathExtension.lowercased() == "zip" })
        }
        localInboxZips = found.sorted { a, b in
            let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return da > db
        }
    }

    func handleIncomingExternalURL(_ url: URL) {
        if url.pathExtension.lowercased() == "zip" {
            selectedTab = .iosBuild
            importIOSZip(url: url)
        } else {
            selectedTab = .serverPush
            importServerFiles(urls: [url])
        }
        scanLocalInboxZips()
    }

    func importIOSZip(url: URL) {
        guard !isBuildingIPA else {
            showToast("Đang đúc IPA, chờ xong hoặc dừng trước", kind: .info)
            return
        }
        let fileName = url.lastPathComponent
        iosStatusLabel = "Đang giải nén \(fileName)..."

        Task { [weak self] in
            let workResult: Result<(rawCount: Int, files: [StagedFile]), Error> = await Task.detached(priority: .userInitiated) {
                do {
                    defer { ZeroStorageCleaner.cleanupTemporaryPickerCopy(url) }
                    let raw = try DeployViewModel.readDataSafely(from: url)
                    guard !raw.isEmpty else {
                        return .failure(ZeroZipError.invalidArchive)
                    }
                    let files = try ZeroZipReader.extractEntries(from: raw, stripSingleWrapperDir: true)
                    return .success((rawCount: raw.count, files: files))
                } catch {
                    return .failure(error)
                }
            }.value

            guard let self else { return }
            switch workResult {
            case .success(let payload):
                let files = payload.files
                let hasProject = files.contains(where: { $0.relativePath == "project.yml" })
                let hasWorkflow = files.contains(where: { $0.relativePath.hasPrefix(".github/workflows/") })

                if !hasProject || !hasWorkflow {
                    ZeroHaptics.error()
                    self.iosStatusLabel = "Gói .zip thiếu project.yml hoặc workflow"
                    self.appendIOSLog("Bỏ qua \(fileName): thiếu project.yml hoặc workflow", level: .error)
                    self.showToast("File .zip thiếu project.yml hoặc workflow đúc IPA", kind: .error, duration: 3.4)
                    return
                }

                self.iosZipName = fileName
                self.iosZipSize = payload.rawCount
                self.iosStagedFiles = files
                self.iosProgress = 0
                self.iosStatusLabel = "Đã nạp \(files.count) tệp · Sẵn sàng đúc"
                self.iosLogs = []
                self.appendIOSLog("✓ Đã nạp \(fileName) (\(ByteFormatter.format(payload.rawCount)) · \(files.count) tệp)", level: .ok)
                ZeroHaptics.success()
                self.showToast("✓ Đã nạp \(fileName) (\(files.count) tệp)", kind: .ok)

            case .failure(let error):
                ZeroHaptics.error()
                let msg = (error as? ZeroZipError)?.message ?? "Không đọc được \(fileName)"
                self.iosStatusLabel = msg
                self.appendIOSLog(msg, level: .error)
                self.showToast(msg, kind: .error, duration: 3.4)
            }
        }
    }

    func startIOSBuild() {
        guard let acc = activeAccount else {
            showAccountManager = true
            return
        }
        guard let repo = iosSelectedRepo else {
            ZeroHaptics.error()
            showToast("Chọn kho GitHub đích trước khi đúc", kind: .error)
            return
        }
        guard !iosStagedFiles.isEmpty else {
            ZeroHaptics.error()
            showToast("Chọn gói .zip mã nguồn iOS trước", kind: .error)
            return
        }
        guard !isBuildingIPA else { return }

        isBuildingIPA = true
        iosProgress = 0.04
        iosElapsedSec = 0
        iosStatusLabel = "Đang đẩy \(iosStagedFiles.count) tệp lên \(repo.name)..."
        iosLogs = []
        clearActionLogsCard()
        appendIOSLog("Bắt đầu đẩy \(iosStagedFiles.count) tệp -> \(repo.fullName) (\(repo.defaultBranch))", level: .info)
        ZeroHaptics.medium()

        let startDate = Date()
        activeBuildStartDate = startDate
        activeBuildRepo = repo
        activeBuildRunId = nil
        activeBuildCommitSha = nil
        startIOSTimer(from: startDate)

        var files = iosStagedFiles
        if iosTurboBuildEnabled {
            let opt = TurboBuildOptimizer.optimize(files: files)
            files = opt.files
            if !opt.notes.isEmpty {
                appendIOSLog("⚡ Turbo Đúc Nhanh: " + opt.notes.joined(separator: " · "), level: .ok)
            }
        }
        let msg = iosCommitMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Build iOS IPA via ZERO DEPLOY"
            : iosCommitMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        let replace = iosReplaceAll

        iosBuildTask?.cancel()
        iosBuildTask = Task { [weak self] in
            let pushRes = await GitHubAPIClient.shared.pushFiles(
                token: acc.token,
                owner: repo.owner,
                repo: repo.name,
                branch: repo.defaultBranch,
                files: files,
                commitMessage: msg,
                replaceAll: replace,
                onProgress: { done, total, relPath in
                    Task { @MainActor [weak self] in
                        guard let self, self.isBuildingIPA else { return }
                        let frac = Double(done) / Double(max(1, total))
                        self.iosProgress = 0.05 + frac * 0.25
                        self.iosStatusLabel = "Đang đẩy [\(done)/\(total)] \(relPath)"
                        if done == total || done % 4 == 1 {
                            self.appendIOSLog("[\(done)/\(total)] \(relPath)", level: .ok)
                        }
                    }
                }
            )

            guard let self, !Task.isCancelled else { return }
            switch pushRes {
            case .failure(let err):
                self.finishIOSBuildWithError(err.message)
                return
            case .success(let commitSha):
                self.activeBuildCommitSha = commitSha
                let shortSha = String(commitSha.prefix(8))
                self.appendIOSLog("Đã đẩy commit \(shortSha) — Chờ macOS nhận lệnh...", level: .ok)
                self.iosProgress = 0.34
                self.iosStatusLabel = "Chờ máy ảo macOS nhận lệnh..."
                await self.watchAndFetchIPA(token: acc.token, repo: repo, targetCommitSha: commitSha, resumeRunId: nil)
            }
        }
    }

    func fetchLatestIPAFromActions() {
        guard let acc = activeAccount else {
            showAccountManager = true
            return
        }
        guard let repo = iosSelectedRepo else {
            ZeroHaptics.error()
            showToast("Chọn kho GitHub iOS trước", kind: .error)
            return
        }
        guard !isBuildingIPA else { return }

        isBuildingIPA = true
        iosProgress = 0.35
        iosElapsedSec = 0
        iosStatusLabel = "Đang tìm phiên đúc gần nhất..."
        iosLogs = []
        appendIOSLog("Kiểm tra GitHub Actions của \(repo.fullName)...", level: .info)
        ZeroHaptics.light()

        let startDate = Date()
        activeBuildStartDate = startDate
        activeBuildRepo = repo
        activeBuildRunId = nil
        activeBuildCommitSha = nil
        startIOSTimer(from: startDate)

        iosBuildTask?.cancel()
        iosBuildTask = Task { [weak self] in
            guard let self else { return }
            await self.watchAndFetchIPA(token: acc.token, repo: repo, targetCommitSha: nil, resumeRunId: nil)
        }
    }

    func cancelIOSBuild() {
        iosBuildTask?.cancel()
        iosBuildTask = nil
        stopIOSTimer()
        isBuildingIPA = false
        clearActiveBuildContext()
        iosStatusLabel = "Đã hủy theo dõi"
        appendIOSLog("Người dùng đã dừng theo dõi", level: .warn)
        ZeroHaptics.light()
    }

    private func clearActiveBuildContext() {
        activeBuildStartDate = nil
        activeBuildRepo = nil
        activeBuildRunId = nil
        activeBuildCommitSha = nil
    }

    private func pickBestRun(from runs: [GitHubWorkflowRun], targetCommitSha: String?) -> GitHubWorkflowRun? {
        if let sha = targetCommitSha {
            let matching = runs.filter { $0.headSha == sha }
            return matching.first(where: { $0.isLikelyIPABuild }) ?? matching.first
        }

        // Khi bấm "Tải IPA": ưu tiên phiên đang chạy, nếu không thì lấy bản đúc THÀNH CÔNG gần nhất
        if let activeIPARun = runs.first(where: { $0.status != "completed" && $0.isLikelyIPABuild }) {
            return activeIPARun
        }
        if let latestGoodIPA = runs.first(where: { $0.status == "completed" && $0.conclusion == "success" && $0.isLikelyIPABuild }) {
            return latestGoodIPA
        }
        if let latestGoodAny = runs.first(where: { $0.status == "completed" && $0.conclusion == "success" }) {
            return latestGoodAny
        }
        return runs.first
    }

    private func watchAndFetchIPA(
        token: String,
        repo: GitHubRepo,
        targetCommitSha: String?,
        resumeRunId: Int?
    ) async {
        var matchedRun: GitHubWorkflowRun? = nil

        // Nếu đang nối lại phiên cũ sau khi mở khóa màn hình -> hỏi thẳng runId đó
        if let rid = resumeRunId {
            if case .success(let existing) = await GitHubAPIClient.shared.getWorkflowRun(token: token, owner: repo.owner, repo: repo.name, runId: rid) {
                matchedRun = existing
            }
        }

        // Chờ tối đa ~72s để workflow mới xuất hiện
        if matchedRun == nil {
            let maxTries = targetCommitSha != nil ? 18 : 2
            for attempt in 0..<maxTries {
                if Task.isCancelled { return }
                if targetCommitSha != nil {
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                } else if attempt > 0 {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                }
                if Task.isCancelled { return }

                let runsRes = await GitHubAPIClient.shared.listWorkflowRuns(token: token, owner: repo.owner, repo: repo.name)
                if case .success(let runs) = runsRes {
                    matchedRun = pickBestRun(from: runs, targetCommitSha: targetCommitSha)
                }
                if matchedRun != nil { break }
            }
        }

        guard var run = matchedRun else {
            finishIOSBuildWithError("Chưa thấy phiên Actions nào trên kho \(repo.name)")
            return
        }

        activeBuildRunId = run.id
        appendIOSLog("Bắt được phiên #\(run.id) (\(run.name) · \(run.status))", level: .ok)
        iosProgress = max(iosProgress, 0.45)

        // Theo dõi cho đến khi completed (tối đa 12 phút)
        let deadline = (activeBuildStartDate ?? Date()).addingTimeInterval(720)
        var lastStatus = ""
        var consecutivePollErrors = 0

        while run.status != "completed" {
            if Task.isCancelled { return }
            if Date() > deadline {
                finishIOSBuildWithError("Quá thời gian chờ 12 phút — bấm 'Tải IPA' để kiểm tra lại")
                return
            }

            if run.status != lastStatus {
                lastStatus = run.status
                let label = run.status == "queued" ? "Đang xếp hàng máy ảo macOS..." : "Xcode đang biên dịch ARM64..."
                iosStatusLabel = label
                appendIOSLog("Trạng thái: \(run.status)", level: .info)
            }

            let buildFrac = min(0.40, Double(iosElapsedSec) / 240.0 * 0.40)
            iosProgress = max(iosProgress, 0.45 + buildFrac)

            try? await Task.sleep(nanoseconds: 7_000_000_000)
            if Task.isCancelled { return }

            let pollRes = await GitHubAPIClient.shared.getWorkflowRun(token: token, owner: repo.owner, repo: repo.name, runId: run.id)
            switch pollRes {
            case .success(let updated):
                run = updated
                consecutivePollErrors = 0
            case .failure:
                consecutivePollErrors += 1
                if consecutivePollErrors == 3 {
                    appendIOSLog("Mạng hơi chậm, đang tự thử nối lại...", level: .warn)
                }
            }
        }

        guard run.conclusion == "success" else {
            let conc = run.conclusion.isEmpty ? "error" : run.conclusion
            latestActionRunId = run.id
            latestActionRunRepo = repo.fullName
            if autoFetchLogsOnFailure {
                iosStatusLabel = "Đúc thất bại (\(conc)) · Đang tự tải & lọc lỗi..."
                appendIOSLog("Đúc thất bại (\(conc)) — Đang tự tải file log phiên #\(run.id)...", level: .error)
                await downloadAndAnalyzeLogs(token: token, repo: repo, runId: run.id, isAutoFromFailure: true)
                stopIOSTimer()
                isBuildingIPA = false
                clearActiveBuildContext()
                iosStatusLabel = extractedErrorCount > 0
                    ? "Thất bại · Đã lọc \(extractedErrorCount) dòng lỗi (#\(run.id))"
                    : "Đúc thất bại (\(conc)) · Đã lưu file log #\(run.id)"
                ZeroHaptics.error()
            } else {
                finishIOSBuildWithError("Đúc thất bại (\(conc)) — Bấm 'Tải Log' để xem chi tiết")
            }
            return
        }

        iosProgress = 0.88
        iosStatusLabel = "Đúc thành công! Đang lấy gói .ipa..."
        appendIOSLog("Xcode đúc thành công! Đang chờ Artifact sẵn sàng...", level: .ok)

        // Retry listArtifacts tối đa 5 lần (mỗi lần 2s) để vượt độ trễ đồng bộ của GitHub Actions
        var artifacts: [GitHubArtifact] = []
        for artAttempt in 1...5 {
            if Task.isCancelled { return }
            let artRes = await GitHubAPIClient.shared.listArtifacts(token: token, owner: repo.owner, repo: repo.name, runId: run.id)
            if case .success(let found) = artRes, !found.isEmpty {
                artifacts = found
                break
            }
            if artAttempt < 5 {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
            }
        }

        guard !artifacts.isEmpty else {
            finishIOSBuildWithError("Không tìm thấy gói Artifact .ipa — thử bấm 'Tải IPA' sau vài giây")
            return
        }

        let validArtifacts = artifacts.filter { !$0.expired }
        guard !validArtifacts.isEmpty else {
            finishIOSBuildWithError("Gói Artifact của phiên #\(run.id) đã hết hạn — hãy bấm Đẩy & Đúc lại")
            return
        }

        let targetArt = validArtifacts.first(where: {
            let up = $0.name.uppercased()
            return up.contains("IPA") || up.contains("ZERO")
        }) ?? validArtifacts[0]

        iosProgress = 0.91
        iosStatusLabel = "Đang tải \(targetArt.name)..."
        let dlRes = await GitHubAPIClient.shared.downloadArtifactBinary(token: token, urlString: targetArt.downloadURL)
        guard case .success(let rawZip) = dlRes else {
            if case .failure(let err) = dlRes {
                finishIOSBuildWithError(err.message)
            }
            return
        }

        if Task.isCancelled { return }
        iosProgress = 0.95
        iosStatusLabel = "Đang trích xuất file .ipa..."

        // Giải nén và lưu .ipa trên luồng nền (không khóa Main Thread)
        let extractResult: Result<(url: URL, size: Int, name: String), Error> = await Task.detached(priority: .userInitiated) {
            do {
                let unpacked = try ZeroZipReader.extractEntries(from: rawZip, stripSingleWrapperDir: false)
                guard let ipaEntry = unpacked.first(where: { $0.relativePath.lowercased().hasSuffix(".ipa") }) else {
                    return .failure(ZeroZipError.decompressionFailed("Không thấy tệp .ipa bên trong Artifact"))
                }
                let fileName = (ipaEntry.relativePath as NSString).lastPathComponent
                let docsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                    ?? FileManager.default.temporaryDirectory
                let saveURL = docsURL.appendingPathComponent(fileName)
                try ipaEntry.data.write(to: saveURL, options: .atomic)
                ZeroStorageCleaner.pruneOldIPAs(keeping: 2)
                return .success((url: saveURL, size: ipaEntry.data.count, name: fileName))
            } catch {
                return .failure(error)
            }
        }.value

        if Task.isCancelled { return }
        switch extractResult {
        case .success(let saved):
            stopIOSTimer()
            isBuildingIPA = false
            clearActiveBuildContext()
            iosProgress = 1.0
            builtIPAURL = saved.url
            builtIPASize = saved.size
            iosStatusLabel = "Hoàn tất · \(saved.name) (\(ByteFormatter.format(saved.size)))"
            appendIOSLog("🎉 Sẵn sàng cài: \(saved.name) (\(ByteFormatter.format(saved.size)))", level: .ok)
            ZeroHaptics.success()
            refreshStorageStats()
            showToast("✓ Đúc xong \(saved.name)! Bấm Chia sẻ để cài", kind: .ok, duration: 4.0)
        case .failure(let error):
            let msg = (error as? ZeroZipError)?.message ?? "Lỗi lưu tệp .ipa về máy"
            finishIOSBuildWithError(msg)
        }
    }

    private func finishIOSBuildWithError(_ message: String) {
        stopIOSTimer()
        isBuildingIPA = false
        clearActiveBuildContext()
        iosStatusLabel = "Lỗi: \(message)"
        appendIOSLog(message, level: .error)
        ZeroHaptics.error()
        showToast(message, kind: .error, duration: 3.6)
    }

    private func startIOSTimer(from start: Date = Date()) {
        stopIOSTimer()
        iosTimerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, self.isBuildingIPA else { break }
                self.iosElapsedSec = max(0, Int(Date().timeIntervalSince(start)))
            }
        }
    }

    private func stopIOSTimer() {
        iosTimerTask?.cancel()
        iosTimerTask = nil
    }

    private func scanSavedLocalIPA() {
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
              let files = try? FileManager.default.contentsOfDirectory(
                at: docs,
                includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
                options: .skipsHiddenFiles
              ) else { return }

        let ipas = files.filter { $0.pathExtension.lowercased() == "ipa" }
            .sorted { a, b in
                let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return da > db
            }

        if let latest = ipas.first {
            builtIPAURL = latest
            builtIPASize = (try? latest.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        }
    }

    // MARK: - v7: Tự Động Tải Log Actions, Lọc Lỗi Swift & Lịch Sử Phiên Đúc

    func clearActionLogsCard() {
        latestActionLogsZipURL = nil
        latestActionLogsZipSize = 0
        latestActionLogFileName = ""
        extractedErrorCount = 0
        extractedErrorLines = []
        extractedErrorSummary = ""
        fullBuildLogText = ""
    }

    func fetchActionLogs(forRunId explicitRunId: Int? = nil) {
        guard let acc = activeAccount else {
            showAccountManager = true
            return
        }
        guard let repo = iosSelectedRepo else {
            ZeroHaptics.error()
            showToast("Chọn kho GitHub iOS trước", kind: .error)
            return
        }
        guard !isFetchingActionLogs else { return }

        isFetchingActionLogs = true
        ZeroHaptics.light()

        actionLogsTask?.cancel()
        actionLogsTask = Task { [weak self] in
            guard let self else { return }
            var targetRunId = explicitRunId ?? self.latestActionRunId
            if targetRunId == nil {
                self.appendIOSLog("Đang tìm phiên Actions gần nhất của \(repo.name)...", level: .info)
                let runsRes = await GitHubAPIClient.shared.listWorkflowRuns(token: acc.token, owner: repo.owner, repo: repo.name)
                if case .success(let runs) = runsRes {
                    self.recentWorkflowRuns = Array(runs.prefix(12))
                    let pick = runs.first(where: { $0.status == "completed" && $0.conclusion != "success" })
                        ?? runs.first(where: { $0.status == "completed" })
                        ?? runs.first
                    targetRunId = pick?.id
                }
            }

            guard let rid = targetRunId else {
                self.isFetchingActionLogs = false
                self.showToast("Chưa có phiên Actions nào trên kho \(repo.name)", kind: .error)
                return
            }

            await self.downloadAndAnalyzeLogs(token: acc.token, repo: repo, runId: rid, isAutoFromFailure: false)
            self.isFetchingActionLogs = false
        }
    }

    private func downloadAndAnalyzeLogs(
        token: String,
        repo: GitHubRepo,
        runId: Int,
        isAutoFromFailure: Bool
    ) async {
        isFetchingActionLogs = true
        defer { isFetchingActionLogs = false }

        if isAutoFromFailure {
            try? await Task.sleep(nanoseconds: 2_500_000_000)
        }
        if Task.isCancelled { return }

        let dlRes = await GitHubAPIClient.shared.downloadWorkflowRunLogs(
            token: token,
            owner: repo.owner,
            repo: repo.name,
            runId: runId
        )

        if Task.isCancelled { return }

        switch dlRes {
        case .failure(let err):
            appendIOSLog("Không tải được log #\(runId): \(err.message)", level: .warn)
            if !isAutoFromFailure {
                ZeroHaptics.error()
                showToast(err.message, kind: .error, duration: 3.4)
            }

        case .success(let zipData):
            let repoClean = sanitizeFileComponent(repo.name)
            let saveName = "logs_\(repoClean)_\(runId).zip"
            let fullRepoName = repo.fullName

            let analyzedResult: Result<(url: URL, size: Int, report: AnalyzedActionLog), Error> = await Task.detached(priority: .userInitiated) {
                do {
                    let docsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
                        ?? FileManager.default.temporaryDirectory
                    let saveURL = docsURL.appendingPathComponent(saveName)
                    try zipData.write(to: saveURL, options: .atomic)
                    ZeroStorageCleaner.pruneOldActionLogs(keeping: 2)
                    let report = try ActionLogAnalyzer.analyze(zipData: zipData, runId: runId, repoFullName: fullRepoName)
                    return .success((url: saveURL, size: zipData.count, report: report))
                } catch {
                    return .failure(error)
                }
            }.value

            if Task.isCancelled { return }

            switch analyzedResult {
            case .success(let res):
                latestActionRunId = runId
                latestActionRunRepo = repo.fullName
                latestActionLogsZipURL = res.url
                latestActionLogsZipSize = res.size
                latestActionLogFileName = res.report.buildLogFileName
                extractedErrorCount = res.report.errorCount
                extractedErrorLines = res.report.errorLines
                extractedErrorSummary = res.report.summaryText
                fullBuildLogText = res.report.fullLogText

                appendIOSLog("✓ Đã tải \(saveName) (\(ByteFormatter.format(res.size))) · Lọc \(res.report.errorCount) lỗi", level: res.report.errorCount > 0 ? .warn : .ok)
                if let firstErr = res.report.errorLines.first {
                    appendIOSLog(firstErr, level: .error)
                }
                if !isAutoFromFailure {
                    ZeroHaptics.success()
                    showToast("✓ Đã tải & lọc xong log #\(runId)!", kind: .ok)
                }

            case .failure(let err):
                let msg = (err as? ZeroZipError)?.message ?? "Không giải nén được tệp log #\(runId)"
                appendIOSLog(msg, level: .warn)
                if !isAutoFromFailure {
                    ZeroHaptics.error()
                    showToast(msg, kind: .error)
                }
            }
        }
    }

    func copyExtractedErrorSummary() {
        let text = extractedErrorSummary.isEmpty ? fullBuildLogText : extractedErrorSummary
        guard !text.isEmpty else {
            showToast("Chưa có nội dung lỗi để sao chép", kind: .info)
            return
        }
        UIPasteboard.general.string = text
        ZeroHaptics.success()
        showToast("✓ Đã copy đoạn lỗi — dán gửi sửa ngay!", kind: .ok)
    }

    func loadRecentWorkflowRuns() {
        guard let acc = activeAccount else {
            showAccountManager = true
            return
        }
        guard let repo = iosSelectedRepo else {
            showToast("Chọn kho GitHub iOS trước", kind: .error)
            return
        }

        isLoadingRecentRuns = true
        recentRunsTask?.cancel()
        recentRunsTask = Task { [weak self] in
            let res = await GitHubAPIClient.shared.listWorkflowRuns(token: acc.token, owner: repo.owner, repo: repo.name)
            guard let self, !Task.isCancelled else { return }
            self.isLoadingRecentRuns = false
            switch res {
            case .success(let runs):
                self.recentWorkflowRuns = Array(runs.prefix(12))
            case .failure(let err):
                self.showToast(err.message, kind: .error)
            }
        }
    }

    func fetchIPAFromSpecificRun(_ run: GitHubWorkflowRun) {
        guard let acc = activeAccount, let repo = iosSelectedRepo else { return }
        guard !isBuildingIPA else {
            showToast("Đang có phiên theo dõi khác đang chạy", kind: .info)
            return
        }

        isBuildingIPA = true
        iosProgress = 0.45
        iosElapsedSec = 0
        iosStatusLabel = "Đang tải từ phiên #\(run.id)..."
        iosLogs = []
        appendIOSLog("Kiểm tra phiên #\(run.id) (\(run.name))...", level: .info)
        ZeroHaptics.light()

        let startDate = Date()
        activeBuildStartDate = startDate
        activeBuildRepo = repo
        activeBuildRunId = run.id
        activeBuildCommitSha = run.headSha
        startIOSTimer(from: startDate)

        iosBuildTask?.cancel()
        iosBuildTask = Task { [weak self] in
            guard let self else { return }
            await self.watchAndFetchIPA(token: acc.token, repo: repo, targetCommitSha: nil, resumeRunId: run.id)
        }
    }

    func rerunWorkflowRun(runId: Int) {
        guard let acc = activeAccount else {
            showAccountManager = true
            return
        }
        guard let repo = iosSelectedRepo else {
            showToast("Chọn kho GitHub iOS trước", kind: .error)
            return
        }
        guard !isBuildingIPA else {
            showToast("Đang đúc một phiên khác", kind: .info)
            return
        }

        isBuildingIPA = true
        iosProgress = 0.25
        iosElapsedSec = 0
        iosStatusLabel = "Đang kích hoạt đúc lại phiên #\(runId)..."
        iosLogs = []
        clearActionLogsCard()
        appendIOSLog("Gửi lệnh Đúc Lại phiên #\(runId) trên GitHub Actions...", level: .info)
        ZeroHaptics.medium()

        let startDate = Date()
        activeBuildStartDate = startDate
        activeBuildRepo = repo
        activeBuildRunId = runId
        activeBuildCommitSha = nil
        startIOSTimer(from: startDate)

        iosBuildTask?.cancel()
        iosBuildTask = Task { [weak self] in
            let res = await GitHubAPIClient.shared.rerunWorkflowRun(token: acc.token, owner: repo.owner, repo: repo.name, runId: runId)
            guard let self, !Task.isCancelled else { return }
            switch res {
            case .failure(let err):
                self.finishIOSBuildWithError(err.message)
            case .success:
                self.appendIOSLog("✓ Đã kích hoạt đúc lại #\(runId) — Chờ macOS...", level: .ok)
                try? await Task.sleep(nanoseconds: 3_500_000_000)
                guard !Task.isCancelled else { return }
                await self.watchAndFetchIPA(token: acc.token, repo: repo, targetCommitSha: nil, resumeRunId: runId)
            }
        }
    }

    func cancelRemoteRunOnGitHub() {
        let rid = activeBuildRunId ?? latestActionRunId
        guard let acc = activeAccount, let repo = iosSelectedRepo, let runId = rid else {
            cancelIOSBuild()
            return
        }
        cancelIOSBuild()
        Task { [weak self] in
            let res = await GitHubAPIClient.shared.cancelWorkflowRun(token: acc.token, owner: repo.owner, repo: repo.name, runId: runId)
            guard let self else { return }
            switch res {
            case .success:
                self.appendIOSLog("✓ Đã gửi lệnh dừng máy ảo phiên #\(runId) trên GitHub", level: .warn)
                self.showToast("✓ Đã dừng phiên #\(runId) trên GitHub", kind: .info)
            case .failure(let err):
                self.appendIOSLog("Dừng máy ảo #\(runId): \(err.message)", level: .warn)
            }
        }
    }

    // MARK: - Server Deploy (Loose Files or ZIP -> GitHub -> Render Auto-Deploy)

    func importServerFiles(urls: [URL]) {
        guard !urls.isEmpty else { return }

        Task { [weak self] in
            let parsedFiles: [StagedFile] = await Task.detached(priority: .userInitiated) {
                var collected: [StagedFile] = []
                for url in urls {
                    defer { ZeroStorageCleaner.cleanupTemporaryPickerCopy(url) }
                    guard let raw = try? DeployViewModel.readDataSafely(from: url) else { continue }
                    if url.pathExtension.lowercased() == "zip" {
                        if let extracted = try? ZeroZipReader.extractEntries(from: raw, stripSingleWrapperDir: true) {
                            collected.append(contentsOf: extracted)
                        }
                    } else {
                        let name = url.lastPathComponent
                        collected.append(StagedFile(id: name, relativePath: name, data: raw))
                    }
                }
                return collected
            }.value

            guard let self else { return }
            if !parsedFiles.isEmpty {
                for f in parsedFiles {
                    self.upsertServerFile(f)
                }
                ZeroHaptics.success()
                self.appendServerLog("Đã nạp thêm \(parsedFiles.count) tệp (tổng \(self.serverStagedFiles.count) tệp)", level: .ok)
                self.showToast("✓ Đã chọn \(self.serverStagedFiles.count) tệp để đẩy", kind: .ok)
            } else {
                ZeroHaptics.error()
                self.showToast("Không đọc được tệp đã chọn", kind: .error)
            }
        }
    }

    private func upsertServerFile(_ file: StagedFile) {
        if let idx = serverStagedFiles.firstIndex(where: { $0.relativePath == file.relativePath }) {
            serverStagedFiles[idx] = file
        } else {
            serverStagedFiles.append(file)
        }
    }

    func removeServerStagedFile(_ file: StagedFile) {
        ZeroHaptics.light()
        withAnimation(.easeOut(duration: 0.18)) {
            serverStagedFiles.removeAll { $0.id == file.id }
        }
    }

    func clearServerStagedFiles() {
        ZeroHaptics.light()
        withAnimation(.easeOut(duration: 0.18)) {
            serverStagedFiles.removeAll()
        }
    }

    func pushServerFiles() {
        guard let acc = activeAccount else {
            showAccountManager = true
            return
        }
        guard let repo = serverSelectedRepo else {
            ZeroHaptics.error()
            showToast("Chọn kho Server đích trước", kind: .error)
            return
        }
        guard !serverStagedFiles.isEmpty else {
            ZeroHaptics.error()
            showToast("Chọn ít nhất 1 tệp (vd: server.py, index.html)", kind: .error)
            return
        }
        guard !isPushingServer else { return }

        let pref = serverTargetPrefix
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        let mapped: [StagedFile] = serverStagedFiles.map { f in
            let finalPath = pref.isEmpty ? f.relativePath : "\(pref)/\(f.relativePath)"
            return StagedFile(id: finalPath, relativePath: finalPath, data: f.data)
        }

        let commitMsg = serverCommitMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "Deploy server update"
            : serverCommitMessage.trimmingCharacters(in: .whitespacesAndNewlines)

        isPushingServer = true
        serverProgress = 0.08
        appendServerLog("Đẩy \(mapped.count) tệp -> \(repo.fullName) (\(repo.defaultBranch))...", level: .info)
        ZeroHaptics.medium()

        let replace = serverReplaceAll
        serverPushTask?.cancel()
        serverPushTask = Task { [weak self] in
            let res = await GitHubAPIClient.shared.pushFiles(
                token: acc.token,
                owner: repo.owner,
                repo: repo.name,
                branch: repo.defaultBranch,
                files: mapped,
                commitMessage: commitMsg,
                replaceAll: replace,
                onProgress: { done, total, rel in
                    Task { @MainActor [weak self] in
                        guard let self, self.isPushingServer else { return }
                        self.serverProgress = 0.1 + (Double(done) / Double(max(1, total))) * 0.82
                        self.appendServerLog("[\(done)/\(total)] ✓ \(rel)", level: .ok)
                    }
                }
            )

            guard let self, !Task.isCancelled else { return }
            self.isPushingServer = false

            switch res {
            case .success(let sha):
                self.serverProgress = 1.0
                self.appendServerLog("🎉 Đã đẩy xong commit \(String(sha.prefix(8))) — Render sẽ tự deploy!", level: .ok)
                ZeroHaptics.success()
                self.showToast("✓ Đã đẩy Server (\(String(sha.prefix(7))))", kind: .ok, duration: 3.0)
            case .failure(let err):
                self.serverProgress = 0
                self.appendServerLog(err.message, level: .error)
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.4)
            }
        }
    }

    func checkRenderServer() {
        let trimmed = renderURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            ZeroHaptics.error()
            showToast("Nhập hoặc chọn Service Render trước khi Ping", kind: .error)
            return
        }
        UserDefaults.standard.set(trimmed, forKey: Self.defaultsRenderURLKey)
        renderHealth = .checking
        ZeroHaptics.light()

        Task { [weak self] in
            let state = await GitHubAPIClient.shared.probeRenderHealth(baseURL: trimmed)
            guard let self else { return }
            self.renderHealth = state
            if case .online = state {
                ZeroHaptics.success()
            } else {
                ZeroHaptics.error()
            }
        }
    }

    // MARK: - Repo Explorer & Management (Create / Browse / Delete Files / Delete Repo)

    func createNewRepo(name: String, isPrivate: Bool, onDone: @escaping () -> Void) {
        guard let acc = activeAccount else { return }
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 2 else {
            ZeroHaptics.error()
            showToast("Tên kho tối thiểu 2 ký tự", kind: .error)
            return
        }
        guard !isMutatingRepo else { return }
        isMutatingRepo = true
        ZeroHaptics.light()

        Task { [weak self] in
            let res = await GitHubAPIClient.shared.createRepo(token: acc.token, name: clean, isPrivate: isPrivate)
            guard let self else { return }
            self.isMutatingRepo = false

            switch res {
            case .success(let repo):
                self.repos.insert(repo, at: 0)
                ZeroHaptics.success()
                self.showToast("✓ Đã tạo kho \(repo.name)", kind: .ok)
                onDone()
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.4)
            }
        }
    }

    func deleteRepository(_ repo: GitHubRepo) {
        guard let acc = activeAccount else { return }
        guard !isMutatingRepo else { return }
        isMutatingRepo = true
        ZeroHaptics.medium()

        Task { [weak self] in
            let res = await GitHubAPIClient.shared.deleteRepo(token: acc.token, owner: repo.owner, repo: repo.name)
            guard let self else { return }
            self.isMutatingRepo = false

            switch res {
            case .success:
                withAnimation(.easeOut(duration: 0.22)) {
                    self.repos.removeAll { $0.id == repo.id }
                    if self.explorerRepoFullName == repo.fullName {
                        self.explorerTask?.cancel()
                        self.explorerRepoFullName = ""
                        self.explorerPath = ""
                        self.explorerItems = []
                        self.isLoadingContents = false
                    }
                    if self.iosSelectedRepoFullName == repo.fullName {
                        self.iosSelectedRepoFullName = self.repos.first?.fullName ?? ""
                    }
                    if self.serverSelectedRepoFullName == repo.fullName {
                        self.serverSelectedRepoFullName = self.repos.first?.fullName ?? ""
                    }
                }
                ZeroHaptics.success()
                self.showToast("✓ Đã xóa kho \(repo.name)", kind: .info)
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.6)
            }
        }
    }

    func toggleRepoVisibility(_ repo: GitHubRepo) {
        guard let acc = activeAccount else {
            showAccountManager = true
            return
        }
        guard togglingVisibilityRepoId == nil && !isMutatingRepo else { return }
        let targetPrivate = !repo.isPrivate
        togglingVisibilityRepoId = repo.id
        ZeroHaptics.medium()

        Task { [weak self] in
            let res = await GitHubAPIClient.shared.updateRepoVisibility(
                token: acc.token,
                owner: repo.owner,
                repo: repo.name,
                isPrivate: targetPrivate
            )
            guard let self else { return }
            self.togglingVisibilityRepoId = nil

            switch res {
            case .success(let updated):
                if let idx = self.repos.firstIndex(where: { $0.id == repo.id }) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        self.repos[idx] = updated
                    }
                }
                ZeroHaptics.success()
                if updated.isPrivate {
                    self.showToast("🔒 Đã chuyển \(updated.name) về Private", kind: .ok, duration: 2.8)
                } else {
                    self.showToast("🌐 Đã bật Public cho \(updated.name) — Đúc không giới hạn phút!", kind: .ok, duration: 3.4)
                }
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.6)
            }
        }
    }

    func refreshStorageStats() {
        Task.detached(priority: .utility) { [weak self] in
            let stats = ZeroStorageCleaner.computeStats()
            await MainActor.run {
                self?.storageStats = stats
            }
        }
    }

    func cleanAppStorage(keepLatestIPA: Bool) {
        guard !isCleaningStorage else { return }
        isCleaningStorage = true
        ZeroHaptics.medium()

        Task.detached(priority: .userInitiated) { [weak self] in
            let res = ZeroStorageCleaner.cleanAllCache(keepLatestIPA: keepLatestIPA)
            await MainActor.run {
                guard let self else { return }
                self.isCleaningStorage = false
                self.storageStats = res.stats
                self.latestActionLogsZipURL = nil
                self.latestActionLogsZipSize = 0
                self.lastDownloadedExplorerFileURL = nil
                self.lastDownloadedExplorerFileSize = 0
                self.sourceExportBundle = nil
                self.scanLocalInboxZips()
                if !keepLatestIPA {
                    self.builtIPAURL = nil
                    self.builtIPASize = 0
                } else {
                    self.scanSavedLocalIPA()
                }
                ZeroHaptics.success()
                if res.freedBytes > 0 {
                    self.showToast("✓ Đã giải phóng \(ByteFormatter.format(res.freedBytes)) bộ nhớ (Token giữ nguyên)", kind: .ok, duration: 3.2)
                } else {
                    self.showToast("✓ Bộ nhớ app đã sạch gọn rồi!", kind: .ok, duration: 2.2)
                }
            }
        }
    }

    func openRepoExplorer(_ repo: GitHubRepo) {
        ZeroHaptics.light()
        explorerRepoFullName = repo.fullName
        explorerPath = ""
        loadExplorerContents()
    }

    func closeRepoExplorer() {
        ZeroHaptics.light()
        explorerTask?.cancel()
        explorerTask = nil
        isLoadingContents = false
        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
            explorerRepoFullName = ""
            explorerPath = ""
            explorerItems = []
            lastDownloadedExplorerFileURL = nil
            lastDownloadedExplorerFileSize = 0
            pendingExplorerShare = nil
        }
    }

    func navigateExplorerFolder(_ path: String) {
        ZeroHaptics.light()
        explorerPath = path
        loadExplorerContents()
    }

    func navigateExplorerUp() {
        ZeroHaptics.light()
        if explorerPath.isEmpty {
            closeRepoExplorer()
            return
        }
        var parts = explorerPath.split(separator: "/").map(String.init)
        parts.removeLast()
        explorerPath = parts.joined(separator: "/")
        loadExplorerContents()
    }

    func loadExplorerContents() {
        guard let acc = activeAccount, let repo = explorerRepo else { return }
        explorerTask?.cancel()
        isLoadingContents = true
        let curRepoFull = repo.fullName
        let curPath = explorerPath

        explorerTask = Task { [weak self] in
            let res = await GitHubAPIClient.shared.listContents(
                token: acc.token,
                owner: repo.owner,
                repo: repo.name,
                path: curPath,
                branch: repo.defaultBranch
            )
            guard let self,
                  !Task.isCancelled,
                  self.explorerRepoFullName == curRepoFull,
                  self.explorerPath == curPath else {
                return
            }
            self.isLoadingContents = false

            switch res {
            case .success(let items):
                withAnimation(.easeOut(duration: 0.2)) {
                    self.explorerItems = items
                }
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error)
            }
        }
    }

    func downloadExplorerFile(_ item: GitHubContentItem) {
        guard let acc = activeAccount, let repo = explorerRepo, !item.isDirectory else { return }
        guard downloadingFilePath == nil && !isDownloadingRepoZip else {
            showToast("Đang tải tệp khác, chờ giây lát...", kind: .info)
            return
        }
        explorerDownloadTask?.cancel()
        downloadingFilePath = item.path
        ZeroHaptics.light()

        let owner = repo.owner
        let repoName = repo.name
        let branch = repo.defaultBranch
        let itemPath = item.path
        let itemName = item.name
        let token = acc.token

        explorerDownloadTask = Task { [weak self] in
            let res = await GitHubAPIClient.shared.downloadFileRaw(
                token: token,
                owner: owner,
                repo: repoName,
                path: itemPath,
                branch: branch
            )
            guard let self, !Task.isCancelled else { return }
            self.downloadingFilePath = nil

            switch res {
            case .success(let data):
                do {
                    let saveURL = try self.saveDownloadedExplorerData(
                        data,
                        repoName: repoName,
                        fileName: itemName
                    )
                    self.lastDownloadedExplorerFileURL = saveURL
                    self.lastDownloadedExplorerFileSize = data.count
                    self.pendingExplorerShare = ShareFileItem(url: saveURL)
                    ZeroHaptics.success()
                    self.showToast("✓ Đã tải \(itemName) (\(ByteFormatter.format(data.count)))", kind: .ok, duration: 3.2)
                } catch {
                    ZeroHaptics.error()
                    self.showToast("Không lưu được tệp vào máy", kind: .error)
                }
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.4)
            }
        }
    }

    func downloadExplorerRepoZip(_ repo: GitHubRepo) {
        guard let acc = activeAccount else { return }
        guard downloadingFilePath == nil && !isDownloadingRepoZip else {
            showToast("Đang có tiến trình tải khác...", kind: .info)
            return
        }
        explorerDownloadTask?.cancel()
        isDownloadingRepoZip = true
        downloadingRepoZipId = repo.id
        ZeroHaptics.light()
        showToast("Đang tải gói .zip kho \(repo.name)...", kind: .info, duration: 2.5)

        let owner = repo.owner
        let repoName = repo.name
        let branch = repo.defaultBranch
        let token = acc.token
        let zipName = "\(sanitizeFileComponent(repoName))-\(sanitizeFileComponent(branch)).zip"

        explorerDownloadTask = Task { [weak self] in
            let res = await GitHubAPIClient.shared.downloadRepoZipball(
                token: token,
                owner: owner,
                repo: repoName,
                branch: branch
            )
            guard let self, !Task.isCancelled else { return }
            self.isDownloadingRepoZip = false
            self.downloadingRepoZipId = nil

            switch res {
            case .success(let data):
                do {
                    let saveURL = try self.saveDownloadedExplorerData(
                        data,
                        repoName: repoName,
                        fileName: zipName
                    )
                    self.lastDownloadedExplorerFileURL = saveURL
                    self.lastDownloadedExplorerFileSize = data.count
                    self.pendingExplorerShare = ShareFileItem(url: saveURL)
                    ZeroHaptics.success()
                    self.showToast("✓ Đã tải \(zipName) (\(ByteFormatter.format(data.count)))", kind: .ok, duration: 3.5)
                } catch {
                    ZeroHaptics.error()
                    self.showToast("Không lưu được gói .zip vào máy", kind: .error)
                }
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.4)
            }
        }
    }

    func shareLastDownloadedExplorerFile() {
        guard let url = lastDownloadedExplorerFileURL,
              FileManager.default.fileExists(atPath: url.path) else {
            showToast("Tệp đã tải không còn tồn tại trong Tệp", kind: .error)
            lastDownloadedExplorerFileURL = nil
            lastDownloadedExplorerFileSize = 0
            return
        }
        ZeroHaptics.light()
        pendingExplorerShare = ShareFileItem(url: url)
    }

    func dismissLastDownloadedExplorerFile() {
        withAnimation(.easeOut(duration: 0.2)) {
            lastDownloadedExplorerFileURL = nil
            lastDownloadedExplorerFileSize = 0
        }
    }

    private func sanitizeFileComponent(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let replaced = trimmed
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "\\", with: "_")
            .replacingOccurrences(of: ":", with: "_")
        if replaced.isEmpty || replaced == "." || replaced == ".." {
            return "file"
        }
        return replaced
    }

    private func saveDownloadedExplorerData(_ data: Data, repoName: String, fileName: String) throws -> URL {
        guard let docsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            throw NSError(domain: "ZeroDeploy", code: 1, userInfo: nil)
        }
        let folderURL = docsURL
            .appendingPathComponent("Downloads", isDirectory: true)
            .appendingPathComponent(sanitizeFileComponent(repoName), isDirectory: true)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        let saveURL = folderURL.appendingPathComponent(sanitizeFileComponent(fileName))
        try data.write(to: saveURL, options: .atomic)
        ZeroStorageCleaner.pruneOldDownloads(keeping: 3)
        refreshStorageStats()
        return saveURL
    }

    func deleteExplorerFile(_ item: GitHubContentItem) {
        guard let acc = activeAccount, let repo = explorerRepo, !item.isDirectory else { return }
        guard !isMutatingRepo else { return }
        isMutatingRepo = true
        ZeroHaptics.medium()

        Task { [weak self] in
            // Sao lưu nội dung gốc trước khi xóa để bấm Quay Lại là khôi phục ngay
            var backupRecord: DeletedGitHubFileRecord? = nil
            if item.size <= 1_000_000,
               case .success(let fileData) = await GitHubAPIClient.shared.downloadFileContent(
                token: acc.token,
                owner: repo.owner,
                repo: repo.name,
                path: item.path,
                branch: repo.defaultBranch
               ) {
                backupRecord = DeletedGitHubFileRecord(
                    id: UUID().uuidString,
                    repoFullName: repo.fullName,
                    owner: repo.owner,
                    repoName: repo.name,
                    branch: repo.defaultBranch,
                    path: item.path,
                    fileName: item.name,
                    data: fileData,
                    deletedAt: Date()
                )
            }

            let res = await GitHubAPIClient.shared.deleteFile(
                token: acc.token,
                owner: repo.owner,
                repo: repo.name,
                path: item.path,
                sha: item.sha,
                branch: repo.defaultBranch
            )
            guard let self else { return }
            self.isMutatingRepo = false

            switch res {
            case .success:
                withAnimation(.easeOut(duration: 0.2)) {
                    self.explorerItems.removeAll { $0.id == item.id }
                }
                ZeroHaptics.success()
                if let rec = backupRecord {
                    self.deletedGitHubFiles.insert(rec, at: 0)
                    if self.deletedGitHubFiles.count > 15 {
                        self.deletedGitHubFiles.removeLast(self.deletedGitHubFiles.count - 15)
                    }
                    self.presentUndoBanner(
                        message: "Đã xóa \(item.name)",
                        buttonTitle: "↩ Quay lại",
                        action: .restoreGitHubFile(rec)
                    )
                } else {
                    self.showToast("✓ Đã xóa \(item.name)", kind: .info)
                }
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error)
            }
        }
    }

    func restoreDeletedGitHubFile(_ record: DeletedGitHubFileRecord) {
        guard let acc = activeAccount else {
            showToast("Chưa đăng nhập GitHub để khôi phục", kind: .error)
            return
        }
        guard !isMutatingRepo else { return }
        isMutatingRepo = true
        dismissUndoBanner()
        ZeroHaptics.medium()

        Task { [weak self] in
            let res = await GitHubAPIClient.shared.restoreFile(
                token: acc.token,
                owner: record.owner,
                repo: record.repoName,
                path: record.path,
                data: record.data,
                branch: record.branch
            )
            guard let self else { return }
            self.isMutatingRepo = false

            switch res {
            case .success:
                withAnimation(.easeOut(duration: 0.2)) {
                    self.deletedGitHubFiles.removeAll { $0.id == record.id }
                }
                ZeroHaptics.success()
                self.showToast("✓ Đã khôi phục \(record.fileName)", kind: .ok)
                if self.explorerRepoFullName == record.repoFullName {
                    self.loadExplorerContents()
                }
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error)
            }
        }
    }

    // MARK: - Render Cloud Management (Full CRUD + Logs + Suspend + Env Trash)

    var selectedRenderService: RenderServiceItem? {
        renderServices.first(where: { $0.id == selectedRenderServiceId })
    }

    var maskedRenderKey: String {
        guard let k = DeployKeychain.loadRenderApiKey(), k.count > 10 else { return "••••" }
        return "\(k.prefix(6))••••\(k.suffix(4))"
    }

    func saveAndConnectRenderKey(_ rawKey: String, onSuccess: @escaping () -> Void = {}) {
        let clean = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 16 else {
            ZeroHaptics.error()
            showToast("Dán Render API Key hợp lệ (rnd_...)", kind: .error)
            return
        }
        renderListTask?.cancel()
        renderDetailTask?.cancel()
        isLoadingRender = true
        ZeroHaptics.light()

        renderListTask = Task { [weak self] in
            async let svcRes = RenderAPIClient.shared.listServices(apiKey: clean)
            async let ownRes = RenderAPIClient.shared.listOwners(apiKey: clean)
            let (res, ownersResult) = await (svcRes, ownRes)
            guard let self, !Task.isCancelled else { return }
            self.isLoadingRender = false

            switch res {
            case .success(let list):
                DeployKeychain.saveRenderApiKey(clean)
                self.hasRenderKey = true
                self.showRenderKeyEditor = false
                if case .success(let owners) = ownersResult {
                    self.renderOwners = owners
                    if self.selectedRenderOwnerId.isEmpty {
                        self.selectedRenderOwnerId = owners.first?.id ?? list.first?.ownerId ?? ""
                    }
                } else if self.selectedRenderOwnerId.isEmpty {
                    self.selectedRenderOwnerId = list.first?.ownerId ?? ""
                }
                self.applyRenderServices(list)
                ZeroHaptics.success()
                self.showToast("✓ Đã kết nối Render (\(list.count) dịch vụ)", kind: .ok)
                onSuccess()
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.4)
            }
        }
    }

    func disconnectRenderKey() {
        ZeroHaptics.medium()
        renderListTask?.cancel()
        renderDetailTask?.cancel()
        renderLogsTask?.cancel()
        isLoadingRender = false
        isLoadingRenderLogs = false
        DeployKeychain.clearRenderApiKey()
        hasRenderKey = false
        showRenderKeyEditor = false
        renderServices = []
        renderOwners = []
        selectedRenderOwnerId = ""
        selectedRenderServiceId = ""
        renderEnvVars = []
        renderLogs = []
        renderDeployStatus = ""
        showToast("Đã gỡ Render API Key", kind: .info)
    }

    func loadRenderServices(silent: Bool = false) {
        guard let key = DeployKeychain.loadRenderApiKey() else { return }
        renderListTask?.cancel()
        isLoadingRender = true
        if !silent { ZeroHaptics.light() }

        renderListTask = Task { [weak self] in
            async let svcRes = RenderAPIClient.shared.listServices(apiKey: key)
            async let ownRes = RenderAPIClient.shared.listOwners(apiKey: key)
            let (res, ownersResult) = await (svcRes, ownRes)
            guard let self, !Task.isCancelled else { return }
            self.isLoadingRender = false

            if case .success(let owners) = ownersResult, !owners.isEmpty {
                self.renderOwners = owners
                if !owners.contains(where: { $0.id == self.selectedRenderOwnerId }) {
                    self.selectedRenderOwnerId = owners.first?.id ?? ""
                }
            }

            switch res {
            case .success(let list):
                if self.selectedRenderOwnerId.isEmpty {
                    self.selectedRenderOwnerId = list.first?.ownerId ?? ""
                }
                self.applyRenderServices(list)
                if !silent { ZeroHaptics.success() }
            case .failure(let err):
                if !silent {
                    ZeroHaptics.error()
                    self.showToast(err.message, kind: .error)
                }
            }
        }
    }

    private func applyRenderServices(_ list: [RenderServiceItem]) {
        renderServices = list
        let savedId = UserDefaults.standard.string(forKey: Self.defaultsRenderSvcKey) ?? ""
        if list.contains(where: { $0.id == savedId }) {
            selectRenderService(savedId, autoFetch: true)
        } else if let guess = list.first(where: {
            let n = $0.name.lowercased()
            return n.contains("admin") || n.contains("zero") || n.contains("core")
        }) {
            selectRenderService(guess.id, autoFetch: true)
        } else if let first = list.first {
            selectRenderService(first.id, autoFetch: true)
        } else {
            selectedRenderServiceId = ""
            renderEnvVars = []
            renderLogs = []
            renderDeployStatus = ""
        }
    }

    func selectRenderService(_ id: String, autoFetch: Bool = true) {
        selectedRenderServiceId = id
        renderLogs = []
        UserDefaults.standard.set(id, forKey: Self.defaultsRenderSvcKey)
        if let svc = renderServices.first(where: { $0.id == id }), !svc.url.isEmpty {
            renderURL = svc.url
            UserDefaults.standard.set(svc.url, forKey: Self.defaultsRenderURLKey)
        }
        if autoFetch {
            loadRenderServiceDetails()
        }
    }

    func loadRenderServiceDetails() {
        guard let key = DeployKeychain.loadRenderApiKey(),
              let svc = selectedRenderService else { return }
        renderDetailTask?.cancel()
        isLoadingRender = true
        let targetSvcId = svc.id

        renderDetailTask = Task { [weak self] in
            async let envRes = RenderAPIClient.shared.listEnvVars(apiKey: key, serviceId: targetSvcId)
            async let depStatus = RenderAPIClient.shared.latestDeployStatus(apiKey: key, serviceId: targetSvcId)
            let (envs, st) = await (envRes, depStatus)

            guard let self, !Task.isCancelled, self.selectedRenderServiceId == targetSvcId else { return }
            self.isLoadingRender = false
            self.renderDeployStatus = st
            switch envs {
            case .success(let list):
                withAnimation(.easeOut(duration: 0.2)) {
                    self.renderEnvVars = list
                }
            case .failure(let err):
                self.showToast(err.message, kind: .error)
            }
        }
    }

    func loadRenderLogs() {
        guard let key = DeployKeychain.loadRenderApiKey(),
              let svc = selectedRenderService else { return }
        renderLogsTask?.cancel()
        isLoadingRenderLogs = true
        let ownerId = svc.ownerId.isEmpty ? selectedRenderOwnerId : svc.ownerId
        let svcId = svc.id
        ZeroHaptics.light()

        renderLogsTask = Task { [weak self] in
            let res = await RenderAPIClient.shared.fetchServiceLogs(apiKey: key, ownerId: ownerId, serviceId: svcId, limit: 45)
            guard let self, !Task.isCancelled, self.selectedRenderServiceId == svcId else { return }
            self.isLoadingRenderLogs = false
            switch res {
            case .success(let entries):
                self.renderLogs = entries
                if entries.isEmpty {
                    self.showToast("Chưa có dòng log nào mới", kind: .info, duration: 2.0)
                }
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error)
            }
        }
    }

    func createRenderWebService(
        name: String,
        repo: GitHubRepo,
        region: String,
        buildCommand: String,
        startCommand: String,
        adminKey: String,
        appSecret: String,
        databaseURL: String,
        onDone: @escaping () -> Void
    ) {
        guard let key = DeployKeychain.loadRenderApiKey() else {
            showToast("Chưa gắn Render API Key", kind: .error)
            return
        }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanName.count >= 2 else {
            ZeroHaptics.error()
            showToast("Tên Web Service tối thiểu 2 ký tự", kind: .error)
            return
        }
        guard !isMutatingRender else { return }
        isMutatingRender = true
        ZeroHaptics.medium()

        let cleanBuild = buildCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "pip install -r requirements.txt"
            : buildCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanStart = startCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "uvicorn server:app --host 0.0.0.0 --port $PORT"
            : startCommand.trimmingCharacters(in: .whitespacesAndNewlines)

        var envs: [(key: String, value: String)] = []
        let cleanAdmin = adminKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanAdmin.isEmpty { envs.append(("ADMIN_KEY", cleanAdmin)) }
        let cleanSecret = appSecret.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanSecret.isEmpty { envs.append(("APP_SECRET", cleanSecret)) }
        let cleanDB = NeonURIHelper.sanitizeDatabaseURL(databaseURL)
        if !cleanDB.isEmpty { envs.append(("DATABASE_URL", cleanDB)) }

        Task { [weak self] in
            guard let self else { return }
            var ownerId = self.selectedRenderOwnerId
            if ownerId.isEmpty {
                if case .success(let owners) = await RenderAPIClient.shared.listOwners(apiKey: key),
                   let first = owners.first {
                    self.renderOwners = owners
                    ownerId = first.id
                    self.selectedRenderOwnerId = first.id
                }
            }
            guard !ownerId.isEmpty else {
                self.isMutatingRender = false
                ZeroHaptics.error()
                self.showToast("Không lấy được Render Owner ID — thử bấm làm mới", kind: .error)
                return
            }

            let res = await RenderAPIClient.shared.createWebService(
                apiKey: key,
                ownerId: ownerId,
                name: cleanName,
                repoURL: repo.cloneHTTPSURL,
                branch: repo.defaultBranch,
                region: region,
                plan: "free",
                buildCommand: cleanBuild,
                startCommand: cleanStart,
                envVars: envs
            )
            self.isMutatingRender = false

            switch res {
            case .success(let svc):
                withAnimation(.easeOut(duration: 0.22)) {
                    self.renderServices.insert(svc, at: 0)
                    self.selectRenderService(svc.id, autoFetch: true)
                    self.renderDeployStatus = "build_in_progress"
                }
                ZeroHaptics.success()
                self.showToast("🎉 Đã tạo Web Service '\(svc.name)' — Đang build!", kind: .ok, duration: 3.6)
                onDone()
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 4.5)
            }
        }
    }

    /// Thêm mới hoặc sửa biến môi trường Render (tự làm sạch DATABASE_URL + tự sao lưu giá trị cũ để Hoàn tác)
    func upsertRenderEnvVar(
        key rawKey: String,
        value rawValue: String,
        redeployAfter: Bool = false,
        onDone: @escaping () -> Void = {}
    ) {
        guard let apiKey = DeployKeychain.loadRenderApiKey(),
              let svc = selectedRenderService,
              !isMutatingRender else { return }

        let cleanKey = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else {
            ZeroHaptics.error()
            showToast("Nhập tên biến (vd: DATABASE_URL, ADMIN_KEY)", kind: .error)
            return
        }

        let isDBKey = cleanKey.uppercased() == "DATABASE_URL"
        let finalValue = isDBKey
            ? NeonURIHelper.sanitizeDatabaseURL(rawValue)
            : rawValue.trimmingCharacters(in: .whitespacesAndNewlines)

        let existing = renderEnvVars.first(where: { $0.key == cleanKey })
        isMutatingRender = true
        ZeroHaptics.medium()

        Task { [weak self] in
            let res = await RenderAPIClient.shared.upsertEnvVar(apiKey: apiKey, serviceId: svc.id, key: cleanKey, value: finalValue)
            guard let self else { return }

            switch res {
            case .success:
                var prevBackup: EnvVarBackupRecord? = nil
                if let old = existing, old.value != finalValue {
                    let rec = EnvVarBackupRecord(
                        id: UUID().uuidString,
                        serviceId: svc.id,
                        serviceName: svc.name,
                        key: old.key,
                        value: old.value,
                        actionLabel: "Trước khi sửa",
                        savedAt: Date()
                    )
                    self.pushEnvTrash(rec)
                    prevBackup = rec
                }

                if redeployAfter {
                    _ = await RenderAPIClient.shared.triggerDeploy(apiKey: apiKey, serviceId: svc.id)
                    self.renderDeployStatus = "build_in_progress"
                }

                self.isMutatingRender = false
                self.loadRenderServiceDetails()
                ZeroHaptics.success()

                let suffix = isDBKey ? " (đã tự gọt sạch link Neon)" : ""
                if let rec = prevBackup {
                    self.presentUndoBanner(
                        message: "Đã cập nhật \(cleanKey)\(suffix)",
                        buttonTitle: "↩ Giá trị cũ",
                        action: .restoreEnvVar(rec)
                    )
                } else {
                    self.showToast("✓ Đã lưu biến \(cleanKey)\(suffix)", kind: .ok, duration: 3.0)
                }
                onDone()

            case .failure(let err):
                self.isMutatingRender = false
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.5)
            }
        }
    }

    /// Xóa 1 biến môi trường (tự lưu bản sao vào Thùng rác Keychain + bật nút Quay lại 1 chạm)
    func deleteRenderEnvVar(_ env: RenderEnvVar) {
        guard let apiKey = DeployKeychain.loadRenderApiKey(),
              let svc = selectedRenderService,
              !isMutatingRender else { return }

        let backup = EnvVarBackupRecord(
            id: UUID().uuidString,
            serviceId: svc.id,
            serviceName: svc.name,
            key: env.key,
            value: env.value,
            actionLabel: "Đã xóa",
            savedAt: Date()
        )
        isMutatingRender = true
        ZeroHaptics.medium()

        Task { [weak self] in
            let res = await RenderAPIClient.shared.deleteEnvVar(apiKey: apiKey, serviceId: svc.id, key: env.key)
            guard let self else { return }
            self.isMutatingRender = false

            switch res {
            case .success:
                withAnimation(.easeOut(duration: 0.2)) {
                    self.renderEnvVars.removeAll { $0.key == env.key }
                }
                self.pushEnvTrash(backup)
                ZeroHaptics.success()
                self.presentUndoBanner(
                    message: "Đã xóa biến \(env.key)",
                    buttonTitle: "↩ Khôi phục",
                    action: .restoreEnvVar(backup)
                )
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error)
            }
        }
    }

    func restoreEnvVarFromBackup(_ record: EnvVarBackupRecord) {
        guard let apiKey = DeployKeychain.loadRenderApiKey() else {
            showToast("Chưa gắn Render API Key", kind: .error)
            return
        }
        guard !isMutatingRender else { return }
        isMutatingRender = true
        dismissUndoBanner()
        ZeroHaptics.medium()

        Task { [weak self] in
            let res = await RenderAPIClient.shared.upsertEnvVar(
                apiKey: apiKey,
                serviceId: record.serviceId,
                key: record.key,
                value: record.value
            )
            guard let self else { return }
            self.isMutatingRender = false

            switch res {
            case .success:
                withAnimation(.easeOut(duration: 0.2)) {
                    self.envTrash.removeAll { $0.id == record.id }
                }
                DeployKeychain.saveEnvTrash(self.envTrash)
                if self.selectedRenderServiceId == record.serviceId {
                    self.loadRenderServiceDetails()
                }
                ZeroHaptics.success()
                self.showToast("✓ Đã khôi phục biến \(record.key) về \(record.serviceName)", kind: .ok, duration: 3.0)
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error)
            }
        }
    }

    func clearEnvTrash() {
        ZeroHaptics.light()
        withAnimation(.easeOut(duration: 0.2)) {
            envTrash.removeAll()
        }
        DeployKeychain.clearEnvTrash()
        showToast("Đã dọn lịch sử khôi phục biến", kind: .info)
    }

    private func pushEnvTrash(_ record: EnvVarBackupRecord) {
        envTrash.insert(record, at: 0)
        if envTrash.count > 30 {
            envTrash.removeLast(envTrash.count - 30)
        }
        DeployKeychain.saveEnvTrash(envTrash)
    }

    func restartSelectedRenderService() {
        guard let key = DeployKeychain.loadRenderApiKey(),
              let svc = selectedRenderService,
              !isMutatingRender else { return }
        isMutatingRender = true
        ZeroHaptics.medium()

        Task { [weak self] in
            let res = await RenderAPIClient.shared.restartService(apiKey: key, serviceId: svc.id)
            guard let self else { return }
            self.isMutatingRender = false
            switch res {
            case .success:
                ZeroHaptics.success()
                self.showToast("✓ Đã gửi lệnh Restart \(svc.name)", kind: .ok)
                self.renderDeployStatus = "restarting"
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error)
            }
        }
    }

    func redeploySelectedRenderService() {
        guard let key = DeployKeychain.loadRenderApiKey(),
              let svc = selectedRenderService,
              !isMutatingRender else { return }
        isMutatingRender = true
        ZeroHaptics.medium()

        Task { [weak self] in
            let res = await RenderAPIClient.shared.triggerDeploy(apiKey: key, serviceId: svc.id)
            guard let self else { return }
            self.isMutatingRender = false
            switch res {
            case .success:
                ZeroHaptics.success()
                self.showToast("✓ Đã kích hoạt Deploy mới cho \(svc.name)", kind: .ok)
                self.renderDeployStatus = "build_in_progress"
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error)
            }
        }
    }

    func toggleSuspendSelectedRenderService() {
        guard let key = DeployKeychain.loadRenderApiKey(),
              let svc = selectedRenderService,
              !isMutatingRender else { return }
        isMutatingRender = true
        ZeroHaptics.medium()
        let willResume = svc.suspended

        Task { [weak self] in
            let res: Result<Void, RenderAPIError> = willResume
                ? await RenderAPIClient.shared.resumeService(apiKey: key, serviceId: svc.id)
                : await RenderAPIClient.shared.suspendService(apiKey: key, serviceId: svc.id)
            guard let self else { return }
            self.isMutatingRender = false

            switch res {
            case .success:
                ZeroHaptics.success()
                self.showToast(willResume ? "✓ Đã bật lại \(svc.name)" : "✓ Đã tạm dừng \(svc.name) (an toàn, bật lại được)", kind: .ok, duration: 3.2)
                self.loadRenderServices(silent: true)
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error)
            }
        }
    }

    private func executeDeleteRenderService(_ svc: RenderServiceItem) {
        guard let key = DeployKeychain.loadRenderApiKey() else { return }
        isMutatingRender = true

        Task { [weak self] in
            let res = await RenderAPIClient.shared.deleteService(apiKey: key, serviceId: svc.id)
            guard let self else { return }
            self.isMutatingRender = false
            self.safeDeleteLockEnabled = true

            switch res {
            case .success:
                withAnimation(.easeOut(duration: 0.22)) {
                    self.renderServices.removeAll { $0.id == svc.id }
                    if self.selectedRenderServiceId == svc.id {
                        if let next = self.renderServices.first {
                            self.selectRenderService(next.id, autoFetch: true)
                        } else {
                            self.selectedRenderServiceId = ""
                            self.renderEnvVars = []
                            self.renderLogs = []
                            self.renderDeployStatus = ""
                        }
                    }
                }
                ZeroHaptics.success()
                self.showToast("✓ Đã xóa Web Service \(svc.name)", kind: .info)
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.6)
            }
        }
    }

    // MARK: - Neon PostgreSQL Management

    var selectedNeonProject: NeonProjectItem? {
        neonProjects.first(where: { $0.id == selectedNeonProjectId })
    }

    var maskedNeonKey: String {
        guard let k = DeployKeychain.loadNeonApiKey(), k.count > 10 else { return "••••" }
        return "\(k.prefix(6))••••\(k.suffix(4))"
    }

    func saveAndConnectNeonKey(_ rawKey: String, onSuccess: @escaping () -> Void = {}) {
        let clean = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 16 else {
            ZeroHaptics.error()
            showToast("Dán Neon API Key hợp lệ (napi_...)", kind: .error)
            return
        }
        neonListTask?.cancel()
        neonURITask?.cancel()
        isLoadingNeon = true
        ZeroHaptics.light()

        neonListTask = Task { [weak self] in
            let orgs = await NeonAPIClient.shared.listOrganizations(apiKey: clean)
            let res = await NeonAPIClient.shared.listProjects(apiKey: clean, orgs: orgs)
            guard let self, !Task.isCancelled else { return }
            self.isLoadingNeon = false

            switch res {
            case .success(let list):
                DeployKeychain.saveNeonApiKey(clean)
                self.hasNeonKey = true
                self.showNeonKeyEditor = false
                self.neonOrganizations = orgs
                if self.selectedNeonOrgId.isEmpty {
                    self.selectedNeonOrgId = orgs.first?.id ?? list.first?.orgId ?? ""
                }
                self.applyNeonProjects(list)
                ZeroHaptics.success()
                self.showToast("✓ Đã kết nối Neon (\(list.count) DB)", kind: .ok)
                onSuccess()
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.4)
            }
        }
    }

    func disconnectNeonKey() {
        ZeroHaptics.medium()
        neonListTask?.cancel()
        neonURITask?.cancel()
        isLoadingNeon = false
        DeployKeychain.clearNeonApiKey()
        hasNeonKey = false
        showNeonKeyEditor = false
        neonOrganizations = []
        selectedNeonOrgId = ""
        neonProjects = []
        selectedNeonProjectId = ""
        neonConnectionURI = ""
        showToast("Đã gỡ Neon API Key", kind: .info)
    }

    func loadNeonProjects(silent: Bool = false) {
        guard let key = DeployKeychain.loadNeonApiKey() else { return }
        neonListTask?.cancel()
        isLoadingNeon = true
        if !silent { ZeroHaptics.light() }

        neonListTask = Task { [weak self] in
            let orgs = await NeonAPIClient.shared.listOrganizations(apiKey: key)
            let res = await NeonAPIClient.shared.listProjects(apiKey: key, orgs: orgs)
            guard let self, !Task.isCancelled else { return }
            self.isLoadingNeon = false
            self.neonOrganizations = orgs
            if !orgs.contains(where: { $0.id == self.selectedNeonOrgId }) {
                self.selectedNeonOrgId = orgs.first?.id ?? ""
            }

            switch res {
            case .success(let list):
                if self.selectedNeonOrgId.isEmpty {
                    self.selectedNeonOrgId = list.first?.orgId ?? ""
                }
                self.applyNeonProjects(list)
                if !silent { ZeroHaptics.success() }
            case .failure(let err):
                if !silent {
                    ZeroHaptics.error()
                    self.showToast(err.message, kind: .error)
                }
            }
        }
    }

    private func applyNeonProjects(_ list: [NeonProjectItem]) {
        neonProjects = list
        let savedId = UserDefaults.standard.string(forKey: Self.defaultsNeonProjKey) ?? ""
        if list.contains(where: { $0.id == savedId }) {
            selectNeonProject(savedId, autoFetchURI: true)
        } else if let first = list.first {
            selectNeonProject(first.id, autoFetchURI: true)
        } else {
            selectedNeonProjectId = ""
            neonConnectionURI = ""
        }
    }

    func selectNeonProject(_ id: String, autoFetchURI: Bool = true) {
        selectedNeonProjectId = id
        neonConnectionURI = ""
        UserDefaults.standard.set(id, forKey: Self.defaultsNeonProjKey)
        if autoFetchURI {
            fetchSelectedNeonURI()
        }
    }

    func fetchSelectedNeonURI() {
        guard let key = DeployKeychain.loadNeonApiKey(),
              let proj = selectedNeonProject else { return }
        neonURITask?.cancel()
        isLoadingNeon = true
        let targetId = proj.id

        neonURITask = Task { [weak self] in
            let res = await NeonAPIClient.shared.fetchPooledConnectionURI(apiKey: key, projectId: targetId)
            guard let self, !Task.isCancelled, self.selectedNeonProjectId == targetId else { return }
            self.isLoadingNeon = false
            switch res {
            case .success(let uri):
                self.neonConnectionURI = uri
            case .failure(let err):
                self.showToast(err.message, kind: .error)
            }
        }
    }

    func createNeonProject(name: String, regionId: String, orgId: String?, onDone: @escaping () -> Void) {
        guard let key = DeployKeychain.loadNeonApiKey() else {
            showToast("Chưa gắn Neon API Key", kind: .error)
            return
        }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanName.count >= 2 else {
            ZeroHaptics.error()
            showToast("Tên Neon DB tối thiểu 2 ký tự", kind: .error)
            return
        }
        guard !isMutatingNeon else { return }
        isMutatingNeon = true
        ZeroHaptics.medium()

        Task { [weak self] in
            let res = await NeonAPIClient.shared.createProject(
                apiKey: key,
                name: cleanName,
                regionId: regionId,
                orgId: orgId
            )
            guard let self else { return }
            self.isMutatingNeon = false

            switch res {
            case .success(let created):
                withAnimation(.easeOut(duration: 0.22)) {
                    self.neonProjects.insert(created.project, at: 0)
                    self.selectedNeonProjectId = created.project.id
                    UserDefaults.standard.set(created.project.id, forKey: Self.defaultsNeonProjKey)
                    self.neonConnectionURI = created.cleanURI
                }
                ZeroHaptics.success()
                self.showToast("🎉 Đã tạo Neon DB '\(created.project.name)' + lấy link sạch!", kind: .ok, duration: 3.4)
                if created.cleanURI.isEmpty {
                    self.fetchSelectedNeonURI()
                }
                onDone()
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.8)
            }
        }
    }

    func pushNeonURIToRender(redeployAfter: Bool = true) {
        let cleanURI = NeonURIHelper.sanitizeDatabaseURL(neonConnectionURI)
        guard !cleanURI.isEmpty else {
            ZeroHaptics.error()
            showToast("Chưa có link Neon để đẩy", kind: .error)
            return
        }
        guard hasRenderKey, selectedRenderService != nil else {
            ZeroHaptics.error()
            showToast("Chọn dịch vụ ở tab Render trước khi đẩy DATABASE_URL", kind: .error, duration: 3.2)
            return
        }
        upsertRenderEnvVar(key: "DATABASE_URL", value: cleanURI, redeployAfter: redeployAfter)
    }

    func useNeonURIForNewWebService() {
        let cleanURI = NeonURIHelper.sanitizeDatabaseURL(neonConnectionURI)
        guard !cleanURI.isEmpty else {
            showToast("Chưa có link Neon", kind: .error)
            return
        }
        prefillRenderDatabaseURL = cleanURI
        showCreateRenderService = true
        ZeroHaptics.selection()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
            selectedTab = .render
        }
        showToast("✓ Đã nạp sẵn DATABASE_URL vào form Tạo Web", kind: .ok, duration: 2.5)
    }

    private func executeDeleteNeonProject(_ proj: NeonProjectItem) {
        guard let key = DeployKeychain.loadNeonApiKey() else { return }
        isMutatingNeon = true

        Task { [weak self] in
            let res = await NeonAPIClient.shared.deleteProject(apiKey: key, projectId: proj.id)
            guard let self else { return }
            self.isMutatingNeon = false
            self.safeDeleteLockEnabled = true

            switch res {
            case .success:
                withAnimation(.easeOut(duration: 0.22)) {
                    self.neonProjects.removeAll { $0.id == proj.id }
                    if self.selectedNeonProjectId == proj.id {
                        if let next = self.neonProjects.first {
                            self.selectNeonProject(next.id, autoFetchURI: true)
                        } else {
                            self.selectedNeonProjectId = ""
                            self.neonConnectionURI = ""
                        }
                    }
                }
                ZeroHaptics.success()
                self.showToast("✓ Đã xóa Neon DB \(proj.name)", kind: .info)
            case .failure(let err):
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.6)
            }
        }
    }

    // MARK: - Safety Guard, Undo Banner & 8-Second Cancelable Delete Countdown

    func toggleSafeDeleteLock() {
        ZeroHaptics.medium()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            safeDeleteLockEnabled.toggle()
        }
        if safeDeleteLockEnabled {
            showToast("🔒 Đã BẬT Khóa Xóa An Toàn", kind: .ok, duration: 2.0)
        } else {
            showToast("⚠ Đã mở khóa nút xóa — nhớ khóa lại sau khi dùng", kind: .info, duration: 2.8)
        }
    }

    func presentUndoBanner(message: String, buttonTitle: String, action: UndoActionKind, duration: Double = 9.0) {
        undoBannerTask?.cancel()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
            undoBanner = UndoBannerState(id: UUID(), message: message, buttonTitle: buttonTitle, action: action)
        }
        undoBannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            if Task.isCancelled { return }
            withAnimation(.easeIn(duration: 0.2)) {
                self?.undoBanner = nil
            }
        }
    }

    func dismissUndoBanner() {
        undoBannerTask?.cancel()
        undoBannerTask = nil
        withAnimation(.easeIn(duration: 0.18)) {
            undoBanner = nil
        }
    }

    func performUndoBannerAction() {
        guard let banner = undoBanner else { return }
        switch banner.action {
        case .restoreEnvVar(let rec):
            restoreEnvVarFromBackup(rec)
        case .restoreGitHubFile(let rec):
            restoreDeletedGitHubFile(rec)
        }
    }

    /// Tầng 2: Mở hộp thoại bắt buộc gõ chính xác tên tài nguyên trước khi kích hoạt đếm ngược
    func requestDestructiveDelete(_ target: DestructiveActionTarget) {
        guard !safeDeleteLockEnabled else {
            ZeroHaptics.error()
            showToast("🔒 Đang bật Khóa Xóa An Toàn — mở khóa ở thanh trên trước", kind: .info, duration: 2.6)
            return
        }
        if activeDeleteCountdown != nil {
            ZeroHaptics.error()
            showToast("Đang có lệnh xóa đếm ngược — hủy hoặc chờ xong trước", kind: .error)
            return
        }
        ZeroHaptics.medium()
        pendingDeleteTarget = target
    }

    /// Tầng 3: Sau khi gõ đúng tên -> chạy đếm ngược 8 giây, bấm Quay lại bất cứ lúc nào là hủy sạch!
    func confirmAndStartDeleteCountdown(_ target: DestructiveActionTarget) {
        pendingDeleteTarget = nil
        deleteCountdownTask?.cancel()

        let totalSec = 8
        ZeroHaptics.medium()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.86)) {
            activeDeleteCountdown = PendingDestructiveCountdown(
                target: target,
                secondsLeft: totalSec,
                totalSeconds: totalSec
            )
        }

        deleteCountdownTask = Task { [weak self] in
            for remaining in stride(from: totalSec - 1, through: 0, by: -1) {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled else { return }
                if remaining > 0 {
                    withAnimation(.linear(duration: 0.2)) {
                        self.activeDeleteCountdown?.secondsLeft = remaining
                    }
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        self.activeDeleteCountdown = nil
                    }
                    self.executeDestructiveTarget(target)
                }
            }
        }
    }

    func cancelActiveDeleteCountdown() {
        guard let active = activeDeleteCountdown else { return }
        deleteCountdownTask?.cancel()
        deleteCountdownTask = nil
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            activeDeleteCountdown = nil
            safeDeleteLockEnabled = true
        }
        ZeroHaptics.success()
        showToast("↩ Đã HỦY xóa '\(active.target.exactName)' — Dữ liệu an toàn 100%!", kind: .ok, duration: 3.4)
    }

    private func executeDestructiveTarget(_ target: DestructiveActionTarget) {
        switch target {
        case .renderService(let svc):
            executeDeleteRenderService(svc)
        case .neonProject(let proj):
            executeDeleteNeonProject(proj)
        case .githubRepo(let repo):
            safeDeleteLockEnabled = true
            deleteRepository(repo)
        }
    }

    // MARK: - v8: Trích Xuất Toàn Bộ Mã Nguồn Qua .txt (Gửi AI)

    func openSourceExporterFromAnywhere() {
        showSourceExportSheet = true
        if sourceExportBundle == nil && !iosStagedFiles.isEmpty && !isExportingSourceTxt {
            exportCurrentStagedIOSZipToTxt()
        }
    }

    func openSourceExporterFromCurrentIOSZip() {
        showSourceExportSheet = true
        if !iosStagedFiles.isEmpty {
            exportCurrentStagedIOSZipToTxt()
        }
    }

    func exportCurrentStagedIOSZipToTxt() {
        guard !iosStagedFiles.isEmpty else {
            showToast("Chọn gói .zip trước để xuất .txt", kind: .info)
            return
        }
        let name = iosZipName.isEmpty ? "iOS_Project" : iosZipName
        runSourceExport(files: iosStagedFiles, projectName: name, sourceDescription: name)
    }

    func importZipForSourceExport(url: URL) {
        let fileName = url.lastPathComponent
        sourceExportTask?.cancel()
        isExportingSourceTxt = true
        sourceExportStatus = "Đang giải nén \(fileName)..."
        let mode = sourceExportSplitMode
        ZeroHaptics.light()

        sourceExportTask = Task { [weak self] in
            let result: Result<(files: [StagedFile], bundle: SourceExportBundle), Error> = await Task.detached(priority: .userInitiated) {
                do {
                    defer { ZeroStorageCleaner.cleanupTemporaryPickerCopy(url) }
                    let raw = try DeployViewModel.readDataSafely(from: url)
                    guard !raw.isEmpty else { throw ZeroZipError.invalidArchive }
                    let extracted = try ZeroZipReader.extractEntries(from: raw, stripSingleWrapperDir: true)
                    let bundle = try SourceTextExporter.export(
                        files: extracted,
                        projectName: fileName,
                        sourceDescription: fileName,
                        splitMode: mode
                    )
                    return .success((files: extracted, bundle: bundle))
                } catch {
                    return .failure(error)
                }
            }.value

            guard let self, !Task.isCancelled else { return }
            self.isExportingSourceTxt = false
            self.sourceExportStatus = ""

            switch result {
            case .success(let payload):
                self.sourceExportRawFiles = payload.files
                self.sourceExportProjectName = fileName
                self.sourceExportSourceDesc = fileName
                self.sourceExportBundle = payload.bundle
                ZeroHaptics.success()
                self.showToast("✓ Đã xuất \(payload.bundle.parts.count) file .txt (\(payload.bundle.textFileCount) tệp code)!", kind: .ok, duration: 3.2)
            case .failure(let error):
                ZeroHaptics.error()
                let msg = (error as? SourceExportError)?.message
                    ?? (error as? ZeroZipError)?.message
                    ?? "Không trích xuất được \(fileName)"
                self.showToast(msg, kind: .error, duration: 3.5)
            }
        }
    }

    func exportExplorerRepoToTxt(_ repo: GitHubRepo) {
        guard let acc = activeAccount else {
            showAccountManager = true
            return
        }
        guard !isExportingSourceTxt else {
            showSourceExportSheet = true
            return
        }

        showSourceExportSheet = true
        sourceExportTask?.cancel()
        isExportingSourceTxt = true
        sourceExportStatus = "Đang tải mã nguồn kho \(repo.name) từ GitHub..."
        let mode = sourceExportSplitMode
        let token = acc.token
        ZeroHaptics.light()

        sourceExportTask = Task { [weak self] in
            let dlRes = await GitHubAPIClient.shared.downloadRepoZipball(
                token: token,
                owner: repo.owner,
                repo: repo.name,
                branch: repo.defaultBranch
            )
            guard let self, !Task.isCancelled else { return }

            switch dlRes {
            case .failure(let err):
                self.isExportingSourceTxt = false
                self.sourceExportStatus = ""
                ZeroHaptics.error()
                self.showToast(err.message, kind: .error, duration: 3.4)

            case .success(let zipData):
                self.sourceExportStatus = "Đang lọc code & tạo file .txt cho \(repo.name)..."
                let repoName = repo.name
                let desc = "\(repo.fullName) (\(repo.defaultBranch))"

                let work: Result<(files: [StagedFile], bundle: SourceExportBundle), Error> = await Task.detached(priority: .userInitiated) {
                    do {
                        let extracted = try ZeroZipReader.extractEntries(from: zipData, stripSingleWrapperDir: true)
                        let bundle = try SourceTextExporter.export(
                            files: extracted,
                            projectName: repoName,
                            sourceDescription: desc,
                            splitMode: mode
                        )
                        return .success((files: extracted, bundle: bundle))
                    } catch {
                        return .failure(error)
                    }
                }.value

                guard !Task.isCancelled else { return }
                self.isExportingSourceTxt = false
                self.sourceExportStatus = ""

                switch work {
                case .success(let payload):
                    self.sourceExportRawFiles = payload.files
                    self.sourceExportProjectName = repoName
                    self.sourceExportSourceDesc = desc
                    self.sourceExportBundle = payload.bundle
                    ZeroHaptics.success()
                    self.showToast("✓ Đã xuất kho \(repoName) ra \(payload.bundle.parts.count) file .txt!", kind: .ok, duration: 3.2)
                case .failure(let error):
                    ZeroHaptics.error()
                    let msg = (error as? SourceExportError)?.message
                        ?? (error as? ZeroZipError)?.message
                        ?? "Không trích xuất được kho \(repoName)"
                    self.showToast(msg, kind: .error, duration: 3.5)
                }
            }
        }
    }

    func regenerateSourceExport(mode: SourceExportSplitMode) {
        sourceExportSplitMode = mode
        guard !sourceExportRawFiles.isEmpty else { return }
        runSourceExport(
            files: sourceExportRawFiles,
            projectName: sourceExportProjectName,
            sourceDescription: sourceExportSourceDesc
        )
    }

    private func runSourceExport(files: [StagedFile], projectName: String, sourceDescription: String) {
        sourceExportTask?.cancel()
        isExportingSourceTxt = true
        sourceExportStatus = "Đang lọc code & đóng gói .txt..."
        let mode = sourceExportSplitMode

        sourceExportTask = Task { [weak self] in
            let work: Result<SourceExportBundle, Error> = await Task.detached(priority: .userInitiated) {
                do {
                    let bundle = try SourceTextExporter.export(
                        files: files,
                        projectName: projectName,
                        sourceDescription: sourceDescription,
                        splitMode: mode
                    )
                    return .success(bundle)
                } catch {
                    return .failure(error)
                }
            }.value

            guard let self, !Task.isCancelled else { return }
            self.isExportingSourceTxt = false
            self.sourceExportStatus = ""

            switch work {
            case .success(let bundle):
                self.sourceExportRawFiles = files
                self.sourceExportProjectName = projectName
                self.sourceExportSourceDesc = sourceDescription
                self.sourceExportBundle = bundle
                ZeroHaptics.success()
                self.showToast("✓ Sẵn sàng \(bundle.parts.count) file .txt (\(bundle.textFileCount) tệp)", kind: .ok, duration: 2.6)
            case .failure(let error):
                ZeroHaptics.error()
                let msg = (error as? SourceExportError)?.message ?? "Lỗi xuất file .txt"
                self.showToast(msg, kind: .error, duration: 3.4)
            }
        }
    }

    func copySourceExportPart(_ part: SourceExportPart) {
        do {
            let content = try String(contentsOf: part.url, encoding: .utf8)
            UIPasteboard.general.string = content
            ZeroHaptics.success()
            showToast("✓ Đã copy \(part.fileName) (\(ByteFormatter.format(part.sizeBytes)))", kind: .ok, duration: 2.4)
        } catch {
            ZeroHaptics.error()
            showToast("Không đọc được \(part.fileName)", kind: .error)
        }
    }
}
