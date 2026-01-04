import Foundation

public enum JSONValue: Equatable, Sendable {
    case object([String: JSONValue])
    case array([JSONValue])
    case string(String)
    case number(String)
    case bool(Bool)
    case null

    public static func parse(line: String) throws -> JSONValue {
        let data = Data(line.utf8)
        let any = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        guard let value = JSONValue(any: any) else {
            throw NSError(domain: "JSONValue", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unsupported JSON value."])
        }
        return value
    }

    public init?(any: Any) {
        switch any {
        case let dict as [String: Any]:
            var obj: [String: JSONValue] = [:]
            obj.reserveCapacity(dict.count)
            for (key, value) in dict {
                guard let converted = JSONValue(any: value) else { return nil }
                obj[key] = converted
            }
            self = .object(obj)
        case let arr as [Any]:
            var items: [JSONValue] = []
            items.reserveCapacity(arr.count)
            for value in arr {
                guard let converted = JSONValue(any: value) else { return nil }
                items.append(converted)
            }
            self = .array(items)
        case let str as String:
            self = .string(str)
        case let num as NSNumber:
            if CFGetTypeID(num) == CFBooleanGetTypeID() {
                self = .bool(num.boolValue)
            } else {
                self = .number(num.stringValue)
            }
        case _ as NSNull:
            self = .null
        default:
            return nil
        }
    }

    public func toAny() -> Any {
        switch self {
        case .object(let dict):
            return dict.mapValues { $0.toAny() }
        case .array(let array):
            return array.map { $0.toAny() }
        case .string(let string):
            return string
        case .number(let string):
            if let int = Int64(string) { return int }
            if let double = Double(string) { return double }
            return string
        case .bool(let bool):
            return bool
        case .null:
            return NSNull()
        }
    }
}

public extension JSONValue {
    var objectValue: [String: JSONValue]? {
        guard case .object(let dict) = self else { return nil }
        return dict
    }

    var stringValue: String? {
        guard case .string(let value) = self else { return nil }
        return value
    }
}
