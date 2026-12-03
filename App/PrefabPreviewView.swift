import SwiftUI

/// Inspect the source narrative state machine locally. No location, camera, microphone,
/// physical challenge, reward, payment, synchronization, or production gameplay occurs.
@MainActor struct PrefabPreviewView: View {
    let store: PrefabPreviewStore
    let identity: PrefabPreviewIdentity
    let sessionRevision: UInt64
    let currentSession: () -> TemplateAuthoringSession?
    @State private var captured: TemplateAuthoringSession?
    @State private var state = PrefabPreviewState()
    @State private var profile = PrefabPreviewProfile()
    @State private var observation = ""
    @State private var message: String?
    @State private var loaded = false
    @State private var signedOut = false
    @State private var prevHP = 10
    @State private var prevLuck = 2
    @State private var prevDreams = 0
    @State private var prevSkills: [String: Int] = ["rule": 2, "window": 2, "heart": 2, "precision": 1]
    @State private var hpDelta = 0
    @State private var luckDelta = 0
    @State private var dreamsDelta = 0
    @State private var skillDeltas: [String: Int] = [:]
    @State private var deltaGeneration = 0
    @State private var stepPulse = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var sceneMeta: PrefabSceneEditorialMeta {
        PrefabSceneEditorialMeta.forScene(state.scene)
    }

    var body: some View {
        Group {
            if signedOut {
                CYSignInRequiredState(identifier: "prefabPreview.signIn", title: Text("templateAuthor.signIn"))
            } else {
                editor
            }
        }
        .task(id: sessionRevision) { load() }
        .onDisappear { save() }
    }

    private var editor: some View {
        ZStack(alignment: .top) {
            CYDS.Tone.bg.ignoresSafeArea()
            LinearGradient(
                colors: [
                    CYDS.Tone.raised.opacity(state.scene.isDream ? 0.26 : 0.16),
                    CYDS.Tone.bg.opacity(0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 200)
            .ignoresSafeArea(edges: .top)
            .allowsHitTesting(false)

            ScrollView {
                VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                    previewHeaderCard
                    PrefabStoryStatHUD(
                        hp: state.hp,
                        luck: state.luck,
                        dreams: state.dreams,
                        skills: state.skills,
                        hpDelta: hpDelta,
                        luckDelta: luckDelta,
                        dreamsDelta: dreamsDelta,
                        skillDeltas: skillDeltas
                    )
                    if state.scene == .register {
                        profileCard
                            .transition(.opacity.combined(with: reduceMotion ? .identity : .offset(y: 8)))
                    }
                    observationsCard
                    actionsCard
                }
                .padding(.horizontal, CYDS.Space.pageX)
                .padding(.top, CYDS.Space.x4)
                .padding(.bottom, CYDS.Space.x8)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .disabled(!canEdit)
        .navigationTitle("templateAuthor.prefab.title")
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav(progressiveBlur: true)
        .themeDomain(.player)
        .sensoryFeedback(.impact(weight: .light), trigger: stepPulse)
        .animation(CYMotion.token(.enter, reduceMotion: reduceMotion), value: state.scene)
    }

    private var previewHeaderCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack(spacing: CYDS.Space.x2) {
                QuestifyStatusBadge(title: "templateAuthor.prefab.badge", systemImage: "book.pages")
                Spacer(minLength: 0)
                Text(verbatim: "\(sceneMeta.chapterIndex) / \(sceneMeta.totalChapters)")
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text3)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, 3)
                    .background(CYDS.Tone.raised, in: Capsule())
                Text(verbatim: sceneMeta.cosmos)
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                    .padding(.horizontal, CYDS.Space.x2)
                    .padding(.vertical, 3)
                    .background(CYDS.Tone.raised, in: Capsule())
            }
            Text(verbatim: sceneMeta.kicker)
                .cyText(.caption)
                .foregroundStyle(CYDS.Tone.text2)
            Text(LocalizedStringKey("templateAuthor.prefab.scene." + state.scene.rawValue))
                .cyText(.pageTitle)
                .foregroundStyle(CYDS.Tone.text)
            Text("templateAuthor.prefab.notice")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("templateAuthor.prefab.profile")
                .cyText(.cardTitle)
                .foregroundStyle(CYDS.Tone.text)
            TemplateAuthoringField("profileName", text: $profile.name)
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            TemplateAuthoringField("profilePlace", text: $profile.place)
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            TemplateAuthoringField("profileDream", text: $profile.dream)
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            Text("templateAuthor.prefab.profileScope")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)
        }
        .padding(CYDS.Space.x4)
        .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous)
                .stroke(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline)
        )
    }

    private var observationsCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            HStack {
                Label("templateAuthor.prefab.observations", systemImage: "text.quote")
                    .cyText(.cardTitle)
                    .foregroundStyle(CYDS.Tone.text)
                Spacer(minLength: 0)
                Text(verbatim: "\(state.observations.count)")
                    .cyText(.caption)
                    .monospacedDigit()
                    .foregroundStyle(CYDS.Tone.text3)
            }
            TextField("templateAuthor.prefab.observation", text: $observation, axis: .vertical)
                .cyText(.body)
                .foregroundStyle(CYDS.Tone.text)
                .lineLimit(2...4)
                .padding(CYDS.Space.x3)
                .background(CYDS.Tone.raised, in: RoundedRectangle(cornerRadius: CYDS.Radius.inner, style: .continuous))
            CYPillButton("templateAuthor.prefab.addObservation", style: .secondary) {
                state.observe(where: state.scene.rawValue, text: observation)
                observation = ""
                save()
            }
            .disabled(observation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            ForEach(Array(state.observations.enumerated()), id: \.offset) { _, row in
                Text(verbatim: row.text)
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.text)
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

    private var actionsCard: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            CYPillButton("templateAuthor.prefab.next") {
                guard canEdit else { return }
                if state.scene == .register { state.applyProfile(profile) }
                state.advance()
                stepPulse &+= 1
                trackDeltas()
                save()
            }
            .disabled(state.scene == .flow)
            .accessibilityIdentifier("templateAuthor.prefab.next")

            CYPillButton("templateAuthor.saveLocal", style: .secondary) { save() }

            if let message {
                Text(LocalizedStringKey(message))
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
            }
        }
    }

    private var canEdit: Bool { loaded && captured != nil && captured == currentSession() }

    private func trackDeltas() {
        let dHP = state.hp - prevHP
        let dLuck = state.luck - prevLuck
        let dDreams = state.dreams - prevDreams
        var dSkills: [String: Int] = [:]
        for (k, v) in state.skills {
            let diff = v - (prevSkills[k] ?? 0)
            if diff != 0 { dSkills[k] = diff }
        }
        prevHP = state.hp
        prevLuck = state.luck
        prevDreams = state.dreams
        prevSkills = state.skills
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

    private func load() {
        state = .init(); profile = .init(); observation = ""; loaded = false; message = nil; captured = currentSession()
        guard let session = captured else { signedOut = true; return }
        signedOut = false
        do {
            state = try store.load(identity: identity, session: session) ?? .init()
            profile = state.profile
            prevHP = state.hp
            prevLuck = state.luck
            prevDreams = state.dreams
            prevSkills = state.skills
            loaded = true
        } catch {
            message = "templateAuthor.storageFailed"
        }
    }

    private func save() {
        guard canEdit, let session = captured else { return }
        do { try store.save(state, identity: identity, session: session); message = "templateAuthor.localSaved" }
        catch { message = "templateAuthor.storageFailed" }
    }
}
