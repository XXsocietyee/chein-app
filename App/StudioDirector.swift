#if DEBUG
import SwiftUI

/// TEST narrative only. There is deliberately no path from this type to scene answers,
/// future scenes, team chat, NPC tools or a game-state transition.
enum StudioDirector {
    enum Role: String, CaseIterable, Sendable {
        case guide = "向导", witness = "见证人", keeper = "档案员"

        var focus: RadioNarrator.Branch? {
            switch self {
            case .guide: nil
            case .witness: .voice
            case .keeper: .repair
            }
        }
    }

    enum Preference: String, CaseIterable, Sendable {
        case adaptive = "看情况", continueFocus = "沿用方向", alternate = "换个方向"

        func selection(after previous: RadioNarrator.Branch?) -> RadioNarrator.Branch? {
            guard let previous else { return nil }
            switch self {
            case .adaptive: return nil
            case .continueFocus: return previous
            case .alternate: return previous == .voice ? .repair : .voice
            }
        }
    }

    struct Settings: Equatable, Sendable {
        var role: Role = .guide
        var raining = false
        var brief = false
    }

    struct Scope: Equatable {
        let room: UUID
        let slot: Int?
    }

    /// Ephemeral, last direction only. Never append to the save, AI prompt, telemetry or channel.
    struct Memory: Equatable {
        let scope: Scope
        let scene: Int
        let role: Role
        let focus: RadioNarrator.Branch
        let brief: Bool

        func previous(in scope: Scope, before scene: Int, as role: Role) -> RadioNarrator.Branch? {
            self.scope == scope && self.scene < scene && self.role == role ? focus : nil
        }
    }

    struct Visit {
        let scope: Scope
        let scene: Int
        let confirmed: StudioStory.Route?
        let memory: Binding<Memory?>
    }

    struct Advice: Equatable {
        let focus: RadioNarrator.Branch
        let source: String
        let text: String
    }

    // Only an unrestricted guide may compare both currently allowed directions. Give the
    // classifier fixed semantic labels, never author text, prior observations or private clues.
    static func choose(_ settings: Settings, question: String) async -> RadioNarrator.Cue? {
        guard settings.role == .guide, !Task.isCancelled else { return nil }
        return await RadioNarrator.narrate(raining: settings.raining, minutes: settings.brief ? 10 : 35,
                                             evidenceCount: 0, question: String(question.prefix(120)),
                                             direction: .init(person: "先从人的动机入手，适合短时",
                                                              evidence: "先细看物证，适合室内"))
    }

    static func advice(_ settings: Settings, person: String, evidence: String, recommending: Bool,
                       cue: RadioNarrator.Cue?, previous: RadioNarrator.Branch? = nil,
                       confirmed: StudioStory.Route? = nil, preference: Preference = .adaptive) -> Advice {
        let personal = recommending && settings.role == .guide ? preference.selection(after: previous) : nil
        let allowed = personal == nil && settings.role.focus == nil && cue?.usedModel == true ? cue : nil
        let fallback: RadioNarrator.Branch = settings.raining || !settings.brief ? .repair : .voice
        let focus = settings.role.focus ?? personal ?? allowed?.branch ?? fallback
        let text = focus == .voice ? person : evidence
        let source: String
        if personal != nil { source = "本局偏好 · " + preference.rawValue }
        else if settings.role != .guide { source = "角色限定 · 剧本对白" }
        else { source = allowed?.sourceLabel ?? "本机规则 · 剧本对白" }
        var line = settings.role.rawValue + " · "
        if settings.raining { line += "下雨了，先在室内看。" }
        if settings.brief {
            line += "十分钟，先抓重点。"
        } else {
            if settings.role == .guide, let confirmed, confirmed != .both {
                line += confirmed == .first ? "上次分岔，本局走了第一条。" : "上次分岔，本局走了第二条。"
            } else if let previous, settings.role == .guide || settings.role.focus == previous {
                line += previous == .voice ? "上回我提到了人物线。" : "上回我提到了物证线。"
            }
            line += focus == .voice ? "先想想，谁最在意这件事？" : "把眼前的物证放在一起，看看哪里对不上。"
        }
        line += recommending ? "我建议选「\(text)」。" : text
        return Advice(focus: focus, source: source, text: line)
    }
}

private struct StudioDirectorKey: EnvironmentKey {
    static let defaultValue: StudioDirector.Visit? = nil
}

extension EnvironmentValues {
    var studioDirector: StudioDirector.Visit? {
        get { self[StudioDirectorKey.self] }
        set { self[StudioDirectorKey.self] = newValue }
    }
}
#endif
