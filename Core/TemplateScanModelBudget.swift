import Foundation

/// What a 显形 model may cost a player's phone (owner 12-18): warn above 100k faces or a 2048 px texture, refuse
/// above 300k faces, a 4096 px texture or 50 MB. Faces and textures are measured on device after import.
public enum TemplateScanModelBudget {
    public static let warnFaces = 100_000
    public static let blockFaces = 300_000
    public static let warnTexturePixels = 2048
    public static let blockTexturePixels = 4096
    public static let blockBytes = TemplateScanAR.maximumModelBytes

    public enum Note: String, Sendable, CaseIterable {
        case faces, texture, bytes
        public var warnKey: String { "scanAR.budget.warn." + rawValue }
        public var blockKey: String { "scanAR.budget.block." + rawValue }
    }
    public enum Verdict: Equatable, Sendable {
        case fine
        case heavy([Note])
        case blocked(Note)
    }
    public struct Measure: Equatable, Sendable {
        public var faces: Int
        /// Longest edge of the largest texture; nil when the file's textures cannot be read (`.reality`).
        public var longestTexture: Int?
        public var bytes: Int
        public init(faces: Int, longestTexture: Int?, bytes: Int) {
            self.faces = faces; self.longestTexture = longestTexture; self.bytes = bytes
        }
    }

    public static func verdict(_ measure: Measure) -> Verdict {
        if measure.bytes > blockBytes { return .blocked(.bytes) }
        if measure.faces > blockFaces { return .blocked(.faces) }
        if let texture = measure.longestTexture, texture > blockTexturePixels { return .blocked(.texture) }
        var notes: [Note] = []
        if measure.faces > warnFaces { notes.append(.faces) }
        if let texture = measure.longestTexture, texture > warnTexturePixels { notes.append(.texture) }
        return notes.isEmpty ? .fine : .heavy(notes)
    }
}

/// The stored (uncompressed, 64-byte aligned) zip that a USDZ is, read entry by entry from the local headers.
/// Enough to find the root layer and the texture bytes; anything a USDZ may not contain fails closed.
public enum USDZArchive {
    public struct Entry: Equatable, Sendable {
        public let name: String
        public let range: Range<Int>
    }
    public enum Failure: Error, Equatable { case notZip, compressed, truncated, noRootLayer, unsafeName }

    public static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "exr", "avif"]

    public static func isZip(_ data: Data) -> Bool { data.count >= 4 && u32(data, 0) == 0x04034B50 }

    public static func entries(_ data: Data) throws -> [Entry] {
        guard isZip(data) else { throw Failure.notZip }
        var offset = 0, out: [Entry] = []
        while offset + 30 <= data.count, u32(data, offset) == 0x04034B50 {
            let flags = u16(data, offset + 6), method = u16(data, offset + 8)
            guard method == 0 else { throw Failure.compressed }
            guard flags & 0x08 == 0 else { throw Failure.truncated }
            let size = Int(u32(data, offset + 18)), nameLength = Int(u16(data, offset + 26)), extra = Int(u16(data, offset + 28))
            let nameStart = offset + 30, start = nameStart + nameLength + extra, end = start + size
            guard end <= data.count, start <= end else { throw Failure.truncated }
            let name = String(decoding: data.subdata(in: (data.startIndex + nameStart)..<(data.startIndex + nameStart + nameLength)), as: UTF8.self)
            guard !name.hasPrefix("/"), !name.split(separator: "/").contains("..") else { throw Failure.unsafeName }
            out.append(Entry(name: name, range: start..<end))
            offset = end
        }
        guard let first = out.first, ["usdc", "usda", "usd"].contains(ext(first.name)) else { throw Failure.noRootLayer }
        return out
    }

    public static func textures(_ data: Data) throws -> [Entry] {
        try entries(data).filter { imageExtensions.contains(ext($0.name)) }
    }

    static func ext(_ name: String) -> String { name.split(separator: ".").last.map { $0.lowercased() } ?? "" }
    private static func u16(_ data: Data, _ at: Int) -> UInt16 {
        UInt16(data[data.startIndex + at]) | UInt16(data[data.startIndex + at + 1]) << 8
    }
    private static func u32(_ data: Data, _ at: Int) -> UInt32 {
        (0..<4).reduce(0) { $0 | UInt32(data[data.startIndex + at + $1]) << ($1 * 8) }
    }
}
