import Foundation
import SwiftUI

@MainActor
public final class TerminalRunner: ObservableObject {
    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var exitCode: Int32?

    public let toolId: String
    public var router: TerminalMessageRouter?

    private let toolResolver: () -> TerminalTool?
    private let missingToolMessage: String
    private let logStore: TerminalLogStore
    private var session: TerminalSession?
    private let ansiParser = ANSIAttributedStringParser()

    public init(tool: TerminalTool, logStore: TerminalLogStore) {
        self.toolId = tool.id
        self.toolResolver = { tool }
        self.missingToolMessage = "Tool was not found: \(tool.id)."
        self.logStore = logStore
    }

    public init(bundledId: String, bundledNameArm64: String, bundledNameX64: String, bundle: Bundle = .main, logStore: TerminalLogStore) {
        self.toolId = bundledId
        self.toolResolver = {
            TerminalTool.bundled(id: bundledId, bundledNameArm64: bundledNameArm64, bundledNameX64: bundledNameX64, in: bundle)
        }
        self.missingToolMessage = "Bundled tool was not found in the app bundle: \(bundledId)."
        self.logStore = logStore
    }

    public func start(arguments: [String] = [], environment: [String: String] = ProcessInfo.processInfo.environment, onCompletion: ((Int32) -> Void)? = nil) {
        guard !isRunning else {
            logStore.appendSystem("\(toolId) is already running.")
            return
        }

        exitCode = nil

        guard let tool = toolResolver() else {
            logStore.appendSystem(missingToolMessage)
            return
        }

        guard FileManager.default.isExecutableFile(atPath: tool.executableURL.path) else {
            logStore.appendSystem("Tool is not executable: \(tool.executableURL.path)")
            return
        }

        var env = environment
        env["TERM"] = env["TERM"] ?? "xterm-256color"
        env["CLICOLOR_FORCE"] = env["CLICOLOR_FORCE"] ?? "1"
        env["COLORTERM"] = env["COLORTERM"] ?? "truecolor"

        do {
            let session = try tool.start(arguments: arguments, environment: env)
            self.session = session

            session.onMessage = { [weak self] envelope in
                Task { @MainActor in
                    self?.handleMessage(envelope)
                }
            }
            session.onLogLine = { [weak self] event in
                Task { @MainActor in
                    self?.handleLogEvent(event)
                }
            }
            session.onExit = { [weak self] code in
                Task { @MainActor in
                    guard let self else { return }
                    self.isRunning = false
                    self.exitCode = code
                    self.session = nil
                    self.logStore.appendSystem("\(self.toolId) finished (exit code \(code)).")
                    onCompletion?(code)
                }
            }

            isRunning = session.isRunning
            if isRunning {
                logStore.appendSystem("Starting \(toolId)…")
            } else if let code = session.exitCode {
                exitCode = code
                self.session = nil
                logStore.appendSystem("\(toolId) finished (exit code \(code)).")
                onCompletion?(code)
            }
        } catch {
            session = nil
            isRunning = false
            logStore.appendSystem("Failed to start \(toolId): \(error.localizedDescription)")
        }
    }

    public func stop() {
        guard let session else { return }
        logStore.appendSystem("Stopping \(toolId)…")
        session.stop()
    }

    @discardableResult
    public func send<C: TerminalCommand>(_ command: C) -> UUID? {
        guard isRunning, let session else {
            logStore.appendSystem("Cannot send command: \(toolId) is not running.")
            return nil
        }

        let id = UUID()
        do {
            let line = try session.send(command)
            let value = try JSONValue.parse(line: line)
            logStore.appendDataFlow(direction: .hostToTool, type: C.messageName, yaml: YAMLRenderer.render(value))
            return id
        } catch {
            logStore.appendSystem("Failed to encode command: \(error.localizedDescription)")
            return nil
        }
    }

    private func handleLogEvent(_ event: TerminalLogEvent) {
        switch event.stream {
        case .stderr:
            let parsed = ansiParser.parse(event.line)
            logStore.appendRaw(parsed)
        case .stdout:
            logStore.appendRaw(event.line)
        }
    }

    private func handleMessage(_ envelope: TerminalMessageEnvelope) {
        do {
            let value = try JSONValue.parse(line: envelope.rawLine)
            logStore.appendDataFlow(direction: .toolToHost, type: envelope.name, yaml: YAMLRenderer.render(value))
        } catch {
            logStore.appendRaw(envelope.rawLine)
        }

        _ = router?.route(envelope)
    }

}
