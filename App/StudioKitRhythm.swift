import SwiftUI
import CheinDesign
import Foundation
import AVFoundation
import Combine

// MARK: - 题面校验

enum StudioKitRhythmGame: Equatable {
    case musicCorner
    case mixer
    case shout
    case blindTaste
    case slowTask
    case dailySign
    case timeWindow(StudioKitRhythmWindow)

    init?(_ board: StudioKitBoard) {
        let cards = board.cards

        guard cards.count <= 8,
              cards.allSatisfy({
                  !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
                  !$0.contains(where: { $0.isNewline })
              }) else {
            return nil
        }

        switch board.kind {
        case "musicCorner" where (3...8).contains(cards.count):
            self = .musicCorner

        case "mixer" where (2...4).contains(cards.count):
            self = .mixer

        case "shout" where cards.isEmpty:
            self = .shout

        case "blindTaste" where (2...6).contains(cards.count):
            self = .blindTaste

        case "slowTask" where cards.isEmpty && (2...30).contains(board.number):
            self = .slowTask

        case "dailySign" where cards.count == 1:
            guard Self.isValidGameDay(cards[0]) else { return nil }
            self = .dailySign

        case "timeWindow" where cards.count == 4:
            guard let window = StudioKitRhythmWindow(
                start: cards[0],
                end: cards[1]
            ) else {
                return nil
            }
            self = .timeWindow(window)

        default:
            return nil
        }
    }

    static func isValidGameDay(_ text: String) -> Bool {
        let bytes = Array(text.utf8)

        guard bytes.count == 10,
              bytes[4] == 45,
              bytes[7] == 45,
              let year = decimalDigits(bytes[0..<4]),
              let month = decimalDigits(bytes[5..<7]),
              let day = decimalDigits(bytes[8..<10]),
              (1...9999).contains(year),
              (1...12).contains(month) else {
            return false
        }

        let leapYear = year.isMultiple(of: 400) ||
            (year.isMultiple(of: 4) && !year.isMultiple(of: 100))

        let days = [
            31, leapYear ? 29 : 28, 31, 30, 31, 30,
            31, 31, 30, 31, 30, 31
        ]

        return (1...days[month - 1]).contains(day)
    }

    static func decimalDigits(_ bytes: ArraySlice<UInt8>) -> Int? {
        guard !bytes.isEmpty, bytes.count <= 4 else { return nil }

        var result = 0
        for byte in bytes {
            guard (48...57).contains(byte) else { return nil }
            result = result * 10 + Int(byte - 48)
        }
        return result
    }
}

// MARK: - 北京时间

struct StudioKitRhythmWindow: Equatable {
    let start: Int
    let end: Int

    init?(start: String, end: String) {
        guard let startMinute = Self.parseMinute(start),
              let endMinute = Self.parseMinute(end) else {
            return nil
        }
        self.start = startMinute
        self.end = endMinute
    }

    static func parseMinute(_ text: String) -> Int? {
        let bytes = Array(text.utf8)

        guard bytes.count == 5,
              bytes[2] == 58,
              let hour = StudioKitRhythmGame.decimalDigits(bytes[0..<2]),
              let minute = StudioKitRhythmGame.decimalDigits(bytes[3..<5]),
              (0...23).contains(hour),
              (0...59).contains(minute) else {
            return nil
        }

        return hour * 60 + minute
    }

    private static var calendar: Calendar? {
        guard let zone = TimeZone(identifier: "Asia/Shanghai") else {
            return nil
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar
    }

    static func beijingMinute(at date: Date) -> Int? {
        guard date.timeIntervalSinceReferenceDate.isFinite,
              let calendar = calendar else {
            return nil
        }

        let components = calendar.dateComponents([.hour, .minute], from: date)

        guard let hour = components.hour,
              let minute = components.minute,
              (0...23).contains(hour),
              (0...59).contains(minute) else {
            return nil
        }

        return hour * 60 + minute
    }

    static func displayMinute(_ minute: Int) -> String? {
        guard (0..<1440).contains(minute) else { return nil }
        return String(format: "%02d:%02d", minute / 60, minute % 60)
    }

    func contains(minute: Int) -> Bool {
        guard (0..<1440).contains(minute) else { return false }

        if start < end {
            return minute >= start && minute < end
        }

        if start > end {
            return minute >= start || minute < end
        }

        // 起止相同的半开区间为空，仍可选择查档路线。
        return false
    }

    func contains(date: Date) -> Bool {
        guard let minute = Self.beijingMinute(at: date) else {
            return false
        }
        return contains(minute: minute)
    }

    func nextBoundary(after date: Date) -> Date? {
        guard start != end,
              date.timeIntervalSinceReferenceDate.isFinite,
              let calendar = Self.calendar else {
            return nil
        }

        return [start, end].compactMap { minute in
            calendar.nextDate(
                after: date,
                matching: DateComponents(
                    hour: minute / 60,
                    minute: minute % 60,
                    second: 0
                ),
                matchingPolicy: .nextTime,
                direction: .forward
            )
        }.min()
    }

    func windowAnswer(at date: Date) -> [String]? {
        contains(date: date) ? ["window"] : nil
    }
}

// MARK: - 前台观察计时

struct StudioKitRhythmObservation {
    private(set) var startedAt: ContinuousClock.Instant?
    private(set) var seconds = 0
    private var accumulated: Duration = .zero

    var isRunning: Bool {
        startedAt != nil
    }

    func isFinished(target: Int) -> Bool {
        (2...30).contains(target) && seconds >= target && !isRunning
    }

    mutating func start(
        at now: ContinuousClock.Instant,
        target: Int
    ) {
        guard (2...30).contains(target),
              !isRunning,
              seconds < target else {
            return
        }

        startedAt = now
    }

    mutating func update(
        at now: ContinuousClock.Instant,
        target: Int,
        pause: Bool = false
    ) {
        guard let start = startedAt,
              (2...30).contains(target) else {
            return
        }

        let interval = max(.zero, start.duration(to: now))
        let elapsed = accumulated + interval
        let wholeSeconds = Int(clamping: elapsed.components.seconds)

        seconds = max(seconds, wholeSeconds)

        if pause || seconds >= target {
            accumulated = elapsed
            startedAt = nil
        }
    }

    func delayToNextSecond(
        at now: ContinuousClock.Instant
    ) -> Duration? {
        guard let start = startedAt else { return nil }

        let elapsed = accumulated + max(.zero, start.duration(to: now))
        let next = Duration.seconds(seconds + 1)

        return max(.zero, next - elapsed)
    }

    mutating func reset() {
        self = StudioKitRhythmObservation()
    }

    func answer(target: Int) -> [String]? {
        guard isFinished(target: target) else { return nil }
        return ["seconds", String(seconds)]
    }
}

// MARK: - 玩家操作与提交编码

struct StudioKitRhythmPlay {
    var revealed: Set<Int> = []
    var selection: Int?
    var levels: [Int: Int] = [:]
    var stamped = false
    var tapMode = false
    private(set) var beats = 0
    var observation = StudioKitRhythmObservation()

    mutating func tapBeat() {
        guard tapMode, beats < 4 else { return }
        beats += 1
    }

    mutating func resetBeats() {
        beats = 0
    }

    func mixerLevels(count: Int) -> [Int]? {
        guard (2...4).contains(count),
              levels.count == count else {
            return nil
        }

        var result: [Int] = []
        for index in 0..<count {
            guard let value = levels[index],
                  (0...3).contains(value) else {
                return nil
            }
            result.append(value)
        }
        return result
    }

    func answer(
        for board: StudioKitBoard,
        voicePassed: Bool = false
    ) -> [String]? {
        guard let game = StudioKitRhythmGame(board) else {
            return nil
        }

        switch game {
        case .musicCorner, .blindTaste:
            guard let selection,
                  board.cards.indices.contains(selection),
                  board.cards.indices.allSatisfy({ revealed.contains($0) }) else {
                return nil
            }
            return [String(selection)]

        case .mixer:
            return mixerLevels(count: board.cards.count)?.map { String($0) }

        case .shout:
            if tapMode {
                return beats == 4 ? ["tap", "4"] : nil
            }
            return voicePassed ? ["voice"] : nil

        case .slowTask:
            return observation.answer(target: board.number)

        case .dailySign:
            guard stamped else { return nil }
            return ["day", board.cards[0]]

        case .timeWindow:
            guard let selection,
                  selection == 2 || selection == 3 else {
                return nil
            }
            return ["archive", String(selection)]
        }
    }
}

// MARK: - 同源的图形谱面与短音频

enum StudioKitRhythmScore {
    static let slotCount = 8
    static let sampleRate = 16_000
    static let framesPerSlot = 1_760

    // 每个数字表示对应拍位的发声强度。
    private static let patterns: [[Int]] = [
        [3, 0, 2, 0, 3, 0, 2, 0],
        [3, 1, 0, 2, 0, 1, 3, 0],
        [3, 0, 0, 2, 3, 0, 0, 1],
        [2, 2, 0, 0, 3, 1, 0, 0],
        [3, 0, 1, 2, 0, 3, 0, 1],
        [1, 2, 3, 0, 1, 2, 3, 0],
        [3, 0, 0, 0, 1, 0, 2, 3],
        [2, 1, 2, 1, 3, 0, 1, 0]
    ]

    private static let frequencies: [Double] = [
        261.63, 293.66, 329.63, 392.00,
        440.00, 493.88, 523.25, 587.33
    ]

    static func beats(track: Int) -> [Int]? {
        guard patterns.indices.contains(track) else { return nil }
        return patterns[track]
    }

    static func frequency(track: Int) -> Double? {
        guard frequencies.indices.contains(track) else { return nil }
        return frequencies[track]
    }

    static func solo(track: Int, count: Int) -> [Int]? {
        guard (1...patterns.count).contains(count),
              (0..<count).contains(track) else {
            return nil
        }

        var levels = Array(repeating: 0, count: count)
        levels[track] = 3
        return levels
    }

    private static func valid(_ levels: [Int]) -> Bool {
        (1...patterns.count).contains(levels.count) &&
            levels.allSatisfy { (0...3).contains($0) }
    }

    static func mix(_ levels: [Int]) -> [Int]? {
        guard valid(levels) else { return nil }

        var result = Array(repeating: 0, count: slotCount)

        for track in levels.indices {
            for slot in 0..<slotCount {
                result[slot] += patterns[track][slot] * levels[track]
            }
        }

        return result
    }

    // 生成 0.88 秒、单声道、16 位 PCM WAV，仅保存在内存中。
    static func waveData(levels: [Int]) -> Data? {
        guard valid(levels),
              levels.contains(where: { $0 > 0 }) else {
            return nil
        }

        let frameCount = framesPerSlot * slotCount
        let activeCount = levels.filter { $0 > 0 }.count
        let gain = 0.18 / Double(activeCount)

        var samples = [Double](repeating: 0, count: frameCount)

        for track in levels.indices where levels[track] > 0 {
            let frequency = frequencies[track]
            let phaseStep = 2 * Double.pi * frequency / Double(sampleRate)
            let trackGain = gain * Double(levels[track]) / 3

            var note = [Double](repeating: 0, count: framesPerSlot)

            for frame in 0..<framesPerSlot {
                let attack = min(1.0, Double(frame) / 80)
                let release = min(
                    1.0,
                    Double(framesPerSlot - 1 - frame) / 480
                )
                let envelope = attack * release
                note[frame] = sin(Double(frame) * phaseStep) * envelope
            }

            for slot in 0..<slotCount {
                let strength = patterns[track][slot]
                guard strength > 0 else { continue }

                let amplitude = trackGain * Double(strength) / 3
                let offset = slot * framesPerSlot

                for frame in 0..<framesPerSlot {
                    samples[offset + frame] += note[frame] * amplitude
                }
            }
        }

        let byteCount = frameCount * 2
        var data = Data()
        data.reserveCapacity(44 + byteCount)

        func appendInteger<T: FixedWidthInteger>(_ value: T) {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { bytes in
                data.append(contentsOf: bytes)
            }
        }

        data.append(contentsOf: "RIFF".utf8)
        appendInteger(UInt32(36 + byteCount))
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        appendInteger(UInt32(16))
        appendInteger(UInt16(1))
        appendInteger(UInt16(1))
        appendInteger(UInt32(sampleRate))
        appendInteger(UInt32(sampleRate * 2))
        appendInteger(UInt16(2))
        appendInteger(UInt16(16))
        data.append(contentsOf: "data".utf8)
        appendInteger(UInt32(byteCount))

        var pcm = samples.map { sample -> Int16 in
            let bounded = min(1.0, max(-1.0, sample))
            return Int16((bounded * Double(Int16.max)).rounded()).littleEndian
        }

        pcm.withUnsafeMutableBytes { bytes in
            data.append(contentsOf: bytes)
        }

        return data
    }
}

// MARK: - 麦克风峰值检测

enum StudioKitRhythmVoiceResult: Equatable {
    case insufficientSamples
    case quiet
    case passed
}

// 音频回调与主线程之间仅共享受锁保护的帧计数和峰值。
// 不保留音频缓冲区、语音内容或音频文件。
final class StudioKitRhythmPeakMeter: @unchecked Sendable {
    private let lock = NSLock()
    private let minimumFrames: Int
    private let maximumFrames: Int

    private var frames = 0
    private var peak: Float = 0

    // 约为 -46 dBFS，允许近距离轻声说话。
    static let threshold: Float = 0.005

    init?(sampleRate: Double) {
        guard sampleRate.isFinite,
              (8_000...384_000).contains(sampleRate) else {
            return nil
        }

        minimumFrames = Int(sampleRate.rounded(.up))
        maximumFrames = Int((sampleRate * 2).rounded(.down))
    }

    func consume(
        _ samples: UnsafeBufferPointer<Float>,
        stride: Int = 1
    ) {
        guard stride > 0, !samples.isEmpty else { return }

        lock.lock()
        defer { lock.unlock() }

        let availableFrames = (samples.count - 1) / stride + 1
        let count = min(availableFrames, maximumFrames - frames)

        guard count > 0 else { return }

        var localPeak = peak

        for index in 0..<count {
            let sample = samples[index * stride]

            if sample.isFinite {
                localPeak = max(localPeak, abs(sample))
            }
        }

        peak = localPeak
        frames += count
    }

    func install(on node: AVAudioInputNode) {
        node.installTap(
            onBus: 0,
            bufferSize: 1_024,
            format: nil
        ) { [weak self] buffer, _ in
            guard let self,
                  buffer.frameLength > 0,
                  let channels = buffer.floatChannelData else {
                return
            }

            let sampleStride = buffer.stride
            let frameCount = Int(buffer.frameLength)

            guard sampleStride > 0,
                  frameCount <= Int.max / sampleStride else {
                return
            }

            let samples = UnsafeBufferPointer(
                start: channels[0],
                count: (frameCount - 1) * sampleStride + 1
            )

            self.consume(samples, stride: sampleStride)
        }
    }

    func result() -> StudioKitRhythmVoiceResult {
        lock.lock()
        defer { lock.unlock() }

        guard frames >= minimumFrames else {
            return .insufficientSamples
        }

        return peak >= Self.threshold ? .passed : .quiet
    }
}

// MARK: - 音频生命周期

@MainActor
private final class StudioKitRhythmAudio: ObservableObject {
    enum VoiceState: Equatable {
        case idle
        case requesting
        case ready
        case denied
        case listening
        case passed
        case failed(String)
    }

    @Published private(set) var isPlaying = false
    @Published private(set) var playbackError: String?
    @Published private(set) var voice: VoiceState = .idle

    private var player: AVAudioPlayer? // native-ok: plays back the author's own clip, not a UI sound (city-play port)
    private var engine: AVAudioEngine?
    private var tappedNode: AVAudioInputNode?
    private var meter: StudioKitRhythmPeakMeter?
    private var finishTask: Task<Void, Never>?
    private var permissionRequest: UUID?
    private struct SessionSettings: Equatable {
        let category: AVAudioSession.Category
        let mode: AVAudioSession.Mode
        let options: AVAudioSession.CategoryOptions

        init(_ session: AVAudioSession) {
            category = session.category
            mode = session.mode
            options = session.categoryOptions
        }
    }

    private var previousSession: SessionSettings?
    private var configuredSession: SessionSettings?
    private var activeSession = false

    private func activate(_ category: AVAudioSession.Category, mode: AVAudioSession.Mode) throws {
        let session = AVAudioSession.sharedInstance()
        let previous = SessionSettings(session)
        try session.setCategory(category, mode: mode, options: [])
        previousSession = previous
        configuredSession = SessionSettings(session)
        try session.setActive(true)
        activeSession = true
    }

    private func checkMicrophoneUsage() -> Bool {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") as? String,
              !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            voice = .failed("当前版本没有麦克风用途说明，请改用四拍点按。")
            return false
        }
        return true
    }

    var voicePassed: Bool {
        voice == .passed
    }

    func play(levels: [Int]) {
        stopPlayback()
        playbackError = nil

        guard voice != .listening,
              let data = StudioKitRhythmScore.waveData(levels: levels) else {
            playbackError = "当前没有可试听的声音，请检查音轨档位。"
            return
        }

        do {
            // ambient 遵循系统静音开关，并允许其他应用继续播放。
            try activate(.ambient, mode: .default)

            let player = try AVAudioPlayer(data: data) // native-ok: plays back the author's own clip, not a UI sound (city-play port)
            player.numberOfLoops = 0

            guard player.prepareToPlay(), player.play() else {
                releaseResources()
                playbackError = "暂时无法播放，请重试或查看图形谱面。"
                return
            }

            self.player = player
            isPlaying = true

            finishTask = Task { @MainActor [weak self] in
                do {
                    try await Task.sleep(for: .milliseconds(950))
                } catch {
                    return
                }

                guard !Task.isCancelled else { return }
                self?.stopPlayback()
            }
        } catch {
            releaseResources()
            playbackError = "声音播放失败，请重试或使用图形谱面。"
        }
    }

    func stopPlayback() {
        guard player != nil || isPlaying else { return }
        releaseResources()
    }

    func requestPermission() {
        guard voice != .requesting, voice != .listening,
              checkMicrophoneUsage() else { return }

        switch AVAudioApplication.shared.recordPermission {
        case .granted:
            voice = .ready

        case .denied:
            voice = .denied

        case .undetermined:
            let request = UUID()
            permissionRequest = request
            voice = .requesting

            AVAudioApplication.requestRecordPermission { [weak self] granted in
                Task { @MainActor [weak self] in
                    guard let self,
                          self.permissionRequest == request else {
                        return
                    }

                    self.permissionRequest = nil
                    self.voice = granted ? .ready : .denied
                }
            }

        @unknown default:
            voice = .failed("无法确认麦克风权限，可以重试或改用四拍点按。")
        }
    }

    func beginListening() {
        guard voice != .requesting, voice != .listening,
              checkMicrophoneUsage() else { return }

        guard AVAudioApplication.shared.recordPermission == .granted else {
            requestPermission()
            return
        }

        releaseResources()

        do {
            let session = AVAudioSession.sharedInstance()

            try activate(.record, mode: .measurement)

            guard session.isInputAvailable else {
                failListening("没有可用的麦克风，请检查设备或改用四拍点按。")
                return
            }

            let engine = AVAudioEngine()
            self.engine = engine

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)

            guard format.channelCount > 0,
                  format.commonFormat == .pcmFormatFloat32,
                  let meter = StudioKitRhythmPeakMeter(
                    sampleRate: format.sampleRate
                  ) else {
                failListening("当前音频输入不可用，请重试或改用四拍点按。")
                return
            }

            self.meter = meter
            meter.install(on: input)
            tappedNode = input

            engine.prepare()
            try engine.start()

            voice = .listening

            finishTask = Task { @MainActor [weak self] in
                do {
                    try await Task.sleep(for: .seconds(2))
                } catch {
                    return
                }

                guard !Task.isCancelled,
                      let self,
                      self.voice == .listening else {
                    return
                }

                self.finishListening()
            }
        } catch {
            failListening("麦克风启动失败，请重试或改用四拍点按。")
        }
    }

    func cancelListening() {
        permissionRequest = nil
        releaseResources()
        voice = .idle
    }

    func interrupted(cancelPermission: Bool) {
        if voice == .listening {
            failListening("检测已中断，回到本题后请重新开始。")
        } else if isPlaying {
            stopPlayback()
            playbackError = "试听已中断，可以重新试听。"
        }

        if cancelPermission, voice == .requesting {
            permissionRequest = nil
            voice = .idle
        }
    }

    func shutdown() {
        permissionRequest = nil

        if voice == .listening || voice == .requesting {
            voice = .idle
        }

        releaseResources()
    }

    private func finishListening() {
        guard let meter, engine?.isRunning == true else {
            failListening("未能完成检测，请重新开始。")
            return
        }

        let result = meter.result()
        releaseResources()

        switch result {
        case .insufficientSamples:
            voice = .failed("有效检测时间不足，请重新检测两秒。")

        case .quiet:
            voice = .failed("没有检测到足够的声音。请靠近手机轻声说话，或改用四拍点按。")

        case .passed:
            voice = .passed
        }
    }

    private func failListening(_ message: String) {
        releaseResources()
        voice = .failed(message)
    }

    private func releaseResources() {
        finishTask?.cancel()
        finishTask = nil

        player?.stop()
        player = nil
        isPlaying = false

        engine?.stop()

        if let tappedNode {
            tappedNode.removeTap(onBus: 0)
        }

        tappedNode = nil
        engine = nil
        meter = nil

        defer {
            activeSession = false
            configuredSession = nil
            previousSession = nil
        }
        guard let previousSession, let configuredSession else { return }
        let session = AVAudioSession.sharedInstance()
        // 其他模块已接管会话时，不能停止它的播放或覆盖它的设置。
        guard SessionSettings(session) == configuredSession else { return }
        if activeSession {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
        if previousSession != configuredSession {
            try? session.setCategory(previousSession.category, mode: previousSession.mode, options: previousSession.options)
        }
    }
}

// MARK: - 谱面组件

private struct StudioKitRhythmBars: View {
    let values: [Int]
    let maximum: Int
    let label: String

    var body: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(values.indices, id: \.self) { index in
                VStack(spacing: 4) {
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.secondary.opacity(0.12))

                        RoundedRectangle(cornerRadius: 4)
                            .fill(
                                values[index] == 0
                                    ? Color.secondary.opacity(0.4)
                                    : CheinColor.accent
                            )
                            .frame(height: height(for: values[index]))
                    }
                    .frame(height: 44)

                    Text("\(values[index])")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(
            Text(values.enumerated().map { index, value in
                value == 0
                    ? "第\(index + 1)拍休止"
                    : "第\(index + 1)拍强度\(value)"
            }.joined(separator: "，"))
        )
    }

    private func height(for value: Int) -> CGFloat {
        guard value > 0, maximum > 0 else { return 2 }
        let ratio = CGFloat(min(value, maximum)) / CGFloat(maximum)
        return max(4, 44 * ratio)
    }
}

// MARK: - 玩法入口

@MainActor
struct StudioKitRhythm: View {
    let board: StudioKitBoard
    private let submit: (([String]) -> Void)?

    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var audio = StudioKitRhythmAudio()
    @State private var play = StudioKitRhythmPlay()
    @State private var windowAnchor = Date()
    @State private var windowSample = Date()
    @State private var windowMessage: String?

    init(board: StudioKitBoard, submit: @escaping ([String]) -> Void) {
        self.board = board
        self.submit = submit
    }

    init(authorBoard: StudioKitBoard, levels: [Int]) {
        board = authorBoard
        submit = nil
        var initial = StudioKitRhythmPlay()
        for (index, level) in levels.enumerated() { initial.levels[index] = level }
        _play = State(initialValue: initial)
    }

    private var checkpoint: StudioKitSelection? {
        switch board.kind {
        case "timeWindow": return play.selection.map(StudioKitSelection.archive)
        case "mixer": return play.levels.isEmpty ? nil : .levels(play.levels)
        case "blindTaste", "musicCorner": return play.revealed.isEmpty ? nil : .reviewed(play.revealed, play.selection)
        default: return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Never mount the voice permission or observation controls in an editor sheet.
            if let game = StudioKitRhythmGame(board),
               submit != nil || game == .musicCorner || game == .mixer {
                content(for: game)
            } else {
                invalidBoard
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .disabled(scenePhase != .active)
        .studioKitSelection(checkpoint) { saved in
            guard saved.fits(board) else { return }
            switch saved {
            case .archive(let index): play.selection = index
            case .levels(let values): play.levels = values
            case .reviewed(let seen, let choice): play.revealed = seen; play.selection = choice
            default: break
            }
        }
        .onAppear {
            refreshWindow()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                refreshWindow()
            } else {
                pauseObservation()
                audio.interrupted(cancelPermission: phase == .background)
            }
        }
        .onDisappear {
            pauseObservation()
            audio.shutdown()
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: AVAudioSession.interruptionNotification
            )
            .receive(on: RunLoop.main)
        ) { notification in
            guard let rawValue = notification.userInfo?[
                AVAudioSessionInterruptionTypeKey
            ] as? UInt,
            AVAudioSession.InterruptionType(rawValue: rawValue) == .began else {
                return
            }

            audio.interrupted(cancelPermission: false)
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: AVAudioSession.routeChangeNotification
            )
            .receive(on: RunLoop.main)
        ) { notification in
            guard let rawValue = notification.userInfo?[
                AVAudioSessionRouteChangeReasonKey
            ] as? UInt,
            let reason = AVAudioSession.RouteChangeReason(rawValue: rawValue),
            reason == .oldDeviceUnavailable ||
                reason == .newDeviceAvailable else {
                return
            }

            audio.interrupted(cancelPermission: false)
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: AVAudioSession.mediaServicesWereResetNotification
            )
            .receive(on: RunLoop.main)
        ) { _ in
            audio.interrupted(cancelPermission: false)
        }
    }

    @ViewBuilder
    private func content(for game: StudioKitRhythmGame) -> some View {
        switch game {
        case .musicCorner:
            musicCorner

        case .mixer:
            mixer

        case .shout:
            shout

        case .blindTaste:
            blindTaste

        case .slowTask:
            slowTask

        case .dailySign:
            dailySign

        case .timeWindow(let window):
            timeWindow(window)
        }
    }

    private var invalidBoard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("本题数据异常", systemImage: "exclamationmark.triangle")
                .font(.headline)
            Text("无法安全展示这道题。请返回后重新打开本题。")
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: 音乐角

    private var musicCorner: some View {
        VStack(alignment: .leading, spacing: 16) {
            if submit != nil {
                Text("逐一试听或查看图形节奏，再按题意选择一条音轨。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Text("已查看 \(reviewedCount) / \(board.cards.count)")
                .font(.subheadline.monospacedDigit())

            ForEach(board.cards.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 10) {
                    Text("\(index + 1). \(board.cards[index])")
                        .font(.headline)

                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) {
                            listenButton(index)
                            scoreButton(index)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            listenButton(index)
                            scoreButton(index)
                        }
                    }

                    if play.revealed.contains(index),
                       let beats = StudioKitRhythmScore.beats(track: index),
                       let frequency = StudioKitRhythmScore.frequency(track: index) {
                        StudioKitRhythmBars(
                            values: beats,
                            maximum: 3,
                            label: "\(board.cards[index])的八拍节奏"
                        )

                        Text("音高约 \(Int(frequency.rounded())) 赫兹，0 表示休止，数字越大声音越强。")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if submit != nil {
                            choiceButton(
                                index: index,
                                title: board.cards[index]
                            )
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if index != board.cards.count - 1 {
                    Divider()
                }
            }

            playbackFeedback

            if reviewedCount < board.cards.count {
                Text("还有 \(board.cards.count - reviewedCount) 条音轨待查看。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if submit != nil { submitButton("提交所选音轨") }
        }
    }

    private func listenButton(_ index: Int) -> some View {
        Button {
            guard scenePhase == .active,
                  let levels = StudioKitRhythmScore.solo(
                    track: index,
                    count: board.cards.count
                  ) else {
                return
            }

            // 同时展示真实谱面，静音状态下也能完成查看。
            play.revealed.insert(index)
            audio.play(levels: levels)
        } label: {
            Label("试听", systemImage: "speaker.wave.2")
                .frame(minHeight: 32)
        }
        .buttonStyle(.cheinSecondary)
        .accessibilityLabel(Text("试听\(board.cards[index])"))
    }

    private func scoreButton(_ index: Int) -> some View {
        Button {
            play.revealed.insert(index)
        } label: {
            Label(
                play.revealed.contains(index) ? "已查看谱面" : "查看图形节奏",
                systemImage: play.revealed.contains(index)
                    ? "checkmark.circle"
                    : "chart.bar"
            )
            .frame(minHeight: 32)
        }
        .buttonStyle(.cheinSecondary)
        .disabled(play.revealed.contains(index))
        .accessibilityLabel(
            Text("\(board.cards[index])，\(play.revealed.contains(index) ? "谱面已展开" : "查看图形节奏")")
        )
    }

    // MARK: 混音

    private var mixer: some View {
        VStack(alignment: .leading, spacing: 16) {
            if submit != nil {
                Text("为每条音轨选择档位。0 档静音，3 档最强。谱面随选择实时变化。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            ForEach(board.cards.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 10) {
                    Text(board.cards[index])
                        .font(.headline)

                    if let beats = StudioKitRhythmScore.beats(track: index) {
                        let level = play.levels[index] ?? 0

                        StudioKitRhythmBars(
                            values: beats.map { $0 * level },
                            maximum: 9,
                            label: "\(board.cards[index])当前节奏"
                        )
                    }

                    if submit != nil {
                        HStack(spacing: 8) {
                            ForEach(0...3, id: \.self) { level in
                                levelButton(track: index, level: level)
                            }
                        }
                    }

                    if let level = play.levels[index] {
                        Text(level == 0 ? "已设为静音" : "已选择 \(level) 档")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("尚未选择档位")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Divider()
            }

            Text("组合谱面")
                .font(.headline)

            if let values = StudioKitRhythmScore.mix(previewLevels) {
                StudioKitRhythmBars(
                    values: values,
                    maximum: board.cards.count * 9,
                    label: "混音后的八拍强度"
                )
            }

            if play.mixerLevels(count: board.cards.count) == nil {
                Text("未选择的音轨暂时不参与试听，提交前请逐轨选择。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if !previewLevels.contains(where: { $0 > 0 }) {
                Text("所有音轨均为静音。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Button {
                guard scenePhase == .active else { return }
                audio.play(levels: previewLevels)
            } label: {
                Label("试听当前组合", systemImage: "play.fill")
                    .frame(minHeight: 32)
            }
            .buttonStyle(.cheinSecondary)
            .disabled(!previewLevels.contains(where: { $0 > 0 }))

            playbackFeedback

            if submit != nil { submitButton("提交混音档位") }
        }
    }

    private var previewLevels: [Int] {
        board.cards.indices.map { play.levels[$0] ?? 0 }
    }

    private func levelButton(track: Int, level: Int) -> some View {
        let selected = play.levels[track] == level

        return Button {
            audio.stopPlayback()
            play.levels[track] = level
        } label: {
            VStack(spacing: 3) {
                Text("\(level) 档")
                    .font(.subheadline)

                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinSecondary)
        .tint(selected ? CheinColor.accent : Color.secondary)
        .accessibilityLabel(
            Text("\(board.cards[track])，\(level == 0 ? "0 档静音" : "\(level) 档")")
        )
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private var playbackFeedback: some View {
        if audio.isPlaying {
            Button {
                audio.stopPlayback()
            } label: {
                Label("停止试听", systemImage: "stop.fill")
                    .frame(minHeight: 32)
            }
            .buttonStyle(.cheinSecondary)
        }

        if let message = audio.playbackError {
            Label(message, systemImage: "exclamationmark.circle")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }

        Text("每次试听不足一秒，遵循系统静音设置。也可以直接查看谱面。")
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    // MARK: 声音表达

    private var shout: some View {
        VStack(alignment: .leading, spacing: 16) {
            if play.tapMode {
                tapExpression
            } else {
                voiceExpression
            }
        }
    }

    private var voiceExpression: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("轻声说一句话", systemImage: "mic")
                .font(.headline)

            Text("靠近手机，用平常的轻声音量说话即可，无需大喊。检测持续两秒，仅在本机计算声强峰值，不保存或上传语音。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            switch audio.voice {
            case .idle:
                Button("允许麦克风并准备检测") {
                    guard scenePhase == .active else { return }
                    audio.requestPermission()
                }
                .buttonStyle(.cheinPrimary)

            case .requesting:
                Text("正在等待麦克风授权。")
                    .font(.subheadline)

            case .ready:
                Button("开始两秒声强检测") {
                    guard scenePhase == .active else { return }
                    audio.beginListening()
                }
                .buttonStyle(.cheinPrimary)

            case .denied:
                Label("麦克风权限未开启，可以使用下方四拍点按。", systemImage: "mic.slash")
                    .foregroundStyle(.secondary)

                Button("重新检查麦克风权限") {
                    guard scenePhase == .active else { return }
                    audio.requestPermission()
                }
                .buttonStyle(.cheinSecondary)

            case .listening:
                Label("正在检测，请轻声说话。", systemImage: "waveform")
                    .font(.headline)
                    .accessibilityElement(children: .combine)

                Button("取消检测", role: .cancel) {
                    audio.cancelListening()
                }
                .buttonStyle(.cheinSecondary)

            case .failed(let message):
                Label(message, systemImage: "exclamationmark.circle")
                    .foregroundStyle(.secondary)

                Button("重新检测") {
                    guard scenePhase == .active else { return }
                    audio.beginListening()
                }
                .buttonStyle(.cheinPrimary)

            case .passed:
                Label("已检测到声音，可以提交。", systemImage: "checkmark.circle.fill")
                    .font(.headline)

                Button("重新检测") {
                    guard scenePhase == .active else { return }
                    audio.beginListening()
                }
                .buttonStyle(.cheinSecondary)

                submitButton("提交声音表达")
            }

            Divider()

            Button {
                audio.cancelListening()
                play.resetBeats()
                play.tapMode = true
            } label: {
                Label("替代方式 · 四拍点按", systemImage: "hand.tap")
                    .frame(minHeight: 32)
            }
            .buttonStyle(.cheinSecondary)
        }
    }

    private var tapExpression: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("四拍点按 · 替代方式", systemImage: "hand.tap")
                .font(.headline)

            Text("按照自己的节奏，每拍点按一次。完成四拍后手动提交，无需麦克风。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                ForEach(0..<4, id: \.self) { index in
                    VStack(spacing: 6) {
                        Image(
                            systemName: index < play.beats
                                ? "checkmark.circle.fill"
                                : "circle"
                        )
                        .font(.title2)
                        .foregroundStyle(
                            index < play.beats
                                ? CheinColor.accent
                                : Color.secondary
                        )

                        Text("第 \(index + 1) 拍")
                            .font(.caption)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("四拍进度")
            .accessibilityValue("已完成 \(play.beats) 拍，共 4 拍")

            Button {
                guard scenePhase == .active else { return }
                play.tapBeat()
            } label: {
                Label(
                    play.beats == 4 ? "四拍已完成" : "点按第 \(play.beats + 1) 拍",
                    systemImage: "hand.tap.fill"
                )
                .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.cheinPrimary)
            .disabled(play.beats == 4)

            Button("重新打四拍") {
                play.resetBeats()
            }
            .buttonStyle(.cheinSecondary)
            .disabled(play.beats == 0)

            submitButton("提交四拍表达")

            Button("返回轻声检测") {
                play.resetBeats()
                play.tapMode = false
                audio.cancelListening()
            }
            .buttonStyle(.cheinSecondary)
        }
    }

    // MARK: 闻香盲选

    private var blindTaste: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("逐个揭开虚构香签，阅读感官词，再按照题意选择。无需实际食用或饮用。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text("已揭晓 \(reviewedCount) / \(board.cards.count)")
                .font(.subheadline.monospacedDigit())

            ForEach(board.cards.indices, id: \.self) { index in
                VStack(alignment: .leading, spacing: 10) {
                    Text("香签 \(index + 1)")
                        .font(.headline)

                    if play.revealed.contains(index) {
                        Text(board.cards[index])
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)

                        choiceButton(index: index, title: "香签 \(index + 1)")
                    } else {
                        Button {
                            play.revealed.insert(index)
                        } label: {
                            Label("闻香 · 揭晓感官词", systemImage: "leaf")
                                .frame(minHeight: 32)
                        }
                        .buttonStyle(.cheinSecondary)
                        .accessibilityLabel(Text("揭晓香签 \(index + 1) 的感官词"))
                    }
                }

                if index != board.cards.count - 1 {
                    Divider()
                }
            }

            if reviewedCount < board.cards.count {
                Text("请先揭晓全部香签。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            submitButton("提交所选香签")
        }
    }

    private var reviewedCount: Int {
        board.cards.indices.filter { play.revealed.contains($0) }.count
    }

    // MARK: 安静观察

    private var slowTask: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("按题面安静观察 \(board.number) 秒。离开前台时会暂停，回来后可手动继续。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text("\(play.observation.seconds) / \(board.number) 秒")
                .font(.title2.monospacedDigit())
                .accessibilityLabel(
                    Text("已观察 \(play.observation.seconds) 秒，目标 \(board.number) 秒")
                )

            ProgressView(
                value: Double(min(play.observation.seconds, board.number)),
                total: Double(board.number)
            )
            .accessibilityLabel("观察进度")

            if play.observation.isFinished(target: board.number) {
                Label("观察时间已达到，请手动提交。", systemImage: "checkmark.circle")
                    .font(.headline)
            } else if play.observation.isRunning {
                Button("暂停观察") {
                    pauseObservation()
                }
                .buttonStyle(.cheinSecondary)
            } else {
                Button(
                    play.observation.seconds == 0
                        ? "开始观察"
                        : "继续观察"
                ) {
                    guard scenePhase == .active else { return }

                    play.observation.start(
                        at: ContinuousClock().now,
                        target: board.number
                    )
                }
                .buttonStyle(.cheinPrimary)
            }

            Button("重新计时") {
                play.observation.reset()
            }
            .buttonStyle(.cheinSecondary)
            .disabled(
                !play.observation.isRunning &&
                play.observation.seconds == 0
            )

            submitButton("提交观察时间")
        }
        .task(id: play.observation.startedAt) {
            guard let start = play.observation.startedAt else { return }

            let clock = ContinuousClock()

            // 每次任务仅运行至本次观察达标、暂停或被取消。
            while !Task.isCancelled,
                  scenePhase == .active,
                  play.observation.startedAt == start {
                let now = clock.now

                play.observation.update(
                    at: now,
                    target: board.number
                )

                guard play.observation.startedAt == start,
                      let delay = play.observation.delayToNextSecond(
                        at: now
                      ) else {
                    return
                }

                do {
                    try await Task.sleep(
                        for: max(.milliseconds(10), delay)
                    )
                } catch {
                    return
                }
            }
        }
    }

    private func pauseObservation() {
        guard play.observation.isRunning else { return }

        play.observation.update(
            at: ContinuousClock().now,
            target: board.number,
            pause: true
        )
    }

    // MARK: 游戏日盖章

    private var dailySign: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("本局游戏日（北京时间）")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(board.cards[0])
                .font(.title2.monospacedDigit())

            Text("盖章仅用于本局剧情，不代表出勤，也不发放奖励。")
                .font(.footnote)
                .foregroundStyle(.secondary)

            if play.stamped {
                Label("本局已盖章", systemImage: "checkmark.seal.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(CheinColor.accent)

                Text("印记已落在 \(board.cards[0])，请手动提交。")
                    .font(.subheadline)
            } else {
                Button {
                    guard !play.stamped else { return }
                    play.stamped = true
                } label: {
                    Label("为本局盖章", systemImage: "seal")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.cheinPrimary)
            }

            submitButton("提交本局印记")
        }
    }

    // MARK: 限时路线与查档路线

    private func timeWindow(_ window: StudioKitRhythmWindow) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("时段路线")
                .font(.headline)

            Text("北京时间 \(board.cards[0]) 至 \(board.cards[1])\(window.start > window.end ? "（跨夜）" : "")")
                .font(.subheadline)

            Text("包含开始时刻，不含结束时刻。提交时由服务端核验。")
                .font(.footnote)
                .foregroundStyle(.secondary)

            if let minute = StudioKitRhythmWindow.beijingMinute(at: windowSample),
               let time = StudioKitRhythmWindow.displayMinute(minute) {
                let isOpen = window.contains(minute: minute)

                Label(
                    "北京时间 \(time) · \(isOpen ? "查询时在时段内" : "查询时不在时段内")",
                    systemImage: isOpen ? "clock.badge.checkmark" : "clock"
                )
                .font(.subheadline.weight(.medium))
            } else {
                Label("暂时无法读取北京时间，请刷新或选择查档路线。", systemImage: "clock")
                    .foregroundStyle(.secondary)
            }

            Button {
                refreshWindow()
            } label: {
                Label("刷新北京时间", systemImage: "arrow.clockwise")
                    .frame(minHeight: 32)
            }
            .buttonStyle(.cheinSecondary)

            Button("提交时段路线") {
                guard scenePhase == .active else { return }

                let now = Date()
                windowAnchor = now
                windowSample = now

                guard let answer = window.windowAnswer(at: now) else {
                    windowMessage = "当前已不在开放时段，可以选择下方查档路线。"
                    return
                }

                windowMessage = nil
                submit?(answer)
            }
            .buttonStyle(.cheinPrimary)
            .disabled(!window.contains(date: windowSample))

            if let windowMessage {
                Text(windowMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Text("室内查档路线")
                .font(.headline)

            Text("随时可以选择。请按题意从以下两项中选一项。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            ForEach(2..<4, id: \.self) { index in
                choiceButton(index: index, title: board.cards[index])
            }

            submitButton("提交查档选择")
        }
        .task(id: scenePhase == .active ? windowAnchor : nil) {
            guard scenePhase == .active else { return }

            let anchor = windowAnchor

            // 一次进入或手动刷新最多安排两个边界更新。
            // 保留手动刷新和提交时复核，不建立永久定时器。
            for _ in 0..<2 {
                guard !Task.isCancelled,
                      scenePhase == .active,
                      windowAnchor == anchor else {
                    return
                }

                let now = Date()

                guard let boundary = window.nextBoundary(after: now) else {
                    return
                }

                let delay = boundary.timeIntervalSince(now)

                guard delay.isFinite,
                      delay > 0,
                      delay <= 90_000 else {
                    return
                }

                do {
                    try await Task.sleep(for: .seconds(delay + 0.1))
                } catch {
                    return
                }

                guard !Task.isCancelled,
                      scenePhase == .active,
                      windowAnchor == anchor else {
                    return
                }

                windowSample = Date()
                windowMessage = nil
            }
        }
    }

    private func refreshWindow() {
        guard board.kind == "timeWindow" else { return }
        let now = Date()
        windowAnchor = now
        windowSample = now
        windowMessage = nil
    }

    // MARK: 公用交互

    private func choiceButton(index: Int, title: String) -> some View {
        let selected = play.selection == index

        return Button {
            guard board.cards.indices.contains(index) else { return }
            play.selection = index
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .accessibilityHidden(true)

                Text(title)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinSecondary)
        .tint(selected ? CheinColor.accent : Color.secondary)
        .accessibilityLabel(Text("选择\(title)"))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func submitButton(_ title: String) -> some View {
        let isReady = play.answer(
            for: board,
            voicePassed: audio.voicePassed
        ) != nil

        return Button {
            guard scenePhase == .active,
                  let answer = play.answer(
                    for: board,
                    voicePassed: audio.voicePassed
                  ) else {
                return
            }

            audio.stopPlayback()
            submit?(answer)
        } label: {
            Text(title)
                .frame(maxWidth: .infinity, minHeight: 36)
        }
        .buttonStyle(.cheinPrimary)
        .disabled(!isReady || scenePhase != .active)
    }
}
