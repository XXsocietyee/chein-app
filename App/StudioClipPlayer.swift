#if DEBUG
import AVKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

struct StudioClipChunk: Decodable, Sendable {
    let mediaType: String
    let `extension`: String
    let offset: Int
    let total: Int
    let fingerprint: String
    let data: String
    let attribution: String
}

enum StudioClipFailure: Error { case invalid }

/// Fingerprint identifies the server's immutable object version. It is not a file hash.
struct StudioClipAssembly {
    static let block = 256 * 1024
    static let limit = 10 * 1024 * 1024
    private var first: StudioClipChunk?
    private(set) var bytes = Data()
    var offset: Int { bytes.count }
    var complete: Bool { first?.total == offset }

    mutating func append(_ chunk: StudioClipChunk) throws {
        guard (1...Self.limit).contains(chunk.total), offset < chunk.total, chunk.offset == offset else {
            throw StudioClipFailure.invalid
        }
        let size = min(Self.block, chunk.total - offset)
        guard chunk.data.utf8.count == (size + 2) / 3 * 4,
              let part = Data(base64Encoded: chunk.data), part.count == size,
              part.base64EncodedString() == chunk.data else { throw StudioClipFailure.invalid }
        if let first {
            guard chunk.total == first.total, chunk.fingerprint == first.fingerprint,
                  chunk.mediaType == first.mediaType, chunk.extension == first.extension,
                  chunk.attribution.utf8.elementsEqual(first.attribution.utf8) else { throw StudioClipFailure.invalid }
        } else {
            guard (chunk.mediaType == "VIDEO" && chunk.extension == "mp4") ||
                    (chunk.mediaType == "AUDIO" && ["mp3", "m4a", "aac", "wav"].contains(chunk.extension)),
                  chunk.fingerprint.utf8.count == 64,
                  chunk.fingerprint.utf8.allSatisfy({ (48...57).contains($0) || (97...102).contains($0) }),
                  chunk.attribution.unicodeScalars.count <= 300,
                  chunk.attribution.range(of: #"(?i)[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]|://|www\.|(?:https?|file|data|mailto):"#,
                                          options: .regularExpression) == nil else { throw StudioClipFailure.invalid }
            first = chunk
            bytes.reserveCapacity(chunk.total)
        }
        bytes.append(part)
    }

    func checked() throws -> (bytes: Data, suffix: String, credit: String) {
        guard complete, let first else { throw StudioClipFailure.invalid }
        let ok: Bool
        switch first.extension {
        case "mp4", "m4a": ok = StudioClipMovie.selfContained(bytes)
        case "wav":
            ok = bytes.count >= 44 && bytes.starts(with: "RIFF".utf8) && bytes[8..<12].elementsEqual("WAVE".utf8) &&
                 bytes[4..<8].reversed().reduce(0, { $0 * 256 + Int($1) }) == bytes.count - 8
        case "aac", "mp3":
            let h = bytes.prefix(10)
            var i = 0
            if h.starts(with: "ID3".utf8) {
                guard h.count == 10, (2...4).contains(h[3]), h[6...9].allSatisfy({ $0 < 128 })
                else { throw StudioClipFailure.invalid }
                i = 10 + h[6...9].reduce(0) { $0 * 128 + Int($1) }
                if h[3] == 4 && h[5] & 16 != 0 { i += 10 }
            }
            guard bytes.count >= i + 7, bytes[i] == 0xff else { throw StudioClipFailure.invalid }
            let header = bytes[i+1], rate = bytes[i+2]
            if first.extension == "aac" {
                let length = (Int(bytes[i+3] & 3) << 11) + (Int(bytes[i+4]) << 3) + Int(bytes[i+5] >> 5)
                ok = header & 0xf6 == 0xf0 && (rate >> 2) & 15 < 13 && length > 7 && length <= bytes.count - i
            } else {
                ok = header & 0xe6 == 0xe2 && header & 0x18 != 8 &&
                     (1...14).contains(rate >> 4) && rate & 0x0c != 0x0c
            }
        default: ok = false
        }
        guard ok else { throw StudioClipFailure.invalid }
        return (bytes, first.extension, first.attribution)
    }

    static func allowed(seconds: Double) -> Bool { seconds.isFinite && seconds > 0 && seconds <= 30 }
}

/// Unfragmented ISO media only. Walk actual box boundaries, never match strings in sample bytes.
/// Each track must have exactly one local data reference, with no alias, URL payload or siblings.
private enum StudioClipMovie {
    static func selfContained(_ data: Data) -> Bool {
        typealias Box = (name: String, body: Range<Int>)
        func boxes(_ range: Range<Int>) -> [Box]? {
            var cursor = range.lowerBound
            var list = [Box]()
            while cursor < range.upperBound {
                guard list.count < 128, range.upperBound - cursor >= 8 else { return nil }
                let size = data[cursor..<cursor+4].reduce(0) { $0 * 256 + Int($1) }
                let name = String(decoding: data[cursor+4..<cursor+8], as: UTF8.self)
                guard size >= 8, size <= range.upperBound - cursor else { return nil }
                list.append((name, (cursor + 8)..<(cursor + size)))
                cursor += size
            }
            return list
        }
        func only(_ name: String, in list: [Box]) -> Range<Int>? {
            let found = list.filter { $0.name == name }
            return found.count == 1 ? found[0].body : nil
        }
        guard let top = boxes(data.indices), top.first?.name == "ftyp",
              top.allSatisfy({ ["ftyp", "moov", "mdat", "wide", "free", "skip"].contains($0.name) }),
              let brand = only("ftyp", in: top), brand.count >= 8, brand.count.isMultiple(of: 4),
              ["isom", "iso2", "iso4", "iso5", "iso6", "mp41", "mp42", "avc1", "M4A ", "M4V "]
                .contains(String(decoding: data[brand].prefix(4), as: UTF8.self)),
              let payload = only("mdat", in: top), !payload.isEmpty,
              let movie = only("moov", in: top), let content = boxes(movie),
              content.allSatisfy({ !["rmra", "rmda", "cmov", "mvex", "rdrf"].contains($0.name) }) else { return false }
        let tracks = content.filter { $0.name == "trak" }
        guard !tracks.isEmpty else { return false }
        let local: [UInt8] = [0,0,0,0, 0,0,0,1, 0,0,0,12, 117,114,108,32, 0,0,0,1]
        for track in tracks {
            var body = track.body
            for name in ["mdia", "minf", "dinf", "dref"] {
                guard let list = boxes(body), let child = only(name, in: list) else { return false }
                body = child
            }
            guard data[body].elementsEqual(local) else { return false }
        }
        return true
    }
}

/// AVFoundation receives only one process-local, random resource. No user-supplied URL,
/// redirects, playlists, files, caches or network fallback. The loader is retained for one run.
private final class StudioClipResource: NSObject, AVAssetResourceLoaderDelegate {
    let url: URL
    private let bytes: Data
    private let contentType: String

    init(bytes: Data, suffix: String) throws {
        guard let url = URL(string: "studio-memory:/\(UUID().uuidString).\(suffix)"),
              let type = UTType(filenameExtension: suffix) else { throw StudioClipFailure.invalid }
        self.url = url
        self.bytes = bytes
        contentType = type.identifier
    }

    func resourceLoader(_ resourceLoader: AVAssetResourceLoader,
                        shouldWaitForLoadingOfRequestedResource request: AVAssetResourceLoadingRequest) -> Bool {
        guard request.request.url == url, !request.isCancelled else { return false }
        if let info = request.contentInformationRequest {
            info.contentType = contentType
            info.contentLength = Int64(bytes.count)
            info.isByteRangeAccessSupported = true
        }
        if let part = request.dataRequest {
            let cursor = max(part.requestedOffset, part.currentOffset)
            guard part.requestedOffset >= 0, cursor <= Int64(bytes.count), part.requestedLength >= 0 else { return false }
            let start = Int(cursor)
            let remaining = bytes.count - start
            let supplied = start - Int(part.requestedOffset)
            let count = part.requestsAllDataToEndOfResource ? remaining : min(remaining, max(0, part.requestedLength - supplied))
            if count > 0 { part.respond(with: bytes.subdata(in: start..<(start + count))) }
        }
        request.finishLoading()
        return true
    }
}

@MainActor struct StudioClipPlayer: View {
    let current: () -> Bool
    let fetch: (Int) async throws -> StudioClipChunk
    @Environment(\.scenePhase) private var phase
    @StateObject private var playback = StudioClipPlayback()

    private var authorized: Bool { current() && phase == .active }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if playback.attempt != nil {
                if let player = playback.player {
                    if playback.video {
                        VideoPlayer(player: player).aspectRatio(16.0 / 9, contentMode: .fit)
                    }
                    if !playback.credit.isEmpty { Text(verbatim: playback.credit).font(.caption) }
                    Button("停止播放") { playback.stop() }
                        .accessibilityIdentifier("studio.clip.stop")
                } else {
                    Button("取消加载") { playback.stop() }.accessibilityIdentifier("studio.clip.cancel")
                }
            } else {
                Button("播放本场片段") {
                    if authorized { playback.begin() }
                }
                .disabled(!authorized)
                .accessibilityIdentifier("studio.clip.play")
                playback.fallback?.font(.footnote).accessibilityIdentifier("studio.clip.fallback")
            }
        }
        .task(id: playback.attempt) { [key = playback.attempt] in
            if let key { await playback.start(key, current: { authorized }, fetch: fetch) }
        }
        .task(id: playback.attempt) { [key = playback.attempt] in
            if let key { await playback.monitor(key, current: { authorized }) }
        }
        .onChange(of: authorized) { _, valid in playback.revalidate(valid) }
        .onDisappear { playback.stop() }
    }
}

/// Tie the transport, media loader and end notifications to one attempt. Even a short
/// clip can finish before SwiftUI mounts its stop button, so subscribe before play().
@MainActor final class StudioClipPlayback: ObservableObject {
    @Published private(set) var attempt: UUID?
    @Published private(set) var player: AVPlayer?
    @Published private(set) var fallback: Text?
    private(set) var video = false
    private(set) var credit = ""
    private var source: StudioClipResource?
    private var asset: AVURLAsset?
    private let lifecycle = NativeAudioLifecycleObservation(notifications: .default)
    private var observations = Set<AnyCancellable>()

    @discardableResult func begin() -> UUID {
        stop()
        let key = UUID()
        attempt = key
        return key
    }

    func revalidate(_ valid: Bool) {
        if !valid { stop() }
    }

    func monitor(_ key: UUID, current: () -> Bool) async {
        // An account or stage can expire without a view update.
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(90))
        while !Task.isCancelled && attempt == key {
            guard current() else { stop(); return }
            guard clock.now < deadline, player?.currentItem?.status != .failed else { stop(error: true); return }
            try? await Task.sleep(for: .milliseconds(200))
        }
    }

    func start(_ key: UUID, current: () -> Bool, fetch: (Int) async throws -> StudioClipChunk) async {
        func check() throws {
            guard !Task.isCancelled, attempt == key, current() else { throw CancellationError() }
        }
        do {
            try check()
            lifecycle.observe { [weak self] signal in
                if let self, attempt == key, PlatformAudioLifecyclePolicy.action(for: signal, ownsConfiguration: false) == .stop {
                    stop()
                }
            }
            var assembly = StudioClipAssembly()
            repeat {
                try check()
                let part = try await fetch(assembly.offset)
                try check()
                try assembly.append(part)
            } while !assembly.complete
            let clip = try assembly.checked()
            let resource = try StudioClipResource(bytes: clip.bytes, suffix: clip.suffix)
            let local = AVURLAsset(url: resource.url, options: [
                AVURLAssetReferenceRestrictionsKey: NSNumber(value: AVAssetReferenceRestrictions.forbidAll.rawValue),
                AVURLAssetPreferPreciseDurationAndTimingKey: true
            ])
            local.resourceLoader.setDelegate(resource, queue: DispatchQueue(label: "studio.clip.memory"))
            source = resource
            asset = local
            let (duration, playable, protected, tracks) = try await local.load(.duration, .isPlayable, .hasProtectedContent, .tracks)
            try check()
            let movie = clip.suffix == "mp4"
            guard playable, !protected, StudioClipAssembly.allowed(seconds: duration.seconds),
                  tracks.filter({ $0.mediaType == .video }).count == (movie ? 1 : 0),
                  movie || tracks.contains(where: { $0.mediaType == .audio }),
                  [.ambient, .soloAmbient, .playback].contains(AVAudioSession.sharedInstance().category)
            else { throw StudioClipFailure.invalid }
            let item = AVPlayerItem(asset: local)
            item.forwardPlaybackEndTime = duration
            let next = AVPlayer(playerItem: item)
            next.allowsExternalPlayback = false
            next.audiovisualBackgroundPlaybackPolicy = .pauses
            try check()
            for name in [AVPlayerItem.didPlayToEndTimeNotification, AVPlayerItem.failedToPlayToEndTimeNotification,
                         AVPlayerItem.playbackStalledNotification] {
                NotificationCenter.default.publisher(for: name, object: item).receive(on: DispatchQueue.main)
                    .sink { [weak self] _ in
                        guard let self, attempt == key else { return }
                        stop(error: name != AVPlayerItem.didPlayToEndTimeNotification)
                    }.store(in: &observations)
            }
            credit = clip.credit
            video = movie
            player = next
            next.play()
        } catch {
            if attempt == key { stop(error: !(error is CancellationError)) }
        }
    }

    func stop() { stop(error: false) }

    private func stop(error: Bool) {
        attempt = nil
        observations.removeAll()
        lifecycle.invalidate()
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
        asset?.cancelLoading()
        asset?.resourceLoader.setDelegate(nil, queue: nil)
        asset = nil
        source = nil
        credit = ""
        video = false
        fallback = error ? Text("片段无法播放，可继续使用文字线索。") : nil
    }
}
#endif
