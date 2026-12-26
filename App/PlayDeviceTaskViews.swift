import SwiftUI

@MainActor struct PlayDeviceTaskSection: View {
    @Bindable var model: PlayDeviceCaptureCoordinator
    let task: PlayNodeTask
    var photoFilter: PlayPhotoFilter? = nil
    var unsupportedPhotoSubtype = false
    let interaction: PlayDeviceInteraction
    let onEvidence: (PlayCompletionEvidence, PlayInteractionContext?) -> Void
    /// 刷新 under 本站暂时无法完成 (reads the play again); nil draws the text alone.
    var onRefresh: (() -> Void)? = nil
    private var kind: PlayDeviceKind? {
        switch task { case .scan, .merchantScan: return .scan
        case .arrive: return .location
        case .photo, .merchantPhoto: return .photo
        case .sensor: return .motion
        default: return nil }
    }
    /// MP p03 CTA (index.wxml:1403-1404): 扫码 for a scan; 拍照上传, then 重新拍摄 once a photo is chosen.
    private func captureTitle(_ kind: PlayDeviceKind) -> LocalizedStringKey {
        switch kind {
        case .scan: return "motion2.capture.scan"
        case .photo:
            if case .photo(_, _)? = model.output { return "playx.device.retake" }
            return "nativeR2.city.punch.photo"
        default: return "playx.device.capture"
        }
    }
    var body: some View {
        let outputContext = model.outputInteractionContext, outputID = model.outputID
        // kits.js photo / scan kits: the task line and its button; no 设备凭证 header, no technical lines.
        Section {
            if let kind {
                Text(LocalizedStringKey("playx.device." + kind.rawValue)).cyText(.cardTitle)
                if unsupportedPhotoSubtype { Text("playhost.photo.unsupported") }
                if !model.supports(kind) { Text("playx.device.disabled") }
                CYPillButton(captureTitle(kind), style: .secondary) { Task { await model.capture(kind, photoFilter: photoFilter, interaction: interaction) } }
                    .listRowBackground(Color.clear)
                    .disabled(model.busy || !model.supports(kind) || unsupportedPhotoSubtype).accessibilityIdentifier("playx.device.capture")
                if model.busy { CYSkeleton(label: "playx.loading") }
                if let output = model.output {
                    switch output {
                    case .scan(let code):
                        Text("playx.device.scanCaptured")
                        CYPillButton("playx.review") { onEvidence(.scan(code), outputContext) }.listRowBackground(Color.clear).disabled(!model.canReviewOutput).accessibilityIdentifier("playx.device.review")
                    case .location(let longitude, let latitude, let coordinateSystem, let accuracyMeters, let measuredAt):
                        Text("playx.device.locationCaptured")
                        if let accuracyMeters, accuracyMeters.isFinite {
                            LabeledContent("playx.device.accuracy") { Text(verbatim: "±" + accuracyMeters.formatted(.number.precision(.fractionLength(0))) + " m") }
                        }
                        if PlayArrivalAccuracy.isLow(accuracyMeters) { Text("playx.device.lowAccuracy").cyText(.meta).accessibilityIdentifier("playx.device.lowAccuracy") }
                        Button("playx.review") { onEvidence(.location(longitude: longitude, latitude: latitude, coordinateSystem: coordinateSystem, accuracyMeters: accuracyMeters, measuredAt: measuredAt), outputContext) }
                            .frame(minHeight: CYSpacing.minTouchTarget)
                            .disabled(!model.canReviewOutput || coordinateSystem != "GCJ02").accessibilityIdentifier("playx.device.review")
                    case .photo(let bytes, _):
                        Text("playx.device.photoCaptured")
                        if let image = UIImage(data: bytes) { Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 240).accessibilityLabel(Text("playhost.photo.preview")) }
                        CYPillButton("playhost.photo.upload") { Task { await model.uploadPhoto(expectedOutputID: outputID) } }
                            .listRowBackground(Color.clear)
                            .disabled(!model.canUpload).accessibilityIdentifier("playhost.photo.upload")
                        if model.uploadedPhoto != nil {
                            Button("playx.review") { if let evidence = model.reviewedPhoto(expectedOutputID: outputID) { onEvidence(evidence, outputContext) } }
                                .frame(minHeight: CYSpacing.minTouchTarget)
                                .disabled(!model.canReviewOutput).accessibilityIdentifier("playhost.photo.review")
                        }
                    case .sample: Text("playx.device.motionCaptured")
                    case .unavailable: Text("playx.device.disabled")
                    }
                }
                if let issue = model.issue {
                    // U05-01: permission off / unusable fix are device states, not a server refusal.
                    if kind == .location, issue == .disabled || issue == .invalidAction { PlayLocationCaptureIssueView(issue: issue) }
                    else { PlayExperienceIssueView(issue: issue) }
                }
                // Games lead 12-24: 取消 only while a capture runs or a captured result waits.
                if PlayDeviceTaskSection.hasSomethingToCancel(busy: model.busy, hasOutput: model.output != nil) {
                    Button("playx.cancel", role: .cancel) { model.cancel() }
                        .frame(minHeight: CYSpacing.minTouchTarget)
                }
            } else {
                // Merchant verification and task types this app cannot run: no 暂不可用 / 暂不支持 dead end.
                Text("playx.stop.cannotComplete").accessibilityIdentifier("playx.stop.cannotComplete")
                if let onRefresh {
                    CYPillButton("playx.refresh", style: .secondary, systemImage: "arrow.clockwise") { onRefresh() }
                        .listRowBackground(Color.clear)
                        .accessibilityIdentifier("playx.stop.refresh")
                }
            }
        }.onDisappear { model.cancel() }
    }
}

extension PlayDeviceTaskSection {
    /// 取消 clears a running capture or a captured result (`PlayDeviceCaptureCoordinator.cancel`); with neither there is
    /// nothing to cancel.
    nonisolated static func hasSomethingToCancel(busy: Bool, hasOutput: Bool) -> Bool { busy || hasOutput }
}

@MainActor struct PlayStopwatchView: View {
    @State private var machine = PlayStopwatchMachine()
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        List {
            Section("playx.stopwatch") {
                LabeledContent("playx.stopwatch.target") { Text(verbatim: PlayTimedDisplayLocalization.seconds(machine.target, locale: locale)) }
                TimelineView(.periodic(from: .now, by: PlayStopwatchTick.interval(reduceMotion: reduceMotion))) { _ in
                    Text(verbatim: machine.visibleElapsed(now: ProcessInfo.processInfo.systemUptime).map { PlayTimedDisplayLocalization.number($0, locale: locale) } ?? "—.—")
                        .cyText(.dataXL)
                        .accessibilityLabel(Text("playx.stopwatch.clock"))
                        .accessibilityAddTraits(.updatesFrequently)
                        .accessibilityValue(Text(LocalizedStringKey(machine.phase == .running ? "playx.stopwatch.running" : "playx.stopwatch.ready")))
                }
                Button(LocalizedStringKey(machine.phase == .running ? "playx.stopwatch.stop" : "playx.stopwatch.start")) {
                    if machine.phase == .running { machine.stop(now: ProcessInfo.processInfo.systemUptime) }
                    else { machine.begin(now: ProcessInfo.processInfo.systemUptime) }
                }.buttonStyle(.cy(.primary)).accessibilityIdentifier("playx.stopwatch.toggle")
                if let result = machine.result {
                    LabeledContent("playx.stopwatch.stars") { Text(verbatim: PlayTimedDisplayLocalization.count(result.stars, locale: locale)) }
                    LabeledContent("playx.stopwatch.diff") { Text(verbatim: PlayTimedDisplayLocalization.seconds(result.difference, locale: locale)) }
                    Text(LocalizedStringKey(result.late ? "playx.stopwatch.late" : "playx.stopwatch.early"))
                }
                LabeledContent("playx.stopwatch.rounds") { Text(verbatim: PlayTimedDisplayLocalization.count(machine.rounds, locale: locale)) }
                if let best = machine.bestDifference { LabeledContent("playx.stopwatch.best") { Text(verbatim: PlayTimedDisplayLocalization.seconds(best, locale: locale)) } }
            }
        }.cyGroupedSurface().scrollContentBackground(.hidden).cyLiquidCanvas().navigationTitle("playx.stopwatch").navigationBarTitleDisplayMode(.inline).accessibilityIdentifier("playx.stopwatch.view")
            .onChange(of: scenePhase) { _, phase in if phase != .active { machine.interrupt() } }
            .onDisappear { machine.interrupt() }
    }
}

@MainActor struct PlayStillnessStreamView: View {
    @Bindable var model: PlayStillnessCoordinator
    let onCompleted: ([String: PlayWireValue]) -> Void
    @State private var delivered = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        stillnessWithHaptics
            .onChange(of: scenePhase) { _, phase in
                if phase != .active { model.pause() }
            }
            .onDisappear { model.pause() }
    }

    private var stillnessWithHaptics: some View {
        stillnessWithCompleteHaptic
            .cyHapticEvent(.sensorStillFailed, trigger: model.machine.phase) { old, next in
                old != .failed && next == .failed
            }
    }

    private var stillnessWithCompleteHaptic: some View {
        stillnessSurface
            .cyHapticEvent(.sensorStillComplete, trigger: model.machine.phase) { old, next in
                old != .completed && next == .completed
            }
    }

    private var stillnessSurface: some View {
        stillnessList
            .cyGroupedSurface()
            .scrollContentBackground(.hidden)
            .cyLiquidCanvas()
            .navigationTitle("playx.stillness")
            .navigationBarTitleDisplayMode(.inline)
            .accessibilityIdentifier("playx.stillness.stream")
    }

    @ViewBuilder
    private var stillnessList: some View {
        List {
            Section("playx.stillness") {
                stillnessSectionContent
            }
        }
    }

    @ViewBuilder
    private var stillnessSectionContent: some View {
        Text("playx.stillness.instructions")
        ProgressView(value: model.machine.stableSeconds, total: Double(model.machine.configuration.durationSeconds))
            .accessibilityLabel(Text("playx.stillness.progress"))
        PlayRuntimePhaseText(phase: model.machine.phase.rawValue)
        if let issue = model.issue { PlayExperienceIssueView(issue: issue) }
        if !model.available { Text("playx.device.disabled") }
        CYPillButton("playx.stillness.start") { Task { await model.start() } }
            .listRowBackground(Color.clear)
            .disabled(!model.available || model.running || model.machine.phase == .completed || model.machine.phase == .failed)
            .accessibilityIdentifier("playx.stillness.start")
        if model.running { Button("playx.run.pause") { model.pause() } }
        if let payload = model.machine.sourcePayload {
            Button("playx.review") { delivered = true; dismiss(); onCompleted(payload) }.disabled(delivered)
                .accessibilityIdentifier("playx.stillness.review")
        }
    }
}

/// The stopwatch face redraws often; Reduce Motion lowers the redraw rate. The elapsed value itself still comes from the machine.
enum PlayStopwatchTick {
    static func interval(reduceMotion: Bool) -> TimeInterval { reduceMotion ? 0.25 : 0.05 }
}
