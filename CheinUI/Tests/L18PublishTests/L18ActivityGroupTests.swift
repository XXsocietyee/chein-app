import Foundation
import Testing
@testable import L18Publish

/// publish-activity / publish-map (group activity): rules a mistake would break without a sign.

/// The live map draws coordinates: the points it works out never go back into the editor's route.
@Test func theLiveMapLeavesTheEditorsRouteAsItWas() {
    let editor: [TopicEditorScreen.Chapter] = TopicEditorScreen.Chapter.route
    var placed: [TopicEditorScreen.Chapter] = editor
    placed[0].nodes[0].mapPoint = CGPoint(x: 0.3, y: 0.2)
    #expect(PublishMapScreen.routeToKeep(placed, editor: editor, liveMap: true) == nil)
    #expect(PublishMapScreen.routeToKeep(placed, editor: editor, liveMap: false) == placed)
    #expect(PublishMapScreen.routeToKeep(editor, editor: editor, liveMap: false) == nil)
}
