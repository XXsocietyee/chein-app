import AVKit
import Combine
import CryptoKit
import SwiftUI

/// Shared by the native board and the receiver of the WebView move transcript.
struct StudioDialRound {
    private(set) var angles = [0, 1, 2]
    private(set) var transcript = ""
    var solved: Bool { angles == [0, 0, 0] }

    @discardableResult mutating func turn(_ index: Int) -> Bool {
        guard angles.indices.contains(index), !solved, transcript.utf8.count < 24 else { return false }
        for slot in [index, (index + 1) % 3] { angles[slot] = (angles[slot] + 1) % 3 }
        transcript += String(index)
        return true
    }

    static func validates(_ transcript: String?) -> Bool {
        guard let transcript, (1...24).contains(transcript.utf8.count) else { return false }
        var round = Self()
        for digit in transcript.utf8 {
            guard round.turn(Int(digit) - 48) else { return false }
        }
        return round.solved
    }

    static let manifest = ExternalGameManifest(id: "studio.dial", name: "方向盘", version: "1.0.0",
        entry: "index.html", sha256: StudioFieldAsset.dial.metadata.sha256, signature: "")

    static func receive(_ bytes: Data, solved: (String) -> Void) -> ExternalGameBridgeResponse {
        var progress = [String: String]()
        return ExternalGameBridgeHandler.handle(rawJSON: bytes, manifest: manifest, progressStore: &progress) { result in
            if result.passed, result.score == nil, let steps = result.digest, validates(steps) { solved(steps) }
        }
    }
}

@MainActor struct StudioFieldDial: View {
    let done: (String) -> Void
    @State private var entry: URL?
    @State private var native = false
    @State private var failed = false
    @State private var round = StudioDialRound()
    @State private var hint = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("让三盘都朝上。每按一次，当前盘和右邻盘各转一格。最右盘的邻盘是左盘。")
            Text("向上 → 右下 → 左下 → 向上").font(.callout)
            if native || voiceOver {
                if failed {
                    Text("互动拨盘暂不可用。请用下方文字拨盘从头完成同一组操作。")
                        .accessibilityIdentifier("studio.dial.fallback")
                }
                ForEach(0..<3, id: \.self) { index in
                    let position = ["左盘", "中盘", "右盘"][index]
                    let direction = ["向上", "右下", "左下"][round.angles[index]]
                    Button("\(position) · \(direction)") {
                        if round.turn(index), round.solved { done(round.transcript) }
                    }.accessibilityIdentifier("studio.dial.\(index)")
                }
                if round.transcript.utf8.count == 24 { Text("请重新排列后再试。") }
                Button("重新排列") { round = StudioDialRound() }
            } else {
                if let entry {
                    ExternalGameSandboxedWebView(entryURL: entry, packageRoot: entry.deletingLastPathComponent(),
                        manifest: StudioDialRound.manifest, onBridgeMessage: { bytes in
                            StudioDialRound.receive(bytes) { steps in
                                if !native, !voiceOver, phase == .active, self.entry == entry { done(steps) }
                            }
                        }, onFailure: {
                            guard self.entry == entry, !native else { return }
                            failed = true
                            native = true
                        })
                        .frame(height: 220).clipShape(RoundedRectangle(cornerRadius: 14))
                        .accessibilityHint(Text(verbatim: StudioFieldAsset.dial.metadata.accessibility))
                } else {
                    ProgressView()
                }
                Button("用文字拨盘") { native = true }.accessibilityIdentifier("studio.dial.text")
            }
            if hint { Text("从初始位置开始，先按两次左盘，再观察还差一格的两个盘。") }
            else { Button("查看提示") { hint = true } }
        }
        .task {
            guard !native && !voiceOver else { native = true; return }
            let url = await StudioFieldAsset.dial.load()
            guard !Task.isCancelled, !native else { return }
            entry = url
            if url == nil { failed = true; native = true }
        }
        .onChange(of: voiceOver) { _, enabled in if enabled { native = true } }
        .onDisappear { entry = nil }
    }
}

struct StudioTapeObservation {
    let moment: Int
    init(prompt: String) {
        moment = Int(Data(SHA256.hash(data: Data(prompt.utf8)))[0]) % 3
    }

    var question: String {
        ["最先亮起的是哪一块？", "第二块亮起的是哪一块？", "最后亮起的是哪一块？"][moment]
    }

    func accepts(_ index: Int) -> Bool { index == [2, 0, 1][moment] }
}

@MainActor struct StudioFieldTape: View {
    let prompt: String
    let done: (String) -> Void
    @State private var player: AVPlayer?
    @State private var transcript = false
    @State private var failed = false
    @State private var wrong = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        let observation = StudioTapeObservation(prompt: prompt)
        VStack(alignment: .leading, spacing: 12) {
            Text(verbatim: observation.question).font(.headline)
            if transcript {
                if failed {
                    Text("视频暂不可用。请阅读逐帧记录，按同一顺序作答。")
                        .accessibilityIdentifier("studio.tape.fallback")
                }
                Text(verbatim: StudioFieldAsset.tape.metadata.accessibility)
            } else {
                if let player, let item = player.currentItem {
                    VideoPlayer(player: player).aspectRatio(16.0 / 9, contentMode: .fit)
                        .onReceive(item.publisher(for: \.status).receive(on: DispatchQueue.main)) { status in
                            if status == .failed { playbackFailed(item) }
                        }
                        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification,
                                                                       object: item)) { _ in playbackFailed(item) }
                    Button("从头播放") {
                        guard phase == .active else { return }
                        player.seek(to: .zero)
                        player.play()
                    }.accessibilityIdentifier("studio.tape.play")
                } else {
                    ProgressView()
                }
                Button("看逐帧记录") {
                    dispose()
                    transcript = true
                }.accessibilityIdentifier("studio.tape.text")
            }
            ForEach(0..<3, id: \.self) { index in
                Button {
                    if observation.accepts(index) { done(String(index)) } else { wrong = true }
                } label: {
                    Text(verbatim: ["左 · 一道纹", "中 · 两道纹", "右 · 三道纹"][index])
                }
                .disabled(!transcript && player == nil)
                .accessibilityIdentifier("studio.tape.\(index)")
            }
            if wrong { Text("对照每块牌的条纹数，再看一次亮起的先后。") }
        }
        .task {
            guard !reduceMotion, !voiceOver, !transcript else { transcript = true; return }
            let url = await StudioFieldAsset.tape.load()
            guard !Task.isCancelled, !transcript else { return }
            guard let url else { failed = true; transcript = true; return }
            let movie = AVPlayer(url: url)
            movie.isMuted = true
            movie.allowsExternalPlayback = false
            player = movie
        }
        .onChange(of: phase) { _, value in if value != .active { player?.pause() } }
        .onChange(of: reduceMotion || voiceOver) { _, enabled in
            if enabled { dispose(); transcript = true }
        }
        .onDisappear { dispose() }
    }

    private func playbackFailed(_ item: AVPlayerItem) {
        guard player?.currentItem === item else { return }
        failed = true
        dispose()
        transcript = true
    }

    private func dispose() {
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
    }
}

@MainActor struct StudioFieldPartners: View {
    let challenge: StudioDuetChallenge
    let done: (String) -> Void
    @State private var linked = false
    @State private var sawTop = false
    @State private var sawBottom = false
    @State private var entry = ""
    @State private var wrong = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 附近双机 (RadioDuet) only while CityPlaySwitch is on; off, the screen-share path is the only one.
            if CityPlaySwitch.admits(.nearbyDuet) {
                Picker("合作方式", selection: $linked) {
                    Text("单人或同屏").tag(false)
                    Text("附近双机").tag(true)
                }.pickerStyle(.segmented) // default-ok: short two-way choice inside a game/studio panel (city-play port)
            }
            if linked && CityPlaySwitch.admits(.nearbyDuet) {
                nearbyDuet
            } else {
                if sawTop { Text("上半张 · \(challenge.top)") }
                else { Button("展开上半张") { sawTop = true } }
                if sawBottom { Text("下半张 · \(challenge.bottom)") }
                else { Button("展开下半张") { sawBottom = true } }
                if sawTop && sawBottom {
                    TextField("从上到下拼成四位数字", text: $entry)
                        .textFieldStyle(.roundedBorder).keyboardType(.numberPad) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                        .onChange(of: entry) { _, value in
                            entry = String(value.filter { $0.isASCII && $0.isNumber }.prefix(4))
                            wrong = false
                        }
                    Button("核对记录") {
                        if challenge.accepts(entry, sawTop: sawTop, sawBottom: sawBottom) { done(entry) }
                        else { wrong = true }
                    }.disabled(entry.count != 4)
                    if wrong { Text("先填上半张的两位数字，再填下半张。") }
                }
            }
        }
    }

    /// `RadioDuet` exists only in Debug (CityPlaySwitch); Release has an empty view here and never reaches it.
    @ViewBuilder private var nearbyDuet: some View {
        #if DEBUG
        RadioDuet(challenge: challenge) { done(challenge.combined) }
        #endif
    }
}
