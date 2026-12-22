import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// passport-sets 季节印章 — prototype `passport.js` (12-19 owner redesign: dark, badge-led, no cards).
/// Season header with the book's pin + time left + thin progress; 最近盖到 row of large pins; filter chips
/// 全部 / 限时 / 常驻 / 已结束; each book as one big pin with its progress on the pin. Ended books dim, a book not
/// started is a line-art silhouette, signed-out shows every book as a silhouette and a 登录 button.
/// States: normal, loading, empty, error, signed-out.
struct SeasonSetsPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L04Session
    @State private var mode: String
    @State private var shelf: L04SeasonShelf?
    @State private var filter = "all"
    @State private var rulesOpen = false
    @State private var notify = false
    @State private var tick = 0
    @State private var appeared = false
    private let source = L04SeasonSource.current

    init(state: String) {
        _mode = State(initialValue: state)
    }

    private var guest: Bool { mode == "signed-out" }
    private var isSample: Bool { if case .sample = source { return true } else { return false } }

    private func load() async {
        switch source {
        case .unavailable:
            mode = "unavailable"
        case .sample:
            if mode == "normal" || mode == "signed-out" { shelf = L04SeasonSample.shelf }
        case .live(let data):
            guard data.l04SeasonSignedIn else {
                mode = "signed-out"
                if case .loaded(let value) = await data.l04SeasonShelf() { shelf = value }
                return
            }
            if shelf == nil { mode = "loading" }
            switch await data.l04SeasonShelf() {
            case .loaded(let value):
                shelf = value
                withAnimation(CheinMotion.push) { mode = value.sets.isEmpty ? "empty" : "normal" }
            case .empty: mode = "empty"
            case .failed: mode = "error"
            case .loading: break
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                L04SeasonNav(title: L04SeasonCopy.title, trailingSymbol: "info.circle", trailingLabel: L04SeasonCopy.fairRules, trailing: { rulesOpen = true }) {
                    session.pop()
                }
                if isSample && mode != "unavailable" { L04SeasonSampleNote() }
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(L04SeasonGround())
        .task(id: tick) { await load() }
        .l04Sheet(isPresented: $rulesOpen) { L04SeasonRulesSheet() }
        .onAppear { if reduceMotion { appeared = true } else { withAnimation(CheinMotion.pop.delay(0.05)) { appeared = true } } }
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case "loading":
            L04SeasonSkeleton(cells: 4)
        case "error":
            L04SeasonStateBox(symbol: "exclamationmark.triangle", title: L04SeasonCopy.loadFailed, actionTitle: L04SeasonCopy.retry) {
                if case .live = source { tick += 1 } else { withAnimation(CheinMotion.push) { mode = "normal" } }
            }
        case "unavailable":
            L04SeasonStateBox(symbol: "seal", title: L04SeasonCopy.unavailableNote, detail: L04SeasonCopy.emptyBody)
        case "empty":
            empty
        default:
            if let shelf { shelfBody(shelf) }
        }
    }

    private var empty: some View {
        VStack(spacing: CheinRadius.xs) {
            L04Pin(kind: .hidden, size: 132)
            Text(L04SeasonCopy.emptyTitle.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .l04Wrap(.center)
                .padding(.top, CheinRadius.s)
            Text(L04SeasonCopy.emptyBody.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textTertiary)
                .l04Wrap(.center)
            // Local reminder toggle only: there is no server subscription endpoint (see handoff).
            CheinButton(notify ? L04SeasonCopy.notifyOn.text(lang) : L04SeasonCopy.notifyMe.text(lang), enabled: !notify, haptic: .light) {
                notify = true
                session.say(L04SeasonCopy.notifyOn)
            }
            .frame(maxWidth: 220)
            .padding(.top, CheinRadius.s)
            L04SeasonFairLine { rulesOpen = true }
                .padding(.top, CheinSpace.titleToContent)
        }
        .padding(.top, CheinSpace.sectionTop + 10)
        .padding(.horizontal, CheinSpace.side)
    }

    private func shelfBody(_ shelf: L04SeasonShelf) -> some View {
        VStack(spacing: 0) {
            if let current = shelf.current { hero(current) }
            if !guest && !shelf.recent.isEmpty, let current = shelf.current {
                L04SeasonHeading(title: L04SeasonCopy.recent)
                recentRow(shelf.recent, book: current)
            }
            L04SeasonHeading(title: L04SeasonCopy.books)
            L04SeasonChips(items: chipItems(shelf.sets), selection: $filter)
            wall(shelf.sets)
            L04SeasonFairLine { rulesOpen = true }
                .padding(.top, CheinSpace.titleToContent)
            Text(L04SeasonCopy.endedFoot.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .l04Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.top, CheinSpace.side + 2)
        }
    }

    // MARK: season header (`.bp-season`)

    private func hero(_ book: L04SeasonBook) -> some View {
        VStack(spacing: CheinRadius.xs) {
            L04Hit(haptic: .light) { openSet(book.id) } label: {
                L04Pin(setID: book.id, kind: .set(started: !guest), size: 176)
                    .shadow(color: L04SeasonTone.red.opacity(guest ? 0 : 0.35), radius: 40)
                    .scaleEffect(appeared ? 1 : 0.86)
                    .opacity(appeared ? 1 : 0)
            }
            .accessibilityLabel(Text(book.name.text(lang)))
            Text(L04SeasonCopy.thisSeason.text(lang) + " · " + book.city.text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
                .padding(.top, CheinRadius.xs)
            Text(book.name.text(lang))
                .font(.chein(.title1, weight: .heavy))
                .foregroundStyle(CheinColor.textPrimary)
            HStack(spacing: CheinRadius.xs) {
                timeChip(book.left)
                Text(book.dates.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            if guest {
                Text(L04SeasonCopy.guestLine.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l04Wrap(.center)
                    .padding(.top, CheinRadius.xs)
                CheinButton(L04SeasonCopy.login.text(lang)) { session.open(CheinLink.to("login")) }
                    .frame(maxWidth: 200)
                    .padding(.top, CheinRadius.xs)
            } else {
                HStack(spacing: CheinRadius.s) {
                    L04SeasonBar(value: Double(book.got) / Double(max(book.total, 1)))
                    (Text("\(book.got)").font(.chein(.subhead, weight: .bold)).foregroundColor(CheinColor.textPrimary)
                        + Text(" / \(book.total)").font(.chein(.subhead)).foregroundColor(CheinColor.textTertiary))
                        .monospacedDigit()
                }
                .padding(.horizontal, CheinSpace.sectionTop + 10)
                .padding(.top, CheinRadius.xs)
                if !book.complete {
                    Text(L04SeasonCopy.nMore(book.total - book.got).text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l04Wrap(.center)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinRadius.s)
        .accessibilityElement(children: .contain)
    }

    private func timeChip(_ text: CheinCopy) -> some View {
        Label(text.text(lang), systemImage: "clock")
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinRadius.s - 2)
            .padding(.vertical, 4)
            .background(CheinColor.textPrimary.opacity(0.1), in: Capsule())
    }

    // MARK: 最近盖到 (`.bp-recent`)

    private func recentRow(_ stamps: [L04SeasonStamp], book: L04SeasonBook) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: CheinSpace.side + 2) {
                ForEach(stamps) { stamp in
                    L04Hit(haptic: .light) { openSet(book.id) } label: {
                        VStack(spacing: 4) {
                            L04Pin(number: stamp.number, hasMerchant: stamp.merchant != nil, kind: stamp.merchantUnlocked ? .merchant : .base, size: 92)
                            Text(stamp.name.text(lang))
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .lineLimit(1)
                            Text(dayOnly(stamp.gotAt))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                        }
                        .frame(width: 96)
                    }
                    .accessibilityLabel(Text(stamp.name.text(lang)))
                }
            }
            .padding(.horizontal, CheinSpace.side + 4)
        }
    }

    private func dayOnly(_ at: CheinCopy?) -> String {
        guard let at else { return "" }
        let text = at.text(lang)
        if lang == .en {
            let parts = text.split(separator: " ")
            return parts.count >= 2 ? String(parts[0]) + " " + String(parts[1]) : text
        }
        return String(text.split(separator: " ").first ?? Substring(text))
    }

    // MARK: books (`.bp-wall`)

    private func chipItems(_ sets: [L04SeasonSetSummary]) -> [L04SeasonChips.Item] {
        let n = { (k: L04SeasonKind) in sets.filter { $0.kind == k }.count }
        return [
            .init(id: "all", title: L04SeasonCopy.all, count: sets.count),
            .init(id: L04SeasonKind.limited.rawValue, title: L04SeasonCopy.limited, count: n(.limited)),
            .init(id: L04SeasonKind.always.rawValue, title: L04SeasonCopy.always, count: n(.always)),
            .init(id: L04SeasonKind.ended.rawValue, title: L04SeasonCopy.ended, count: n(.ended))
        ]
    }

    private func wall(_ sets: [L04SeasonSetSummary]) -> some View {
        let shown = sets.filter { filter == "all" || $0.kind.rawValue == filter }
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: CheinSpace.side), GridItem(.flexible(), spacing: CheinSpace.side)], spacing: CheinSpace.titleToContent) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, set in
                setBadge(set, index: index)
            }
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.top, CheinSpace.side)
        .animation(reduceMotion ? nil : CheinMotion.glass, value: filter)
    }

    private func kindText(_ kind: L04SeasonKind) -> CheinCopy {
        switch kind {
        case .limited: return L04SeasonCopy.limited
        case .always: return L04SeasonCopy.always
        case .ended: return L04SeasonCopy.ended
        }
    }

    private func setBadge(_ set: L04SeasonSetSummary, index: Int) -> some View {
        let started = !guest && set.got > 0
        return L04Hit(haptic: .light) { openSet(set.id, ended: set.kind == .ended) } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .bottom) {
                    L04Pin(setID: set.id, kind: .set(started: started), size: 118)
                    if !guest {
                        Text(set.done ? L04SeasonCopy.complete.text(lang) : "\(set.got)/\(set.total)")
                            .font(.chein(.caption, weight: .bold).monospacedDigit())
                            .foregroundStyle(set.done ? CheinColor.primaryText : CheinColor.textPrimary)
                            .padding(.horizontal, CheinRadius.xs + 2)
                            .padding(.vertical, 3)
                            .background(set.done ? L04SeasonTone.gold : CheinColor.surface, in: Capsule())
                            .offset(y: 8)
                    }
                }
                .padding(.bottom, CheinRadius.xs)
                Text(set.name.text(lang))
                    .font(.chein(.subhead, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l04Wrap(.center)
                Text(set.when.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap(.center)
                if set.hasHidden {
                    Text(L04SeasonCopy.hasHidden.text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(L04SeasonTone.gold)
                }
            }
            .frame(maxWidth: .infinity)
            .opacity(set.kind == .ended ? 0.55 : 1)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 12)
            .animation(reduceMotion ? nil : CheinMotion.pop.delay(Double(index) * 0.05), value: appeared)
        }
        .accessibilityLabel(Text(set.name.text(lang) + "，" + kindText(set.kind).text(lang) + (guest ? "" : "，\(set.got) / \(set.total)")))
    }

    private func openSet(_ id: String, ended: Bool = false) {
        // Only books the source can open in full; in the sample only 冬季·老城 has stamps (others are listed only).
        let state = guest ? "signed-out" : (ended ? "ended" : "normal")
        session.open("stamp-set", state: state, params: ["id": id])
    }
}
