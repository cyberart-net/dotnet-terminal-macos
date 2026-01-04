import Foundation

public enum YAMLRenderer {
    public static func render(_ value: JSONValue) -> String {
        switch value {
        case .object(let dict):
            return renderObject(dict, indent: 0)
        default:
            return renderValue(value, indent: 0)
        }
    }

    private static func renderObject(_ dict: [String: JSONValue], indent: Int) -> String {
        let indentString = String(repeating: " ", count: indent)
        let keys = dict.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        var lines: [String] = []
        lines.reserveCapacity(keys.count)

        for key in keys {
            guard let value = dict[key] else { continue }
            switch value {
            case .object(let obj):
                lines.append("\(indentString)\(key):")
                lines.append(renderObject(obj, indent: indent + 2))
            case .array(let array):
                lines.append("\(indentString)\(key):")
                lines.append(renderArray(array, indent: indent + 2))
            default:
                lines.append("\(indentString)\(key): \(renderScalar(value))")
            }
        }

        return lines.joined(separator: "\n")
    }

    private static func renderArray(_ array: [JSONValue], indent: Int) -> String {
        let indentString = String(repeating: " ", count: indent)
        var lines: [String] = []
        lines.reserveCapacity(array.count)

        for value in array {
            switch value {
            case .object(let obj):
                lines.append("\(indentString)-")
                lines.append(renderObject(obj, indent: indent + 2))
            case .array(let nested):
                lines.append("\(indentString)-")
                lines.append(renderArray(nested, indent: indent + 2))
            default:
                lines.append("\(indentString)- \(renderScalar(value))")
            }
        }

        return lines.joined(separator: "\n")
    }

    private static func renderValue(_ value: JSONValue, indent: Int) -> String {
        switch value {
        case .object(let obj):
            return renderObject(obj, indent: indent)
        case .array(let array):
            return renderArray(array, indent: indent)
        default:
            return String(repeating: " ", count: indent) + renderScalar(value)
        }
    }

    private static func renderScalar(_ value: JSONValue) -> String {
        switch value {
        case .string(let string):
            return quote(string)
        case .number(let string):
            return string
        case .bool(let bool):
            return bool ? "true" : "false"
        case .null:
            return "null"
        case .object, .array:
            return ""
        }
    }

    private static func quote(_ value: String) -> String {
        var escaped = ""
        escaped.reserveCapacity(value.count)
        for ch in value {
            switch ch {
            case "\\":
                escaped.append("\\\\")
            case "\"":
                escaped.append("\\\"")
            case "\n":
                escaped.append("\\n")
            case "\r":
                escaped.append("\\r")
            case "\t":
                escaped.append("\\t")
            default:
                escaped.append(ch)
            }
        }
        return "\"\(escaped)\""
    }
}
