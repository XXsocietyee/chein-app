import Foundation
import SRStory

struct StationInput: Decodable {
    var height, dock, line, top, card, content, by: Double
}

let cases = try JSONDecoder().decode([StationInput].self, from: FileHandle.standardInput.readDataToEndOfFile())
precondition(!cases.isEmpty)
for c in cases {
    var page = StoryPageLayout(width: 375, height: c.height, safeTop: 0, safeBottom: 0, dock: c.dock)
    page.hud += c.line - page.line
    let offset = page.stationOffset(top: c.top, cardHeight: c.card, contentHeight: c.content)
    precondition(abs(c.by - offset) < 0.001, "\(c) -> \(offset)")
}
print("Matched \(cases.count) station placements with kit-aim.js liftPlan")
