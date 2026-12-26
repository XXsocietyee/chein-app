import AVFoundation
import Foundation
import Testing
@testable import L06Messages

/// A short recording as a phone writes it: with a place, a time and the device (QA-589).
private func recording(_ type: AVFileType, name: String) async throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let url = folder.appendingPathComponent(name)
    let writer = try AVAssetWriter(outputURL: url, fileType: type)
    func item(_ identifier: AVMetadataIdentifier, _ value: String) -> AVMetadataItem {
        let item = AVMutableMetadataItem()
        item.identifier = identifier
        item.dataType = kCMMetadataBaseDataType_UTF8 as String
        item.value = value as NSString
        return item
    }
    writer.metadata = [
        item(.quickTimeMetadataLocationISO6709, "+31.2304+121.4737/"), item(.quickTimeUserDataLocationISO6709, "+31.2304+121.4737/"),
        item(.quickTimeMetadataModel, "SyntheticPhone"), item(.quickTimeMetadataCreationDate, "2026-12-26T08:00:00+0800"),
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 64, AVVideoHeightKey: 64,
    ])
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: nil)
    writer.add(input)
    try #require(writer.startWriting())
    writer.startSession(atSourceTime: .zero)
    for frame in 0..<10 {
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(nil, 64, 64, kCVPixelFormatType_32BGRA, nil, &buffer)
        while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 1_000_000) }
        adaptor.append(try #require(buffer), withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 10))
    }
    input.markAsFinished()
    await writer.finishWriting()
    try #require(writer.status == .completed)
    return url
}

@Test func videosLeaveThePhoneWithoutPlaceTimeAndDevice() async throws {
    for (type, name) in [(AVFileType.mp4, "clip.mp4"), (AVFileType.mov, "clip.mov")] {
        let original = try await recording(type, name: name)
        // The file types store the place differently, so the reader decides, not a search for the text.
        #expect(await L06VideoFile.isClean(original) == false)
        let copy = try #require(await L06VideoFile.withoutMetadata(original))
        #expect(copy.lastPathComponent == name)
        let sent = try Data(contentsOf: copy)
        for word in ["+31.2304", "SyntheticPhone", "2026-12-26T08"] { #expect(sent.range(of: Data(word.utf8)) == nil) }
        let length = try await AVURLAsset(url: copy).load(.duration)
        #expect(abs(CMTimeGetSeconds(length) - 1) < 0.15)
        L06VideoFile.remove(copy)
        #expect(!FileManager.default.fileExists(atPath: copy.path))
        try FileManager.default.removeItem(at: original.deletingLastPathComponent())
    }
}

@Test func aFileThatIsNoVideoIsNotSent() async throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
    try Data("no video".utf8).write(to: url)
    #expect(await L06VideoFile.withoutMetadata(url) == nil)
    try FileManager.default.removeItem(at: url)
}
