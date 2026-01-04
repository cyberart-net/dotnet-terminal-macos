import Foundation

final class TerminalProcess {
    struct Configuration: Sendable {
        var executableURL: URL
        var arguments: [String]
        var environment: [String: String]

        init(executableURL: URL, arguments: [String] = [], environment: [String: String] = ProcessInfo.processInfo.environment) {
            self.executableURL = executableURL
            self.arguments = arguments
            self.environment = environment
        }
    }

    private(set) var isRunning: Bool = false
    private(set) var lastExitCode: Int32?

    var onStdoutLine: (@Sendable (String) -> Void)?
    var onStderrLine: (@Sendable (String) -> Void)?
    var onExit: (@Sendable (Int32) -> Void)?

    private let config: Configuration
    private let queue = DispatchQueue(label: "DotNetTerminal.TerminalProcess.output")
    private var process: Process?
    private var stdinHandle: FileHandle?
    private var stdoutPartial: String = ""
    private var stderrPartial: String = ""

    init(configuration: Configuration) {
        self.config = configuration
    }

    func start() throws {
        guard !isRunning else { return }

        let stdinPipe = Pipe()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()

        let proc = Process()
        proc.executableURL = config.executableURL
        proc.arguments = config.arguments
        proc.standardInput = stdinPipe
        proc.standardOutput = stdoutPipe
        proc.standardError = stderrPipe
        proc.environment = config.environment

        stdoutPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            guard let self else { return }
            let data = handle.availableData
            guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
            self.consumeStdout(chunk: chunk)
        }

        stderrPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            guard let self else { return }
            let data = handle.availableData
            guard !data.isEmpty, let chunk = String(data: data, encoding: .utf8) else { return }
            self.consumeStderr(chunk: chunk)
        }

        proc.terminationHandler = { [weak self] proc in
            guard let self else { return }
            stdoutPipe.fileHandleForReading.readabilityHandler = nil
            stderrPipe.fileHandleForReading.readabilityHandler = nil
            stdinPipe.fileHandleForWriting.closeFile()
            self.queue.async {
                self.flushStdout()
                self.flushStderr()
            }
            self.isRunning = false
            self.lastExitCode = proc.terminationStatus
            self.onExit?(proc.terminationStatus)
        }

        try proc.run()
        process = proc
        isRunning = true
        lastExitCode = nil
        stdinHandle = stdinPipe.fileHandleForWriting
    }

    func sendLine(_ line: String) throws {
        guard isRunning, let stdinHandle else { return }
        guard let payload = (line.hasSuffix("\n") ? line : (line + "\n")).data(using: .utf8) else { return }
        stdinHandle.write(payload)
    }

    func stop() {
        stdinHandle?.closeFile()
        stdinHandle = nil
        process?.terminate()
    }

    private func consumeStdout(chunk: String) {
        queue.async { [weak self] in
            guard let self else { return }
            self.stdoutPartial += chunk
            while let range = self.stdoutPartial.range(of: "\n") {
                let raw = String(self.stdoutPartial[..<range.lowerBound])
                self.stdoutPartial.removeSubrange(..<range.upperBound)
                let line = raw.hasSuffix("\r") ? String(raw.dropLast()) : raw
                if !line.isEmpty {
                    self.onStdoutLine?(line)
                }
            }
        }
    }

    private func consumeStderr(chunk: String) {
        queue.async { [weak self] in
            guard let self else { return }
            self.stderrPartial += chunk
            while let range = self.stderrPartial.range(of: "\n") {
                let raw = String(self.stderrPartial[..<range.lowerBound])
                self.stderrPartial.removeSubrange(..<range.upperBound)
                let line = raw.hasSuffix("\r") ? String(raw.dropLast()) : raw
                if !line.isEmpty {
                    self.onStderrLine?(line)
                }
            }
        }
    }

    private func flushStdout() {
        let rawLeftover = stdoutPartial.trimmingCharacters(in: .newlines)
        stdoutPartial = ""
        let leftover = rawLeftover.hasSuffix("\r") ? String(rawLeftover.dropLast()) : rawLeftover
        if !leftover.isEmpty {
            onStdoutLine?(leftover)
        }
    }

    private func flushStderr() {
        let rawLeftover = stderrPartial.trimmingCharacters(in: .newlines)
        stderrPartial = ""
        let leftover = rawLeftover.hasSuffix("\r") ? String(rawLeftover.dropLast()) : rawLeftover
        if !leftover.isEmpty {
            onStderrLine?(leftover)
        }
    }
}
