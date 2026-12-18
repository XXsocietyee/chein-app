import Foundation

/// Generative AI in the app, from `QUESTIFY_AIGC` (Info.plist `QuestifyAIGC`). Only `YES` turns it on; China requires an
/// algorithm filing number before AIGC ships. Off hides AI creation, the AI guide, and NPC chat / synthetic voice.
/// The existing 「AI 生成」 label on published content is disclosure and stays.
public enum AIGCLaunch {
    public static var enabled: Bool { PlatformPassLaunch.isOn(Bundle.main.object(forInfoDictionaryKey: "QuestifyAIGC") as? String) }

    /// Server feature flags read as false while AIGC is off.
    public static let serverFlags: Set<String> = ["shopNpcChat", "shopNpcVoice", "shopNpcVoiceAvailable", "roamNpcChat", "merchantNpcChat"]
}
