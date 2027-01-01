import CheinDesign
import Foundation
import SRStory
#if canImport(AVFoundation)
import AVFoundation
#endif

/// One theme's story run on this phone: the rules (`L19StoryRules`) and the saved progress. The play session reads
/// and writes the backpack, rolls and narration place through it; every change is saved, so a killed run resumes.
/// Rules come from the DEBUG fixture world (`--fixture-world`) today; without rules a run still keeps the narration
/// place, and stations keep their existing behaviour.
@MainActor
public final class L19StoryRun {
    public let rules: L19StoryRules
    public private(set) var progress: L19StoryProgress {
        didSet { save() }
    }
    /// Saved between launches (the fixture world); previews and tests keep it in memory.
    private let store: UserDefaults?
    private var key: String { "l19.story.\(progress.themeID)" }

    init(rules: L19StoryRules, progress: L19StoryProgress, store: UserDefaults?) {
        self.rules = rules
        self.progress = progress
        self.store = store
    }

    public var hasRules: Bool { !rules.stations.isEmpty }

    // MARK: Registry

    nonisolated(unsafe) private static var runs: [String: L19StoryRun] = [:]
    /// The run of the theme opened last (the kit gallery's D20 rolls against its seed and backpack).
    nonisolated(unsafe) public private(set) static var active: L19StoryRun?

    /// The run for `themeID`, restored from its save when there is one.
    static func run(themeID: String, stopIDs: [String]) -> L19StoryRun {
        if let run = runs[themeID] {
            active = run
            return run
        }
        let rules = L19FixtureWorld.storyRules(stopIDs: stopIDs) ?? L19StoryRules(items: [], stations: [])
        let store: UserDefaults? = L19FixtureWorld.active ? .standard : nil
        let seed = L19FixtureWorld.active ? L19Seed.fixture : L19Seed(UInt64.random(in: .min ... .max))
        var progress = L19StoryProgress(themeID: themeID, seed: seed, capacity: rules.capacity)
        if L19FixtureWorld.resetRequested {
            store?.removeObject(forKey: "l19.story.\(themeID)")
        } else if let data = store?.data(forKey: "l19.story.\(themeID)"), let saved = L19StoryProgress.restore(data, themeID: themeID) {
            progress = saved
        }
        let run = L19StoryRun(rules: rules, progress: progress, store: store)
        runs[themeID] = run
        active = run
        return run
    }

    /// A server run: rolls come from the server's seed, so they match the server and every other device.
    static func online(themeID: String, seed: String, stopIDs: [String]) -> L19StoryRun {
        let run = run(themeID: themeID, stopIDs: stopIDs)
        if run.progress.seed != L19Seed(server: seed) {
            run.progress = L19StoryProgress(themeID: themeID, seed: L19Seed(server: seed), capacity: run.rules.capacity)
        }
        return run
    }

    /// Tests only.
    static func forget() {
        runs = [:]
        active = nil
    }

    // MARK: Play

    func gate(_ stationID: String) -> L19Gate { progress.gate(stationID, rules: rules) }

    func hasCheck(_ stationID: String) -> Bool { rules.stations[stationID]?.check != nil }

    /// Rolls (when the station has a check and none is recorded yet) and completes the station.
    func finish(_ stationID: String) -> L19Completion? {
        guard rules.stations[stationID] != nil, !progress.isDone(stationID) else { return nil }
        if hasCheck(stationID), progress.rolls[stationID] == nil {
            _ = try? progress.roll(stationID, rules: rules)
        }
        return try? progress.complete(stationID, rules: rules)
    }

    func roll(_ check: L19Check) -> L19CheckResult {
        progress.roll(check, rules: hasRules ? rules : nil)
    }

    func use(_ itemID: String) -> Bool {
        (try? progress.use(itemID, rules: rules)) != nil
    }

    func drop(_ itemID: String) {
        try? progress.drop(itemID)
    }

    func enterChapter(_ index: Int) {
        progress.enterChapter(index)
    }

    func reset() {
        progress = L19StoryProgress(themeID: progress.themeID, seed: progress.seed, capacity: rules.capacity)
    }

    func item(_ id: String) -> CheinCopy {
        guard let def = rules.items[id] else { return CheinCopy(zh: id, en: id) }
        return CheinCopy(zh: def.zh, en: def.en)
    }

    // MARK: Narration

    func queueNarration(stationID: String, story: CheinCopy) {
        progress.narration.enqueue(L19NarrationTrack.lines(stationID: stationID, zh: story.zh, en: story.en))
    }

    func narrationAdvance() { progress.narration.advance() }
    func narrationPause() { progress.narration.pause() }
    func narrationResume() { progress.narration.resume() }

    private func save() {
        guard let store, let data = try? progress.encoded() else { return }
        store.set(data, forKey: key)
    }
}

/// The kit gallery's D20 (L20 `D20Kit`): the same rule as a station check, rolled on the active run's seed and
/// backpack (fixture world) or on a seed of its own.
@MainActor
public enum L19KitDice {
    nonisolated(unsafe) private static var loose: L19StoryProgress?

    public static func roll(checkID: String, target: Int, tag: String = "*") -> L19CheckResult {
        let check = L19Check(id: checkID, target: target, tag: tag)
        if let run = L19StoryRun.active { return run.roll(check) }
        var progress = loose ?? L19StoryProgress(themeID: "kit", seed: L19Seed(UInt64.random(in: .min ... .max)))
        let result = progress.roll(check, rules: nil)
        loose = progress
        return result
    }

    /// The item names behind a result's modifiers, for the verdict line.
    public static func bonusLine(_ result: L19CheckResult, lang: CheinLang) -> String? {
        guard result.bonus != 0 else { return nil }
        let names = result.modifiers.compactMap { mod -> String? in
            guard case .item(let id) = mod.source else { return nil }
            return L19StoryRun.active?.item(id).text(lang)
        }
        return names.isEmpty ? nil : names.joined(separator: lang == .en ? ", " : "、")
    }
}

// MARK: - Narrator (content audio)

/// Reads the narration queue aloud. Content audio, not a UI sound: it only runs when the player turned 旁白 on, uses
/// the ambient category so the Ring/Silent switch and other audio are respected, and publishes the caption of the line
/// it is reading. Pause keeps the place; the next station's story carries on from where the last one stopped.
@MainActor
final class L19Narrator: NSObject, ObservableObject {
    static let shared = L19Narrator()

    @Published private(set) var caption: L19NarrationLine?
    private var run: L19StoryRun?
    private var enabled = false
    private var lang: CheinLang = .zh
    #if canImport(AVFoundation) && !os(watchOS)
    private let synthesizer = AVSpeechSynthesizer()
    private var speaking: L19NarrationLine?
    #endif

    override private init() {
        super.init()
        #if canImport(AVFoundation) && !os(watchOS)
        synthesizer.delegate = self
        #endif
    }

    func sync(run: L19StoryRun?, enabled: Bool, lang: CheinLang) {
        self.run = run
        self.enabled = enabled
        self.lang = lang
        update()
    }

    private func update() {
        let audio = UserDefaults.standard.object(forKey: StoryWalkingVoice.preference) as? Bool ?? true
        let output = run?.progress.narration.output(enabled: enabled && audio) ?? .off
        switch output {
        case .off, .idle:
            caption = nil
            stop()
        case .holding(let line):
            caption = line
            pauseAudio()
        case .speak(let line):
            caption = line
            speak(line)
        }
    }

    private func stop() {
        #if canImport(AVFoundation) && !os(watchOS)
        speaking = nil
        if synthesizer.isSpeaking { _ = synthesizer.stopSpeaking(at: .immediate) }
        #endif
    }

    private func pauseAudio() {
        #if canImport(AVFoundation) && !os(watchOS)
        if synthesizer.isSpeaking { _ = synthesizer.pauseSpeaking(at: .word) }
        #endif
    }

    private func speak(_ line: L19NarrationLine) {
        #if canImport(AVFoundation) && !os(watchOS)
        if speaking == line {
            if synthesizer.isPaused { _ = synthesizer.continueSpeaking() }
            return
        }
        #if os(iOS)
        // Ambient: muted by the Ring/Silent switch, mixes with the player's own audio.
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        if synthesizer.isSpeaking { _ = synthesizer.stopSpeaking(at: .immediate) }
        let text = lang == .en && !line.en.isEmpty ? line.en : line.zh
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: lang == .en ? "en-US" : "zh-CN")
        speaking = line
        synthesizer.speak(utterance)
        #endif
    }

    fileprivate func finished(_ text: String) {
        #if canImport(AVFoundation) && !os(watchOS)
        guard let speaking, speaking.zh == text || speaking.en == text else { return }
        self.speaking = nil
        #endif
        run?.narrationAdvance()
        update()
    }
}

#if canImport(AVFoundation) && !os(watchOS)
extension L19Narrator: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let text = utterance.speechString
        Task { @MainActor in L19Narrator.shared.finished(text) }
    }
}
#endif
