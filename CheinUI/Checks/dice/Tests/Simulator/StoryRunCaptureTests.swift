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
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first
        for look in Look.allCases {
            let choice = look.choiceStyle == .dot ? "q-choice-dot" : "q-choice"
            // Lay out the real passport in a hidden window while the other pages run.
            // Its textures load asynchronously from SRPassportSurface.layoutSubviews.
            let book = try prepare("passport", look: look, scene: scene)
            defer { book.window.rootViewController = nil }
            for id in ["story-open", choice, "dice-ready", "story-whole-end", "passport"] {
                let page = try (id == "passport" ? book : prepare(id, look: look, scene: scene))
                try await capturePage(page, isPassport: id == "passport")
            }
        }
    }

    private struct Page {
        let name: String
        let window: UIWindow
        let controller: UIViewController
    }

    @MainActor
    private func prepare(_ id: String, look: Look, scene: UIWindowScene?) throws -> Page {
        let name = "A0-\(look.rawValue)-\(id)"
        let view = try screen(id, look: look)
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: UIScreen.main.bounds)
        let controller = UIHostingController(rootView: view.id(name).environment(\.scenePhase, .active))
        window.rootViewController = controller
        controller.loadViewIfNeeded()
        controller.view.frame = window.bounds
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()
        if let surface = passport(in: controller.view) { surface.framebufferOnly = false }
        return Page(name: name, window: window, controller: controller)
    }

    @MainActor
    private func capturePage(_ page: Page, isPassport: Bool) async throws {
        let window = page.window, controller = page.controller, name = page.name
        let scene = window.windowScene
        let previous = scene?.windows.first(where: \.isKeyWindow)
        // A scene-less SwiftPM window needs explicit, balanced appearance events.
        // QZQuestionScreen creates its model when it first appears.
        if scene == nil { controller.beginAppearanceTransition(true, animated: false) }
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        controller.view.layoutIfNeeded()
        if scene == nil { controller.endAppearanceTransition() }
        defer {
            if scene == nil { controller.beginAppearanceTransition(false, animated: false) }
            window.isHidden = true
            if scene == nil { controller.endAppearanceTransition() }
            window.rootViewController = nil
            previous?.makeKey()
        }
        try await Task.sleep(for: .seconds(isPassport ? 12 : 4))
        let image = try await settledCapture(controller.view, name: name, isPassport: isPassport)
        XCTAssertTrue(hasContent(image), "Empty capture: \(name)")
        let attachment = XCTAttachment(data: try XCTUnwrap(image.pngData(), name), uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func passport(in view: UIView) -> SRPassportSurface? {
        if let surface = view as? SRPassportSurface { return surface }
        for child in view.subviews {
            if let surface = passport(in: child) { return surface }
        }
        return nil
    }

    @MainActor
    private func settledCapture(_ view: UIView, name: String, isPassport: Bool) async throws -> UIImage {
        let deadline = ContinuousClock.now + .seconds(12)
        while true {
            view.layoutIfNeeded()
            CATransaction.flush()
            let surface = passport(in: view)
            let frame = surface.flatMap { metalFrame($0) }
            // CALayer.render omits CAMetalLayer. Insert only its own pixels at the
            // same depth so the real heading and return button remain above it.
            if let surface, let frame, let parent = surface.superview {
                frame.bounds = surface.bounds
                frame.center = surface.center
                frame.transform = surface.transform
                frame.alpha = surface.alpha
                parent.insertSubview(frame, aboveSubview: surface)
            }
            let ready = frame?.superview != nil || (!isPassport && surface == nil)
            let image: UIImage
            do {
                defer { frame?.removeFromSuperview() }
                image = try capture(view, name: name, local: surface != nil)
            }
            if ready && hasContent(image) { return image }
            if ContinuousClock.now >= deadline {
                if !ready { XCTFail("Missing Metal frame: \(name)") }
                return image  // attach the failure for diagnosis too
            }
            try await Task.sleep(for: .milliseconds(350))
        }
    }

    @MainActor
    private func metalFrame(_ surface: SRPassportSurface) -> UIImageView? {
        guard let kit = SRPassportKit.shared, !surface.bounds.isEmpty else { return nil }
        if surface.framebufferOnly { surface.framebufferOnly = false; surface.releaseDrawables() }
        // Keep the drawable for this draw call. MTKView.draw() releases it on return.
        guard let drawable = surface.currentDrawable else { return nil }
        defer { surface.releaseDrawables() }
        let texture = drawable.texture
        let width = texture.width, height = texture.height
        let stride = (width * 4 + 255) & ~255
        guard !texture.isFramebufferOnly, texture.pixelFormat == .bgra8Unorm,
              let bytes = kit.device.makeBuffer(length: stride * height, options: .storageModeShared)
        else { return nil }
        surface.draw(surface.bounds)
        // Queue the read behind the renderer on the same Metal command queue.
        guard let copy = kit.queue.makeCommandBuffer(), let blit = copy.makeBlitCommandEncoder() else { return nil }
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
