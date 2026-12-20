import Foundation

/// Owner decision #51. App limits match the backend contract: 50 MB and 300 000 faces.
/// Mini-program GLB stays 10 MB; that limit is the server's, not this app's.
public enum ArModelFormat: String, CaseIterable, Equatable, Sendable {
    case usdz, reality, glb, gltf, obj, fbx, stl

    public var fileExtension: String { rawValue == "reality" ? "reality" : rawValue }

    /// Formats this phone can open for the AR preview before publishing.
    public var previewOnDevice: Bool {
        switch self {
        case .usdz, .reality, .glb, .gltf, .obj, .stl: return true
        case .fbx: return false
        }
    }

    public static func parse(fileName: String) -> ArModelFormat? {
        let ext = (fileName as NSString).pathExtension.lowercased()
        if ext == "reality" { return .reality }
        return ArModelFormat(rawValue: ext)
    }
}

public enum ArModelImportIssue: String, Error, Equatable, Sendable {
    case unsupportedFormat = "UNSUPPORTED_FORMAT"
    case fileTooLarge = "FILE_TOO_LARGE"
    case tooManyFaces = "TOO_MANY_FACES"
    case externalResources = "EXTERNAL_RESOURCES"
    case malformed = "MALFORMED_MODEL"
}

public struct ArModelInspection: Equatable, Sendable {
    public var format: ArModelFormat
    public var bytes: Int
    public var faceCount: Int?
    public var faceCountVerified: Bool
    public var needsServerConversion: Bool

    public init(format: ArModelFormat, bytes: Int, faceCount: Int?, faceCountVerified: Bool, needsServerConversion: Bool) {
        self.format = format
        self.bytes = bytes
        self.faceCount = faceCount
        self.faceCountVerified = faceCountVerified
        self.needsServerConversion = needsServerConversion
    }
}

public enum ArModelImportPolicy {
    public static let maximumBytes = 50 * 1024 * 1024
    public static let maximumFaces = 300_000
    public static let miniProgramGLBBytes = 10 * 1024 * 1024

    public static func inspect(fileName: String, data: Data) -> Result<ArModelInspection, ArModelImportIssue> {
        guard let format = ArModelFormat.parse(fileName: fileName) else { return .failure(.unsupportedFormat) }
        guard data.count <= maximumBytes else { return .failure(.fileTooLarge) }
        guard !data.isEmpty else { return .failure(.malformed) }
        switch format {
        case .glb:
            guard data.count >= 12, data.prefix(4) == Data("glTF".utf8) else { return .failure(.malformed) }
            let faces = glbFaceCount(data)
            if let faces, faces > maximumFaces { return .failure(.tooManyFaces) }
            return .success(.init(format: format, bytes: data.count, faceCount: faces, faceCountVerified: faces != nil, needsServerConversion: false))
        case .gltf:
            guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return .failure(.malformed) }
            if hasExternalResources(object) { return .failure(.externalResources) }
            let faces = gltfFaceCount(object)
            if let faces, faces > maximumFaces { return .failure(.tooManyFaces) }
            return .success(.init(format: format, bytes: data.count, faceCount: faces, faceCountVerified: faces != nil, needsServerConversion: true))
        case .obj:
            guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else { return .failure(.malformed) }
            let faces = objFaceCount(text)
            if faces > maximumFaces { return .failure(.tooManyFaces) }
            return .success(.init(format: format, bytes: data.count, faceCount: faces, faceCountVerified: true, needsServerConversion: true))
        case .stl:
            let faces = stlFaceCount(data)
            if let faces, faces > maximumFaces { return .failure(.tooManyFaces) }
            return .success(.init(format: format, bytes: data.count, faceCount: faces, faceCountVerified: faces != nil, needsServerConversion: true))
        case .usdz:
            guard data.starts(with: [0x50, 0x4b]) else { return .failure(.malformed) }
            return .success(.init(format: format, bytes: data.count, faceCount: nil, faceCountVerified: false, needsServerConversion: false))
        case .reality:
            return .success(.init(format: format, bytes: data.count, faceCount: nil, faceCountVerified: false, needsServerConversion: false))
        case .fbx:
            return .success(.init(format: format, bytes: data.count, faceCount: nil, faceCountVerified: false, needsServerConversion: true))
        }
    }

    public static func objFaceCount(_ text: String) -> Int {
        var faces = 0
        text.enumerateLines { line, _ in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("f ") || trimmed.hasPrefix("f\t") else { return }
            let verts = trimmed.split(whereSeparator: { $0 == " " || $0 == "\t" }).count - 1
            if verts >= 3 { faces += verts - 2 }
        }
        return faces
    }

    public static func stlFaceCount(_ data: Data) -> Int? {
        if data.count >= 84 {
            let count = data.subdata(in: 80..<84).withUnsafeBytes { $0.load(as: UInt32.self).littleEndian }
            let expected = 84 + Int(count) * 50
            if expected == data.count { return Int(count) }
        }
        guard let text = String(data: data, encoding: .utf8), text.lowercased().contains("facet") else { return nil }
        return text.lowercased().components(separatedBy: "facet ").count - 1
    }

    private static func hasExternalResources(_ object: [String: Any]) -> Bool {
        let buffers = object["buffers"] as? [[String: Any]] ?? []
        let images = object["images"] as? [[String: Any]] ?? []
        for item in buffers + images {
            guard let uri = item["uri"] as? String, !uri.isEmpty else { continue }
            if !uri.hasPrefix("data:") { return true }
        }
        return false
    }

    private static func gltfFaceCount(_ object: [String: Any]) -> Int? {
        guard let meshes = object["meshes"] as? [[String: Any]] else { return nil }
        let accessors = object["accessors"] as? [[String: Any]] ?? []
        var faces = 0
        var saw = false
        for mesh in meshes {
            for primitive in mesh["primitives"] as? [[String: Any]] ?? [] {
                saw = true
                if let index = primitive["indices"] as? Int, accessors.indices.contains(index),
                   let count = accessors[index]["count"] as? Int {
                    faces += count / 3
                } else if let attributes = primitive["attributes"] as? [String: Any],
                          let position = attributes["POSITION"] as? Int, accessors.indices.contains(position),
                          let count = accessors[position]["count"] as? Int {
                    faces += count / 3
                }
            }
        }
        return saw ? faces : nil
    }

    private static func glbFaceCount(_ data: Data) -> Int? {
        guard data.count >= 20 else { return nil }
        let jsonLength = data.subdata(in: 12..<16).withUnsafeBytes { Int($0.load(as: UInt32.self).littleEndian) }
        let jsonStart = 20
        guard jsonLength > 0, jsonStart + jsonLength <= data.count else { return nil }
        let json = data.subdata(in: jsonStart..<(jsonStart + jsonLength))
        guard let object = try? JSONSerialization.jsonObject(with: json) as? [String: Any] else { return nil }
        return gltfFaceCount(object)
    }
}

/// A one-triangle OBJ used only as the on-device sample when Files is awkward on the simulator.
public enum ArModelSample {
    public static let cubeOBJ = """
    o sample
    v -0.5 -0.5  0.5
    v  0.5 -0.5  0.5
    v  0.5  0.5  0.5
    v -0.5  0.5  0.5
    v -0.5 -0.5 -0.5
    v  0.5 -0.5 -0.5
    v  0.5  0.5 -0.5
    v -0.5  0.5 -0.5
    f 1 2 3 4
    f 5 8 7 6
    f 1 5 6 2
    f 2 6 7 3
    f 3 7 8 4
    f 5 1 4 8
    """
}
