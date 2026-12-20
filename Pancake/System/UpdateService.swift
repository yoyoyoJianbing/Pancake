import AppKit
import Foundation
import Observation

struct ReleaseInfo: Equatable, Sendable {
    let version: String
    let tagName: String
    let releasePageURL: URL
    let zipAssetURL: URL?
    let notes: String
}

enum UpdateState: Equatable {
    case idle
    case checking
    case upToDate
    case available(ReleaseInfo)
    case downloading(progress: Double, release: ReleaseInfo)
    case installing(release: ReleaseInfo)
    case failed(String)
}

// Checks GitHub Releases for newer Pancake versions and performs atomic in-app .zip replacement.
@Observable
@MainActor
final class UpdateService {
    private static let latestReleaseAPI = URL(
        string: "https://api.github.com/repos/zenoncao/Pancake/releases/latest"
    )!

    private(set) var state: UpdateState = .idle
    private var activeTask: Task<Void, Never>?

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    func checkForUpdates(language: AppLanguage) {
        activeTask?.cancel()
        state = .checking

        activeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let release = try await Self.fetchLatestRelease()
                try Task.checkCancellation()
                if Self.isNewerVersion(release.version, than: self.currentVersion) {
                    self.state = .available(release)
                } else {
                    self.state = .upToDate
                }
            } catch is CancellationError {
                self.state = .idle
            } catch {
                let message = L10n.text(
                    "检查更新失败：\(error.localizedDescription)",
                    en: "Update check failed: \(error.localizedDescription)",
                    language: language
                )
                self.state = .failed(message)
            }
        }
    }

    func downloadAndInstall(_ release: ReleaseInfo, language: AppLanguage) {
        guard let zipURL = release.zipAssetURL else {
            NSWorkspace.shared.open(release.releasePageURL)
            return
        }

        let targetAppURL = Bundle.main.bundleURL
        let parentDir = targetAppURL.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parentDir.path) else {
            state = .failed(L10n.text(
                "当前运行目录不可写，请先将 Pancake.app 拖入「应用程序」文件夹后再更新，或前往 GitHub 手动下载。",
                en: "Current folder isn't writable. Move Pancake.app to Applications first, or download from GitHub.",
                language: language
            ))
            return
        }

        activeTask?.cancel()
        state = .downloading(progress: 0, release: release)

        activeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let downloadedZip = try await self.downloadFile(from: zipURL) { fraction in
                    Task { @MainActor [weak self] in
                        self?.state = .downloading(progress: fraction, release: release)
                    }
                }
                try Task.checkCancellation()

                self.state = .installing(release: release)
                try self.extractAndLaunchUpdater(
                    zipURL: downloadedZip,
                    targetAppURL: targetAppURL,
                    language: language
                )
            } catch is CancellationError {
                self.state = .available(release)
            } catch {
                self.state = .failed(L10n.text(
                    "更新安装失败：\(error.localizedDescription)",
                    en: "Update failed: \(error.localizedDescription)",
                    language: language
                ))
            }
        }
    }

    func cancel() {
        activeTask?.cancel()
        activeTask = nil
        state = .idle
    }

    // MARK: - Networking & Parsing

    private struct GitHubReleaseDTO: Decodable {
        let tagName: String
        let htmlURL: String
        let body: String?
        let assets: [AssetDTO]

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
            case body
            case assets
        }

        struct AssetDTO: Decodable {
            let name: String
            let browserDownloadURL: String

            enum CodingKeys: String, CodingKey {
                case name
                case browserDownloadURL = "browser_download_url"
            }
        }
    }

    private static func fetchLatestRelease() async throws -> ReleaseInfo {
        var request = URLRequest(url: latestReleaseAPI, timeoutInterval: 12)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Pancake-macOS", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(
                domain: "PancakeUpdate",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"]
            )
        }

        let dto = try JSONDecoder().decode(GitHubReleaseDTO.self, from: data)
        guard let pageURL = URL(string: dto.htmlURL) else {
            throw URLError(.badURL)
        }

        let cleanVersion = dto.tagName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^[vV]", with: "", options: .regularExpression)

        let zipAsset = dto.assets.first { $0.name.lowercased().hasSuffix(".zip") }
        let zipURL = zipAsset.flatMap { URL(string: $0.browserDownloadURL) }

        return ReleaseInfo(
            version: cleanVersion,
            tagName: dto.tagName,
            releasePageURL: pageURL,
            zipAssetURL: zipURL,
            notes: (dto.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    private func downloadFile(
        from url: URL,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        var request = URLRequest(url: url, timeoutInterval: 120)
        request.setValue("Pancake-macOS", forHTTPHeaderField: "User-Agent")

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        let expectedLength = response.expectedContentLength
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PancakeUpdate-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        let destination = tempDir.appendingPathComponent("Pancake-update.zip")
        FileManager.default.createFile(atPath: destination.path, contents: nil)
        let handle = try FileHandle(forWritingTo: destination)
        defer { try? handle.close() }

        var buffer = Data()
        buffer.reserveCapacity(65_536)
        var received: Int64 = 0
        var lastReported = Date.distantPast

        for try await byte in bytes {
            try Task.checkCancellation()
            buffer.append(byte)
            received += 1
            if buffer.count >= 65_536 {
                try handle.write(contentsOf: buffer)
                buffer.removeAll(keepingCapacity: true)
                if expectedLength > 0, Date().timeIntervalSince(lastReported) > 0.08 {
                    lastReported = Date()
                    onProgress(min(Double(received) / Double(expectedLength), 1.0))
                }
            }
        }

        if !buffer.isEmpty {
            try handle.write(contentsOf: buffer)
        }
        onProgress(1.0)
        return destination
    }

    // Extracts downloaded .zip with ditto and spawns a detached handoff script to replace & relaunch.
    private func extractAndLaunchUpdater(
        zipURL: URL,
        targetAppURL: URL,
        language: AppLanguage
    ) throws {
        let stagingDir = zipURL.deletingLastPathComponent().appendingPathComponent("extracted", isDirectory: true)
        try FileManager.default.createDirectory(at: stagingDir, withIntermediateDirectories: true)

        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-xk", zipURL.path, stagingDir.path]
        try ditto.run()
        ditto.waitUntilExit()

        guard ditto.terminationStatus == 0 else {
            throw NSError(
                domain: "PancakeUpdate",
                code: Int(ditto.terminationStatus),
                userInfo: [NSLocalizedDescriptionKey: L10n.text("安装包解压失败。", en: "Failed to unpack update archive.", language: language)]
            )
        }

        let extractedApp = findAppBundle(in: stagingDir)
        guard let newAppURL = extractedApp else {
            throw NSError(
                domain: "PancakeUpdate",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: L10n.text("更新包内未找到 Pancake.app。", en: "Pancake.app not found inside update archive.", language: language)]
            )
        }

        let scriptURL = zipURL.deletingLastPathComponent().appendingPathComponent("apply_update.sh")
        let pid = ProcessInfo.processInfo.processIdentifier
        let script = """
        #!/bin/sh
        PID=\(pid)
        NEW_APP="\(newAppURL.path.replacingOccurrences(of: "\"", with: "\\\""))"
        TARGET_APP="\(targetAppURL.path.replacingOccurrences(of: "\"", with: "\\\""))"
        STAGING="\(zipURL.deletingLastPathComponent().path.replacingOccurrences(of: "\"", with: "\\\""))"

        while kill -0 "$PID" 2>/dev/null; do
            sleep 0.2
        done

        /usr/bin/xattr -cr "$NEW_APP" 2>/dev/null || true
        rm -rf "$TARGET_APP"
        /usr/bin/ditto "$NEW_APP" "$TARGET_APP"
        /usr/bin/open "$TARGET_APP"
        rm -rf "$STAGING"
        """
        try script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptURL.path)

        let runner = Process()
        runner.executableURL = URL(fileURLWithPath: "/bin/sh")
        runner.arguments = [scriptURL.path]
        try runner.run()

        NSApp.terminate(nil)
    }

    private func findAppBundle(in directory: URL) -> URL? {
        guard let items = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }
        if let direct = items.first(where: { $0.pathExtension == "app" }) {
            return direct
        }
        for item in items {
            if let nested = try? FileManager.default.contentsOfDirectory(
                at: item,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ), let app = nested.first(where: { $0.pathExtension == "app" }) {
                return app
            }
        }
        return nil
    }

    static func isNewerVersion(_ candidate: String, than current: String) -> Bool {
        let lhs = candidate.split(separator: ".").compactMap { Int($0) }
        let rhs = current.split(separator: ".").compactMap { Int($0) }
        let count = max(lhs.count, rhs.count)
        for index in 0..<count {
            let a = index < lhs.count ? lhs[index] : 0
            let b = index < rhs.count ? rhs[index] : 0
            if a != b {
                return a > b
            }
        }
        return false
    }
}
