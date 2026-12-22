import SwiftUI
import CheinDesign
import CoreLocation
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

    static func suggestion(_ shown: WeatherContext, current: WeatherContext?, active: Bool,
                           status: CLAuthorizationStatus, location: @autoclosure () -> CLLocation?,
                           hasAttribution: Bool, now: Date) -> Bool? {
        guard active, shown == current, let cell = shown.recentWeatherCell(at: now),
              !shown.usesAppleWeather || hasAttribution,
              let rain = rain(shown, now: now),
              status == .authorizedAlways || status == .authorizedWhenInUse,
              let fix = location(), fix.timestamp <= now,
              let raw = RoamCoordinate(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude),
              let device = try? RoamDeviceFix(coordinate: raw, accuracyMeters: fix.horizontalAccuracy,
                                              measuredAt: fix.timestamp, datum: .wgs84),
              let projected = try? RuntimeLocationProjection.gcj02(device, now: now) else { return nil }

        // The server uses GCJ-02. WeatherKit queries the numeric cell centre as WGS-84.
        // Near a boundary require the entire accuracy range to remain inside the relevant grid.
        func inside(_ point: RoamCoordinate) -> Bool {
            let dy = device.accuracyMeters / 110_000
            let limit = abs(point.latitude) + dy
            guard limit < 90 else { return false }
            let dx = dy / cos(limit * .pi / 180)
            for sign in [-1.0, 0.0, 1.0] {
                guard let grid = MapSearchPlayerService.cell(latitude: point.latitude + sign * dy,
                                                             longitude: point.longitude + sign * dx),
                      "\(grid.0):\(grid.1)" == cell else { return false }
            }
            return true
        }
        guard inside(projected.coordinate), !shown.usesAppleWeather || inside(raw) else { return nil }
        return rain
    }
}

@MainActor private struct StudioWeatherSuggestion: View {
    // Only inspect an already authorized cached fix. Never start updates or ask for permission here.
    private static let manager = CLLocationManager()
    @Environment(\.scenePhase) private var phase
    @ObservedObject private var board = WeatherContextBoard.shared
    @Binding var raining: Bool

    private func suggestion(_ context: WeatherContext) -> Bool? {
        StudioWeatherChoice.suggestion(context, current: board.current, active: phase == .active,
                                       status: Self.manager.authorizationStatus,
                                       // Consent gate (#614 / #677): a repeated read stays silent without the agreement.
                                       location: UsageConsentLocationGate.allows ? Self.manager.location : nil,
                                       hasAttribution: WeatherKitReader.shared.attribution != nil, now: Date())
    }

    var body: some View {
        if phase == .active, let context = board.current, context.recentWeatherCell(at: Date()) != nil {
            TimelineView(.periodic(from: .now, by: 5)) { _ in
                if suggestion(context) != nil {
                    CYWeatherChip(context: context, attribution: WeatherKitReader.shared.attribution) {
                        guard let wet = suggestion(context) else { return }
                        raining = wet
                    }
                    .accessibilityHint("按当前位置的近期天气设置雨天选项")
                    .accessibilityIdentifier("studio.weather.useMap")
                }
            }
        }
    }
}

/// A one-shot native game can finish while its parent cannot save or submit.
/// The parent alone advances the scene. A replay always starts a fresh challenge.
struct StudioFieldAttempt {
    let id = UUID()
    private(set) var ended = false

    mutating func consume(_ token: UUID, active: Bool, enabled: Bool) -> Bool {
        guard id == token, !ended else { return false }
        ended = true
        return active && enabled
    }

    mutating func restart(_ token: UUID) {
        guard id == token, ended else { return }
        self = Self()
    }
}

/// The file can choose from reviewed native actions. It cannot supply code, URLs or scores.
@MainActor struct StudioFieldView: View {
    let scene: StudioStory.Scene
    let done: (String) -> Void
    private func acknowledge() { done("field:" + scene.items) }
    private func answer(_ payload: String) { done("field:" + scene.items + ":" + payload) }
    @State private var raining = false
    @State private var ambient = RadioSound.Ambience.wind
    @State private var attempt = StudioFieldAttempt()
    @Environment(\.scenePhase) private var phase
    @Environment(\.isEnabled) private var enabled

    @ViewBuilder var body: some View {
        switch scene.items {
        case "site": StudioSiteView(scene: scene) { acknowledge() }
        case "director":
            StudioDirectionView(person: scene.clueA, evidence: scene.clueB, recommending: false, done: acknowledge)
        case "sound":
            Picker("环境声", selection: $ambient) {
                ForEach(RadioSound.Ambience.allCases, id: \.rawValue) { item in
                    Text(verbatim: item.rawValue).tag(item)
                }
            }.pickerStyle(.segmented) // default-ok: short two-way choice inside a game/studio panel (city-play port)
            RadioSoundControl(sound: .ambience(ambient)).id(ambient.rawValue)
            Button("选用「\(ambient.rawValue)」", action: acknowledge).accessibilityIdentifier("studio.field.continue")
        case "beacon", "filter", "duet", "dial": oneShot
        case "walk":
            Toggle("下雨或不便出门", isOn: $raining).toggleStyle(.chein)
            RadioWalk(raining: raining, brief: false, studio: true) { _ in acknowledge() }
        case "clip":
            // Signed rooms include the equivalent text in the prompt. Local drafts keep it in clueB.
            if !scene.clueB.isEmpty { Text(verbatim: scene.clueB) }
            Button("我已读完线索", action: acknowledge).accessibilityIdentifier("studio.field.continue")
        case "tape": StudioFieldTape(prompt: scene.prompt, done: answer).id(scene.prompt)
        default: Text("当前版本不支持这项互动。")
        }
    }

    private var oneShot: some View {
        let token = attempt.id
        let finish = { (payload: String) in
            if attempt.consume(token, active: phase == .active, enabled: enabled) { answer(payload) }
        }
        return VStack(alignment: .leading, spacing: 12) {
            Group {
                switch scene.items {
                case "beacon": RadioSpatialGame(studioPrompt: scene.prompt, onSolved: finish)
                case "filter": RadioFilterGame(studio: true, onSolved: finish)
                case "duet": StudioFieldPartners(challenge: .init(prompt: scene.prompt), done: finish)
                case "dial": StudioFieldDial(done: finish)
                default: EmptyView()
                }
            }
            .id(token)
            .disabled(attempt.ended)
            if attempt.ended {
                Button("重新挑战") {
                    guard phase == .active, enabled else { return }
                    attempt.restart(token)
                }
                .accessibilityIdentifier("studio.field.restart")
            }
        }
        .onChange(of: scene) { _, _ in attempt = .init() }
        .onDisappear { attempt = .init() }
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
                Toggle("雨天", isOn: $settings.raining).toggleStyle(.chein)
                Toggle("只有十分钟", isOn: $settings.brief).toggleStyle(.chein)
                Picker("叙事角色", selection: $settings.role) {
                    ForEach(StudioDirector.Role.allCases, id: \.self) { role in
                        Text(verbatim: role.rawValue).tag(role)
                    }
                }.pickerStyle(.segmented) // default-ok: short two-way choice inside a game/studio panel (city-play port)
                if settings.role == .guide, recommending, let priorGuideFocus {
                    Picker(priorGuideFocus == .voice ? "上回建议人物线" : "上回建议物证线", selection: $preference) {
                        ForEach(StudioDirector.Preference.allCases, id: \.self) { item in
                            Text(verbatim: item.rawValue).tag(item)
                        }
                    }.disabled(speech.listening)
                }
                if settings.role == .guide && preference == .adaptive {
                    TextField("想追问谁或哪件物证？", text: $question)
                        .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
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
            Toggle("雨天", isOn: $raining).toggleStyle(.chein)
            Toggle("只有十分钟", isOn: $brief).toggleStyle(.chein)
            TextField("想追问谁或哪件物证？", text: $question)
                .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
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
