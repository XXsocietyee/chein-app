import Foundation

/// 各题共用的断行：英文、数字、破折号、省略号整段不断；标点不落在行首，左引号不落在行尾。字宽由外面量。
public enum QZText {
    static let neverFirst = Set("，。、：；！？」』）》”’…→·%,.;:!?)"), neverLast = Set("「『（《“‘(")

    static func tokens(_ text: String) -> [String] {
        func group(_ c: Character) -> Int {
            if c.isASCII, c.isLetter || c.isNumber || ".%+#&'-:/".contains(c) { return 1 }
            return c == "—" ? 2 : c == "…" ? 3 : c.isWhitespace && c != "\n" ? 4 : 0
        }
        var out: [String] = [], last = 0
        for c in text {
            let g = group(c)
            if g != 0, g == last { out[out.count - 1].append(c) } else { out.append(String(c)) }
            last = g
        }
        return out
    }

    static func wrap(_ text: String, _ width: Double, _ measure: (String) -> Double) -> [String] {
        var lines: [String] = [], s = ""
        for t in tokens(text) {
            if t == "\n" { lines.append(s); s = ""; continue }
            if !s.isEmpty, !neverFirst.contains(t.first!), measure(s + t) > width {
                if let c = s.last, neverLast.contains(c), s.count > 1 { lines.append(String(s.dropLast())); s = String(c) + t }
                else { lines.append(s); s = t.allSatisfy(\.isWhitespace) ? "" : t }
            } else { s += t }
        }
        if !s.allSatisfy(\.isWhitespace) { lines.append(s) }
        return lines
    }
}
