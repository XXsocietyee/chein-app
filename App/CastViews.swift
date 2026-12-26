import SwiftUI
import UIKit

/// Cast contract (hengyin docs/design/cast-contract-1119.md). Chapter text stays a
/// book-style reading column: no bubbles, no avatars in the text, no 「某某：」 prefix.
private struct QuestifyCastKey: EnvironmentKey { static let defaultValue: CastStoryContext? = nil }
public extension EnvironmentValues {
    /// Nil whenever the theme has no enabled cast; every cast surface then stays hidden.
    var questifyCast: CastStoryContext? {
        get { self[QuestifyCastKey.self] }
        set { self[QuestifyCastKey.self] = newValue }
    }
}

/// Coloured initial, or the author's avatar through the existing gated public-image reader.
@MainActor struct CastAvatar: View {
    let member: CastMember
    var size: CGFloat = 54
    var reader: (any RetainedPublicImageReading)? = nil
    @State private var image: UIImage?
    var body: some View {
        ZStack {
            Circle().fill(CYCastSwatch.color(hex: member.color))
            if let image { Image(uiImage: image).resizable().scaledToFill() }
            else {
                // a11y-dt r3: the circle is a fixed size (28-56 pt), so the initial stops at Large instead of being cut by
                // the circle clip at AX sizes; the avatar is decorative (the name beside it is the label).
                Text(verbatim: member.initial).font(.title3.weight(.semibold)).foregroundStyle(CYDS.Tone.onMedia)
                    .dynamicTypeSize(...DynamicTypeSize.large)
            }
        }
        .frame(width: size, height: size).clipShape(Circle())
        .accessibilityHidden(true)
        .task(id: member.avatarURL) {
            image = nil
            guard let reader, reader.enabled, let raw = member.avatarURL, raw.hasPrefix("https://"), let url = URL(string: raw) else { return }
            if let bytes = try? await reader.image(url: url), let clean = try? RetainedImageSanitizer.sanitize(bytes), !Task.isCancelled {
                image = UIImage(data: clean.jpeg)
            }
        }
    }
}

/// Five ticks filled by trust, in the cast colour only.
struct CastTrustTicks: View {
    let trust: Int
    let color: String
    var body: some View {
        let filled = CastTrust.filledTicks(trust)
        HStack(spacing: 4) {
            ForEach(0..<CastTrust.tickCount, id: \.self) { index in
                Capsule().fill(index < filled ? AnyShapeStyle(CYCastSwatch.color(hex: color)) : AnyShapeStyle(.quaternary))
                    .frame(width: 14, height: 4)
            }
        }
        .cyMotion(.smooth, value: filled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("cast.trust.accessibility \(filled) \(CastTrust.tickCount)"))
    }
}

/// One reading-column paragraph. The speaker name sits in the leading margin, level with the first line.
struct ChapterStoryLineView: View {
    let name: String?
    let text: String
    let margin: CGFloat
    var italic = false
    var onTapName: (() -> Void)? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            Group {
                if let name {
                    if let onTapName {
                        Button(action: onTapName) { marginName(name) }
                            .buttonStyle(.plain)
                            .accessibilityRepresentation { Text(verbatim: name) }
                            .accessibilityIdentifier("cast.marginName")
                    } else { marginName(name) }
                }
            }
            .frame(width: margin, alignment: .leading)
            Text(verbatim: text).italic(italic).cyText(.body).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        // a11y-dt r3: the combined line reads "name, text"; opening the cast card is a named action.
        .accessibilityActions {
            if let name, let onTapName {
                Button(action: onTapName) { Text("cast.card.open \(name)") }
            }
        }
    }
    private func marginName(_ name: String) -> some View {
        Text(verbatim: name).font(.caption).foregroundStyle(.tertiary)
            .lineLimit(3).padding(.trailing, 6)
            .contentShape(Rectangle())
    }
}

/// 「{name}会记住这件事」. Used under a story line and by `CastBranchEchoLabel`.
struct CastRememberedLines: View {
    @Environment(\.locale) private var locale
    let members: [CastMember]
    var identifier = "chapterStory.remembers"
    var body: some View {
        if !members.isEmpty {
            // MP cast-play.js:112, :116-120 + cast-play.wxss:56: one left-aligned sentence, names joined by 、.
            Text("cast.branch.remembers \(LocaleDisplay.list(members.map(\.name), locale: locale))")
                .font(.caption).foregroundStyle(.secondary).opacity(0.84)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier(identifier)
        }
    }
}

/// P4 mount: the decoded `CastBranchEcho` rendered under a station choice.
@MainActor public struct CastBranchEchoLabel: View {
    public let echo: CastBranchEcho
    public let config: CastConfig?
    public init(echo: CastBranchEcho, config: CastConfig?) {
        self.echo = echo
        self.config = config
    }
    public var body: some View {
        CastRememberedLines(members: CastTrustDelta.remembered(echo.trust, config: config), identifier: "cast.branch.echo")
    }
}

/// Plays one line's voice. Hidden when nothing is configured or the server says TTS is unavailable.
@MainActor struct CastVoiceButton: View {
    let line: ChapterStoryLine
    let member: CastMember?
    let chapterID: Int
    var cast: CastCoordinator? = nil
    let mediaScope: UUID
    let makeAudio: (@MainActor () -> PlatformAudioPlayback)?
    var compact = false
    @State private var audio: PlatformAudioPlayback?
    @State private var unavailable = false
    @State private var loading = false
    /// MP cast-play.js toast copy for a failed voice read or playback; clears itself.
    @State private var failure: String?
    private var recording: String? { line.audioURL.flatMap { $0.hasPrefix("https://") ? $0 : nil } }
    private var possible: Bool {
        guard makeAudio != nil, !unavailable else { return false }
        if recording != nil { return true }
        return line.blockKey != nil && (line.audioURL != nil || member?.hasPresetVoice == true)
    }
    var body: some View {
        if possible {
            Button { Task { await play() } } label: {
                if compact {
                    Label("cast.voice.play", systemImage: audio?.state == .playing ? "pause.fill" : "play.fill")
                        .labelStyle(.iconOnly)
                        .font(.caption)
                        .cyIconSwap(value: audio?.state == .playing)
                } else {
                    Label(audio?.state == .playing ? "cast.voice.pause" : "cast.voice.play",
                          systemImage: audio?.state == .playing ? "pause.fill" : "play.fill")
                        .cyIconSwap(value: audio?.state == .playing)
                        .cyTextSwap(value: audio?.state == .playing)
                }
            }
            .modifier(CastVoiceButtonStyle(compact: compact))
            .foregroundStyle(compact ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.tint))
            .cyShimmer(active: loading)
            .cyHaptic(.selection, trigger: audio?.state == .playing)
            .disabled(loading)
            .accessibilityLabel(Text("cast.voice.play"))
            .accessibilityIdentifier(compact ? "cast.voice.inline" : "cast.voice.card")
            .onDisappear { audio?.dispose(); audio = nil }
            .onChange(of: audio?.state) { _, state in
                if state == .failed { failure = appLocalized("cast.voice.playFailed", locale: .current) }
            }
            if let failure {
                Text(verbatim: failure).font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("cast.voice.failure")
                    .task(id: failure) {
                        try? await Task.sleep(nanoseconds: 2_500_000_000)
                        if self.failure == failure { self.failure = nil }
                    }
            }
        }
    }
    private func play() async {
        if let audio, audio.state == .playing || audio.state == .paused { audio.toggle(); return }
        loading = true
        defer { loading = false }
        failure = nil
        var url = recording
        if url == nil, let key = line.blockKey, let cast {
            switch await cast.voice(chapterID: chapterID, blockKey: key) {
            case .url(let value): url = value
            case .hidden: unavailable = true; return
            case .failed(let message): failure = message; AccessibilityNotification.Announcement(message).post(); return
            case .offline:
                let message = appLocalized("cast.voice.offline", locale: .current)
                failure = message; AccessibilityNotification.Announcement(message).post(); return
            }
        }
        guard let url, let source = URL(string: url), let makeAudio else { unavailable = true; return }
        let player = audio ?? makeAudio()
        audio = player
        player.select(PlatformMediaSource(url: source, scope: mediaScope))
        guard player.state != .gated else { unavailable = true; return }
        player.approveSelectedMedia(); player.toggle()
    }
}

/// E4 character card: a medium sheet, system form.
@MainActor struct CastCharacterCard: View {
    let member: CastMember
    let trust: Int
    let reachedChapters: Set<Int>
    let line: ChapterStoryLine?
    let chapterID: Int
    var cast: CastCoordinator? = nil
    let mediaScope: UUID
    let makeAudio: (@MainActor () -> PlatformAudioPlayback)?
    var imageReader: (any RetainedPublicImageReading)? = nil
    @Environment(\.cyThemeLook) private var themeLook
    var body: some View {
        let known = member.knownClues(reachedChapters: reachedChapters)
        let remaining = member.remainingClueCount(reachedChapters: reachedChapters)
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 14) {
                        CastAvatar(member: member, size: 56, reader: imageReader)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(verbatim: member.name).font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
                            if let identity = member.identity { Text(verbatim: identity).font(.subheadline).foregroundStyle(.secondary) }
                        }
                    }
                    if let line {
                        CastVoiceButton(line: line, member: member, chapterID: chapterID, cast: cast,
                                        mediaScope: mediaScope, makeAudio: makeAudio)
                    }
                }
                // MP cast-play.js:151: 「{name}对你」.
                Section {
                    CastTrustTicks(trust: trust, color: member.color)
                } header: {
                    Text("cast.card.trustFor \(member.name)")
                }
                // MP cast-play.wxml:41: 你知道的 only renders when there are open or locked clues.
                if !known.isEmpty || remaining > 0 {
                Section("cast.card.clues") {
                    ForEach(Array(known.enumerated()), id: \.offset) { _, clue in
                        // MP cast-play.wxml:43 `.cy-story-hand`: clues take the route's story font.
                        Text(verbatim: clue.text).font(CYStoryFont.font(storyFont: themeLook?.storyFont, hand: false))
                    }
                    if remaining > 0 {
                        Text("cast.card.locked \(remaining)").font(.footnote).foregroundStyle(.secondary)
                            .cyNumericRoll(Double(remaining))
                    }
                }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle(Text(verbatim: member.name))
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("cast.card")
    }
}

/// Spec C start step: one question per screen.
@MainActor struct CastStartView: View {
    let config: CastConfig
    var suggestedName = ""
    let finish: (_ name: String, _ identityKey: String?) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var name = ""
    @State private var askingIdentity = false
    @State private var identityKey: String?
    @FocusState private var nameFocused: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            Spacer()
            if askingIdentity || !config.playerName {
                identityStep
                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
            } else {
                nameStep
                    .transition(.cyBlurSwap(distance: CYMotion.Distance.micro, reduceMotion: reduceMotion))
            }
            Spacer()
        }
        .padding(28)
        .frame(maxWidth: 560).frame(maxWidth: .infinity, maxHeight: .infinity)
        // Liquid Dark: black canvas with one ambient glow under the one-question step.
        .cyLiquidCanvas()
        .environment(\.colorScheme, .dark)
        .cyMotion(.smooth, value: askingIdentity)
        .onAppear { if name.isEmpty { name = suggestedName } }
        .accessibilityIdentifier("cast.start")
    }
    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("cast.start.nameQuestion").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            // MP cast-play.wxml:7: placeholder 「你」.
            TextField("cast.player.you", text: $name)
                .font(.title2.weight(.medium)).textInputAutocapitalization(.never).autocorrectionDisabled()
                .submitLabel(.go).focused($nameFocused).onSubmit(advance)
                .onChange(of: name) { _, next in if next.count > 12 { name = String(next.prefix(12)) } }
                .accessibilityIdentifier("cast.start.name")
            Divider()
            // MP cast-play.wxml:16: 「下一步」 when an identity step follows, else 「出发」.
            stepPrimary(LocalizedStringKey(config.asksIdentity ? "cast.start.next" : "cast.start.go"), identifier: "cast.start.go", action: advance)
        }
    }
    private var identityStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("cast.start.identityQuestion").cyText(.pageTitle).accessibilityAddTraits(.isHeader)
            ForEach(config.identities) { identity in
                // MP cast-play.js:394-397: tapping the picked card again clears it.
                Button { identityKey = identityKey == identity.key ? nil : identity.key } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: identity.title).font(.headline)
                        if let sub = identity.sub { Text(verbatim: sub).font(.subheadline).foregroundStyle(.secondary) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // G11 §6.7: a theme play card without an outline; the picked card carries a checkmark.
                    .overlay(alignment: .topTrailing) {
                        if identityKey == identity.key {
                            Image(systemName: "checkmark.circle.fill")
                                .cySuccessBounce(trigger: identityKey == identity.key)
                                .accessibilityHidden(true)
                        }
                    }
                    .cyCard()
                }
                .buttonStyle(.cyPressable)
                .cyMotion(.snappy, value: identityKey)
                .accessibilityAddTraits(identityKey == identity.key ? .isSelected : [])
                .accessibilityIdentifier("cast.start.identity." + identity.key)
            }
            // MP cast-play.js:399-404: the identity is optional; 出发 works with nothing picked.
            stepPrimary("cast.start.go", identifier: "cast.start.confirmIdentity") {
                CYHaptic.primaryPress()
                finish(name, identityKey)
            }
        }
        .cyHaptic(.selection, trigger: identityKey)
    }
    /// Each step's one white primary (v3 §5): the name and identity steps never show together.
    private func stepPrimary(_ title: LocalizedStringKey, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).frame(maxWidth: .infinity) }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier(identifier)
    }
    private func advance() {
        if config.asksIdentity { askingIdentity = true; nameFocused = false }
        else { finish(name, nil) }
    }
}

/// E1 登场人物 playbill.
@MainActor struct CastPlaybillView: View {
    let config: CastConfig
    let profile: CastPlayerProfile?
    var routeName: String? = nil
    /// Opened again from the 人物表 menu: the button reads 「收起」 (MP cast-play.wxml:27).
    var reopened = false
    let start: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let routeName { Text(verbatim: routeName).font(.footnote).foregroundStyle(.secondary) }
                // Opened from a 人物表 row, the page is headed with the words of that row.
                Text(LocalizedStringKey(reopened ? "playTools.cast" : "cast.playbill.title")).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(config.cast) { member in row(name: member.name, identity: member.identity) }
                    Divider()
                    playerRow
                }.padding(.top, 8)
                Button(action: start) { Text(LocalizedStringKey(reopened ? "cast.playbill.close" : "cast.playbill.start")).frame(maxWidth: .infinity) }
                    .buttonStyle(.cy(.primary)).padding(.top, 12)
                    .accessibilityIdentifier("cast.playbill.start")
            }
            .padding(28).frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .accessibilityIdentifier("cast.playbill")
    }
    @ViewBuilder private var playerRow: some View {
        let identity = profile?.resolvedIdentityTitle(in: config)
        if let name = profile?.name { row(name: name, identity: identity) }
        else { row(Text("cast.player.you"), identity: identity) }
    }
    private func row(name: String, identity: String?) -> some View { row(Text(verbatim: name), identity: identity) }
    /// At the accessibility sizes the identity goes under the name, without the dotted leader.
    private func row(_ name: Text, identity: String?) -> some View {
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 6))
        return layout {
            name.font(.body.weight(.semibold))
            if !stacked { leader }
            if let identity { Text(verbatim: identity).foregroundStyle(.secondary).multilineTextAlignment(stacked ? .leading : .trailing) }
        }
        .accessibilityElement(children: .combine)
    }
    private var leader: some View {
        Line().stroke(style: StrokeStyle(lineWidth: 1, dash: [1, 4])).foregroundStyle(.tertiary)
            .frame(minWidth: 16, maxWidth: .infinity, minHeight: 1, maxHeight: 1).accessibilityHidden(true)
    }
    private struct Line: Shape {
        func path(in rect: CGRect) -> Path { Path { $0.move(to: CGPoint(x: 0, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) } }
    }
}

/// P2 mount: naming, then the playbill, before chapter 1. Hidden by the caller when this returns nil.
@MainActor public struct CastOpeningFlow: View {
    public enum Step: String, Identifiable, Equatable {
        case start, playbill
        public var id: String { rawValue }
    }
    /// Shown only at the start of an active run that has not finished a station.
    public static func step(config: CastConfig, profile: CastPlayerProfile?, anyStationDone: Bool, playbillSeen: Bool) -> Step? {
        guard !anyStationDone else { return nil }
        if config.needsStartStep(profile: profile) { return .start }
        if !config.cast.isEmpty, !playbillSeen { return .playbill }
        return nil
    }
    public let config: CastConfig
    public var profile: CastPlayerProfile?
    public var routeName: String?
    public var suggestedName = ""
    public let save: (_ name: String, _ identityKey: String?) -> Void
    public let finish: () -> Void
    @State private var showingPlaybill: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public init(config: CastConfig, profile: CastPlayerProfile?, routeName: String? = nil, suggestedName: String = "",
                initial: Step = .start, save: @escaping (_ name: String, _ identityKey: String?) -> Void, finish: @escaping () -> Void) {
        self.config = config
        self.profile = profile
        self.routeName = routeName
        self.suggestedName = suggestedName
        self.save = save
        self.finish = finish
        _showingPlaybill = State(initialValue: initial == .playbill)
    }
    public var body: some View {
        Group {
            if showingPlaybill || !config.playerName && !config.asksIdentity {
                CastPlaybillView(config: config, profile: profile, routeName: routeName, start: finish)
                    .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            } else {
                CastStartView(config: config, suggestedName: suggestedName) { name, identityKey in
                    save(name, identityKey)
                    if config.cast.isEmpty { finish() } else { showingPlaybill = true }
                }
                .transition(.cyBlurSwap(distance: 0, reduceMotion: reduceMotion))
            }
        }
        .cyMotion(.smooth, value: showingPlaybill)
    }
}

/// P2 mount: the ⋯ menu item that reopens 「人物表」.
public struct CastRosterButton: View {
    public let open: () -> Void
    public init(open: @escaping () -> Void) { self.open = open }
    public var body: some View {
        Menu {
            Button("cast.playbill.menu", systemImage: "person.2", action: open)
                .accessibilityIdentifier("cast.playbill.reopen")
        } label: {
            Label("cast.menu.more", systemImage: "ellipsis.circle")
        }
        .accessibilityIdentifier("cast.menu")
    }
}

/// P3 mount: route detail 「人物」 row. Empty cast draws nothing.
public struct TopicCastRow: View {
    public let config: CastConfig
    /// 72 pt column at the default size, wider with Dynamic Type so names are not cut short at AX sizes (the rail scrolls).
    @ScaledMetric(relativeTo: .footnote) private var columnWidth: CGFloat = 72
    public init(config: CastConfig) { self.config = config }
    public var body: some View {
        if !config.cast.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("topic.cast").font(.headline)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(config.cast) { member in
                            VStack(spacing: 6) {
                                CastAvatar(member: member, size: 54)
                                Text(verbatim: member.name).font(.footnote.weight(.semibold)).lineLimit(1)
                                if let lead = member.identityLead {
                                    Text(verbatim: lead).font(.caption).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.center)
                                }
                            }
                            .frame(width: columnWidth)
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .accessibilityIdentifier("topic.cast")
        }
    }
}

/// P2 mount: completion 「他们怎么看你」.
public struct CastEndingSection: View {
    public let config: CastConfig
    public let result: CastEndingResult
    public init(config: CastConfig, result: CastEndingResult) {
        self.config = config
        self.result = result
    }
    public var body: some View {
        let rows = result.rows(config)
        let owner = result.owner(config)
        let count = result.endingCount ?? 0
        // MP cast-play.js:183-187: the block shows with rows or a foot; the count foot shows even without an owner.
        if !rows.isEmpty || count > 1 || owner != nil {
            Section("cast.ending.title") {
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 8) {
                        if let line = row.line { ChapterStoryLineView(name: row.member.name, text: line, margin: 52) }
                        else { ChapterStoryLineView(name: row.member.name, text: "", margin: 52) }
                        CastTrustTicks(trust: row.trust, color: row.member.color).padding(.leading, 52)
                    }
                    .padding(.vertical, 4)
                }
                if owner != nil || count > 1 {
                    Group {
                        if let owner, count > 1 {
                            Text("cast.ending.footer \(count) \(owner.name)").monospacedDigit()
                        } else if let owner {
                            Text("cast.ending.owner \(owner.name)")
                        } else {
                            Text("cast.ending.count \(count)").monospacedDigit()
                        }
                    }
                    .font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .accessibilityIdentifier("cast.ending")
        }
    }
}

/// Text link inline, secondary on the card (G11: the one 52 pt button).
private struct CastVoiceButtonStyle: ViewModifier {
    let compact: Bool
    func body(content: Content) -> some View {
        if compact { content.buttonStyle(.cy(.text, fullWidth: false)) } else { content.buttonStyle(.cy(.secondary, fullWidth: false)) }
    }
}
