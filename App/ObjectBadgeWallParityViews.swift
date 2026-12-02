import SwiftUI
import SceneKit
import ImageIO
import UIKit

/// Mini-program badge-wall header parity: lit/total caption, play-side focus readback and
/// the play-side focus line. Reads nothing; it only summarizes the loaded wall.
struct ObjectBadgeWallParityHeader: View {
    @Environment(\.themeDomain) private var domain
    let wall: ProfileBadgeWall
    let focusBadgeCode: String?
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    private var summaryLayout: AnyLayout {
        typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: CYSpacing.md))
            : AnyLayout(HStackLayout(alignment: .center, spacing: CYSpacing.lg))
    }
    var body: some View {
        let summary = ObjectBadgeWallSummary(wall: wall)
        Section {
            if !wall.isPartial {
                // Album cover: the ring counts up unlocked / total (received rows only); the tiles keep the honest split.
                // a11y-dt r3 (sweep 7261f0bc4, a11y-badges-ax5): ViewThatFits kept the side-by-side row because the
                // summary can always wrap, so at AX5 "Unlocked" broke mid-word beside the ring. At accessibility sizes
                // the ring goes above the summary (same order, one place for the identifier).
                // G8-C: MP badge-wall wxml:15-22 — the ring alone (N · 共 M); "R11 F-12" removed the side sentence,
                // so the 已收集 / 未解锁 tiles beside it are gone too.
                summaryLayout {
                    ring(summary)
                        .accessibilityIdentifier("objects.badge.summary")
                }
                .listRowBackground(Color.clear)
            }
            // G8-C: MP badge-wall wxml:48-50, 62-65 — a partial result draws no count; the error card says it.
            // G8-C: MP badge-wall index.js:327-329 — the play-side badgeCode read-back adds no text line
            // (「已在墙上 / 还没点亮 / 不是身份卡」 only lived in the deleted wall mode).
            // The empty wall's one 去探索 is the CYEmptyState action under this header (the MP has a single CTA).
        }
    }
    private func ring(_ summary: ObjectBadgeWallSummary) -> some View {
        ZStack {
            CYAmbientGlow(color: Color(red: 0.96, green: 0.74, blue: 0.30), radius: 76, opacity: 0.28)
                .frame(width: 140, height: 140)
            CYAlbumProgressRing(value: summary.unlocked, total: summary.total, size: 84,
                                accessibilityLabel: Text(verbatim: ChannelCopy.text("已点亮 \(summary.unlocked) 枚，共 \(summary.total) 枚",  // MP badge-wall wxml:16 aria-label
                                                                                    "\(summary.unlocked) of \(summary.total) badges unlocked", locale: locale)))
        }
    }
}

/// Mini-program badge-3d showroom: loads GLB or approved badge artwork into an interactive SceneKit
/// turntable and automatically falls back to the 2D badge preview when 3D assets are unavailable.
struct ObjectBadgeThreeDEntry: ViewModifier {
    let badge: ProfileBadgeSelection
    let reader: any ProfileReading
    let expectedIdentity: ProfileReadIdentity?
    var media: (any ObjectCardImageLoading)? = nil
    @Environment(\.objectCardMedia) private var envMedia
    @State private var scope = UUID()
    private var parameters: ObjectBadgeDetailParameters? {
        switch badge {
        case .medal(let medal):
            guard ObjectBadgePresentation.style(medal: medal) == "enamel" else { return nil }
            return ObjectBadgeDetailParameters(query: ["name": medal.medalName, "style": "enamel", "rarity": "1", "img": medal.medalImage],
                                               fallbackName: "")
        case .identity(let identity):
            // MP badge-wall wxml:82 / `goBadge3d`: an unlocked identity pin opens badge-3d `style=pin&glyph=&name=&rarity=`
            // (rarity = the category track). A locked one has no 3D entry.
            // G8-C: MP wxml:85 `!sheet.iconUrl && sheet.pinId && !sheet.locked` — only a badge with a pin glyph
            // (pinIdOf needs `glyph`) can spin; a monogram badge has no 3D entry.
            guard identity.unlocked, let glyph = ObjectBadgePinGlyph.glyph(code: identity.badgeCode) else { return nil }
            let query = ["name": identity.badgeName, "style": "pin", "glyph": glyph,
                         "rarity": String(ObjectBadgePresentation.track(category: identity.category))]
            return ObjectBadgeDetailParameters(query: query, fallbackName: "")
        }
    }
    func body(content: Content) -> some View {
        content.toolbar {
            if let parameters, expectedIdentity != nil, reader.identity == expectedIdentity {
                ToolbarItem(placement: .primaryAction) {
                    NavigationLink {
                        ObjectBadgeShowroomView(parameters: parameters, expectedScope: scope,
                            currentScope: { reader.identity == expectedIdentity ? scope : UUID() }, media: media ?? envMedia)
                    } label: { Label("badgeWall.threeD.open", systemImage: "cube") }
                        .accessibilityIdentifier("objects.badge.threeD")
                }
            }
        }
    }
}

/// MP badge-wall `CODE_TO_GLYPH` / `glyphFor`: badge code → pin glyph key (badge-3d `glyph`). Unknown → nil (DEFAULT).
enum ObjectBadgePinGlyph {
    static let byCode: [String: String] = [
        "FIRST_STEP": "arrival", "TOPIC_CLEAR": "route", "ID_CITY_PROPOSAL": "proposal", "ID_FOUNDING_CIRCLE": "founding",
        "ID_JOINED_CIRCLE": "joined", "ID_GATHERING": "gathering", "ID_FOLLOWED_PATH": "followed",
        "ID_NEW_COMPANION": "companion", "ID_CITY_ALLIANCE": "alliance", "ID_CITY_LIT": "citylit", "ID_ROAM_FIRST": "roam"
    ]
    static func glyph(code: String) -> String? {
        if let glyph = byCode[code] { return glyph }
        // Official place badges (ROAM_POI_<id>) share 点亮一隅.
        if code.hasPrefix("ROAM_POI_"), code.count > 9, code.dropFirst(9).allSatisfy(\.isASCII), code.dropFirst(9).allSatisfy(\.isNumber) {
            return "citylit"
        }
        return nil
    }
}

enum ObjectBadgeShowroomMode: Equatable {
    case loading
    case threeD
    case twoDFallback
}

@MainActor enum ObjectBadgeShowroomSceneFactory {
    static func isModelAssetURL(_ raw: String) -> Bool {
        guard let components = URLComponents(string: raw),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty else { return false }
        return components.path.lowercased().hasSuffix(".glb")
    }

    static func decodeArtwork(_ data: Data) -> UIImage? {
        guard data.count <= ObjectCardMediaPolicy.maximumBytes,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? NSNumber,
              let height = properties[kCGImagePropertyPixelHeight] as? NSNumber,
              width.doubleValue > 0, height.doubleValue > 0,
              width.doubleValue * height.doubleValue <= 32_000_000,
              let image = UIImage(data: data) else { return nil }
        return image
    }

    static func makeMedallionScene(artwork: UIImage?, title: String, style: String, rarity: Int) -> SCNScene? {
        let scene = SCNScene()
        scene.background.contents = CYBadgeShowroomPalette.stageBackground

        let turntable = SCNNode()
        turntable.name = "badgeTurntable"

        let accentColor = CYBadgeShowroomPalette.accent(style: style, rarity: rarity)

        let metal = SCNMaterial()
        metal.lightingModel = .physicallyBased
        metal.diffuse.contents = accentColor
        metal.metalness.contents = 0.85
        metal.roughness.contents = 0.22

        let body = SCNCylinder(radius: 0.72, height: 0.10)
        body.radialSegmentCount = 48
        let faceMaterial = SCNMaterial()
        faceMaterial.lightingModel = .physicallyBased
        faceMaterial.diffuse.contents = artwork ?? emblemPlaceholderImage(title: title, accent: accentColor)
        faceMaterial.metalness.contents = 0.15
        faceMaterial.roughness.contents = 0.30
        body.materials = [metal, faceMaterial, metal]

        let discNode = SCNNode(geometry: body)
        discNode.name = "badgeMedallion"
        discNode.eulerAngles.x = .pi / 2
        turntable.addChildNode(discNode)

        let rim = SCNTorus(ringRadius: 0.73, pipeRadius: 0.045)
        rim.ringSegmentCount = 48
        rim.pipeSegmentCount = 16
        rim.materials = [metal]
        let rimNode = SCNNode(geometry: rim)
        rimNode.eulerAngles.x = .pi / 2
        turntable.addChildNode(rimNode)

        scene.rootNode.addChildNode(turntable)

        let cameraNode = SCNNode()
        cameraNode.name = "showroomCamera"
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = 42
        cameraNode.camera?.zNear = 0.05
        cameraNode.camera?.zFar = 50
        cameraNode.position = SCNVector3(0, 0, 2.75)
        scene.rootNode.addChildNode(cameraNode)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 650
        scene.rootNode.addChildNode(ambient)

        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .directional
        keyLight.light?.intensity = 1100
        keyLight.eulerAngles = SCNVector3(-Float.pi / 5, Float.pi / 6, 0)
        scene.rootNode.addChildNode(keyLight)

        let rimLight = SCNNode()
        rimLight.light = SCNLight()
        rimLight.light?.type = .directional
        rimLight.light?.intensity = 550
        rimLight.light?.color = accentColor
        rimLight.eulerAngles = SCNVector3(Float.pi / 6, -Float.pi * 0.75, 0)
        scene.rootNode.addChildNode(rimLight)

        return scene
    }

    static func prepareLoadedScene(_ loaded: SCNScene) -> SCNScene? {
        guard !loaded.rootNode.childNodes.isEmpty else { return nil }
        let scene = SCNScene()
        scene.background.contents = CYBadgeShowroomPalette.stageBackground
        let container = SCNNode()
        container.name = "badgeTurntable"
        for child in loaded.rootNode.childNodes {
            container.addChildNode(child.clone())
        }
        let box = container.boundingBox
        if let fit = try? PlayKitModelFit(
            min: (Double(box.min.x), Double(box.min.y), Double(box.min.z)),
            max: (Double(box.max.x), Double(box.max.y), Double(box.max.z)),
            targetMeters: 1.4
        ) {
            container.scale = SCNVector3(Float(fit.scale), Float(fit.scale), Float(fit.scale))
            container.position = SCNVector3(Float(fit.x), Float(fit.y), Float(fit.z))
        }
        scene.rootNode.addChildNode(container)

        let camera = SCNNode()
        camera.name = "showroomCamera"
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 42
        camera.position = SCNVector3(0, 0.2, 2.75)
        scene.rootNode.addChildNode(camera)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 700
        scene.rootNode.addChildNode(ambient)

        let key = SCNNode()
        key.light = SCNLight()
        key.light?.type = .directional
        key.light?.intensity = 1000
        key.eulerAngles = SCNVector3(-Float.pi / 5, Float.pi / 6, 0)
        scene.rootNode.addChildNode(key)
        return scene
    }

    private static func emblemPlaceholderImage(title: String, accent: UIColor) -> UIImage {
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            CYBadgeShowroomPalette.emblemFill.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let ringRect = CGRect(x: 36, y: 36, width: size.width - 72, height: size.height - 72)
            accent.withAlphaComponent(0.32).setStroke()
            let path = UIBezierPath(ovalIn: ringRect)
            path.lineWidth = 14
            path.stroke()
            let label = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2))
            let glyph = label.isEmpty ? "★" : label
            let descriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .largeTitle).withSymbolicTraits(.traitBold)
            let font = descriptor.map { UIFont(descriptor: $0, size: 0) } ?? UIFont.preferredFont(forTextStyle: .largeTitle)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: accent
            ]
            let measured = (glyph as NSString).size(withAttributes: attrs)
            let scale = min(220 / max(measured.width, 1), 220 / max(measured.height, 1))
            ctx.cgContext.saveGState()
            ctx.cgContext.translateBy(x: size.width / 2, y: size.height / 2)
            ctx.cgContext.scaleBy(x: scale, y: scale)
            (glyph as NSString).draw(at: CGPoint(x: -measured.width / 2, y: -measured.height / 2), withAttributes: attrs)
            ctx.cgContext.restoreGState()
        }
    }
}

@MainActor private struct ObjectBadgeShowroomSCNView: UIViewRepresentable {
    let scene: SCNScene
    let reduceMotion: Bool

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.autoenablesDefaultLighting = false
        // B3D-2: Reduce Motion stops the idle spin only; the player can still turn the badge by hand.
        view.allowsCameraControl = true
        view.scene = scene
        if let camera = scene.rootNode.childNode(withName: "showroomCamera", recursively: false) {
            view.pointOfView = camera
        }
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        if view.scene !== scene {
            view.scene = scene
            if let camera = scene.rootNode.childNode(withName: "showroomCamera", recursively: false) {
                view.pointOfView = camera
            }
        }
        view.allowsCameraControl = true
        if !reduceMotion, let node = scene.rootNode.childNode(withName: "badgeTurntable", recursively: false), node.action(forKey: "idleSpin") == nil {
            let spin = SCNAction.repeatForever(SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: CYMotion.Duration.turntable))
            node.runAction(spin, forKey: "idleSpin")
        } else if reduceMotion, let node = scene.rootNode.childNode(withName: "badgeTurntable", recursively: false) {
            node.removeAction(forKey: "idleSpin")
        }
    }
}

@MainActor struct ObjectBadgeShowroomView: View {
    let parameters: ObjectBadgeDetailParameters
    let expectedScope: UUID
    let currentScope: () -> UUID
    var media: (any ObjectCardImageLoading)? = nil
    var glbHosts: Set<String> = []
    var glbLoader: any PlayKitGLBDataLoading = PlayKitGLBDownloader()
    var glbDecoder: any PlayKitGLBSceneDecoding = PlayKitGLBDecoder()

    @Environment(\.objectCardMedia) private var envMedia
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @State private var mode: ObjectBadgeShowroomMode = .loading
    @State private var scene: SCNScene?

    private var effectiveMedia: (any ObjectCardImageLoading)? { media ?? envMedia }

    var body: some View {
        Group {
            if currentScope() != expectedScope {
                ObjectSessionChangedState(systemImage: "arrow.triangle.2.circlepath", identifier: "objects.badge3d.error.session")
            } else if mode == .twoDFallback {
                ObjectBadgeRoutePreview(
                    parameters: parameters,
                    expectedScope: expectedScope,
                    currentScope: currentScope,
                    media: effectiveMedia
                )
            } else if mode == .threeD, let scene {
                VStack(spacing: CYSpacing.lg) {
                    // B3D-6 (MP wxss:50-56): a full-bleed dark stage, not a rounded card on the page.
                    ObjectBadgeShowroomSCNView(scene: scene, reduceMotion: reduceMotion)
                        .frame(maxWidth: .infinity, minHeight: 320, maxHeight: .infinity)
                        .accessibilityLabel(Text(verbatim: parameters.name))
                        .accessibilityIdentifier("objects.badge.turntable")
                    VStack(spacing: CYSpacing.xs) {
                        // B3D-5: MP name 34rpx bold, sub 23rpx. G8-C: MP badge-3d wxml:29 leaves the name out when it is
                        // only the 徽章 placeholder (the bar title already says it).
                        if let shownName = ObjectBadgeShowroomView.shownName(parameters.name) {
                            Text(verbatim: shownName)
                                .cyText(.cardTitle, weight: .bold)
                                .foregroundStyle(CYColor.textPrimary)
                        }
                        if !parameters.subtitle.isEmpty {
                            Text(verbatim: parameters.subtitle)
                                .cyText(.caption)
                                .foregroundStyle(CYColor.textSecondary)
                        }
                        // B3D-4: MP stage hint; under Reduce Motion it says the spin is off.
                        // B3D-1: a pin badge reads the pin hint (Core `ObjectBadgeTurntable.hintKey`).
                        // G1-collect (MP badge-3d wxml:31-32): 已减少动态效果 under Reduce Motion; the pin keeps its
                        // 点一下转一圈，左右拖动 line; the enamel and glow stages carry no hint once ready.
                        // G8-C: MP wxml:31-32 are two lines — 已减少动态效果 (Reduce Motion) and, for the pin, the spin hint.
                        if reduceMotion {
                            Text("objects.badge3d.hint.reduced")
                                .cyText(.meta)
                                .foregroundStyle(CYColor.textTertiary)
                                .accessibilityIdentifier("objects.badge3d.hint")
                        }
                        if parameters.style == "pin" {
                            Text("objects.badge3d.hint.pin")
                                .cyText(.meta)
                                .foregroundStyle(CYColor.textTertiary)
                                .accessibilityIdentifier("objects.badge3d.hint.pin")
                        }
                    }
                    .padding(.horizontal, CYSpacing.pageHorizontal)
                    .padding(.bottom, CYSpacing.lg)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .cyDomainPageBackground()
                .themeDomain(.player)
                .accessibilityIdentifier("objects.badge3d.ready")
            } else {
                // MP badge-3d wxml:32: 正在准备发光徽章… for the glow style, 正在准备 3D 徽章… otherwise.
                CYSkeleton(variant: .detail, label: parameters.style == "glow" ? "badge3d.loading.glow" : "badge3d.loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .cyDomainPageBackground()
                    .themeDomain(.player)
                    .accessibilityIdentifier("objects.badge3d.loading")
            }
        }
        // G1-collect: no 静态预览 / 3D 展台 toggle — the MP page falls back to the static preview on its own.
        // B3D-3: inline title 徽章 (MP header); the badge name stays under the stage.
        .cyPlainPlayer()
        .cyPageTitle("badge3d.title")
        .task(id: "\(expectedScope.uuidString):\(parameters.image):\(parameters.name)") {
            await loadShowroom()
        }
    }

    /// MP badge-3d wxml:29 `name !== '徽章'`: nil for the placeholder name (or a blank one).
    nonisolated static func shownName(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed == "徽章" ? nil : trimmed
    }

    private func loadShowroom() async {
        guard currentScope() == expectedScope else {
            mode = .twoDFallback
            return
        }
        mode = .loading
        scene = nil

        if ObjectBadgeShowroomSceneFactory.isModelAssetURL(parameters.image),
           let glbURL = PlayKitGLBPolicy.approvedURL(parameters.image, hosts: glbHosts) {
            do {
                let data = try await glbLoader.load(glbURL, approvedHosts: glbHosts)
                let decoded = try await glbDecoder.scene(from: data)
                guard !Task.isCancelled, currentScope() == expectedScope else { return }
                if let prepared = ObjectBadgeShowroomSceneFactory.prepareLoadedScene(decoded) {
                    self.scene = prepared
                    self.mode = .threeD
                    return
                }
            } catch {
                // Fall back to image-backed medallion or 2D card preview cleanly.
            }
        }

        var loadedArtwork: UIImage? = nil
        var imageLoadFailed = false
        if !parameters.image.isEmpty, let loader = effectiveMedia {
            do {
                let bytes = try await loader.image(url: parameters.image)
                guard !Task.isCancelled, currentScope() == expectedScope else { return }
                if let decoded = ObjectBadgeShowroomSceneFactory.decodeArtwork(bytes) {
                    loadedArtwork = decoded
                } else {
                    imageLoadFailed = true
                }
            } catch {
                imageLoadFailed = true
            }
        }

        guard !Task.isCancelled, currentScope() == expectedScope else { return }
        if imageLoadFailed && parameters.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.mode = .twoDFallback
            return
        }

        if let medallion = ObjectBadgeShowroomSceneFactory.makeMedallionScene(
            artwork: loadedArtwork,
            title: parameters.name,
            style: parameters.style,
            rarity: parameters.rarity
        ) {
            self.scene = medallion
            self.mode = .threeD
        } else {
            self.mode = .twoDFallback
        }
    }
}
