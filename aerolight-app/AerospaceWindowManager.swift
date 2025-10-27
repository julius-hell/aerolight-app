// AerospaceWindowManager.swift
// Helper to list windows via the `aerospace` CLI and decode the returned JSON.

import Foundation

/// Represents a single window entry returned by `aerospace list-windows --json`.
public struct AerospaceWindow: Codable, Identifiable, Equatable {
    // Map JSON keys with hyphens to Swift properties
    public let appName: String
    public let windowID: Int
    public let windowTitle: String
    public let workspace: String

    // Identifiable conformance
    public var id: Int { windowID }

    enum CodingKeys: String, CodingKey {
        case appName = "app-name"
        case windowID = "window-id"
        case windowTitle = "window-title"
        case workspace = "workspace"
    }
}

/// Errors that can occur while running the `aerospace` command or decoding its output.
public enum AerospaceWindowError: Error, LocalizedError {
    case commandNotFound
    case processFailed(exitCode: Int32, stderr: String)
    case invalidOutput
    case decodingFailed(underlying: Error)

    public var errorDescription: String? {
        switch self {
        case .commandNotFound:
            return "The 'aerospace' command was not found in PATH."
        case .processFailed(let code, let stderr):
            return "aerospace exited with code \(code). Stderr: \(stderr)"
        case .invalidOutput:
            return "aerospace returned no output or invalid data."
        case .decodingFailed(let underlying):
            return "Failed to decode aerospace JSON: \(underlying.localizedDescription)"
        }
    }
}

/// Executes the `aerospace list-windows` command and decodes the JSON result into `AerospaceWindow` objects.
/// - Returns: An array of `AerospaceWindow`.
/// - Throws: `AerospaceWindowError` on failure.
public func listAerospaceWindows() async throws -> [AerospaceWindow] {
    return try await withCheckedThrowingContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                // Try to find aerospace in common installation locations
                let possiblePaths = [
                    "/opt/homebrew/bin/aerospace",
                    "/usr/local/bin/aerospace",
                    "/usr/bin/aerospace",
                    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/aerospace").path
                ]
                
                var aerospaceExecutable: String?
                for path in possiblePaths {
                    if FileManager.default.isExecutableFile(atPath: path) {
                        aerospaceExecutable = path
                        break
                    }
                }
                
                guard let executablePath = aerospaceExecutable else {
                    continuation.resume(throwing: AerospaceWindowError.commandNotFound)
                    return
                }
                
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executablePath)
                process.arguments = [
                    "list-windows",
                    "--all",
                    "--format",
                    "%{window-id} %{workspace} %{app-name} %{window-title}",
                    "--json"
                ]

                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: AerospaceWindowError.commandNotFound)
                    return
                }

                // Read data while process runs (blocking but on background thread)
                let outputData = try stdoutPipe.fileHandleForReading.readToEnd() ?? Data()
                let stderrData = try stderrPipe.fileHandleForReading.readToEnd() ?? Data()

                process.waitUntilExit()

                if process.terminationStatus != 0 {
                    let stderrString = String(data: stderrData, encoding: .utf8) ?? ""
                    continuation.resume(throwing: AerospaceWindowError.processFailed(exitCode: process.terminationStatus, stderr: stderrString))
                    return
                }

                guard !outputData.isEmpty else {
                    continuation.resume(returning: [])
                    return
                }

                let decoder = JSONDecoder()
                let windows = try decoder.decode([AerospaceWindow].self, from: outputData)
                continuation.resume(returning: windows)
            } catch let error as AerospaceWindowError {
                continuation.resume(throwing: error)
            } catch {
                continuation.resume(throwing: AerospaceWindowError.decodingFailed(underlying: error))
            }
        }
    }
}

/// Synchronous convenience wrapper for non-async contexts. This will block the calling thread briefly.
public func listAerospaceWindowsSync() -> Result<[AerospaceWindow], Error> {
    let semaphore = DispatchSemaphore(value: 0)
    var result: Result<[AerospaceWindow], Error>! = .success([])

    Task {
        do {
            let windows = try await listAerospaceWindows()
            result = .success(windows)
        } catch {
            result = .failure(error)
        }
        semaphore.signal()
    }

    _ = semaphore.wait(timeout: .now() + 10) // 10s timeout; adjust as needed
    return result
}

/// Focuses a window by its id using the `aerospace` CLI.
///
/// Assumption: The `aerospace` tool provides a subcommand to focus a window by id. I'm using
/// `aerospace focus-window <id>` here. If the actual command differs, update the arguments accordingly.
public func focusAerospaceWindow(windowID: Int) async throws {
    return try await withCheckedThrowingContinuation { continuation in
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                // Try to find aerospace in common installation locations
                let possiblePaths = [
                    "/opt/homebrew/bin/aerospace",
                    "/usr/local/bin/aerospace",
                    "/usr/bin/aerospace",
                    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/aerospace").path
                ]
                
                var aerospaceExecutable: String?
                for path in possiblePaths {
                    if FileManager.default.isExecutableFile(atPath: path) {
                        aerospaceExecutable = path
                        break
                    }
                }
                
                guard let executablePath = aerospaceExecutable else {
                    continuation.resume(throwing: AerospaceWindowError.commandNotFound)
                    return
                }
                
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executablePath)
                process.arguments = ["focus-window", "\(windowID)"]

                let stderrPipe = Pipe()
                process.standardError = stderrPipe

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: AerospaceWindowError.commandNotFound)
                    return
                }

                process.waitUntilExit()

                if process.terminationStatus != 0 {
                    let stderrData = try stderrPipe.fileHandleForReading.readToEnd() ?? Data()
                    let stderrString = String(data: stderrData, encoding: .utf8) ?? ""
                    continuation.resume(throwing: AerospaceWindowError.processFailed(exitCode: process.terminationStatus, stderr: stderrString))
                    return
                }
                
                continuation.resume(returning: ())
            } catch let error as AerospaceWindowError {
                continuation.resume(throwing: error)
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}

/// Synchronous wrapper for focusing a window.
public func focusAerospaceWindowSync(windowID: Int) -> Result<Void, Error> {
    let semaphore = DispatchSemaphore(value: 0)
    var result: Result<Void, Error>! = .success(())

    Task {
        do {
            try await focusAerospaceWindow(windowID: windowID)
            result = .success(())
        } catch {
            result = .failure(error)
        }
        semaphore.signal()
    }

    _ = semaphore.wait(timeout: .now() + 5)
    return result
}
