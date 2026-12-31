struct Fixture: Decodable {
    struct Row: Decodable { let text: String; let radius: Double; let station: Int }
    struct Roll: Decodable { let rollMode: String; let dc: Int; let modifier: Int }
    let rolls: [Roll]
    let layouts: [Int]
    let replies: [String]
    let rows: [Row]
}

let input = try JSONDecoder().decode(Fixture.self, from: Data(base64Encoded: fixture)!)
precondition(L18StoryEditing.afterSave(saved: false, cloud: false, edited: false) == .retry)
precondition(L18StoryEditing.afterSave(saved: true, cloud: false, edited: false) == .needsConnection)
precondition(L18StoryEditing.afterSave(saved: true, cloud: true, edited: false) == .synced)
precondition(L18StoryEditing.afterSave(saved: true, cloud: true, edited: true) == .changed)
precondition(L18StoryEditing.afterSave(saved: true, cloud: false, edited: true) == .changed)
let ids = (1...6).map(String.init)
precondition(L18StoryEditing.selecting("7", in: ids) == ids)
precondition(L18StoryEditing.selecting("8", in: ids + ["7"]) == ids + ["7"])
precondition(L18StoryEditing.selecting("1", in: ids) == Array(ids.dropFirst()))
precondition(L18StoryEditing.station("s1") == 1)
precondition(L18StoryEditing.station("s0") == nil)
precondition(L18StoryEditing.station("n-1") == nil)
precondition(L18StoryEditing.owner(node: 2, chapter: 1, stations: [[1], [2]], chapters: [1, 2]) == 1)
precondition(L18StoryEditing.owner(node: nil, chapter: 2, stations: [[], []], chapters: [1, 2]) == 1)
precondition(L18StoryEditing.owner(node: nil, chapter: nil, stations: [[], []], chapters: [1, 2]) == 0)
var voice = L18StoryBeat(id: "b_test")
voice.attach(to: 1, latitude: .zero, longitude: .zero)
precondition(voice.phase == "enroute" && voice.lat != nil && voice.lng != nil)
voice.attach(to: 2, latitude: .zero, longitude: nil)
precondition(voice.nodeId == 2 && voice.lat == nil && voice.lng == nil)
voice.audioUrl = "media-asset:1"
voice.aiVoice = true
voice.edit(text: "一", speakerID: "c_123456")
precondition(voice.audioUrl.isEmpty && voice.aiVoice == nil)
voice.audioUrl = "media-asset:2"
voice.aiVoice = false
voice.edit(text: "二", speakerID: "")
precondition(voice.audioUrl == "media-asset:2" && voice.aiVoice == false)
let archive = try JSONEncoder().encode(voice)
let restored = try JSONDecoder().decode(L18StoryBeat.self, from: archive)
precondition(voice == restored)
let blocks = ["text", "gallery", "node", "text", "branch", "text"]
precondition(L18StoryEditing.visibleCount(blocks, through: -1) == 3)
precondition(L18StoryEditing.visibleCount(blocks, through: 2) == 5)
precondition(L18StoryEditing.visibleCount(blocks, through: 4) == 6)
let issues = input.rows.map { row -> [String] in
    var beat = L18StoryBeat(id: "b_test")
    beat.text = row.text
    beat.radiusM = row.radius
    beat.nodeId = row.station
    return beat.issues.map(\.rawValue)
}
let rolls = input.rolls.compactMap { value -> L18StoryEditing.Roll? in
    precondition(L18StoryEditing.previewRoll(mode: value.rollMode, modifier: value.modifier, dc: value.dc, confirmed: false) == nil)
    return L18StoryEditing.previewRoll(mode: value.rollMode, modifier: value.modifier, dc: value.dc, confirmed: true)
}
let output: [String: Any] = [
    "rolls": try JSONSerialization.jsonObject(with: JSONEncoder().encode(rolls)),
    "castLimit": L18StoryEditing.maxCast,
    "layouts": input.layouts.map(L18StoryEditing.layout),
    "replies": L18StoryEditing.replies(input.replies),
    "issues": issues,
    "max": L18StoryEditing.maxVoices,
    "colors": L18StoryEditing.colors
]
print(String(decoding: try JSONSerialization.data(withJSONObject: output), as: UTF8.self))
