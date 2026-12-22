import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// 宠物 / Pet, the right of City Orienteering's three screens (owner 12-22; phones B1, B2, B3 in `design/ui1-1222`).
/// The running story's own character, drawn as the owner drew it, standing on a cabinet of what this account really
/// found. Everything it says comes from `Visit.story` (opening, questions, replies); nothing is generated, so it never
/// gives a clue or an answer. 它记得 keeps only answers the player tapped, on this phone. 收工 writes a letter of fixed
/// sentences with real numbers. No hunger, no energy, no streaks.
///
/// The bar above it (Close, 消息 / 故事 / 宠物, channel) is the container's (#723, `L19CityBar`).
public struct L19CityPetScreen: View {
    private let visit: CheinCityShell.Visit

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var said = 0
    @State private var hop: CGFloat = 0
    @State private var squash: CGFloat = 1
    @State private var breathing = false
    @State private var poke = 0
    @State private var shelf: CheinLoad<[L19CityPetFind]> = .loading
    @State private var box = L19CityPetBox()
    @State private var question: L19CityPetRules.Question?
    @State private var letter: L19CityPetLetter?
    @State private var sheet: L19CityPetSheet?
    @State private var asksForgetAll = false
    @State private var kept = 0
    /// The next stop as last seen, so a question after it can say where it was answered.
    @State private var lastNextStop: String?
    /// The stop that was just finished when the question was chosen: kept with the answer (「永嘉路那次你说的」).
    @State private var askedPlace: String?
    @State private var shelfWidth: CGFloat = 0

    public init(visit: CheinCityShell.Visit) {
        self.visit = visit
    }

    private var story: CheinCityStory? { visit.story }
    private var data: L19CityPetData? { L19CityPetScreen.source() }
    private var account: String? { data?.l19CityPetAccount }
    private var figure: L19CityPetRules.Figure? {
        // No running story: the cat waits.
        story == nil ? .cat : L19CityPetRules.figure(themeID: story?.themeID)
    }
    private var character: String { story?.character ?? CheinCopy(zh: "白袜团长", en: "White Socks").text(lang) }

    private var line: String {
        if let question { return question.prompt.text(lang) }
        guard let story else { return L19CityPetCopy.notStarted.text(lang) }
        return L19CityPetRules.line(story, said: said)
    }

    public var body: some View {
        ZStack {
            L19CityPetGround()
            if let letter {
                L19CityPetLetterView(letter: letter, figure: figure, lang: lang, reduceMotion: reduceMotion,
                                     keepTitle: account == nil ? L19CityPetCopy.done : L19CityPetCopy.keep) { keep(letter) }
                    .transition(reduceMotion ? .identity : .move(edge: .bottom).combined(with: .opacity))
            } else {
                cabinet
            }
        }
        .environment(\.colorScheme, .dark)
        .cheinHaptic(.light, trigger: poke)
        .cheinHaptic(.success, trigger: kept)
        .task(id: L19CityPetShelfKey(account: account, stopsDone: story?.stopsDone)) { await loadShelf() }
        .task(id: story) { storyChanged() }
        .onChange(of: line) { _, new in
            AccessibilityNotification.Announcement(new).post()
        }
        .sheet(item: $sheet) { which in
            L19CityPetSheetView(which: which, box: box, finds: allFinds, figure: figure, lang: lang, forget: forget)
        }
        .confirmationDialog(L19CityPetCopy.forgetAllAsk.text(lang), isPresented: $asksForgetAll, titleVisibility: .visible) {
            Button(L19CityPetCopy.forgetAll.text(lang), role: .destructive) { forgetAll() }
            Button(L19CityPetCopy.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(L19CityPetCopy.forgetAllDetail.text(lang))
        }
    }

    // MARK: B1

    private var cabinet: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    if story != nil { moreMenu }
                }
                .frame(minHeight: CheinSpace.hit)
                .padding(.horizontal, 12)
                .padding(.bottom, 8)

                bubble
                figureButton
                L19CityPetPlank()
                shelfRow
                L19CityPetPlank()
                asks
                if account != nil && story != nil { twoButtons }
            }
            .padding(.bottom, 30)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var moreMenu: some View {
        Menu {
            Button(L19CityPetCopy.callItADay.text(lang)) { writeLetter() }
            if account != nil && !box.memories.isEmpty {
                Button(L19CityPetCopy.forgetAll.text(lang), role: .destructive) { asksForgetAll = true }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(L19CityPetPalette.ink)
                .frame(width: CheinSpace.hit, height: CheinSpace.hit)
                .background(L19CityPetPalette.chip, in: Circle())
        }
        .accessibilityLabel(L19CityPetCopy.more.text(lang))
    }

    private var bubble: some View {
        Text(line)
            .font(.chein(.body))
            .multilineTextAlignment(.center)
            .foregroundStyle(L19CityPetPalette.bubbleInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: 310)
            .background(L19CityPetPalette.bubble, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(alignment: .bottom) {
                L19CityPetTail().fill(L19CityPetPalette.bubble).frame(width: 18, height: 9).offset(y: 9)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 32)
            .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder private var figureButton: some View {
        if let figure {
            Button(action: tapFigure) {
                CheinPicture(L19CityPetRules.picture(figure, pose: story == nil ? .rest : .stand), mode: .fit)
                    .frame(width: 236, height: 280)
                    .scaleEffect(x: breathing ? 1.012 : 1, y: (breathing ? 0.985 : 1) * squash, anchor: .bottom)
                    .offset(y: hop)
            }
            .buttonStyle(.plain)
            .padding(.top, 14)
            .accessibilityLabel(CheinCopy(zh: "\(character)，戳一下", en: "\(character), poke").text(lang))
            // Breathes only while the pet screen is on screen (the figure leaves it when the letter opens or Story is
            // shown): the game next to it needs the power.
            .onAppear { startBreathing() }
            .onDisappear { stopBreathing() }
            .onChange(of: reduceMotion) { _, reduce in
                if reduce { stopBreathing() } else { startBreathing() }
            }
        } else {
            // A theme without a drawn character: its name and its lines, no figure.
            Text(character)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(L19CityPetPalette.ink)
                .padding(.top, 24)
                .padding(.bottom, 14)
        }
    }

    /// No row scrolls sideways (the screen itself swipes back to Story): the newest finds that fit, then the dashed place,
    /// or 全部 N at the end when there are more.
    @ViewBuilder private var shelfRow: some View {
        HStack(alignment: .bottom, spacing: L19CityPetShelfFit.gap) {
            switch shelfState {
            case .signedOut:
                shelfMessage(L19CityPetCopy.signIn.text(lang), button: L19CityPetCopy.signInButton.text(lang), action: nil)
            case .loading:
                ForEach(0..<max(L19CityPetShelfFit.slots(width: shelfWidth), 1), id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 6).fill(L19CityPetPalette.chip).frame(width: L19CityPetShelfFit.tile, height: 102)
                }
                .accessibilityHidden(true)
            case .failed:
                shelfMessage(L19CityPetCopy.shelfFailed.text(lang), button: L19CityPetCopy.retry.text(lang)) { Task { await loadShelf() } }
            case .finds(let finds):
                let fit = L19CityPetShelfFit.shown(count: finds.count, width: shelfWidth)
                ForEach(Array(finds.prefix(fit.shown).enumerated()), id: \.element.id) { index, find in
                    L19CityPetFrame(find: find, tilt: index == 0 ? -2.5 : index == 1 ? 1.5 : 0)
                }
                if fit.more {
                    Button { sheet = .shelf } label: {
                        Text(L19CityPetCopy.all(finds.count, lang))
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(L19CityPetPalette.ink)
                            .multilineTextAlignment(.center)
                            .padding(8)
                            .frame(minWidth: L19CityPetShelfFit.tile, minHeight: 102)
                            .background(L19CityPetPalette.chip, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(CheinPressStyle(.card))
                } else {
                    if finds.isEmpty {
                        L19CityPetEmptyPlace()
                            .accessibilityElement()
                            .accessibilityLabel(L19CityPetCopy.empty.text(lang))
                    } else {
                        L19CityPetEmptyPlace().accessibilityHidden(true)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 34)
        .padding(.top, 14)
        .onGeometryChange(for: CGFloat.self) { $0.size.width - 68 } action: { shelfWidth = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(L19CityPetCopy.cabinet.text(lang))
    }

    private var allFinds: [L19CityPetFind] {
        if case .loaded(let finds) = shelf { return finds }
        return []
    }

    /// 登录 / 重试 on the shelf: a level capsule, 44 pt or more, centred on the shelf (never drawn as a found thing).
    private func shelfMessage(_ text: String, button: String, action: (() -> Void)?) -> some View {
        HStack(spacing: 10) {
            Text(text)
                .font(.chein(.subhead))
                .foregroundStyle(L19CityPetPalette.mute)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button(button) { if let action { action() } else { data?.l19CityPetSignIn() } }
                .buttonStyle(.cheinSecondary)
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, minHeight: 102)
    }

    /// Chips wrap onto the next line; nothing here scrolls sideways.
    private var asks: some View {
        L19CityPetFlow(spacing: 8) {
                if let question {
                    ForEach(question.answers, id: \.id) { answer in
                        chip(answer.label.text(lang)) { answerQuestion(question, answer) }
                    }
                    chip(L19CityPetCopy.skip.text(lang), quiet: true) { skip(question) }
                } else if story == nil {
                    chip(L19CityPetCopy.toStory.text(lang), primary: true) { visit.show(.story) }
                } else if let story {
                    if L19CityPetRules.finished(story) {
                        chip(L19CityPetCopy.callItADay.text(lang), primary: true) { writeLetter() }
                    }
                    ForEach(Array(story.questions.enumerated()), id: \.offset) { _, text in
                        chip(text) { tapFigure() }
                    }
                }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 26)
    }

    private func chip(_ text: String, primary: Bool = false, quiet: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.chein(.subhead, weight: primary ? .semibold : .medium))
                .foregroundStyle(primary ? L19CityPetPalette.bubbleInk : quiet ? L19CityPetPalette.mute : L19CityPetPalette.ink)
                .padding(.horizontal, 15)
                .padding(.vertical, 10)
                .frame(minHeight: CheinSpace.hit)
                .background(primary ? L19CityPetPalette.bubble : quiet ? Color.clear : L19CityPetPalette.chip, in: Capsule())
                .overlay { if quiet { Capsule().strokeBorder(L19CityPetPalette.rowButton) } }
        }
        .buttonStyle(CheinPressStyle(.pill, haptic: false))
    }

    private var twoButtons: some View {
        Grid(horizontalSpacing: 10) {
            GridRow {
                countButton("bookmark", L19CityPetCopy.remembers.text(lang), box.memories.count) { sheet = .remember }
                countButton("envelope", L19CityPetCopy.letters.text(lang), box.letters.count) { sheet = .letters }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 14)
    }

    private func countButton(_ symbol: String, _ title: String, _ count: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol).accessibilityHidden(true)
                Text(title).font(.chein(.subhead, weight: .semibold))
                Spacer(minLength: 4)
                // A number only when there is something: never a zero.
                if count > 0 {
                    Text("\(count)").font(.chein(.subhead, weight: .medium)).foregroundStyle(L19CityPetPalette.mute)
                }
            }
            .foregroundStyle(L19CityPetPalette.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(L19CityPetPalette.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(CheinPressStyle(.card))
        .accessibilityLabel(count > 0 ? "\(title), \(count)" : title)
    }

    // MARK: Behaviour

    private enum ShelfState {
        case signedOut, loading, failed, finds([L19CityPetFind])
    }

    private var shelfState: ShelfState {
        if account == nil { return .signedOut }
        switch shelf {
        case .loading: return .loading
        case .empty: return .finds([])
        case .loaded(let finds): return .finds(finds)
        case .failed(let message): return message == L19CityPetSignedOut ? .signedOut : .failed
        }
    }

    private func startBreathing() {
        guard !reduceMotion, letter == nil, !breathing else { return }
        withAnimation(.easeInOut(duration: 1.7).repeatForever(autoreverses: true)) { breathing = true }
    }

    /// A non-repeating transaction replaces the repeating one, so the loop really ends.
    private func stopBreathing() {
        withTransaction(Transaction(animation: nil)) { breathing = false }
    }

    private func tapFigure() {
        guard question == nil else { return }
        if story != nil { said += 1 }
        poke += 1
        guard !reduceMotion else { return }
        // A small hop: squash, up, land.
        withAnimation(.spring(response: 0.16, dampingFraction: 0.7)) { squash = 0.9 }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.55).delay(0.1)) { hop = -26; squash = 1.05 }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6).delay(0.32)) { hop = 0; squash = 1 }
    }

    private func loadShelf() async {
        if let account { box = L19CityPetStore.shared.box(account) } else { box = L19CityPetBox() }
        guard let data, account != nil else {
            shelf = data == nil ? .empty : .failed(message: L19CityPetSignedOut)
            return
        }
        // Only the first read shows loading tiles; a reload after a stop keeps the present pictures until it answers.
        if case .loaded = shelf {} else { shelf = .loading }
        let fresh = await data.l19CityPetShelf()
        if Task.isCancelled { return }
        if case .failed(let message) = fresh, message != L19CityPetSignedOut, case .loaded = shelf { return }
        shelf = fresh
        storyChanged()
    }

    private func storyChanged() {
        defer { lastNextStop = story?.nextStop }
        guard let story, let account else {
            question = nil
            return
        }
        box = L19CityPetStore.shared.box(account)
        guard question == nil,
              let next = L19CityPetRules.question(stopsDone: story.stopsDone, askedAt: box.askedAt[story.themeID], done: Set(box.done))
        else { return }
        question = next
        askedPlace = L19CityPetRules.finishedStop(previousNext: lastNextStop, nextNow: story.nextStop)
        L19CityPetStore.shared.asked(theme: story.themeID, at: story.stopsDone, account: account)
        box = L19CityPetStore.shared.box(account)
    }

    private func answerQuestion(_ question: L19CityPetRules.Question, _ answer: L19CityPetRules.Answer) {
        guard let account, let story else { return }
        L19CityPetStore.shared.answer(question, answer, place: askedPlace, stop: story.stopsDone, account: account)
        askedPlace = nil
        box = L19CityPetStore.shared.box(account)
        self.question = nil
        poke += 1
    }

    private func skip(_ question: L19CityPetRules.Question) {
        askedPlace = nil
        if let account {
            L19CityPetStore.shared.skip(question, account: account)
            box = L19CityPetStore.shared.box(account)
        }
        self.question = nil
    }

    private func forget(_ memory: L19CityPetMemory) {
        guard let account else { return }
        L19CityPetStore.shared.forget(memory, account: account)
        box = L19CityPetStore.shared.box(account)
        poke += 1
    }

    private func forgetAll() {
        guard let account else { return }
        L19CityPetStore.shared.forgetAll(account: account)
        box = L19CityPetStore.shared.box(account)
    }

    private func writeLetter() {
        guard let story else { return }
        let new = L19CityPetLetter(day: L19CityPetRules.day(Date()), character: story.character, stopsDone: story.stopsDone,
                                   stopsTotal: story.stopsTotal, meters: data?.l19CityPetWalkedMeters(pageID: visit.pageID))
        if reduceMotion { letter = new } else { withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { letter = new } }
    }

    private func keep(_ new: L19CityPetLetter) {
        if let account {
            L19CityPetStore.shared.keep(new, account: account)
            box = L19CityPetStore.shared.box(account)
            kept += 1
        }
        if reduceMotion { letter = nil } else { withAnimation(.spring(response: 0.4, dampingFraction: 1)) { letter = nil } }
    }

    /// Live provider, else (Debug without a session) the fixture, else nothing.
    @MainActor static func source() -> L19CityPetData? {
        switch CheinData.source(L19CityPetData.self, page: "city-pet") {
        case .live(let live): return live
        case .sample:
            #if DEBUG
            return fixture
            #else
            return nil
            #endif
        case .unavailable: return nil
        }
    }

    #if DEBUG
    @MainActor private static let fixture = L19CityPetFixtureData()
    #endif
}

// MARK: - Pieces

/// The shelf is read again when the account or the stops done change.
private struct L19CityPetShelfKey: Equatable {
    let account: String?
    let stopsDone: Int?
}

enum L19CityPetSheet: String, Identifiable {
    case remember, letters, shelf
    var id: String { rawValue }
}

enum L19CityPetCopy {
    static let notStarted = CheinCopy(zh: "故事还没开始。去故事那边，我们出发吧。", en: "The story hasn't started. Go to Story and let's set off.")
    static let toStory = CheinCopy(zh: "去看故事", en: "Go to Story")
    static let more = CheinCopy(zh: "更多", en: "More")
    static let callItADay = CheinCopy(zh: "收工", en: "Call it a day")
    static let forgetAll = CheinCopy(zh: "全部忘掉", en: "Forget all")
    static let forgetAllAsk = CheinCopy(zh: "全部忘掉？", en: "Forget everything?")
    static let forgetAllDetail = CheinCopy(zh: "它会忘掉你说过的每一句。", en: "It forgets every answer you gave.")
    static let cancel = CheinCopy(zh: "取消", en: "Cancel")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let cabinet = CheinCopy(zh: "收藏柜", en: "Cabinet")
    static let empty = CheinCopy(zh: "柜子还空着", en: "The cabinet is empty")
    static let shelfFailed = CheinCopy(zh: "柜子没打开", en: "The cabinet didn't open")
    static let retry = CheinCopy(zh: "重试", en: "Try again")
    static let signInButton = CheinCopy(zh: "登录", en: "Sign in")
    static let all = { (count: Int, lang: CheinLang) -> String in lang == .en ? "All \(count)" : "全部 \(count)" }
    static let found = CheinCopy(zh: "找到的东西", en: "Found")
    static let signIn = CheinCopy(zh: "登录后，找到的东西会摆在这里", en: "Sign in and what you find goes here")
    static let remembers = CheinCopy(zh: "它记得", en: "It remembers")
    static let letters = CheinCopy(zh: "信", en: "Letters")
    static let skip = CheinCopy(zh: "不说", en: "Skip")
    static let forget = CheinCopy(zh: "忘掉", en: "Forget")
    static let onlyHere = CheinCopy(zh: "只存在这台手机里", en: "Only on this phone")
    static let nothingKept = CheinCopy(zh: "还没记住什么。走完一站，它偶尔会问一句。", en: "Nothing yet. After a stop it sometimes asks.")
    static let noLetters = CheinCopy(zh: "还没有信。走完一段，点「收工」。", en: "No letters yet. Tap “Call it a day” after a walk.")
    static let today = CheinCopy(zh: "今天的你", en: "You today")
    static let keep = CheinCopy(zh: "收进柜子", en: "Keep in the cabinet")
    static let done = CheinCopy(zh: "完成", en: "Done")
    static let letter = CheinCopy(zh: "收工信", en: "Day's letter")
    static let stopsOf = { (done: Int, total: Int, lang: CheinLang) -> String in
        lang == .en ? "\(done) of \(total) stops" : "\(total) 站去了 \(done) 站"
    }
}

/// `.pet`: a soft grey glow behind the figure, black at the top under the bar.
private struct L19CityPetGround: View {
    var body: some View {
        ZStack {
            RadialGradient(colors: [L19CityPetPalette.glowInner, L19CityPetPalette.glowMiddle, L19CityPetPalette.glowOuter],
                           center: UnitPoint(x: 0.5, y: 0.42), startRadius: 0, endRadius: 420)
            LinearGradient(colors: [Color.black, Color.black.opacity(0)], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.18))
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// `.shf`: one plank of the cabinet.
private struct L19CityPetPlank: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(LinearGradient(colors: [L19CityPetPalette.plankTop, L19CityPetPalette.plankMiddle, L19CityPetPalette.plankBottom],
                                 startPoint: .top, endPoint: .bottom))
            .frame(height: 9)
            .shadow(color: L19CityPetPalette.plankShadow, radius: 11, y: 14)
            .padding(.horizontal, 18)
            .accessibilityHidden(true)
    }
}

/// `.obj div`: a found thing in a white frame. Pictures keep their colour.
private struct L19CityPetFrame: View {
    let find: L19CityPetFind
    let tilt: Double

    var body: some View {
        CheinAsyncImage(url: find.picture.hasPrefix("https://") ? URL(string: find.picture) : nil) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            L19CityPetPalette.chip
        }
        .frame(width: 84, height: 94)
        .clipShape(RoundedRectangle(cornerRadius: 3))
        .padding(4)
        .background(L19CityPetPalette.frame, in: RoundedRectangle(cornerRadius: 6))
        .shadow(color: L19CityPetPalette.frameShadow, radius: 8, y: 8)
        .rotationEffect(.degrees(tilt), anchor: .bottom)
        .accessibilityElement()
        .accessibilityLabel(find.title)
        .accessibilityAddTraits(.isImage)
    }
}

/// `.obj div.e`: the one dashed empty place.
private struct L19CityPetEmptyPlace: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .strokeBorder(L19CityPetPalette.dashed, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            .frame(width: 92, height: 102)
    }
}

/// The bubble's tail.
private struct L19CityPetTail: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: B3

/// The 收工 letter: fixed sentences, real numbers, signed with the character's name. It comes up once.
private struct L19CityPetLetterView: View {
    let letter: L19CityPetLetter
    let figure: L19CityPetRules.Figure?
    let lang: CheinLang
    let reduceMotion: Bool
    /// 收进柜子, or 完成 for a guest, who has nowhere to keep it.
    var keepTitle: CheinCopy = L19CityPetCopy.keep
    /// nil when a kept letter is read again (信).
    var keep: (() -> Void)?

    var body: some View {
        let lines = L19CityPetRules.letter(letter, lang: lang)
        ScrollView {
            VStack(spacing: 0) {
                if let figure {
                    CheinPicture(L19CityPetRules.picture(figure, pose: .walk), mode: .fit)
                        .frame(width: 180, height: 212)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 40)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 10) {
                    Text(L19CityPetCopy.today.text(lang))
                        .font(.system(.subheadline, design: .serif, weight: .semibold))
                    Text(lines.first.joined(separator: "\n"))
                        .font(.system(.title3, design: .serif))
                        .lineSpacing(6)
                    Text(lines.second.joined(separator: "\n"))
                        .font(.system(.title3, design: .serif))
                        .lineSpacing(6)
                    Text(letter.character)
                        .font(.system(.body, design: .serif))
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(L19CityPetPalette.paperInk)
                .padding(.horizontal, 24)
                .padding(.top, 26)
                .padding(.bottom, 22)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(L19CityPetPalette.paper, in: RoundedRectangle(cornerRadius: 6))
                .overlay(alignment: .topTrailing) {
                    // Decorative (hidden from VoiceOver): the date shrinks to stay inside the stamp at large text sizes.
                    ZStack {
                        Circle().strokeBorder(L19CityPetPalette.postmark, lineWidth: 2)
                        Circle().strokeBorder(L19CityPetPalette.postmark, lineWidth: 1).padding(4)
                        Text(L19CityPetRules.postmark(letter.day))
                            .font(.chein(.footnote, weight: .bold))
                            .foregroundStyle(L19CityPetPalette.postmark)
                            .minimumScaleFactor(0.5)
                            .padding(8)
                    }
                        .frame(width: 66, height: 66)
                        .rotationEffect(.degrees(-14))
                        .opacity(0.8)
                        .padding(14)
                        .accessibilityHidden(true)
                }
                .rotationEffect(.degrees(reduceMotion ? 0 : -1.2))
                .shadow(color: L19CityPetPalette.paperShadow, radius: 30, y: 30)
                .padding(.horizontal, 20)
                .padding(.top, figure == nil ? 24 : -40)
                // One element that reads the letter's own text (no label replacing it).
                .accessibilityElement(children: .combine)

                if let keep {
                    Button(keepTitle.text(lang), action: keep)
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, 22)
                }
            }
            .padding(.bottom, 30)
        }
    }
}

// MARK: B2 and the kept letters

private struct L19CityPetSheetView: View {
    let which: L19CityPetSheet
    let box: L19CityPetBox
    let finds: [L19CityPetFind]
    let figure: L19CityPetRules.Figure?
    let lang: CheinLang
    let forget: (L19CityPetMemory) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var memories: [L19CityPetMemory] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch which {
                    case .remember: rememberList
                    case .letters: letterList
                    case .shelf: shelfGrid
                    }
                    if which != .shelf {
                        Text(L19CityPetCopy.onlyHere.text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(L19CityPetPalette.mute)
                            .padding(.horizontal, 20)
                            .padding(.top, 12)
                    }
                }
                .padding(.top, 6)
            }
            .navigationTitle(title)
            .navigationDestination(for: L19CityPetLetter.self) { letter in
                ZStack {
                    L19CityPetGround()
                    L19CityPetLetterView(letter: letter, figure: figure, lang: lang, reduceMotion: true, keep: nil)
                }
                .navigationTitle(L19CityPetRules.postmark(letter.day))
                .navigationBarTitleDisplayMode(.inline)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(L19CityPetCopy.close.text(lang))
                }
            }
            .background(L19CityPetPalette.sheet)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(L19CityPetPalette.sheet)
        .environment(\.colorScheme, .dark)
        .onAppear { memories = box.memories }
    }

    private var title: String {
        switch which {
        case .remember: L19CityPetCopy.remembers.text(lang)
        case .letters: L19CityPetCopy.letters.text(lang)
        case .shelf: L19CityPetCopy.found.text(lang)
        }
    }

    /// 全部 N: every find, in rows that wrap (the sheet scrolls up and down only).
    private var shelfGrid: some View {
        L19CityPetFlow(spacing: 14) {
            ForEach(Array(finds.enumerated()), id: \.element.id) { index, find in
                L19CityPetFrame(find: find, tilt: index % 3 == 0 ? -2.5 : index % 3 == 1 ? 1.5 : 0)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
    }

    @ViewBuilder private var rememberList: some View {
        if memories.isEmpty {
            placeholder(L19CityPetCopy.nothingKept.text(lang))
        } else {
            VStack(spacing: 0) {
                ForEach(memories) { memory in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L19CityPetRules.kept(memory)?.text(lang) ?? "")
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(L19CityPetPalette.ink)
                            Text(L19CityPetRules.said(memory).text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(L19CityPetPalette.mute)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Button(L19CityPetCopy.forget.text(lang)) {
                            forget(memory)
                            withAnimation(.easeOut(duration: 0.25)) { memories.removeAll { $0.id == memory.id } }
                        }
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(L19CityPetPalette.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: CheinSpace.hit)
                        .background(L19CityPetPalette.rowButton, in: Capsule())
                        .accessibilityLabel(CheinCopy(zh: "忘掉：", en: "Forget: ").text(lang) + (L19CityPetRules.kept(memory)?.text(lang) ?? ""))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .overlay(alignment: .top) {
                        if memory.id != memories.first?.id { L19CityPetPalette.rowLine.frame(height: 1) }
                    }
                }
            }
            .background(L19CityPetPalette.row, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
        }
    }

    @ViewBuilder private var letterList: some View {
        if box.letters.isEmpty {
            placeholder(L19CityPetCopy.noLetters.text(lang))
        } else {
            VStack(spacing: 0) {
                ForEach(box.letters) { letter in
                    NavigationLink(value: letter) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(L19CityPetRules.postmark(letter.day)) · \(letter.character)")
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(L19CityPetPalette.ink)
                        Text(L19CityPetRules.letter(letter, lang: lang).first.joined(separator: " "))
                            .font(.chein(.footnote))
                            .foregroundStyle(L19CityPetPalette.mute)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(minHeight: CheinSpace.hit)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                    }
                    .buttonStyle(CheinPressStyle(.row))
                    .overlay(alignment: .top) {
                        if letter.id != box.letters.first?.id { L19CityPetPalette.rowLine.frame(height: 1) }
                    }
                }
            }
            .background(L19CityPetPalette.row, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func placeholder(_ text: String) -> some View {
        Text(text)
            .font(.chein(.subhead))
            .foregroundStyle(L19CityPetPalette.mute)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 20)
            .padding(.top, 8)
    }
}

/// Chips and found things wrap onto the next line instead of scrolling sideways (iOS 17 `Layout`).
struct L19CityPetFlow: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.items {
                let size = subviews[index].sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
                subviews[index].place(at: CGPoint(x: x, y: y + row.height - size.height), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var items: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
            let needed = row.items.isEmpty ? size.width : row.width + spacing + size.width
            if !row.items.isEmpty && needed > width {
                rows.append(row)
                row = Row()
            }
            row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.items.append(index)
        }
        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}

#if DEBUG
#Preview("宠物 · 第六站") {
    L19CityPetScreen(visit: CheinCityShell.Visit(pageID: "orienteering", lang: .zh, story: CheinCityStory(
        themeID: "9914601", themeName: "白袜团长", chapter: "第二章", stopsDone: 6, stopsTotal: 8, nextStop: "嘉澜庭",
        character: "白袜团长", opening: "喵。你也是来找我的？先说好，下午三点我要去永嘉路墙根晒太阳。",
        questions: ["你到底有几个主人？", "这条街以前什么样？", "你最喜欢哪个弄堂？"],
        replies: ["喵……这个问题要用小鱼干来换。", "三条街，三个饭碗，一只猫。很合理吧？"]), show: { _ in }))
}

#Preview("宠物 · 故事没开始") {
    L19CityPetScreen(visit: CheinCityShell.Visit(pageID: "orienteering", lang: .zh, story: nil, show: { _ in }))
}
#endif
