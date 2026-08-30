import Foundation

enum MoleError: LocalizedError {
    case binaryNotFound(String)
    case processFailed(String, code: Int32)
    case decodeFailed(String)

    var errorDescription: String? {
        switch self {
        case .binaryNotFound(let name):
            return "Could not locate the \"\(name)\" binary. Is Mole installed? (brew install mole)"
        case .processFailed(let msg, let code):
            return "Mole exited with code \(code): \(msg)"
        case .decodeFailed(let msg):
            return "Failed to read Mole output: \(msg)"
        }
    }
}

/// Thin wrapper around the `mo` / `analyze-go` binaries.
struct MoleService {

    // MARK: - Binary discovery

    /// Candidate locations for the `mo` launcher.
    private static let moCandidates = [
        "/opt/homebrew/bin/mo",
        "/usr/local/bin/mo",
    ]

    /// Candidate locations for the underlying `analyze-go` binary
    /// (called directly because `mo analyze` requires a TTY).
    private static let analyzeCandidates = [
        "/opt/homebrew/opt/mole/libexec/bin/analyze-go",
        "/usr/local/opt/mole/libexec/bin/analyze-go",
    ]

    static func moPath() -> String? {
        firstExisting(moCandidates)
    }

    static func analyzePath() -> String? {
        // Prefer the version-stable opt symlink, then derive from the
        // resolved `mo` launcher (…/Cellar/mole/X/bin/mo → …/libexec/bin/analyze-go).
        if let direct = firstExisting(analyzeCandidates) { return direct }
        if let mo = moPath() {
            let resolved = resolveSymlink(mo)
            // resolved: …/Cellar/mole/1.52.0/bin/mo → up two, into libexec/bin
            let versionDir = (resolved as NSString)
                .deletingLastPathComponent   // …/bin
            let root = (versionDir as NSString).deletingLastPathComponent // …/mole/1.52.0
            let candidate = root + "/libexec/bin/analyze-go"
            if FileManager.default.isExecutableFile(atPath: candidate) { return candidate }
        }
        return nil
    }

    private static func firstExisting(_ paths: [String]) -> String? {
        paths.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private static func resolveSymlink(_ path: String) -> String {
        var current = path
        let fm = FileManager.default
        for _ in 0..<10 {
            guard let dest = try? fm.destinationOfSymbolicLink(atPath: current) else { break }
            if (dest as NSString).isAbsolutePath {
                current = dest
            } else {
                let dir = (current as NSString).deletingLastPathComponent
                current = (dir as NSString).appendingPathComponent(dest)
                current = (current as NSString).standardizingPath
            }
        }
        return current
    }

    // MARK: - Public API

    /// One-shot system metrics via `mo status --json`.
    func fetchStatus() async throws -> SystemStatus {
        guard let mo = Self.moPath() else { throw MoleError.binaryNotFound("mo") }
        let data = try await run(mo, ["status", "--json"])
        do {
            return try JSONDecoder().decode(SystemStatus.self, from: data)
        } catch {
            throw MoleError.decodeFailed(error.localizedDescription)
        }
    }

    /// Disk-usage listing for `path` via `analyze-go -json`.
    func analyze(path: String) async throws -> AnalyzeResult {
        guard let bin = Self.analyzePath() else { throw MoleError.binaryNotFound("analyze-go") }
        let data = try await run(bin, ["-json", path])
        do {
            return try JSONDecoder().decode(AnalyzeResult.self, from: data)
        } catch {
            throw MoleError.decodeFailed(error.localizedDescription)
        }
    }

    /// Continuous metrics via `mo status --watch` (NDJSON, one object per line).
    /// The returned stream terminates the underlying process when cancelled.
    func statusStream(interval: String = "2s") -> AsyncThrowingStream<SystemStatus, Error> {
        AsyncThrowingStream { continuation in
            guard let mo = Self.moPath() else {
                continuation.finish(throwing: MoleError.binaryNotFound("mo"))
                return
            }
            let process = Process()
            process.executableURL = URL(fileURLWithPath: mo)
            process.arguments = ["status", "--watch", "--interval", interval]

            let out = Pipe()
            process.standardOutput = out
            process.standardError = Pipe()
            process.standardInput = FileHandle.nullDevice

            let reader = Task {
                do {
                    for try await line in out.fileHandleForReading.bytes.lines {
                        if Task.isCancelled { break }
                        guard let data = line.data(using: .utf8) else { continue }
                        if let status = try? JSONDecoder().decode(SystemStatus.self, from: data) {
                            continuation.yield(status)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                reader.cancel()
                if process.isRunning { process.terminate() }
            }

            do {
                try process.run()
            } catch {
                continuation.finish(throwing: error)
            }
        }
    }

    /// Human-readable `--dry-run` preview for a maintenance command
    /// (e.g. `clean`, `purge`). These have no JSON output.
    func dryRunPreview(command: String) async throws -> String {
        guard let mo = Self.moPath() else { throw MoleError.binaryNotFound("mo") }
        let data = try await run(mo, [command, "--dry-run"], allowNonZero: true)
        let raw = String(data: data, encoding: .utf8) ?? ""
        return Self.stripANSI(raw)
    }

    /// Past cleanup sessions via `mo history --json`.
    func fetchHistory() async throws -> History {
        guard let mo = Self.moPath() else { throw MoleError.binaryNotFound("mo") }
        let data = try await run(mo, ["history", "--json"])
        do {
            return try JSONDecoder().decode(History.self, from: data)
        } catch {
            throw MoleError.decodeFailed(error.localizedDescription)
        }
    }

    /// Opens Terminal.app running an interactive `mo <command>`, so the user
    /// stays in control of sudo and Mole's own confirmation prompts.
    /// The GUI intentionally never performs destructive actions itself.
    func openInTerminal(command: String) async throws {
        let script = """
        tell application "Terminal"
            activate
            do script "mo \(command)"
        end tell
        """
        _ = try await run("/usr/bin/osascript", ["-e", script])
    }

    // MARK: - Process runner

    private func run(_ launchPath: String, _ args: [String], allowNonZero: Bool = false) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: launchPath)
                process.arguments = args

                let out = Pipe()
                let err = Pipe()
                process.standardOutput = out
                process.standardError = err
                // No controlling TTY; keep stdin closed so TUIs bail out.
                process.standardInput = FileHandle.nullDevice

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                    return
                }

                let outData = out.fileHandleForReading.readDataToEndOfFile()
                let errData = err.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()

                if process.terminationStatus != 0 && !allowNonZero {
                    let msg = String(data: errData, encoding: .utf8) ?? "unknown error"
                    continuation.resume(throwing: MoleError.processFailed(
                        msg.trimmingCharacters(in: .whitespacesAndNewlines),
                        code: process.terminationStatus))
                    return
                }
                continuation.resume(returning: outData)
            }
        }
    }

    private static func stripANSI(_ s: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: "\u{001B}\\[[0-9;]*m") else { return s }
        let range = NSRange(s.startIndex..., in: s)
        return regex.stringByReplacingMatches(in: s, range: range, withTemplate: "")
    }
}
