#if DEBUG && targetEnvironment(simulator) && canImport(UIKit)
import MetalKit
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
        try await capturePages(prefix: "A0") { look in
            let choice = look.choiceStyle == .dot ? "q-choice-dot" : "q-choice"
            return ["story-open", choice, "dice-ready", "story-whole-end", "passport"]
        }
    }

    @MainActor
    func testReaderDetails() async throws {
        try await capturePages(prefix: "A10") { _ in
            ["station", "q-image", "q-spell", "q-order", "q-match", "q-sorting", "q-story",
             "pet", "pickup", "bag", "chapters", "plain-story", "plain-choice", "ending-tail"]
        }
    }

    @MainActor
    private func capturePages(prefix: String, pages: (Look) -> [String]) async throws {
        let pictures = try await StoryCaptureSource.pictures()
        defer { for url in pictures { URLCache.shared.removeCachedResponse(for: URLRequest(url: url)) } }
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
            for id in pages(look) {
                let view = try await screen(id, look: look, pictures: pictures)
                let name = "\(prefix)-\(look.rawValue)-\(id)"
                let controller = UIHostingController(rootView: view.id(name))
                window.rootViewController = controller
                window.makeKeyAndVisible()
                // A scene-less test window does not reliably deliver appearance events.
                // QZQuestionScreen builds its model in onAppear.
                if scene == nil { controller.beginAppearanceTransition(true, animated: false) }
                window.layoutIfNeeded()
                controller.view.layoutIfNeeded()
                if scene == nil { controller.endAppearanceTransition() }
                let delay = id == "passport" ? 12 : ["dice-ready", "station"].contains(id) ? 7 : 4
                try await Task.sleep(for: .seconds(delay))
                if id == "ending-tail" {
                    let scroll = try XCTUnwrap(endingScroll(in: controller.view))
                    let last = scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom
                    scroll.setContentOffset(CGPoint(x: 0, y: last), animated: false)
                    try await Task.sleep(for: .seconds(1))
                }
                let image = try await settledCapture(controller.view, name: name)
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
    private func endingScroll(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView, scroll.contentSize.height > scroll.bounds.height { return scroll }
        for child in view.subviews {
            if let scroll = endingScroll(in: child) { return scroll }
        }
        return nil
    }

    @MainActor
    private func surfaces(in view: UIView) -> [MTKView] {
        guard !view.isHidden, view.alpha > 0 else { return [] }
        if let surface = view as? MTKView { return [surface] }
        return view.subviews.flatMap { surfaces(in: $0) }
    }

    @MainActor
    private func settledCapture(_ view: UIView, name: String) async throws -> UIImage {
        let deadline = ContinuousClock.now + .seconds(12)
        while true {
            view.layoutIfNeeded()
            CATransaction.flush()
            var frames: [UIImageView] = []
            var passport = false, ground = false, die = false
            // CALayer.render omits CAMetalLayer. Read only the live drawables, at their
            // original depth and transform, including the translucent dice over the ground.
            for surface in surfaces(in: view) {
                guard let frame = metalFrame(surface), let parent = surface.superview else { continue }
                frame.bounds = surface.bounds
                frame.center = surface.center
                frame.transform = surface.transform
                frame.alpha = surface.alpha
                parent.insertSubview(frame, aboveSubview: surface)
                frames.append(frame)
                if surface is SRPassportSurface { passport = true }
                if surface is SRGroundSurface { ground = true }
                if surface.delegate is SRDieRenderer { die = true }
            }
            let image = try capture(view, name: name, local: !frames.isEmpty)
            frames.forEach { $0.removeFromSuperview() }
            let ready = (!name.hasSuffix("-passport") || passport)
                && (!name.hasSuffix("-dice-ready") || (die && ground))
                && (!name.hasSuffix("-pet") || ground)
            if ready && hasContent(image) { return image }
            if ContinuousClock.now >= deadline {
                if !ready { XCTFail("Missing Metal frame: \(name), passport \(passport), ground \(ground), die \(die)") }
                return image
            }
            try await Task.sleep(for: .milliseconds(350))
        }
    }

    @MainActor
    private func metalFrame(_ surface: MTKView) -> UIImageView? {
        let commandQueue: MTLCommandQueue?
        if surface is SRPassportSurface { commandQueue = SRPassportKit.shared?.queue }
        else if surface is SRGroundSurface { commandQueue = SRGroundKit.shared?.queue }
        else { commandQueue = (surface.delegate as? SRDieRenderer)?.captureQueue }
        guard let queue = commandQueue, !surface.bounds.isEmpty else { return nil }
        if surface.framebufferOnly { surface.framebufferOnly = false; surface.releaseDrawables() }
        // Keep the drawable for this draw call. MTKView.draw() releases it on return.
        guard let drawable = surface.currentDrawable else { return nil }
        defer { surface.releaseDrawables() }
        let texture = drawable.texture
        let width = texture.width, height = texture.height
        let stride = (width * 4 + 255) & ~255
        guard !texture.isFramebufferOnly, texture.pixelFormat == .bgra8Unorm,
              let bytes = queue.device.makeBuffer(length: stride * height, options: .storageModeShared)
        else { return nil }
        if let die = surface.delegate as? SRDieRenderer { die.draw(in: surface) }
        else { surface.draw(surface.bounds) }
        // Queue the read behind the renderer on the same Metal command queue.
        guard let copy = queue.makeCommandBuffer(), let blit = copy.makeBlitCommandEncoder() else { return nil }
        blit.copy(from: texture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                  sourceSize: MTLSize(width: width, height: height, depth: 1), to: bytes,
                  destinationOffset: 0, destinationBytesPerRow: stride, destinationBytesPerImage: stride * height)
        blit.endEncoding()
        copy.commit()
        copy.waitUntilCompleted()
        guard copy.status == .completed,
              let provider = CGDataProvider(data: Data(bytes: bytes.contents(), count: stride * height) as CFData),
              let cg = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                               bytesPerRow: stride, space: CGColorSpaceCreateDeviceRGB(),
                               bitmapInfo: CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)),
                               provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        let image = UIImage(cgImage: cg)
        return hasContent(image) ? UIImageView(image: image) : nil
    }

    @MainActor
    private func capture(_ view: UIView, name: String, local: Bool) throws -> UIImage {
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
        if !local {
            var complete = false
            let image = renderer.image { _ in
                complete = view.drawHierarchy(in: bounds, afterScreenUpdates: view.window?.windowScene?.activationState == .foregroundActive)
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
    private func screen(_ id: String, look: Look, pictures: [URL]) async throws -> AnyView {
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
        let sample = id == "ending-tail" ? "story-whole-end" : id
        let run = Samples.run(sample == "dice-ready" ? "还没掷开局" : sample == "story-whole-end" ? "圆满" : "走故事")
        let source = StoryCaptureSource(sample, run: run, pictures: pictures)
        return await source.screen(id, look: look, run: run)
    }
}
#endif
