import CheinDesign
import CheinRoute
import MapKit
import SwiftUI
import UniformTypeIdentifiers

/// A working copy. Only 完成 writes these values back to the chapter.
struct L18ChapterPeople: View {
    @Environment(\.cheinLang) private var lang
    @Binding var chapter: TopicEditorScreen.Chapter
    @Binding var members: [L18StoryMember]
    @Binding var voiceOn: Bool
    @Binding var uploading: String?
    let otherCount: Int
    let stationID: (String) -> Int?
    let report: (CheinCopy) -> Void

    @State private var editing: L18StoryMember?
    @State private var pointTarget: L18StoryBeat?
    @State private var audioTarget: String?
    @State private var importing = false

    private func words(_ zh: String, _ en: String) -> String { CheinCopy(zh: zh, en: en).text(lang) }
    private var ids: [String] { chapter.castIds ?? members.map(\.id) }
    private var stations: [TopicEditorScreen.Stop] { chapter.nodes.filter { stationID($0.id) != nil } }
    private var beats: [L18StoryBeat] { chapter.voices ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            Toggle(words("角色", "Characters"), isOn: Binding(
                get: { chapter.castOn == true }, set: { chapter.castOn = $0 }
            ))
            if chapter.castOn == true {
                ForEach(members) { member in
                    HStack {
                        Button { toggle(member.id) } label: {
                            Image(systemName: ids.contains(member.id) ? "checkmark.circle.fill" : "circle")
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .accessibilityLabel(member.name)
                        .accessibilityAddTraits(ids.contains(member.id) ? .isSelected : [])
                        Button(member.name) { editing = member }
                            .frame(minHeight: CheinHit.minimum)
                            .accessibilityLabel(words("编辑", "Edit ") + member.name)
                    }
                }
                if members.count < L18StoryEditing.maxCast && ids.count < L18StoryEditing.maxPeople {
                    Button {
                        let color = L18StoryEditing.colors.first { color in !members.contains { $0.color == color } }
                        let id = "c_" + UUID().uuidString.prefix(8).lowercased()
                        editing = L18StoryMember(id: id, name: "", identity: "", color: color ?? L18StoryEditing.colors[0])
                    } label: { Label(words("添加角色", "Add character"), systemImage: "plus") }
                    .frame(minHeight: CheinHit.minimum)
                }
            }
            Divider()
            Toggle(words("沿途语音", "Route voices"), isOn: Binding(get: { voiceOn }, set: { on in
                if on && beats.isEmpty { addBeat() } else { voiceOn = on }
            }))
            if voiceOn {
                ForEach(beats) { beat in
                    voiceRow(beat)
                    Divider()
                }
                if beats.count + otherCount < L18StoryEditing.maxVoices {
                    Button(action: addBeat) { Label(words("添加语音", "Add voice"), systemImage: "plus") }
                        .frame(minHeight: CheinHit.minimum)
                }
            }
        }
        .font(.chein(.body))
        .sheet(item: $editing) { member in
            L18MemberEditor(member: member, others: members.filter { $0.id != member.id }) { updated in
                if let i = members.firstIndex(where: { $0.id == updated.id }) {
                    members[i] = updated
                } else if members.count < L18StoryEditing.maxCast && ids.count < L18StoryEditing.maxPeople {
                    chapter.castIds = ids + [updated.id]
                    members.append(updated)
                }
            }
        }
        .sheet(item: $pointTarget) { beat in
            L18VoicePoint(beat: beat) { point in
                // Map overrides the location only. The saved stop still owns this voice.
                update(beat.id) { $0.lat = point.latitude; $0.lng = point.longitude }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: TopicEditorScreen.audioTypes) { result in
            guard let id = audioTarget, let url = try? result.get() else { return }
            uploading = id
            Task { @MainActor in await upload(url, id: id) }
        }
    }

    private func toggle(_ id: String) {
        let next = L18StoryEditing.selecting(id, in: ids)
        if next == ids { report(CheinCopy(zh: "每章最多 6 人", en: "Up to six characters per chapter")) }
        else { chapter.castIds = next }
    }

    private func addBeat() {
        guard let stop = stations.first, let id = stationID(stop.id) else {
            report(CheinCopy(zh: "先给本章加一个地点", en: "Save a stop in this chapter first"))
            return
        }
        guard beats.count + otherCount < L18StoryEditing.maxVoices else {
            report(CheinCopy(zh: "沿途语音最多 32 条", en: "Up to 32 route voices"))
            return
        }
        var beat = L18StoryBeat(id: "b_" + UUID().uuidString.prefix(8).lowercased())
        beat.attach(to: id, latitude: stop.latitude, longitude: stop.longitude)
        chapter.voices = beats + [beat]
        voiceOn = true
    }

    private func update(_ id: String, _ apply: (inout L18StoryBeat) -> Void) {
        guard let i = beats.firstIndex(where: { $0.id == id }) else { return }
        var rows = beats
        apply(&rows[i])
        chapter.voices = rows
    }

    private func voiceRow(_ beat: L18StoryBeat) -> some View {
        let id = beat.id
        return VStack(alignment: .leading, spacing: CheinRadius.s) {
            Picker(words("站点", "Stop"), selection: Binding(get: { beat.nodeId ?? 0 }, set: { value in
                guard let stop = stations.first(where: { stationID($0.id) == value }) else { return }
                update(id) { $0.attach(to: value, latitude: stop.latitude, longitude: stop.longitude) }
            })) {
                if !stations.contains(where: { stationID($0.id) == beat.nodeId }) {
                    Text(words("地图上的点", "Map point")).tag(beat.nodeId ?? 0)
                }
                ForEach(stations) { stop in Text(stop.name).tag(stationID(stop.id) ?? 0) }
            }
            Button { pointTarget = beat } label: {
                Label(words("地图上选点", "Choose on map"), systemImage: "mappin.and.ellipse")
                    .frame(minHeight: CheinHit.minimum)
            }
            Picker(words("说话人", "Speaker"), selection: Binding(get: { beat.castId }, set: { value in
                update(id) { $0.edit(text: $0.text, speakerID: value) }
            })) {
                Text(words("旁白", "Narrator")).tag("")
                ForEach(members) { member in Text(member.name).tag(member.id) }
                if !beat.castId.isEmpty && !members.contains(where: { $0.id == beat.castId }) {
                    Text(beat.speaker).tag(beat.castId)
                }
            }
            TextField(words("台词", "Line"), text: Binding(get: { beat.text }, set: { value in
                update(id) { $0.edit(text: L18TopicWire.clipped(value, utf16: 500), speakerID: $0.castId) }
            }), axis: .vertical)
            .textFieldStyle(.roundedBorder)
            if uploading == id { ProgressView() }
            else {
                Button(beat.audioUrl.isEmpty ? words("上传录音", "Upload recording") : words("更换录音", "Replace recording")) {
                    audioTarget = id
                    importing = true
                }
                .disabled(uploading != nil)
                if !beat.audioUrl.isEmpty {
                    Button(words("移除录音", "Remove recording"), role: .destructive) {
                        update(id) { $0.audioUrl = ""; $0.aiVoice = nil }
                    }
                }
            }
            DisclosureGroup(words("高级", "Advanced")) {
                if beat.nodeId != nil {
                    Picker(words("时机", "Timing"), selection: Binding(get: {
                        ["arrival": "station", "approach": "enroute"][beat.phase ?? ""] ?? beat.phase ?? "enroute"
                    }, set: { value in update(id) { $0.phase = value } })) {
                        Text(words("去这一站的路上", "On the way")).tag("enroute")
                        Text(words("到站时", "On arrival")).tag("station")
                        Text(words("这站完成后", "After completion")).tag("after")
                    }
                }
                if beat.triggerType != "PROGRESS" {
                    Stepper(words("半径 \((beat.radiusM ?? 35).formatted()) 米", "Radius \((beat.radiusM ?? 35).formatted()) m"),
                            value: Binding(get: { beat.radiusM ?? 35 }, set: { value in update(id) { $0.radiusM = value } }), in: 5...1000)
                }
                Stepper(words("停留 \((beat.dwellSec ?? 0).formatted()) 秒", "Dwell \((beat.dwellSec ?? 0).formatted()) s"),
                        onIncrement: { update(id) { $0.dwellSec = ($0.dwellSec ?? 0) + 1 } },
                        onDecrement: { update(id) { $0.dwellSec = max(0, ($0.dwellSec ?? 0) - 1) } })
            }
            Button(words("删除语音", "Delete voice"), role: .destructive) {
                chapter.voices = beats.filter { $0.id != id }
            }.disabled(uploading == id)
        }
        .buttonStyle(.borderless)
    }

    @MainActor private func upload(_ url: URL, id: String) async {
        defer { if uploading == id { uploading = nil } }
        guard let data = CheinData.resolve(L18PublishData.self), let account = data.l18AccountKey else { return }
        let name = url.lastPathComponent
        let bytes = await Task.detached(priority: .userInitiated) { () -> Data? in
            let scope = url.startAccessingSecurityScopedResource()
            defer { if scope { url.stopAccessingSecurityScopedResource() } }
            guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                  L18TopicAudio.refusal(fileName: name, byteCount: size) == nil else { return nil }
            return try? Data(contentsOf: url)
        }.value
        guard let bytes, L18TopicAudio.refusal(fileName: name, byteCount: bytes.count) == nil,
              account == data.l18AccountKey, uploading == id,
              case .uploaded(let path) = await data.l18UploadAudio(bytes, fileName: name),
              account == data.l18AccountKey, uploading == id else {
            report(CheinCopy(zh: "录音上传失败，请重试", en: "Recording upload failed. Try again"))
            return
        }
        update(id) { $0.audioUrl = path; $0.aiVoice = false }
    }
}

private struct L18MemberEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State var member: L18StoryMember
    let others: [L18StoryMember]
    let save: (L18StoryMember) -> Void

    var body: some View {
        let name = member.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let duplicate = others.contains { $0.name.trimmingCharacters(in: .whitespacesAndNewlines) == name }
        return NavigationStack {
            Form {
                TextField(CheinCopy(zh: "名字", en: "Name").text(lang), text: $member.name)
                TextField(CheinCopy(zh: "职业", en: "Occupation").text(lang), text: $member.identity)
                if duplicate { Text(CheinCopy(zh: "角色名字重复", en: "Name already in use").text(lang)).foregroundStyle(CheinColor.warning) }
            }
            .navigationTitle(CheinCopy(zh: "编辑角色", en: "Edit character").text(lang))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(CheinCopy(zh: "退出", en: "Cancel").text(lang)) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L18Copy.done.text(lang)) { member.name = name; save(member); dismiss() }
                        .disabled(duplicate || !(1...8).contains(name.unicodeScalars.count) || member.identity.unicodeScalars.count > 30)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

private struct L18VoicePoint: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var position: MapCameraPosition
    @State private var center: CLLocationCoordinate2D?
    let save: (CLLocationCoordinate2D) -> Void

    init(beat: L18StoryBeat, save: @escaping (CLLocationCoordinate2D) -> Void) {
        self.save = save
        if let lat = beat.lat, let lng = beat.lng, L18TopicPlaces.usable(latitude: lat, longitude: lng) {
            let point = CLLocationCoordinate2D(latitude: lat, longitude: lng)
            _position = State(initialValue: .camera(MapCamera(centerCoordinate: point, distance: 700)))
            _center = State(initialValue: point)
        } else { _position = State(initialValue: .automatic) }
    }

    var body: some View {
        NavigationStack {
            Map(position: $position, interactionModes: [.pan, .zoom]) {}
                .onMapCameraChange(frequency: .onEnd) { context in
                    let next = context.camera.centerCoordinate
                    if position.positionedByUser, L18TopicPlaces.usable(latitude: next.latitude, longitude: next.longitude) {
                        center = next
                    }
                }
                .overlay {
                    Image(systemName: "scope").font(.largeTitle).foregroundStyle(.tint)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
                .navigationTitle(CheinCopy(zh: "地图上选点", en: "Choose on map").text(lang))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(CheinCopy(zh: "取消", en: "Cancel").text(lang)) { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(L18Copy.done.text(lang)) {
                            if let center { save(center); dismiss() }
                        }.disabled(center == nil)
                    }
                }
        }
    }
}
