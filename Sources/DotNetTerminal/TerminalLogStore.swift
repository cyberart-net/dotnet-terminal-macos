import Foundation
import SwiftUI

@MainActor
public final class TerminalLogStore: ObservableObject {
    @Published public private(set) var logEntries: [AttributedString] = []
    @Published public private(set) var dataFlowEntries: [DataFlowEntry] = []

    public struct DataFlowEntry: Identifiable, Sendable {
        public let id: UUID
        public let timestamp: Date
        public let direction: Direction
        public let type: String
        public let yaml: String

        public init(id: UUID = UUID(), timestamp: Date, direction: Direction, type: String, yaml: String) {
            self.id = id
            self.timestamp = timestamp
            self.direction = direction
            self.type = type
            self.yaml = yaml
        }
    }

    public enum Direction: String, Sendable {
        case hostToTool
        case toolToHost
    }

    public init() {}

    public func appendSystem(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        logEntries.append(AttributedString("[\(timestamp)] \(message)"))
    }

    public func appendRaw(_ message: String) {
        logEntries.append(AttributedString(message))
    }

    public func appendRaw(_ message: AttributedString) {
        logEntries.append(message)
    }

    public func appendDataFlow(direction: Direction, type: String, yaml: String, timestamp: Date = Date()) {
        dataFlowEntries.append(DataFlowEntry(timestamp: timestamp, direction: direction, type: type, yaml: yaml))
    }
}
