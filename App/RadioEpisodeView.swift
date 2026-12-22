import AVKit
import SwiftUI
import CheinDesign

@MainActor struct RadioEpisodeView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("local.radio.1.0.0") private var bookmark = Data()
    @State private var run = RadioRun()
    @State private var edition: RadioEdition?
    @State private var failed = false
    @State private var directing = false
    @State private var reset = false
    @State private var question = ""
    @State private var damaged = false
    @State private var studio = false
    private static let reviewID = UUID(uuidString: "C12A41B6-206D-472F-ACBE-51BA39025117")!

    private func note(_ action: PlayReviewEvent.Action, scene: Int) {
        guard (1...9).contains(scene) else { return }
        var bytes = Self.reviewID.uuid
        bytes.15 = UInt8(scene)
        PlayReviewEvent.note(storyID: Self.reviewID, version: 1, sceneID: UUID(uuid: bytes), action: action)
    }

    var body: some View {
        NavigationStack {
            Group {
                if let edition {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            if run.scene == 0 { opening }
                            else if let station = edition.stations[run.scene] {
                                chapter(edition, station)
                            }
                        }
                        .frame(maxWidth: 600, alignment: .leading)
                        .padding(22)
                    }
                    .id([run.scene, run.resolved ? 1 : 0])
                } else if failed {
                    ContentUnavailableView("母带校验失败", systemImage: "waveform.slash", description: Text("请检查城瘾是否已更新。原存档会保留。"))
                } else {
                    ProgressView("装入母带").accessibilityIdentifier("radio.loading")
                }
            }
            .lineSpacing(4)
            .background(Color(red: 0.04, green: 0.105, blue: 0.11).ignoresSafeArea()) // native-ok: fixed scene palette of the game art (city-play port)
            .navigationTitle("零点以前的回声")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { if run.ending == nil { note(.exit, scene: run.scene) }; dismiss() }.accessibilityIdentifier("radio.close")
                }
                if CityPlaySwitch.admits(.localStudio), failed || (run.scene > 0 && run.epilogue == nil) {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { studio = true } label: {
                            Label("创作与试玩", systemImage: "square.and.pencil")
                        }
                        .accessibilityIdentifier("radio.studio")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if run.scene > 0 {
                        Button("重来") { reset = true }.accessibilityIdentifier("radio.reset")
                    }
                }
            }
            .confirmationDialog("清除这台设备的本剧进度？", isPresented: $reset, titleVisibility: .visible) {
                Button("清除并重来", role: .destructive) {
                    note(.replay, scene: run.scene)
                    directing = false
                    question = ""
                    run = RadioRun()
                    bookmark = Data()
                }.accessibilityIdentifier("radio.erase")
            }
        }
        .sheet(isPresented: $studio) {
            if CityPlaySwitch.admits(.localStudio) {
                LocalStoryStudioView { story, version, scene in
                    PlayReviewView(storyID: story, version: version, sceneID: scene)
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(Color(red: 1, green: 0.79, blue: 0.49)) // native-ok: fixed scene palette of the game art (city-play port)
        .task {
            do {
                let loaded = try await Task.detached(priority: .userInitiated) { try RadioEdition.load() }.value
                guard !Task.isCancelled else { return }
                if !bookmark.isEmpty {
                    if let saved = try? JSONDecoder().decode(RadioRun.self, from: bookmark), saved.isValid { run = saved }
                    else { damaged = true }
                }
                edition = loaded
            } catch { failed = true }
        }
        .onChange(of: run) { old, state in
            if old.scene != state.scene { note(.visit, scene: state.scene) }
            if old.scene == state.scene && !old.resolved && state.resolved {
                note(.solve, scene: state.scene)
                if state.ending != nil { note(.finish, scene: state.scene) }
            }
            if state.scene > 0, let data = try? JSONEncoder().encode(state) { bookmark = data }
        }
        .task(id: directing) {
            guard directing else { return }
            let cue = await RadioNarrator.narrate(raining: run.raining, minutes: run.minutes, evidenceCount: 1, question: question)
            guard !Task.isCancelled, directing, run.scene == 1 else { return }
            question = ""
            run.advance(with: cue)
            directing = false
        }
    }

    private var opening: some View {
        Group {
            Image(systemName: "radio.fill").font(.system(size: 48)).foregroundStyle(.orange) // native-ok: game glyph sized to its tile, not reading text (city-play port)
            Text("最后一班节目").font(.largeTitle.bold())
            Text("明天一早，旧电台就要拆了。小满说，十七秒的告别被人剪走了。阿禾说，那十七秒从来没播过。")
            Text("你是当晚的值班员。从家里的录像开始，找回这段空白，再决定谁能听见它。")
            if damaged { Text("先前的书签已损坏，请重新开始。") }
            Picker("天气", selection: $run.raining) {
                Text("晴天").tag(false)
                Text("雨天").tag(true)
            }.pickerStyle(.segmented) // default-ok: short two-way choice inside a game/studio panel (city-play port)
            Picker("可用时间", selection: $run.minutes) {
                Text("10 分钟 · 室内").tag(10)
                Text("35 分钟 · 可散步").tag(35)
            }.pickerStyle(.segmented) // default-ok: short two-way choice inside a game/studio panel (city-play port)
            Text("免费中文剧 · 单人 / 同屏 / 附近双机。仅本机记进度，不计分。雨天留在室内，天气由你选择。").font(.footnote)
            primary("装上母带", id: "radio.start") { run.advance() }
            studioTools
        }
    }

    private var studioTools: some View {
        VStack(alignment: .leading, spacing: 12) {
            if CityPlaySwitch.admits(.localStudio) {
                Button("创作与试玩") { studio = true }
                    .buttonStyle(.cheinSecondary).accessibilityIdentifier("radio.studio")
            }
            PlayReviewView(storyID: Self.reviewID, version: 1, sceneID: nil)
        }
    }

    @ViewBuilder private func chapter(_ edition: RadioEdition, _ station: QuestRuntime.Station) -> some View {
        let current = run.scene
        let heading = current < 4 ? "第一章  /  没有播出的节目" : current < 7 ? "第二章  /  校准这座城" : "第三章  /  两个人的频道"
        Text(verbatim: heading).font(.subheadline.bold()).foregroundStyle(.orange)
        ProgressView(value: Double(current > 2 ? current - 1 : current), total: 8)
        if run.resolved {
            Text(verbatim: station.after).font(.title3)
            if let ending = run.epilogue {
                Text(run.ending == .letter ? "私信 · 桥的另一头" : "公播 · 全城静默")
                    .font(.title.bold()).accessibilityIdentifier("radio.ending")
                Text(verbatim: ending)
                RadioSoundEnding(run: run)
                primary("收好母带", id: "radio.finish") { dismiss() }
                studioTools
            } else if directing {
                ProgressView("选择下一段录音")
                Button("使用本地规则继续") {
                    directing = false
                    question = ""
                    run.advance(with: RadioNarrator.fallback(raining: run.raining, minutes: run.minutes, evidenceCount: 1))
                }
            } else {
                if current == 1 {
                    TextField("想问小满什么？可留空", text: $question)
                        .textFieldStyle(.roundedBorder) // default-ok: plain text entry inside a game/studio panel; the kit has no TextFieldStyle (city-play port)
                        .accessibilityIdentifier("radio.question")
                        .onChange(of: question) { _, value in
                            if value.count > 120 { question = String(value.prefix(120)) }
                        }
                    Text("只在本机选线，不保存问题。").font(.footnote)
                }
                primary(current == 1 ? "让电台选一段线索" : "继续", id: "radio.next") {
                    if current == 1 { directing = true } else { run.advance() }
                }
            }
        } else {
            if (2...3).contains(current), let cue = run.cue {
                Text(verbatim: cue.sourceLabel).font(.caption).foregroundStyle(.secondary)
                Text(verbatim: cue.speaker + "  /  " + cue.line).font(.headline)
            }
            if current != 4 && current != 8 { Text(verbatim: station.before).font(.body) }
            switch current {
            case 1:
                RadioTape(url: edition.tape)
                RadioQuestion(text: ["红色发射灯", "录音机的卷盘"], answer: 1, error: "看红灯熄灭以后的两秒。", hints: ["观察最后一帧。","发射灯灭了，圆盘呢？","选录音机的卷盘。"]) { run.solve(1) }
            case 2:
                RadioQuestion(text: ["阿禾", "全城听众"], answer: 0, error: "这句话里只叫了一个人的名字。", hints: ["听开头的称呼。","留雨衣的是谁？","选阿禾。"]) { run.solve(2) }
            case 3:
                RadioQuestion(text: ["断电了", "仍有电"], answer: 1, error: "发射指示灯和录音电源是两件事。", hints: ["对照两次读数。","停播后仍有 12 伏。","选仍有电。"]) { run.solve(3) }
            case 4: RadioWalk(raining: run.raining, brief: run.minutes == 10) { run.solve(4, background: $0) }
            case 5: RadioSpatialGame { _ in run.solve(5) }
            case 6: RadioDial(edition: edition) { run.solve(6) }
            case 7: RadioPartners { run.solve(7, together: $0) }
            case 8: RadioFilterGame { _ in run.solve(8) }
            case 9:
                primary("只播报时，把十七秒留给城里", id: "radio.broadcast") { run.solve(9, choice: .broadcast) }
                primary("停下节目，给阿禾留一封信", id: "radio.letter") { run.solve(9, choice: .letter) }
            default: EmptyView()
            }
        }
    }

    private func primary(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(verbatim: title).bold().frame(maxWidth: .infinity, minHeight: 38) }
            .buttonStyle(.cheinPrimary).foregroundStyle(.black).accessibilityIdentifier(id)
    }
}

struct RadioTape: View {
    let url: URL
    @Environment(\.scenePhase) private var phase
    @State private var player: AVPlayer?
    var body: some View {
        VStack(alignment: .leading) {
            Text("检修录像 · 右上角是回放时钟").font(.footnote).foregroundStyle(.secondary)
            VideoPlayer(player: player).aspectRatio(16 / 9, contentMode: .fit)
                .onAppear { player = AVPlayer(url: url); player?.play() }
                .onDisappear { player?.pause(); player = nil }
                .onChange(of: phase) { _, next in if next != .active { player?.pause() } }
            DisclosureGroup("看录像文字稿") {
                Text("三声报时，画面写着「先桥再雨最后灯」。红色发射灯突然熄灭，卷盘又转了两秒。")
            }
        }
    }
}

private struct RadioQuestion: View {
    let text: [String]
    let answer: Int
    let error: String
    let hints: [String]
    let onSolved: () -> Void
    @State private var wrong = false
    @State private var hint = 0
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(text.indices, id: \.self) { i in
                Button { if i == answer { onSolved() } else { wrong = true } } label: {
                    Text(verbatim: text[i]).frame(maxWidth: .infinity, minHeight: 36)
                }.buttonStyle(.cheinSecondary).accessibilityIdentifier("radio.answer.\(i)")
            }
            if wrong { Text(verbatim: error).accessibilityIdentifier("radio.wrong") }
            if hint > 0 { Text(verbatim: hints[hint - 1]) }
            if hint < hints.count { Button(hint == 0 ? "提示" : "再提示") { hint += 1 }.padding(.vertical, 8) }
        }
    }
}

struct RadioDial: View {
    let edition: RadioEdition
    let onSolved: () -> Void
    @State private var native = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if native {
                RadioQuestion(text: ["3 · 2 · 1", "2 · 3 · 1", "1 · 3 · 2"], answer: 1,
                    error: "刻度和校准表的顺序不匹配。", hints: ["先认符号。","第一路数桥墩。","按顺序选 2、3、1。"], onSolved: onSolved)
            } else {
                ExternalGameSandboxedWebView(entryURL: edition.dial, packageRoot: edition.dial.deletingLastPathComponent(),
                    manifest: edition.manifest, onBridgeMessage: { edition.receive($0, solved: onSolved) },
                    onFailure: { native = true })
                    .frame(height: 254).clipShape(RoundedRectangle(cornerRadius: 14))
                Button("用文字接线") { native = true }.accessibilityIdentifier("radio.textDial")
            }
        }
    }
}

struct RadioPartners: View {
    let done: (Bool) -> Void
    @State private var linked = false
    @State private var tape = false
    @State private var paper = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 附近双机 (RadioDuet) only while CityPlaySwitch is on; off, the screen-share path is the only one.
            if CityPlaySwitch.admits(.nearbyDuet) {
                Picker("合作方式", selection: $linked) {
                    Text("单人或同屏").tag(false)
                    Text("附近双机").tag(true)
                }.pickerStyle(.segmented) // default-ok: short two-way choice inside a game/studio panel (city-play port)
            }
            if linked && CityPlaySwitch.admits(.nearbyDuet) {
                nearbyDuet
            } else {
                Button(tape ? "母带背面 · 23" : "翻看母带") { tape = true }.accessibilityIdentifier("radio.tape")
                Button(paper ? "播出单 · 17" : "展开播出单") { paper = true }.accessibilityIdentifier("radio.paper")
                if tape && paper {
                    RadioQuestion(text: ["17 时 23 分", "23 时 17 分"], answer: 1, error: "小时记在母带，分钟记在播出单。",
                        hints: ["先分清两份记录。","母带给出小时。","选 23 时 17 分。"]) { done(false) }
                }
            }
        }.buttonStyle(.cheinSecondary)
    }

    /// `RadioDuet` exists only in Debug (CityPlaySwitch); Release has an empty view here and never reaches it.
    @ViewBuilder private var nearbyDuet: some View {
        #if DEBUG
        RadioDuet { done(true) }
        #endif
    }
}
