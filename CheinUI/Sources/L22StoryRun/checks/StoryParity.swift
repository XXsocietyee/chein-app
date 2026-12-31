import Foundation
import SRStory

struct Comparison: Decodable {
    struct Card: Decodable {
        let on: Bool, topicId: Int, point: Bool, addressHidden: Bool, required: Bool, vm: Int
        let name: String, address: String, active: Bool, pin: Bool, anywhere: Bool, title: String
    }
    struct History: Decodable { let done: Bool, held: Bool, prior: [String] }
    struct Mode: Decodable { let raw: String, value: String }
    let inputs: [Card], modes: [Mode], history: [History]
}

let cases = try JSONDecoder().decode(Comparison.self, from: FileHandle.standardInput.readDataToEndOfFile())
for row in cases.inputs {
    let active = StoryTrail.active(topic: row.topicId, carol: false)
    precondition(active == row.active)
    let n = Double(row.name.count)
    let card = StoryDestination(name: row.name, address: row.address, hidden: row.addressHidden,
                                point: row.point ? StoryGeo(latitude: n, longitude: n) : nil,
                                meters: nil, locationRequired: row.required, validationMethod: row.vm)
    precondition((active && card.pin != nil) == row.pin)
    precondition((active && card.anywhere) == row.anywhere)
    precondition((active ? card.title : row.name) == row.title)
}
for row in cases.history {
    let stop = StoryStop(id: 1, name: "", state: row.done ? .done(.none) : .open)
    var earlier = StoryChapter(id: "1", number: 1, name: "", blocks: [.init(id: "1", kind: .stop(stop))])
    earlier.readable = !row.held
    let current = StoryChapter(id: "2", number: 2, name: "", blocks: [])
    precondition(StoryTrail([earlier, current], current: current.id).prior.map(\.id) == row.prior)
}
for mode in cases.modes {
    precondition((StoryStartMode(mode.raw)?.rawValue ?? "") == mode.value)
}
print("Matched \(cases.inputs.count) cards, \(cases.history.count) chapter histories, \(cases.modes.count) start modes")
