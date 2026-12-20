import SwiftUI
#if DEBUG
import AVFoundation
#endif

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
            RadioSoundControl(sound: .ambience(ambient)).id(ambient.rawValue)
            Button("选用「\(ambient.rawValue)」", action: done).accessibilityIdentifier("studio.field.continue")
        case "beacon": RadioSpatialGame(studioPrompt: scene.prompt, onSolved: done).id(scene.prompt)
        case "filter": RadioFilterGame(studio: true, onSolved: done)
        case "duet": StudioFieldPartners(challenge: .init(prompt: scene.prompt), done: done).id(scene.prompt)
        case "walk":
            Toggle("下雨或不便出门", isOn: $raining)
            RadioWalk(raining: raining, brief: false, studio: true) { _ in done() }
        case "dial": StudioFieldDial(done: done).id(scene.prompt)
        case "tape": StudioFieldTape(prompt: scene.prompt, done: done).id(scene.prompt)
        default: Text("当前版本不支持这项互动。")
        }
    }

}

@MainActor struct StudioDirectionView: View {
    let person: String
    let evidence: String
    let recommending: Bool
    var done: (() -> Void)? = nil
    #if DEBUG
    @Environment(\.studioDirector) private var visit
    @Environment(\.scenePhase) private var phase
    @State private var settings = StudioDirector.Settings()
    @State private var preference = StudioDirector.Preference.adaptive
    @State private var priorGuideFocus: RadioNarrator.Branch?
    @State private var voice = AIVoiceOut()
    @StateObject private var speech = StudioDirectorSpeech()
    @State private var confirmSpeech = false
    @State private var question = ""
    @State private var advice: StudioDirector.Advice?
    @State private var request: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let advice {
                Text(verbatim: advice.source).font(.caption)
                Text(verbatim: advice.text).textSelection(.enabled)
                if let done {
                    Button("收下这条线索", action: done).accessibilityIdentifier("studio.field.continue")
                }
                Button(voice.speakingID == nil ? "朗读这段话" : "停止朗读") {
                    voice.toggle(id: "studio.director", text: advice.text)
                }.accessibilityIdentifier("studio.director.voice")
                Button(recommending ? "重新推荐" : "换个角度") { clear() }
            } else if request != nil {
                ProgressView("正在本机选线")
                Button("直接看预写建议") { request = nil; present(nil) }
            } else {
                StudioWeatherSuggestion(raining: $settings.raining)
                Toggle("雨天", isOn: $settings.raining)
                Toggle("只有十分钟", isOn: $settings.brief)
                Picker("叙事角色", selection: $settings.role) {
                    ForEach(StudioDirector.Role.allCases, id: \.self) { role in
                        Text(verbatim: role.rawValue).tag(role)
                    }
                }.pickerStyle(.segmented)
                if settings.role == .guide, recommending, let priorGuideFocus {
                    Picker(priorGuideFocus == .voice ? "上回建议人物线" : "上回建议物证线", selection: $preference) {
                        ForEach(StudioDirector.Preference.allCases, id: \.self) { item in
                            Text(verbatim: item.rawValue).tag(item)
                        }
                    }.disabled(speech.listening)
                }
                if settings.role == .guide && preference == .adaptive {
                    TextField("想追问谁或哪件物证？", text: $question)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .disabled(speech.listening)
                        .onChange(of: question) { _, q in if q.count > 120 { question = String(q.prefix(120)) } }
                    Button(speech.listening ? "停止听写" : "本机语音输入") {
                        if speech.listening { speech.stop() } else { confirmSpeech = true }
                    }
                    .accessibilityIdentifier("studio.director.dictate")
                    .alert("允许本次本机听写？", isPresented: $confirmSpeech) {
                        Button("继续") { speech.start($question) }
                        Button("改用键盘", role: .cancel) {}
                    } message: {
                        Text("授权后每次最多听写 12 秒，识别结果替换输入框文字。仅本机处理，不保存录音，不自动追问。若系统需要授权，请在授权后再次点按。")
                    }
                    if !speech.message.isEmpty { Text(verbatim: speech.message).font(.caption) }
                }
                Button(recommending ? "推荐路线" : "寻找线索") {
                    if settings.role == .guide && preference == .adaptive { request = UUID() } else { present(nil) }
                }
                .disabled(speech.listening)
                .accessibilityIdentifier("studio.director.ask")
            }
        }
        .onAppear {
            if let visit, let previous = visit.memory.wrappedValue, previous.scope == visit.scope,
               previous.scene < visit.scene {
                priorGuideFocus = previous.previous(in: visit.scope, before: visit.scene, as: .guide)
                settings.role = previous.role
                settings.brief = previous.brief
            }
        }
        .task(id: request) {
            guard let stamp = request, phase == .active else { return }
            let cue = await StudioDirector.choose(settings, question: question)
            guard !Task.isCancelled, request == stamp, phase == .active else { return }
            request = nil
            present(cue)
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in
            if speech.listening { speech.stop() }
            if voice.speakingID != nil { voice.stop() }
        }
        .onChange(of: settings.role) { _, _ in speech.cancel(); preference = .adaptive; question = "" }
        .onChange(of: preference) { _, _ in question = "" }
        .onChange(of: phase) { _, state in if state != .active { clear() } }
        .onDisappear { clear() }
    }

    private func present(_ cue: RadioNarrator.Cue?) {
        guard phase == .active else { return }
        question = ""
        let prior = visit.flatMap { context in
            context.memory.wrappedValue?.previous(in: context.scope, before: context.scene, as: settings.role)
        }
        let result = StudioDirector.advice(settings, person: person, evidence: evidence,
                                            recommending: recommending, cue: cue,
                                            previous: settings.role == .guide ? priorGuideFocus : prior,
                                            confirmed: visit?.confirmed, preference: preference)
        advice = result
        if let visit {
            visit.memory.wrappedValue = .init(scope: visit.scope, scene: visit.scene, role: settings.role,
                                              focus: result.focus, brief: settings.brief)
        }
    }

    private func clear() {
        speech.cancel()
        confirmSpeech = false
        request = nil
        question = ""
        advice = nil
        if voice.speakingID != nil { voice.stop() }
    }
    #else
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
    #endif
}
