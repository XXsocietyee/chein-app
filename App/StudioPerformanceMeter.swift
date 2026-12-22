#if DEBUG
import SwiftUI
import CheinDesign
import Foundation
import QuartzCore
import Darwin

struct StudioPerformanceMeterStats {
    static let labels = ["menu", "puzzle", "map", "video", "ar", "audio", "web", "director"]
    static let overflowBin = 10_000

    // 固定容量直方图，每格 0.1 ms，最后一格收纳所有 ≥ 1000 ms 的间隔。
    private(set) var bins: [Int] = []
    private(set) var entries = Array(repeating: 0, count: StudioPerformanceMeterStats.labels.count)
    private(set) var samples = 0
    private(set) var slowFrames = 0
    private(set) var maximum: UInt64 = 0
    private var lastScene: Int?
    private var activeSince: UInt64?
    private var previousFrame: UInt64?
    private var accumulated: UInt64 = 0
    private var pausedAt: UInt64 = 0

    var switches: Int { max(0, entries.reduce(0, +) - 1) }

    mutating func resume(at now: UInt64, scene: String) {
        guard activeSince == nil, now >= pausedAt else { return }
        if bins.isEmpty {
            bins = Array(repeating: 0, count: Self.overflowBin + 1)
        }
        activeSince = now
        previousFrame = nil
        enter(scene)
    }

    mutating func enter(_ scene: String) {
        guard activeSince != nil,
              let index = Self.labels.firstIndex(of: scene),
              index != lastScene else { return }
        entries[index] += 1
        lastScene = index
    }

    mutating func pause(at now: UInt64) {
        guard let start = activeSince, now >= (previousFrame ?? start) else { return }
        accumulated += now - start
        pausedAt = now
        activeSince = nil
        previousFrame = nil
    }

    func activeNanoseconds(at now: UInt64) -> UInt64 {
        guard let start = activeSince, now >= start else { return accumulated }
        return accumulated + (now - start)
    }

    mutating func frame(at now: UInt64) {
        guard let start = activeSince, now >= start else { return }
        guard let previous = previousFrame else {
            previousFrame = now
            return
        }
        guard now > previous else { return }
        previousFrame = now
        let interval = now - previous
        let index = Int(min(interval / 100_000, UInt64(Self.overflowBin)))
        bins[index] += 1
        samples += 1
        maximum = max(maximum, interval)
        if interval > 50_000_000 { slowFrames += 1 }
    }

    // 最近秩百分位，返回对应直方图格号。
    func percentileBin(_ percent: Int) -> Int? {
        guard samples > 0, (1...100).contains(percent) else { return nil }
        var rank = (samples / 100) * percent + ((samples % 100) * percent + 99) / 100
        for (index, count) in bins.enumerated() {
            rank -= count
            if rank <= 0 { return index }
        }
        return nil
    }

    func report(at now: UInt64) -> String {
        func percentile(_ p: Int) -> String {
            guard let bin = percentileBin(p) else { return "—" }
            return bin == Self.overflowBin ? "≥1000" : String(format: "%.1f", Double(bin) / 10)
        }
        let minutes = String(format: "%.2f", Double(activeNanoseconds(at: now)) / 60_000_000_000)
        let worst = samples == 0 ? "—" : String(format: "%.2f", Double(maximum) / 1_000_000)
        let visits = zip(Self.labels, entries).map { "\($0) \($1)" }.joined(separator: " · ")
        return """
        前台活跃 \(minutes) 分钟 · 样本 \(samples)
        帧回调间隔（ms）
        P50 \(percentile(50)) · P95 \(percentile(95)) · P99 \(percentile(99))
        最慢 \(worst) ms · 超过 50 ms 共 \(slowFrames) 次
        百分位按 0.1 ms 向下分组，≥1000 ms 合并
        场景切换 \(switches) 次 · 各类进入次数
        \(visits)
        """
    }
}

@MainActor
private final class StudioPerformanceMeterTarget: NSObject {
    weak var owner: StudioPerformanceMeterSession?

    @objc func tick(_ link: CADisplayLink) {
        guard let owner else {
            link.invalidate()
            return
        }
        owner.tick(link)
    }
}

@MainActor
private final class StudioPerformanceMeterSession: ObservableObject {
    enum Status: String {
        case idle = "性能计量", active = "计量中", paused = "计量暂停"
        case stopped = "计量结束", failed = "采样失败"
    }

    static let notice = "仅测前台帧回调间隔，不代表 GPU 帧率，不能判定实际发热或耗电是否合格。"
    @Published private(set) var status: Status = .idle
    @Published private(set) var summary = ""
    @Published var expanded = false {
        didSet {
            if expanded && status == .active { refresh(at: clock) }
        }
    }

    private var stats = StudioPerformanceMeterStats()
    private var link: CADisplayLink?
    private var lastPoll: UInt64 = 0
    private var firstBytes: UInt64?
    private var peakBytes: UInt64?
    private var hottest = 0
    private var clock: UInt64 { DispatchTime.now().uptimeNanoseconds }
    var running: Bool { status == .active || status == .paused }

    deinit { link?.invalidate() }

    func begin(_ scene: String, resuming: Bool = false) {
        if resuming {
            guard status == .paused else { return }
        } else {
            guard !running else { return }
            reset()
        }
        let target = StudioPerformanceMeterTarget()
        target.owner = self
        let display = CADisplayLink(target: target, selector: #selector(StudioPerformanceMeterTarget.tick(_:)))
        link = display
        let now = clock
        stats.resume(at: now, scene: scene)
        status = .active
        refresh(at: now, initial: !resuming)
        display.add(to: .main, forMode: .common)
    }

    func enter(_ scene: String) { stats.enter(scene) }

    func tick(_ display: CADisplayLink) {
        guard display === link, status == .active else { return }
        let now = clock
        stats.frame(at: now)
        if now >= lastPoll, now - lastPoll >= 1_000_000_000 { refresh(at: now) }
    }

    func pause() {
        guard status == .active else { return }
        let now = clock
        link?.invalidate()
        link = nil
        stats.pause(at: now)
        status = .paused
        refresh(at: now)
    }

    func stop() {
        guard running else { return }
        pause()
        status = stats.samples > 0 ? .stopped : .failed
        if status == .failed { summary = "未采到有效帧间隔。请保持应用在前台，重新开始后再停止。" }
    }

    func reset() {
        guard !running else { return }
        stats = StudioPerformanceMeterStats()
        firstBytes = nil
        peakBytes = nil
        hottest = 0
        lastPoll = 0
        summary = ""
        status = .idle
    }

    private func refresh(at now: UInt64, initial: Bool = false) {
        lastPoll = now
        let bytes = Self.footprint()
        if initial { firstBytes = bytes }
        if let bytes { peakBytes = max(peakBytes ?? 0, bytes) }
        let heat = ProcessInfo.processInfo.thermalState.rawValue
        hottest = max(hottest, heat)
        guard expanded || status != .active else { return }
        let names = ["标称", "轻度", "严重", "危急"]
        func thermal(_ value: Int) -> String {
            names.indices.contains(value) ? names[value] : "未知"
        }
        func memory(_ value: UInt64?) -> String {
            guard let value else { return "不可用" }
            return String(format: "%.1f", Double(value) / 1_048_576)
        }
        summary = """
        本机性能计量汇总
        \(stats.report(at: now))
        系统热状态 · 末次 \(thermal(heat)) · 采样最高 \(thermal(hottest))
        内存 footprint（MiB）
        开始 \(memory(firstBytes)) · 末次 \(memory(bytes)) · 采样峰值 \(memory(peakBytes))
        热状态与内存约每秒采样一次
        \(Self.notice)
        """
    }

    private static func footprint() -> UInt64? {
        var info = task_vm_info_data_t()
        let capacity = MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
        var count = mach_msg_type_number_t(capacity)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS,
              let offset = MemoryLayout<task_vm_info_data_t>.offset(of: \.phys_footprint),
              Int(count) * MemoryLayout<integer_t>.size >= offset + MemoryLayout<UInt64>.size,
              info.phys_footprint > 0 else { return nil }
        return info.phys_footprint
    }
}

@MainActor
struct StudioPerformanceMeter: View {
    let scene: String

    static func label(game: String?, field: String?) -> String {
        guard let game else { return "menu" }
        guard game == "field" else { return "puzzle" }
        switch field {
        case "site", "walk": return "map"
        case "sound", "filter": return "audio"
        case "beacon": return "ar"
        case "dial": return "web"
        case "tape": return "video"
        case "director": return "director"
        default: return "puzzle"
        }
    }
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var meter = StudioPerformanceMeterSession()

    var body: some View {
        DisclosureGroup(isExpanded: $meter.expanded) {
            VStack(alignment: .leading, spacing: 8) {
                if meter.status == .idle {
                    Text(verbatim: StudioPerformanceMeterSession.notice)
                    Text("仅本次计量，离开即停止，不落盘。")
                } else {
                    ScrollView {
                        Text(verbatim: meter.summary)
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: meter.status == .failed ? 80 : 170)
                }
                HStack {
                    if meter.running {
                        Button("收起") { meter.expanded = false }
                        Button("停止") { meter.stop() }
                    } else {
                        if meter.status == .stopped {
                            ShareLink(item: meter.summary) { Text("分享汇总") }
                        } else {
                            Button { meter.begin(scene) } label: {
                                Text(verbatim: meter.status == .failed ? "重试" : "开始计量")
                            }
                            .disabled(phase != .active)
                        }
                        if meter.status != .idle {
                            Button("重置") { meter.reset() }
                        }
                    }
                }
                .buttonStyle(.cheinSecondary)
                .font(.callout)
            }
            .font(.caption)
            .padding(.top, 6)
        } label: {
            Text(verbatim: meter.status.rawValue)
                .font(.subheadline.weight(.medium))
                .accessibilityHint("展开或收起本机性能计量")
        }
        .padding(8)
        .frame(maxWidth: meter.expanded ? 310 : 140, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .transaction { if reduceMotion { $0.disablesAnimations = true } }
        .onChange(of: scene) { _, value in meter.enter(value) }
        .onChange(of: phase) { _, value in
            if value == .active { meter.begin(scene, resuming: true) }
            else { meter.pause() }
        }
        .onDisappear { meter.stop() }
    }
}
#endif
