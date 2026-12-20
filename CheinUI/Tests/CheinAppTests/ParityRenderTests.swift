#if canImport(UIKit)
import SwiftUI
import UIKit
import XCTest
@testable import CheinApp
import CheinRoute

/// handoff/NATIVE-HTML-PARITY-1220.md gate: renders a page of the preview app at the reference size (402 × 874 pt, @2x)
/// and attaches the PNG to the result bundle, for the side-by-side with handoff/parity-ref-1220/<page>.png.
@MainActor final class ParityRenderTests: XCTestCase {
    func testRenderHome() throws {
        try render(page: "home", name: "home")
    }

    func testRenderClubDetail() throws {
        try render(page: "club-detail", name: "club-detail")
    }

    private func render(page: String, name: String) throws {
        let owns = CheinRoute.owns
        let resolver = CheinRoute.resolver
        defer {
            CheinRoute.owns = owns
            CheinRoute.resolver = resolver
        }
        let bounds = CGRect(x: 0, y: 0, width: 402, height: 874)
        let window: UIWindow
        if let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first {
            window = UIWindow(windowScene: scene)
        } else {
            window = UIWindow(frame: bounds)
        }
        window.frame = bounds
        window.overrideUserInterfaceStyle = .dark
        window.rootViewController = UIHostingController(rootView: CheinAppRoot(previewPage: page))
        window.makeKeyAndVisible()
        for _ in 0..<30 {
            window.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(bounds: bounds, format: format).image { context in
            window.layer.render(in: context.cgContext)
        }
        window.isHidden = true
        let attachment = XCTAttachment(image: image)
        attachment.name = "parity-" + name
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertEqual(image.size, bounds.size)
    }
}
#endif
