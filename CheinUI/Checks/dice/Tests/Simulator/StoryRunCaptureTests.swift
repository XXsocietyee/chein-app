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
        try await capturePages(prefix: "A0", pages: StoryCapturePlan.main)
    }

    @MainActor
    func testReaderDetails() async throws {
        try await capturePages(prefix: "A10") { _ in StoryCapturePlan.details }
    }

    @MainActor
    private func capturePages(prefix: String, pages: (Look) -> [String]) async throws {
        continueAfterFailure = true
        await StoryCaptureSource.checkCommonAssets()
        let samples = try? Samples.resourceURL.flatMap { url in
            try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        }
        for look in Look.allCases {
            let ids = pages(look)
            // Build the full-resolution desk, cover and seal while the other pages are on screen.
            // The actual view starts its display link only when mounted.
            let passport = ids.contains("passport") ? preparePassport(look, samples: samples ?? [:]) : nil
            for id in ids {
                try Task.checkCancellation()
                let plan = StoryCapturePlan(look: look, id: id)
                let name = "\(prefix)-\(look.rawValue)-\(id)"
                do {
                    guard let pictures = await StoryCaptureSource.pictures(for: plan, name: name) else { continue }
                    var shown = !plan.needsQuestion
                    let view: AnyView
                    if id == "passport" {
                        let show = try XCTUnwrap(passport, "\(name) could not prepare passport from samples.json / \(plan.sample)")
                        view = AnyView(SRPassportView(capturing: show))
                    } else {
                        let run = try XCTUnwrap(plan.run(from: samples ?? [:]), "\(name) missing samples.json / \(plan.sample)")
                        let source = StoryCaptureSource(id == "ending-tail" ? "story-whole-end" : id, run: run, pictures: pictures)
                        view = await source.screen(id, look: look, run: run) { shown = true }
                    }
                    try await capturePage(view, id: id, name: name) { shown }
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    XCTFail("\(name): \(error)")
                }
            }
        }
    }

    @MainActor
    private func capturePage(_ view: AnyView, id: String, name: String, mounted: () -> Bool) async throws {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        let previous = scene?.windows.first(where: \.isKeyWindow)
        // Use a fresh window so a scene-less xctest also delivers appearance to each new root.
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: UIScreen.main.bounds)
        let controller = UIHostingController(rootView: view.id(name).environment(\.scenePhase, .active))
        defer {
            if scene == nil { controller.beginAppearanceTransition(false, animated: false) }
            window.isHidden = true
            if scene == nil { controller.endAppearanceTransition() }
            window.rootViewController = nil
            previous?.makeKey()
        }
        window.rootViewController = controller
        controller.loadViewIfNeeded()
        if scene == nil { controller.beginAppearanceTransition(true, animated: false) }
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()
        if scene == nil { controller.endAppearanceTransition() }
        let delay = id == "passport" ? 12 : ["dice-ready", "station"].contains(id) ? 7 : 4
        try await Task.sleep(for: .seconds(delay))
        if id == "ending-tail" {
            let scroll = try XCTUnwrap(endingScroll(in: controller.view), name)
            let last = scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom
            scroll.setContentOffset(CGPoint(x: 0, y: last), animated: false)
            try await Task.sleep(for: .seconds(1))
        }
        let image = try await settledCapture(controller.view, name: name, mounted: mounted)
        XCTAssertTrue(hasContent(image), "Empty capture: \(name)")
        let attachment = XCTAttachment(data: try XCTUnwrap(image.pngData(), name), uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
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
    private func settledCapture(_ view: UIView, name: String, mounted: () -> Bool) async throws -> UIImage {
        let deadline = ContinuousClock.now + .seconds(12)
        while true {
            view.layoutIfNeeded()
            CATransaction.flush()
            var frames: [UIImageView] = []
            var passport = false, ground = false, die = false
            // CALayer.render omits CAMetalLayer. Insert rendered frames at their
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
            let image: UIImage
            do {
                defer { frames.forEach { $0.removeFromSuperview() } }
                image = try capture(view, name: name, local: !frames.isEmpty)
            }
            let ready = (!name.hasSuffix("-passport") || passport)
                && (!name.hasSuffix("-dice-ready") || (die && ground))
                && (!name.hasSuffix("-pet") || ground)
            if ready && mounted() && hasContent(image) { return image }
            if ContinuousClock.now >= deadline {
                if !mounted() { XCTFail("Question did not appear: \(name)") }
                if !ready { XCTFail("Missing Metal frame: \(name), passport \(passport), ground \(ground), die \(die)") }
                return image
            }
            try await Task.sleep(for: .milliseconds(350))
        }
    }

    @MainActor
    private func metalFrame(_ surface: MTKView) -> UIImageView? {
        if let passport = surface as? SRPassportSurface {
            guard let texture = passport.captureTexture(), let queue = SRPassportKit.shared?.queue else { return nil }
            return readFrame(texture, queue: queue)
        }
        let commandQueue: MTLCommandQueue?
        if surface is SRGroundSurface { commandQueue = SRGroundKit.shared?.queue }
        else { commandQueue = (surface.delegate as? SRDieRenderer)?.captureQueue }
        guard let queue = commandQueue, !surface.bounds.isEmpty else { return nil }
        if surface.framebufferOnly { surface.framebufferOnly = false; surface.releaseDrawables() }
        // Keep the drawable for this draw call. MTKView.draw() releases it on return.
        guard let drawable = surface.currentDrawable else { return nil }
        defer { surface.releaseDrawables() }
        if let die = surface.delegate as? SRDieRenderer { die.draw(in: surface) }
        else { surface.draw(surface.bounds) }
        return readFrame(drawable.texture, queue: queue)
    }

    @MainActor
    private func readFrame(_ texture: MTLTexture, queue: MTLCommandQueue) -> UIImageView? {
        let width = texture.width, height = texture.height
        let stride = (width * 4 + 255) & ~255
        guard !texture.isFramebufferOnly, texture.pixelFormat == .bgra8Unorm,
              let bytes = queue.device.makeBuffer(length: stride * height, options: .storageModeShared)
        else { return nil }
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
    private func preparePassport(_ look: Look, samples: [String: Any]) -> SRPassportShow? {
        guard let run = try? StoryCapturePlan(look: look, id: "passport").run(from: samples) else { return nil }
        let ending = StorySample.perfect(.peng)
        var page = StoryRunPage(title: StorySample.title, chapters: [], ending: ending,
                                isFinished: true, run: run.sessionId)
        page.routeStops = StorySample.everyStop.map {
            SRRouteStop(id: $0.id, name: $0.name, latitude: nil, longitude: nil, isDone: true, hasRoll: false)
        }
        guard let book = SRPassportContent.completed(run: run, page: page, ending: ending) else { return nil }
        let show = SRPassportShow(content: book, look: look)
        show.isStill = UIAccessibility.isReduceMotionEnabled
        show.appear(size: UIScreen.main.bounds.size, scale: UIScreen.main.scale)
        return show
    }
}
#endif
