import AVFoundation
import XCTest
@testable import Questify

final class RadioSoundTests: XCTestCase {
    func testOnlyCompletedBookmarksCanCreateAnEnding() {
        var run = RadioRun()
        XCTAssertNil(RadioSound.finale(for: run))
        run.scene = 9
        run.cue = RadioNarrator.fallback(raining: false, minutes: 10, evidenceCount: 1)
        run.ambience = "雨落窗边"
        XCTAssertNil(RadioSound.finale(for: run))
        run.solve(9, choice: .broadcast)
        XCTAssertEqual(RadioSound.finale(for: run), .ending(.rain, .paper, .broadcast))
        run.cue = RadioNarrator.fallback(raining: true, minutes: 10, evidenceCount: 1)
        run.ending = .letter
        XCTAssertEqual(RadioSound.finale(for: run), .ending(.rain, .relay, .letter))
        run.ambience = "玩家输入"
        XCTAssertNil(RadioSound.finale(for: run))
    }

    func testPremixedEndingsAreDistinctBoundedAndRepeatable() {
        var variants = Set<[Float]>()
        for ambience in RadioSound.Ambience.allCases {
            for lead in [RadioSound.Lead.paper, .relay] {
                for finish in [RadioSound.Finish.broadcast, .letter] {
                    let samples = RadioSound.ending(ambience, lead, finish).render()
                    XCTAssertEqual(samples.count, 17 * RadioSound.rate)
                    XCTAssertEqual(samples.first, 0)
                    XCTAssertEqual(samples.last, 0)
                    XCTAssertTrue(samples.allSatisfy { abs($0) < 0.95 })
                    XCTAssertTrue(variants.insert(samples).inserted)
                }
            }
        }
        XCTAssertTrue(variants.contains(RadioSound.ending(.wind, .paper, .letter).render()))
    }

    func testSeventeenSecondsSurviveWaveFileRoundTrip() throws {
        let samples = RadioSound.ending(.rain, .relay, .broadcast).render()
        let buffer = try XCTUnwrap(RadioSound.buffer(samples))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        defer { try? FileManager.default.removeItem(at: url) }
        do {
            let writer = try AVAudioFile(forWriting: url, settings: buffer.format.settings)
            try writer.write(from: buffer)
        }
        let file = try AVAudioFile(forReading: url)
        XCTAssertEqual(file.length, 408_000)
        XCTAssertEqual(file.processingFormat.sampleRate, 24_000)
        let decoded = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 24_000))
        var pcm: [Float] = []
        while file.framePosition < file.length {
            try file.read(into: decoded)
            guard decoded.frameLength > 0 else { return XCTFail("Unexpected EOF") }
            let channel = try XCTUnwrap(decoded.floatChannelData?[0])
            pcm.append(contentsOf: UnsafeBufferPointer(start: channel, count: Int(decoded.frameLength)))
        }
        XCTAssertEqual(pcm.count, 408_000)
        guard pcm.count == 408_000 else { return }
        for start in stride(from: 0, to: pcm.count, by: 24_000) {
            let window = pcm[start..<(start + 24_000)]
            let rms = sqrt(window.reduce(Float.zero) { $0 + $1 * $1 } / 24_000)
            XCTAssertGreaterThan(rms, 0.01)
            XCTAssertLessThan(rms, 0.2)
        }
    }

    func testRealFilterAttenuatesStaticAndPreservesSignalInsideBand() throws {
        let band = RadioFilterRound.band
        for value in [45.0, 50.0, 55.0] {
            XCTAssertEqual(RadioSound.cutoff(at: value, band: band), 900)
        }
        let buffer = try XCTUnwrap(RadioSound.buffer(RadioSound.monitor.render()))
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        let filter = RadioSound.attachReceiver(to: engine, source: player, format: buffer.format)
        try engine.enableManualRenderingMode(.offline, format: buffer.format, maximumFrameCount: 1024)
        let output = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: 1024))
        try engine.start()
        defer { engine.stop() }
        player.scheduleBuffer(buffer, at: nil, options: .loops)
        player.play()
        // Each 3 s cycle starts with a gap, then the same 620 Hz reference pulse.
        func measure(_ position: Double) throws -> (noise: Float, pulse: Float) {
            filter.frequency = RadioSound.cutoff(at: position, band: band)
            var samples: [Float] = []
            while samples.count < 72_000 {
                let frames = AVAudioFrameCount(min(1024, 72_000 - samples.count))
                let status = try engine.renderOffline(frames, to: output)
                guard status == .success, output.frameLength == frames else { throw CocoaError(.fileReadUnknown) }
                let channel = try XCTUnwrap(output.floatChannelData?[0])
                samples.append(contentsOf: UnsafeBufferPointer(start: channel, count: Int(frames)))
            }
            func rms(_ range: Range<Int>) -> Float {
                sqrt(samples[range].reduce(Float.zero) { $0 + $1 * $1 } / Float(range.count))
            }
            return (rms(9_500..<12_500), rms(4_000..<7_000))
        }
        let far = try measure(0)
        let tuned = try measure(50)
        let farAgain = try measure(100)
        XCTAssertGreaterThan(far.noise, 0.05)
        XCTAssertLessThan(tuned.noise, far.noise / 5)
        XCTAssertGreaterThan(tuned.pulse, 0.035)
        XCTAssertGreaterThan(farAgain.noise, tuned.noise * 5)
    }
}
