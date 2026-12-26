import CheinDesign
import Foundation

/// The server explains a refusal in Chinese. The Chinese page keeps its sentence; the English page shows its own line
/// for a Chinese one (as `L15ALive.serverCopy`).
enum L05ServerLine {
    static func copy(_ message: String?, or own: CheinCopy) -> CheinCopy {
        let sentence = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !sentence.isEmpty else { return own }
        return CheinCopy(zh: sentence, en: hasChinese(sentence) ? own.en : sentence)
    }

    /// The server's sentence when it is written in Chinese; nil for a code, an English text or nothing.
    static func chinese(_ message: String?) -> String? {
        let sentence = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return hasChinese(sentence) ? sentence : nil
    }

    private static func hasChinese(_ sentence: String) -> Bool {
        sentence.unicodeScalars.contains { scalar in
            (0x3400...0x4DBF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value)
        }
    }
}
