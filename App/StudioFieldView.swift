import SwiftUI

/// The file can choose from reviewed native actions. It cannot supply code, URLs or scores.
@MainActor struct StudioFieldView: View {
    let scene: StudioStory.Scene
    let done: () -> Void
    @State private var edition: RadioEdition?
    @State private var failed = false
    @State private var raining = false
    @State private var brief = false
    @State private var question = ""
    @State private var cue: RadioNarrator.Cue?
    @State private var asking = false
    @State private var ambient = RadioSound.Ambience.wind

    @ViewBuilder var body: some View {
        switch scene.items {
        case "site": StudioSiteView(scene: scene) { done() }
        case "director": director
        case "sound":
            Picker("环境声", selection: $ambient) {
                ForEach(RadioSound.Ambience.allCases, id: \.rawValue) { item in
                    Text(verbatim: item.rawValue).tag(item)
                }
            }.pickerStyle(.segmented)
            RadioSoundControl(sound: .ending(ambient, .paper, .broadcast)).id(ambient.rawValue)
            complete
        case "beacon": RadioSpatialGame(onSolved: done)
        case "filter": RadioFilterGame(studio: true, onSolved: done)
        case "duet": RadioPartners { _ in done() }
        case "walk":
            Toggle("下雨或不便出门", isOn: $raining)
            RadioWalk(raining: raining, brief: false) { _ in done() }
        case "dial", "tape":
            Group {
                if let edition {
                    if scene.items == "dial" { RadioDial(edition: edition, onSolved: done) }
                    else { RadioTape(url: edition.tape); complete }
                } else if failed {
                    Text("配套资源校验失败，请重新打开或检查更新。")
                } else { ProgressView() }
            }.task {
                do { edition = try await Task.detached { try RadioEdition.load() }.value }
                catch { failed = true }
            }
        default: Text("当前版本不支持这项互动。")
        }
    }

    private var complete: some View {
        Button("收下这条线索", action: done).accessibilityIdentifier("studio.field.continue")
    }

    @ViewBuilder private var director: some View {
        if let cue {
            Text(verbatim: cue.sourceLabel).font(.caption)
            Text(verbatim: cue.branch == .voice ? scene.clueA : scene.clueB)
            complete
        } else {
            Toggle("雨天", isOn: $raining)
            Toggle("只有十分钟", isOn: $brief)
            TextField("想追问谁或哪件物证？", text: $question)
                .textFieldStyle(.roundedBorder)
                .onChange(of: question) { _, q in if q.count > 120 { question = String(q.prefix(120)) } }
            Button("寻找线索") { asking = true }
                .disabled(asking).accessibilityIdentifier("studio.director.ask")
                .task(id: asking) {
                    guard asking else { return }
                    let value = await RadioNarrator.narrate(raining: raining, minutes: brief ? 10 : 35,
                                                            evidenceCount: 0, question: question,
                                                            direction: .init(person: scene.clueA, evidence: scene.clueB))
                    guard !Task.isCancelled else { return }
                    question = ""
                    cue = value
                    asking = false
                }
        }
    }
}
