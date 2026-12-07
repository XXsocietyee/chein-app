import SwiftUI
import UIKit

// Native r2 games-b, Template 6: Story choice & progress (bingo is drawn by half A).
// Apple reference: Books reader (text first, choices as plain list rows), Music Now Playing
// (compact play / pause), Fitness Awards grid (bingo). Same actions and payloads as before.

// MARK: - branch

@MainActor struct ChoiceBranchKit: View {
    let context: GamesBKitContext
    var cast: CastStoryContext? = nil
    private var raw: PlayWireValue { context.segment }
    /// MP R5 feedback branch: `writable` false (another member decides, or the step is closed) greys every option.
    static func writable(_ raw: PlayWireValue) -> Bool { raw["writable"].bool != false }
    private var pick: Binding<String> {
        Binding(get: { context.selection.wrappedValue.first ?? "" },
                set: { context.selection.wrappedValue = $0.isEmpty ? [] : [$0]; context.markDirty() })
    }
    /// MP `playkit-branch`: step title → story body → numbered option lines (pick, can change) → 确认选择 on the bottom
    /// bar (`nativeKitSubmitB`); a single option (a feedback step's 继续) confirms on tap; the end step shows 结局.
    var body: some View {
        Section {
            if let echo = CastBranchEcho(branch: raw) {
                CastBranchEchoLabel(echo: echo, config: cast?.config)
            }
            if let title = raw["currentStep"]["title"].text, !title.isEmpty {
                // MP `br__q`: display size, weight 900 (heavier than a qa question: it opens a story).
                Text(verbatim: title).font(.title.weight(.black)).accessibilityAddTraits(.isHeader)
            }
            if let body = raw["currentStep"]["body"].text, !body.isEmpty {
                // MP `br__story`: section-title size, generous leading, the merchant's line breaks kept.
                Text(verbatim: body).font(.title3).lineSpacing(8)
            }
        }
        let options = context.projection.options
        let ended = context.projection.complete || raw["currentStep"]["terminal"].bool == true
        // MP: no options yet and no end → only the title and story stay on screen (no extra waiting state).
        if !ended, options.count == 1, let only = options.first {
            Section {
                Button {
                    pick.wrappedValue = only.id
                    context.submit("CHOOSE", ["optionId": .string(only.id)])
                } label: {
                    Label { Text(verbatim: only.label) } icon: { Text(verbatim: "1").monospacedDigit() }
                }
                .disabled(!context.enabled || !Self.writable(raw))
                .accessibilityLabel(Text(verbatim: only.label))
                .accessibilityIdentifier("playkit.branch.option." + only.id)
            }
        } else if !ended, options.count > 1 {
            Section {
                Picker(selection: pick) {
                    ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                        Text(verbatim: "\(index + 1) · \(option.label)")
                            .accessibilityLabel(Text(verbatim: option.label))
                            .accessibilityIdentifier("playkit.branch.option." + option.id)
                            .tag(option.id)
                    }
                } label: {
                    Text("nativeR2.gamesB.branch.choose")
                }
                .pickerStyle(.inline)
                .labelsHidden()
                .disabled(!context.enabled || !Self.writable(raw))
            }
        }
        if ended {
            Section {
                Label("playkit.branch.endMark", systemImage: "book.closed")
                    .font(.headline)
                    .accessibilityIdentifier("playkit.branch.ended")
            }
        }
    }
}

// MARK: - musiccorner

@MainActor struct ChoiceMusicCornerKit: View {
    let context: GamesBKitContext
    let mediaScope: UUID
    var makeAudio: (@MainActor () -> PlatformAudioPlayback)? = nil
    private var raw: PlayWireValue { context.segment }
    private func text(_ key: String) -> String? {
        let value = raw[key].text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? nil : value
    }
    /// MP `playkit-musiccorner` body: eyebrow (shell header, MP default 治愈音乐角) · 到点 · title (shell header) → player
    /// (track · time, play / pause, progress) → hint → 继续 (the bottom bar, `nativeKitSubmitB`). Default track 店主的歌单.
    var body: some View {
        Section {
            // MP `pk-pill--ok` 到点 never shows: playkit-view.js builds no `arrived` for the music corner.
            LabeledContent {
                if let seconds = raw["durationSeconds"].integer, seconds > 0 {
                    Text(verbatim: String(format: "%d:%02d", seconds / 60, seconds % 60)).monospacedDigit()
                        .accessibilityLabel(Text("playkitLegacy.music.duration"))
                }
            } label: {
                Label {
                    if let track = text("trackName") { Text(verbatim: track).font(.headline) }
                    else { Text("playkit.music.defaultTrack").font(.headline) }
                } icon: { Image(systemName: "music.note") }
            }
            // Existing playback code (play / pause, progress, load failure + retry).
            PlatformAudioHost(rawURL: raw["audioUrl"].text, scope: mediaScope, makeModel: makeAudio)
        } footer: {
            // MP playkit-view.js:784 `hint: '坐下来，听完这一首'` — fixed, never the server's (no reward promised).
            Text("playkit.music.hint")
        }
    }
}

// MARK: - dailysign

/// MP `pages/playkit/components/playkit-dailysign`: the slip in MP order — title row (今日城市签 · MM / DD) → 出发
/// address (opens Maps) + the time it was printed | 签号 NO. 0000 + 你是第几位 (only with a server serial) → 留签人 ·
/// 留于 (MP defaults when empty, never a dash) → the previous visitor's photo (only when sent) → 留给你的一句 under
/// the scratch layer. The slip is 「纸的世界」: white thermal paper and dark ink in every theme (`CYChanceKitPalette`).
/// Flow (MP `_open`): 出票中 (1.5 s) → 按住小票，往下拉 (drag the slip down past 80 pt, or 撕不下来？点这里) →
/// 刮开今日签文 (the scratch layer reads 先撕下来 until the slip is torn). Reduce Motion or a claimed slip starts torn.
/// 收下这张签 sits in the shell's bottom bar and unlocks once the line is revealed (`stage` 1); once claimed the line
/// stays revealed, 保存到相册 appears here and 出发 closes the kit (MP `ds__cta`).
@MainActor struct ChoiceDailySignKit: View {
    let context: GamesBKitContext
    /// `PlayKitScreen.profileStep`: 1 once the line is scratched open (read by the bottom bar).
    @Binding var stage: Int
    /// Pixel slip for 保存到相册. Nil while the poster is still rendering.
    @State private var renderedCard: CGImage?
    /// MP `签卡生成失败，再试一次`: the render gave nothing back.
    @State private var renderFailed = false
    /// MP `saving`: the album write is in flight (the button reads 生成中… and ignores a second tap).
    @State private var albumSaving = false
    @State private var albumNotice: String?
    @State private var albumTone: CYToastTone = .info
    @State private var printedAt = Date()
    /// MP `printing` (1.5 s out of the slot) and `torn` (pulled off the printer).
    @State private var printing = false
    @State private var torn = false
    /// MP `onPaperMove`: how far the slip is pulled (the paper follows at 0.7).
    @State private var pull: CGSize = .zero
    @Environment(\.displayScale) private var displayScale
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var raw: PlayWireValue { context.segment }
    private var lines: [String] { (raw["lines"].array ?? []).compactMap(\.text).filter { !$0.isEmpty } }
    private func text(_ key: String) -> String? {
        let value = (raw[key].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
    private var claimed: Bool { text("claimedDate") != nil }
    private var isRevealed: Bool { claimed || stage >= 1 || lines.isEmpty }
    /// MP `TEAR_PX` 80 and `DRAG_DAMP` 0.7.
    static let tearDistance: CGFloat = 80
    static let dragDamp: CGFloat = 0.7

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                slip(scratchable: true)
            }
            .foregroundStyle(CYChanceKitPalette.slipInk)
            // G11: the receipt slip is game artwork on its own paper (design-system `nativeGamePaperInk`).
            .nativeGamePaperInk()
            .offset(y: torn ? 0 : pull.height * Self.dragDamp)
            .rotationEffect(.degrees(torn ? 0 : Double(max(-9, min(9, pull.width / 40 + pull.height * 0.03)))), anchor: .top)
            .gesture(tearGesture, including: torn || printing ? .subviews : .all)
            .listRowBackground(CYChanceKitPalette.slipPaper)
            .accessibilityIdentifier("playkit.dailySign.ticket")
            .sensoryFeedback(.success, trigger: stage >= 1, condition: CYHapticTransition.turnedOn)
            .sensoryFeedback(.impact(weight: .medium), trigger: torn, condition: CYHapticTransition.turnedOn)
            .onChange(of: claimed, initial: true) { _, next in if next { renderShareImage() } }
            // MP `ds__navbtn` aria-label 关闭今日城市签. The shell button still reads 退出; only the spoken label changes.
            .background {
                ChoiceDailySignCloseSpeech(spoken: locale.pick("关闭今日城市签", "Close today's city sign"))
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        } footer: {
            // MP `ds__hint`: 出票中 → 按住小票，往下拉 (+ 撕不下来？点这里) → 刮开今日签文 → nothing once revealed.
            HStack(spacing: CYSpacing.sm) {
                if !torn {
                    Text(printing ? LocalizedStringKey("playkit.daily.printing") : LocalizedStringKey("roamSub.w208.stamp.tearHint"))
                    if !printing {
                        Button("playkit.daily.tearAlt") { tear() }
                            .buttonStyle(.cy(.text, fullWidth: false))
                            .accessibilityLabel(Text("playkit.daily.tearAlt.a11y"))
                            .accessibilityIdentifier("playkit.dailySign.tearTap")
                    }
                } else if !isRevealed {
                    Text("playkit.daily.scratchHint")
                }
            }
            .foregroundStyle(CYChanceKitPalette.slipFaint)
            .frame(maxWidth: .infinity)
        }
        .onAppear(perform: open)
        .cyToast(verbatimMessage: $albumNotice, tone: albumTone)
        // MP launch keeps only the claim (playkit-dailysign/index.js:2): no message or photo field.
        // 收下这张签 (CLAIM_DAILY_SIGN) and 出发 are the shell's bottom button (`nativeKitSubmitB`).
        if claimed {
            Section {
                if renderedCard != nil {
                    Button(action: saveToAlbum) {
                        Label(albumSaving ? LocalizedStringKey("playkit.daily.saving") : LocalizedStringKey("nativeR2.gamesB.daily.save"),
                              systemImage: albumSaving ? "hourglass" : "square.and.arrow.down")
                    }
                    .disabled(albumSaving)
                    .accessibilityIdentifier("nativeR2.gamesB.daily.save")
                } else if renderFailed {
                    Button { renderShareImage() } label: {
                        Label("playkit.daily.saveFailed", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.cy(.secondary))
                    .accessibilityIdentifier("playkit.dailySign.saveRetry")
                } else {
                    Label("playkit.daily.saving", systemImage: "hourglass").foregroundStyle(.secondary)
                }
            }
        }
    }

    /// MP `_open`: Reduce Motion or an already claimed slip is torn straight away; otherwise 1.5 s of 出票中.
    private func open() {
        guard !torn, !printing else { return }
        if reduceMotion || claimed { torn = true; return }
        printing = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1540))
            printing = false
        }
    }
    /// MP `onPaperEnd`: past 80 pt the slip tears off; short of it, it springs back.
    private var tearGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard !torn, !printing else { return }
                pull = CGSize(width: value.translation.width, height: max(0, value.translation.height))
            }
            .onEnded { value in
                guard !torn, !printing else { return }
                if value.translation.height >= Self.tearDistance { tear() }
                else { withAnimation(CYMotion.resolve(CYMotion.snappy, reduceMotion: reduceMotion)) { pull = .zero } }
            }
    }
    private func tear() {
        guard !torn else { return }
        withAnimation(CYMotion.resolve(CYMotion.snappy, reduceMotion: reduceMotion)) {
            torn = true
            pull = .zero
        }
    }

    /// MP `buildDailySign`: 月 / 日 in the service zone (Asia/Shanghai), e.g. 11 / 28.
    private var dateLabel: String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let parts = calendar.dateComponents([.month, .day], from: Date())
        return String(format: "%02d / %02d", parts.month ?? 0, parts.day ?? 0)
    }
    /// MP `timeLabel`: the phone's HH:MM when the slip was printed.
    private var timeLabel: String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: printedAt)
        return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
    /// MP: `NO. ` + four digits, only when the server sent a serial above 0.
    private var serialLabel: String? {
        guard let serial = raw["serial"].integer, serial > 0 else { return nil }
        return String(format: "NO. %04d", serial)
    }

    /// MP `.ds__hr`: a dashed rule on the thermal paper.
    private var rule: some View {
        Line().stroke(CYChanceKitPalette.slipRule, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .frame(height: 1)
            .accessibilityHidden(true)
    }
    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }

    @ViewBuilder private func slip(scratchable: Bool) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("playkit.daily.ticketTitle").font(.headline)
            Spacer(minLength: CYSpacing.sm)
            Text(verbatim: dateLabel).font(.subheadline).monospacedDigit().foregroundStyle(CYChanceKitPalette.slipInk2)
        }
        rule
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: CYSpacing.md) {
                departure(scratchable: scratchable)
                Spacer(minLength: CYSpacing.md)
                serial(alignment: .trailing)
            }
            VStack(alignment: .leading, spacing: CYSpacing.md) {
                departure(scratchable: scratchable)
                serial(alignment: .leading)
            }
        }
        rule
        HStack(alignment: .top, spacing: CYSpacing.md) {
            field("playkit.daily.signer") {
                if let signer = text("signer") { Text(verbatim: signer) } else { Text("playkit.daily.signerDefault") }
            }
            field("playkit.daily.leftAt") {
                if let left = text("leftAt") { Text(verbatim: left).monospacedDigit() } else { Text("playkit.daily.leftAtDefault") }
            }
        }
        if let photo = text("photoUrl") {
            rule
            PlayKitArtwork(source: photo, approvedHosts: context.approvedHosts)
                .accessibilityLabel(Text("playkit.daily.photoLabel"))
            HStack {
                if let signer = text("signer") { Text("playkit.daily.photoBy \(signer)") } else { Text("playkit.daily.photoByThem") }
                Spacer(minLength: CYSpacing.sm)
                if let left = text("leftAt") { Text(verbatim: left).monospacedDigit() }
            }
            .font(.footnote).foregroundStyle(CYChanceKitPalette.slipFaint)
        }
        if !lines.isEmpty {
            rule
            Text("playkit.daily.lineForYou").font(.footnote).foregroundStyle(CYChanceKitPalette.slipFaint)
            if scratchable && !torn && !isRevealed {
                // MP `ds__lock`: the slip is still on the printer, so the scratch layer cannot be scratched yet.
                Text("playkit.daily.tearFirst")
                    .font(.subheadline)
                    .foregroundStyle(CYChanceKitPalette.slipCoverInk)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .background(CYChanceKitPalette.slipCover, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
            } else if scratchable {
                CYScratchCard(
                    coverLabel: appLocalized("playkit.daily.lineForYou", locale: locale),
                    coverColor: CYChanceKitPalette.slipCover,  // MP `cy-scratch cover-color` (slipCover)
                    threshold: 0.55,  // MP playkit-dailysign passes no threshold → cy-scratch default 0.55
                    revealed: isRevealed,
                    onReveal: { _ in withAnimation(CYMotion.resolve(CYMotion.snappy, reduceMotion: reduceMotion)) { stage = max(stage, 1) } }
                ) { poem }
            } else {
                poem
            }
        }
    }
    /// MP `.ds__poem` on its pale block (`slipPoem`), serif, ink.
    private var poem: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                Text(verbatim: line).font(.body.weight(.semibold)).fontDesign(.serif)
            }
        }
        .foregroundStyle(CYChanceKitPalette.slipInk)
        .padding(.horizontal, 9).padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
        .background(CYChanceKitPalette.slipPoem, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
    }
    @ViewBuilder private func departure(scratchable: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text("playkit.daily.departure").font(.caption).foregroundStyle(CYChanceKitPalette.slipFaint)
            if let address = text("address") {
                if scratchable {
                    Button {
                        MyProjectAddressLink.open(address: address, name: nil, openURL: openURL)
                    } label: {
                        Text(verbatim: address).font(.body.bold()).multilineTextAlignment(.leading)
                            .foregroundStyle(CYChanceKitPalette.slipInk)
                    }
                    // An inline address link in the slip's ink, not a button shape.
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("myProject.address.open \(address)"))
                    .accessibilityIdentifier("playkit.dailySign.address")
                } else {
                    Text(verbatim: address).font(.body.bold())
                }
            }
            Text(verbatim: timeLabel).font(.caption).monospacedDigit().foregroundStyle(CYChanceKitPalette.slipInk2)
        }
    }
    @ViewBuilder private func serial(alignment: HorizontalAlignment) -> some View {
        if let serialLabel {
            VStack(alignment: alignment, spacing: CYSpacing.xs) {
                Text("playkit.daily.serial").font(.caption).foregroundStyle(CYChanceKitPalette.slipFaint)
                Text(verbatim: serialLabel).font(.title2.bold()).monospacedDigit()
                Text("playkit.daily.serialHint").font(.caption).foregroundStyle(CYChanceKitPalette.slipInk2)
            }
            .accessibilityElement(children: .combine)
        }
    }
    private func field<Value: View>(_ title: LocalizedStringKey, @ViewBuilder value: () -> Value) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.xs) {
            Text(title).font(.caption).foregroundStyle(CYChanceKitPalette.slipFaint)
            value().font(.body.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
    /// MP `dailysign-poster.js`: the same slip, line shown, on white thermal paper, then `saveImageToPhotosAlbum`.
    private func renderShareImage() {
        let snapshot = VStack(alignment: .leading, spacing: CYSpacing.md) { slip(scratchable: false) }
            .foregroundStyle(CYChanceKitPalette.slipInk)
            .padding()
            .frame(width: 360)
            .background(CYChanceKitPalette.slipPaper)
            .nativeGamePaperInk()
            .environment(\.locale, locale)
        let renderer = ImageRenderer(content: snapshot)
        renderer.scale = displayScale
        if let image = renderer.cgImage { renderedCard = image; renderFailed = false }
        else { renderedCard = nil; renderFailed = true }
    }

    /// MP `onSave`: saved toast stays 已保存到相册, a player cancel stays silent, `fail` says to check storage.
    /// `denied` opens Settings and does not use the storage sentence (`index.js` result switch).
    private func saveToAlbum() {
        guard !albumSaving, let card = renderedCard else { return }
        albumSaving = true
        let image = UIImage(cgImage: card)
        Task { @MainActor in
            defer { albumSaving = false }
            let writer = RoamSharePhotoLibraryWriter()
            var status = writer.authorizationStatus()
            if case .notDetermined = status {
                status = await writer.requestAuthorization()
            }
            guard !Task.isCancelled else { return }
            switch status {
            case .authorized:
                do {
                    try await writer.add(image)
                    guard !Task.isCancelled else { return }
                    albumTone = .success
                    albumNotice = locale.pick("已保存到相册", "Saved to Photos")
                } catch {
                    guard !Task.isCancelled else { return }
                    noteAlbumFailure(error)
                }
            case .notDetermined:
                break
            case .denied, .restricted:
                CYPermissionPrimer.openSettings(using: openURL)
            case .unavailable:
                albumTone = .warning
                albumNotice = locale.pick("没存进相册，检查存储空间后再试", "Couldn't save it to Photos. Check storage and try again.")
            }
        }
    }

    private func noteAlbumFailure(_ error: Error) {
        if ChoiceDailySignAlbumFailure.isCancel(error) { return }
        if ChoiceDailySignAlbumFailure.isDenied(error) {
            CYPermissionPrimer.openSettings(using: openURL)
            return
        }
        albumTone = .warning
        albumNotice = locale.pick("没存进相册，检查存储空间后再试", "Couldn't save it to Photos. Check storage and try again.")
    }
}

/// MP `saveImageToPhotosAlbum` fail branch: `cancel` is not an error; `auth` / `deny` is not the storage toast.
private enum ChoiceDailySignAlbumFailure {
    static func isCancel(_ error: Error) -> Bool {
        let ns = error as NSError
        if let cocoa = error as? CocoaError, cocoa.code == .userCancelled { return true }
        if ns.domain == NSCocoaErrorDomain && ns.code == CocoaError.Code.userCancelled.rawValue { return true }
        if ns.domain == "PHPhotosErrorDomain" && ns.code == 3072 { return true }
        return describe(error).range(of: "cancel", options: .caseInsensitive) != nil
    }

    static func isDenied(_ error: Error) -> Bool {
        if isCancel(error) { return false }
        let blob = describe(error)
        if blob.range(of: "auth", options: .caseInsensitive) != nil { return true }
        if blob.range(of: "deny", options: .caseInsensitive) != nil { return true }
        if blob.range(of: "restrict", options: .caseInsensitive) != nil { return true }
        return abs((error as NSError).code) == 3311
    }

    private static func describe(_ error: Error) -> String {
        let ns = error as NSError
        var parts = [ns.domain, ns.localizedDescription, String(ns.code)]
        if let reason = ns.localizedFailureReason { parts.append(reason) }
        if let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError {
            parts.append(underlying.domain)
            parts.append(underlying.localizedDescription)
            parts.append(String(underlying.code))
        }
        return parts.joined(separator: " ")
    }
}

/// Speaks 关闭今日城市签 on this kit's shell back control (`playkit.close`), which otherwise says 退出这个玩法.
/// Branch and music corner keep that shell label; this host lives only on the daily-sign slip.
private struct ChoiceDailySignCloseSpeech: UIViewControllerRepresentable {
    var spoken: String

    func makeUIViewController(context: Context) -> ChoiceDailySignCloseSpeechController {
        ChoiceDailySignCloseSpeechController()
    }

    func updateUIViewController(_ controller: ChoiceDailySignCloseSpeechController, context: Context) {
        controller.spoken = spoken
        controller.apply()
    }

    static func dismantleUIViewController(_ controller: ChoiceDailySignCloseSpeechController, coordinator: ()) {
        controller.restore()
    }
}

private final class ChoiceDailySignCloseSpeechController: UIViewController {
    var spoken = ""
    private var original: String?
    private weak var patched: NSObject?
    private var retries = 0
    private var retired = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        view.accessibilityElementsHidden = true
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        apply()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if patched?.accessibilityLabel != spoken { apply() }
    }

    func apply() {
        guard !retired, let bar = owningNavigationBar() else {
            schedule()
            return
        }
        var seen = Set<ObjectIdentifier>()
        var visits = 0
        var found = false
        walk(bar, seen: &seen, visits: &visits, found: &found, depth: 0)
        for item in bar.items ?? [] {
            for button in (item.leftBarButtonItems ?? []) + (item.rightBarButtonItems ?? []) {
                walk(button, seen: &seen, visits: &visits, found: &found, depth: 0)
                if let custom = button.customView {
                    walk(custom, seen: &seen, visits: &visits, found: &found, depth: 0)
                }
            }
        }
        if !found { schedule() }
    }

    func restore() {
        retired = true
        guard let patched, patched.accessibilityLabel == spoken else { return }
        patched.accessibilityLabel = original
    }

    private func owningNavigationBar() -> UINavigationBar? {
        if let bar = navigationController?.navigationBar { return bar }
        var responder: UIResponder? = view
        while let next = responder {
            if let navigation = next as? UINavigationController { return navigation.navigationBar }
            if let bar = next as? UINavigationBar { return bar }
            responder = next.next
        }
        return nil
    }

    private func schedule() {
        guard !retired, retries < 8 else { return }
        retries += 1
        DispatchQueue.main.async { [weak self] in self?.apply() }
    }

    private func walk(_ object: NSObject, seen: inout Set<ObjectIdentifier>, visits: inout Int, found: inout Bool, depth: Int) {
        visits += 1
        guard visits < 400, depth < 16, seen.insert(ObjectIdentifier(object)).inserted else { return }
        if isClose(object) {
            found = true
            if patched !== object {
                original = object.accessibilityLabel
                patched = object
            }
            if object.accessibilityLabel != spoken {
                object.accessibilityLabel = spoken
            }
        }
        if let view = object as? UIView {
            for subview in view.subviews {
                walk(subview, seen: &seen, visits: &visits, found: &found, depth: depth + 1)
            }
        }
        for case let element as NSObject in object.accessibilityElements ?? [] {
            walk(element, seen: &seen, visits: &visits, found: &found, depth: depth + 1)
        }
    }

    private func isClose(_ object: NSObject) -> Bool {
        if object.accessibilityIdentifier == "playkit.close" { return true }
        if patched === object { return true }
        guard object.isAccessibilityElement else { return false }
        switch object.accessibilityLabel {
        case "退出这个玩法", "Exit this game": return true
        default: return false
        }
    }
}
