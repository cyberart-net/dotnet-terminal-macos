import Foundation

public final class TerminalSession {
    public let toolId: String
    public private(set) var isRunning: Bool = false
    public private(set) var exitCode: Int32?

    public var onLogLine: (@Sendable (TerminalLogEvent) -> Void)?
    public var onMessage: (@Sendable (TerminalMessageEnvelope) -> Void)?
    public var onExit: (@Sendable (Int32) -> Void)? {
        didSet {
            guard let exitCode, !isRunning else { return }
            onExit?(exitCode)
        }
    }

    private let process: TerminalProcess

    init(toolId: String, configuration: TerminalProcess.Configuration) throws {
        self.toolId = toolId
        self.process = TerminalProcess(configuration: configuration)

        process.onStdoutLine = { [weak self] line in
            self?.handleStdout(line)
        }
        process.onStderrLine = { [weak self] line in
            self?.onLogLine?(TerminalLogEvent(stream: .stderr, line: line))
        }
        process.onExit = { [weak self] exitCode in
            guard let self else { return }
            self.isRunning = false
            self.exitCode = exitCode
            self.onExit?(exitCode)
        }

        try process.start()
        isRunning = true
        exitCode = nil
    }

    public func stop() {
        process.stop()
    }

    @discardableResult
    public func send<C: TerminalCommand>(_ command: C, encoder: JSONEncoder = JSONEncoder()) throws -> String {
        let line = try TerminalMessageCodec.encode(command, encoder: encoder)
        try sendRawLine(line)
        return line
    }

    @discardableResult
    public func sendRawMessage(name: String, payload: Data) throws -> String {
        let line = try TerminalMessageCodec.encode(name: name, payload: payload)
        try sendRawLine(line)
        return line
    }

    public func sendRawLine(_ line: String) throws {
        guard isRunning else { throw TerminalError.notRunning }
        try process.sendLine(line)
    }

    private func handleStdout(_ line: String) {
        guard let envelope = decodeEnvelope(from: line) else {
            onLogLine?(TerminalLogEvent(stream: .stdout, line: line))
            return
        }
        onMessage?(envelope)
    }

    private func decodeEnvelope(from line: String) -> TerminalMessageEnvelope? {
        guard let data = line.data(using: .utf8) else { return nil }
        do {
            let obj = try JSONSerialization.jsonObject(with: data, options: [])
            guard let dict = obj as? [String: Any], dict.count == 1, let (name, payload) = dict.first else {
                return nil
            }
            let payloadData = try JSONSerialization.data(withJSONObject: payload, options: [])
            return TerminalMessageEnvelope(name: name, payload: payloadData, rawLine: line)
        } catch {
            return nil
        }
    }
}

private enum TerminalMessageCodec {
    static func encode<C: TerminalCommand>(_ command: C, encoder: JSONEncoder) throws -> String {
        let payload = try encoder.encode(command)
        return try encode(name: C.messageName, payload: payload)
    }

    static func encode(name: String, payload: Data) throws -> String {
        let payloadObject = try JSONSerialization.jsonObject(with: payload, options: [])
        let wrapper: [String: Any] = [name: payloadObject]
        let data = try JSONSerialization.data(withJSONObject: wrapper, options: [])
        guard let line = String(data: data, encoding: .utf8) else {
            throw TerminalError.invalidUTF8
        }
        return line
    }
}
