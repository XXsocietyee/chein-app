import SwiftUI
import CheinDesign
import UIKit
import Combine
import CoreMotion
import CoreLocation
import AVFoundation
import Vision
import ImageIO

enum StudioKitFieldMode: Equatable, Sendable {
    case steps(Int)
    case walk(Int)
    case photoCheck(Int)
    case scan
    case compass(Int)

    init?(board: StudioKitBoard) {
        guard board.cards.count == 2,
              board.cards.allSatisfy({
                  !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
              }) else {
            return nil
        }

        switch board.kind {
        case "steps" where (5...300).contains(board.number):
            self = .steps(board.number)
        case "walk" where (10...300).contains(board.number):
            self = .walk(board.number)
        case "photoCheck" where (0...2).contains(board.number):
            self = .photoCheck(board.number)
        case "scan":
            self = .scan
        case "compass" where (0...359).contains(board.number):
            self = .compass(board.number)
        default:
            return nil
        }
    }

    func archiveAnswer(index: Int) -> [String]? {
        guard (0..<2).contains(index) else { return nil }
        return ["archive", String(index)]
    }

    func motionReading(
        steps: Double,
        distance: Double?
    ) -> StudioKitFieldReading? {
        switch self {
        case .steps:
            guard steps.isFinite, steps >= 0,
                  let count = Int(exactly: steps) else {
                return nil
            }
            return .steps(count)

        case .walk:
            guard let distance, distance.isFinite, distance >= 0,
                  let meters = Int(exactly: distance.rounded(.down)) else {
                return nil
            }
            return .meters(meters)

        default:
            return nil
        }
    }

    static func isValidClue(_ value: String) -> Bool {
        let bytes = value.utf8
        guard (9...30).contains(bytes.count),
              bytes.starts(with: "CHEIN-".utf8) else {
            return false
        }

        return bytes.dropFirst(6).allSatisfy { byte in
            (65...90).contains(byte) || (48...57).contains(byte)
        }
    }

    func answer(for reading: StudioKitFieldReading) -> [String]? {
        switch (self, reading) {
        case let (.steps(goal), .steps(actual)):
            guard (5...300).contains(goal), (goal...999_999).contains(actual) else {
                return nil
            }
            return ["steps", String(actual)]

        case let (.walk(goal), .meters(actual)):
            guard (10...300).contains(goal), (goal...999_999).contains(actual) else {
                return nil
            }
            return ["meters", String(actual)]

        case let (.photoCheck(target), .vision(detected)):
            guard (0...2).contains(target), target == detected else {
                return nil
            }
            return ["vision", String(target)]

        case let (.scan, .clue(value)):
            guard Self.isValidClue(value) else { return nil }
            return ["scan", value]

        case let (.compass(target), .bearing(bearing)):
            guard (0...359).contains(target),
                  bearing.target == target,
                  bearing.isReliable,
                  bearing.isAligned else {
                return nil
            }
            return ["bearing", String(bearing.degrees)]

        default:
            return nil
        }
    }
}

struct StudioKitFieldBearing: Equatable, Sendable {
    let target: Int
    let degrees: Int
    let isReliable: Bool
    let isAligned: Bool

    init?(magnetic: Double, accuracy: Double, target: Int) {
        guard (0...359).contains(target),
              magnetic.isFinite,
              magnetic >= 0, magnetic < 360,
              accuracy.isFinite, accuracy >= 0 else {
            return nil
        }

        let difference = abs(magnetic - Double(target))
        let circularError = min(difference, 360 - difference)

        self.target = target
        self.degrees = Int(magnetic.rounded()) % 360
        self.isReliable = accuracy <= 25
        self.isAligned = circularError <= 15
    }

    static func isFresh(
        timestamp: Date,
        startedAt: Date,
        now: Date
    ) -> Bool {
        let age = now.timeIntervalSince(timestamp)
        return timestamp >= startedAt && age >= 0 && age <= 5
    }
}

enum StudioKitFieldReading: Equatable, Sendable {
    case steps(Int)
    case meters(Int)
    case vision(Int)
    case clue(String)
    case bearing(StudioKitFieldBearing)
}

private extension StudioKitFieldMode {
    var startTitle: String {
        switch self {
        case .steps:
            return "开始计步"
        case .walk:
            return "开始记录步行距离"
        case .photoCheck:
            return "打开相机拍摄"
        case .scan:
            return "打开相机扫码"
        case .compass:
            return "开始测量朝向"
        }
    }

    var instructions: String {
        switch self {
        case .steps(let goal):
            return "从开始后累计步行 \(goal) 步。需要运动与健身权限。步行时请收好手机，不要边走边看屏幕，停稳后再查看和提交。仅提交本次实际步数。"

        case .walk(let goal):
            return "从开始后累计步行 \(goal) 米。需要运动与健身权限，使用设备计步器估算距离，不使用定位。步行时请收好手机，停稳后再查看和提交。仅提交本次实际整米数。"

        case .photoCheck:
            return "请拍摄\(photoTarget)。需要相机权限。请避开人脸、证件和私人信息。照片仅在本机临时检测，不保存、不上传，也不提取文字原文。仅提交检测目标的类别。"

        case .scan:
            return "仅拍摄本游戏提供的 CHEIN- 开头的线索二维码。需要相机权限。请勿拍摄私人信息、付款码或其他二维码。照片不保存、不上传，不会打开链接。确认后仅提交符合格式的线索原文。"

        case .compass(let target):
            return "目标为磁北起顺时针 \(target)°。需要使用期间的定位权限，无需精确位置。仅读取磁北朝向，不启动经纬度定位。请站稳，将手机平放，让手机顶部指向目标。仅提交当前磁北角度。"
        }
    }

    var photoTarget: String {
        switch self {
        case .photoCheck(0):
            return "一张边缘清晰、四角完整的矩形纸片等物体"
        case .photoCheck(1):
            return "清晰可读的印刷文字"
        case .photoCheck(2):
            return "完整、清晰的条码"
        default:
            return "本游戏的线索二维码"
        }
    }

    var shutterTitle: String {
        switch self {
        case .scan:
            return "拍摄并读取线索码"
        default:
            return "拍摄并检测"
        }
    }

    var waitingText: String {
        switch self {
        case .steps:
            return "正在等待本次步数，计步器更新可能需要一些时间。"
        case .walk:
            return "正在等待本次步行距离，计步器更新可能需要一些时间。"
        case .compass:
            return "正在等待有效的磁北朝向。请远离磁铁、大型金属和强电设备。"
        default:
            return "正在准备设备。"
        }
    }

    var submitTitle: String {
        switch self {
        case .steps:
            return "提交本次步数"
        case .walk:
            return "提交本次距离"
        case .photoCheck:
            return "提交检测结果"
        case .scan:
            return "提交线索码"
        case .compass:
            return "提交当前朝向"
        }
    }
}

@MainActor
struct StudioKitField: View {
    let board: StudioKitBoard
    let submit: ([String]) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var device = StudioKitFieldDevice()

    private var checkpoint: StudioKitSelection? {
        guard case .archive(let index?) = device.phase else { return nil }
        return .archive(index)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let mode = StudioKitFieldMode(board: board) {
                Text("仅供休闲试局，不证明真实到访，不发放奖励。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Text("请先在安全地点停稳。离开本页、锁屏或切换到后台会停止设备操作。")
                    .font(.subheadline)

                if case .archive(let selected) = device.phase {
                    archiveContent(mode: mode, selected: selected)
                } else {
                    Text(mode.instructions)
                        .font(.subheadline)

                    deviceContent(mode: mode)

                    Divider()

                    Button {
                        device.openArchive()
                    } label: {
                        Label("查阅档案答题（替代方式）", systemImage: "doc.text")
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .buttonStyle(.cheinSecondary)

                    Text("无需使用设备或授予权限。切换后会停止本次设备操作，请根据档案选择答案。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else {
                Label("这道题的设备参数或档案选项不完整。", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
                Text("请返回后重新打开题目。")
                    .font(.subheadline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .disabled(scenePhase != .active)
        .studioKitSelection(checkpoint) { saved in
            guard case .archive(let index) = saved, saved.fits(board) else { return }
            device.openArchive()
            device.selectArchive(index)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                device.interrupt()
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: UIApplication.willResignActiveNotification
            )
        ) { _ in
            device.interrupt()
        }
        .onDisappear {
            device.stop()
        }
    }

    @ViewBuilder
    private func deviceContent(mode: StudioKitFieldMode) -> some View {
        switch device.phase {
        case .idle:
            startButton(mode: mode, retry: false)

        case .preparing:
            Text("正在准备设备。如出现系统授权提示，请自行选择是否允许。")
                .font(.subheadline)
            stopButton

        case .measuring(let reading):
            if let reading {
                readingContent(reading, mode: mode)
                submitButton(mode: mode, reading: reading)
            } else {
                Text(mode.waitingText)
                    .font(.subheadline)
            }
            stopButton

        case .preview(let camera):
            Text("请将\(mode.photoTarget)放在取景框中央，保持手机稳定。")
                .font(.subheadline)

            StudioKitFieldPreview(camera: camera)
                .frame(maxWidth: .infinity)
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
                .privacySensitive()

            Button {
                guard scenePhase == .active else { return }
                device.capture()
            } label: {
                Label(mode.shutterTitle, systemImage: "camera")
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.cheinPrimary)

            stopButton

        case .analyzing:
            Text("正在本机检测刚刚拍摄的画面…")
                .font(.subheadline)
            stopButton

        case .captured(let reading):
            readingContent(reading, mode: mode)
            submitButton(mode: mode, reading: reading)

            Button("重新开始") {
                guard scenePhase == .active else { return }
                device.start(mode)
            }
            .buttonStyle(.cheinSecondary)

        case .failed(let message):
            Label {
                Text(message)
            } icon: {
                Image(systemName: "exclamationmark.triangle")
            }
            .font(.subheadline)

            startButton(mode: mode, retry: true)

        case .archive:
            EmptyView()
        }
    }

    private func startButton(
        mode: StudioKitFieldMode,
        retry: Bool
    ) -> some View {
        Button {
            guard scenePhase == .active else { return }
            device.start(mode)
        } label: {
            Text(retry ? "重试 · \(mode.startTitle)" : mode.startTitle)
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.cheinPrimary)
    }

    private var stopButton: some View {
        Button("停止本次操作") {
            device.stop()
        }
        .buttonStyle(.cheinSecondary)
    }

    @ViewBuilder
    private func readingContent(
        _ reading: StudioKitFieldReading,
        mode: StudioKitFieldMode
    ) -> some View {
        switch (mode, reading) {
        case let (.steps(goal), .steps(actual)):
            motionProgress(actual: actual, goal: goal, unit: "步")

        case let (.walk(goal), .meters(actual)):
            motionProgress(actual: actual, goal: goal, unit: "米")

        case let (.compass(target), .bearing(bearing)):
            VStack(alignment: .leading, spacing: 8) {
                Text("当前磁北朝向 \(bearing.degrees)°")
                    .font(.title2.monospacedDigit())

                Text("目标 \(target)°，允许偏差 15°，要求测量精度不大于 25°。")
                    .font(.subheadline)

                if !bearing.isReliable {
                    Text("当前精度不足，请远离磁性物品，保持手机平稳。")
                } else if !bearing.isAligned {
                    Text("请原地缓慢调整手机朝向。")
                } else {
                    Label("当前朝向符合要求，请保持稳定。", systemImage: "checkmark.circle")
                }
            }

        case (.photoCheck, .vision):
            Label("已在本机检测到目标，可以提交。", systemImage: "checkmark.circle")

        case let (.scan, .clue(value)):
            VStack(alignment: .leading, spacing: 8) {
                Label("已读取符合格式的游戏线索码。", systemImage: "qrcode")
                Text(verbatim: value)
                    .font(.body.monospaced())
                    .privacySensitive()
                Text("请确认这是本游戏的线索，再提交判定。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

        default:
            Text("本次读数不可用，请停止后重试。")
        }
    }

    private func motionProgress(
        actual: Int,
        goal: Int,
        unit: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("本次 \(actual) \(unit) / 目标 \(goal) \(unit)")
                .font(.title3.monospacedDigit())

            ProgressView(
                value: Double(min(actual, goal)),
                total: Double(goal)
            )
            .accessibilityLabel("本次进度")
            .accessibilityValue("已完成 \(actual) \(unit)，目标 \(goal) \(unit)")

            if actual >= goal {
                Label("已达到目标，请停稳后提交。", systemImage: "checkmark.circle")
            } else {
                Text("还差 \(goal - actual) \(unit)。请注意周围安全，停稳后再查看。")
                    .font(.subheadline)
            }
        }
    }

    private func submitButton(
        mode: StudioKitFieldMode,
        reading: StudioKitFieldReading
    ) -> some View {
        Button {
            guard scenePhase == .active,
                  let answer = device.takeAnswer(for: mode) else {
                return
            }
            submit(answer)
        } label: {
            Text(mode.submitTitle)
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.cheinPrimary)
        .disabled(mode.answer(for: reading) == nil)
    }

    @ViewBuilder
    private func archiveContent(
        mode: StudioKitFieldMode,
        selected: Int?
    ) -> some View {
        Text("档案答题（替代方式）")
            .font(.headline)

        Text("请选择一个档案选项，确认后提交判定。")
            .font(.subheadline)
            .foregroundStyle(.secondary)

        ForEach(board.cards.indices, id: \.self) { index in
            Button {
                device.selectArchive(index)
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(
                        systemName: selected == index
                            ? "checkmark.circle.fill"
                            : "circle"
                    )
                    .accessibilityHidden(true)

                    Text(verbatim: board.cards[index])
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minHeight: 32)
            }
            .buttonStyle(.cheinSecondary)
            .accessibilityAddTraits(selected == index ? .isSelected : [])
        }

        Button {
            guard scenePhase == .active,
                  case .archive(let index?) = device.phase,
                  let answer = mode.archiveAnswer(index: index) else {
                return
            }
            submit(answer)
        } label: {
            Text("提交档案选择")
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.cheinPrimary)
        .disabled(selected == nil)

        Button("返回设备方式") {
            device.stop()
        }
        .buttonStyle(.cheinSecondary)
    }
}

@MainActor
private final class StudioKitFieldDevice: NSObject, ObservableObject, CLLocationManagerDelegate {
    enum Phase {
        case idle
        case archive(Int?)
        case preparing
        case measuring(StudioKitFieldReading?)
        case preview(StudioKitFieldCamera)
        case analyzing
        case captured(StudioKitFieldReading)
        case failed(String)
    }

    @Published private(set) var phase: Phase = .idle

    private var generation: UInt64 = 0
    private var pedometer: CMPedometer?
    private var locationManager: CLLocationManager?
    private var camera: StudioKitFieldCamera?
    private var headingTarget: Int?
    private var headingStartedAt: Date?
    private var latestHeadingDate: Date?
    private var timeout: Task<Void, Never>?

    func start(_ mode: StudioKitFieldMode) {
        let usageKey: String
        switch mode {
        case .steps, .walk: usageKey = "NSMotionUsageDescription"
        case .photoCheck, .scan: usageKey = "NSCameraUsageDescription"
        case .compass: usageKey = "NSLocationWhenInUseUsageDescription"
        }
        guard let usage = Bundle.main.object(forInfoDictionaryKey: usageKey) as? String,
              !usage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            finish(.failed("当前版本未提供该设备的权限说明，请改用档案答题。"))
            return
        }
        finish(.preparing)
        let token = generation

        switch mode {
        case .steps, .walk:
            beginMotion(mode, token: token)
        case .photoCheck, .scan:
            beginCamera(mode, token: token)
        case .compass(let target):
            beginCompass(target: target)
        }
    }

    func stop() {
        finish(.idle)
    }

    func interrupt() {
        switch phase {
        case .idle, .archive, .failed:
            return
        case .preparing, .measuring, .preview, .analyzing, .captured:
            finish(.failed("本次设备操作已中止。返回前台并停稳后可以重新开始。如刚完成授权，请再点一次重试。"))
        }
    }

    func openArchive() {
        finish(.archive(nil))
    }

    func selectArchive(_ index: Int) {
        guard case .archive = phase, (0..<2).contains(index) else {
            return
        }
        phase = .archive(index)
    }

    func takeAnswer(for mode: StudioKitFieldMode) -> [String]? {
        let reading: StudioKitFieldReading

        switch phase {
        case .measuring(let current):
            guard let current else { return nil }
            reading = current
        case .captured(let current):
            reading = current
        default:
            return nil
        }

        if case .bearing = reading {
            guard let startedAt = headingStartedAt,
                  let timestamp = latestHeadingDate,
                  StudioKitFieldBearing.isFresh(
                      timestamp: timestamp,
                      startedAt: startedAt,
                      now: Date()
                  ) else {
                finish(.failed("朝向读数已过期，请重新测量后提交。"))
                return nil
            }
        }

        guard let answer = mode.answer(for: reading) else {
            return nil
        }

        finish(.idle)
        return answer
    }

    private func finish(_ next: Phase) {
        generation &+= 1
        cancelTimeout()

        pedometer?.stopUpdates()
        pedometer = nil

        locationManager?.stopUpdatingHeading()
        locationManager?.delegate = nil
        locationManager = nil
        headingTarget = nil
        headingStartedAt = nil
        latestHeadingDate = nil

        camera?.stop()
        camera = nil

        phase = next
    }

    private func cancelTimeout() {
        timeout?.cancel()
        timeout = nil
    }

    private func armTimeout(seconds: UInt64, message: String) {
        cancelTimeout()
        let token = generation

        timeout = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: seconds * 1_000_000_000)
            } catch {
                return
            }

            guard let self, !Task.isCancelled,
                  self.generation == token else {
                return
            }
            self.finish(.failed(message))
        }
    }

    private func beginMotion(_ mode: StudioKitFieldMode, token: UInt64) {
        let available: Bool

        switch mode {
        case .steps:
            available = CMPedometer.isStepCountingAvailable()
        case .walk:
            available = CMPedometer.isDistanceAvailable()
        default:
            return
        }

        guard available else {
            finish(.failed("当前设备无法提供所需的运动数据，可以改用档案答题。"))
            return
        }

        switch CMPedometer.authorizationStatus() {
        case .denied, .restricted:
            finish(.failed("运动与健身权限未开启。可以在系统设置中检查权限后重试，或改用档案答题。"))
            return
        case .authorized, .notDetermined:
            break
        @unknown default:
            finish(.failed("无法确认运动与健身权限，请重试或改用档案答题。"))
            return
        }

        let sensor = CMPedometer()
        pedometer = sensor
        phase = .measuring(nil)

        armTimeout(
            seconds: 90,
            message: "暂时没有收到运动数据。请检查设备与运动权限，停稳后重试或改用档案答题。"
        )

        let startedAt = Date()

        sensor.startUpdates(from: startedAt) { [weak self] data, error in
            let hasError = error != nil
            let steps = data?.numberOfSteps.doubleValue
            let distance = data?.distance?.doubleValue

            Task { @MainActor [weak self] in
                guard let self, self.generation == token,
                      case .measuring(let previous) = self.phase else {
                    return
                }

                guard !hasError, let steps else {
                    self.finish(.failed("无法读取本次运动数据。请检查运动与健身权限后重试，或改用档案答题。"))
                    return
                }

                guard let reading = mode.motionReading(
                    steps: steps,
                    distance: distance
                ) else {
                    if case .walk = mode {
                        self.finish(.failed("计步器没有提供有效的步行距离，无法用步数代替米数。请重试或改用档案答题。"))
                    } else {
                        self.finish(.failed("计步器返回的步数不可用，请重试或改用档案答题。"))
                    }
                    return
                }

                guard previous != reading else { return }
                if mode.answer(for: reading) != nil {
                    self.finish(.captured(reading))
                    return
                }
                if previous == nil {
                    self.armTimeout(seconds: 900, message: "本次运动测量已结束，请停稳后重试或改用档案答题。")
                }
                self.phase = .measuring(reading)
            }
        }
    }

    private func beginCompass(target: Int) {
        guard CLLocationManager.headingAvailable() else {
            finish(.failed("当前设备不支持磁北朝向测量，可以改用档案答题。"))
            return
        }

        // Consent gate (#614 / #677, owner 2026-12-22): the compass uses location services only while the current
        // agreement is in force. The player started this reading with a tap, so a refusal shows the agreement first.
        let token = generation
        Task { @MainActor [weak self] in
            let agreed = await UsageConsentLocationGate.ensure()
            guard let self, self.generation == token, case .preparing = self.phase else { return }
            guard agreed else {
                self.finish(.failed("朝向测量权限不可用。可以检查系统定位服务及使用期间的权限，无需开启精确位置，也可以改用档案答题。"))
                return
            }
            self.startCompass(target: target)
        }
    }

    private func startCompass(target: Int) {
        let manager = CLLocationManager()
        locationManager = manager
        headingTarget = target
        manager.delegate = self

        armTimeout(
            seconds: 180,
            message: "朝向测量超时，请远离磁场干扰后重试或改用档案答题。"
        )

        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else {
            updateCompassAuthorization(manager)
        }
    }

    private func updateCompassAuthorization(_ manager: CLLocationManager) {
        guard manager === locationManager else { return }

        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            guard case .preparing = phase else { return }

            manager.headingOrientation = .portrait
            manager.headingFilter = kCLHeadingFilterNone
            headingStartedAt = Date()
            latestHeadingDate = nil
            phase = .measuring(nil)
            manager.startUpdatingHeading()

        case .denied, .restricted:
            finish(.failed("朝向测量权限不可用。可以检查系统定位服务及使用期间的权限，无需开启精确位置，也可以改用档案答题。"))

        case .notDetermined:
            break

        @unknown default:
            finish(.failed("无法确认朝向测量权限，请重试或改用档案答题。"))
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(
        _ manager: CLLocationManager
    ) {
        Task { @MainActor [weak self, weak manager] in
            guard let self, let manager else { return }
            self.updateCompassAuthorization(manager)
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didUpdateHeading newHeading: CLHeading
    ) {
        let magnetic = newHeading.magneticHeading
        let accuracy = newHeading.headingAccuracy
        let timestamp = newHeading.timestamp

        Task { @MainActor [weak self, weak manager] in
            guard let self, let manager,
                  manager === self.locationManager,
                  case .measuring(let previous) = self.phase,
                  let target = self.headingTarget,
                  let startedAt = self.headingStartedAt else {
                return
            }

            if let last = self.latestHeadingDate, timestamp < last {
                return
            }

            guard StudioKitFieldBearing.isFresh(
                timestamp: timestamp,
                startedAt: startedAt,
                now: Date()
            ) else {
                return
            }

            self.latestHeadingDate = timestamp

            guard let bearing = StudioKitFieldBearing(
                magnetic: magnetic,
                accuracy: accuracy,
                target: target
            ) else {
                if previous != nil {
                    self.phase = .measuring(nil)
                }
                return
            }

            let reading = StudioKitFieldReading.bearing(bearing)

            if previous != reading {
                self.phase = .measuring(reading)
            }
        }
    }

    nonisolated func locationManager(
        _ manager: CLLocationManager,
        didFailWithError error: Error
    ) {
        Task { @MainActor [weak self, weak manager] in
            guard let self, let manager,
                  manager === self.locationManager else {
                return
            }

            self.finish(.failed("朝向测量已中断。请检查权限并远离磁场干扰，停稳后重试或改用档案答题。"))
        }
    }

    private func beginCamera(_ mode: StudioKitFieldMode, token: UInt64) {
        guard AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .back
        ) != nil else {
            finish(.failed("当前设备没有可用的后置相机，可以改用档案答题。"))
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            prepareCamera(mode, token: token)

        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor [weak self] in
                    guard let self, self.generation == token,
                          case .preparing = self.phase else {
                        return
                    }

                    if granted {
                        self.prepareCamera(mode, token: token)
                    } else {
                        self.finish(.failed("相机权限未开启。可以在系统设置中允许使用相机后重试，或改用档案答题。"))
                    }
                }
            }

        case .denied, .restricted:
            finish(.failed("相机权限不可用。可以在系统设置中检查相机权限后重试，或改用档案答题。"))

        @unknown default:
            finish(.failed("无法确认相机权限，请重试或改用档案答题。"))
        }
    }

    private func prepareCamera(_ mode: StudioKitFieldMode, token: UInt64) {
        guard generation == token, case .preparing = phase else {
            return
        }

        let controller = StudioKitFieldCamera(mode: mode) { [weak self] event in
            Task { @MainActor [weak self] in
                guard let self, self.generation == token else { return }

                switch event {
                case .ready:
                    guard case .preparing = self.phase,
                          let camera = self.camera else {
                        return
                    }
                    self.armTimeout(seconds: 120, message: "已关闭闲置取景框，请重新拍摄或改用档案答题。")
                    self.phase = .preview(camera)

                case .detected(let reading):
                    guard case .analyzing = self.phase,
                          mode.answer(for: reading) != nil else {
                        self.finish(.failed("检测结果无效，请重新拍摄或改用档案答题。"))
                        return
                    }
                    self.finish(.captured(reading))

                case .failed(let message):
                    self.finish(.failed(message))
                }
            }
        }

        camera = controller

        armTimeout(
            seconds: 25,
            message: "相机启动超时，请检查相机是否被占用后重试，或改用档案答题。"
        )

        controller.start()
    }

    func capture() {
        guard case .preview(let controller) = phase,
              controller === camera else {
            return
        }

        phase = .analyzing

        armTimeout(
            seconds: 30,
            message: "本次拍摄或检测超时，请重新拍摄或改用档案答题。"
        )

        controller.capture()
    }
}

private final class StudioKitFieldCamera: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    enum Event: Sendable {
        case ready
        case detected(StudioKitFieldReading)
        case failed(String)
    }

    let session = AVCaptureSession()

    private let mode: StudioKitFieldMode
    private let send: @Sendable (Event) -> Void
    private let queue = DispatchQueue(
        label: "Questify.StudioKitField.camera",
        qos: .userInitiated
    )
    private let output = AVCapturePhotoOutput()
    private let lock = NSLock()

    // 以下两个成员只在持锁时访问。
    private var cancelled = false
    private var activeRequest: VNRequest?

    // 以下成员仅由相机串行队列访问。
    private var observers: [NSObjectProtocol] = []
    private var shutterPressed = false
    private var rotationAngle: CGFloat = 90

    init(
        mode: StudioKitFieldMode,
        send: @escaping @Sendable (Event) -> Void
    ) {
        self.mode = mode
        self.send = send
        super.init()
    }

    private var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func start() {
        queue.async { [self] in
            guard !isCancelled else { return }

            guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized,
                  let device = AVCaptureDevice.default(
                      .builtInWideAngleCamera,
                      for: .video,
                      position: .back
                  ),
                  let input = try? AVCaptureDeviceInput(device: device) else {
                fail("无法连接后置相机，请检查权限和设备后重试，或改用档案答题。")
                return
            }

            session.beginConfiguration()

            if session.canSetSessionPreset(.photo) {
                session.sessionPreset = .photo
            }

            guard session.canAddInput(input) else {
                session.commitConfiguration()
                fail("当前相机输入不可用，请重试或改用档案答题。")
                return
            }

            session.addInput(input)

            guard session.canAddOutput(output) else {
                session.commitConfiguration()
                fail("当前设备无法完成拍摄，请重试或改用档案答题。")
                return
            }

            session.addOutput(output)
            session.commitConfiguration()

            guard !isCancelled else { return }

            observeSession()
            session.startRunning()

            guard !isCancelled else {
                if session.isRunning {
                    session.stopRunning()
                }
                return
            }

            guard session.isRunning, !session.isInterrupted else {
                fail("相机当前不可用，请结束其他相机操作后重试，或改用档案答题。")
                return
            }

            send(.ready)
        }
    }

    private func observeSession() {
        let center = NotificationCenter.default

        let interrupted = center.addObserver(
            forName: AVCaptureSession.wasInterruptedNotification,
            object: session,
            queue: nil
        ) { [weak self] _ in
            self?.fail("相机使用已中断，请停稳后重新打开相机，或改用档案答题。")
        }

        let runtimeError = center.addObserver(
            forName: AVCaptureSession.runtimeErrorNotification,
            object: session,
            queue: nil
        ) { [weak self] _ in
            self?.fail("相机发生错误，请重新打开相机，或改用档案答题。")
        }

        observers = [interrupted, runtimeError]
    }

    func updateRotation(_ angle: CGFloat) {
        queue.async { [self] in
            guard !isCancelled, !shutterPressed else { return }
            rotationAngle = angle
        }
    }

    func capture() {
        queue.async { [self] in
            guard !isCancelled, !shutterPressed else { return }

            guard session.isRunning, !session.isInterrupted,
                  let connection = output.connection(with: .video),
                  connection.isEnabled,
                  connection.isActive else {
                fail("相机暂时无法拍摄，请重新打开相机后重试。")
                return
            }

            shutterPressed = true

            if connection.isVideoRotationAngleSupported(rotationAngle) {
                connection.videoRotationAngle = rotationAngle
            }

            let settings = AVCapturePhotoSettings()
            output.capturePhoto(with: settings, delegate: self)
        }
    }

    func stop() {
        lock.lock()
        guard !cancelled else {
            lock.unlock()
            return
        }

        cancelled = true
        let request = activeRequest
        activeRequest = nil
        lock.unlock()

        request?.cancel()

        queue.async { [self] in
            removeObservers()

            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    private func removeObservers() {
        let center = NotificationCenter.default
        for observer in observers {
            center.removeObserver(observer)
        }
        observers.removeAll()
    }

    private func fail(_ message: String) {
        guard !isCancelled else { return }
        stop()
        send(.failed(message))
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        guard !isCancelled else { return }

        guard error == nil, let image = photo.cgImageRepresentation() else {
            fail("本次照片无法读取，请保持手机稳定后重新拍摄。")
            return
        }

        let orientationNumber = photo.metadata[
            kCGImagePropertyOrientation as String
        ] as? NSNumber

        let orientation = orientationNumber.flatMap {
            CGImagePropertyOrientation(rawValue: $0.uint32Value)
        } ?? .up

        queue.async { [self] in
            guard !isCancelled else { return }

            removeObservers()

            if session.isRunning {
                session.stopRunning()
            }

            guard !isCancelled else { return }

            autoreleasepool {
                detect(image: image, orientation: orientation)
            }
        }
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
        error: Error?
    ) {
        if error != nil {
            fail("本次拍摄未完成，请重新拍摄或改用档案答题。")
        }
    }

    private func detect(
        image: CGImage,
        orientation: CGImagePropertyOrientation
    ) {
        let request: VNRequest

        switch mode {
        case .photoCheck(0):
            let rectangles = VNDetectRectanglesRequest()
            rectangles.maximumObservations = 4
            rectangles.minimumConfidence = 0.65
            rectangles.minimumSize = 0.12
            rectangles.minimumAspectRatio = 0.2
            rectangles.quadratureTolerance = 25
            request = rectangles

        case .photoCheck(1):
            // 仅检测文字区域，不执行 OCR，不取得文字内容。
            let text = VNDetectTextRectanglesRequest()
            text.reportCharacterBoxes = false
            request = text

        case .photoCheck(2), .scan:
            request = VNDetectBarcodesRequest()

        default:
            fail("当前题目不支持相机检测，请返回题目后重试。")
            return
        }

        lock.lock()
        guard !cancelled else {
            lock.unlock()
            return
        }
        activeRequest = request
        lock.unlock()

        defer {
            lock.lock()
            activeRequest = nil
            lock.unlock()
        }

        let handler = VNImageRequestHandler(
            cgImage: image,
            orientation: orientation,
            options: [:]
        )

        do {
            try handler.perform([request])
        } catch {
            if !isCancelled {
                fail("本机检测未完成，请改善光线并重新拍摄，或改用档案答题。")
            }
            return
        }

        guard !isCancelled else { return }

        switch mode {
        case .photoCheck(let target):
            guard request.results?.isEmpty == false else {
                fail("未检测到\(mode.photoTarget)。请让目标完整入镜、改善光线后重新拍摄。")
                return
            }

            send(.detected(.vision(target)))

        case .scan:
            guard let barcodeRequest = request as? VNDetectBarcodesRequest,
                  let observations = barcodeRequest.results,
                  observations.count == 1,
                  let observation = observations.first,
                  observation.symbology == .qr,
                  let value = observation.payloadStringValue,
                  StudioKitFieldMode.isValidClue(value) else {
                fail("未发现唯一且符合格式的游戏线索二维码。请只将本游戏的线索码放入画面，再重新拍摄。")
                return
            }

            send(.detected(.clue(value)))

        default:
            fail("本次检测类型不可用，请返回题目后重试。")
        }
    }
}

@MainActor
private struct StudioKitFieldPreview: UIViewRepresentable {
    let camera: StudioKitFieldCamera

    func makeUIView(context: Context) -> StudioKitFieldPreviewSurface {
        let view = StudioKitFieldPreviewSurface()
        view.backgroundColor = .black
        view.connect(camera)
        return view
    }

    func updateUIView(
        _ uiView: StudioKitFieldPreviewSurface,
        context: Context
    ) {
        uiView.connect(camera)
    }

    static func dismantleUIView(
        _ uiView: StudioKitFieldPreviewSurface,
        coordinator: ()
    ) {
        uiView.disconnect()
    }
}

@MainActor
private final class StudioKitFieldPreviewSurface: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    private weak var camera: StudioKitFieldCamera?
    private var lastAngle: CGFloat?

    private var previewLayer: AVCaptureVideoPreviewLayer? {
        layer as? AVCaptureVideoPreviewLayer
    }

    func connect(_ camera: StudioKitFieldCamera) {
        guard self.camera !== camera else { return }

        self.camera = camera
        lastAngle = nil
        previewLayer?.videoGravity = .resizeAspect
        previewLayer?.session = camera.session
        setNeedsLayout()
    }

    func disconnect() {
        camera = nil
        lastAngle = nil
        previewLayer?.session = nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        guard let camera,
              let connection = previewLayer?.connection,
              let orientation = window?.windowScene?.interfaceOrientation else {
            return
        }

        let angle: CGFloat

        switch orientation {
        case .portrait:
            angle = 90
        case .portraitUpsideDown:
            angle = 270
        case .landscapeLeft:
            angle = 180
        case .landscapeRight:
            angle = 0
        default:
            return
        }

        guard lastAngle != angle else { return }

        if connection.isVideoRotationAngleSupported(angle) {
            connection.videoRotationAngle = angle
        }

        lastAngle = angle
        camera.updateRotation(angle)
    }
}
