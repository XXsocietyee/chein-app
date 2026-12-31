#if DEBUG && targetEnvironment(simulator) && canImport(UIKit)
import SRCore
import SRSamples
import SRStory
import SwiftUI
import UIKit
import XCTest
@testable import L22StoryRun

/// The hosted CheinUI test job uploads the xcresult with these attachments.
final class StoryRunCaptureTests: XCTestCase {
    @MainActor
    func testStoryRunScreens() async throws {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        let previous = scene?.windows.first(where: \.isKeyWindow)
        // SwiftPM 在模拟器的 xctest 进程中可能没有宿主场景。
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: UIScreen.main.bounds)
        defer {
            window.isHidden = true
            window.rootViewController = nil
            previous?.makeKey()
        }
        for look in Look.allCases {
            let choice = look.choiceStyle == .dot ? "q-choice-dot" : "q-choice"
            for id in ["story-open", choice, "dice-ready", "story-whole-end", "passport"] {
                let view = try screen(id, look: look)
                let controller = UIHostingController(rootView: view)
                window.rootViewController = controller
                window.makeKeyAndVisible()
                controller.view.layoutIfNeeded()
                try await Task.sleep(for: .seconds(id == "passport" ? 12 : 4))
                let bounds = window.bounds
                XCTAssertGreaterThan(bounds.width, 0)
                let image = UIGraphicsImageRenderer(bounds: bounds).image { _ in
                    XCTAssertTrue(window.drawHierarchy(in: bounds, afterScreenUpdates: true))
                }
                let attachment = XCTAttachment(image: image)
                attachment.name = "A0-\(look.rawValue)-\(id)"
                attachment.lifetime = .keepAlways
                add(attachment)
                window.rootViewController = nil
            }
        }
    }

    @MainActor
    private func screen(_ id: String, look: Look) throws -> AnyView {
        if id == "passport" {
            let run = Samples.run("圆满")
            let ending = StorySample.perfect(.peng)
            var page = StoryRunPage(title: StorySample.title, chapters: [], ending: ending,
                                    isFinished: true, run: run.sessionId)
            page.routeStops = StorySample.everyStop.map {
                SRRouteStop(id: $0.id, name: $0.name, latitude: nil, longitude: nil, isDone: true, hasRoll: false)
            }
            let book = try XCTUnwrap(SRPassportContent.completed(run: run, page: page, ending: ending))
            return AnyView(SRPassportView(content: book, look: look, onDone: {}))
        }
        let shot = try XCTUnwrap(StoryRunShot.all.first { $0.id == id && $0.looks.contains(look) })
        let run = Samples.run(shot.sample)
        let context = PartContext(look: look, palette: .standard, pet: .peng, run: run, reducedMotion: false, send: { _ in })
        return try XCTUnwrap(StoryRunGallery.part(shot, context))
    }
}
#endif
