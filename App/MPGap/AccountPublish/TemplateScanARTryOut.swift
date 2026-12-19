import SwiftUI
import UIKit
import ARKit
import RealityKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// 在 AR 里试放: the creator walks the draft through the same RealityKit player a visitor gets, before publishing.
/// Uses the local model file when this phone prepared it, else the approved address; nothing is uploaded or counted.
/// Based on: Mobbin Apple Store "Placing an object" / IKEA "View in room" entry buttons.
@MainActor struct TemplateScanARTryOutButton: View {
    @ObservedObject var model: TemplateAuthoringModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    @State private var prepared: PlayKitSpatialRevealButton.Prepared?
    @State private var working = false
    @State private var message: TemplateScanMessage?

    private static let draftHost = "draft.invalid"

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Button { Task { await prepare() } } label: {
                Label { Text("scanAR.tryOut") } icon: { Image(systemName: "arkit") }
            }
            .buttonStyle(.cy(.primary, busy: working))
            .disabled(working || !ARWorldTrackingConfiguration.isSupported)
            .accessibilityIdentifier("scanAR.tryOut")
            Text(ARWorldTrackingConfiguration.isSupported ? "scanAR.tryOut.hint" : "playkitSpatial.error.deviceUnavailable")
                .cyText(.caption).foregroundStyle(CYDS.Tone.text2).fixedSize(horizontal: false, vertical: true)
            if let message {
                message.text.cyText(.caption).foregroundStyle(CYColor.dangerText).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("scanAR.tryOut.message")
            }
        }
        .fullScreenCover(item: $prepared) { item in
            PlayKitSpatialSurfaceHost(prepared: item, reduceMotion: reduceMotion, close: { prepared = nil },
                                      fallback: { prepared = nil; message = .key("scanAR.tryOut.failed") }, givesUp: false)
        }
    }

    private func prepare() async {
        working = true; message = nil
        defer { working = false }
        let scan = model.scanFields
        let mode = scan["arMode"]?.string ?? "NONE"
        guard mode != "NONE" else { return }
        var fields: [String: PlayWireValue] = [
            "scanned": .bool(true), "kind": .string("OVERLAY"), "arMode": .string(mode),
            "reply": .string(model.scanText("reply")),
            "overlayUrl": .string("https://\(Self.draftHost)/overlay.png"), "markerUrl": .string("https://\(Self.draftHost)/marker.png"),
        ]
        if let width = scan["markerWidthCm"]?.number { fields["markerWidthCm"] = .number(width) }
        if let size = scan["modelSizeCm"]?.number { fields["modelSizeCm"] = .number(size) }
        let approval = PlayKitSpatialApproval(modes: [.plane, .marker], artworkHosts: [Self.draftHost])
        guard let request = try? PlayKitSpatialRequest(segment: .object(fields), approval: approval) else {
            message = .key("scanAR.tryOut.failed"); return
        }
        let marker = await image(model.scanText("markerUrl"))
        if mode == "MARKER", marker == nil { message = .key(TemplateScanAR.Issue.marker.labelKey); return }
        let overlay = await image(model.scanText("overlayUrl")) ?? Self.placeholder
        let entity: Entity?
        do { entity = try await loadModel() } catch { message = .key("scanAR.model.previewFailed"); return }
        guard await PlayKitSpatialCamera.authorize({ _ in }) else { message = .key("playkitSpatial.error.permissionDenied"); return }
        prepared = .init(request: request, image: overlay, marker: marker, model: entity, title: appLocalized("scanAR.tryOut", locale: locale))
    }

    private func loadModel() async throws -> Entity? {
        let draftID = model.coordinator.identity.draftID
        if let record = TemplateScanModelRecord.load(draftID), let file = TemplateScanModelStore(draftID: draftID).existing(record.localExt) {
            return try await PlayKitRealityModel.entity(file: file)
        }
        let address = model.scanText("modelUrl")
        guard !address.isEmpty else { return nil }
        guard let url = URL(string: address), let host = url.host?.lowercased() else { throw PlayKitSpatialError.assetUnavailable }
        return try await PlayKitRealityModel.load(url, approvedHosts: [host])
    }

    private func image(_ reference: String) async -> UIImage? {
        guard let url = URL(string: reference), let host = url.host?.lowercased() else { return nil }
        return try? await PlayKitSpatialAssets.loadImage(url, approvedHosts: [host])
    }

    /// No 显形图 yet: a plain glyph card stands in so the placement itself can be tried.
    private static var placeholder: UIImage {
        let size = CGSize(width: 512, height: 512)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor.secondarySystemBackground.setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 64).fill()
            let symbol = UIImage(systemName: "sparkles", withConfiguration: UIImage.SymbolConfiguration(pointSize: 220, weight: .regular))?
                .withTintColor(.label, renderingMode: .alwaysOriginal)
            symbol?.draw(in: CGRect(x: 136, y: 136, width: 240, height: 240))
        }
    }
}
