import SwiftUI

private func corridorAuthorText(_ key: String, locale: Locale) -> String {
    String(localized: LocalizedStringResource(String.LocalizationValue(stringLiteral: "corridorAuthor." + key), table: "CorridorVoice", locale: locale))
}

/// r17-L10 #11 editor "沿途语音" (route voice), same contract as the mini program sheet:
/// station or map point, speaker from Cast (or narrator), the line, an existing recording URL, and the
/// radius / dwell / phase under "More". Writes `journeyStory.corridorBeats` through the existing local-save path.
@MainActor struct NativeCorridorBeatsAuthorEntry: View {
    @ObservedObject var model: ProjectEditModel
    @Environment(\.locale) private var locale
    var body: some View {
        if model.fullEdit { NavigationLink(corridorAuthorText("entry", locale: locale)) { NativeCorridorBeatsAuthorView(model: model) } }
    }
}

@MainActor private struct NativeCorridorBeatsAuthorView: View {
    @ObservedObject var model: ProjectEditModel
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var editor: NativeCorridorBeatsAuthorDraft?
    @State private var capture: Capture?
    @State private var notice: String?
    @State private var editToken = UUID()
    @State private var opened = false
    @State private var retired = false
    @State private var more: String?
    private struct Capture { let lease: ProjectEditStarterController.Lease; let bytes: Data; let incarnation: UUID; let revision: Int; let session: ProjectEditSession; let snapshot: ProjectEditSnapshot; let draft: ProjectEditDraft }
    private func text(_ key: String) -> String { corridorAuthorText(key, locale: locale) }
    private var current: Bool {
        guard phase == .active, let capture, model.fullEdit, model.confirmation == nil, model.isCurrentStarterLease(capture.lease) else { return false }
        return capture.incarnation == model.editorIncarnation && capture.revision == model.draftMutationRevision
            && capture.session == model.coordinator.session && capture.snapshot == model.coordinator.snapshot && ProjectEditPendingMaterials.exactData(model.draft) == capture.bytes
    }
    /// Saved stations only (server id), with their coordinates.
    private var stations: [(id: Int, name: String, latitude: String, longitude: String)] {
        guard let capture else { return [] }
        return capture.draft.chapters.flatMap(\.nodes).compactMap { node in
            guard let id = node.localMetadata["id"]?.integer, id > 0 else { return nil }
            return (id, node.name, node.latitude, node.longitude)
        }
    }
    private var speakers: [(id: String, name: String)] {
        let cast = capture?.draft.preserved["castConfig"]?.object?["cast"]?.array ?? []
        return [("", text("narrator"))] + cast.compactMap { row in
            guard let id = row.object?["id"]?.text, let name = row.object?["name"]?.text else { return nil }
            return (id, name)
        }
    }

    var body: some View {
        let token = editToken
        // default-ok: P03 author surface, list style set in nativeAuthorSurface() like NativeStoryWalkingAuthorView
        Form {
            if retired {
                Button(text("return")) { dismiss() }
            } else {
                if let notice { Section { NativeAuthorNotice(text: Text(text(notice))) } }
                if let editor {
                    ForEach(editor.beats) { beat in beatSection(beat, issues: editor.issues(beat), token: token) }
                    Button(text("add")) {
                        let first: (id: Int, latitude: String, longitude: String)? = stations.first.map { s in (id: s.id, latitude: s.latitude, longitude: s.longitude) }
                        mutateAll(token) { draft in draft.add(station: first) }
                    }
                        .disabled(!current || editor.beats.count >= NativeCorridorBeatsAuthorDraft.maxBeats)
                    Section {
                        CYPillButton(verbatim: text("apply")) { apply(token) }.listRowBackground(Color.clear)
                            .disabled(!current || !editor.canApply).accessibilityIdentifier("corridorAuthor.apply")
                    }
                } else if opened {
                    Button(text("return")) { dismiss() }
                }
            }
        }
        .nativeAuthorSurface()
        .navigationTitle(text("title")).navigationBarTitleDisplayMode(.inline)
        .onAppear { open() }
        .onChange(of: current) { _, value in if !value && capture != nil { retire() } }
        .onDisappear { retire() }
        .cyDomainScreen(.topicEditor)
    }

    @ViewBuilder private func beatSection(_ beat: NativeCorridorBeatsAuthorDraft.Beat, issues: [NativeCorridorBeatsAuthorDraft.Issue], token: UUID) -> some View {
        Section {
            ForEach(issues, id: \.self) { issue in
                NativeAuthorNotice(text: Text(text("issue." + issue.rawValue)), tone: .attention)
            }
            Menu(stations.first(where: { $0.id == beat.nodeID })?.name ?? (Double(beat.latitude) != nil ? text("mapPoint") : text("choosePoint"))) {
                ForEach(stations, id: \.id) { s in
                    Button(s.name) { mutate(beat.id, token) { $0.nodeID = s.id; $0.phase = $0.phase ?? .enroute; $0.latitude = s.latitude; $0.longitude = s.longitude } }
                }
            }
            Menu(speakers.first(where: { $0.id == beat.castID })?.name ?? beat.looseSpeaker ?? text("narrator")) {
                ForEach(speakers, id: \.id) { s in Button(s.name) { mutate(beat.id, token) { $0.choose(castID: s.id) } } }
            }
            TextField(text("line"), text: binding(beat.id, \.text), axis: .vertical)
            LabeledContent(text("audio"), value: beat.audioURL.isEmpty ? text("subtitleOnly") : (beat.aiVoice ? text("aiVoice") : text("recorded")))
            if !beat.audioURL.isEmpty { Button(text("removeAudio"), role: .destructive) { mutate(beat.id, token) { $0.audioURL = ""; $0.aiVoice = false } } }
            DisclosureGroup(text("more"), isExpanded: Binding(get: { more == beat.id }, set: { more = $0 ? beat.id : nil })) {
                TextField(text("latitude"), text: binding(beat.id, \.latitude)).keyboardType(.numbersAndPunctuation)
                TextField(text("longitude"), text: binding(beat.id, \.longitude)).keyboardType(.numbersAndPunctuation)
                TextField(text("radius"), text: binding(beat.id, \.radius)).keyboardType(.numberPad)
                TextField(text("dwell"), text: binding(beat.id, \.dwell)).keyboardType(.numberPad)
                if beat.nodeID != nil {
                    Picker(text("phase"), selection: Binding(get: { beat.phase?.canonical ?? .enroute }, set: { value in mutate(beat.id, token) { if $0.phase?.canonical != value { $0.phase = value } } })) {
                        ForEach(NativeCorridorBeatsAuthorDraft.Phase.pickable, id: \.self) { p in Text(text("phase." + p.rawValue)).tag(p) }
                    }
                }
                Button(text("remove"), role: .destructive) { mutateAll(token) { $0.beats.removeAll { $0.id == beat.id } } }
            }
        }.disabled(!current)
    }

    private func binding(_ id: String, _ key: WritableKeyPath<NativeCorridorBeatsAuthorDraft.Beat, String>) -> Binding<String> {
        let token = editToken
        return Binding(get: { editor?.beats.first(where: { $0.id == id })?[keyPath: key] ?? "" },
                       set: { value in mutate(id, token) { beat in
                           if key == \NativeCorridorBeatsAuthorDraft.Beat.text, beat.aiVoice, beat.text != value { beat.audioURL = ""; beat.aiVoice = false }
                           beat[keyPath: key] = value } })
    }
    private func mutate(_ id: String, _ token: UUID, _ update: (inout NativeCorridorBeatsAuthorDraft.Beat) -> Void) {
        guard current, editToken == token, var draft = editor, let index = draft.beats.firstIndex(where: { $0.id == id }) else { return }
        update(&draft.beats[index]); editor = draft; notice = nil; editToken = UUID()
    }
    private func mutateAll(_ token: UUID, _ update: (inout NativeCorridorBeatsAuthorDraft) -> Void) {
        guard current, editToken == token, var draft = editor else { return }
        update(&draft); editor = draft; notice = nil; editToken = UUID()
    }
    private func open() {
        guard !opened, !retired else { return }
        opened = true
        guard phase == .active, capture == nil, model.fullEdit, model.confirmation == nil, let lease = model.captureStarterLease(),
              let bytes = ProjectEditPendingMaterials.exactData(model.draft), let session = model.coordinator.session, let snapshot = model.coordinator.snapshot else { notice = "unavailable"; return }
        do {
            editor = try .init(draft: model.draft)
            capture = .init(lease: lease, bytes: bytes, incarnation: model.editorIncarnation, revision: model.draftMutationRevision, session: session, snapshot: snapshot, draft: model.draft)
        } catch { notice = "unsupported" }
    }
    private func retire() { editToken = UUID(); capture = nil; editor = nil; retired = true; notice = nil }
    private func apply(_ token: UUID) {
        guard current, editToken == token, let capture, let editor else { return }
        do {
            let next = try editor.applying(to: model.draft)
            guard current, editToken == token else { return }
            if ProjectEditPendingMaterials.exactData(next) == capture.bytes { retire(); dismiss(); return }
            guard model.persistLocalChange(next, lease: capture.lease) else { notice = "saveUnconfirmed"; return }
            retire(); dismiss()
        } catch { notice = "invalid" }
    }
}
