import SwiftUI

// A story climate is fiction. Only a recent reading the player confirms can inform narration.
enum StudioWeatherChoice {
    static func rain(_ context: WeatherContext?, now: Date) -> Bool? {
        guard let context, context.observedAt <= now, context.isFresh(now: now) else { return nil }
        switch context.source {
        case .story, .daylightOnly: return nil
        case .mapAmbience, .weatherKit, .environment:
            return context.kind == .rain || context.kind == .storm
        }
    }
}

@MainActor private struct StudioWeatherSuggestion: View {
    @ObservedObject private var board = WeatherContextBoard.shared
    @Binding var raining: Bool
    var body: some View {
        if let context = board.current, StudioWeatherChoice.rain(context, now: Date()) != nil {
            let attribution = WeatherKitReader.shared.attribution
            if !context.usesAppleWeather || attribution != nil {
                CYWeatherChip(context: context, attribution: attribution) {
                    guard let wet = StudioWeatherChoice.rain(board.current, now: Date()),
                          board.current == context else { return }
                    raining = wet
                }
                .accessibilityHint("按最近查看的地图天气设置雨天选项")
                .accessibilityIdentifier("studio.weather.useMap")
            }
        }
    }
}

/// The file can choose from reviewed native actions. It cannot supply code, URLs or scores.
@MainActor struct StudioFieldView: View {
    let scene: StudioStory.Scene
    let done: () -> Void
    @State private var edition: RadioEdition?
    @State private var failed = false
    @State private var raining = false
    @State private var ambient = RadioSound.Ambience.wind

    @ViewBuilder var body: some View {
        switch scene.items {
        case "site": StudioSiteView(scene: scene) { done() }
        case "director":
            StudioDirectionView(person: scene.clueA, evidence: scene.clueB, recommending: false, done: done)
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

}

@MainActor struct StudioDirectionView: View {
    let person: String
    let evidence: String
    let recommending: Bool
    var done: (() -> Void)? = nil
    @State private var raining = false
    @State private var brief = false
    @State private var question = ""
    @State private var cue: RadioNarrator.Cue?
    @State private var asking = false
    var body: some View {
        if let cue {
            Text(verbatim: cue.sourceLabel).font(.caption)
            let text = cue.branch == .voice ? person : evidence
            Text(verbatim: recommending ? "推荐路线 · \(text)" : text)
            if let done {
                Button("收下这条线索", action: done).accessibilityIdentifier("studio.field.continue")
            } else {
                Button("重新推荐") { self.cue = nil }
            }
        } else {
            StudioWeatherSuggestion(raining: $raining)
            Toggle("雨天", isOn: $raining)
            Toggle("只有十分钟", isOn: $brief)
            TextField("想追问谁或哪件物证？", text: $question)
                .textFieldStyle(.roundedBorder)
                .onChange(of: question) { _, q in if q.count > 120 { question = String(q.prefix(120)) } }
            Button(recommending ? "推荐路线" : "寻找线索") { asking = true }
                .disabled(asking).accessibilityIdentifier("studio.director.ask")
                .task(id: asking) {
                    guard asking else { return }
                    let value = await RadioNarrator.narrate(raining: raining, minutes: brief ? 10 : 35,
                                                            evidenceCount: 0, question: question,
                                                            direction: .init(person: person, evidence: evidence))
                    guard !Task.isCancelled else { return }
                    question = ""
                    cue = value
                    asking = false
                }
        }
    }
}
