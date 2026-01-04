import Foundation

public protocol TerminalMessageName {
    static var messageName: String { get }
}

public protocol TerminalCommand: TerminalMessageName, Encodable {}

public protocol TerminalOutput: TerminalMessageName, Decodable {}

public enum TerminalLogStream: String, Sendable {
    case stdout
    case stderr
}

public struct TerminalLogEvent: Sendable {
    public let stream: TerminalLogStream
    public let line: String

    public init(stream: TerminalLogStream, line: String) {
        self.stream = stream
        self.line = line
    }
}

public struct TerminalMessageEnvelope: Sendable {
    public let name: String
    public let payload: Data
    public let rawLine: String

    public init(name: String, payload: Data, rawLine: String) {
        self.name = name
        self.payload = payload
        self.rawLine = rawLine
    }

    public func decode<T: Decodable>(_ type: T.Type, decoder: JSONDecoder = JSONDecoder()) throws -> T {
        try decoder.decode(T.self, from: payload)
    }
}

public enum TerminalError: Error {
    case invalidUTF8
    case invalidJSON
    case notRunning
    case executableNotFound(String)
}
