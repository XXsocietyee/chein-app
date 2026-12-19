import Foundation
import RealityKit
import GLTFKit2

/// One model format for AR: everything becomes a RealityKit `Entity`.
/// GLB goes through the bounded GLB policy and GLTFKit2's RealityKit converter; USDZ and `.reality` load natively.
/// Based on: WWDC25 "Bring your SceneKit project to RealityKit" (288), GLTFKit2 `GLTFRealityKitLoader.convert`.
@MainActor enum PlayKitRealityModel {
    enum Format: String { case glb, usdz, reality }

    static func format(of url: URL) -> Format? { Format(rawValue: url.pathExtension.lowercased()) }

    /// A published station model (approved origin, ephemeral session, size-bounded).
    static func load(_ url: URL, approvedHosts: Set<String>) async throws -> Entity {
        guard let format = format(of: url), format != .reality else { throw PlayKitSpatialError.unsupportedModel }
        let data = try await PlayKitGLBDownloader(format: format == .usdz ? .usdz : .glb).load(url, approvedHosts: approvedHosts)
        try Task.checkCancellation()
        return try await entity(data, format: format)
    }

    static func entity(_ data: Data, format: Format) async throws -> Entity {
        switch format {
        case .glb:
            _ = try PlayKitGLBPolicy.validate(data)
            let parsed = try await PlayKitGLBDecoder().asset(from: data)
            guard let scene = parsed.asset.defaultScene ?? parsed.asset.scenes.first else { throw PlayKitSpatialError.unsupportedModel }
            return try nonEmpty(GLTFRealityKitLoader.convert(scene: scene, asset: parsed.asset))
        case .usdz, .reality:
            if format == .usdz { _ = try USDZArchive.entries(data) }
            let file = try stage(data, ext: format.rawValue)
            return try await entity(file: file)
        }
    }

    /// A local USDZ / .reality file (imported, converted or scanned on this device).
    static func entity(file url: URL) async throws -> Entity {
        let entity: Entity
        if #available(iOS 18.0, *) { entity = try await Entity(contentsOf: url) }
        else { entity = try Entity.load(contentsOf: url) }
        return try nonEmpty(entity)
    }

    /// Triangles across every mesh instance in the hierarchy.
    static func faceCount(_ root: Entity) -> Int {
        var total = 0
        func visit(_ entity: Entity) {
            if let model = entity.components[ModelComponent.self] {
                let contents = model.mesh.contents
                for instance in contents.instances {
                    guard let mesh = contents.models[instance.model] else { continue }
                    for part in mesh.parts { total += (part.triangleIndices?.count ?? 0) / 3 }
                }
            }
            entity.children.forEach(visit)
        }
        visit(root)
        return total
    }

    /// Wraps a clone so its longest side is `meters`, centred on X/Z and standing on y = 0.
    static func fitted(_ model: Entity, longestSide meters: Double) throws -> Entity {
        let body = Entity()
        body.addChild(model.clone(recursive: true))
        let bounds = body.visualBounds(relativeTo: body)
        let fit = try PlayKitModelFit(min: (Double(bounds.min.x), Double(bounds.min.y), Double(bounds.min.z)),
                                      max: (Double(bounds.max.x), Double(bounds.max.y), Double(bounds.max.z)), targetMeters: meters)
        body.scale = SIMD3(repeating: Float(fit.scale))
        body.position = SIMD3(Float(fit.x), Float(fit.y), Float(fit.z))
        let holder = Entity()
        holder.addChild(body)
        return holder
    }

    private static func nonEmpty(_ entity: Entity) throws -> Entity {
        let extents = entity.visualBounds(relativeTo: nil).extents
        guard extents.x.isFinite, max(extents.x, extents.y, extents.z) > 0 else { throw PlayKitSpatialError.unsupportedModel }
        return entity
    }

    /// RealityKit reads from a file; staged models live in this app's caches and are cleared with it.
    static func stage(_ data: Data, ext: String) throws -> URL {
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("ar-models", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }
}
