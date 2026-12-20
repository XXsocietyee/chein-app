import Foundation
#if canImport(Compression)
import Compression
#endif

/// Owner decision #50: packaged HTML and story-game exports, in addition to the signed JSON archive.
/// A single `.html` file or a `.zip` of web assets is staged for the offline WKWebView and wrapped
/// into the existing `{manifest, files}` review body.
public enum ExternalGameHtmlPackageIssue: String, Error, Equatable, Sendable {
    case unsupported
    case tooLarge
    case tooManyFiles
    case unsafePath
    case missingEntry
    case malformed
}

public struct ExternalGameHtmlPackage: Equatable, Sendable {
    public var name: String
    public var entry: String
    public var files: [String: Data]
    public var gameKind: ExternalGameKind

    public init(name: String, entry: String, files: [String: Data], gameKind: ExternalGameKind) {
        self.name = name
        self.entry = entry
        self.files = files
        self.gameKind = gameKind
    }

    public var totalBytes: Int { files.values.reduce(0) { $0 + $1.count } }
}

public enum ExternalGameHtmlPackageLoader {
    public static let maximumBytes = ExternalGameValidator.maxPackageSizeBytes
    public static let maximumFiles = ExternalGameValidator.maxFileCount

    public static let previewExtensions: Set<String> = ExternalGameValidator.allowedFileExtensions.union([
        "wasm", "data", "bin", "mem", "unityweb", "glb", "gltf", "woff", "ttf", "otf", "xml", "atlas"
    ])

    public static func load(fileName: String, data: Data, gameKind: ExternalGameKind = .htmlPackage) -> Result<ExternalGameHtmlPackage, ExternalGameHtmlPackageIssue> {
        guard data.count <= maximumBytes else { return .failure(.tooLarge) }
        guard !data.isEmpty else { return .failure(.malformed) }
        let ext = (fileName as NSString).pathExtension.lowercased()
        let base = ((fileName as NSString).deletingPathExtension as NSString).lastPathComponent
        let name = base.isEmpty ? "Imported game" : String(base.prefix(80))
        switch ext {
        case "html", "htm":
            return .success(.init(name: name, entry: "index.html", files: ["index.html": data], gameKind: gameKind))
        case "zip":
            return unzip(data, name: name, gameKind: gameKind)
        case "json":
            return .failure(.unsupported)
        default:
            return .failure(.unsupported)
        }
    }

    /// Review body the existing package endpoint already accepts. Signature stays empty until the server signs.
    public static func reviewArchive(_ package: ExternalGameHtmlPackage) -> Data? {
        var files: [String: String] = [:]
        for (path, bytes) in package.files {
            files[path] = bytes.base64EncodedString()
        }
        let id = gameID(for: package.name)
        let object: [String: Any] = [
            "manifest": [
                "id": id,
                "name": package.name,
                "version": "1.0.0",
                "entry": package.entry,
                "permissions": [] as [String],
                "contentRating": "4+",
                "allowedDomains": [] as [String],
                "sha256": "",
                "signature": ""
            ],
            "files": files
        ]
        return try? JSONSerialization.data(withJSONObject: object)
    }

    public static func stage(_ package: ExternalGameHtmlPackage) throws -> (root: URL, entry: URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("html-package", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for (path, bytes) in package.files {
            let file = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try bytes.write(to: file, options: .atomic)
        }
        return (root, root.appendingPathComponent(package.entry))
    }

    public static let sampleHTML = """
    <!doctype html>
    <html lang="zh-Hans">
    <head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
    <title>Sample HTML package</title></head>
    <body style="font-family:-apple-system;padding:24px;background:#111;color:#eee">
    <h1>HTML package</h1>
    <p>This packaged game runs in the sandboxed WKWebView.</p>
    </body></html>
    """

    private static func unzip(_ data: Data, name: String, gameKind: ExternalGameKind) -> Result<ExternalGameHtmlPackage, ExternalGameHtmlPackageIssue> {
        guard data.count >= 4, u32(data, 0) == 0x04034b50 else { return .failure(.malformed) }
        var offset = 0
        var raw: [(String, Data)] = []
        while offset + 30 <= data.count, u32(data, offset) == 0x04034b50 {
            let flags = u16(data, offset + 6)
            let method = u16(data, offset + 8)
            let compressed = Int(u32(data, offset + 18))
            let uncompressed = Int(u32(data, offset + 22))
            let nameLength = Int(u16(data, offset + 26))
            let extra = Int(u16(data, offset + 28))
            let nameStart = offset + 30
            let start = nameStart + nameLength + extra
            let end = start + compressed
            guard end <= data.count, start <= end else { return .failure(.malformed) }
            if flags & 0x08 != 0 { return .failure(.malformed) }
            let path = String(decoding: data.subdata(in: (data.startIndex + nameStart)..<(data.startIndex + nameStart + nameLength)), as: UTF8.self)
            offset = end
            if path.hasSuffix("/") { continue }
            if path.hasPrefix("__MACOSX/") { continue }
            guard uncompressed <= ExternalGameValidator.maxSingleFileSizeBytes else { return .failure(.tooLarge) }
            let payload = data.subdata(in: (data.startIndex + start)..<(data.startIndex + end))
            let bytes: Data
            switch method {
            case 0:
                bytes = payload
            case 8:
                guard let inflated = inflate(payload, expected: uncompressed) else { return .failure(.malformed) }
                bytes = inflated
            default:
                return .failure(.malformed)
            }
            raw.append((path, bytes))
            if raw.count > maximumFiles { return .failure(.tooManyFiles) }
        }
        let prefix = wrappingFolder(raw.map(\.0))
        var files: [String: Data] = [:]
        for (path, bytes) in raw {
            let relative = prefix.map { path.hasPrefix($0) ? String(path.dropFirst($0.count)) : path } ?? path
            guard ExternalGameValidator.isSafeRelativePath(relative) else { return .failure(.unsafePath) }
            let ext = (relative as NSString).pathExtension.lowercased()
            guard previewExtensions.contains(ext) else { return .failure(.unsupported) }
            files[relative] = bytes
        }
        guard let entry = entryName(in: files) else { return .failure(.missingEntry) }
        return .success(.init(name: name, entry: entry, files: files, gameKind: gameKind))
    }

    /// `Game/index.html` + `Game/game.js` share one folder; `assets/app.js` at the root does not.
    private static func wrappingFolder(_ paths: [String]) -> String? {
        guard let first = paths.first, let slash = first.firstIndex(of: "/") else { return nil }
        let folder = String(first[..<slash]) + "/"
        guard paths.allSatisfy({ $0.hasPrefix(folder) }) else { return nil }
        let stripped = paths.map { String($0.dropFirst(folder.count)) }
        guard stripped.contains(where: { $0 == "index.html" || $0 == "index.htm" }) else { return nil }
        return folder
    }

    private static func entryName(in files: [String: Data]) -> String? {
        if files["index.html"] != nil { return "index.html" }
        if files["index.htm"] != nil { return "index.htm" }
        return files.keys.sorted().first { $0.lowercased().hasSuffix(".html") || $0.lowercased().hasSuffix(".htm") }
    }

    private static func gameID(for name: String) -> String {
        let slug = name.lowercased().unicodeScalars.map { scalar -> Character in
            if CharacterSet.alphanumerics.contains(scalar) { return Character(scalar) }
            return "-"
        }
        let trimmed = String(slug).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let body = trimmed.isEmpty ? "imported-game" : String(trimmed.prefix(48))
        return "pkg." + body
    }

    private static func inflate(_ data: Data, expected: Int) -> Data? {
        #if canImport(Compression)
        guard expected > 0, expected <= ExternalGameValidator.maxSingleFileSizeBytes else { return data.isEmpty ? Data() : nil }
        var output = Data(count: expected)
        let written = output.withUnsafeMutableBytes { dest -> Int in
            data.withUnsafeBytes { src -> Int in
                guard let destBase = dest.bindMemory(to: UInt8.self).baseAddress,
                      let srcBase = src.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(destBase, expected, srcBase, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == expected else { return nil }
        return output
        #else
        return nil
        #endif
    }

    private static func u16(_ data: Data, _ at: Int) -> UInt16 {
        UInt16(data[data.startIndex + at]) | UInt16(data[data.startIndex + at + 1]) << 8
    }

    private static func u32(_ data: Data, _ at: Int) -> UInt32 {
        (0..<4).reduce(0) { $0 | UInt32(data[data.startIndex + at + $1]) << ($1 * 8) }
    }
}
