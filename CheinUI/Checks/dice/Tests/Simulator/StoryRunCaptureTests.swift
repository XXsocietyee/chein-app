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
                let name = "A0-\(look.rawValue)-\(id)"
                let image = try capture(controller.view, name: name)
                XCTAssertTrue(hasContent(image), "Empty capture: \(name)")
                let attachment = XCTAttachment(data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
                attachment.name = name
                attachment.lifetime = .keepAlways
                add(attachment)
                window.rootViewController = nil
            }
        }
    }

    @MainActor
    private func capture(_ view: UIView, name: String) throws -> UIImage {
        view.layoutIfNeeded()
        let bounds = view.bounds
        XCTAssertGreaterThan(bounds.width, 0, name)
        XCTAssertGreaterThan(bounds.height, 0, name)
        guard !bounds.isEmpty else { throw CaptureError.emptyBounds }

        let format = UIGraphicsImageRendererFormat()
        format.scale = max(1, min(2, view.traitCollection.displayScale))
        format.preferredRange = .standard
        let renderer = UIGraphicsImageRenderer(bounds: bounds, format: format)
        // A standalone SwiftPM test can have a window without a render server scene.
        // Use the settled hierarchy when available, otherwise draw the same live layers locally.
        if view.window?.windowScene?.activationState == .foregroundActive {
            var complete = false
            let image = renderer.image { _ in
                complete = view.drawHierarchy(in: bounds, afterScreenUpdates: false)
            }
            if complete && hasContent(image) { return image }
        }
        return renderer.image { context in view.layer.render(in: context.cgContext) }
    }

    private enum CaptureError: Error { case emptyBounds }

    // Check the interior so a border around an empty window cannot pass the assertion.
    private func hasContent(_ image: UIImage) -> Bool {
        guard let cg = image.cgImage,
              let sample = cg.cropping(to: CGRect(x: 0, y: 0, width: cg.width, height: cg.height)
                .insetBy(dx: CGFloat(cg.width) * 0.05, dy: CGFloat(cg.height) * 0.05)),
              let context = CGContext(data: nil, width: 96, height: 192, bitsPerComponent: 8,
                                      bytesPerRow: 96, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let data = context.data else { return false }
        context.draw(sample, in: CGRect(x: 0, y: 0, width: 96, height: 192))
        let pixels = UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self), count: 96 * 192)
        return CaptureContrast.hasDetail(pixels)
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
