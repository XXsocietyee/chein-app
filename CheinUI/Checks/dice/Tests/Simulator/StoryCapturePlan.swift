import Foundation
import SRCore

/// Each attachment owns only the resources its page uses.
struct StoryCapturePlan {
    #if DEBUG && targetEnvironment(simulator) && canImport(UIKit)
    static var testBundle: Bundle { .module }
    #endif

    let look: Look
    let id: String

    static func main(_ look: Look) -> [String] {
        ["story-open", look.choiceStyle == .dot ? "q-choice-dot" : "q-choice",
         "dice-ready", "story-whole-end", "passport"]
    }

    static let details = ["station", "q-image", "q-spell", "q-order", "q-match", "q-sorting", "q-story",
                          "pet", "pickup", "bag", "chapters", "plain-story", "plain-choice", "ending-tail"]

    var needsQuestion: Bool { (id.hasPrefix("q-") && id != "q-story") || id == "plain-choice" }

    var pictures: [String] {
        switch id {
        case "story-open", "plain-story", "pickup": return ["fe-night.jpg"]
        case "q-image": return ["fe-night.jpg", "midlife-day.jpg", "city-camera.jpg"]
        default: return []
        }
    }

    var shaders: [String] {
        switch id {
        case "q-choice", "plain-choice":
            return look.choiceStyle == .dot ? [] : ["qz_choice_bamboo_" + look.rawValue]
        case "q-spell", "q-match", "q-image", "q-story":
            return ["qz_" + String(id.dropFirst(2)) + "_" + look.rawValue]
        case "q-sorting": return ["qz_sorting_draw"]
        case "q-order": return ["qz_order_sheet", "qz_order_trace", "qz_order_fuse"]
        case "story-whole-end", "ending-tail": return ["story_ink_" + look.rawValue]
        default: return []
        }
    }

    var sample: String {
        switch id {
        case "passport", "story-whole-end", "ending-tail": return "圆满"
        case "dice-ready": return "还没掷开局"
        default: return "走故事"
        }
    }

    // Samples.run is intentionally fatal on a missing sample. A capture must fail independently.
    func run(from samples: [String: Any]) throws -> RunState? {
        guard let value = samples[sample] as? [String: Any] else { return nil }
        return try JSONDecoder().decode(RunSnapshot.self, from: JSONSerialization.data(withJSONObject: value)).run
    }
}
