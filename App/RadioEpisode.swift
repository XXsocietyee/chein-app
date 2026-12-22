import Foundation
import CryptoKit

/// Public episode. A local bookmark cannot be applied to a ticket, score, or account.
struct RadioEdition {
    let stations: [Int: QuestRuntime.Station]
    let tape, dial: URL
    let manifest: ExternalGameManifest

    static func load() throws -> Self {
        guard let root = Bundle.main.resourceURL?.appendingPathComponent("Radio", isDirectory: true),
              let key = Data(base64Encoded: "OUjbwNTmOFDPH1Ljl+Utbqsk/SCNTVa7gRZ6PTfdUdY=") else { throw QuestPackage.Failure.malformed }
        let stations = try QuestRuntime.bundledStory(folder: "Radio", id: "chein.radio", version: "1.0.0",
            trustedKeys: ["radio.bundle.v1": key], files: ["theme.json", "dial.txt", "tape.mp4"])
        let tasks = ["imageguess","qa","truefalse","walk","sort","match","typein","reaction","branch"]
        guard stations.count == tasks.count,
              tasks.enumerated().allSatisfy({ stations[$0.offset + 1]?.task == "game.\($0.element)@1" }) else {
            throw QuestPackage.Failure.unsupportedCapability
        }
        // The HTML game ships as app code. Its digest is in the signed story; no script comes from a theme.
        let dial = root.appendingPathComponent("Dial/index.html")
        let digest = SHA256.hash(data: try Data(contentsOf: dial)).map { String(format: "%02x", $0) }.joined()
        guard try String(contentsOf: root.appendingPathComponent("dial.txt"), encoding: .utf8) == digest
        else { throw QuestPackage.Failure.corruptAsset }
        let manifest = ExternalGameManifest(id: "radio.dial", name: "监听盘", version: "1.0.0", entry: "index.html",
                                            sha256: digest, signature: "")
        return Self(stations: stations, tape: root.appendingPathComponent("tape.mp4"), dial: dial, manifest: manifest)
    }

    func receive(_ bytes: Data, solved: () -> Void) -> ExternalGameBridgeResponse {
        var progress = [String: String]()
        return ExternalGameBridgeHandler.handle(rawJSON: bytes, manifest: manifest, progressStore: &progress) { result in
            if result.passed && result.digest == "231" && result.score == nil { solved() }
        }
    }
}

struct RadioRun: Codable, Equatable {
    enum Ending: String, Codable { case broadcast, letter }
    var raining = false
    var minutes = 10
    var cue: RadioNarrator.Cue?
    var scene = 0
    var resolved = false
    var ambience: String?
    var paired = false
    var ending: Ending?

    var isValid: Bool {
        guard [10,35].contains(minutes), (0...9).contains(scene), scene != 0 || !resolved,
              (scene >= 2) == (cue != nil), scene != 2 || cue?.branch == .voice,
              scene != 3 || cue?.branch == .repair,
              (scene > 4 || (scene == 4 && resolved)) == (ambience != nil),
              (scene == 9 && resolved) == (ending != nil),
              !paired || scene > 7 || (scene == 7 && resolved) else { return false }
        return ambience.map { ["风吹树叶","雨落窗边","远处的车"].contains($0) } ?? true
    }

    mutating func advance(with director: RadioNarrator.Cue? = nil) {
        guard scene == 0 || (resolved && scene < 9) else { return }
        switch scene {
        case 1:
            guard let director else { return }
            cue = director
            scene = director.branch == .voice ? 2 : 3
        case 2, 3: scene = 4
        default: scene += 1
        }
        resolved = false
    }

    mutating func solve(_ expected: Int, background: String? = nil, together: Bool = false, choice: Ending? = nil) {
        guard scene == expected, scene > 0, !resolved else { return }
        var next = self
        if expected == 4 { next.ambience = background }
        if expected == 7 { next.paired = together }
        if expected == 9 { next.ending = choice }
        next.resolved = true
        if next.isValid { self = next }
    }

    var epilogue: String? {
        guard let ending, let ambience else { return nil }
        let detail = cue?.branch == .voice ? "你把写有阿禾名字的纸套折好。" : "你把 12 伏的检修单夹回带盒。"
        let witness = paired ? "你们一人按住一只卷盘，让它慢慢停下来。" : "你让最后一圈磁带走完。"
        let finish = ending == .broadcast
            ? "三声报时之后，你给全城留了十七秒「\(ambience)」。\n\n第二天的听众来信只有一行字。「原来安静的时候，我也听得见我家。」"
            : "你没有接通发射线。你把「\(ambience)」写在信封上，给阿禾留了一封只在故事里送达的信。\n\n天亮后，小满收到回音。「雨衣在桥这头。两件。」"
        return [detail, witness, finish].joined(separator: "\n\n")
    }
}
