import Foundation
import QuestifyCore

struct Reference: Decodable {
    struct Completion: Decodable {
        let kind: String
        let segment: PlayWireValue
        let complete: Bool
    }
    let completion: [Completion]
    struct Branch: Decodable {
        let state: PlayWireValue
        let proceed, choose: Bool
    }
    struct Write: Decodable {
        let kind, action: String
        let detail, payload: [String: PlayWireValue]
    }
    let components, priority: [String]
    let types: [String: String]
    let writes: [Write]
    let branches: [Branch]
}

let reference = try JSONDecoder().decode(Reference.self, from: FileHandle.standardInput.readDataToEndOfFile())
precondition(reference.priority == PlayAdvancedPackRules.priority)
let standalone = Set(DeductionKitKind.allCases.map(\.rawValue) + ["album", "hangman"])
let app = Set(PlayKitScreenKind.allCases.map(\.rawValue)).union(standalone)
precondition(Set(reference.priority).isSubset(of: app))
let routed = Set(reference.types.values).union(["objectcard", "accusation", "steps", "journey-check"])
precondition(Set(reference.components) == Set(routed.map { "playkit-" + $0 }))
for item in reference.writes {
    let body = try PlayKitActionCatalog.payload(kind: item.kind, action: item.action, detail: item.detail)
    precondition(body == item.payload, "\(item.kind) \(item.action)")
}
for item in reference.completion {
    guard let kind = PlayKitScreenKind(rawValue: item.kind) else { fatalError(item.kind) }
    precondition(PlayKitScreenProjection(kind: kind, segment: item.segment).complete == item.complete, item.kind)
}
for item in reference.branches {
    let state = try PlayAdvancedState(item.state)
    precondition(PlayAdvancedPackRules.canContinue(state) == item.proceed)
    precondition(PlayAdvancedPackRules.canChooseFeedback(state) == item.choose)
}
print("Matched \(reference.components.count) components, \(reference.priority.count) keys, \(reference.writes.count) writes, \(reference.completion.count) completion states, \(reference.branches.count) feedback states")
