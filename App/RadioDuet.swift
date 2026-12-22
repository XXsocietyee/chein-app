import Foundation
import CryptoKit
import SwiftUI
import CheinDesign
#if DEBUG
// 附近双机 is compiled only where CityPlaySwitch is on (Debug), so a Release app holds no MultipeerConnectivity
// code and needs no local-network purpose string or Bonjour service. The pairing and round logic stay testable.
import MultipeerConnectivity
#endif

/// Only the public scene question seeds this local puzzle. Never send the prompt,
/// authored evidence, answers or a stable story identifier to nearby devices.
struct StudioDuetChallenge: Equatable, Sendable {
    fileprivate let seed: Data
    init(prompt: String) { seed = Data(SHA256.hash(data: Data(prompt.utf8))) }
    var top: Int { 30 + Int(seed[0]) % 30 }
    var bottom: Int { 60 + Int(seed[1]) % 30 }
    var combined: String { "\(top)\(bottom)" }

    func accepts(_ entry: String, sawTop: Bool, sawBottom: Bool) -> Bool {
        sawTop && sawBottom && entry == combined
    }
}

enum RadioDuetPairing {
    static func valid(_ code: String) -> Bool {
        code.count == 8 && code.utf8.allSatisfy { (48...57).contains($0) }
    }

    static func invitation(room: UUID, code: String, challenge: StudioDuetChallenge? = nil) -> Data {
        let scope = Data((room.uuidString + code).utf8)
        guard let challenge else { return scope }
        return Data(SHA256.hash(data: scope + challenge.seed))
    }

    static func accepts(_ context: Data?, room: UUID, code: String, challenge: StudioDuetChallenge? = nil) -> Bool {
        valid(code) && context == invitation(room: room, code: code, challenge: challenge)
    }

    static func newCode() -> String { String(Int.random(in: 10_000_000...99_999_999)) }

    /// The first four digits of the code are broadcast, so the host allows at most `maxWrongTries` wrong
    /// invitations per code and then makes a new code (review 12-22).
    struct Attempts: Equatable {
        static let maxWrongTries = 5
        private(set) var wrong = 0
        /// Records one wrong invitation. True when the code must be replaced; the count then starts again.
        mutating func recordWrong() -> Bool {
            wrong += 1
            guard wrong >= Self.maxWrongTries else { return false }
            wrong = 0
            return true
        }
        mutating func reset() { wrong = 0 }
    }
}

/// Local play only. Each peer owns one half. A remote packet never changes our dial.
struct RadioDuetRound {
    enum Role: String, Codable {
        case tape, schedule
        var partner: Self { self == .tape ? .schedule : .tape }
        var clue: String { self == .tape ? "母带背面写着 23" : "播出单上写着 17" }
        var missing: Int { self == .tape ? 17 : 23 }
    }

    struct Packet: Codable {
        let version: Int
        let room: UUID
        let role: Role
        let serial: UInt64
        let shared: Bool
        let dial: Int?
        let confirmed: Bool
        let message: String?
    }

    let room: UUID
    let role: Role
    let challenge: StudioDuetChallenge?
    private(set) var shared = false
    private(set) var partnerShared = false
    private(set) var tuned = false
    private(set) var partnerTuned = false
    private(set) var partnerConfirmed = false
    private(set) var messages: [String] = []
    private var sent: UInt64 = 0
    private var received: UInt64 = 0

    init(room: UUID, role: Role, challenge: StudioDuetChallenge? = nil) {
        self.room = room
        self.role = role
        self.challenge = challenge
    }

    var version: Int { challenge == nil ? 1 : 2 }
    func clue(for holder: Role) -> String {
        guard let challenge else { return holder.clue }
        return holder == .tape ? "上半张 · \(challenge.top)" : "下半张 · \(challenge.bottom)"
    }
    private func missing(for holder: Role) -> Int {
        guard let challenge else { return holder.missing }
        return holder == .tape ? challenge.bottom : challenge.top
    }

    var canTune: Bool { shared && partnerShared && !tuned }
    var solved: Bool { tuned && partnerTuned && partnerConfirmed }

    mutating func share() { shared = true }
    mutating func tune(_ digits: String) -> Bool {
        guard canTune, digits == String(missing(for: role)) else { return false }
        tuned = true
        return true
    }

    static func validMessage(_ text: String) -> Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        text.count <= 100 && text.utf8.count <= 400 &&
        !text.unicodeScalars.contains { CharacterSet.controlCharacters.contains($0) }
    }

    mutating func packet(message: String? = nil) throws -> Data {
        if let message, !Self.validMessage(message) { throw Failure.invalid }
        sent += 1
        return try JSONEncoder().encode(Packet(version: version, room: room, role: role, serial: sent,
            shared: shared, dial: tuned ? missing(for: role) : nil, confirmed: tuned && partnerTuned, message: message))
    }

    mutating func append(_ message: String, local: Bool) {
        messages.append((local ? "我  " : "队友  ") + message)
        if messages.count > 20 { messages.removeFirst() }
    }

    enum Failure: Error { case invalid }

    /// Monotonic snapshots survive an interrupted exchange. Acknowledge the other dial once.
    mutating func receive(_ data: Data) throws -> Bool {
        guard data.count <= 1024,
              let frame = try? JSONDecoder().decode(Packet.self, from: data),
              frame.version == version, frame.room == room, frame.role == role.partner,
              frame.serial > received, !partnerShared || frame.shared,
              !partnerTuned || frame.dial != nil, !partnerConfirmed || frame.confirmed,
              frame.dial == nil || (shared && frame.shared && frame.dial == missing(for: role.partner)),
              !frame.confirmed || (tuned && frame.dial != nil),
              frame.message.map(Self.validMessage) ?? true else { throw Failure.invalid }
        let reply = tuned && !partnerTuned && frame.dial != nil
        received = frame.serial
        partnerShared = frame.shared
        partnerTuned = frame.dial != nil
        partnerConfirmed = frame.confirmed
        if let message = frame.message { append(message, local: false) }
        return reply
    }
}

#if DEBUG
@MainActor
final class RadioDuetLink: NSObject, ObservableObject {
    enum Phase { case idle, searching, connected, paused }
    private static let service = "cy-radio-duet"
    private let local = MCPeerID(displayName: "Radio-" + UUID().uuidString.prefix(8))
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    private var candidate: MCPeerID?
    private var partner: MCPeerID?
    private var timeout: Task<Void, Never>?
    private var challenge: StudioDuetChallenge?
    private var attempts = RadioDuetPairing.Attempts()

    @Published private(set) var phase = Phase.idle
    @Published private(set) var code = ""
    @Published private(set) var round: RadioDuetRound?
    @Published private(set) var hint = ""

    func start(host: Bool, input: String, challenge: StudioDuetChallenge? = nil) {
        guard phase == .idle else { return }
        self.challenge = challenge
        attempts.reset()
        if host {
            code = RadioDuetPairing.newCode()
            round = .init(room: UUID(), role: .tape, challenge: challenge)
        } else {
            guard RadioDuetPairing.valid(input) else { return }
            code = input
        }
        connect()
    }

    func connect() {
        guard phase == .paused || phase == .idle else { return }
        let link = MCSession(peer: local, securityIdentity: nil, encryptionPreference: .required)
        session = link
        link.delegate = self
        phase = .searching
        hint = ""
        if let round, round.role == .tape {
            let info = ["v": String(round.version), "room": round.room.uuidString, "prefix": String(code.prefix(4))]
            let host = MCNearbyServiceAdvertiser(peer: local, discoveryInfo: info, serviceType: Self.service)
            advertiser = host
            host.delegate = self
            host.startAdvertisingPeer()
        } else {
            let guest = MCNearbyServiceBrowser(peer: local, serviceType: Self.service)
            browser = guest
            guest.delegate = self
            guest.startBrowsingForPeers()
        }
        timeout = Task { [weak self] in
            do { try await Task.sleep(nanoseconds: 60_000_000_000) } catch { return }
            self?.pause("没有连上，请核对配对码和两台手机的本地网络权限。")
        }
    }

    private func stopDiscovery() {
        timeout?.cancel()
        timeout = nil
        advertiser?.stopAdvertisingPeer()
        advertiser?.delegate = nil
        advertiser = nil
        browser?.stopBrowsingForPeers()
        browser?.delegate = nil
        browser = nil
    }

    func pause(_ message: String = "信号中断。请和队友在原页面重新连接。") {
        guard phase != .idle else { return }
        stopDiscovery()
        session?.delegate = nil
        session?.disconnect()
        session = nil
        candidate = nil
        phase = .paused
        hint = message
    }

    /// Too many wrong invitations: drop this code, advertise a new one in the same room.
    private func renewCode() {
        guard let round, round.role == .tape else { return }
        stopDiscovery()
        session?.delegate = nil
        session?.disconnect()
        session = nil
        candidate = nil
        attempts.reset()
        code = RadioDuetPairing.newCode()
        phase = .paused
        connect()
        hint = "配对码已更换：错误尝试过多。请把新的配对码告诉队友。"
    }

    func leave() {
        pause()
        phase = .idle
        partner = nil
        round = nil
        challenge = nil
        code = ""
        hint = ""
    }

    func share() {
        guard phase == .connected else { return }
        round?.share()
        send()
    }

    func tune(_ digits: String) {
        guard phase == .connected else { return }
        guard round?.tune(digits) == true else {
            hint = challenge == nil ? "还是杂音。母带记小时，播出单记分钟，填入队友那一半。" : "请核对队友发来的两位数字。"
            return
        }
        hint = ""
        send()
    }

    @discardableResult func send(_ text: String? = nil) -> Bool {
        guard phase == .connected, let session, let partner else { return false }
        do {
            guard let bytes = try round?.packet(message: text) else { return false }
            try session.send(bytes, toPeers: [partner], with: .reliable)
            if let text { round?.append(text, local: true) }
            return true
        } catch {
            pause()
            return false
        }
    }
}

extension RadioDuetLink: MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate {
    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID,
                                withContext context: Data?, invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        Task { @MainActor [weak self] in
            guard let self, self.advertiser === advertiser, let session = self.session,
                  self.phase == .searching, self.candidate == nil, self.partner == nil || self.partner == peerID,
                  let room = self.round?.room else {
                invitationHandler(false, nil)
                return
            }
            guard RadioDuetPairing.accepts(context, room: room, code: self.code, challenge: self.challenge) else {
                invitationHandler(false, nil)
                if self.attempts.recordWrong() { self.renewCode() }
                return
            }
            self.candidate = peerID
            invitationHandler(true, session)
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID,
                             withDiscoveryInfo info: [String: String]?) {
        Task { @MainActor [weak self] in
            guard let self, self.browser === browser, let session = self.session,
                  self.phase == .searching, self.candidate == nil, self.partner == nil || self.partner == peerID,
                  info?["v"] == (self.challenge == nil ? "1" : "2"), info?["prefix"] == String(self.code.prefix(4)),
                  let id = info?["room"], let room = UUID(uuidString: id),
                  self.partner == nil || self.round?.room == room else { return }
            self.candidate = peerID
            if self.partner == nil { self.round = .init(room: room, role: .schedule, challenge: self.challenge) }
            let invitation = RadioDuetPairing.invitation(room: room, code: self.code, challenge: self.challenge)
            browser.invitePeer(peerID, to: session, withContext: invitation, timeout: 15)
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {}

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: Error) {
        Task { @MainActor [weak self] in
            if self?.browser === browser { self?.pause("无法搜索队友，请检查本地网络权限。") }
        }
    }

    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: Error) {
        Task { @MainActor [weak self] in
            if self?.advertiser === advertiser { self?.pause("无法建立连接，请检查本地网络权限。") }
        }
    }
}

extension RadioDuetLink: MCSessionDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        Task { @MainActor [weak self] in
            guard let self, self.session === session, self.candidate == peerID else { return }
            switch state {
            case .connected:
                self.stopDiscovery()
                self.partner = peerID
                self.phase = .connected
                self.send()
            case .notConnected:
                self.pause()
            default: break
            }
        }
    }

    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        guard data.count <= 1024 else { return }
        Task { @MainActor [weak self] in
            guard let self, self.session === session, self.candidate == peerID else { return }
            if (try? self.round?.receive(data)) == true { self.send() }
        }
    }

    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) { stream.close() }
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName name: String, fromPeer peerID: MCPeerID, with progress: Progress) { progress.cancel() }
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName name: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

@MainActor
struct RadioDuet: View {
    var challenge: StudioDuetChallenge? = nil
    let onSolved: () -> Void
    @StateObject private var link = RadioDuetLink()
    @Environment(\.scenePhase) private var scenePhase
    @State private var code = ""
    @State private var input = ""
    @State private var message = ""
    @State private var submitted = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if link.phase == .idle {
                Text("两人各用一部手机，靠近后打开无线局域网和蓝牙。")
                Button(challenge == nil ? "建立电台" : "建立连接") { link.start(host: true, input: "", challenge: challenge) }
                    .buttonStyle(.cheinPrimary)
                HStack {
                    TextField("队友的 8 位配对码", text: $code)
                        .keyboardType(.numberPad)
                        .onChange(of: code) { _, value in code = String(value.filter { $0.isASCII && $0.isNumber }.prefix(8)) }
                    Button("加入") { link.start(host: false, input: code, challenge: challenge) }.disabled(code.count != 8)
                }
            } else {
                if link.phase != .connected {
                    Text("配对码  \(link.code)").font(.title2.monospacedDigit())
                    if link.phase == .searching {
                        ProgressView(link.round?.role == .tape ? "等队友输入配对码" : "正在寻找队友")
                    } else if link.round?.solved != true {
                        Button("重新连接") { link.connect() }
                    }
                }
                if let round = link.round, link.phase == .connected || round.solved {
                    controls(round)
                }
                if !link.hint.isEmpty && link.round?.solved != true {
                    Text(link.hint).font(.callout)
                }
                Button(challenge == nil ? "离开电台" : "断开连接", role: .destructive) {
                    link.leave()
                    code = ""
                    input = ""
                    message = ""
                }
            }
        }
        .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { link.pause() }
        }
        .onDisappear { link.leave() }
    }

    @ViewBuilder private func controls(_ round: RadioDuetRound) -> some View {
        Text(round.clue(for: round.role)).font(.headline)
        if !round.shared {
            Button("把线索发给队友") { link.share() }.buttonStyle(.cheinPrimary)
        }
        if round.partnerShared {
            Text("队友的线索  \(round.clue(for: round.role.partner))")
        } else {
            Text("等待队友发来另一半线索。")
        }
        if round.canTune {
            Text(challenge == nil ? "母带记小时，播出单记分钟。调好队友那一半。" : "两人各自输入对方那一半的数字。")
            HStack {
                TextField(challenge == nil ? (round.role == .tape ? "分钟" : "小时") : "队友的两位数字", text: $input)
                    .keyboardType(.numberPad)
                    .onChange(of: input) { _, value in input = String(value.filter { $0.isASCII && $0.isNumber }.prefix(2)) }
                Button(challenge == nil ? "调频" : "核对") { link.tune(input) }.disabled(input.count != 2)
            }
        }
        if round.solved {
            if let challenge {
                Text("双方记录一致 · \(challenge.combined)")
            } else {
                Text("23:17  两台机器对上了，没播出的录音可以恢复了。")
            }
            Button(challenge == nil ? "恢复录音" : "合并记录") {
                guard !submitted, let current = link.round, current.solved,
                      current.room == round.room, current.role == round.role,
                      current.challenge == challenge else { return }
                submitted = true
                onSolved()
            }
            .disabled(submitted)
            .buttonStyle(.cheinPrimary)
        } else if round.tuned {
            Text(challenge == nil ? "你的刻度已锁定，等待队友确认。" : "已核对，等待队友确认。")
        }
        if link.phase == .connected {
            ForEach(Array(round.messages.suffix(4).enumerated()), id: \.offset) { _, line in
                Text(verbatim: line).font(.callout)
            }
            HStack {
                TextField("给队友留句话", text: $message)
                    .onChange(of: message) { _, value in message = String(value.prefix(100)) }
                Button("发送") {
                    if link.send(message) { message = "" }
                }
                .disabled(!RadioDuetRound.validMessage(message))
            }
        }
    }
}
#endif
