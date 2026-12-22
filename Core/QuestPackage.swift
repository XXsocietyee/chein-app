import CryptoKit
import Foundation

/// A v1 .qpkg is a signed manifest with detached assets. Only the caller supplies trust roots.
/// Verification authenticates bytes, not ownership, preview permission, or a run's pinned release.
public struct QuestPackage: Sendable {
    public enum Failure: Error, Equatable {
        case malformed, untrustedSigner, invalidSignature, unsupportedVersion, unsupportedCapability
        case invalidAsset, missingAsset, corruptAsset
    }
    public enum Tier: String, Decodable, Sendable { case base, rich }
    public struct Asset: Decodable, Sendable {
        public let path, sha256: String
        public let size: Int
        public let tier: Tier
        public let required: Bool
    }
    public struct Manifest: Decodable, Sendable {
        public let id, semver, minAppVersion, ageRating, signer: String
        public let schemaVersion: Int
        public let locales, capabilities: [String]
        public let previewPack: Bool
        public let offlineTier: Tier
        public let assets: [Asset]
    }
    public let manifest: Manifest
    public let assets: [String: Data]

    private init(manifest: Manifest, assets: [String: Data]) {
        self.manifest = manifest
        self.assets = assets
    }

    /// Run on a worker task. Signature input is the original decoded manifest, never a JSON round trip.
    public static func verify(_ envelope: Data, trustedKeys: [String: Data], appVersion: String,
                              capabilities: Set<String>, assets: [String: Data]) throws -> QuestPackage {
        struct Envelope: Decodable { let manifest, signature: String }
        guard envelope.count <= 512 * 1024, let outer = object(envelope), outer.count == 2,
              let wire = try? JSONDecoder().decode(Envelope.self, from: envelope),
              let bytes = Data(base64Encoded: wire.manifest), bytes.count <= 256 * 1024,
              bytes.base64EncodedString() == wire.manifest,
              let signature = Data(base64Encoded: wire.signature), signature.count == 64,
              signature.base64EncodedString() == wire.signature,
              let root = object(bytes), root.count == 11,
              case .array(let rows) = root[Data("assets".utf8)], (1...512).contains(rows.count),
              rows.allSatisfy({ if case .object(let row) = $0 { return row.count == 5 }; return false }),
              let manifest = try? JSONDecoder().decode(Manifest.self, from: bytes) else { throw Failure.malformed }
        guard identifier(manifest.signer), let raw = trustedKeys[manifest.signer],
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: raw) else { throw Failure.untrustedSigner }
        guard key.isValidSignature(signature, for: bytes) else { throw Failure.invalidSignature }

        guard manifest.schemaVersion == 1, version(manifest.semver) != nil,
              let minimum = version(manifest.minAppVersion), let running = version(appVersion, short: true),
              !running.lexicographicallyPrecedes(minimum) else { throw Failure.unsupportedVersion }
        guard identifier(manifest.id), ["4+", "9+", "12+", "17+"].contains(manifest.ageRating),
              (1...32).contains(manifest.locales.count),
              Set(manifest.locales.map { $0.lowercased() }).count == manifest.locales.count,
              manifest.locales.allSatisfy({ $0.range(of: #"\A[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,3}\z"#, options: .regularExpression) != nil })
        else { throw Failure.malformed }
        guard (1...128).contains(manifest.capabilities.count), manifest.capabilities.contains("theme.runtime@1"),
              Set(manifest.capabilities.map { $0.prefix { $0 != "@" } }).count == manifest.capabilities.count,
              manifest.capabilities.allSatisfy({ capabilities.contains($0) &&
                  $0.range(of: #"\A[A-Za-z0-9][A-Za-z0-9._-]{0,63}@[1-9][0-9]{0,8}\z"#, options: .regularExpression) != nil })
        else { throw Failure.unsupportedCapability }
        try verifyAssets(assets, against: manifest)
        return QuestPackage(manifest: manifest, assets: assets)
    }

    // Reject duplicate keys (including escaped aliases) before Foundation can collapse them.
    private static func object(_ data: Data) -> [Data: ContentDraftJSON]? {
        guard let text = String(data: data, encoding: .utf8), case .object(let fields) = try? ContentDraftJSON.parse(text) else { return nil }
        return fields
    }

    private static func identifier(_ value: String) -> Bool {
        value.range(of: #"\A[A-Za-z0-9][A-Za-z0-9._-]{0,63}\z"#, options: .regularExpression) != nil
    }

    private static func version(_ value: String, short: Bool = false) -> [Int]? {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard ((short ? 1 : 3)...3).contains(parts.count) else { return nil }
        var result = [0, 0, 0]
        for (index, part) in parts.enumerated() {
            guard part.count <= 9, let n = Int(part), n >= 0, String(n) == part else { return nil }
            result[index] = n
        }
        return result
    }

    private static func verifyAssets(_ files: [String: Data], against manifest: Manifest) throws {
        guard files.count <= manifest.assets.count,
              manifest.assets.contains(where: { $0.path == "theme.json" && $0.tier == .base && $0.required }) else {
            throw Failure.invalidAsset
        }
        var names = Set<String>(), directories = Set<String>(), total = 0
        for asset in manifest.assets {
            let path = asset.path.lowercased()
            let parts = asset.path.split(separator: "/", omittingEmptySubsequences: false)
            guard asset.path.utf8.count <= 240, parts.count <= 8, !directories.contains(path), names.insert(path).inserted,
                  parts.allSatisfy({ !$0.hasSuffix(".") && identifier(String($0)) }),
                  path.range(of: #"\.(json|txt|png|jpe?g|webp|heic|mp3|m4a|wav|mp4|mov|usdz)\z"#, options: .regularExpression) != nil,
                  asset.sha256.range(of: #"\A[0-9a-f]{64}\z"#, options: .regularExpression) != nil,
                  (1...PlayContentPrefetchStore.maximumAssetBytes).contains(asset.size),
                  !asset.required || asset.tier == .base || manifest.offlineTier == .rich else { throw Failure.invalidAsset }
            for index in 1..<parts.count {
                directories.insert(parts.prefix(index).joined(separator: "/").lowercased())
            }
            total += asset.size
            guard total <= 256 * 1024 * 1024 else { throw Failure.invalidAsset }
        }
        guard names.isDisjoint(with: directories), Set(files.keys).isSubset(of: manifest.assets.map(\.path)) else {
            throw Failure.invalidAsset
        }
        for asset in manifest.assets {
            guard let bytes = files[asset.path] else {
                if asset.required { throw Failure.missingAsset }
                continue
            }
            guard bytes.count == asset.size,
                  SHA256.hash(data: bytes).map({ String(format: "%02x", $0) }).joined() == asset.sha256 else {
                throw Failure.corruptAsset
            }
        }
    }
}
