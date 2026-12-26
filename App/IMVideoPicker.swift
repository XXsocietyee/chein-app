import Foundation
import L06Messages
import UniformTypeIdentifiers

/// A user-selected system document only; no directory enumeration, URL fetch, execution or implicit upload.
@MainActor enum IMVideoPicker {
    static var types: [UTType] { [.mpeg4Movie, .quickTimeMovie] }
    /// The bytes of a copy without place, time and device (QA-589); a file that can't be rewritten is not read.
    static func read(_ url: URL, policy: IMVideoPolicy) async throws -> IMVideoSelection {
        try policy.validate()
        guard url.isFileURL else { throw IMVideoFailure.invalid }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true, let size = values.fileSize,
              size > 0, size <= policy.maximumSourceBytes else { throw IMVideoFailure.invalid }
        guard let copy = await L06VideoFile.withoutMetadata(url) else { throw IMVideoFailure.invalid }
        defer { L06VideoFile.remove(copy) }
        let copySize = try copy.resourceValues(forKeys: [.fileSizeKey]).fileSize
        let input = try FileHandle(forReadingFrom: copy); defer { try? input.close() }
        var bytes = Data()
        while let chunk = try input.read(upToCount: 64 * 1024), !chunk.isEmpty {
            guard bytes.count + chunk.count <= policy.maximumSourceBytes else { throw IMVideoFailure.invalid }
            bytes.append(chunk)
        }
        guard !bytes.isEmpty, bytes.count == copySize else { throw IMVideoFailure.invalid }
        return try IMVideoSelection(name: url.lastPathComponent, bytes: bytes, policy: policy)
    }
}
