import SwiftUI

/// Editorial metadata for each Prefab Life scene (kicker, cosmos mood, index).
struct PrefabSceneEditorialMeta {
    let kicker: String
    let cosmos: String
    let chapterIndex: Int
    let totalChapters: Int

    static func forScene(_ scene: PrefabPreviewScene) -> Self {
        let index = (PrefabPreviewScene.allCases.firstIndex(of: scene) ?? 0) + 1
        let total = PrefabPreviewScene.allCases.count
        switch scene {
        case .prologue: return .init(kicker: "预制人生 · 序章", cosmos: "无", chapterIndex: index, totalChapters: total)
        case .register: return .init(kicker: "新生儿登记", cosmos: "醒来", chapterIndex: index, totalChapters: total)
        case .boot: return .init(kicker: "系统启动", cosmos: "醒来", chapterIndex: index, totalChapters: total)
        case .walk: return .init(kicker: "第 1 站", cosmos: "城市", chapterIndex: index, totalChapters: total)
        case .hall: return .init(kicker: "在现场", cosmos: "城市", chapterIndex: index, totalChapters: total)
        case .birth: return .init(kicker: "01 出生", cosmos: "午后", chapterIndex: index, totalChapters: total)
        case .dream1: return .init(kicker: "第一个梦", cosmos: "午后", chapterIndex: index, totalChapters: total)
        case .learning: return .init(kicker: "02 学习", cosmos: "粉笔灰", chapterIndex: index, totalChapters: total)
        case .dream2: return .init(kicker: "第二个梦", cosmos: "静止", chapterIndex: index, totalChapters: total)
        case .career: return .init(kicker: "好像只是眨了一下眼", cosmos: "眨眼", chapterIndex: index, totalChapters: total)
        case .work: return .init(kicker: "03 工作", cosmos: "日光灯", chapterIndex: index, totalChapters: total)
        case .dream3: return .init(kicker: "第三个梦", cosmos: "无", chapterIndex: index, totalChapters: total)
        case .flow: return .init(kicker: "终章 · 身份归档", cosmos: "无", chapterIndex: index, totalChapters: total)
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
            .padding(.horizontal, CYDS.Space.x1 + 2)
            .padding(.vertical, 2)
            .background(
                (positive ? CYDS.Tone.success : CYDS.Tone.danger).opacity(0.16),
                in: Capsule()
            )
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
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private var sceneMeta: PrefabSceneEditorialMeta {
        PrefabSceneEditorialMeta.forScene(scene.story.scene)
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

    private static let endingShareTitles = ["标准版本", "交接", "边界", "共处", "出走", "回收"]
    private static let endingShareQuotes = [
        "“你看，我现在站得直直的，双手贴在裤缝边。”",
        "“接手的是一个更年轻的你。他站得比你更直。”",
        "“世界允许你存在，却不会完全接纳你。”",
        "“他无所住，生其心。”",
        "“你看。我现在站得直直的。”——然后它走出了屏幕。",
        "“V1.9 · 开始吧。”",
    ]

    var body: some View {
        ZStack(alignment: .top) {
            CYDS.Tone.bg.ignoresSafeArea()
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
        .confirmationDialog("playx.prefab.photo", isPresented: $confirmPhoto, titleVisibility: .visible) {
            Button("playx.prefab.photo.upload") {
                if photoKey == "hall" { Task { await model.arriveAndCaptureHallPhoto() } }
                else if let photoKey { Task { await model.captureStoryPhoto(key: photoKey) } }
            }
        } message: { Text("playx.prefab.photo.consent") }
        .confirmationDialog("playx.prefab.sync", isPresented: $confirmSync, titleVisibility: .visible) {
            Button("playx.submit") { Task { await model.syncCompletion() } }
        } message: { Text("playx.prefab.sync.notice") }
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

    @ViewBuilder private var sceneBody: some View {
        switch scene.story.scene {
        case .prologue:
            Text("playx.prefab.prologue")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
            CYPillButton("playx.prefab.continue") { act { try scene.next() } }
        case .register:
            VStack(spacing: CYDS.Space.x3) {
                darkField("templateAuthor.field.profileName", text: $profile.name)
                darkField("templateAuthor.field.profilePlace", text: $profile.place)
                darkField("playx.prefab.gender", text: $profile.gender)
                darkField("templateAuthor.field.profileDream", text: $profile.dream)
            }
            if scene.story.step != 5 {
                CYPillButton("playx.prefab.register") { act { try scene.register(profile: profile) } }
            } else {
                CYPillButton("playx.prefab.continue") { act { try scene.next() } }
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
                CYPillButton("playx.prefab.continue") { act { try scene.next() } }
            }
        case .walk:
            Text("playx.prefab.walk.local")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            ProgressView(value: Double(scene.story.walkProgress), total: 100)
                .tint(CYDS.Tone.accent)
                .accessibilityLabel(Text("playx.prefab.walk.progress"))
            if scene.waitingForRoute {
                choiceCard("playx.prefab.route.direct", tag: "沿原路", icon: "arrow.forward") { try scene.chooseRoute(0, now: now) }
                choiceCard("playx.prefab.route.detour", tag: "幸运 +1", icon: "sparkles") { try scene.chooseRoute(1, now: now) }
            } else if scene.waitingForSign {
                choiceCard("playx.prefab.sign.skip", tag: "继续前进", icon: "arrow.right") { try scene.skipSign(now: now) }
                photoChoiceCard("sign", label: "playx.prefab.sign.photo", tag: "幸运 +1 · 拍照")
            } else {
                CYPillButton("playx.prefab.walk.start") { scene.startWalk(now: now) }
                    .disabled(scene.walking)
            }
        case .hall:
            Text("playx.prefab.hall.instructions")
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
            photoChoiceCard("hall", label: "playx.prefab.hall.arrivePhoto", tag: "现场签到 · 拍照")
        case .birth:
            if scene.story.step == 0 {
                choiceCard("playx.prefab.birth.0", tag: "观察", icon: "eye") { try scene.chooseBirth(0) }
                choiceCard("playx.prefab.birth.1", tag: "念头 · 午后", icon: "sun.max") { try scene.chooseBirth(1) }
                choiceCard("playx.prefab.birth.2", tag: "沉默", icon: "ellipsis.bubble") { try scene.chooseBirth(2) }
            } else if scene.story.step == 1 {
                holdControl
            } else if scene.story.step == 2 {
                photoChoiceCard("window", label: "playx.prefab.window.photo", tag: "窗外影像")
            } else {
                TextField("playx.prefab.window.note", text: $text, axis: .vertical)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(2...4)
                    .padding(CYDS.Space.x3)
                    .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
                choiceCard("playx.prefab.window.save", tag: "写入台账", icon: "square.and.pencil") {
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
                    choiceCard("playx.prefab.quiz.\(scene.quizIndex).\(value)", tag: "题 \(scene.quizIndex + 1)/3", icon: "questionmark.circle") {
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
                choiceCard("playx.prefab.count.save", tag: "记录观察", icon: "number") {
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
                choiceCard("playx.prefab.teacher.0", tag: "规则 DC 9", icon: "die.face.3") { try scene.chooseTeacher(0, rolls: dice()) }
                choiceCard("playx.prefab.teacher.1", tag: "看向窗外", icon: "window.vertical.open") { try scene.chooseTeacher(1, rolls: dice()) }
                choiceCard("playx.prefab.teacher.2", tag: "心流 DC 10", icon: "heart") { try scene.chooseTeacher(2, rolls: dice()) }
                choiceCard("playx.prefab.teacher.3", tag: "跳过", icon: "forward") { try scene.chooseTeacher(3, rolls: dice()) }
            } else {
                choiceCard("playx.prefab.teacherWindow.0", tag: "移开目光", icon: "eye.slash") { try scene.chooseTeacherWindow(0, rolls: dice()) }
                choiceCard("playx.prefab.teacherWindow.1", tag: "精确 DC 10", icon: "scope") { try scene.chooseTeacherWindow(1, rolls: dice()) }
            }
        case .career:
            if scene.story.step == 0 {
                Text("playx.prefab.sticker.instructions")
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                choiceCard("playx.prefab.sticker.place", tag: "贴上坐标", icon: "mappin.circle") {
                    try scene.placeSticker("未加载地图")
                }
            } else {
                ForEach(Array(PlayPrefabSceneMachine.jobs.enumerated()), id: \.offset) { index, name in
                    choiceCard("playx.prefab.job.\(index)", tag: "职业", icon: "briefcase") {
                        try scene.chooseCareer(name)
                    }
                }
            }
        case .work:
            if scene.story.step == 0 {
                choiceCard("playx.prefab.boss.0", tag: "顺从", icon: "checkmark") { try scene.chooseBoss(0, rolls: dice()) }
                choiceCard("playx.prefab.boss.1", tag: "规则 DC 10", icon: "die.face.4") { try scene.chooseBoss(1, rolls: dice()) }
                choiceCard("playx.prefab.boss.2", tag: "心流 DC 11", icon: "heart") { try scene.chooseBoss(2, rolls: dice()) }
                choiceCard("playx.prefab.boss.3", tag: "念头 · 午后", icon: "sun.max") { try scene.chooseBoss(3, rolls: dice()) }
            } else {
                Text("playx.prefab.phone.privacy")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text2)
                photoChoiceCard("phone", label: "playx.prefab.phone.photo", tag: "屏幕切片 · 拍照")
            }
        case .flow:
            endingSummaryCard
            if model.record?.story.synced == true {
                CYStatusChip("playx.prefab.synced", tone: .success, systemImage: "checkmark.seal")
            } else {
                CYPillButton("playx.prefab.sync") { confirmSync = true }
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
        let identityTitle = Self.endingShareTitles[idx]
        let identityQuote = Self.endingShareQuotes[idx]
        let playerName = scene.story.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let displayName = playerName.isEmpty ? "匿名行者" : playerName
        let sharePayload = "《预制人生》身份归档 · \(identityTitle)\n\(displayName)\(scene.story.job.isEmpty ? "" : " · \(scene.story.job)")\n\(identityQuote)"

        return VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(spacing: CYDS.Space.x2) {
                Image(systemName: "person.text.rectangle.fill")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                    .accessibilityHidden(true)
                Text(verbatim: "身份档案 · \(displayName)")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                Spacer(minLength: 0)
                if !scene.story.job.isEmpty {
                    Text(verbatim: scene.story.job)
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
                    Text(verbatim: "分享身份称号「\(identityTitle)」")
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

    private func endingGuideRow(index: Int, isCurrent: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            HStack {
                Text(LocalizedStringKey("playx.prefab.ending." + String(index) + ".title"))
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                if isCurrent {
                    Text(verbatim: "当前倾向")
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

    private func darkField(_ key: LocalizedStringKey, text: Binding<String>) -> some View {
        TextField(key, text: text)
            .cyText(.body)
            .foregroundStyle(CYDS.Tone.text)
            .padding(CYDS.Space.x3)
            .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
    }

    private func choiceCard(_ key: String, tag: String, icon: String, action: @escaping () throws -> Void) -> some View {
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
                Text(verbatim: tag)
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

    private func photoChoiceCard(_ key: String, label: String, tag: String) -> some View {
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
                Text(verbatim: tag)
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
