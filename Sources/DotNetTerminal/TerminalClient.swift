import Foundation
import Combine

@MainActor
public final class TerminalClient: ObservableObject {
    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var exitCode: Int32?

    public let logStore: TerminalLogStore
    public let router: TerminalMessageRouter

    private let runner: TerminalRunner
    private var cancellables: Set<AnyCancellable> = []

    public init(tool: TerminalTool, logStore: TerminalLogStore, router: TerminalMessageRouter) {
        self.logStore = logStore
        self.router = router
        self.runner = TerminalRunner(tool: tool, logStore: logStore)
        self.runner.router = router
        bindRunner()
    }

    public init(bundledId: String, bundledNameArm64: String, bundledNameX64: String, bundle: Bundle = .main, logStore: TerminalLogStore, router: TerminalMessageRouter) {
        self.logStore = logStore
        self.router = router
        self.runner = TerminalRunner(bundledId: bundledId, bundledNameArm64: bundledNameArm64, bundledNameX64: bundledNameX64, bundle: bundle, logStore: logStore)
        self.runner.router = router
        bindRunner()
    }

    public convenience init(tool: TerminalTool) {
        self.init(tool: tool, logStore: TerminalLogStore(), router: TerminalMessageRouter())
    }

    public convenience init(tool: TerminalTool, logStore: TerminalLogStore) {
        self.init(tool: tool, logStore: logStore, router: TerminalMessageRouter())
    }

    public convenience init(bundledId: String, bundledNameArm64: String, bundledNameX64: String, bundle: Bundle = .main) {
        self.init(
            bundledId: bundledId,
            bundledNameArm64: bundledNameArm64,
            bundledNameX64: bundledNameX64,
            bundle: bundle,
            logStore: TerminalLogStore(),
            router: TerminalMessageRouter()
        )
    }

    public convenience init(bundledId: String, bundledNameArm64: String, bundledNameX64: String, bundle: Bundle = .main, logStore: TerminalLogStore) {
        self.init(
            bundledId: bundledId,
            bundledNameArm64: bundledNameArm64,
            bundledNameX64: bundledNameX64,
            bundle: bundle,
            logStore: logStore,
            router: TerminalMessageRouter()
        )
    }

    public func start(arguments: [String] = [], environment: [String: String] = ProcessInfo.processInfo.environment, onCompletion: ((Int32) -> Void)? = nil) {
        runner.start(arguments: arguments, environment: environment, onCompletion: onCompletion)
    }

    public func stop() {
        runner.stop()
    }

    @discardableResult
    public func send<C: TerminalCommand>(_ command: C) -> UUID? {
        runner.send(command)
    }

    private func bindRunner() {
        runner.$isRunning
            .sink { [weak self] value in
                self?.isRunning = value
            }
            .store(in: &cancellables)

        runner.$exitCode
            .sink { [weak self] value in
                self?.exitCode = value
            }
            .store(in: &cancellables)
    }
}
