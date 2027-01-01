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
for fixture in oracle["projections"].array! {
    let bytes = try JSONEncoder().encode(fixture["config"])
    let builder = L18Rehearsal(try JSONDecoder().decode([String: TemplateAuthoringJSON].self, from: bytes))
    let key = builder.queue[0], kit = fixture["kit"], row = builder.segment(key)
    switch key {
    case "reaction": precondition(row["rounds"] == kit["rounds"] && row["goalMs"] == kit["goalMs"])
    case "countdown", "typeIn": precondition(row["seconds"] == kit["seconds"])
    case "stopwatch": precondition(row["targetSeconds"] == kit["targetSeconds"] && row["toleranceMs"] == kit["toleranceMs"])
    case "qa":
        let pool = try PlayQuestionLetterPool(question: row)
        precondition(pool != nil && row["letterPool"] == kit["letterPool"])
    case "sort": precondition(row["items"].array?.map { $0["id"] } == kit["items"].array?.map { $0["id"] })
    case "testimony": precondition(row["statements"] == kit["statements"])
    case "hiddenObject": precondition(row["targets"] == kit["targets"] && row["hotspots"] == .null)
    default: preconditionFailure()
    }
}
for test in oracle["typed"].array! {
    precondition(L18Rehearsal.typed(test["text"].text!, in: test["kit"], elapsedMS: test["elapsed"].integer!) == test["passed"].bool)
}
for test in oracle["tiers"].array! { precondition(L18Rehearsal.target(test["tier"].text) == test["dc"].integer) }
var road = StoryRoadPickup()
let partRequest = RunRequest.send(.takePart(stop: 1, part: "key"), RunScope(topicId: "1"))
precondition(partRequest.path == oracle["take"]["path"].text)
precondition(partRequest.form["stop"] == oracle["take"]["form"]["stop"].integer.map(String.init))
for fix in oracle["walk"].array! {
    road.walk.advance(stop: fix["stop"].integer, meters: fix["meters"].integer)
    precondition(road.walk.available == fix["ready"].bool)
}
let local = StoryRoadPickup.Item(id: "1", name: "最后一件失物")!
for test in oracle["steps"].array! {
    let event = test["event"]
    var delta = 0
    if event["type"].text == "dig" { road.dig(local, excluding: []) }
    else if road.tap(event["id"].text!, source: local, excluding: []) != nil { delta = 1 }
    precondition((road.carrying != nil) == test["carrying"].bool && road.finds.count == test["count"].integer && delta == test["badge"].integer)
}
print("PASS author preview priority, \(oracle["queues"].array!.count) templates, typed deadlines, journey tiers and road pickups")
