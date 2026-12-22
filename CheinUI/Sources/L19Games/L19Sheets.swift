import CheinDesign
import SwiftUI

struct L19SheetHost: View {
    let sheet: L19Sheet
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack {
            ScrollView {
                // proto play-session sheets on the 朱印 skin: Close circle leading, the title large under it, then rows.
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    if sheet.inlineTitle {
                        // `<h4>`: Close leading, one centred title line on the same row.
                        ZStack {
                            Text(title)
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinPaper.ink)
                                .padding(.horizontal, CheinHit.minimum + 8)
                                .accessibilityAddTraits(.isHeader)
                            close.frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(minHeight: CheinHit.minimum)
                    } else {
                        close.frame(minHeight: CheinHit.minimum)
                        Text(title)
                            .font(.chein(.title1, weight: .bold))
                            .foregroundStyle(CheinPaper.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.isHeader)
                    }
                    content
                }
                .padding(.horizontal, 20)
                .padding(.vertical, CheinSpace.side)
            }
            .background(CheinPaper.card)
            if model.sheet != nil { L19OutcomeBanner() }
            // 联系主办 / 联系商家 confirm over the tools sheet that opened it (the page's own dialog sits under the sheet).
            L19DialogCard(inSheet: true)
        }
    }

    private var close: some View {
        CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang)) {
            model.sheet = nil
            model.report(CheinCopy(zh: "先收起", en: "Put that away"))
        }
    }

    private var title: String {
        switch sheet {
        case .share, .playShare: return L19Copy.share.text(lang)
        case .tools: return model.theme.name.text(lang)
        case .bag: return L19Copy.bag.text(lang)
        case .stop: return model.currentStop.map { L19ChapterWords.stop($0.number, lang: lang) } ?? L19Copy.ahead.text(lang)
        case .qr: return L19Copy.entryCode.text(lang)
        case .guide: return L19Copy.beforeYouGo.text(lang)
        case .chapters: return L19Copy.jumpChapter.text(lang)
        case .cast: return L19Copy.cast.text(lang)
        case .hints: return L19Copy.hint.text(lang)
        case .clues: return L19Copy.clues.text(lang)
        case .peers: return L19Copy.samePath.text(lang)
        case .record: return L19Copy.record.text(lang)
        case .music: return L19Copy.music.text(lang)
        case .evidence: return L19Copy.evidence.text(lang)
        case .lightbox: return L19Copy.lightbox.text(lang)
        case .mappop: return L19Copy.mapWord.text(lang)
        case .card: return L19Copy.card.text(lang)
        case .item: return model.itemPrompt?.name.text(lang) ?? L19Copy.items.text(lang)
        case .freeMenu: return L19PlayMenuCopy.freeTitle.text(lang)
        case .broadcast, .broadcastOff: return L19PlayMenuCopy.teamBroadcast.text(lang)
        case .teamPos: return L19PlayMenuCopy.teamPos.text(lang)
        case .board: return L19PlayMenuCopy.board.text(lang)
        case .station:
            let stop = model.theme.orderedStops.first { model.doneStops.contains($0.id) } ?? model.theme.orderedStops.first
            return L19PlayMenuCopy.stationDone(stop?.number ?? 1).text(lang)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch sheet {
        case .share: share
        case .playShare: playShare
        case .tools: tools
        case .bag: bag
        case .stop: stop
        case .qr: qr
        case .guide: guide
        case .chapters: chapters
        case .cast: cast
        case .hints: hints
        case .clues: clues
        case .peers: peers
        case .record: record
        case .music: music
        case .evidence: evidence
        case .lightbox: lightbox
        case .mappop: mappop
        case .card: card
        case .item: item
        case .freeMenu: freeMenu
        case .broadcast: L19BroadcastSheet()
        case .broadcastOff: L19BroadcastOffSheet()
        case .teamPos: L19TeamPosSheet()
        case .board: L19BoardSheet()
        case .station: L19StationSheet()
        }
    }

    private var share: some View {
        L19ShareBoard { model.sheet = nil }
    }

    private var playShare: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Card {
                L19Text(text: L19Copy.clearedKicker.text(lang), style: .caption, weight: .semibold, color: CheinPaper.ink2, align: .center)
                L19Text(text: L19Copy.fortune.text(lang), style: .title3, weight: .bold, align: .center)
                CheinRadius.continuous(CheinRadius.m).fill(CheinPaper.ground).frame(height: CheinSpace.rowHeight * 3)
                L19Text(text: model.theme.name.text(lang), style: .body, weight: .bold, align: .center)
                L19Text(
                    text: lang == .en
                        ? "\(model.theme.city.en) · \(model.theme.orderedStops.count) stops · \(model.theme.kilometers) km"
                        : "\(model.theme.city.zh) · \(model.theme.orderedStops.count) 站 · \(model.theme.kilometers) 公里",
                    style: .footnote,
                    color: CheinPaper.ink2,
                    align: .center
                )
            }
            HStack(spacing: CheinSpace.side) {
                CheinButton(L19Copy.saveToAlbum.text(lang), kind: .secondary) { model.saveImage() }
                CheinButton(L19Copy.sendChannel.text(lang), haptic: .light) {
                    model.go("channel-chat", outcome: L19Copy.postedChannel)
                }
            }
        }
    }

    /// play-session.js `tools` (owner-1219c v4 align): 队伍广播, 联系主办 + dial note; 同路的人 · 第 2 名, 暂停这一局 (tap pause,
    /// hold 3 s end), 队伍位置 3/4, 切换章节, 旅程手记, 我的权益 · 入场码; then cast / hints / clues / rewards / score / scan;
    /// then the toggles and 外观与配色; opt-play-arrive.js adds 到达与核验.
    private var tools: some View {
        VStack(alignment: .leading, spacing: 12) {
            L19MenuHead(free: false)
            L19MenuGroup {
                menuRow("person.fill", L19PlayMenuCopy.samePath.text(lang), L19PlayMenuCopy.samePathSub.text(lang), value: L19PlayMenuCopy.rankTwo.text(lang)) { model.sheet = .board }
                L19HoldRow()
                menuRow("person.2.fill", L19PlayMenuCopy.teamPos.text(lang), L19PlayMenuCopy.teamPosRowSub.text(lang), value: "3/4") { model.sheet = .teamPos }
                menuRow("arrow.triangle.swap", L19Copy.switchChapter.text(lang), "\(L19ChapterWords.title(model.chapterIndex, lang: lang)) · \(lang == .en ? "\(model.playable.count) chapters" : "共 \(model.playable.count) 章")") {
                    model.sheet = .chapters
                }
                menuRow("book.fill", L19Copy.journal.text(lang), lang == .en ? "Photos, notes, and the stops you passed" : "照片、留言和路过的站") { openJournal() }
                menuRow("ticket.fill", L19PlayMenuCopy.ticket.text(lang), L19PlayMenuCopy.ticketSub.text(lang)) { model.sheet = .qr }
            }
            L19MenuGroup {
                menuRow("person.3.fill", L19Copy.cast.text(lang), L19Copy.castDetail.text(lang)) { model.sheet = .cast }
                menuRow("lightbulb.fill", L19Copy.hint.text(lang), model.currentStop?.name.text(lang) ?? L19Copy.noStop.text(lang)) { model.sheet = .hints }
                menuRow("magnifyingglass", L19Copy.clues.text(lang), L19Copy.cluesDetail.text(lang)) { model.sheet = .clues }
                menuRow("gift.fill", L19Copy.rewards.text(lang), L19Copy.bagAndTasks.text(lang)) { model.sheet = .bag }
                menuRow("star.fill", L19Copy.roundTime.text(lang), lang == .en ? "0:42 · \(model.points) \(L19Copy.pointsWord.en)" : "0:42 · \(model.points) \(L19Copy.pointsWord.zh)") { model.go("orient-score") }
                menuRow("qrcode", L19Copy.scanArrive.text(lang), L19Copy.scanOnSite.text(lang)) { model.scanArrive() }
            }
            L19MenuGroup {
                menuToggle("mappin", L19Copy.footprints.text(lang), L19Copy.footprintsDetail.text(lang), model.footprints) { model.toggleFootprints() }
                menuToggle("bell.fill", L19Copy.reminder.text(lang), L19Copy.reminderDetail.text(lang), model.reminderOn) { model.toggleReminder() }
                menuToggle("music.note", L19Copy.music.text(lang), L19Copy.musicDetail.text(lang), model.musicOn) { model.toggleMusic() }
                menuToggle("bubble.left.fill", L19Copy.narration.text(lang), L19Copy.narrationDetail.text(lang), model.narration) { model.narratorLang = lang; model.toggleNarration() }
                menuToggle("sparkles", L19Copy.motion.text(lang), L19Copy.motionDetail.text(lang), model.motionOn) { model.toggleMotion() }
                menuRow("paintpalette.fill", L19Copy.lookRow.text(lang), "\(L19LookTable.familyName(model.look.family).text(lang)) · \(L19LookTable.name(family: model.look.family, palette: model.look.palette).text(lang))") {
                    model.go("theme-editor")
                }
            }
            arrival
        }
    }

    /// opt-play-arrive.js wraps the tools sheet with a 到达与核验 group of five pushes.
    private var arrival: some View {
        VStack(alignment: .leading, spacing: 8) {
            L19SectionTitle(text: L19ToolsArrivalCopy.section.text(lang)).padding(.top, 12)
            L19MenuGroup {
                menuRow("location.fill", L19ToolsArrivalCopy.arrive.text(lang), L19ToolsArrivalCopy.arriveDetail.text(lang)) { model.go("play-arrive", state: "approaching") }
                menuRow("qrcode.viewfinder", L19ToolsArrivalCopy.scan.text(lang), L19ToolsArrivalCopy.scanDetail.text(lang)) { model.go("play-scan") }
                menuRow("camera.fill", L19ToolsArrivalCopy.proof.text(lang), L19ToolsArrivalCopy.proofDetail.text(lang)) { model.go("play-proof", state: "consent") }
                menuRow("flag.fill", L19ToolsArrivalCopy.lead.text(lang), L19ToolsArrivalCopy.leadDetail.text(lang)) { model.go("play-lead") }
                menuRow("sensor.fill", L19ToolsArrivalCopy.sensor.text(lang), L19ToolsArrivalCopy.sensorDetail.text(lang)) { model.go("play-sensor") }
            }
        }
    }

    private func openJournal() {
        model.sheet = nil
        model.show("journal")
        model.report(CheinCopy(zh: "手记翻开了", en: "The notes are open"))
    }

    private func menuRow(_ icon: String, _ title: String, _ sub: String, value: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            L19MenuCell(icon: icon, tint: CheinColor.secondaryFill, title: title, sub: sub, value: value)
        }
        .buttonStyle(L19PressStyle())
    }

    private func menuToggle(_ icon: String, _ title: String, _ sub: String, _ isOn: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            L19MenuCell(icon: icon, tint: CheinColor.secondaryFill, title: title, sub: sub, chevron: false)
            Toggle(title, isOn: Binding(get: { isOn }, set: { _ in action() }))
                .labelsHidden()
                .toggleStyle(CheinToggleStyle())
                .padding(.trailing, 16)
        }
    }

    private var bag: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: CheinSpace.side) {
                L19Stat(value: "5", label: L19Copy.lives.text(lang))
                L19Stat(value: "\(10 + model.items.count)", label: L19Copy.stamina.text(lang))
                L19Stat(value: "3", label: L19Copy.luck.text(lang))
            }
            L19Text(text: lang == .en ? "Each stop you finish gives you something from that stop. · \(model.items.count) / 9 slots" : "每走完一站，会发一件这一站的东西。 · 已用 \(model.items.count) / 9 格", style: .footnote, color: CheinPaper.ink2)
            chipTabs
            if model.bagTab == 0 {
                if model.items.isEmpty {
                    L19Text(text: L19Copy.bagEmpty.text(lang), style: .body, weight: .bold, align: .center)
                    L19Text(text: L19Copy.bagEmptyDetail.text(lang), style: .footnote, color: CheinPaper.ink2, align: .center)
                } else {
                    ForEach(model.items) { item in
                        Button {
                            model.itemPrompt = item
                            model.sheet = .item
                            model.pulse()
                        } label: {
                            L19Text(text: item.name.text(lang), style: .body, weight: .semibold)
                                .padding(CheinSpace.side)
                                .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                                .background(CheinPaper.raised, in: CheinRadius.continuous(CheinRadius.m))
                        }
                        .buttonStyle(L19PressStyle())
                    }
                }
            } else if model.bagTab == 1 {
                L19Card { L19Text(text: L19Copy.clueCat.text(lang)) }
                L19Card { L19Text(text: L19Copy.clueFan.text(lang)) }
            } else {
                row(L19Copy.findCaptain.text(lang), L19Copy.inProgress.text(lang))
                row(L19Copy.photoNotices.text(lang), model.doneStops.isEmpty ? L19Copy.unfinished.text(lang) : L19Copy.finished.text(lang))
            }
        }
    }

    private var chipTabs: some View {
        HStack(spacing: CheinSpace.side) {
            CheinChip(L19Copy.items.text(lang), isOn: model.bagTab == 0) { model.bagTab = 0; model.pulse() }
            CheinChip(L19Copy.clueTab.text(lang), isOn: model.bagTab == 1) { model.bagTab = 1; model.pulse() }
            CheinChip(L19Copy.tasks.text(lang), isOn: model.bagTab == 2) { model.bagTab = 2; model.pulse() }
        }
    }

    @ViewBuilder
    private var stop: some View {
        if let stop = model.currentStop {
            if model.arrived {
                L19Text(text: "\(L19ChapterWords.stop(stop.number, lang: lang)) · \(stop.name.text(lang))", style: .caption, weight: .semibold, color: CheinPaper.ink2)
                L19Text(text: stop.story.text(lang))
                CheinButton(L19Copy.solveStop.text(lang), haptic: .light) { model.solveStop() }
            } else {
                L19Text(text: "\(L19ChapterWords.stop(stop.number, lang: lang)) · \(L19Copy.ahead.text(lang))", style: .title3, weight: .bold)
                L19Text(text: stop.name.text(lang), style: .title3, weight: .semibold)
                L19Text(text: stop.address.text(lang), style: .footnote, color: CheinPaper.ink2)
                L19Text(text: stop.story.text(lang))
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    plain(L19Copy.lockWalk.text(lang)) { model.lockWalk() }
                    plain(L19Copy.arArrow.text(lang)) { model.report(CheinCopy(zh: "\(L19Copy.arArrow.zh)：\(L19Copy.arHint.zh)", en: "\(L19Copy.arArrow.en): \(L19Copy.arHint.en)")) }
                    plain(L19Copy.scanArrive.text(lang)) { model.scanArrive() }
                }
                HStack(spacing: CheinSpace.side) {
                    CheinButton(L19Copy.stillOnTheWay.text(lang), kind: .secondary) {
                        model.sheet = nil
                        model.report(CheinCopy(zh: "还没到这一站", en: "Not at this stop yet"))
                    }
                    CheinButton(L19Copy.iArrived.text(lang), haptic: .light) { model.markArrived() }
                }
            }
        } else {
            L19Text(text: L19Copy.noStop.text(lang), style: .footnote, color: CheinPaper.ink2, align: .center)
        }
    }

    private var qr: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: L19Copy.coupon.text(lang), style: .footnote, color: CheinPaper.ink2, align: .center)
            L19Text(text: L19Copy.admit.text(lang), style: .largeTitle, weight: .bold, align: .center)
            L19Text(text: L19Copy.redeemWithCode.text(lang), style: .footnote, color: CheinPaper.ink2, align: .center)
            CheinRadius.continuous(CheinRadius.m).fill(CheinPaper.raised).frame(height: CheinSpace.rowHeight * 3)
            L19Text(text: lang == .en ? "Seat \(model.seat) · good for 5 minutes" : "第 \(model.seat) 席 · 5 分钟内有效", style: .footnote, color: CheinPaper.ink2, align: .center)
            L19Text(text: L19Copy.catCafe.text(lang), style: .body, weight: .bold, align: .center)
            L19Text(text: L19Copy.laneAddress.text(lang), style: .footnote, color: CheinPaper.ink2, align: .center)
            CheinButton(L19Copy.redeemNow.text(lang), enabled: !model.busy, haptic: .light) { model.redeemSeat() }
            Button { model.reseat() } label: {
                Text(L19Copy.reseat.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            }
            .buttonStyle(L19PressStyle())
        }
    }

    private var guide: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                Text(String(L19Copy.catName.text(lang).prefix(1)))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.primaryText)
                    .frame(width: CheinSpace.rowHeight, height: CheinSpace.rowHeight)
                    .background(CheinColor.primaryFill, in: Circle())
                L19Card {
                    L19Text(text: L19Copy.catName.text(lang), style: .body, weight: .bold)
                    L19Text(text: L19Copy.catLine.text(lang))
                }
            }
            ForEach(model.chat) { line in
                L19Text(text: line.text.text(lang), style: .body, align: line.mine ? .trailing : .leading)
                    .padding(CheinSpace.side)
                    .background(CheinPaper.raised, in: CheinRadius.continuous(CheinRadius.m))
            }
            CheinField(L19Copy.talk.text(lang), text: $model.chatDraft)
            let ready = !model.chatDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            HStack(spacing: CheinSpace.side) {
                CheinButton(L19Copy.playVoice.text(lang), kind: .secondary) { model.playVoice() }
                Button { model.sendChat() } label: {
                    Text(L19Copy.send.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L19PressStyle())
                .opacity(ready ? 1 : 0.35)
            }
            CheinButton(L19Copy.go.text(lang), haptic: .light) {
                model.sheet = nil
                model.show("flight")
                model.report(CheinCopy(zh: "路线在眼前", en: "The route is in front of you"))
            }
        }
    }

    private var chapters: some View {
        VStack(spacing: CheinSpace.side) {
            ForEach(Array(model.playable.enumerated()), id: \.offset) { index, chapter in
                Button { model.jumpChapter(index) } label: {
                    HStack(spacing: CheinSpace.side) {
                        L19Text(text: L19ChapterWords.title(index, lang: lang), style: .footnote, weight: .bold)
                        L19Text(text: chapter.name.text(lang), style: .body, weight: .semibold)
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
                    .background(index == model.chapterIndex ? CheinColor.primaryFill : CheinPaper.raised, in: CheinRadius.continuous(CheinRadius.m))
                    .foregroundStyle(index == model.chapterIndex ? CheinColor.primaryText : CheinPaper.ink)
                }
                .buttonStyle(L19PressStyle())
            }
        }
    }

    private var cast: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            person(L19Copy.zhou.text(lang), L19Copy.zhouCast.text(lang), L19Copy.zhouLine.text(lang))
            person(L19Copy.lin.text(lang), L19Copy.linCast.text(lang), L19Copy.linLine.text(lang))
            person(L19Copy.su.text(lang), L19Copy.suCast.text(lang), L19Copy.suLine.text(lang))
            person(L19Copy.catName.text(lang), L19Copy.catCast.text(lang), L19Copy.meow.text(lang))
        }
    }

    private var hints: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            if let stop = model.currentStop, !stop.hints.isEmpty {
                ForEach(Array(stop.hints.enumerated()), id: \.offset) { index, hint in
                    L19Card {
                        L19Text(text: lang == .en ? "Hint \(index + 1)" : "提示 \(index + 1)", style: .caption, weight: .semibold, color: CheinPaper.ink2)
                        L19Text(text: hint.text(lang))
                    }
                }
            } else {
                L19Text(text: L19Copy.noStop.text(lang), style: .footnote, color: CheinPaper.ink2, align: .center)
            }
        }
    }

    private var clues: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Card {
                L19Text(text: L19Copy.myRole.text(lang), style: .caption, weight: .semibold, color: CheinPaper.ink2)
                L19Text(text: L19Copy.neighbor.text(lang), style: .body, weight: .bold)
                L19Text(text: L19Copy.updated.text(lang), style: .footnote, color: CheinPaper.ink2)
            }
            let done = model.theme.orderedStops.filter { model.doneStops.contains($0.id) }
            if done.isEmpty && !model.evidenceKept {
                L19Text(text: L19Copy.noClues.text(lang), style: .footnote, color: CheinPaper.ink2)
            } else {
                if model.evidenceKept {
                    L19Card { L19Text(text: L19Copy.evidenceBody.text(lang)) }
                }
                ForEach(done) { stop in
                    row(stop.name.text(lang), model.resultCopy(for: stop, ended: false).text(lang))
                }
            }
        }
    }

    private var peers: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            peer(L19Copy.linYe.text(lang), "\(L19Copy.rank2.text(lang)) · \(L19Copy.threeStops.text(lang))", chatID: L19Copy.linYe.zh)
            peer(L19Copy.aQing.text(lang), "\(L19Copy.rank4.text(lang)) · \(L19Copy.twoStops.text(lang))", chatID: L19Copy.aQing.zh)
        }
    }

    private var record: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            row(L19Copy.timeTaken.text(lang), "0:42")
            row(L19Copy.stopsCount.text(lang), "\(model.doneStops.count) / \(model.theme.orderedStops.count)")
            row(L19Copy.answers.text(lang), lang == .en ? "\(model.points) puzzle score" : "\(model.points) 解谜分")
            row(L19Copy.hintsUsed.text(lang), lang == .en ? "0 \(L19Copy.timesWord.en)" : "0 \(L19Copy.timesWord.zh)")
        }
    }

    private var music: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Card {
                L19Text(text: "\(model.theme.name.text(lang)) · \(L19Copy.themeSong.text(lang))", style: .body, weight: .bold)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(CheinPaper.fill)
                        Capsule().fill(CheinPaper.ink).frame(width: geo.size.width / 3)
                    }
                }
                .frame(height: CheinSpace.side)
                Button { model.toggleMusic() } label: {
                    Text(model.musicOn ? L19Copy.nowPlaying.text(lang) : L19Copy.playVoice.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L19PressStyle())
            }
            toggleRow(L19Copy.ambient.text(lang), "", model.ambientOn) { model.toggleAmbient() }
            toggleRow(L19Copy.narration.text(lang), "", model.narration) { model.narratorLang = lang; model.toggleNarration() }
        }
    }

    private var evidence: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            CheinRadius.continuous(CheinRadius.m).fill(CheinPaper.raised).frame(height: CheinSpace.rowHeight * 3)
            L19Text(text: L19Copy.evidenceBody.text(lang))
            CheinButton(L19Copy.keepClue.text(lang), haptic: .light) { model.keepEvidence() }
        }
    }

    private var lightbox: some View {
        VStack(spacing: CheinSpace.side) {
            CheinRadius.continuous(CheinRadius.m).fill(CheinPaper.ground).frame(height: CheinSpace.rowHeight * 6)
            CheinButton(L19Copy.close.text(lang), kind: .secondary) {
                model.sheet = nil
                model.report(CheinCopy(zh: "先收起", en: "Put that away"))
            }
        }
    }

    private var mappop: some View {
        let stop = model.currentStop ?? model.theme.orderedStops.first
        return VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: lang == .en ? "Directions · stop \(stop?.number ?? 1)" : "导航 · 第 \(stop?.number ?? 1) 站", style: .caption, weight: .semibold, color: CheinPaper.ink2)
            L19Text(text: L19Copy.arriveMeters.text(lang), style: .title3, weight: .bold)
            L19Text(text: stop?.name.text(lang) ?? L19Copy.corner.text(lang), style: .footnote, color: CheinPaper.ink2)
            CheinRadius.continuous(CheinRadius.card).fill(CheinPaper.raised).frame(height: CheinSpace.rowHeight * 4)
            CheinButton(L19Copy.ok.text(lang)) {
                model.sheet = nil
                model.report(CheinCopy(zh: "知道了", en: "Got it"))
            }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Knit(title: L19Copy.merry.text(lang))
                .frame(height: CheinSpace.rowHeight * 4)
            HStack(spacing: CheinSpace.side) {
                CheinButton(L19Copy.saveAlbum.text(lang), kind: .secondary) { model.saveImage() }
                CheinButton(L19Copy.sendFriend.text(lang), haptic: .light) {
                    model.sheet = .share
                    model.pulse()
                }
            }
        }
    }

    private var item: some View {
        VStack(spacing: CheinSpace.side) {
            CheinButton(L19Copy.use.text(lang), haptic: .light) { model.useItem() }
            CheinButton(L19Copy.keepItem.text(lang), kind: .secondary) { model.keepItem() }
            CheinButton(L19Copy.dropItem.text(lang), kind: .secondary) {
                model.ask(
                    .dropItem,
                    title: CheinCopy(zh: "丢掉\(model.itemPrompt?.name.zh ?? "")？", en: "Drop \(model.itemPrompt?.name.en ?? "")?"),
                    message: CheinCopy(zh: "丢掉之后背包里就没有它了。", en: "It leaves the backpack."),
                    confirm: L19Copy.dropItem,
                    cancel: L19Copy.cancel
                )
            }
        }
    }

    /// Free explore keeps 联系商家, 入场码, 旅程手记, 自动记录足迹, 到点提醒, then 到达与核验.
    private var freeMenu: some View {
        VStack(alignment: .leading, spacing: 12) {
            L19MenuHead(free: true)
            L19MenuGroup {
                menuRow("ticket.fill", L19PlayMenuCopy.ticketFree.text(lang), L19PlayMenuCopy.ticketSub.text(lang)) { model.sheet = .qr }
                menuRow("book.fill", L19Copy.journal.text(lang), lang == .en ? "Photos, notes, and the stops you passed" : "照片、留言和路过的站") { openJournal() }
                menuToggle("mappin", L19Copy.footprints.text(lang), L19Copy.footprintsDetail.text(lang), model.footprints) { model.toggleFootprints() }
                menuToggle("bell.fill", L19Copy.reminder.text(lang), L19Copy.reminderDetail.text(lang), model.reminderOn) { model.toggleReminder() }
            }
            arrival
        }
    }

    private func toggleRow(_ title: String, _ detail: String, _ isOn: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Text(text: title, style: .body, weight: .semibold)
                if !detail.isEmpty { L19Text(text: detail, style: .footnote, color: CheinPaper.ink2) }
            }
            Toggle("", isOn: Binding(get: { isOn }, set: { _ in action() }))
                .labelsHidden()
                .toggleStyle(CheinToggleStyle())
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
        .background(CheinPaper.raised, in: CheinRadius.continuous(CheinRadius.m))
    }

    private func row(_ key: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: CheinSpace.side) {
            L19Text(text: key, style: .body)
            L19Text(text: value, style: .body, weight: .semibold, align: .trailing)
        }
    }

    private func plain(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(L19PressStyle())
    }

    private func person(_ name: String, _ detail: String, _ line: String) -> some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: name, style: .body, weight: .bold)
            L19Text(text: detail, style: .footnote, color: CheinPaper.ink2)
            L19Text(text: line, style: .body)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func peer(_ name: String, _ meta: String, chatID: String) -> some View {
        HStack(spacing: CheinSpace.side) {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L19Text(text: name, style: .body, weight: .bold)
                L19Text(text: meta, style: .footnote, color: CheinPaper.ink2)
            }
            CheinButton(L19Copy.sayHello.text(lang), kind: .secondary) {
                model.go("im-chat", params: ["id": chatID])
            }
        }
    }
}

struct L19PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.72 : 1)
            .animation(CheinMotion.press, value: configuration.isPressed)
    }
}

struct L19Rise: ViewModifier {
    var index: Int = 0
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown || reduceMotion ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : CheinSpace.titleToContent)
            .onAppear {
                let motion = reduceMotion ? nil : CheinMotion.push.delay(delay + Double(index) * 0.04)
                withAnimation(motion) { shown = true }
            }
    }
}

/// The lane's swipe back for a page at a stack root; a pushed page has the system's.
struct L19SwipeBack: ViewModifier {
    var enabled: Bool = true
    let back: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinSystemBack) private var systemBack
    @State private var drag: CGFloat = 0
    @State private var dragOrigin: CGFloat = 0
    @State private var tracking = false
    @State private var width: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .offset(x: drag)
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { width = geo.size.width }
                        .onChange(of: geo.size.width) { _, new in width = new }
                }
            )
            .simultaneousGesture(gesture, including: systemBack ? .subviews : .all)
            .preference(key: CheinInnerNavigation.self, value: !systemBack)
    }

    private var gesture: some Gesture {
        DragGesture(minimumDistance: CheinRadius.xs, coordinateSpace: .local)
            .onChanged { value in
                guard enabled, value.startLocation.x <= CheinSpace.side + CheinRadius.xs else { return }
                if tracking == false {
                    tracking = true
                    dragOrigin = drag
                }
                let raw = dragOrigin + value.translation.width
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    drag = L19Feel.resist(raw, range: 0...CGFloat.greatestFiniteMagnitude)
                }
            }
            .onEnded { value in
                guard enabled, value.startLocation.x <= CheinSpace.side + CheinRadius.xs else { return }
                let wasTracking = tracking
                tracking = false
                guard wasTracking else { return }
                let projected = dragOrigin + value.predictedEndTranslation.width
                let velocity = value.velocity.width
                if projected > width * 0.5 {
                    let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.swipeBackFinish : L19Feel.spring(response: 0.32, dampingFraction: 1, velocity: velocity))
                    withAnimation(motion) { drag = width }
                    back()
                    drag = 0
                } else {
                    let motion: Animation? = reduceMotion ? nil : (velocity == 0 ? CheinMotion.swipeBackCancel : L19Feel.spring(response: 0.36, dampingFraction: 0.84, velocity: velocity))
                    withAnimation(motion) { drag = 0 }
                }
            }
    }
}

struct L19ShareBoard: View {
    var dismiss: () -> Void
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: CheinSpace.side) {
                target(L19Proto.text(L19Copy.wechat, lang), system: "message") {
                    dismiss()
                    model.report(CheinCopy(zh: "已发送给微信好友", en: "Sent to WeChat friend"), haptic: .success)
                }
                target(L19Copy.moments.text(lang), system: "sparkles") {
                    dismiss()
                    model.shareMoments()
                }
                if CheinShareLink.isAvailable {
                    target(L19Copy.copyLink.text(lang), system: "square.and.arrow.up") {
                        dismiss()
                        model.copyShareLink()
                    }
                }
                target(L19Proto.text(L19Copy.makePoster, lang), system: "camera") {
                    dismiss()
                    model.makePoster()
                }
                target(L19Proto.text(L19Copy.savePicture, lang), system: "arrow.down") {
                    dismiss()
                    model.saveImage()
                }
            }
        }
    }

    private func target(_ title: String, system: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: CheinSpace.side) {
                Image(systemName: system)
                    .font(.chein(.title3, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                    .background(.ultraThinMaterial, in: CheinRadius.continuous(CheinRadius.m))
                Text(title)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaper.ink2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: CheinSpace.rowHeight + CheinSpace.side)
            }
            .frame(minHeight: CheinHit.minimum)
        }
        .buttonStyle(L19PressStyle())
    }
}


/// Native sheet (C) with the kit header; `above` is presented from inside it.
struct L19MotionSheet<Content: View, Above: View>: View {
    let title: String
    let onDismiss: () -> Void
    @ViewBuilder var content: () -> Content
    @ViewBuilder var above: () -> Above
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinSheetHost(kind: .medium, onClose: onDismiss) {
            ScrollView {
                VStack(spacing: CheinSpace.side) {
                    HStack(spacing: CheinSpace.side) {
                        Text(title)
                            .font(.chein(.title3, weight: .bold))
                            .foregroundStyle(CheinPaper.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityAddTraits(.isHeader)
                        CheinRoundButton(systemName: "xmark", label: CheinCopy(zh: "关闭", en: "Close").text(lang), action: onDismiss)
                    }
                    .padding(.top, CheinSpace.side)
                    content()
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.side)
            }
            .overlay { above() }
        }
    }
}

extension L19MotionSheet where Above == EmptyView {
    init(title: String, onDismiss: @escaping () -> Void, @ViewBuilder content: @escaping () -> Content) {
        self.init(title: title, onDismiss: onDismiss, content: content, above: { EmptyView() })
    }
}

/// opt-play-arrive.js tools-sheet group 到达与核验 (zh from the prototype, en in the lane's voice).
enum L19ToolsArrivalCopy {
    static let section = CheinCopy(zh: "到达与核验", en: "Arrival and check-in")
    static let arrive = CheinCopy(zh: "到达核验", en: "Arrival check")
    static let arriveDetail = CheinCopy(zh: "距离、精度、申诉", en: "Distance, accuracy, appeals")
    static let scan = CheinCopy(zh: "扫码到达", en: "Scan to arrive")
    static let scanDetail = CheinCopy(zh: "定位不准时用现场的码", en: "Use the on-site code when location is off")
    static let proof = CheinCopy(zh: "拍照证明", en: "Photo proof")
    static let proofDetail = CheinCopy(zh: "拍照 + 参考分", en: "Photo + reference score")
    static let lead = CheinCopy(zh: "领队台", en: "Leader desk")
    static let leadDetail = CheinCopy(zh: "开局、解锁章节、核销、广播", en: "Start, unlock chapters, redeem, broadcast")
    static let sensor = CheinCopy(zh: "体感小游戏", en: "Motion mini-games")
    static let sensorDetail = CheinCopy(zh: "指南针、摇一摇、静默、步数…", en: "Compass, shake, stillness, steps…")
}
