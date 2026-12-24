import SwiftUI

/// Native r2 games, half B: templates 4–6 (camera, chance, story choice) plus hidden and
/// blindtaste, which the games-a shell leaves to this half. `NativeGameKits.templateB`
/// reads this set; the shell's dispatch and bottom bar fall through to the members below.
/// predict and bingo are drawn by half A. album and journey-check are not `PlayKitScreen`
/// kinds: they switch at their own hosts (`PlayAdvancedView`, `PlayExperienceView`).
enum NativeGameKitsB {
    static let kinds: Set<PlayKitScreenKind> = [
        // 4 Camera
        .photoCheck, .scan,
        // 5 Chance
        .coinFlip, .diceRoll, .random,
        // 6 Story choice
        .branch, .musicCorner, .dailySign,
        // Template 1 kits handed to this half by games-a
        .hiddenObject, .blindTaste
    ]
}

extension PlayKitScreen {
    // MARK: Dispatch (NativeGameScreenHost.nativeControls falls through to this)

    @ViewBuilder var nativeControlsB: some View {
        switch kind {
        case .photoCheck: cameraPhotoCheckForm
        case .scan: cameraScanForm
        case .coinFlip: ChanceCoinFlipKit(context: gamesBContext)
        case .diceRoll: ChanceDiceRollKit(context: gamesBContext)
        case .random: ChanceRandomKit(context: gamesBContext)
        case .branch: ChoiceBranchKit(context: gamesBContext, cast: castContext)
        case .musicCorner: ChoiceMusicCornerKit(context: gamesBContext, mediaScope: mediaScope, makeAudio: makeAudio)
        case .dailySign: ChoiceDailySignKit(context: gamesBContext, stage: $profileStep)
        case .hiddenObject: nativeHiddenObjectB
        case .blindTaste: ChoiceBlindTasteKit(context: gamesBContext, stage: $profileStep)
        default: EmptyView()
        }
    }

    // MARK: Bottom bar (NativeGameScreenHost.nativeKitSubmit falls through to this)

    /// The one prominent action. Camera and hidden keep their actions in the kit (multi-step capture, a tap on
    /// the scene); music plays in the kit and 继续 sits here; branch confirms its pick here (MP 确认选择).
    var nativeKitSubmitB: NativeGameSubmit? {
        switch kind {
        case .branch:
            // kits.js K.branch: each row confirms in the system dialog and sends; there is no bottom 确认选择.
            return nil
        case .coinFlip:
            // MP `playkit-coinflip`: the screen deliberately has no button; the coin itself is the tap target.
            return nil
        case .diceRoll:
            // MP: 掷骰子 for d6, 掷 D20 for the D20 check.
            let d20 = raw["mode"].text == "d20"
            // MP d20: once the result is in the button reads 继续 and closes the kit; 正在掷骰… while it rolls.
            if d20, raw["rolled"].bool == true {
                guard presentation != .inline else { return nil }
                return NativeGameSubmit(title: Text("playkit.d20.continue"), enabled: true,
                                        identifier: "playkit.d20.continue", action: { dismiss() })
            }
            if d20, model.phase == "submitting" {
                return NativeGameSubmit(title: Text("playkit.d20.rolling"), enabled: false, busy: true,
                                        identifier: "playkit.dice.roll", action: {})
            }
            // MP full-screen d6 (`dz`) has no button: the floor itself is the tap target (`ChanceDiceRollKit`).
            if !d20, presentation != .inline { return nil }
            // MP inline d6: 掷出去了… while the roll is out.
            if !d20, model.phase == "submitting" {
                return NativeGameSubmit(title: Text("playkit.dice.rolling"), enabled: false, busy: true,
                                        identifier: "playkit.dice.roll", action: {})
            }
            // MP inline d6 aria 摇一摇手机，或点这里掷骰子.
            return NativeGameSubmit(title: Text(d20 ? LocalizedStringKey("playkit.d20.roll") : LocalizedStringKey("playkit.dice.roll")), enabled: enabled, busy: model.phase == "submitting",
                                    identifier: "playkit.dice.roll", action: { nativePrepare("ROLL_DICE") },
                                    accessibilityLabel: d20 ? nil : Text("playkit.dice.inlineA11y"))
        case .random:
            // MP: 换一张 / 就这张 live with the deck (`ChanceRandomKit`); the bar carries nothing of its own.
            return nil
        case .dailySign:
            // MP ds__cta: 收下这张签 once the line is revealed; after the claim 出发 closes the kit (not inline).
            if projection.complete {
                guard presentation != .inline else { return nil }
                return NativeGameSubmit(title: Text("playx.opening.depart"), enabled: true,
                                        identifier: "playkit.dailySign.go", action: { dismiss() })
            }
            let lines = (raw["lines"].array ?? []).compactMap(\.text).filter { !$0.isEmpty }
            let revealed = profileStep >= 1 || lines.isEmpty
            // MP `ds__cta` appears only once the slip is scratched, and `dailysign:accept` sends {} (no message, no photo).
            guard revealed else { return nil }
            return nativeSubmit("CLAIM_DAILY_SIGN", [:], valid: true, title: Text("nativeR2.gamesB.daily.accept"))
        case .musicCorner:
            // MP 继续: the music corner is never judged, so it can always be left (walk-through A25).
            guard presentation != .inline else { return nil }
            return NativeGameSubmit(title: Text("playkit.music.continue"), enabled: true,
                                    identifier: "playkit.musicCorner.continue", action: { dismiss() })
        case .blindTaste:
            // MP: 确认选择 only on the answer step (领小样 and 闭眼 have their own buttons in the kit).
            guard raw["solved"].bool != true, !projection.complete,
                  ChoiceBlindTasteKit.stage(raw, local: profileStep) == 2 else { return nil }
            return nativeSubmit("SUBMIT_BLIND_TASTE", ["key": .string(selected.first ?? "")], valid: !selected.isEmpty,
                                title: Text("playkit.branch.confirmPick"))
        case .photoCheck:
            // MP objectcard pill: 保存 under a freshly revealed card (the app only holds a receipt from this submission;
            // a revisit has no card, see `cameraObjectCardForm`), 继续 under a note; both close the kit.
            guard raw["mode"].text == "CARD", projection.complete, presentation != .inline else { return nil }
            return NativeGameSubmit(title: Text(LocalizedStringKey(model.objectCardReceipt != nil ? "common.save" : "playkit.music.continue")),
                                    enabled: true, identifier: "playCard.finish", action: { dismiss() })
        default:
            return nil
        }
    }

    // MARK: hidden (tap the spot on the scene; the server judges the point)

    /// MP `playkit-hidden`: title (shell) → scene (tap to find; found dots stay) → target chips (found marked) → n / total.
    @ViewBuilder var nativeHiddenObjectB: some View {
        let found = Set((raw["foundIds"].array ?? []).compactMap(\.text))
        let targets = PlayKitOption.read(raw["targets"])
        let foundCount = targets.isEmpty ? found.count : targets.filter { found.contains($0.id) || $0.raw["found"].bool == true }.count
        let total = max(raw["total"].integer ?? 0, targets.count)
        Section {
            if let url = QuestifyCardArtwork.safeURL(raw["imageUrl"].text), let host = url.host, approvedArtworkHosts.contains(host) {
                CYAsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFit().overlay {
                            // The overlay follows the fitted image's actual rectangle, not its outer container.
                            GeometryReader { geometry in
                                Color.clear.contentShape(Rectangle())
                                    .gesture(SpatialTapGesture().onEnded { event in
                                        guard enabled, let point = PlayKitInputContract.imagePoint(x: Double(event.location.x), y: Double(event.location.y), viewWidth: Double(geometry.size.width), viewHeight: Double(geometry.size.height), imageWidth: Double(geometry.size.width), imageHeight: Double(geometry.size.height)) else { return }
                                        nativePrepare("SUBMIT_HIDDEN_OBJECT", ["x": .number(point.0), "y": .number(point.1)])
                                    })
                                // MP `hd__dot`: a found target stays marked where it was found (server x / y in %): a solid
                                // 14 pt dot in `--cy-color-status-success` ("找中 = 过,恒为成功绿").
                                ForEach(hiddenFoundDots) { dot in
                                    Circle()
                                        .fill(NativeGameSkin.success.swiftUIColor)
                                        .frame(width: 14, height: 14)
                                        .position(x: geometry.size.width * dot.x / 100, y: geometry.size.height * dot.y / 100)
                                        .accessibilityHidden(true)
                                        .allowsHitTesting(false)
                                }
                            }
                        }
                        // MP `hd__scene` aria-label 在图上点中藏起来的目标.
                        .accessibilityLabel(Text("playkit.hidden.sceneTarget"))
                        .accessibilityHint(Text("playkit.hidden.hint"))
                        // VoiceOver: nine named zones (左上 … 右下); each is one real try at the zone's centre, as a tap is.
                        .accessibilityActions {
                            ForEach(NativeHiddenZone.all) { zone in
                                Button(zone.title) {
                                    if enabled { nativePrepare("SUBMIT_HIDDEN_OBJECT", ["x": .number(zone.x), "y": .number(zone.y)]) }
                                }
                            }
                        }
                    } else if phase.error != nil {
                        ContentUnavailableView {
                            Label("mp.common.loadFailed", systemImage: "photo.badge.exclamationmark")
                        } actions: { CYStateActions {
                            Button("playkit.imageRetry") { childReset = UUID() }
                                .buttonStyle(.cy(.secondary))
                        } }
                    } else {
                        CYSkeleton(variant: .card, label: "playkit.hidden.scenePending").listRowBackground(Color.clear)
                    }
                }
                .id(childReset)
                .accessibilityIdentifier("playkit.hidden.scene")
            } else {
                // MP `hd__ph`: a wordless frame (sun and hill) when the merchant has not uploaded a scene.
                HiddenObjectEmptyScene()
                    .accessibilityIdentifier("playkit.hidden.scene")
            }
        }
        if !targets.isEmpty || total > 0 {
            Section {
                ForEach(targets.filter { !$0.label.isEmpty }) { target in
                    let done = found.contains(target.id) || target.raw["found"].bool == true
                    // Page standard: ink text; only the found check is green.
                    Label {
                        Text(verbatim: target.label)
                    } icon: {
                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(done ? Color.green : Color.primary)
                    }
                    .accessibilityAddTraits(done ? .isSelected : [])
                }
                // MP `hd__prog`: label size in var(--sub).
                Text(verbatim: "\(foundCount) / \(total)")
                    .font(.footnote)
                    .monospacedDigit()
                    .modifier(CameraSkinSub())
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(Text("playkit.hidden.progress \(foundCount) \(total)"))
                    .accessibilityIdentifier("playkit.hidden.progress")
                // MP `stage.win('全找到了')` is the verdict line under 通过 — drawn by the shell (`NativeGameVerdictLine`).
            } header: {
                Text("nativeR2.gamesB.hidden.targets")
            }
        }
    }

    /// The nine VoiceOver zones of the hidden-object scene, row by row; x / y are the zone centre (0…1, as a tap sends).
    struct NativeHiddenZone: Identifiable {
        let id: String
        let x: Double
        let y: Double
        var title: LocalizedStringKey { LocalizedStringKey("playkit.hidden.zone." + id) }
        static let all: [NativeHiddenZone] = {
            let names = [["topLeft", "top", "topRight"], ["left", "center", "right"], ["bottomLeft", "bottom", "bottomRight"]]
            let centres = [1.0 / 6, 0.5, 5.0 / 6]
            return names.enumerated().flatMap { row, line in
                line.enumerated().map { column, name in NativeHiddenZone(id: name, x: centres[column], y: centres[row]) }
            }
        }()
    }

    struct HiddenFoundDot: Identifiable { let id: String; let x: Double; let y: Double }

    /// MP `hd__ph`: sun and hill, no sentence.
    @MainActor private struct HiddenObjectEmptyScene: View {
        var body: some View {
            ZStack {
                RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
                Circle()
                    .fill(Color.primary.opacity(0.28))
                    .frame(width: 15, height: 15)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.leading, 14)
                    .padding(.top, 12)
                Capsule()
                    .fill(Color.primary.opacity(0.28))
                    .frame(width: 100, height: 56)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .offset(y: 22)
            }
            .frame(width: 80, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.28), lineWidth: 2)
            }
            .frame(maxWidth: .infinity, minHeight: 160)
            .accessibilityHidden(true)
        }
    }

    var hiddenFoundDots: [HiddenFoundDot] {
        let found = Set((raw["foundIds"].array ?? []).compactMap(\.text))
        return PlayKitOption.read(raw["targets"]).compactMap { target in
            guard found.contains(target.id) || target.raw["found"].bool == true,
                  let x = target.raw["x"].double, let y = target.raw["y"].double,
                  (0...100).contains(x), (0...100).contains(y) else { return nil }
            return HiddenFoundDot(id: target.id, x: x, y: y)
        }
    }
}

// MARK: - blindtaste

/// MP `playkit-blindtaste`: kicker · title · three steps lit up to the current one · cups (letters only) +
/// 小样拿到了 → 闭上眼 (the screen goes dark, 3 s count, opening early = peeked) → 刚才那杯是哪一种？ rows + 确认选择.
/// The step lives in `PlayKitScreen.profileStep` (reset with the kit) so the shell's bottom bar shows 确认选择 only on
/// the answer step. Submit (`SUBMIT_BLIND_TASTE {key}`) stays the shell's bottom button.
@MainActor struct ChoiceBlindTasteKit: View {
    let context: GamesBKitContext
    @Binding var stage: Int
    @State private var eyesClosed = false
    @State private var peeked = false
    /// When the 按住，闭上眼 press began (nil = eyes open).
    @State private var holdStart: Date?
    /// qadark stage: steps not reached yet and cup letters in `--sub` (shell skin).
    @Environment(\.nativeGameSkin) private var skin
    private var raw: PlayWireValue { context.segment }
    private var sub: Color { skin?.sub.swiftUIColor ?? Color.secondary }

    /// MP `startStage`: only a solved kit (`selectedKey || locked`) opens on the answer step; a remount after a
    /// wrong answer starts again at 小样拿到了.
    static func stage(_ raw: PlayWireValue, local: Int) -> Int {
        if raw["solved"].bool == true { return 2 }
        if let key = raw["selectedKey"].text, !key.isEmpty { return 2 }
        return min(max(local, 0), 2)
    }
    private var current: Int { Self.stage(raw, local: stage) }
    private var pick: Binding<String> {
        // MP `selectedKey: seg.solved ? seg.lastKey : ''`: a solved kit shows the cup that was right.
        Binding(get: {
                    if raw["solved"].bool == true, let last = raw["lastKey"].text, !last.isEmpty { return last }
                    return context.selection.wrappedValue.first ?? ""
                },
                set: { context.selection.wrappedValue = $0.isEmpty ? [] : [$0]; context.markDirty() })
    }
    private var stepsSentence: String? {
        if let steps = raw["steps"].text, !steps.isEmpty { return steps }
        let joined = (raw["steps"].array ?? []).compactMap(\.text).joined(separator: ", ")
        return joined.isEmpty ? nil : joined
    }
    private static let stepKeys = ["playkitLegacy.blind.step1", "playkitLegacy.blind.step2", "playkitLegacy.blind.step3"]

    var body: some View {
        Section {
            if context.projection.title.isEmpty {
                Text("playkit.blind.title").font(.title2.bold())
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            // MP `steps` is only the step row's aria-label (玩法步骤：…), never visible text.
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(Self.stepKeys.enumerated()), id: \.offset) { index, key in
                    Label(LocalizedStringKey(key), systemImage: index <= current ? "\(index + 1).circle.fill" : "\(index + 1).circle")
                        .foregroundStyle(index <= current ? (skin?.ink.swiftUIColor ?? Color.primary) : sub)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(stepsSentence.map { Text(verbatim: $0) } ?? Text("playkit.blind.stepsA11y"))
        }
        if current < 2 { samples }
        if current == 2 { answers }
        // MP: no pass / try-again line inside the kit; a wrong pick just unlocks the rows again.
    }

    /// MP `bt__cups`: one cup per option, only its letter on it (a blind tasting never names the cup).
    @ViewBuilder private var samples: some View {
        Section {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { cups }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 56))], spacing: 12) { cups }
            }
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
            if current == 0 {
                Button {
                    stage = 1
                } label: {
                    Text("playkit.blind.got")
                }
                .buttonStyle(.cy())
                .disabled(!context.enabled)
                .cyHaptic(.impactLight, trigger: stage)
                .accessibilityIdentifier("playkit.blindTaste.got")
            } else {
                // MP `bt__dark`: while the button is held the eyes stay closed — 3 → 好, 别睁眼，慢慢尝 / 尝好了，松手睁眼.
                if let holdStart {
                    TimelineView(.periodic(from: holdStart, by: 1)) { timeline in
                        let left = max(0, 3 - Int(timeline.date.timeIntervalSince(holdStart)))
                        VStack(spacing: 12) {
                            Text(verbatim: left > 0 ? "\(left)" : "").font(.largeTitle.bold()).monospacedDigit()
                            if left == 0 { Text("playkit.blind.ready").font(.largeTitle.bold()) }
                            Text(left > 0 ? LocalizedStringKey("playkit.blind.dontPeek") : LocalizedStringKey("playkit.blind.releaseOpen"))
                                .font(.headline)
                        }
                        .foregroundStyle(CYDS.Tone.onMedia)
                        .frame(maxWidth: .infinity, minHeight: 180)
                        .background(Color.black, in: RoundedRectangle(cornerRadius: CYRadius.card, style: .continuous))
                        .cyHaptic(.impactMedium, trigger: left == 0)
                    }
                    .accessibilityHidden(true)
                }
                // MP: 按住，闭上眼 is a press-and-hold (touchstart closes, touchend opens; letting go early is a peek).
                // Screen readers take the MP `onEyesTap` path: activate to close, activate again to open.
                Text("playkit.blind.holdClose")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(.white)
                    .background(context.enabled ? AnyShapeStyle(.tint) : AnyShapeStyle(.gray), in: Capsule())
                    .contentShape(Capsule())
                    .onLongPressGesture(minimumDuration: 600, maximumDistance: 80, perform: {}, onPressingChanged: { pressing in
                        guard context.enabled else { return }
                        if pressing { peeked = false; holdStart = Date() }
                        else if let start = holdStart {
                            holdStart = nil
                            if Date().timeIntervalSince(start) >= 3 { stage = 2 } else { peeked = true }
                        }
                    })
                    .cyHaptic(.impactLight, trigger: holdStart != nil)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("playkit.blind.holdClose.a11y"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { guard context.enabled else { return }; peeked = false; eyesClosed = true }
                    .accessibilityIdentifier("playkit.blindTaste.closeEyes")
                    .fullScreenCover(isPresented: $eyesClosed) {
                    BlindTasteEyesClosedView { tasted in
                        eyesClosed = false
                        if tasted { stage = 2 } else { peeked = true }
                    }
                }
                if peeked {
                    Label("playkit.blind.peeked", systemImage: "eye")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var cups: some View {
        ForEach(context.projection.options) { option in
            VStack(spacing: 4) {
                // MP `bt__glass` + `bt__tea`: the tea gradient (`CYChanceKitPalette.teaTop` → `teaBottom`) in the cup.
                Image(systemName: "cup.and.saucer.fill").font(.title2)
                    .foregroundStyle(LinearGradient(colors: [CYChanceKitPalette.teaTop, CYChanceKitPalette.teaBottom], startPoint: .top, endPoint: .bottom))
                    .accessibilityHidden(true)
                Text(verbatim: option.id).font(.headline.italic().weight(.heavy)).monospacedDigit().foregroundStyle(sub)
            }
        }
    }

    /// MP `bt__opts`: 刚才那杯是哪一种？ then one row per option (letter + name); pick, change, then 确认选择.
    @ViewBuilder private var answers: some View {
        Section {
            Picker(selection: pick) {
                ForEach(context.projection.options) { option in
                    Text(verbatim: "\(option.id) · \(option.label)")
                        .accessibilityIdentifier("playkit.blindTaste.option." + option.id)
                        .tag(option.id)
                }
            } label: {
                Text("playkitLegacy.blind.question")
            }
            .pickerStyle(.inline)
            .labelsHidden()
            .disabled(!context.enabled)
        } header: {
            Text("playkitLegacy.blind.question")
        } footer: {
            // MP `xpLabel`: 答对 +N XP, built from the server `xp`.
            // MP `.bt__foot`; page standard: secondary ink, no green text.
            if let xp = raw["xp"].integer, xp > 0 { Text("playkit.blind.xp \(xp)").foregroundStyle(.secondary) }
        }
    }
}

/// MP `bt__dark`: the screen goes black, a breathing ring counts 3 → 好. Opening before the count ends is a peek.
/// MP holds a press; native closes and opens with a tap (the MP's own screen-reader path, `onEyesTap`).
@MainActor struct BlindTasteEyesClosedView: View {
    let onOpen: (Bool) -> Void
    @State private var closedAt = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    private static let tasteSeconds = 3

    var body: some View {
        TimelineView(.periodic(from: closedAt, by: 1)) { timeline in
            let left = max(0, Self.tasteSeconds - Int(timeline.date.timeIntervalSince(closedAt)))
            VStack(spacing: 24) {
                ZStack {
                    Circle().strokeBorder(CYDS.Tone.onMedia.opacity(0.35), lineWidth: 2)
                        .scaleEffect(reduceMotion ? 1 : (left % 2 == 0 ? 1.08 : 0.92))
                        .animation(reduceMotion ? nil : CYMotion.second, value: left)
                    if left > 0 {
                        Text(verbatim: "\(left)").font(.largeTitle.bold()).monospacedDigit()
                            .contentTransition(.numericText(countsDown: true))
                    } else {
                        Text("playkit.blind.ready").font(.largeTitle.bold())
                    }
                }
                .foregroundStyle(CYDS.Tone.onMedia)
                .frame(minWidth: 120, minHeight: 120)
                Group {
                    if left > 0 {
                        Text("playkit.blind.dontPeek")
                    } else {
                        // MP `bt__dark`: 尝好了，松手睁眼 once the count ends.
                        Text("playkit.blind.releaseOpen")
                    }
                }
                .font(.headline).foregroundStyle(CYDS.Tone.onMedia.opacity(0.8))
                .multilineTextAlignment(.center)
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black)
            .contentShape(Rectangle())
            .onTapGesture { onOpen(left == 0) }
            .cyHaptic(.impactMedium, trigger: left == 0)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onOpen(left == 0) }
        }
        .ignoresSafeArea()
        .statusBarHidden()
        .onAppear { closedAt = Date() }
    }
}
