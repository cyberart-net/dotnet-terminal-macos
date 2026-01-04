import Foundation

@MainActor
public final class TerminalMessageRouter {
    public typealias RawHandler = (TerminalMessageEnvelope) -> Void

    public var onDecodeError: ((String, Error, TerminalMessageEnvelope) -> Void)?

    private var handlersByName: [String: [RawHandler]] = [:]

    public init() {}

    public func onRaw(_ name: String, _ handler: @escaping RawHandler) {
        handlersByName[name, default: []].append(handler)
    }

    public func on<T: TerminalOutput>(_ type: T.Type, decoder: JSONDecoder = JSONDecoder(), _ handler: @escaping (T) -> Void) {
        onRaw(T.messageName) { [weak self] envelope in
            do {
                let value = try decoder.decode(T.self, from: envelope.payload)
                handler(value)
            } catch {
                self?.onDecodeError?(T.messageName, error, envelope)
            }
        }
    }

    @discardableResult
    public func route(_ envelope: TerminalMessageEnvelope) -> Bool {
        guard let handlers = handlersByName[envelope.name], !handlers.isEmpty else { return false }
        handlers.forEach { $0(envelope) }
        return true
    }
}
