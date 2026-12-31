let oracle = try JSONDecoder().decode(PlayWireValue.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
precondition(oracle["priority"].array?.compactMap(\.text) == L18Rehearsal.priority)
for fixture in oracle["queues"].array! {
    let bytes = try JSONEncoder().encode(fixture["config"])
    let config = try JSONDecoder().decode([String: TemplateAuthoringJSON].self, from: bytes)
    let types = L18Rehearsal(config).queue.map { key in
        ["check": "journeycheck", "steps": "walk", "hiddenObject": "hidden"][key] ?? key.lowercased()
    }
    precondition(types == fixture["types"].array?.compactMap(\.text), "Preview mismatch for \(config.keys)")
}
for test in oracle["typed"].array! {
    precondition(L18Rehearsal.typed(test["text"].text!, in: test["kit"], elapsedMS: test["elapsed"].integer!) == test["passed"].bool)
}
for test in oracle["tiers"].array! { precondition(L18Rehearsal.target(test["tier"].text) == test["dc"].integer) }
var road = StoryRoadPickup()
let local = StoryRoadPickup.Item(id: "1", name: "最后一件失物")!
for test in oracle["steps"].array! {
    let event = test["event"]
    var delta = 0
    if event["type"].text == "dig" { road.dig(local, excluding: []) }
    else if road.tap(event["id"].text!, source: local, excluding: []) != nil { delta = 1 }
    precondition((road.carrying != nil) == test["carrying"].bool && road.finds.count == test["count"].integer && delta == test["badge"].integer)
}
print("PASS author preview priority, \(oracle["queues"].array!.count) templates, typed deadlines, journey tiers and road pickups")
