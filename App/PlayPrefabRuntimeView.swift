import SwiftUI

/// Editorial metadata for each Prefab Life scene (kicker, cosmos mood, index).
struct PrefabSceneEditorialMeta {
    let kicker: String
    let cosmos: String
    let chapterIndex: Int
    let totalChapters: Int

    /// `locale` picks the language of the kicker and mood chip (the reader's app language).
    static func forScene(_ scene: PrefabPreviewScene, locale: Locale = .current) -> Self {
        let index = (PrefabPreviewScene.allCases.firstIndex(of: scene) ?? 0) + 1
        let total = PrefabPreviewScene.allCases.count
        let keys = labelKeys(scene)
        return .init(kicker: appLocalized(keys.kicker, locale: locale), cosmos: appLocalized(keys.cosmos, locale: locale),
                     chapterIndex: index, totalChapters: total)
    }

    private static func labelKeys(_ scene: PrefabPreviewScene) -> (kicker: String.LocalizationValue, cosmos: String.LocalizationValue) {
        switch scene {
        case .prologue: return ("playx.prefab.meta.kicker.prologue", "playx.prefab.meta.cosmos.none")
        case .register: return ("playx.prefab.meta.kicker.register", "playx.prefab.meta.cosmos.waking")
        case .boot: return ("playx.prefab.meta.kicker.boot", "playx.prefab.meta.cosmos.waking")
        case .walk: return ("playx.prefab.meta.kicker.walk", "playx.prefab.meta.cosmos.city")
        case .hall: return ("playx.prefab.meta.kicker.hall", "playx.prefab.meta.cosmos.city")
        case .birth: return ("playx.prefab.meta.kicker.birth", "playx.prefab.meta.cosmos.afternoon")
        case .dream1: return ("playx.prefab.meta.kicker.dream1", "playx.prefab.meta.cosmos.afternoon")
        case .learning: return ("playx.prefab.meta.kicker.learning", "playx.prefab.meta.cosmos.chalkDust")
        case .dream2: return ("playx.prefab.meta.kicker.dream2", "playx.prefab.meta.cosmos.stillness")
        case .career: return ("playx.prefab.meta.kicker.career", "playx.prefab.meta.cosmos.blink")
        case .work: return ("playx.prefab.meta.kicker.work", "playx.prefab.meta.cosmos.fluorescent")
        case .dream3: return ("playx.prefab.meta.kicker.dream3", "playx.prefab.meta.cosmos.none")
        case .flow: return ("playx.prefab.meta.kicker.flow", "playx.prefab.meta.cosmos.none")
        }
    }
}

/// Crisp OLED dark attribute & skill HUD strip with animated `+1` / `-1` delta pills.
struct PrefabStoryStatHUD: View {
    let hp: Int
    let luck: Int
    let dreams: Int
    let skills: [String: Int]
    let hpDelta: Int
    let luckDelta: Int
    let dreamsDelta: Int
    let skillDeltas: [String: Int]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x2) {
                statPill(label: "templateAuthor.prefab.hp", value: hp, maxValue: 10, delta: hpDelta, icon: "bolt.fill")
                statPill(label: "templateAuthor.prefab.luck", value: luck, maxValue: 4, delta: luckDelta, icon: "sparkles")
                statPill(label: "templateAuthor.prefab.dreams", value: dreams, maxValue: nil, delta: dreamsDelta, icon: "moon.stars.fill")
            }
            HStack(spacing: CYDS.Space.x2) {
                ForEach(skills.keys.sorted(), id: \.self) { key in
                    skillChip(key: key, value: skills[key] ?? 0, delta: skillDeltas[key] ?? 0)
                }
            }
        }
        .padding(CYDS.Space.x3)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: hpDelta)
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: luckDelta)
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: dreamsDelta)
    }

    private func statPill(label: LocalizedStringKey, value: Int, maxValue: Int?, delta: Int, icon: String) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: icon)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
                Text(label)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: 0)
                if delta != 0 {
                    deltaBadge(delta)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(verbatim: String(value))
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(value)))
                if let maxValue {
                    Text(verbatim: "/\(maxValue)")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                        .monospacedDigit()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, CYDS.Space.x2)
        .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
    }

    private func skillChip(key: String, value: Int, delta: Int) -> some View {
        HStack(spacing: CYDS.Space.x1) {
            Text(LocalizedStringKey("templateAuthor.prefab.skill." + key))
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
                .lineLimit(1)
            Text(verbatim: String(value))
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(value)))
            if delta != 0 {
                deltaBadge(delta)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CYDS.Space.x2)
        .padding(.vertical, CYDS.Space.x1 + 2)
        .background(CYDS.Tone.raised.opacity(0.65), in: Capsule())
    }

    private func deltaBadge(_ delta: Int) -> some View {
        let positive = delta > 0
        let text = positive ? "+\(delta)" : "\(delta)"
        return Text(verbatim: text)
            .cyText(.caption)
            .monospacedDigit()
            .foregroundStyle(positive ? CYDS.Tone.success : CYDS.Tone.danger)
            .transition(.opacity.combined(with: reduceMotion ? .identity : .scale(scale: 0.85)))
    }
}

/// Interactive source scenes use the same story-state engine as PrefabPreview. This
/// view never reads preview storage; photo/arrival/sync travel through the live adapter.
@MainActor struct PlayPrefabRuntimeView: View {
    @Bindable var model: PlayPrefabRuntimeCoordinator
    var dice: () -> [Int] = { [Int.random(in: 1...6), Int.random(in: 1...6)] }
    @State private var scene = PlayPrefabSceneMachine(story: .init())
    @State private var loaded = false
    @State private var profile = PrefabPreviewProfile()
    @State private var text = ""
    @State private var count = ""
    @State private var photoKey: String?
    @State private var confirmPhoto = false
    @State private var confirmSync = false
    @State private var localIssue: PlayExperienceError?
    @State private var prevHP = 10
    @State private var prevLuck = 2
    @State private var prevDreams = 0
    @State private var prevSkills: [String: Int] = ["rule": 2, "window": 2, "heart": 2, "precision": 1]
    @State private var hpDelta = 0
    @State private var luckDelta = 0
    @State private var dreamsDelta = 0
    @State private var skillDeltas: [String: Int] = [:]
    @State private var deltaGeneration = 0
    @State private var transitionPulse = 0
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private var sceneMeta: PrefabSceneEditorialMeta {
        PrefabSceneEditorialMeta.forScene(scene.story.scene, locale: locale)
    }

    private var resolvedEndingIndex: Int {
        let story = scene.story
        let obsCount = story.observations.count
        let thoughtCount = story.thoughts.count
        if story.dreams >= 3 && obsCount >= 2 && thoughtCount >= 2 { return 4 }
        if story.dreams >= 3 && obsCount >= 2 { return 3 }
        if thoughtCount >= 2 { return 2 }
        if story.hp <= 7 { return 1 }
        if story.dreams >= 2 && obsCount == 0 { return 5 }
        return 0
    }

    var body: some View {
        ZStack(alignment: .top) {
            // std-refs Liquid Dark: black canvas with the one ambient glow under the scene's top wash.
            Color.clear.cyLiquidCanvas()
            atmosphericTopWash
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)

            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                    if let issue = model.issue ?? localIssue {
                        PlayExperienceIssueView(issue: issue)
                    }
                    if model.phase == "unknown" {
                        unknownPhaseCard
                    }
                    if !loaded, model.phase == "idle" || model.phase == "loading" {
                        CYSkeleton(variant: .detail, label: "playx.loading")
                            .accessibilityIdentifier("playx.prefab.loading")
                    }
                    if loaded {
                        editorialChapterHeader
                        PrefabStoryStatHUD(
                            hp: scene.story.hp,
                            luck: scene.story.luck,
                            dreams: scene.story.dreams,
                            skills: scene.story.skills,
                            hpDelta: hpDelta,
                            luckDelta: luckDelta,
                            dreamsDelta: dreamsDelta,
                            skillDeltas: skillDeltas
                        )
                        if let check = scene.check {
                            diceCheckCard(check)
                        }
                        storyStreamCard
                            .id("\(scene.story.scene.rawValue)-\(scene.story.step)-\(scene.quizIndex)-\(scene.waitingForRoute)-\(scene.waitingForSign)")
                            .transition(.opacity.combined(with: reduceMotion ? .identity : .offset(y: 10)))
                            .disabled(model.phase != "ready")
                        if !scene.story.observations.isEmpty {
                            observationsLedgerCard
                        }
                        stationFootprintCard
                    }
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x4)
                .padding(.bottom, CYDS.Space.x8)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .privacySensitive()
        .navigationTitle("playx.prefab.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav(progressiveBlur: true)
        .themeDomain(.player)
        .accessibilityIdentifier("playx.prefab.runtime")
        .sensoryFeedback(.impact(weight: .light), trigger: transitionPulse)
        .animation(CYMotion.token(.enter, reduceMotion: reduceMotion), value: scene.story.scene)
        .animation(CYMotion.token(.smooth, reduceMotion: reduceMotion), value: scene.story.step)
        .animation(CYMotion.token(.snappy, reduceMotion: reduceMotion), value: scene.check != nil)
        .overlay(alignment: .bottom) {
            TimelineView(.periodic(from: .now, by: 0.08)) { context in
                Color.clear.frame(height: 0).onChange(of: context.date) { _, _ in
                    guard scenePhase == .active, loaded, model.phase == "ready" else { return }
                    if scene.tick(now: now) {
                        trackStatDeltas()
                        save()
                    }
                }
            }.accessibilityHidden(true)
        }
        .task { await model.load(); restoreIfAvailable() }
        .onChange(of: model.phase) { _, phase in if phase == "ready" { restoreIfAvailable() } }
        .onChange(of: model.record?.story.photos) { _, photos in
            guard loaded, let key = photoKey, let url = photos?[key] else { return }
            do {
                try scene.receivePhoto(key: key, url: url, now: now)
                photoKey = nil
                trackStatDeltas()
                save()
            } catch {
                localIssue = .invalidAction
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { scene.interrupt(); save(); model.cancelDeviceWork() } }
        .onDisappear { scene.interrupt(); save(); model.cancelDeviceWork() }
        // Liquid Dark: consent + sync confirms are tier-1 floating dialogs (std-refs §7).
        .cyRevolutConfirmModal(
            isPresented: $confirmPhoto,
            title: appLocalized("playx.prefab.photo", locale: locale),
            message: appLocalized("playx.prefab.photo.consent", locale: locale),
            primaryTitle: appLocalized("playx.prefab.photo.upload", locale: locale),
            secondaryTitle: appLocalized("playx.cancel", locale: locale),
            onPrimary: {
                confirmPhoto = false
                if photoKey == "hall" { Task { await model.arriveAndCaptureHallPhoto() } }
                else if let photoKey { Task { await model.captureStoryPhoto(key: photoKey) } }
            }
        )
        .cyRevolutConfirmModal(
            isPresented: $confirmSync,
            title: appLocalized("playx.prefab.sync", locale: locale),
            message: appLocalized("playx.prefab.sync.notice", locale: locale),
            primaryTitle: appLocalized("playx.submit", locale: locale),
            secondaryTitle: appLocalized("playx.cancel", locale: locale),
            onPrimary: {
                confirmSync = false
                Task { await model.syncCompletion() }
            }
        )
    }

    private var atmosphericTopWash: some View {
        let tintOpacity = scene.story.scene.isDream ? 0.28 : 0.18
        return LinearGradient(
            colors: [
                CYDS.Tone.raised.opacity(tintOpacity),
                CYDS.Tone.card.opacity(0.08),
                CYDS.Tone.bg.opacity(0),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: 220)
    }

    private var editorialChapterHeader: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            HStack(spacing: CYDS.Space.x2) {
                Text(verbatim: sceneMeta.kicker)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: 0)
                Text(verbatim: "\(sceneMeta.chapterIndex) / \(sceneMeta.totalChapters)")
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text3)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, 3)
                    .background(CYDS.Tone.card, in: Capsule())
                Text(verbatim: sceneMeta.cosmos)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, 3)
                    .background(CYDS.Tone.raised, in: Capsule())
            }
            Text(LocalizedStringKey("templateAuthor.prefab.scene." + scene.story.scene.rawValue))
                .cyText(.pageTitle)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            GeometryReader { geo in
                let ratio = CGFloat(sceneMeta.chapterIndex) / CGFloat(max(1, sceneMeta.totalChapters))
                ZStack(alignment: .leading) {
                    Capsule().fill(CYDS.Tone.raised)
                    Capsule().fill(CYDS.Tone.accent)
                        .frame(width: max(8, geo.size.width * ratio))
                }
            }
            .frame(height: 3)
            .accessibilityHidden(true)
        }
    }

    private var storyStreamCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            sceneBody
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x5)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }

    private var unknownPhaseCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("playx.unknown.body")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
            CYPillButton("playx.reconcile", style: .secondary) {
                Task { await model.load() }
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
    }

    private var stationFootprintCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            if let station = model.station {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "mappin.and.ellipse")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        if let name = station.name {
                            Text(verbatim: name)
                                .cyText(.label)
                                .foregroundStyle(CYDS.Tone.text)
                        }
                        if let address = station.address {
                            Text(verbatim: address)
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.text2)
                        }
                    }
                }
            }
            Text("playx.prefab.runtimeNotice")
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
            if !model.canCapture {
                Text("playx.device.disabled")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.danger)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card.opacity(0.65), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
    }

    private var observationsLedgerCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack {
                Label("templateAuthor.prefab.observations", systemImage: "text.quote")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: 0)
                Text(verbatim: "\(scene.story.observations.count)")
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text3)
            }
            ForEach(Array(scene.story.observations.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: item.where)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text3)
                    Text(verbatim: item.text)
                        .cyText(.bodyCompact)
                        .foregroundStyle(CYDS.Tone.text)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.raised.opacity(0.6), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }

    private func diceCheckCard(_ check: PrefabPreviewCheck) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack {
                Label("playx.prefab.check", systemImage: "die.face.5.fill")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                CYStatusChip(
                    LocalizedStringKey(check.ok ? "playx.prefab.check.success" : "playx.prefab.check.failure"),
                    tone: check.ok ? .success : .danger,
                    systemImage: check.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                )
            }
            HStack(spacing: CYDS.Space.x3) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("playx.prefab.dice")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                    Text(verbatim: check.dice.map(String.init).joined(separator: " + "))
                        .cyText(.sheetTitle)
                        .foregroundStyle(CYDS.Tone.text)
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("playx.prefab.score")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text2)
                    Text(verbatim: "\(check.score) / \(check.dc)")
                        .cyText(.sheetTitle)
                        .foregroundStyle(check.ok ? CYDS.Tone.success : CYDS.Tone.danger)
                        .monospacedDigit()
                        .accessibilityLabel(Text("a11y.value.ofTotal \(Int(check.score)) \(Int(check.dc))"))
                }
            }
            .padding(CYDS.Space.x3)
            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))

            CYPillButton("playx.prefab.continue") {
                scene.closeCheck()
                trackStatDeltas()
                save()
            }
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .stroke(check.ok ? CYDS.Tone.success.opacity(0.45) : CYDS.Tone.danger.opacity(0.45), lineWidth: 1)
        )
        .transition(.opacity.combined(with: reduceMotion ? .identity : .scale(scale: 0.96)))
    }

    /// v3 §5 one primary: while the dice check card above is open its 继续 is the primary, so the scene's step back.
    private var sceneStyle: CYPillStyle { scene.check == nil ? .primary : .secondary }

    @ViewBuilder private var sceneBody: some View {
        switch scene.story.scene {
        case .prologue:
            Text("playx.prefab.prologue")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            CYPillButton("playx.prefab.continue", style: sceneStyle) { act { try scene.next() } }
        case .register:
            VStack(spacing: CYDS.Space.x3) {
                darkField("templateAuthor.field.profileName", text: $profile.name)
                darkField("templateAuthor.field.profilePlace", text: $profile.place)
                darkField("playx.prefab.gender", text: $profile.gender)
                darkField("templateAuthor.field.profileDream", text: $profile.dream)
            }
            if scene.story.step != 5 {
                CYPillButton("playx.prefab.register", style: sceneStyle) { act { try scene.register(profile: profile) } }
            } else {
                CYPillButton("playx.prefab.continue", style: sceneStyle) { act { try scene.next() } }
            }
        case .boot:
            Text("playx.prefab.boot.instructions")
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
            Text(verbatim: PlayPrefabSceneMachine.bootTarget)
                .cyText(.sheetTitle)
                .monospaced()
                .foregroundStyle(CYDS.Tone.text)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, CYDS.Space.x3)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            TextField("playx.prefab.boot.input", text: Binding(
                get: { scene.bootText },
                set: {
                    scene.typeBoot($0, now: now)
                    if scene.bootDone {
                        try? scene.next()
                        trackStatDeltas()
                        save()
                    }
                }
            ))
            .cyText(.body)
            .foregroundStyle(CYDS.Tone.text)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(CYDS.Space.x3)
            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .accessibilityIdentifier("playx.prefab.boot.input")
            if scene.bootFailed {
                Text("playx.prefab.boot.retry")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.danger)
            }
            if scene.bootDone {
                CYPillButton("playx.prefab.continue", style: sceneStyle) { act { try scene.next() } }
            }
        case .walk:
            Text("playx.prefab.walk.local")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            ProgressView(value: Double(scene.story.walkProgress), total: 100)
                .tint(CYDS.Tone.accent)
                .accessibilityLabel(Text("playx.prefab.walk.progress"))
            if scene.waitingForRoute {
                choiceCard("playx.prefab.route.direct", tag: "playx.prefab.tag.direct", icon: "arrow.forward") { try scene.chooseRoute(0, now: now) }
                choiceCard("playx.prefab.route.detour", tag: "playx.prefab.tag.luck", icon: "sparkles") { try scene.chooseRoute(1, now: now) }
            } else if scene.waitingForSign {
                choiceCard("playx.prefab.sign.skip", tag: "playx.prefab.tag.keepGoing", icon: "arrow.right") { try scene.skipSign(now: now) }
                photoChoiceCard("sign", label: "playx.prefab.sign.photo", tag: "playx.prefab.tag.luckPhoto")
            } else {
                CYPillButton("playx.prefab.walk.start", style: sceneStyle) { scene.startWalk(now: now) }
                    .disabled(scene.walking)
            }
        case .hall:
            Text("playx.prefab.hall.instructions")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            photoChoiceCard("hall", label: "playx.prefab.hall.arrivePhoto", tag: "playx.prefab.tag.checkInPhoto")
        case .birth:
            if scene.story.step == 0 {
                choiceCard("playx.prefab.birth.0", tag: "playx.prefab.tag.observe", icon: "eye") { try scene.chooseBirth(0) }
                choiceCard("playx.prefab.birth.1", tag: "playx.prefab.tag.thoughtAfternoon", icon: "sun.max") { try scene.chooseBirth(1) }
                choiceCard("playx.prefab.birth.2", tag: "playx.prefab.tag.silence", icon: "ellipsis.bubble") { try scene.chooseBirth(2) }
            } else if scene.story.step == 1 {
                holdControl
            } else if scene.story.step == 2 {
                photoChoiceCard("window", label: "playx.prefab.window.photo", tag: "playx.prefab.tag.windowView")
            } else {
                TextField("playx.prefab.window.note", text: $text, axis: .vertical)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2...4)
                    .padding(CYDS.Space.x3)
                    .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                choiceCard("playx.prefab.window.save", tag: "playx.prefab.tag.ledger", icon: "square.and.pencil") {
                    try scene.leaveWindowNote(text)
                    text = ""
                }
            }
        case .dream1, .dream2, .dream3:
            Text(LocalizedStringKey("playx.prefab." + scene.story.scene.rawValue + "." + String(scene.dreamIndex)))
                .cyText(.sheetTitle)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.vertical, CYDS.Space.x3)
            holdControl
        case .learning:
            if scene.story.step == 0 {
                ForEach(0..<2, id: \.self) { value in
                    choiceCard("playx.prefab.quiz.\(scene.quizIndex).\(value)", tag: "playx.prefab.tag.quiz \(scene.quizIndex + 1)", icon: "questionmark.circle") {
                        try scene.answerQuiz(value)
                    }
                }
            } else if scene.story.step == 1 {
                TextField("playx.prefab.count", text: $count)
                    .keyboardType(.numberPad)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .padding(CYDS.Space.x3)
                    .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                choiceCard("playx.prefab.count.save", tag: "playx.prefab.tag.logObservation", icon: "number") {
                    guard let value = Int(count) else { throw PlayExperienceError.invalidAction }
                    try scene.recordCount(value, now: now)
                }
            } else if scene.story.step == 2 {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "timer")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.danger)
                        .accessibilityHidden(true)
                    Text("playx.prefab.teacher.timer")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                }
                choiceCard("playx.prefab.teacher.0", tag: "playx.prefab.tag.rule9", icon: "die.face.3") { try scene.chooseTeacher(0, rolls: dice()) }
                choiceCard("playx.prefab.teacher.1", tag: "playx.prefab.tag.lookOutside", icon: "window.vertical.open") { try scene.chooseTeacher(1, rolls: dice()) }
                choiceCard("playx.prefab.teacher.2", tag: "playx.prefab.tag.flow10", icon: "heart") { try scene.chooseTeacher(2, rolls: dice()) }
                choiceCard("playx.prefab.teacher.3", tag: "playx.prefab.tag.skip", icon: "forward") { try scene.chooseTeacher(3, rolls: dice()) }
            } else {
                choiceCard("playx.prefab.teacherWindow.0", tag: "playx.prefab.tag.lookAway", icon: "eye.slash") { try scene.chooseTeacherWindow(0, rolls: dice()) }
                choiceCard("playx.prefab.teacherWindow.1", tag: "playx.prefab.tag.precision10", icon: "scope") { try scene.chooseTeacherWindow(1, rolls: dice()) }
            }
        case .career:
            if scene.story.step == 0 {
                Text("playx.prefab.sticker.instructions")
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                choiceCard("playx.prefab.sticker.place", tag: "playx.prefab.tag.pin", icon: "mappin.circle") {
                    try scene.placeSticker(PlayPrefabSceneMachine.mapStickerLabel)
                }
            } else {
                ForEach(Array(PlayPrefabSceneMachine.jobs.enumerated()), id: \.offset) { index, name in
                    choiceCard("playx.prefab.job.\(index)", tag: "playx.prefab.tag.career", icon: "briefcase") {
                        try scene.chooseCareer(name)
                    }
                }
            }
        case .work:
            if scene.story.step == 0 {
                choiceCard("playx.prefab.boss.0", tag: "playx.prefab.tag.comply", icon: "checkmark") { try scene.chooseBoss(0, rolls: dice()) }
                choiceCard("playx.prefab.boss.1", tag: "playx.prefab.tag.rule10", icon: "die.face.4") { try scene.chooseBoss(1, rolls: dice()) }
                choiceCard("playx.prefab.boss.2", tag: "playx.prefab.tag.flow11", icon: "heart") { try scene.chooseBoss(2, rolls: dice()) }
                choiceCard("playx.prefab.boss.3", tag: "playx.prefab.tag.thoughtAfternoon", icon: "sun.max") { try scene.chooseBoss(3, rolls: dice()) }
            } else {
                Text("playx.prefab.phone.privacy")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                photoChoiceCard("phone", label: "playx.prefab.phone.photo", tag: "playx.prefab.tag.screenPhoto")
            }
        case .flow:
            endingSummaryCard
            if model.record?.story.synced == true {
                CYStatusChip("playx.prefab.synced", tone: .success, systemImage: "checkmark.seal")
            } else {
                CYPillButton("playx.prefab.sync", style: sceneStyle) { confirmSync = true }
                    .disabled(model.record?.hallPhotoURL == nil || model.phase != "ready")
            }
            Divider().overlay(CYDS.Tone.hairline)
            CYSectionHeader("playx.prefab.endings.guide")
            Text("playx.prefab.endings.fixed")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
            VStack(spacing: CYDS.Space.x2) {
                ForEach(0..<6, id: \.self) { index in
                    endingGuideRow(index: index, isCurrent: index == resolvedEndingIndex)
                }
            }
        }
    }

    private var endingSummaryCard: some View {
        let idx = resolvedEndingIndex
        let titleKey = "playx.prefab.ending.\(idx).title", quoteKey = "playx.prefab.share.quote.\(idx)"
        let identityTitle = appLocalized(String.LocalizationValue(stringLiteral: titleKey), locale: locale)
        let identityQuote = appLocalized(String.LocalizationValue(stringLiteral: quoteKey), locale: locale)
        let playerName = scene.story.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = playerName.isEmpty ? appLocalized("playx.prefab.share.anonymous", locale: locale) : playerName
        let header = appLocalized("playx.prefab.share.header \(identityTitle)", locale: locale)
        let sharePayload = "\(header)\n\(displayName)\(scene.story.job.isEmpty ? "" : " · \(jobName)")\n\(identityQuote)"

        return VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: "person.text.rectangle.fill")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
                Text("playx.prefab.identity.archive \(displayName)")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: 0)
                if !scene.story.job.isEmpty {
                    Text(verbatim: jobName)
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, 3)
                        .background(CYDS.Tone.raised, in: Capsule())
                }
            }
            Text(LocalizedStringKey("playx.prefab.ending." + String(idx) + ".title"))
                .cyText(.pageTitle)
                .foregroundStyle(CYDS.Tone.text)
            Text(LocalizedStringKey("playx.prefab.ending." + String(idx) + ".quote"))
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text2)
                .fixedSize(horizontal: false, vertical: true)
            Text("playx.prefab.flow")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text3)

            ShareLink(item: sharePayload) {
                HStack(spacing: CYDS.Space.x2) {
                    Image(systemName: "square.and.arrow.up")
                    Text("playx.prefab.share.button \(identityTitle)")
                }
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text)
                .frame(maxWidth: .infinity)
                .frame(height: CYDS.Size.button)
                .background(CYDS.Tone.raised, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("playx.prefab.ending.share")
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .stroke(CYDS.Tone.accent.opacity(0.28), lineWidth: 1)
        )
    }

    /// The chosen job in the reader's language; the story state keeps the engine's Chinese job value.
    private var jobName: String {
        let job = scene.story.job
        guard let index = PlayPrefabSceneMachine.jobs.firstIndex(of: job) else { return job }
        return appLocalized(String.LocalizationValue(stringLiteral: "playx.prefab.job.\(index)"), locale: locale)
    }

    private func endingGuideRow(index: Int, isCurrent: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            HStack {
                Text(LocalizedStringKey("playx.prefab.ending." + String(index) + ".title"))
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                if isCurrent {
                    Text("playx.prefab.ending.current")
                        .cyText(.caption)
                        .foregroundStyle(CYDS.Tone.onAccent)
                        .padding(.horizontal, CYDS.Space.x2)
                        .padding(.vertical, 2)
                        .background(CYDS.Tone.accent, in: Capsule())
                }
            }
            Text(LocalizedStringKey("playx.prefab.ending." + String(index) + ".quote"))
                .cyText(.bodyCompact)
                .foregroundStyle(CYDS.Tone.text2)
            Text(LocalizedStringKey("playx.prefab.ending." + String(index) + ".condition"))
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x3)
        .background(CYDS.Tone.raised.opacity(isCurrent ? 0.85 : 0.4), in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                .stroke(isCurrent ? CYDS.Tone.accent.opacity(0.4) : CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }

    private var holdControl: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            ProgressView(value: scene.holdProgress)
                .tint(CYDS.Tone.accent)
                .accessibilityLabel(Text("playx.prefab.hold.progress"))
            CYPillButton(LocalizedStringKey(scene.holding ? "playx.prefab.hold.cancel" : "playx.prefab.hold.start"), style: .secondary) {
                if scene.holding { scene.stopHold() } else { scene.beginHold(now: now) }
            }
            Text(LocalizedStringKey(scene.story.scene.isDream ? "playx.prefab.hold.dream" : "playx.prefab.hold.birth"))
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
        }
    }

    /// std-refs §3: the 58 pt pill field with a floating label (focus brightens the fill).
    private func darkField(_ key: LocalizedStringKey, text: Binding<String>) -> some View {
        CYPillField(key, text: text)
    }

    private func choiceCard(_ key: String, tag: LocalizedStringKey, icon: String, action: @escaping () throws -> Void) -> some View {
        Button {
            act(action)
        } label: {
            HStack(spacing: CYDS.Space.x3) {
                Image(systemName: icon)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(LocalizedStringKey(key))
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: CYDS.Space.x2)
                Text(tag)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, 4)
                    .background(CYDS.Tone.raised, in: Capsule())
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3)
            .frame(minHeight: CYDS.Size.button)
            .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                    .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
            )
        }
        .buttonStyle(.plain)
        .disabled(scene.check != nil)
    }

    private func photoChoiceCard(_ key: String, label: String, tag: LocalizedStringKey) -> some View {
        let disabled = key == "hall" ? !model.canCapture : !model.canCapturePhoto
        return Button {
            photoKey = key
            confirmPhoto = true
        } label: {
            HStack(spacing: CYDS.Space.x3) {
                Image(systemName: "camera.fill")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                Text(LocalizedStringKey(label))
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: CYDS.Space.x2)
                Text(tag)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, 4)
                    .background(CYDS.Tone.raised, in: Capsule())
            }
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3)
            .frame(minHeight: CYDS.Size.button)
            .cyGlass(in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous)
                    .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
            )
            .opacity(disabled ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private func act(_ action: () throws -> Void) {
        do {
            try action()
            transitionPulse &+= 1
            trackStatDeltas()
            save()
            localIssue = nil
        } catch {
            localIssue = .invalidAction
        }
    }

    private func trackStatDeltas() {
        let dHP = scene.story.hp - prevHP
        let dLuck = scene.story.luck - prevLuck
        let dDreams = scene.story.dreams - prevDreams
        var dSkills: [String: Int] = [:]
        for (k, v) in scene.story.skills {
            let diff = v - (prevSkills[k] ?? 0)
            if diff != 0 { dSkills[k] = diff }
        }
        prevHP = scene.story.hp
        prevLuck = scene.story.luck
        prevDreams = scene.story.dreams
        prevSkills = scene.story.skills
        guard dHP != 0 || dLuck != 0 || dDreams != 0 || !dSkills.isEmpty else { return }
        hpDelta = dHP
        luckDelta = dLuck
        dreamsDelta = dDreams
        skillDeltas = dSkills
        deltaGeneration &+= 1
        let gen = deltaGeneration
        Task {
            try? await Task.sleep(for: .seconds(CYMotion.Duration.toast))
            guard deltaGeneration == gen else { return }
            hpDelta = 0
            luckDelta = 0
            dreamsDelta = 0
            skillDeltas = [:]
        }
    }

    private func save() {
        guard loaded, model.phase == "ready" else { return }
        do { try model.updateStory(scene.story) } catch { localIssue = .staleSession }
    }

    private func restoreIfAvailable() {
        guard !loaded, let record = model.record else { return }
        scene = .init(story: record.story)
        profile = record.story.profile
        prevHP = record.story.hp
        prevLuck = record.story.luck
        prevDreams = record.story.dreams
        prevSkills = record.story.skills
        loaded = true
    }
}
