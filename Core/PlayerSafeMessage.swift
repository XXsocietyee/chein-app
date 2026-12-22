import Foundation

/// r17 L23 / c7-P2-2: a server `msg` is shown to a player only when it reads as a sentence for people.
/// Same allowlist as the backend `UserSafeMessage.forPlayer` and the mini program `safe-user-message.js`:
/// text with Chinese characters passes; English-only infrastructure text ("Unable to connect to Redis",
/// "No value present") and technical leaks do not. Upper-snake machine codes are not prose and are not shown.
public enum PlayerSafeMessage {
    public static func display(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty, text.count <= 120 else { return nil }
        guard text.unicodeScalars.contains(where: { (0x4E00...0x9FFF).contains($0.value) }) else { return nil }
        let leaks = ["Exception", "java.", "com.chengyinhub", "SQL", "/api/", "Redis", "nested exception"]
        if leaks.contains(where: { text.localizedCaseInsensitiveContains($0) }) { return nil }
        return text
    }
}
