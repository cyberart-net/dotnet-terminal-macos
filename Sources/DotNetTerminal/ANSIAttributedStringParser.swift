import SwiftUI

public struct ANSIAttributedStringParser {
    public init() {}

    public func parse(_ input: String) -> AttributedString {
        var result = AttributedString()
        var currentForeground: Color? = nil

        var index = input.startIndex
        while index < input.endIndex {
            if input[index] == "\u{001B}" {
                if let (newIndex, codes) = parseSGRSequence(in: input, from: index) {
                    apply(codes: codes, foreground: &currentForeground)
                    index = newIndex
                    continue
                }
            }

            let nextEscape = input[index...].firstIndex(of: "\u{001B}") ?? input.endIndex
            let chunk = String(input[index..<nextEscape])
            if !chunk.isEmpty {
                var part = AttributedString(chunk)
                if let currentForeground {
                    part.foregroundColor = currentForeground
                }
                result += part
            }
            index = nextEscape
        }

        return result
    }

    private func parseSGRSequence(in input: String, from start: String.Index) -> (String.Index, [Int])? {
        var i = start
        guard i < input.endIndex, input[i] == "\u{001B}" else { return nil }
        i = input.index(after: i)
        guard i < input.endIndex, input[i] == "[" else { return nil }
        i = input.index(after: i)

        var buffer = ""
        while i < input.endIndex {
            let ch = input[i]
            if ch == "m" {
                let codes = buffer
                    .split(separator: ";", omittingEmptySubsequences: false)
                    .compactMap { Int($0) }
                let nextIndex = input.index(after: i)
                return (nextIndex, codes.isEmpty ? [0] : codes)
            }

            if ch.isNumber || ch == ";" {
                buffer.append(ch)
                i = input.index(after: i)
                continue
            }

            return nil
        }

        return nil
    }

    private func apply(codes: [Int], foreground: inout Color?) {
        var i = 0
        while i < codes.count {
            switch codes[i] {
            case 0:
                foreground = nil
                i += 1
            case 39:
                foreground = nil
                i += 1
            case 38:
                if i + 1 < codes.count {
                    let mode = codes[i + 1]
                    if mode == 5, i + 2 < codes.count {
                        foreground = xterm256Color(codes[i + 2])
                        i += 3
                        continue
                    }
                    if mode == 2, i + 4 < codes.count {
                        let r = clampByte(codes[i + 2])
                        let g = clampByte(codes[i + 3])
                        let b = clampByte(codes[i + 4])
                        foreground = Color(.sRGB, red: Double(r) / 255.0, green: Double(g) / 255.0, blue: Double(b) / 255.0, opacity: 1)
                        i += 5
                        continue
                    }
                }
                i += 1
            default:
                i += 1
            }
        }
    }

    private func clampByte(_ value: Int) -> Int {
        min(255, max(0, value))
    }

    private func xterm256Color(_ code: Int) -> Color {
        let n = min(255, max(0, code))

        if n < 16 {
            let table: [(Double, Double, Double)] = [
                (0.0, 0.0, 0.0),
                (0.8, 0.0, 0.0),
                (0.0, 0.7, 0.0),
                (0.8, 0.6, 0.0),
                (0.0, 0.0, 0.8),
                (0.7, 0.0, 0.7),
                (0.0, 0.7, 0.7),
                (0.85, 0.85, 0.85),
                (0.35, 0.35, 0.35),
                (1.0, 0.2, 0.2),
                (0.2, 1.0, 0.2),
                (1.0, 1.0, 0.2),
                (0.35, 0.35, 1.0),
                (1.0, 0.35, 1.0),
                (0.2, 1.0, 1.0),
                (1.0, 1.0, 1.0),
            ]
            let (r, g, b) = table[n]
            return Color(.sRGB, red: r, green: g, blue: b, opacity: 1)
        }

        if n >= 16 && n <= 231 {
            let c = n - 16
            let r = c / 36
            let g = (c % 36) / 6
            let b = c % 6
            func map(_ v: Int) -> Double {
                v == 0 ? 0.0 : Double(55 + 40 * v) / 255.0
            }
            return Color(.sRGB, red: map(r), green: map(g), blue: map(b), opacity: 1)
        }

        let gray = Double(8 + (n - 232) * 10) / 255.0
        return Color(.sRGB, red: gray, green: gray, blue: gray, opacity: 1)
    }
}
