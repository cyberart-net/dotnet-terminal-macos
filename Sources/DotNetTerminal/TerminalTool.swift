import Foundation

public struct TerminalTool: Sendable, Hashable {
    public let id: String
    public let executableURL: URL

    public init(id: String, executableURL: URL) {
        self.id = id
        self.executableURL = executableURL
    }

    public static func bundled(id: String, bundledNameArm64: String, bundledNameX64: String, in bundle: Bundle = .main) -> TerminalTool? {
        #if arch(arm64)
        let name = bundledNameArm64
        #else
        let name = bundledNameX64
        #endif
        guard let url = bundle.url(forResource: name, withExtension: nil) else { return nil }
        return TerminalTool(id: id, executableURL: url)
    }

    public func start(arguments: [String] = [], environment: [String: String] = ProcessInfo.processInfo.environment) throws -> TerminalSession {
        let config = TerminalProcess.Configuration(executableURL: executableURL, arguments: arguments, environment: environment)
        return try TerminalSession(toolId: id, configuration: config)
    }
}
