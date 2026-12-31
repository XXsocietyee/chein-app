import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// Wave-2 parity pieces from the mini-program games lane (chengyin #67) that the app lane had skipped:
//   • kind badges on game cards (prototype `gameskin.js` KIND, MP `playkit/utils/kit-kind.js`)
//   • the finish screen's 每一站 recap (MP `finish-medals` run-report rows: 解开 / 看了答案 / 跳过, score /100)
//   • backpack item art and pet stills by URL (prototype three.js → pre-rendered PNG on OSS, MP `play/utils/item-art.js`)
//   • the music waveform for 听歌识曲 / 音乐角 (MP pk-qa: play button + waveform + time, no seek)

// MARK: - Kind badge

/// The six game kinds of the prototype: 问答 / 推理 / 玩一玩 / 挑战 / 运气 / 扫码.
enum PlayKitKindBadge: String, CaseIterable, Equatable {
    case qa, reason, play, challenge, luck, scan

    /// MP `kindOf`: the QA photo mode (`shot`) is a challenge; anything unknown is 玩一玩.
    static func badge(for kind: PlayKitScreenKind, mode: String? = nil) -> PlayKitKindBadge {
        switch kind {
        case .qa: return mode?.lowercased() == "shot" ? .challenge : .qa
        case .trueFalse, .imageGuess, .branch, .blindTaste, .musicCorner: return .qa
        case .sort, .match, .classify, .barter, .compare: return .reason
        case .steps, .walk, .reaction, .ballShake, .quietHold, .compass, .shout, .countdown, .stopwatch, .photoCheck,
             .typeIn, .dailySign, .slowTask: return .challenge
        case .coinFlip, .diceRoll: return .luck
        case .scan: return .scan
        default: return .play
        }
    }

    var titleKey: LocalizedStringKey { LocalizedStringKey("playkit.badge." + rawValue) }

    var symbol: String {
        switch self {
        case .qa: return "questionmark.bubble"
        case .reason: return "arrow.up.arrow.down"
        case .play: return "sparkles"
        case .challenge: return "bolt"
        case .luck: return "die.face.5"
        case .scan: return "qrcode.viewfinder"
        }
    }
}

/// The corner badge: icon + label, look-tinted; filled with the accent once the game is passed.
struct CYKitKindBadge: View {
    let badge: PlayKitKindBadge
    var done = false
    @Environment(\.cyThemeLook) private var look
    private var surface: CYDSSurface { CYDSSurface(look: look) }

    var body: some View {
        let accent = look.map { $0.colors.a.swiftUIColor } ?? surface.accent
        Label { Text(badge.titleKey) } icon: { Image(systemName: badge.symbol) }
            .cyText(.caption, weight: .semibold)
            .foregroundStyle(done ? (look.map { $0.colors.bg.swiftUIColor } ?? surface.onAccent) : accent)
            .padding(.horizontal, CYSpacing.sm)
            .padding(.vertical, CYSpacing.xxs)
            .background(done ? AnyShapeStyle(accent) : AnyShapeStyle(accent.opacity(0.14)), in: Capsule())
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("playkit.badge." + badge.rawValue)
    }
}

// MARK: - 每一站 recap

/// One stop on the finish recap.
struct CYStopRecap: Identifiable, Equatable {
    enum Outcome: Equatable { case solved, assisted, revealed, skipped, done, open }
    let id: Int
    let name: String
    let outcome: Outcome
    /// 解谜分 out of 100; nil leaves it out.
    let score: Int?

    var outcomeKey: LocalizedStringKey {
        switch outcome {
        case .solved: return "finish.recap.solved"
        case .assisted: return "finish.recap.assisted"
        case .revealed: return "finish.recap.revealed"
        case .skipped: return "finish.recap.skipped"
        case .done: return "finish.recap.done"
        case .open: return "finish.recap.open"
        }
    }

    /// The run's visible stops in order, with how each ended (`completionMode`, else done / not reached).
    static func rows(_ snapshot: PlaySnapshot, unnamed: String) -> [CYStopRecap] {
        snapshot.visibleNodes.map { node in
            let outcome: Outcome
            switch PlayCompletionModePresentation(raw: node.completionMode) {
            case .solved?: outcome = .solved
            case .assisted?: outcome = .assisted
            case .revealed?: outcome = .revealed
            case .skipped?: outcome = .skipped
            case nil: outcome = snapshot.isDone(node) ? .done : .open
            }
            let name = node.playerName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let score = node.puzzleScore.flatMap { (0...100).contains($0) ? $0 : nil }
            return CYStopRecap(id: node.id, name: name.isEmpty ? unnamed : name, outcome: outcome, score: score)
        }
    }
}

struct CYStopRecapList: View {
    let rows: [CYStopRecap]
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            Text("finish.recap.title").cyText(.sectionTitle).foregroundStyle(CYDS.Tone.text).accessibilityAddTraits(.isHeader)
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                HStack(alignment: .firstTextBaseline, spacing: CYSpacing.sm) {
                    Text(verbatim: String(index + 1)).cyText(.caption, weight: .bold, monospacedDigit: true)
                        .foregroundStyle(CYDS.Tone.text.opacity(0.6)).frame(minWidth: 20, alignment: .trailing)
                    Text(verbatim: row.name).cyText(.body).foregroundStyle(CYDS.Tone.text).lineLimit(2)
                    Spacer(minLength: CYSpacing.sm)
                    Text(row.outcomeKey).cyText(.meta).foregroundStyle(CYDS.Tone.text.opacity(row.outcome == .open ? 0.45 : 0.75))
                    if let score = row.score {
                        Text(verbatim: "\(score)").cyText(.meta, weight: .semibold, monospacedDigit: true).foregroundStyle(CYDS.Tone.text)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(CYSpacing.lg)
        .frame(maxWidth: 480, alignment: .leading)
        .background(CYNight.glassFill, in: RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
        .accessibilityIdentifier("finish.recap")
    }
}

// MARK: - Item art and pet stills

/// Pre-rendered art on OSS (games lane manifest `docs/handoff/xfer-20261207-oss-manifest-games.json`).
/// A merchant's own item image always wins; an unknown name returns nil (the row keeps its plain look).
enum PlayXferArt {
    static let base = "https://chengyin-oss.oss-cn-shanghai.aliyuncs.com/upload/xfer-20261207/"

    /// MP `itemArtFor` words in the (Chinese) item name, in match order. Lookup tokens on server data, never shown; each
    /// maps to its catalog key (i18n r2 token form), whose last part is the art file.
    private static let items: KeyValuePairs<String, String> = [
        "糕": "playkit.itemArt.cake", "茶": "playkit.itemArt.tea",
        "护身符": "playkit.itemArt.charm", "平安符": "playkit.itemArt.charm", "符": "playkit.itemArt.charm",
        "创可贴": "playkit.itemArt.plaster", "创口贴": "playkit.itemArt.plaster", "膏药": "playkit.itemArt.plaster",
        "车票": "playkit.itemArt.ticket", "船票": "playkit.itemArt.ticket", "旧票": "playkit.itemArt.ticket",
    ]

    /// MP `itemArtFor`: item name → still URL.
    static func item(named name: String) -> URL? {
        guard let hit = items.first(where: { name.contains($0.key) }),
              let file = hit.value.split(separator: ".").last else { return nil }
        return URL(string: base + "items/" + String(file) + ".png")
    }

    /// MP `PET_KIND` (prototype `character.js` CHAR_KIND): five outfits by topic, the cat elsewhere.
    static let petKind: [Int: String] = [9_914_601: "cat", 9_913_301: "postman", 9_913_601: "clock", 9_914_001: "grandpa", 9_914_301: "meter"]

    static func pet(topicID: Int?, happy: Bool) -> URL {
        let kind = topicID.flatMap { petKind[$0] } ?? "cat"
        return URL(string: base + "pet/" + kind + "-" + (happy ? "happy" : "idle") + ".png")!
    }
}

/// A small still for a backpack row; nothing at all until it loads (a missing upload just leaves the row as it was).
struct PlayItemArt: View {
    let url: URL
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 40
    var body: some View {
        CYAsyncImage(url: url) { phase in
            if case .success(let image) = phase {
                image.resizable().scaledToFit().frame(width: side, height: side)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The run's companion still (idle; happy for a moment after a stop is passed).
struct PlayPetStill: View {
    let topicID: Int?
    var happy = false
    var compact = false
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 72
    var body: some View {
        CYAsyncImage(url: PlayXferArt.pet(topicID: topicID, happy: happy)) { phase in
            if case .success(let image) = phase {
                image.resizable().scaledToFit()
            } else if compact {
                Image(systemName: "pawprint.fill").foregroundStyle(.secondary)
            }
        }
        .frame(width: compact ? 32 : side, height: compact ? 32 : side)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Music waveform

/// Bars seeded by the track URL (the same track always looks the same), the played part in the accent; while playing
/// the bars breathe gently (off under Reduce Motion). Time is counted while the player says it is playing.
struct CYMusicWaveform: View {
    let seed: String
    let playing: Bool
    let elapsed: Double
    var duration: Double? = nil
    @QuestifyReduceMotion private var reduceMotion
    @Environment(\.cyThemeLook) private var look

    static func heights(seed: String, count: Int) -> [Double] {
        var state = UInt64(truncatingIfNeeded: seed.unicodeScalars.reduce(5381) { ($0 &* 33) &+ Int($1.value) })
        return (0..<count).map { _ in
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return 0.25 + Double(state >> 40) / Double(1 << 24) * 0.75
        }
    }

    static func timeText(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    var body: some View {
        let accent = look.map { $0.colors.a.swiftUIColor } ?? CYDSSurface(look: nil).accent
        HStack(spacing: CYSpacing.sm) {
            TimelineView(.animation(paused: !playing || reduceMotion)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                Canvas { canvas, size in
                    let bars = Self.heights(seed: seed, count: 36)
                    let width = size.width / CGFloat(bars.count)
                    let played = duration.map { $0 > 0 ? min(1, elapsed / $0) : 0 } ?? (playing ? 1 : 0)
                    for (index, height) in bars.enumerated() {
                        let breathe = playing && !reduceMotion ? 0.85 + 0.15 * sin(t * 3 + Double(index) * 0.7) : 1
                        let h = size.height * CGFloat(height * breathe)
                        let rect = CGRect(x: CGFloat(index) * width + width * 0.2, y: (size.height - h) / 2, width: width * 0.6, height: h)
                        let on = Double(index) / Double(bars.count) < played
                        canvas.fill(Path(roundedRect: rect, cornerRadius: width * 0.3), with: .color(on ? accent : accent.opacity(0.28)))
                    }
                }
            }
            .frame(height: 32)
            Text(verbatim: Self.timeText(elapsed) + (duration.map { " / " + Self.timeText($0) } ?? ""))
                .cyText(.caption, monospacedDigit: true)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: Self.timeText(elapsed)))
        .accessibilityIdentifier("music.waveform")
    }
}
