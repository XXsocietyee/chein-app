import AVFoundation
import XCTest
@testable import Questify

final class StudioFieldMediaTests: XCTestCase {
    #if DEBUG
    private func clip(_ data: Data, offset: Int = 0, total: Int? = nil, suffix: String = "mp4",
                      type: String = "VIDEO", tag: String = String(repeating: "a", count: 64),
                      credit: String = "") -> StudioClipChunk {
        StudioClipChunk(mediaType: type, extension: suffix, offset: offset, total: total ?? data.count,
                        fingerprint: tag, data: data.base64EncodedString(), attribution: credit)
    }

    func testClipKeepsExactObjectIdentityAndRejectsSkippedRepeatedOrOverlongBlocks() throws {
        let size = StudioClipAssembly.block
        let data = Data(repeating: 7, count: size)
        let first = clip(data, total: size + 1)
        var download = StudioClipAssembly()
        XCTAssertThrowsError(try download.append(clip(data, total: StudioClipAssembly.limit + 1)))
        XCTAssertThrowsError(try download.append(clip(data, total: Int.min)))
        XCTAssertThrowsError(try download.append(clip(Data([0]), total: size + 1)))
        try download.append(first)
        XCTAssertEqual(download.offset, size)
        XCTAssertThrowsError(try download.checked())
        for wrong in [
            first, clip(Data([1]), offset: size - 1, total: size + 1),
            clip(Data([1,2]), offset: size, total: size + 2),
            clip(Data([1]), offset: size, total: size + 1, suffix: "m4a", type: "AUDIO"),
            clip(Data([1]), offset: size, total: size + 1, tag: String(repeating: "f", count: 64)),
            clip(Data([1]), offset: size, total: size + 1, credit: "他人")
        ] { XCTAssertThrowsError(try download.append(wrong)) }
        let last = clip(Data([9]), offset: size, total: size + 1)
        try download.append(last)
        XCTAssertTrue(download.complete)
        XCTAssertEqual(download.bytes, data + Data([9]))
        XCTAssertThrowsError(try download.append(last))
        XCTAssertThrowsError(try download.checked())
    }

    func testClipRefusesUntrustedMetadataPlaylistsAndNoncanonicalBytes() throws {
        let bytes = Data("#EXTM3U\n#EXTINF:1\npart.ts".utf8)
        let malformed = StudioClipChunk(mediaType: "AUDIO", extension: "aac", offset: 0, total: 1,
                                       fingerprint: String(repeating: "1", count: 64), data: "AB==", attribution: "")
        for wrong in [
            malformed, clip(bytes, suffix: "../mp4"), clip(bytes, type: "AUDIO"),
            clip(bytes, tag: String(repeating: "A", count: 64)), clip(bytes, credit: "作者\n借用"),
            clip(bytes, credit: String(repeating: "字", count: 301)), clip(bytes, credit: "https://example.invalid")
        ] {
            var download = StudioClipAssembly()
            XCTAssertThrowsError(try download.append(wrong))
        }
        for suffix in ["mp4", "m4a", "mp3", "wav", "aac"] {
            var download = StudioClipAssembly()
            try download.append(clip(bytes, suffix: suffix, type: suffix == "mp4" ? "VIDEO" : "AUDIO"))
            XCTAssertThrowsError(try download.checked())
        }
        for seconds in [-1.0, 0, .nan, .infinity, 30.01] { XCTAssertFalse(StudioClipAssembly.allowed(seconds: seconds)) }
        XCTAssertTrue(StudioClipAssembly.allowed(seconds: 30))
    }

    func testClipBundledMovieAcceptsSelfContainedMediaOnly() throws {
        let bytes = try Data(contentsOf: XCTUnwrap(StudioFieldAsset.tape.verifiedURL()))
        var source = StudioClipAssembly()
        let response = try JSONSerialization.data(withJSONObject: [
            "mediaType": "VIDEO", "extension": "mp4", "total": bytes.count, "offset": 0,
            "data": bytes.base64EncodedString(), "fingerprint": String(repeating: "f", count: 64), "attribution": "原创"
        ])
        try source.append(JSONDecoder().decode(StudioClipChunk.self, from: response))
        XCTAssertEqual(try source.checked().bytes, bytes)
        XCTAssertEqual(try source.checked().credit, "原创")
        let url = try XCTUnwrap(bytes.range(of: Data("url ".utf8)))
        var external = bytes
        external[url.upperBound + 3] = 0
        var alias = bytes
        alias.replaceSubrange(url, with: "alis".utf8)
        for rejected in [external, alias, bytes + bytes, Data(bytes.dropLast())] {
            var download = StudioClipAssembly()
            try download.append(clip(rejected))
            XCTAssertThrowsError(try download.checked())
        }
    }

    // Supply the wire format at the fetch boundary. The normal assembly, custom resource
    // loader, AVFoundation checks, player and completion observers all run unchanged.
    private func wireChunk(_ data: Data, at offset: Int, video: Bool) throws -> StudioClipChunk {
        guard data.indices.contains(offset) else { throw StudioClipFailure.invalid }
        let end = min(offset + StudioClipAssembly.block, data.count)
        let wire = try JSONSerialization.data(withJSONObject: [
            "mediaType": video ? "VIDEO" : "AUDIO", "extension": video ? "mp4" : "wav",
            "total": data.count, "offset": offset, "data": data.subdata(in: offset..<end).base64EncodedString(),
            "fingerprint": String(repeating: "e", count: 64), "attribution": "原创"
        ] as [String: Any])
        return try JSONDecoder().decode(StudioClipChunk.self, from: wire)
    }

    @MainActor
    func testClipPlayerDecodesBundledVideoAndReleasesItAtNaturalEnd() async throws {
        let movie = try Data(contentsOf: XCTUnwrap(StudioFieldAsset.tape.verifiedURL()))
        let playback = StudioClipPlayback()
        defer { playback.stop() }
        let key = playback.begin()
        var requests: [Int] = []
        await playback.start(key, current: { true }) { offset in
            requests.append(offset)
            return try self.wireChunk(movie, at: offset, video: true)
        }
        XCTAssertEqual(requests, [0])
        let player = try XCTUnwrap(playback.player)
        let item = try XCTUnwrap(player.currentItem)
        let asset = try XCTUnwrap(item.asset as? AVURLAsset)
        XCTAssertEqual(asset.url.scheme, "studio-memory")
        XCTAssertFalse(player.allowsExternalPlayback)
        XCTAssertEqual(player.audiovisualBackgroundPlaybackPolicy, .pauses)
        XCTAssertEqual(item.forwardPlaybackEndTime.seconds, 5, accuracy: 0.05)
        XCTAssertTrue(playback.video)
        XCTAssertEqual(playback.credit, "原创")
        let end = expectation(forNotification: AVPlayerItem.didPlayToEndTimeNotification, object: item)
        let output = AVPlayerItemVideoOutput(pixelBufferAttributes: nil)
        item.add(output)
        defer { item.remove(output) }
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(12))
        var frame: CVPixelBuffer?
        while clock.now < deadline, playback.attempt == key, item.status != .failed {
            let time = player.currentTime()
            if time.seconds > 0, output.hasNewPixelBuffer(forItemTime: time) {
                frame = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil)
                if frame != nil { break }
            }
            try await Task.sleep(for: .milliseconds(25))
        }
        let buffer = try XCTUnwrap(frame, "The running AVPlayer produced no decoded video frame")
        XCTAssertEqual(CVPixelBufferGetWidth(buffer), 640)
        XCTAssertEqual(CVPixelBufferGetHeight(buffer), 360)
        await fulfillment(of: [end], timeout: 12)
        // The player's Combine delivery hops to the main queue after AVFoundation posts.
        for _ in 0..<100 where playback.attempt != nil {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertNil(playback.attempt)
        XCTAssertNil(playback.player)
        XCTAssertNil(player.currentItem)
        XCTAssertNil(asset.resourceLoader.delegate)
        XCTAssertNil(playback.fallback)
        XCTAssertTrue(playback.credit.isEmpty)
    }

    // A silent two-second PCM stream crosses a 256 KiB block. No microphone or audible sample.
    private func silentWave() -> Data {
        let size: UInt32 = 48_000 * 2 * 4
        var wave = Data("RIFF".utf8)
        func append<T: FixedWidthInteger>(_ value: T) {
            var number = value.littleEndian
            withUnsafeBytes(of: &number) { wave.append(contentsOf: $0) }
        }
        append(size + 36)
        wave.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(2))
        append(UInt32(48_000))
        append(UInt32(48_000 * 4))
        append(UInt16(4))
        append(UInt16(16))
        wave.append(contentsOf: "data".utf8)
        append(size)
        wave.append(Data(repeating: 0, count: Int(size)))
        return wave
    }

    @MainActor
    func testClipPlayerReadsTwoAudioBlocksAndRevocationStopsTheActualItem() async throws {
        let wave = silentWave()
        let playback = StudioClipPlayback()
        defer { playback.stop() }
        var offsets: [Int] = []
        let key = playback.begin()
        await playback.start(key, current: { true }) { offset in
            offsets.append(offset)
            return try self.wireChunk(wave, at: offset, video: false)
        }
        XCTAssertEqual(offsets, [0, StudioClipAssembly.block])
        XCTAssertFalse(playback.video)
        let player = try XCTUnwrap(playback.player)
        let item = try XCTUnwrap(player.currentItem)
        let asset = try XCTUnwrap(item.asset as? AVURLAsset)
        XCTAssertEqual(asset.url.scheme, "studio-memory")
        XCTAssertEqual(item.forwardPlaybackEndTime.seconds, 2, accuracy: 0.01)
        // Pull decoded PCM from the very same asset without requiring a speaker or an audio route.
        let tracks = try await asset.loadTracks(withMediaType: .audio)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: try XCTUnwrap(tracks.first),
                                              outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM])
        XCTAssertTrue(reader.canAdd(output))
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        let sample = try XCTUnwrap(output.copyNextSampleBuffer())
        XCTAssertGreaterThan(CMSampleBufferGetNumSamples(sample), 0)
        reader.cancelReading()
        XCTAssertTrue(player.currentItem === item)
        playback.revalidate(false)
        XCTAssertNil(playback.attempt)
        XCTAssertNil(playback.player)
        XCTAssertNil(player.currentItem)
        XCTAssertEqual(player.rate, 0)
        XCTAssertNil(asset.resourceLoader.delegate)
        XCTAssertTrue(playback.credit.isEmpty)
        XCTAssertNil(playback.fallback)
    }

    @MainActor
    func testClipDenialDuringFetchDropsOldRunAndDamagedMediaKeepsTheTextOption() async throws {
        let playback = StudioClipPlayback()
        defer { playback.stop() }
        let wave = silentWave()
        var authorized = true
        var offsets: [Int] = []
        let old = playback.begin()
        await playback.start(old, current: { authorized }) { offset in
            offsets.append(offset)
            let block = try self.wireChunk(wave, at: offset, video: false)
            authorized = false
            return block
        }
        XCTAssertEqual(offsets, [0])
        XCTAssertNil(playback.attempt)
        XCTAssertNil(playback.player)
        XCTAssertNil(playback.fallback)
        let newer = playback.begin()
        await playback.start(old, current: { true }) { _ in
            XCTFail("Retired attempts must never fetch a new block")
            throw CancellationError()
        }
        XCTAssertEqual(playback.attempt, newer)
        let truncated = Data(wave.dropLast())
        await playback.start(newer, current: { true }) { offset in
            try self.wireChunk(truncated, at: offset, video: false)
        }
        XCTAssertNil(playback.player)
        XCTAssertNil(playback.attempt)
        XCTAssertNotNil(playback.fallback)
        XCTAssertTrue(playback.credit.isEmpty)

        // A late fetch completing after another tap cannot take over or clear that newer attempt.
        var replacement: UUID?
        let retry = playback.begin()
        XCTAssertNil(playback.fallback)
        await playback.start(retry, current: { true }) { offset in
            let block = try self.wireChunk(wave, at: offset, video: false)
            replacement = playback.begin()
            return block
        }
        let latest = try XCTUnwrap(replacement)
        XCTAssertEqual(playback.attempt, latest)
        // A capability may also expire without causing a SwiftUI change notification.
        await playback.monitor(latest, current: { false })
        XCTAssertNil(playback.attempt)
        XCTAssertNil(playback.player)
        XCTAssertNil(playback.fallback)
    }
    #endif

    func testEmbeddedResourcesAreIntactAndDoNotDependOnRadioFolder() throws {
        for asset in StudioFieldAsset.allCases {
            let file = try XCTUnwrap(asset.verifiedURL())
            XCTAssertTrue(file.path.hasSuffix("/" + asset.path))
            XCTAssertNil(asset.verifiedURL(in: nil))
            XCTAssertNil(asset.verifiedURL(in: file.deletingLastPathComponent()))
        }
        let file = try XCTUnwrap(StudioFieldAsset.dial.verifiedURL())
        let html = try String(contentsOf: file, encoding: .utf8)
        XCTAssertTrue(html.contains(ExternalGameSandboxPolicy.bridgeName))
        XCTAssertTrue(ExternalGameSandboxPolicy.allowsNavigation(to: file,
            packageRoot: file.deletingLastPathComponent(), manifest: StudioDialRound.manifest))
    }

    func testTextBoardAndWebViewUseSameMovesAndRejectTrailingOrInvalidMoves() {
        var board = StudioDialRound()
        XCTAssertFalse(board.turn(-1))
        XCTAssertTrue(board.turn(0))
        XCTAssertEqual(board.angles, [1, 2, 2])
        board.turn(0)
        XCTAssertFalse(board.solved)
        board.turn(2)
        XCTAssertTrue(board.solved)
        XCTAssertFalse(board.turn(0))
        XCTAssertEqual(board.transcript, "002")
        XCTAssertTrue(StudioDialRound.validates("002"))
        XCTAssertTrue(StudioDialRound.validates("200"))
        for invalid in ["", "001", "0020", "02a", "００２", "3", String(repeating: "0", count: 24) + "002"] {
            XCTAssertFalse(StudioDialRound.validates(invalid))
        }
        XCTAssertFalse(StudioDialRound.validates(nil))
    }

    func testBridgeRequiresUnscoredSolvedTranscript() throws {
        var solved = [String]()
        func send(_ payload: [String: String]) throws {
            let data = try JSONSerialization.data(withJSONObject: [
                "apiVersion": "1.0", "action": "submitResult", "payload": payload
            ] as [String: Any])
            _ = StudioDialRound.receive(data) { solved.append($0) }
        }
        try send(["passed": "true", "digest": "231"])
        try send(["passed": "false", "digest": "002"])
        try send(["passed": "true", "digest": "002", "score": "100"])
        try send(["passed": "true"])
        XCTAssertTrue(solved.isEmpty)
        try send(["passed": "true", "digest": "002"])
        try send(["passed": "true", "digest": "200"])
        XCTAssertEqual(solved, ["002", "200"])
    }

    func testTranscriptUsesRightLeftCenterAndHasOneAnswerPerMoment() {
        var moments = Set<Int>()
        for index in 0..<48 {
            let observation = StudioTapeObservation(prompt: "片段 \(index)")
            moments.insert(observation.moment)
            XCTAssertEqual((0..<3).filter(observation.accepts), [[2], [0], [1]][observation.moment])
        }
        XCTAssertEqual(moments, [0, 1, 2])
    }

    func testFieldResultsMatchPublicPromptBytesAndOnlyCompletedInputs() {
        for (prompt, code, index, digits) in [("检查接线盘", "120", 1, "3867"),
                                             ("e\u{0301}👣开场", "102", 2, "4577"),
                                             ("é👣开场", "021", 0, "4379")] {
            var puzzle = RadioBeaconPuzzle(studioPrompt: prompt)
            XCTAssertNil(puzzle.litOrder)
            for signal in puzzle.target { _ = puzzle.tap(signal) }
            XCTAssertEqual(puzzle.litOrder, code)
            XCTAssertTrue(StudioTapeObservation(prompt: prompt).accepts(index))
            XCTAssertEqual(StudioDuetChallenge(prompt: prompt).combined, digits)
        }
        for miss in [44.999, 55.001] {
            var filter = RadioFilterRound()
            XCTAssertFalse(filter.confirm(sample: miss))
            XCTAssertNil(filter.solvedHundredths)
        }
        for (sample, expected) in [(45.0, "4500"), (48.237, "4824"), (55.0, "5500")] {
            var filter = RadioFilterRound()
            XCTAssertTrue(filter.confirm(sample: sample))
            XCTAssertEqual(filter.solvedHundredths, expected)
        }
    }

    func testBeaconNewOrderUsesPublicQuestionAndOriginalKeepsItsOrder() {
        XCTAssertEqual(RadioBeaconPuzzle().target, [.bridge, .rain, .lamp])
        let lesson = "按纸模型里那段回忆发生的先后点亮信标。脚印经过的地方、后来落下的东西和最后亮起的东西，分别对应一个标记。请坐稳在桌边操作。"
        XCTAssertEqual(RadioBeaconPuzzle(studioPrompt: lesson).target, [.bridge, .rain, .lamp])
        var first = Set<String>()
        for index in 0..<48 {
            var puzzle = RadioBeaconPuzzle(studioPrompt: "展品 \(index)")
            let target = puzzle.target
            first.insert(target[0].rawValue)
            XCTAssertEqual(puzzle.tap(target[1]), .wrong)
            XCTAssertEqual(puzzle.tap(target[0]), .lit)
            XCTAssertEqual(puzzle.tap(target[0]), .repeated)
            XCTAssertEqual(puzzle.tap(target[1]), .lit)
            XCTAssertEqual(puzzle.tap(target[2]), .restored)
            XCTAssertTrue(puzzle.solved)
        }
        XCTAssertEqual(first.count, 3)
    }

    func testStudioPairingExcludesOtherQuestionsAndOriginalEpisode() {
        let question = StudioDuetChallenge(prompt: "找回行李单")
        let other = StudioDuetChallenge(prompt: "打开橱窗")
        let room = UUID()
        let invitation = RadioDuetPairing.invitation(room: room, code: "32145678", challenge: question)
        XCTAssertTrue(RadioDuetPairing.accepts(invitation, room: room, code: "32145678", challenge: question))
        XCTAssertFalse(RadioDuetPairing.accepts(invitation, room: room, code: "32145678", challenge: other))
        XCTAssertFalse(RadioDuetPairing.accepts(invitation, room: room, code: "32145678"))
        XCTAssertFalse(RadioDuetPairing.accepts(invitation, room: UUID(), code: "32145678", challenge: question))
        XCTAssertFalse(question.accepts(question.combined, sawTop: true, sawBottom: false))
        XCTAssertFalse(question.accepts("2317", sawTop: true, sawBottom: true))
        XCTAssertTrue(question.accepts(question.combined, sawTop: true, sawBottom: true))
    }

    func testStudioRequiresBothPeerActionsAndRejectsLegacyPackets() throws {
        let question = StudioDuetChallenge(prompt: "车票的两半")
        let room = UUID()
        var a = RadioDuetRound(room: room, role: .tape, challenge: question)
        var b = RadioDuetRound(room: room, role: .schedule, challenge: question)
        var legacy = RadioDuetRound(room: room, role: .schedule)
        XCTAssertThrowsError(try a.receive(legacy.packet()))
        a.share()
        let evidence = try a.packet()
        XCTAssertThrowsError(try legacy.receive(evidence))
        XCTAssertFalse(try b.receive(evidence))
        XCTAssertThrowsError(try b.receive(evidence))
        XCTAssertFalse(b.tune(String(question.top)))
        b.share()
        XCTAssertFalse(try a.receive(b.packet()))
        XCTAssertFalse(a.tune("17"))
        XCTAssertTrue(a.tune(String(question.bottom)))
        XCTAssertFalse(try b.receive(a.packet()))
        XCTAssertFalse(a.solved || b.solved)
        XCTAssertTrue(b.tune(String(question.top)))
        XCTAssertTrue(try a.receive(b.packet()))
        XCTAssertFalse(try b.receive(a.packet()))
        XCTAssertTrue(a.solved && b.solved)
    }

    func testAmbientPreviewContainsAudioWithoutEpisodeEnding() {
        for sound in RadioSound.Ambience.allCases {
            let preview = RadioSound.ambience(sound)
            let samples = preview.render()
            XCTAssertEqual(samples.count, RadioSound.rate * RadioSound.seconds)
            XCTAssertTrue(samples.contains { abs($0) > 0.001 })
            XCTAssertFalse(preview.caption.isEmpty)
            XCTAssertNotEqual(preview.caption, RadioSound.ending(sound, .paper, .letter).caption)
        }
    }
}
