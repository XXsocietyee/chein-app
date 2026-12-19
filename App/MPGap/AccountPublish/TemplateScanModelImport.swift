import SwiftUI
import UIKit
import ARKit
import ImageIO
import QuickLook
import RealityKit
import SceneKit
import UniformTypeIdentifiers
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// 显形 3D model import: Files / share sheet / Object Capture → one local USDZ (or `.reality`) the creator previews,
/// tries in AR and uploads. GLB is converted on device (GLTFKit2 → SceneKit → USDZ) behind the bounded GLB policy.
/// Based on: Apple "Previewing a model with AR Quick Look", WWDC25 RealityKit (287), GLTFKit2, proto/ar-3d-import
/// (station-reveal states: converting, heavy, too-big, review).

// MARK: - Prepared model

struct TemplateScanModelCandidate {
    let fileName: String
    let format: PlayKitRealityModel.Format
    /// USDZ (converted or original) or `.reality`, in this draft's folder.
    let localFile: URL
    let measure: TemplateScanModelBudget.Measure
    let converted: Bool
    /// What goes to the server today; nil while the backend does not take this format yet.
    let upload: (data: Data, name: String)?
    var verdict: TemplateScanModelBudget.Verdict { TemplateScanModelBudget.verdict(measure) }
}

@MainActor enum TemplateScanModelPipeline {
    enum Failure: Error, Equatable {
        case type, oversize, notGLB, unreadable, convert
        var labelKey: String {
            switch self {
            case .type: return TemplateScanAR.FileIssue.type.labelKey
            case .oversize: return TemplateScanAR.FileIssue.oversize.labelKey
            case .notGLB: return "scanAR.model.notGLB"
            case .unreadable: return "scanAR.model.unreadable"
            case .convert: return "scanAR.model.convertFailed"
            }
        }
    }

    static let importTypes: [UTType] = [.usdz, .realityFile, UTType("org.khronos.glb"),
                                        UTType(filenameExtension: "glb", conformingTo: .data), UTType(mimeType: "model/gltf-binary")].compactMap { $0 }

    /// Reads, checks, converts and measures one file. The source may be security-scoped (Files) or ours (inbox, scan).
    /// `serverFormats` is what the backend stores (`TemplateScanAR.serverModelExtensions(flags:)`).
    static func prepare(_ source: URL, draftID: UUID,
                        serverFormats: Set<String> = TemplateScanAR.serverModelExtensions) async throws -> TemplateScanModelCandidate {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let name = source.lastPathComponent
        let size = (try? source.resourceValues(forKeys: [.fileSizeKey]))?.fileSize
        if let issue = TemplateScanAR.checkModelFile(name: name, size: size) { throw issue == .type ? Failure.type : Failure.oversize }
        guard let ext = TemplateScanAR.modelExtension(name), let format = PlayKitRealityModel.Format(rawValue: ext) else { throw Failure.type }
        guard let data = try? Data(contentsOf: source, options: .mappedIfSafe) else { throw Failure.unreadable }
        if TemplateScanAR.checkModelFile(name: name, size: data.count) != nil { throw Failure.oversize }
        let store = TemplateScanModelStore(draftID: draftID)
        switch format {
        case .glb:
            // Server MimeTypeUtils: a glTF 2.0 binary starts with "glTF" and little-endian version 2.
            guard data.count >= 8, data.prefix(4) == Data("glTF".utf8), data[data.startIndex + 4] == 2 else { throw Failure.notGLB }
            guard let manifest = try? PlayKitGLBPolicy.validate(data) else { throw Failure.unreadable }
            let texture = manifest.imageRanges.compactMap { longestEdge(data.subdata(in: $0)) }.max()
            guard let scene = try? await PlayKitGLBDecoder().scene(from: data) else { throw Failure.unreadable }
            let usdz = try convert(scene, to: store.file("usdz"))
            let faces = try await faceCount(usdz)
            let stem = (name as NSString).deletingPathExtension
            return .init(fileName: name, format: .glb, localFile: usdz, measure: .init(faces: faces, longestTexture: texture, bytes: data.count),
                         converted: true, upload: uploadable(original: (data: data, name: name), converted: usdz, stem: stem, serverFormats: serverFormats))
        case .usdz:
            guard let textures = try? USDZArchive.textures(data) else { throw Failure.unreadable }
            let texture = textures.compactMap { longestEdge(data.subdata(in: $0.range)) }.max()
            let file = store.file("usdz")
            try data.write(to: file, options: [.atomic, .completeFileProtection])
            let faces = try await faceCount(file)
            return .init(fileName: name, format: .usdz, localFile: file, measure: .init(faces: faces, longestTexture: texture, bytes: data.count),
                         converted: false, upload: serverFormats.contains("usdz") ? (data: data, name: name) : nil)
        case .reality:
            let file = store.file("reality")
            try data.write(to: file, options: [.atomic, .completeFileProtection])
            let faces = try await faceCount(file)
            return .init(fileName: name, format: .reality, localFile: file, measure: .init(faces: faces, longestTexture: nil, bytes: data.count),
                         converted: false, upload: serverFormats.contains("reality") ? (data: data, name: name) : nil)
        }
    }

    /// The converted USDZ once the backend stores it and it fits the upload limit; otherwise the original GLB
    /// (the player reads both).
    private static func uploadable(original: (data: Data, name: String), converted: URL, stem: String,
                                   serverFormats: Set<String>) -> (data: Data, name: String)? {
        if serverFormats.contains("usdz"), let data = try? Data(contentsOf: converted),
           data.count <= TemplateScanAR.maximumUploadBytes || original.data.count > TemplateScanAR.maximumUploadBytes {
            return (data: data, name: stem + ".usdz")
        }
        return original
    }

    /// Centre on X/Z and stand on y = 0 before writing, so the pivot is where AR puts it down.
    static func convert(_ scene: SCNScene, to url: URL) throws -> URL {
        let (low, high) = scene.rootNode.boundingBox
        let holder = SCNNode()
        for child in scene.rootNode.childNodes { holder.addChildNode(child) }
        holder.position = SCNVector3(-(low.x + high.x) / 2, -low.y, -(low.z + high.z) / 2)
        scene.rootNode.addChildNode(holder)
        try? FileManager.default.removeItem(at: url)
        guard scene.write(to: url, options: nil, delegate: nil, progressHandler: nil),
              ((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0) > 0 else { throw Failure.convert }
        return url
    }

    static func faceCount(_ file: URL) async throws -> Int {
        guard let entity = try? await PlayKitRealityModel.entity(file: file) else { throw Failure.unreadable }
        return PlayKitRealityModel.faceCount(entity)
    }

    static func longestEdge(_ data: Data) -> Int? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue,
              let height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue else { return nil }
        return max(width, height)
    }
}

/// This draft's model on this device (Application Support, excluded from backup).
struct TemplateScanModelStore {
    let draftID: UUID
    var folder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("scan-models", isDirectory: true).appendingPathComponent(draftID.uuidString, isDirectory: true)
    }
    func file(_ ext: String) -> URL {
        var folder = folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues(); values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
        return folder.appendingPathComponent("model").appendingPathExtension(ext)
    }
    func existing(_ ext: String?) -> URL? {
        guard let ext else { return nil }
        let url = folder.appendingPathComponent("model").appendingPathExtension(ext)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
    func clear() { try? FileManager.default.removeItem(at: folder) }
}

// MARK: - "Open in 城瘾" (share sheet / Files)

/// A model another app handed us. It waits here until the creator opens a 显形 station and takes it.
@MainActor final class TemplateScanIncomingModel: ObservableObject {
    static let shared = TemplateScanIncomingModel()
    @Published private(set) var pending: URL?

    /// True when the URL was a model file and is now held for the editor.
    func receive(_ url: URL) -> Bool {
        guard url.isFileURL, TemplateScanAR.modelExtension(url.lastPathComponent) != nil else { return false }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let inbox = FileManager.default.temporaryDirectory.appendingPathComponent("scan-model-inbox", isDirectory: true)
        try? FileManager.default.removeItem(at: inbox)
        try? FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        let copy = inbox.appendingPathComponent(url.lastPathComponent)
        guard (try? FileManager.default.copyItem(at: url, to: copy)) != nil else { return false }
        pending = copy
        return true
    }
    func take() -> URL? { defer { pending = nil }; return pending }
    func discard() { if let pending { try? FileManager.default.removeItem(at: pending) }; pending = nil }
}

// MARK: - AR Quick Look

/// Apple's own Object | AR viewer for the local USDZ / .reality (pop-up type E, system chrome and Done).
@MainActor enum TemplateScanQuickLook {
    static func present(_ file: URL) {
        let controller = QLPreviewController()
        let source = Source(file: file)
        controller.dataSource = source
        objc_setAssociatedObject(controller, &Source.key, source, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        guard var top = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first?.rootViewController else { return }
        while let next = top.presentedViewController { top = next }
        top.present(controller, animated: true)
    }
    @MainActor private final class Source: NSObject, QLPreviewControllerDataSource {
        nonisolated(unsafe) static var key: UInt8 = 0
        let file: URL
        init(file: URL) { self.file = file }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            let item = ARQuickLookPreviewItem(fileAt: file)
            item.allowsContentScaling = true
            return item
        }
    }
}

// MARK: - 认一张图 photo check

/// The photo has to be something ARKit can find again: big enough, with enough detail and contrast.
@MainActor enum TemplateScanMarkerCheck {
    static let minimumShortSide = 480
    static func problem(_ image: UIImage, widthCm: Double?) async -> TemplateScanMessage? {
        guard let cg = image.cgImage else { return .key("scanAR.image.invalid") }
        if min(cg.width, cg.height) < minimumShortSide { return .key("scanAR.marker.small") }
        let reference = ARReferenceImage(cg, orientation: .up, physicalWidth: CGFloat((widthCm ?? 20) / 100))
        let trackable = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            reference.validate { error in continuation.resume(returning: error == nil) }
        }
        return trackable ? nil : .key("scanAR.marker.untrackable")
    }
}
