import SwiftUI

/// Native r2 story flow, S6: pieces of the Books-style reader used by `ChapterStoryView`
/// when `NativeR2Flags.storyFlow` is on. System fonts and semantic colours only.

/// Chapter opener at the top of the scroll (replaces the r1 gate overlay and hero header).
@MainActor struct NR2ChapterOpener: View {
    let number: Int?
    let total: Int?
    let title: String?
    let opening: String?
    /// MP chapter-flip-data.js:62-71 opening stats: 站 / 距离 / 预计, each only when the run has it.
    var stats: [CYStoryStat] = []
    @Environment(\.cyThemeLook) private var look
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // MP utils/chapter-flip-data.js:63 kicker 「第 N 章 / 共 M 章」; the opening chapter (number 0) is 「序章」 (index.js:4863).
            if let number, let total {
                Group {
                    if number == 0 { Text("chapterFlip.prologue") } else { Text("chapterFlip.meta \(number) \(total)") }
                }
                .font(.subheadline).cyStoryMute()
                .monospacedDigit()
            }
            if let title, !title.isEmpty {
                // MP `.lk-title`: the look's display family, weight and tracking (cyber: accent).
                Text(verbatim: title).font(.largeTitle).fontWeight(look?.titleWeight ?? .bold)
                    .cyLookTitle()
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            if let opening, !opening.isEmpty {
                Text(verbatim: opening).font(.body).italic().cyStoryMute()
                    .fixedSize(horizontal: false, vertical: true)
            }
            // MP chapter-flip/index.wxml:30-38 order: kicker → title → desc → stats.
            if !stats.isEmpty {
                // Largest text: the stats that no longer fit side by side stand under each other.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: CYSpacing.lg) { statItems }
                    VStack(alignment: .leading, spacing: CYSpacing.xs) { statItems }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chapterFlip.gate")
    }
    private var statItems: some View {
        ForEach(stats.filter { $0.value != nil }) { stat in
            HStack(alignment: .firstTextBaseline, spacing: CYSpacing.xxs) {
                Text(verbatim: stat.value ?? "").font(.headline).monospacedDigit()
                Text(LocalizedStringKey(stat.key)).font(.caption).cyStoryMute()
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// Narration paragraph: body text, readable line spacing, selectable.
@MainActor struct NR2NarrationText: View {
    let text: String
    /// MP story-font.js: a 「[手写]」 paragraph (the marker itself is never shown).
    var hand = false
    /// The route's `look_json.storyFont`; nil keeps the app body font.
    var storyFont: String? = nil
    var body: some View {
        // G10-looks: the story face sits on the Text. Before, `.cyText(.body)` set its own font closer to the Text, so
        // the route's `storyFont` and the 「[手写]」 face never showed. MP `.chfull__para`: 17 pt, line height 1.95.
        Text(verbatim: text)
            .cyStoryParagraph(hand: hand, storyFont: storyFont)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Role line (MP cast-play.js contract: no bubbles, no avatars in the text). The speaker's name sits small and light in
/// the left margin, level with the first line, and opens the cast card only for a cast member; the card keeps the avatar.
@MainActor struct NR2RoleLineRow: View {
    let name: String?
    let text: String
    let member: CastMember?
    var openCard: (() -> Void)? = nil
    var hand = false
    var storyFont: String? = nil
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Largest text: a 72 pt margin cuts a name, so the name stands above its line.
    private var stacked: Bool { typeSize.isAccessibilitySize }
    var body: some View {
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 0))
        layout {
            Group {
                if let name, !name.isEmpty {
                    if member != nil, let openCard {
                        Button(action: openCard) { marginName(name).contentShape(Rectangle().inset(by: -14)) }
                            .buttonStyle(.plain)
                            .accessibilityRepresentation { Text(verbatim: name) }
                    } else { marginName(name) }
                }
            }
            .frame(width: (name ?? "").isEmpty ? 0 : stacked ? nil : 72, alignment: .leading)
            Text(verbatim: text).cyStoryParagraph(hand: hand, storyFont: storyFont)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityActions {
            if let openCard, member != nil {
                Button("play.nr2.reader.viewRole", action: openCard)
            }
        }
        .contextMenu {
            if let openCard, member != nil {
                Button("play.nr2.reader.viewRole", systemImage: "person.text.rectangle", action: openCard)
            }
        }
    }
    private func marginName(_ name: String) -> some View {
        Text(verbatim: name).font(.caption).foregroundStyle(.secondary).opacity(0.84)
            .lineLimit(stacked ? nil : 2).padding(.trailing, 8)
    }
}

/// Inner voice / voice-over: italic, no card. MP index.wxml:318-321: a glowing dot and the name in the voice's colour.
@MainActor struct NR2VoiceText: View {
    let speaker: String
    let text: String
    var color: Color? = nil
    static func color(for speaker: String) -> Color? { CYStoryVoiceColor.color(for: speaker) }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !speaker.isEmpty {
                HStack(spacing: 6) {
                    if let color {
                        Circle().fill(color).frame(width: 6, height: 6)
                            .shadow(color: color.opacity(0.8), radius: 3)
                            .accessibilityHidden(true)
                    }
                    Text(verbatim: speaker).font(.caption)
                        .foregroundStyle(color.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.secondary))
                }
            }
            Text(verbatim: text).font(.body).italic()
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// End of chapter: closing line, stops done, the next-stage row and one prominent continue.
@MainActor struct NR2ChapterFooter: View {
    let closing: String?
    let done: Int
    let total: Int
    let nextTitle: String?
    /// MP chapter-flip-data.js:46 kicker 「第 N 章完成」 and the chapter title (chapter-flip/index.wxml:17-18); nil hides each.
    var number: Int? = nil
    var title: String? = nil
    /// MP chapter-flip-data.js:51-57: 用时, 本章得分 (scored chapters only) and the chapter reward; nil hides each row.
    var elapsed: String? = nil
    var puzzleScore: Int? = nil
    var reward: String? = nil
    let onContinue: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if number != nil || !(title ?? "").isEmpty {
                HStack(alignment: .center, spacing: 12) {
                    // MP chapter-flip/index.wxml:12 success mark (the r1 end card's seal and check, system size).
                    ZStack {
                        Image(systemName: "seal.fill").font(.title).foregroundStyle(.tint)
                        Image(systemName: "checkmark").font(.footnote.bold()).foregroundStyle(.background)
                    }
                    .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        if let number, number > 0 {
                            Text("chapterFlip.complete \(number)").font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                        }
                        if let title, !title.isEmpty {
                            Text(verbatim: title).font(.title2.bold()).fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("chapterFlip.end.kicker")
            }
            if let closing, !closing.isEmpty {
                Text(verbatim: closing).font(.body).italic().foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("chapterStory.closingLine")
            }
            Divider()
            if let elapsed { LabeledContent("chapterFlip.stat.time") { Text(verbatim: elapsed).monospacedDigit() } }
            if let puzzleScore { LabeledContent("chapterFlip.stat.chapterScore") { Text(verbatim: String(puzzleScore)).monospacedDigit() } }
            // MP chapter-flip-data.js:54 row label 「站」.
            LabeledContent("chapterFlip.stat.stops") {
                Text("play.nr2.route.progressValue \(done) \(total)").monospacedDigit()
            }
            if let reward, !reward.isEmpty {
                LabeledContent("chapterFlip.rewardLabel") { Text(verbatim: reward).multilineTextAlignment(.trailing) }
                    .accessibilityIdentifier("chapterFlip.end.reward")
            }
            if let nextTitle, !nextTitle.isEmpty {
                LabeledContent {
                    Text(verbatim: nextTitle).multilineTextAlignment(.trailing)
                } label: {
                    Label("play.nr2.reader.nextStage", systemImage: "arrow.right.circle")
                }
                .accessibilityIdentifier("play.nr2.reader.nextStage")
            }
            // The button goes back to the route page, where the next chapter is opened; it does not open it itself.
            Button(action: onContinue) {
                Text(nextTitle == nil ? "play.nr2.reader.finish" : "chapterStory.return")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .accessibilityIdentifier("chapterFlip.end.continue")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("chapterFlip.end")
    }
}

/// "Play story audio?" answered with yes, kept per member on this phone (QA1226 D-07). The member is the one the two
/// sound switches use (`PlaySoundSettings`, synced when the reader opens). Without a member it is asked every time.
enum NR2StoryAudioConsent {
    /// The key alone was one answer for everybody on the phone. It is not read any more.
    static let storageKey = "play.nr2.storyAudio.consented"

    static func given(member: String?, defaults: UserDefaults = .standard) -> Bool {
        memberKey(member).map { defaults.bool(forKey: $0) } ?? false
    }

    static func remember(member: String?, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
        guard let key = memberKey(member) else { return }
        defaults.set(true, forKey: key)
    }

    private static func memberKey(_ member: String?) -> String? {
        let key = PlaySoundPreferences.key(storageKey, member: member)
        return key == storageKey ? nil : key
    }
}

/// Podcasts-style mini player pinned to the bottom of the reader.
/// Uses the existing `PlatformAudioPlayback`; skip moves to the next clip of this chapter.
/// P-083: keeps playing in the background (the reader keeps it mounted) and drives Now Playing / remote commands.
/// P-084: playhead line + elapsed time; tapping the bar opens the full player sheet (scrubber, ±15 s, speed).
/// P-085: hosts are pre-approved by the media policy; the listener answers one plain question once
/// ("play story audio?") and later clips start straight away (the per-clip Core approval is given for them).
@MainActor struct NR2MiniAudioPlayer: View {
    let title: String?
    @Environment(\.locale) private var locale
    /// The story (route) title for Now Playing's second line; nil leaves it out.
    var chapterTitle: String? = nil
    /// This chapter's clips in reading order (narration / guide first, then audio blocks).
    let urls: [String]
    /// The clip the reader selected. Nil until the first play.
    let selected: String?
    let scope: UUID
    let makeAudio: (@MainActor () -> PlatformAudioPlayback)?
    /// The reader's guarded selection (identity / presentation checks live there).
    let select: (String) -> Void
    /// Goes up with every clip the player taps (here or in the text): that clip starts, or pauses when it plays.
    let playRequest: Int
    var stateChanged: (PlatformAudioState) -> Void = { _ in }
    /// MP `CLIP_VOLUME`: the chapter music clip drops to 0.3 while story narration speaks (never paused).
    var ducked = false
    @State private var model: PlatformAudioPlayback?
    @State private var review = false
    @State private var showsPlayer = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var source: PlatformMediaSource? {
        guard let selected, let url = URL(string: selected.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        return PlatformMediaSource(url: url, scope: scope)
    }
    private var state: PlatformAudioState { model?.state ?? .gated }
    private struct ClipRequest: Equatable {
        let source: PlatformMediaSource?
        let count: Int
    }
    private var isLoaded: Bool { state == .playing || state == .paused }
    private var nextURL: String? {
        guard !urls.isEmpty else { return nil }
        guard let selected, let index = urls.firstIndex(of: selected) else { return urls.first }
        return urls.indices.contains(index + 1) ? urls[index + 1] : nil
    }
    private var canSkip: Bool { makeAudio != nil && nextURL != nil && !(selected == nil && urls.count < 2) }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(width: 0, height: 0)
                .onChange(of: ducked) { _, now in model?.setVolume(now ? 0.3 : 1) }
                .onChange(of: state) { _, now in if now == .playing { model?.setVolume(ducked ? 0.3 : 1) } }
                .accessibilityHidden(true)
            NR2StoryAudioProgress(isActive: isLoaded)
                .opacity(isLoaded ? 1 : 0)
            HStack(spacing: 12) {
                Button { showsPlayer = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "waveform")
                            .font(.title3)
                            .foregroundStyle(.tint)
                            .symbolEffect(.variableColor.iterative, options: .repeating, isActive: state == .playing && !reduceMotion)
                            .frame(width: 40, height: 40)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            if let title, !title.isEmpty {
                                Text(verbatim: title).font(.subheadline.weight(.semibold)).lineLimit(1)
                            } else {
                                Text("platform.audio.title").font(.subheadline.weight(.semibold)).lineLimit(1)
                            }
                            HStack(spacing: 6) {
                                Text(LocalizedStringKey("platform.audio." + String(describing: state)))
                                    .contentTransition(.opacity)
                                    .accessibilityIdentifier("platform.audio.state")
                                if isLoaded {
                                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                                        Text(verbatim: NR2StoryAudioTime.text(PlatformAudioTransportRegistry.active?.elapsed ?? 0))
                                            .monospacedDigit()
                                    }
                                    .accessibilityHidden(true)
                                }
                            }
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(makeAudio == nil || urls.isEmpty)
                .accessibilityElement(children: .combine)
                .accessibilityHint(Text("play.nr2.reader.player.openHint"))
                .accessibilityIdentifier("play.nr2.reader.audio.open")
                if state == .loading {
                    ProgressView().frame(width: 44, height: 44)
                } else {
                    Button(action: playPause) {
                        Image(systemName: state == .playing ? "pause.fill" : "play.fill")
                            .font(.title2)
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .disabled(makeAudio == nil || urls.isEmpty || state == .disposed || (selected != nil && state == .gated))
                    .accessibilityLabel(Text(state == .playing ? "platform.audio.pause" : "platform.audio.play"))
                    .accessibilityIdentifier("platform.audio.toggle")
                }
                Button(action: skip) {
                    Image(systemName: "forward.fill")
                        .font(.title3)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .disabled(!canSkip)
                .accessibilityLabel(Text("play.nr2.reader.audio.skip"))
                .accessibilityIdentifier("play.nr2.reader.audio.skip")
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .cyGlass(in: Rectangle())
        .cyHaptic(.impactLight, trigger: state == .playing)
        // Liquid Dark: media consent is the full-screen permission prompt (std-refs, ref 1688); the mini player
        // is a bar, so an in-place overlay would be clipped to it.
        .cyRevolutFullScreenPrompt(
            isPresented: $review,
            systemImage: "headphones",
            title: appLocalized("play.nr2.audio.consent.title", locale: locale),
            subtitle: appLocalized("play.nr2.audio.consent.message", locale: locale),
            primaryTitle: appLocalized("play.nr2.audio.consent.allow", locale: locale),
            secondaryTitle: appLocalized("platform.cancel", locale: locale),
            onPrimary: {
                review = false
                NR2StoryAudioConsent.remember(member: PlaySoundSettings.shared.member); model?.approveSelectedMedia(); model?.toggle()
            },
            onSecondary: { review = false }
        )
        .cySheet(isPresented: $showsPlayer) {
            NR2StoryFullAudioPlayer(title: title, state: state, canSkip: canSkip,
                                    togglePlay: playPause, skipClip: skip)
        }
        .onAppear {
            if model == nil { model = makeAudio?() }
            model?.select(source)
        }
        // One handler for the clip and the tap: the clip is selected before it starts.
        .onChange(of: ClipRequest(source: source, count: playRequest)) { old, next in
            if old.source != next.source { review = false; model?.select(next.source) }
            if old.count != next.count, next.source != nil { startOrReview() }
        }
        .onChange(of: scope) { _, _ in review = false; showsPlayer = false; model?.dispose(); model = makeAudio?(); model?.select(source) }
        // P-083: a clip that is playing or paused keeps going in the background (Lock Screen controls it);
        // anything not started yet still drops its question and approval, as before.
        .onChange(of: scenePhase) { _, next in
            guard next != .active else { return }
            review = false
            if !isLoaded { model?.suspend() }
        }
        .onDisappear {
            review = false; showsPlayer = false; model?.dispose(); model = nil
            NR2StoryNowPlaying.shared.clear()
            IslandMediaBridge.stateChanged(.disposed, title: title, toggle: {})
        }
        // Native r2 M4: playing / paused → media island (play / pause there runs the same toggle) and the
        // story-audio Live Activity; ended / failed / disposed removes both. P-083: and Now Playing.
        .onChange(of: state) { old, next in
            IslandMediaBridge.stateChanged(next, title: title) { startOrReview() }
            var remote = NR2StoryNowPlaying.Actions(toggle: { startOrReview() }, next: nil)
            if canSkip { remote.next = { skip() } }
            NR2StoryNowPlaying.shared.update(state: next, title: title, chapter: chapterTitle, actions: remote)
            announce(from: old, to: next)
            stateChanged(next)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("play.nr2.reader.miniPlayer")
    }

    private func playPause() {
        if selected == nil, let first = urls.first {
            select(first)
            return
        }
        startOrReview()
    }
    /// Playing or paused toggles. Otherwise: asked once already → approve this clip and start; first time → ask.
    private func startOrReview() {
        guard let model else { return }
        if model.state == .playing || model.state == .paused { model.toggle(); return }
        guard model.state == .idle || model.state == .ended || model.state == .failed else { return }
        if NR2StoryAudioConsent.given(member: PlaySoundSettings.shared.member) {
            model.approveSelectedMedia(); model.toggle()
        } else {
            review = true
        }
    }
    private func skip() {
        guard let nextURL else { return }
        select(nextURL)
    }
    /// VoiceOver hears failures and the end of a clip (the button label already says play / pause).
    private func announce(from old: PlatformAudioState, to next: PlatformAudioState) {
        guard old != next else { return }
        let key: String.LocalizationValue
        switch next {
        case .failed: key = "platform.audio.failed"
        case .ended: key = "platform.audio.ended"
        default: return
        }
        AccessibilityNotification.Announcement(appLocalized(key, locale: .current)).post()
    }
}
