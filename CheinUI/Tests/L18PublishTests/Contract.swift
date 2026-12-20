import Testing
import Foundation
@testable import L18Publish

@Test func selectedStopKeepsExactPlaceAndMemberTemplateThroughDraft() throws {
    let place = try #require(L18PublishPlace(name: "A", address: "B", latitude: 31.245678, longitude: 121.512345))
    let selected = L18TopicTemplate(id: 72, scope: UUID(), title: "A", detail: "", minutes: nil, players: "")
    var stop = L18TopicStop(name: "C", address: "B", about: "", minutes: 12, selectedPlace: place, selectedTemplate: selected)
    #expect(stop.confirmedPlace == place)
    #expect(stop.selectedTemplate == selected)
    stop.address = "another place"
    #expect(stop.confirmedPlace == nil)
    #expect(L18TopicStop(name: "A", address: "B", about: "", minutes: 12).selectedTemplate == nil)
    #expect(L18PublishPlace(name: "A", address: "B", latitude: 0, longitude: 121.5) == nil)
    #expect(L18PublishPlace(name: "A", address: "B", latitude: 31.2, longitude: .nan) == nil)
}

enum L18PublishContract {
    static let ids = [
        "publish-template",
        "template-editor",
        "publish-activity",
        "publish-topic",
        "project-edit",
        "publish-map",
        "topic-pricing",
        "topic-pricing-partner",
        "topic-merchant-info",
        "topic-merchant-apply",
        "game-import"
    ]
}

@Test func listsEveryAssignedPageInOrder() {
    #expect(L18Publish.pages.map(\.id) == L18PublishContract.ids)
}

@Test func everyPageDeclaresStates() {
    #expect(L18Publish.pages.count == L18PublishContract.ids.count)
    for page in L18Publish.pages {
        #expect(page.states.isEmpty == false)
        #expect(page.title.isEmpty == false)
    }
}

@Test func stopTapUsesThePrototypeMovementThreshold() {
    #expect(L18TopicEdDnD.hold == 0.35)
    #expect(!L18TopicEdDnD.exceededTapSlop(dx: -8, dy: 8))
    #expect(L18TopicEdDnD.exceededTapSlop(dx: 8.1, dy: 0))
    #expect(L18TopicEdDnD.exceededTapSlop(dx: 0, dy: -8.1))
}
