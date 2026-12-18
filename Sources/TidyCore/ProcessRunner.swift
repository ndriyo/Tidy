import Foundation

public struct ProcessResult: Sendable, Equatable {
    public var exitCode: Int32
    public var timedOut: Bool
    public init(exitCode: Int32, timedOut: Bool = false) {
        self.exitCode = exitCode
        self.timedOut = timedOut
    }
}

/// Runs an external tool. Injectable so tests never spawn real processes.
public protocol ProcessRunning: Sendable {
    func run(executable: String, arguments: [String], environment: [String: String], timeout: TimeInterval) async throws -> ProcessResult
}

public struct ProcessRunnerError: Error, Sendable, Equatable, CustomStringConvertible {
    public var description: String
}

public struct SystemProcessRunner: ProcessRunning {
    public init() {}

    public func run(executable: String, arguments: [String], environment: [String: String], timeout: TimeInterval) async throws
        -> ProcessResult
    {
        let path = environment["PATH"] ?? ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin"
        guard let exe = Self.locate(executable, in: path) else {
            throw ProcessRunnerError(description: "\(executable) was not found")
        }
        return try await withCheckedThrowingContinuation { cont in
            DispatchQueue.global(qos: .utility).async {
                let p = Process()
                p.executableURL = URL(fileURLWithPath: exe)
                p.arguments = arguments
                var env = ProcessInfo.processInfo.environment
                for (k, v) in environment { env[k] = v }
                p.environment = env
                p.standardOutput = FileHandle.nullDevice
                p.standardError = FileHandle.nullDevice
                p.standardInput = FileHandle.nullDevice
                let sem = DispatchSemaphore(value: 0)
                p.terminationHandler = { _ in sem.signal() }
                do { try p.run() } catch {
                    cont.resume(throwing: error)
                    return
                }
                if sem.wait(timeout: .now() + timeout) == .timedOut {
                    p.terminate()
                    if sem.wait(timeout: .now() + 5) == .timedOut { kill(p.processIdentifier, SIGKILL) }
                    cont.resume(returning: ProcessResult(exitCode: -1, timedOut: true))
                } else {
                    cont.resume(returning: ProcessResult(exitCode: p.terminationStatus))
                }
            }
        }
    }

    static func locate(_ name: String, in path: String) -> String? {
        if name.contains("/") { return FileManager.default.isExecutableFile(atPath: name) ? name : nil }
        for dir in path.split(separator: ":") {
            let c = String(dir) + "/" + name
            if FileManager.default.isExecutableFile(atPath: c) { return c }
        }
        return nil
    }
}
