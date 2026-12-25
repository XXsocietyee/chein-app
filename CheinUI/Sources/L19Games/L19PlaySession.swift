import CheinDesign
import SwiftUI

struct L19PlaySession: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            switch model.state {
            case "loading": loading
            case "missing-param":
                L19Mask(message: L19Copy.linkExpired.text(lang), primary: L19Copy.backToEvent.text(lang), primaryAction: { model.back() }, back: { model.back() })
            case "need-pass":
                L19Mask(message: L19Copy.needPass.text(lang), primary: L19Copy.getPass.text(lang), primaryAction: {
                    model.go("topic-pricing")
                }, back: { model.back() })
            case "signed-out":
                L19Mask(message: L19Copy.signedOut.text(lang), primary: L19Copy.signIn.text(lang), primaryAction: {
                    model.go("login")
                }, back: { model.back() })
            case "signup":
                L19Mask(message: L19Copy.notSignedUp.text(lang), primary: L19Copy.goSignUp.text(lang), primaryAction: {
                    model.go("activity-detail")
                }, back: { model.back() })
            case "empty":
                L19Mask(message: L19Copy.routeSettingUp.text(lang), secondary: L19Copy.back.text(lang), secondaryAction: { model.back() }, back: { model.back() })
            case "error": error
            case "intro": intro
            case "flight": flight
            case "gate": gate
            case "leg": leg
            case "hold": hold
            case "journal": journal
            case "story": story
            case "success", "ended":
                if model.livePlay != nil {
                    L19FinishRecordView(ended: model.state == "ended", summary: (model.state == "ended" ? L19Copy.ended : L19Copy.cleared).text(lang))
                } else {
                    finish(ended: model.state == "ended")
                }
            case "free": free
            case "offline": stream
            case "normal": stream
            default: stream
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cheinGround(.content)
        .animation(reduceMotion || model.look.reduceMotion ? nil : CheinMotion.push, value: model.state)
        .task(id: model.state) { await model.holdIfNeeded() }
    }

    private var loading: some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: CheinSpace.cardGap) {
                L19BlockSkeleton(height: CheinSpace.rowHeight * 4)
                L19BlockSkeleton(height: CheinSpace.rowHeight * 2)
            }
            .padding(CheinSpace.side)
            .padding(.top, CheinSpace.rowHeight)
            CheinBackButton { model.back() }
                .padding(CheinSpace.side)
        }
    }

    private var error: some View {
        VStack(alignment: .leading, spacing: 0) {
            L19TopBar(title: L19Copy.nightPlan.text(lang), back: { model.back() })
            L19Empty(
                title: L19Copy.gameFailed.text(lang),
                detail: L19Copy.gameFailedDetail.text(lang),
                actionTitle: L19Copy.reload.text(lang)
            ) {
                model.show("normal")
                model.report(L19Copy.reloaded, haptic: .success)
            }
            CheinButton(L19Copy.backToEvent.text(lang), kind: .secondary) { model.back() }
                .padding(CheinSpace.side)
        }
    }

    private var intro: some View {
        let theme = model.theme
        let first = theme.orderedStops.first
        return ZStack(alignment: .bottom) {
            L19Photo(name: "cover-\(theme.id)")
                .opacity(0.55)
                .ignoresSafeArea()
            L19BottomFade()
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Text(
                    text: "\(L19Copy.beforeAfternoon.text(lang)) · \(theme.city.text(lang))",
                    style: .caption,
                    weight: .semibold,
                    color: CheinColor.textSecondary
                )
                L19Text(text: theme.name.text(lang), style: .largeTitle, weight: .bold)
                L19Text(text: theme.subtitle.text(lang), style: .body, color: CheinColor.textSecondary)
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    L19Stat(value: theme.kilometers, label: L19Copy.kilometers.text(lang))
                    L19Stat(value: "\(theme.minutes)", label: L19Copy.minutes.text(lang))
                    L19Stat(value: "\(theme.orderedStops.count)", label: L19Copy.stopUnit.text(lang))
                    L19Stat(value: "1930", label: L19Copy.year.text(lang))
                }
                L19Text(text: L19Copy.perspectives.text(lang), style: .footnote)
                if let first {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        Image(systemName: "mappin")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            L19Text(text: "\(L19Copy.firstStop.text(lang)) · \(first.name.text(lang))", style: .body, weight: .semibold)
                            L19Text(text: first.address.text(lang), style: .footnote, color: CheinColor.textSecondary)
                        }
                    }
                }
                CheinButton(L19Copy.seeRoute.text(lang), haptic: .light) {
                    model.show("flight")
                    model.report(CheinCopy(zh: "路线在眼前", en: "The route is in front of you"))
                }
                Button {
                    model.sheet = .guide
                    model.pulse()
                } label: {
                    Text(L19Copy.hearCat.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                }
                .buttonStyle(L19Press())
            }
            .padding(CheinSpace.side)
            VStack {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    CheinBackButton { model.back() }
                    L19Text(text: theme.name.text(lang), style: .body, weight: .semibold, align: .center)
                        .layoutPriority(1)
                    Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
                .padding(CheinSpace.side)
                Spacer(minLength: 0)
            }
        }
    }

    private var flight: some View {
        let theme = model.theme
        return ZStack(alignment: .bottom) {
            L19Photo(name: L19Media.map).ignoresSafeArea()
            VStack(spacing: CheinSpace.side) {
                Text("\(theme.orderedStops.count) / \(theme.orderedStops.count) \(L19Copy.gateUnit.text(lang))")
                    .font(.chein(.caption, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(.ultraThinMaterial, in: Capsule())
                    .modifier(L19GlassIn())
                    .padding(.top, CheinSpace.rowHeight)
                Spacer(minLength: 0)
                L19Text(text: L19Copy.mapCredit.text(lang), style: .caption, color: CheinColor.textSecondary, align: .trailing)
                L19Card {
                    L19Text(text: "\(theme.city.text(lang)) · \(L19Copy.walkingRoute.text(lang))", style: .caption, weight: .semibold, color: CheinColor.textSecondary, align: .center)
                    L19Text(text: theme.name.text(lang), style: .title3, weight: .bold, align: .center)
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        L19Stat(value: theme.kilometers, label: L19Copy.kilometers.text(lang))
                        L19Stat(value: "\(theme.minutes)", label: L19Copy.minutes.text(lang))
                        L19Stat(value: "\(theme.orderedStops.count)", label: L19Copy.stopUnit.text(lang))
                        L19Stat(value: "\(max(theme.orderedStops.count - 1, 0))", label: L19Copy.puzzleUnit.text(lang))
                    }
                    ForEach(Array(theme.playable.enumerated()), id: \.offset) { index, chapter in
                        HStack(alignment: .center, spacing: CheinSpace.side) {
                            Text(L19ChapterWords.mark(index, lang: lang))
                                .font(.chein(.caption, weight: .bold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(width: CheinSpace.side * 2, height: CheinSpace.side * 2)
                                .background(CheinColor.secondaryFill, in: Circle())
                            Text(chapter.name.text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .multilineTextAlignment(.leading)
                                .lineLimit(nil)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(theme.stops(in: chapter).count) \(L19Copy.stopUnit.text(lang))")
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textSecondary)
                                .lineLimit(nil)
                        }
                    }
                    CheinButton(L19Copy.enterChapter.text(lang), haptic: .light) {
                        model.chapterIndex = 0
                        model.show("gate")
                        model.report(CheinCopy(zh: "第一章在门口", en: "Chapter one is at the gate"))
                    }
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private var gate: some View {
        let chapter = model.chapter
        return ZStack {
            model.look.previewFill.ignoresSafeArea()
            Button {
                model.show("normal")
                model.report(CheinCopy(zh: "翻开了\(chapter.name.zh)", en: "Opened \(chapter.name.en)"), haptic: .success)
            } label: {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L19Photo(name: "ch-\(chapter.id)")
                        .frame(height: CheinSpace.rowHeight * 4)
                        .clipShape(CheinRadius.continuous(CheinRadius.card))
                    L19Text(text: L19ChapterWords.title(model.chapterIndex, lang: lang, prologue: true), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                    L19Text(text: chapter.name.text(lang), style: .title2, weight: .bold)
                    L19Text(text: chapter.detail.text(lang), style: .footnote, color: CheinColor.textSecondary)
                    L19Text(text: L19Copy.tapChapter.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
                }
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.l))
                .padding(CheinSpace.side)
            }
            .buttonStyle(L19Press())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var leg: some View {
        let theme = model.theme
        let chapter = model.chapter
        let stop = theme.stops(in: chapter).first ?? theme.orderedStops.first
        return ZStack(alignment: .bottom) {
            L19Photo(name: L19Media.map).ignoresSafeArea()
            VStack(spacing: CheinSpace.side) {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    L19Text(text: "\(theme.name.text(lang)) · \(L19ChapterWords.title(model.chapterIndex, lang: lang))", style: .footnote, weight: .semibold)
                        .layoutPriority(1)
                    Text(L19Copy.aboutFive.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Capsule())
                    .modifier(L19GlassIn())
                }
                .padding(.horizontal, CheinSpace.side)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                L19Card(fill: CheinColor.surface) {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        VStack(alignment: .leading, spacing: CheinSpace.side) {
                            L19Text(
                                text: lang == .en
                                    ? "Chapter \(L19ChapterWords.mark(model.chapterIndex, lang: lang)) · \(L19Copy.nextStop.text(lang))"
                                    : "第\(L19ChapterWords.mark(model.chapterIndex, lang: lang))\(L19Copy.chapterNext.text(lang))",
                                style: .caption,
                                weight: .semibold,
                                color: CheinColor.textSecondary
                            )
                            L19Text(text: stop?.name.text(lang) ?? "", style: .title3, weight: .bold)
                        }
                        VStack(alignment: .trailing, spacing: CheinSpace.side) {
                            L19Text(text: L19Copy.walkFive.text(lang), style: .title3, weight: .bold, align: .trailing)
                            L19Text(text: L19Copy.walkMeters.text(lang), style: .caption, color: CheinColor.textSecondary, align: .trailing)
                        }
                    }
                    L19Text(text: stop?.address.text(lang) ?? "", style: .footnote, color: CheinColor.textSecondary)
                    CheinButton(lang == .en ? "\(L19Copy.startThe.text(lang)) \(L19ChapterWords.mark(model.chapterIndex, lang: lang))" : "\(L19Copy.startThe.text(lang))\(L19ChapterWords.mark(model.chapterIndex, lang: lang))章", haptic: .light) {
                        model.show("gate")
                        model.report(CheinCopy(zh: "这一章可以开始了", en: "This chapter can start"))
                    }
                    CheinButton(L19Copy.appleMaps.text(lang), kind: .secondary) {
                        model.report(L19Copy.openedApple)
                    }
                }
                .padding(CheinSpace.side)
            }
        }
        .modifier(L19RunClose(message: L19Copy.leaveMessage))
    }

    private var hold: some View {
        ZStack {
            model.look.previewFill.ignoresSafeArea()
            VStack(spacing: CheinSpace.side) {
                L19Text(text: L19Copy.waiting.text(lang), style: .largeTitle, weight: .bold, align: .center)
                L19Beat()
                L19Text(text: L19Copy.waitingDetail.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
            }
            .padding(CheinSpace.side)
            VStack {
                Spacer()
                CheinButton(L19Copy.backToMap.text(lang), kind: .secondary) {
                    model.sheet = .mappop
                    model.pulse()
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private var stream: some View {
        let theme = model.theme
        let chapter = model.chapter
        let stops = theme.stops(in: chapter)
        let done = stops.allSatisfy { model.doneStops.contains($0.id) } && !stops.isEmpty
        let last = model.chapterIndex + 1 >= theme.playable.count
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L19HUD(title: "\(theme.name.text(lang)) · \(chapter.name.text(lang))")
                if model.state == "offline" {
                    Button {
                        model.show("normal")
                        model.report(L19Copy.reloaded, haptic: .success)
                    } label: {
                        L19Banner(text: L19Copy.routeUnsynced.text(lang), tone: CheinColor.destructive, icon: "exclamationmark.triangle")
                    }
                    .buttonStyle(L19Press())
                    .padding(.horizontal, CheinSpace.side)
                }
                Button {
                    model.sheet = .lightbox
                    model.pulse()
                } label: {
                    L19Photo(name: L19Media.still(model.chapterIndex))
                        .frame(height: CheinSpace.rowHeight * 3)
                        .clipShape(CheinRadius.continuous(CheinRadius.card))
                }
                .buttonStyle(L19Press())
                .accessibilityLabel(Text(L19Copy.lightbox.text(lang)))
                .padding(.horizontal, CheinSpace.side)
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L19Text(text: L19ChapterWords.title(model.chapterIndex, lang: lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                    L19Text(text: chapter.name.text(lang), style: .title1, weight: .bold)
                    L19Text(text: L19Format.chapterWalk(stops.count, lang), style: .footnote, color: CheinColor.textSecondary)
                    ForEach(Array(chapter.blocks.enumerated()), id: \.offset) { _, block in
                        blockView(block)
                    }
                    if done {
                        L19Card {
                            L19Text(text: (last ? L19Copy.seeEnding : L19Copy.chapterDone).text(lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary, align: .center)
                            L19Text(text: chapter.name.text(lang), style: .title3, weight: .bold, align: .center)
                            CheinButton(L19Copy.continueStory.text(lang), haptic: .light) { model.advanceChapter() }
                        }
                    } else {
                        L19Text(text: L19Copy.keepGoing.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                Color.clear.frame(height: CheinSpace.rowHeight)
            }
        }
        .background(model.look.previewFill)
        .safeAreaInset(edge: .bottom) {
            HStack {
                Spacer()
                Button { model.toggleListen() } label: {
                    HStack(spacing: CheinSpace.side) {
                        Image(systemName: model.listenOn ? "pause.fill" : "play.fill")
                            .font(.chein(.caption, weight: .bold))
                            .accessibilityHidden(true)
                        Text(L19Copy.listen.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .multilineTextAlignment(.center)
                            .lineLimit(nil)
                    }
                    .foregroundStyle(CheinColor.primaryText)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L19Press())
            }
            .padding(CheinSpace.side)
        }
    }

    @ViewBuilder
    private func blockView(_ block: L19Block) -> some View {
        switch block {
        case .text(let copy):
            L19Text(text: copy.text(lang))
        case .node(let id):
            if let stop = model.theme.stops.first(where: { $0.id == id }) {
                nodeCard(stop)
            }
        case .aside(let who, let text):
            DisclosureGroup {
                L19Text(text: text.text(lang), style: .footnote, color: CheinColor.textSecondary)
            } label: {
                L19Text(text: "\(L19Copy.readMore.text(lang)) · \(who.text(lang))", style: .body, weight: .semibold)
            }
            .tint(CheinColor.textPrimary)
            .padding(CheinSpace.side)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        case .image(let copy):
            Button {
                model.sheet = .evidence
                model.pulse()
            } label: {
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    L19Photo(name: L19Media.still(model.chapterIndex))
                        .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                        .clipShape(CheinRadius.continuous(CheinRadius.s))
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L19Text(text: L19Copy.evidenceKicker.text(lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                        L19Text(text: copy.text(lang), style: .body, weight: .semibold)
                    }
                }
                .padding(CheinSpace.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            }
            .buttonStyle(L19Press())
        }
    }

    private func nodeCard(_ stop: L19Stop) -> some View {
        let done = model.doneStops.contains(stop.id)
        return HStack(alignment: .top, spacing: CheinSpace.side) {
            ZStack(alignment: .bottomLeading) {
                Button {
                    openNode(stop, done: done)
                } label: {
                    L19Photo(name: L19Media.map)
                        .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                        .clipped()
                }
                .buttonStyle(L19Press())
                Button {
                    model.sheet = .mappop
                    model.pulse()
                } label: {
                    HStack(spacing: CheinSpace.side / 2) {
                        Image(systemName: "map")
                            .font(.chein(.caption, weight: .semibold))
                            .accessibilityHidden(true)
                        Text(L19Copy.mapWord.text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .lineLimit(nil)
                    }
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinHit.minimum)
                    .background(.ultraThinMaterial, in: Capsule())
                    .modifier(L19GlassIn())
                }
                .buttonStyle(L19Press())
            }
            .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
            .clipShape(CheinRadius.continuous(CheinRadius.m))
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                Button {
                    openNode(stop, done: done)
                } label: {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L19Text(
                            text: done
                                ? "\(L19ChapterWords.stop(stop.number, lang: lang)) · \(L19Copy.stopDoneMark.text(lang).replacingOccurrences(of: lang == .en ? "Stop · " : "站 · ", with: ""))"
                                : L19Format.walkMinutes(stop.number, lang),
                            style: .caption,
                            weight: .semibold,
                            color: CheinColor.textSecondary
                        )
                        L19Text(text: stop.name.text(lang), style: .body, weight: .bold)
                        if done {
                            L19Text(text: "✓ \(model.resultCopy(for: stop, ended: false).text(lang))", style: .footnote, color: CheinColor.success)
                        } else {
                            L19Text(text: stop.address.text(lang), style: .footnote, color: CheinColor.textSecondary, lines: 2)
                        }
                    }
                }
                .buttonStyle(L19Press())
                if !done {
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        Button {
                            openNode(stop, done: false)
                        } label: {
                            Text(L19Copy.imHere.text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.primaryText)
                                .multilineTextAlignment(.center)
                                .lineLimit(nil)
                                .padding(.horizontal, CheinSpace.side)
                                .frame(minHeight: CheinHit.minimum)
                                .background(CheinColor.primaryFill, in: Capsule())
                        }
                        .buttonStyle(L19Press())
                        Button {
                            model.openStop(stop.id, here: false)
                        } label: {
                            Text(L19Copy.howToWalk.text(lang))
                                .font(.chein(.footnote, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .lineLimit(nil)
                                .frame(minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(L19Press())
                    }
                }
            }
            .padding(.vertical, CheinSpace.side)
            .padding(.trailing, CheinSpace.side)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .opacity(done ? 0.72 : 1)
    }

    private func openNode(_ stop: L19Stop, done: Bool) {
        if done {
            model.report(CheinCopy(
                zh: "\(stop.name.zh) · \(model.resultCopy(for: stop, ended: false).zh)",
                en: "\(stop.name.en) · \(model.resultCopy(for: stop, ended: false).en)"
            ))
        } else {
            model.openStop(stop.id, here: true)
        }
    }

    private var journal: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                L19HUD(title: lang == .en ? "\(model.theme.name.text(lang)) · \(L19Copy.journal.en)" : "\(model.theme.name.text(lang)) · 旅程手记")
                L19Card {
                    HStack {
                        L19Text(text: L19Copy.journal.text(lang), style: .title3, weight: .bold)
                        Spacer()
                        CheinGlassClose { model.show("normal"); model.report(L19Copy.backToStory) }
                    }
                    journalRow(L19Copy.identity.text(lang), L19Copy.neighbor.text(lang))
                    journalRow(L19Copy.energy.text(lang), "8 / 10")
                    journalRow(L19Copy.luck.text(lang), "3")
                    journalRow(L19Copy.walked.text(lang), lang == .en ? "\(model.doneStops.count) stops · \(model.theme.kilometers) km" : "\(model.doneStops.count) 站 · \(model.theme.kilometers) 公里")
                    ForEach(Array(model.theme.playable.enumerated()), id: \.offset) { index, chapter in
                        L19Text(text: "\(L19ChapterWords.title(index, lang: lang)) · \(chapter.name.text(lang))", style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                        ForEach(model.theme.stops(in: chapter)) { stop in
                            Button {
                                guard model.canRead(stop) else { return }
                                model.storyStopID = stop.id
                                model.show("story")
                                model.report(CheinCopy(zh: "在读\(stop.name.zh)", en: "Reading \(stop.name.en)"))
                            } label: {
                                HStack(alignment: .top, spacing: CheinSpace.side) {
                                    L19Text(text: model.doneStops.contains(stop.id) ? L19ChapterWords.stop(stop.number, lang: lang) : L19Copy.notYet.text(lang), style: .caption, color: CheinColor.textSecondary)
                                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                                        L19Text(text: stop.name.text(lang), style: .body, weight: .semibold)
                                        L19Text(text: model.canRead(stop) ? stop.story.text(lang) : L19Copy.lockedLine.text(lang), style: .footnote, color: CheinColor.textSecondary, lines: 2)
                                    }
                                }
                            }
                            .buttonStyle(L19Press())
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .background(model.look.previewFill)
    }

    private func journalRow(_ key: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            L19Text(text: key, style: .body, color: CheinColor.textSecondary)
            L19Text(text: value, style: .body, weight: .semibold, align: .trailing)
        }
    }

    private var story: some View {
        let stop = model.storyStop
        return ZStack(alignment: .bottom) {
            L19Photo(name: L19Media.still(0))
                .ignoresSafeArea()
                .opacity(0.25)
            model.look.previewFill.opacity(0.85).ignoresSafeArea()
            L19Card(fill: model.look.previewFill) {
                HStack {
                    Spacer()
                    CheinGlassClose {
                        model.show("normal")
                        model.report(L19Copy.backToStory)
                    }
                }
                L19Text(text: "\(L19ChapterWords.stop(stop?.number ?? 1, lang: lang)) · \(L19Copy.stopStory.text(lang).replacingOccurrences(of: lang == .en ? "Stop · " : "站 · ", with: ""))", style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                L19Text(text: stop?.name.text(lang) ?? "", style: .title3, weight: .bold)
                L19Text(text: stop?.story.text(lang) ?? "")
                L19Text(text: stop?.passed.text(lang) ?? "", color: CheinColor.textSecondary)
                CheinButton(L19Copy.backToStory.text(lang)) {
                    model.show("normal")
                    model.report(L19Copy.backToStory)
                }
            }
            .padding(CheinSpace.side)
        }
    }

    private func finish(ended: Bool) -> some View {
        let theme = model.theme
        return ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                CheinPageRow {
                    L19IconButton(system: "square.and.arrow.up", label: L19Copy.share.text(lang)) {
                        model.sheet = .playShare
                        model.pulse()
                    }
                } row: {
                    HStack {
                        CheinBackButton { model.back() }
                        Spacer()
                        L19IconButton(system: "square.and.arrow.up", label: L19Copy.share.text(lang)) {
                            model.sheet = .playShare
                            model.pulse()
                        }
                    }
                }
                L19Photo(name: L19Media.map)
                    .frame(height: CheinSpace.rowHeight * 4)
                    .clipShape(CheinRadius.continuous(CheinRadius.card))
                HStack(spacing: CheinSpace.side) {
                    // Saves the card the share sheet shows (L19PlayShareCard), as a picture.
                    L19CardPicture(key: theme.id, ground: CheinPaper.card) {
                        L19PlayShareCard(theme: theme)
                    } content: { picture in
                        CheinButton(L19Copy.saveImage.text(lang), kind: .secondary, enabled: !model.savingPicture) {
                            model.savePicture(picture)
                        }
                    }
                    CheinButton(L19Copy.share.text(lang)) {
                        model.sheet = .playShare
                        model.pulse()
                    }
                }
                L19Text(text: L19Format.dateLine(lang, name: theme.name.text(lang)), style: .footnote, color: CheinColor.textSecondary)
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    L19Text(text: ended ? L19Copy.reunion.text(lang) : theme.name.text(lang), style: .title2, weight: .bold)
                    Text((ended ? L19Copy.ended : L19Copy.cleared).text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(ended ? CheinColor.textPrimary : CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: CheinHit.minimum)
                        .background(ended ? CheinColor.surface : CheinColor.primaryFill, in: Capsule())
                }
                HStack(alignment: .bottom, spacing: CheinSpace.side) {
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L19Text(text: "\(model.finishLit)", style: .largeTitle, weight: .bold)
                        L19Text(text: L19Copy.litStops.text(lang), style: .footnote, color: CheinColor.textSecondary)
                    }
                    .layoutPriority(1)
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L19Stat(value: "1:42", label: L19Copy.timeTaken.text(lang))
                        L19Stat(value: "\(theme.kilometers) km", label: L19Copy.distance.text(lang))
                    }
                    VStack(alignment: .leading, spacing: CheinSpace.side) {
                        L19Stat(value: "\(model.finishPoints)", label: L19Copy.puzzleScore.text(lang))
                        L19Text(text: L19Copy.personalBest.text(lang), style: .caption, color: CheinColor.textSecondary)
                    }
                }
                L19Card {
                    L19Text(text: L19Copy.thisEnding.text(lang), style: .caption, weight: .semibold, color: CheinColor.textSecondary)
                    L19Text(text: L19Copy.endingTitle.text(lang), style: .title3, weight: .bold)
                    L19Text(text: L19Copy.endingBody.text(lang), style: .footnote, color: CheinColor.textSecondary)
                }
                L19SectionTitle(text: L19Copy.howTheySee.text(lang))
                quote(L19Copy.zhou.text(lang), L19Copy.zhouSee.text(lang))
                quote(L19Copy.lin.text(lang), L19Copy.linSee.text(lang))
                quote(L19Copy.su.text(lang), L19Copy.suSee.text(lang))
                L19SectionTitle(text: L19Copy.everyStop.text(lang))
                ForEach(theme.orderedStops) { stop in
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        L19Text(text: "\(L19ChapterWords.stop(stop.number, lang: lang)) · \(stop.name.text(lang))", style: .footnote)
                        L19Text(text: model.resultCopy(for: stop, ended: ended).text(lang), style: .footnote, weight: .semibold, align: .trailing)
                    }
                }
                L19SectionTitle(text: L19Copy.cityExplore.text(lang))
                L19Card {
                    HStack(alignment: .top, spacing: CheinSpace.side) {
                        L19Text(text: lang == .en ? "Explore +\(model.finishPoints / 10)" : "探索值 +\(model.finishPoints / 10)", style: .body, weight: .semibold)
                        L19Text(text: L19Copy.exploreMore.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .trailing)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(CheinColor.secondaryFill)
                            Capsule().fill(CheinColor.textPrimary).frame(width: geo.size.width * 3 / 5)
                        }
                    }
                    .frame(height: CheinSpace.side)
                }
                finishLink(L19Copy.revisitNotes.text(lang)) {
                    model.show("journal")
                    model.report(CheinCopy(zh: "手记翻开了", en: "The notes are open"))
                }
                finishLink(L19Copy.thisScore.text(lang), detail: L19Copy.rankThird.text(lang)) {
                    model.go("orient-score")
                }
                finishLink(L19Copy.myHistory.text(lang)) {
                    model.go("order-list")
                }
                finishLink(L19Copy.playAgain.text(lang)) {
                    model.ask(.replay, title: L19Copy.playAgainTitle, message: L19Copy.playAgainMessage, confirm: L19Copy.startNew, cancel: L19Copy.cancel)
                }
                L19SectionTitle(text: L19Copy.nearbyNext.text(lang))
                Button {
                    model.go("topic-detail", params: ["id": "t2"])
                } label: {
                    L19Card {
                        HStack(alignment: .top, spacing: CheinSpace.side) {
                            L19Photo(name: "cover-9913601")
                                .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                                .clipShape(CheinRadius.continuous(CheinRadius.s))
                            VStack(alignment: .leading, spacing: CheinSpace.side) {
                                L19Text(text: L19Copy.sevenLetters.text(lang), style: .body, weight: .bold)
                                L19Text(text: L19Copy.sevenMeta.text(lang), style: .footnote, color: CheinColor.textSecondary)
                                HStack {
                                    L19Text(text: "¥49", style: .body, weight: .bold)
                                    Text(L19Copy.seePrice.text(lang))
                                        .font(.chein(.caption, weight: .semibold))
                                        .foregroundStyle(CheinColor.primaryText)
                                        .padding(.horizontal, CheinSpace.side)
                                        .frame(minHeight: CheinHit.minimum)
                                        .background(CheinColor.primaryFill, in: Capsule())
                                }
                            }
                        }
                    }
                }
                .buttonStyle(L19Press())
                if ended {
                    CheinButton(L19Copy.continueWalk.text(lang)) { model.back() }
                } else {
                    CheinButton(L19Copy.viewScore.text(lang), haptic: .light) {
                        model.go("orient-score")
                    }
                    Button { model.back() } label: {
                        Text(L19Copy.continueWalk.text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .lineLimit(nil)
                            .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                    }
                    .buttonStyle(L19Press())
                }
            }
            .padding(CheinSpace.side)
        }
        .background(CheinColor.settingsGround)
    }

    private func quote(_ name: String, _ line: String) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            L19Text(text: name, style: .body, weight: .semibold)
            L19Text(text: line, style: .footnote, color: CheinColor.textSecondary, align: .trailing)
        }
    }

    private func finishLink(_ title: String, detail: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: CheinSpace.side) {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L19Text(text: title, style: .body, weight: .semibold)
                    if let detail { L19Text(text: detail, style: .footnote, color: CheinColor.textSecondary) }
                }
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(L19Press())
    }

    private var free: some View {
        Group {
            if model.packOpen {
                freeOpen
            } else {
                ZStack {
                    RadialGradient(
                        colors: [CheinPaper.seal, CheinColor.settingsGround],
                        center: .center,
                        startRadius: 0,
                        endRadius: CheinSpace.rowHeight * 8
                    )
                    .ignoresSafeArea()
                    VStack(spacing: CheinSpace.side) {
                        HStack {
                            CheinBackButton { model.back() }
                            Spacer()
                            Color.clear.frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        }
                        .padding(.horizontal, CheinSpace.side)
                        Spacer()
                        Button { model.openPack() } label: {
                            Text(L19Copy.packTitle.text(lang))
                                .font(.chein(.title2, weight: .bold))
                                .foregroundStyle(CheinColor.primaryText)
                                .multilineTextAlignment(.center)
                                .lineLimit(nil)
                                .padding(CheinSpace.side)
                                .frame(width: CheinSpace.rowHeight * 4, height: CheinSpace.rowHeight * 5)
                                .background(
                                    LinearGradient(
                                        colors: [
                                            CheinColor.primaryFill,
                                            CheinColor.warning.opacity(0.45),
                                            CheinColor.accent.opacity(0.35),
                                            CheinColor.success.opacity(0.4),
                                            CheinColor.primaryFill,
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    in: CheinRadius.continuous(CheinRadius.m)
                                )
                        }
                        .buttonStyle(L19Press())
                        .padding(.horizontal, CheinSpace.side)
                        .accessibilityLabel(Text(L19Copy.openPackLabel.text(lang)))
                        L19Text(text: L19Copy.packHint.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
                        Spacer()
                    }
                }
            }
        }
    }

    private var freeOpen: some View {
        let done = L19Shops.all.filter { $0.status == "done" }.count
        return ZStack {
            L19Photo(name: "cover-9914301").ignoresSafeArea()
            CheinColor.settingsGround.opacity(0.72).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    CheinPageRow {
                        L19IconButton(system: "ellipsis", label: L19Copy.tools.text(lang)) {
                            model.sheet = .tools
                            model.pulse()
                        }
                    } row: {
                        HStack {
                            CheinBackButton { model.back() }
                            Spacer()
                            L19IconButton(system: "ellipsis", label: L19Copy.tools.text(lang)) {
                                model.sheet = .tools
                                model.pulse()
                            }
                        }
                    }
                    L19Text(text: L19Copy.nearbyFinds.text(lang), style: .title2, weight: .bold)
                    L19Text(text: L19Copy.packLead.text(lang), style: .footnote, color: CheinColor.textSecondary)
                    VStack(spacing: CheinSpace.side) {
                        ZStack {
                            Circle().stroke(CheinColor.secondaryFill, lineWidth: CheinSpace.side)
                            Circle()
                                .trim(from: 0, to: CGFloat(done) / CGFloat(max(L19Shops.all.count, 1)))
                                .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: CheinSpace.side, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            VStack(spacing: CheinSpace.side) {
                                L19Text(text: "\(done)/\(L19Shops.all.count)", style: .title2, weight: .bold, align: .center)
                                L19Text(text: L19Copy.doneCount.text(lang), style: .caption, color: CheinColor.textSecondary, align: .center)
                            }
                        }
                        .frame(width: CheinSpace.rowHeight * 2, height: CheinSpace.rowHeight * 2)
                    }
                    .frame(maxWidth: .infinity)
                    L19Text(text: L19Copy.inFree.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
                    L19Text(text: L19Copy.tonightRole.text(lang), style: .footnote, color: CheinColor.textSecondary, align: .center)
                    HStack(alignment: .center, spacing: CheinSpace.side) {
                        L19Text(text: L19Copy.nodes.text(lang), style: .body, weight: .bold)
                        L19IconButton(system: "ellipsis", label: L19Copy.tools.text(lang)) {
                            model.sheet = .freeMenu
                            model.pulse()
                        }
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinSpace.cardGap), GridItem(.flexible(), spacing: CheinSpace.cardGap)], spacing: CheinSpace.cardGap) {
                        ForEach(Array(L19Shops.all.enumerated()), id: \.offset) { index, shop in
                            shopTile(index: index, shop: shop)
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private func shopTile(index: Int, shop: (name: CheinCopy, detail: CheinCopy, image: String, status: String)) -> some View {
        Button {
            if shop.status == "locked" {
                model.ask(.scanLocked, title: L19Copy.unknownRoad, message: L19Copy.unknownRoadMessage, confirm: L19Copy.scanUnlock, cancel: CheinCopy(zh: "", en: ""))
            } else {
                model.go("play-merchant", params: ["id": "\(index)"])
            }
        } label: {
            ZStack(alignment: .bottomLeading) {
                L19Photo(name: shop.image)
                LinearGradient(
                    colors: [CheinColor.settingsGround.opacity(0), CheinColor.settingsGround.opacity(0.78)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L19Text(text: L19ChapterWords.title(index / 2, lang: lang), style: .caption, color: CheinColor.textSecondary)
                    L19Text(text: shop.status == "locked" ? L19Copy.unknownRoad.text(lang) : shop.name.text(lang), style: .body, weight: .bold)
                    L19Text(text: shop.detail.text(lang), style: .caption, color: CheinColor.textSecondary)
                }
                .padding(CheinSpace.side)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight * 3, alignment: .bottomLeading)
            .overlay(alignment: .topTrailing) {
                Group {
                    if shop.status == "locked" {
                        Image(systemName: "lock.fill")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    } else {
                        Text(L19Shops.statusCopy(shop.status).text(lang))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(shop.status == "crowded" ? CheinColor.textPrimary : CheinColor.primaryText)
                            .multilineTextAlignment(.center)
                            .lineLimit(nil)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(shop.status == "done" ? CheinColor.success : (shop.status == "crowded" ? CheinColor.destructive : CheinColor.primaryFill), in: Capsule())
                    }
                }
                .padding(CheinSpace.side)
            }
            .clipShape(CheinRadius.continuous(CheinRadius.card))
            .grayscale(shop.status == "locked" ? 1 : 0)
        }
        .buttonStyle(L19Press())
    }

}

struct L19Beat: View {
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: CheinSpace.side) {
            ForEach(0..<3, id: \.self) { _ in
                Circle()
                    .fill(CheinColor.textPrimary)
                    .frame(width: CheinSpace.side, height: CheinSpace.side)
                    .opacity(on ? 1 : 0.35)
            }
        }
        .onAppear {
            if reduceMotion { on = true }
            else { withAnimation(CheinMotion.push.repeatForever(autoreverses: true)) { on = true } }
        }
        .accessibilityHidden(true)
    }
}
