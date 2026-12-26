import CheinDesign
import Foundation

/// The server explains a refusal in Chinese. The Chinese page keeps its sentence; the English page shows its own line
/// for a Chinese one (as `L15ALive.serverCopy`).
enum L05ServerLine {
    static func copy(_ message: String?, or own: CheinCopy) -> CheinCopy {
        let sentence = message?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !sentence.isEmpty else { return own }
        let chinese: Bool = sentence.unicodeScalars.contains { scalar in
            (0x3400...0x4DBF).contains(scalar.value) || (0x4E00...0x9FFF).contains(scalar.value)
        }
        return CheinCopy(zh: sentence, en: chinese ? own.en : sentence)
    }
}
