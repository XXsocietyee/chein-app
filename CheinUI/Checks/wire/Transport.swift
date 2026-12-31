// The other declarations compiled with this file are from the live reader and App adapter.
let raw = #"""
{"topicId":1,"mode":1,"playable":true,"vars":{"title":"最后一件失物"},
 "castConfig":{"enabled":true,"cast":[{"id":"aa","name":"最后一件失物","clues":[{"chapterId":1,"text":"最后一件失物"}]}]},
 "nodes":[{"nodeId":11,"chapterId":1,"done":true,"doneAt":1700000000},
          {"nodeId":12,"chapterId":1,"usedHints":[],"locationRequired":false,"pickupItem":{"id":2,"name":"最后一件失物"}},
          {"nodeId":13,"chapterId":1,"usedHints":["a","a"," b "],"skipped":true},
          {"nodeId":14,"chapterId":1,"usedHints":null}],
 "chapters":[{"chapterId":1,"name":"最后一件失物",
 "corridorBeats":[{"id":"one","triggerType":"PROGRESS","nodeId":12,"phase":"approach","text":"最后一件失物"}],
 "blocks":[{"type":"node","nodeId":11},{"type":"text","content":"{title}","key":"intro"},
 {"type":"storyPickup","item":{"id":"one"}},
 {"type":"line","key":"talk","speaker":"aa","content":"{title}","replies":["{title}"]},
 {"type":"gallery","key":"pictures","layout":9,"images":[{"url":"https://example.org/a"},{"url":"https://example.org/b"}]},
 {"type":"node","nodeId":12},{"type":"storyPickup","id":"locked"},{"type":"line","key":"later","speaker":"aa","content":"{title}"}]}]}
"""#
let doc = try JSONDecoder().decode(PlayExperienceDocument.self, from: Data(raw.utf8))
let snapshot = try PlaySnapshot(scope: .topic(1), result: doc.base)
let extras = doc.extras
precondition(extras.count == 4 && extras[11]?.hintRecord == nil && extras[14]?.hintRecord == nil)
precondition(extras[12]?.hintRecord == [] && extras[13]?.hintRecord == ["a","a"," b "])
precondition(extras[11]?.doneAt == 1700000000000 && extras[12]?.locationRequired == false && extras[13]?.skipped == true)
let cases = try JSONDecoder().decode([[PlayWireValue]].self, from: FileHandle.standardInput.readDataToEndOfFile())
for row in cases {
    let time = PlayNodeExtras(raw: .object(["doneAt": row[0]])).doneAt
    precondition(time == row[1].integer.map(Int64.init), "time mismatch \(row[0])")
}

let story = doc.chapterStories[1]!
let people = StoryToolsPerson.roster(from: L19GamesLive.storyJSON(doc.castPayload["castConfig"])) { _ in nil }
precondition(people.count == 1 && people[0].clues.first?.chapterId == "1")
let prefix = ChapterStoryProjection.segments(chapter: story, snapshot: snapshot,
    variables: doc.storyVariables, includeCompletedStops: true, includePickupMarkers: true)
let entries = PlayLiveChapters.entries(prefix, story: story, cast: CastRuntimeFacts(raw: doc.castPayload),
                                      variables: doc.storyVariables, hosts: ["example.org"], carol: false)
precondition(entries.compactMap(\.station) == [11,12] && !entries.contains { $0.key == "later" })
precondition(extras[12]?.roadPickup["id"].integer == 2)
precondition(entries.flatMap(\.pickupIDs) == ["one"])
let projected = L19ChapterFlow.blocks(chapter: "1", entries: entries, fallback: [], cover: nil, station: { _ in [] })
precondition(projected.flatMap(\.pickupIDs) == ["one"])
precondition(projected.first?.events.count == 1 && projected.last?.events.count == 1)
let events = entries.compactMap(\.event)
guard events.count == 2, case .line(let line) = events[0], case .album(let album) = events[1] else { fatalError() }
precondition(line.precedingLine == "最后一件失物" && line.replies == [line.text])
precondition(album.isGrid && album.images.count == 2)
let silent = PlayLiveChapters.entries(prefix, story: story, cast: CastRuntimeFacts(raw: doc.castPayload),
                                     variables: doc.storyVariables, hosts: [], carol: true)
precondition(silent.compactMap(\.event).isEmpty)
var engine = CorridorVoiceEngine(beats: doc.walkingBeats)
var fix = CorridorFix(latitude: nil, longitude: nil, progress: 1, now: 1, targetNodeID: "12", busy: true)
precondition(engine.update(fix) == nil && engine.pending == "one")
fix.busy = false
fix.now = 2
precondition(engine.update(fix)?.text == line.text && engine.update(fix) == nil)
var restored = CorridorVoiceEngine(beats: doc.walkingBeats, fired: engine.firedIDs)
precondition(restored.update(fix) == nil)
for variant in [#""multi":true"#, #""table":{"rows":[1]}"#] {
    for second in ["a","b"] {
        let qa = #"{"qa":{"mode":"PICK","enabled":true,\#(variant),"options":[{"id":"a"},{"id":"\#(second)"}]}}"#
        let config = try JSONDecoder().decode(PlayJSONValue.self, from: Data(qa.utf8))
        precondition(PlayQuestionKit.name(config: config) == (second == "a" ? nil : "qa"))
    }
}
print("PASS live App and Core adapters, \(cases.count) timestamps, cast, authorized prefix, album, walking voice and PICK")
