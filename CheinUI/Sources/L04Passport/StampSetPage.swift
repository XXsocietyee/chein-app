import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

/// stamp-set 冬季·老城 — prototype `passport.js` (12-19 redesign): big count n / 12 + time left + thin bar; the
/// reward row with the numbered pin; chips 全部 / 已盖 / 未盖 (Garmin Earned / Available); the 12 pins on a staggered
/// honeycomb (middle column offset), earned lit, not-yet dim line art, a gold corner dot = merchant colour version
/// available; 隐藏款 "?" silhouette with the clue. Tap a pin → stamp detail as a type-D tall sheet.
/// States: normal, complete, complete-hidden, ended, signed-out, loading, sheet-base, sheet-merchant, sheet-empty,
/// sheet-hidden, sheet-hidden-found.
struct StampSetPage: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L04Session
    let state: String
    let bookID: String
    @State private var mode: String
    @State private var book: L04SeasonBook?
    @State private var filter = "all"
    @State private var pick: L04StampPick?
    @State private var rulesOpen = false
    @State private var share: L04SeasonShareCard?
    @State private var earn: L04SeasonStamp?
    @State private var appeared = false
    @State private var tick = 0
    private let source = L04SeasonSource.current

    init(state: String, params: [String: String] = [:]) {
        self.state = state
        self.bookID = params["id"] ?? "winter-old"
        _mode = State(initialValue: state)
    }

    private var guest: Bool { mode == "signed-out" }
    private var isSample: Bool { if case .sample = source { return true } else { return false } }

    private func load() async {
        switch source {
        case .unavailable:
            mode = "unavailable"
        case .sample:
            guard mode != "loading" else { return }
            book = L04SeasonSample.book(state: state)
            if let pre = Self.preset[state] {
                try? await Task.sleep(for: .milliseconds(450))
                pick = pre
            }
        case .live(let data):
            if !data.l04SeasonSignedIn { mode = "signed-out" } else if book == nil { mode = "loading" }
            switch await data.l04SeasonBook(id: bookID) {
            case .loaded(let value):
                book = value
                if data.l04SeasonSignedIn { withAnimation(CheinMotion.push) { mode = value.kind == .ended ? "ended" : "normal" } }
            case .empty: mode = "unavailable"
            case .failed: mode = "error"
            case .loading: break
            }
        }
    }

    /// The prototype's sheet-* states open the detail on arrival.
    private static let preset: [String: L04StampPick] = [
        "sheet-base": .stamp(2), "sheet-merchant": .stamp(1), "sheet-empty": .stamp(11),
        "sheet-hidden": .hidden, "sheet-hidden-found": .hidden
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                L04SeasonNav(
                    title: book?.name ?? L04SeasonCopy.title,
                    trailingSymbol: book == nil || guest ? nil : "square.and.arrow.up",
                    trailingLabel: L04SeasonCopy.share,
                    trailing: { if let book { share = .book(book) } }
                ) { session.pop() }
                if isSample && mode != "unavailable" { L04SeasonSampleNote() }
                content
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .background(L04SeasonGround())
        .task(id: tick) { await load() }
        .onAppear { if reduceMotion { appeared = true } else { withAnimation(CheinMotion.pop) { appeared = true } } }
        .l04Sheet(isPresented: $rulesOpen) { L04SeasonRulesSheet() }
        .sheet(item: $pick) { item in
            if let book {
                L04StampDetailSheet(book: book, pick: item, guest: guest, go: { stamp in
                    pick = nil
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(380))
                        earn = stamp
                    }
                }, open: { id, state, params in
                    pick = nil
                    session.open(id, state: state, params: params)
                }, say: { session.say($0) })
                .cheinPresentation(.tall)
            }
        }
        .sheet(item: $share) { card in
            L04SeasonShareSheet(card: card).cheinPresentation(.medium)
        }
        .fullScreenCover(item: $earn) { stamp in
            if let book {
                StampEarnCover(state: "locating", book: book, stamp: stamp) { earned in
                    earn = nil
                    guard earned, isSample, var updated = self.book,
                          let i = updated.stamps.firstIndex(where: { $0.number == stamp.number }) else { return }
                    updated.stamps[i].gotAt = L04SeasonCopy.justNow
                    withAnimation(CheinMotion.pop) { self.book = updated }
                }
            }
        }
    }

    @ViewBuilder private var content: some View {
        if mode == "loading" {
            L04SeasonSkeleton(cells: 6)
        } else if mode == "error" {
            L04SeasonStateBox(symbol: "exclamationmark.triangle", title: L04SeasonCopy.loadFailed, actionTitle: L04SeasonCopy.retry) { tick += 1 }
        } else if mode == "unavailable" {
            L04SeasonStateBox(symbol: "seal", title: L04SeasonCopy.unavailableNote, detail: L04SeasonCopy.emptyBody)
        } else if let book {
            bookBody(book)
        }
    }

    private func bookBody(_ book: L04SeasonBook) -> some View {
        let got = guest ? 0 : book.got
        let ended = mode == "ended" || book.kind == .ended
        return VStack(spacing: 0) {
            header(book, got: got, ended: ended)
            if !ended, let reward = book.reward { rewardRow(book, reward) }
            L04SeasonChips(items: [
                .init(id: "all", title: L04SeasonCopy.all, count: book.total),
                .init(id: "1", title: L04SeasonCopy.stamped, count: got),
                .init(id: "0", title: L04SeasonCopy.notYet, count: book.total - got)
            ], selection: $filter)
            .padding(.top, CheinSpace.side)
            hive(book)
            if let hidden = book.hidden {
                L04SeasonHeading(title: L04SeasonCopy.hidden, trailing: L04SeasonCopy.notOfTwelve)
                hiddenRow(hidden)
            }
            L04SeasonFairLine { rulesOpen = true }
                .padding(.top, CheinSpace.titleToContent)
            Text(L04SeasonCopy.goldFoot.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .l04Wrap()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, CheinSpace.side + 4)
                .padding(.top, CheinSpace.side + 2)
        }
    }

    // MARK: header (`.bp-shd`)

    private func header(_ book: L04SeasonBook, got: Int, ended: Bool) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text((ended ? L04SeasonCopy.pastSeason : L04SeasonCopy.thisSeason).text(lang) + " · " + L04SeasonCopy.stops(book.city, book.total).text(lang))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textTertiary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(got)")
                    .font(.chein(.largeTitle, weight: .heavy).monospacedDigit())
                    .scaleEffect(1.5, anchor: .bottomLeading)
                    .padding(.top, CheinRadius.m)
                    .padding(.trailing, CheinRadius.m)
                    .foregroundStyle(CheinColor.textPrimary)
                    .contentTransition(.numericText())
                Text("/ \(book.total)")
                    .font(.chein(.title2, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .accessibilityElement(children: .combine)
            HStack(spacing: CheinRadius.xs) {
                Label(book.left.text(lang), systemImage: "clock")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s - 2)
                    .padding(.vertical, 4)
                    .background(CheinColor.textPrimary.opacity(0.1), in: Capsule())
                Text(book.dates.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            L04SeasonBar(value: Double(got) / Double(max(book.total, 1)))
                .padding(.top, CheinRadius.xs)
            Text(progressLine(book, got: got, ended: ended).text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
        }
        .opacity(ended ? 0.8 : 1)
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.top, CheinRadius.s)
    }

    private func progressLine(_ book: L04SeasonBook, got: Int, ended: Bool) -> CheinCopy {
        if guest { return L04SeasonCopy.guestProgress }
        if book.complete { return book.hiddenFound ? L04SeasonCopy.completeGold : L04SeasonCopy.completeWhite }
        if ended { return L04SeasonCopy.endedNote }
        return L04SeasonCopy.toGo(book.total - got, next: book.next?.name ?? CheinCopy(zh: "", en: ""))
    }

    // MARK: reward row (`.bp-rwrow`)

    private func rewardRow(_ book: L04SeasonBook, _ reward: L04SeasonReward) -> some View {
        let complete = book.complete && !guest
        let gold = complete && book.hiddenFound
        let next = complete ? (gold ? "claim-gold" : "normal") : "locked"
        return L04Hit(haptic: .light) {
            session.open("set-reward", state: next, params: ["id": book.id])
        } label: {
            HStack(spacing: CheinRadius.s) {
                L04Pin(setID: book.id, kind: complete ? .reward(gold: gold) : .set(started: false), size: 64)
                VStack(alignment: .leading, spacing: 2) {
                    Text((complete ? L04SeasonCopy.claimPin : L04SeasonCopy.collectPin).text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04Wrap()
                    Text(L04SeasonCopy.rewardStock(reward).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l04Wrap()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if complete {
                    Text(L04SeasonCopy.ready.text(lang))
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinRadius.xs + 2)
                        .padding(.vertical, 4)
                        .background(L04SeasonTone.gold, in: Capsule())
                } else {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                }
            }
            .padding(.horizontal, CheinRadius.m - 2)
            .padding(.vertical, CheinRadius.s - 2)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side + 2)
    }

    // MARK: honeycomb (`.bp-hive`)

    private func hive(_ book: L04SeasonBook) -> some View {
        let shown = book.stamps.filter { stamp in
            let got = stamp.earned && !guest
            return filter == "all" || (filter == "1" ? got : !got)
        }
        let flat = filter != "all"
        let rows = stride(from: 0, to: shown.count, by: 3).map { Array(shown[$0..<min($0 + 3, shown.count)]) }
        return VStack(spacing: flat ? CheinSpace.side : CheinRadius.xs) {
            ForEach(Array(rows.enumerated()), id: \.offset) { rowIndex, row in
                HStack(alignment: .top, spacing: CheinRadius.s) {
                    ForEach(Array(row.enumerated()), id: \.element.id) { col, stamp in
                        cell(stamp, index: rowIndex * 3 + col)
                            .offset(y: flat || col != 1 ? 0 : 42)
                    }
                    if row.count < 3 {
                        ForEach(0..<(3 - row.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity) }
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side + 4)
        .padding(.top, CheinSpace.side + 2)
        .padding(.bottom, flat ? 0 : 42)
        .animation(reduceMotion ? nil : CheinMotion.glass, value: filter)
    }

    private func cell(_ stamp: L04SeasonStamp, index: Int) -> some View {
        let got = stamp.earned && !guest
        let merchantOn = got && stamp.merchantUnlocked
        return L04Hit(haptic: .light) { pick = .stamp(stamp.number) } label: {
            VStack(spacing: 2) {
                L04Pin(number: stamp.number, hasMerchant: stamp.merchant != nil, kind: merchantOn ? .merchant : (got ? .base : .empty), size: 96)
                    .overlay(alignment: .topTrailing) {
                        if stamp.merchant != nil && !merchantOn {
                            Circle()
                                .fill(L04SeasonTone.gold)
                                .frame(width: 10, height: 10)
                                .overlay(Circle().stroke(CheinColor.settingsGround, lineWidth: 2))
                                .offset(x: -6, y: 6)
                        }
                    }
                Text(stamp.name.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(got ? CheinColor.textPrimary : CheinColor.textSecondary)
                    .lineLimit(1)
                Text(got ? dayOnly(stamp.gotAt) : L04SeasonCopy.notYet.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .frame(maxWidth: .infinity)
            .scaleEffect(appeared ? 1 : 0.8)
            .opacity(appeared ? 1 : 0)
            .animation(reduceMotion ? nil : CheinMotion.pop.delay(Double(index) * 0.03), value: appeared)
        }
        .accessibilityLabel(Text(stamp.name.text(lang) + " " + (got ? L04SeasonCopy.stamped : L04SeasonCopy.notYet).text(lang)
            + (merchantOn ? " · " + L04SeasonCopy.merchantColour.text(lang) : "")))
    }

    private func dayOnly(_ at: CheinCopy?) -> String {
        guard let at else { return "" }
        let parts = at.text(lang).split(separator: " ")
        if lang == .en, parts.count >= 2 { return String(parts[0]) + " " + String(parts[1]) }
        return parts.first.map(String.init) ?? ""
    }

    // MARK: hidden (`.bp-hid`)

    private func hiddenRow(_ hidden: L04SeasonHidden) -> some View {
        let found = hidden.foundAt != nil && !guest
        return L04Hit(haptic: .light) { pick = .hidden } label: {
            HStack(spacing: CheinSpace.side) {
                L04Pin(kind: found ? .hiddenFound : .hidden, size: 112)
                VStack(alignment: .leading, spacing: 4) {
                    Text((found ? hidden.name : L04SeasonCopy.notFound).text(lang))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(found
                         ? L04SeasonCopy.hiddenFound(hidden.foundAt ?? CheinCopy(zh: "", en: ""), hidden.people).text(lang)
                         : L04SeasonCopy.cluePrefix.text(lang) + hidden.hint.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l04Wrap()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, CheinSpace.side + 4)
        }
    }
}

/// Which pin the detail sheet shows.
enum L04StampPick: Identifiable, Hashable {
    case stamp(Int)
    case hidden

    var id: String {
        switch self {
        case .stamp(let n): return "s\(n)"
        case .hidden: return "hidden"
        }
    }
}

// MARK: - Stamp detail · D tall sheet

/// Stamp detail (Garmin badge detail): big pin (base + merchant side by side when there is a merchant version),
/// earned date + how, merchant version row, 同一册的其他印章. Large title, round ×, share as the lead button, pinned dock.
struct L04StampDetailSheet: View {
    let book: L04SeasonBook
    let pick: L04StampPick
    let guest: Bool
    let go: (L04SeasonStamp) -> Void
    let open: (String, String, [String: String]) -> Void
    let say: (CheinCopy) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @State private var shareCard: L04SeasonShareCard?

    var body: some View {
        Group {
            switch pick {
            case .hidden:
                if let hidden = book.hidden { hiddenSheet(hidden) }
            case .stamp(let n):
                if let stamp = book.stamps.first(where: { $0.number == n }) { stampSheet(stamp) }
            }
        }
        .sheet(item: $shareCard) { card in
            L04SeasonShareSheet(card: card).cheinPresentation(.medium)
        }
    }

    private func share(_ card: L04SeasonShareCard) { shareCard = card }

    private func hiddenSheet(_ hidden: L04SeasonHidden) -> some View {
        let found = hidden.foundAt != nil && !guest
        return CheinTallSheet(
            title: (found ? hidden.name : L04SeasonCopy.hidden).text(lang),
            subtitle: L04SeasonCopy.hiddenSub(book.name).text(lang)
        ) {
            VStack(alignment: .leading, spacing: 0) {
                L04Pin(kind: found ? .hiddenFound : .hidden, size: 220)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, CheinRadius.s)
                whenBlock(
                    found ? (hidden.foundAt ?? L04SeasonCopy.hidden) : L04SeasonCopy.nobodyKnows,
                    found ? L04SeasonCopy.hiddenWhere(hidden.people) : L04SeasonCopy.silhouette
                )
                if found {
                    infoRow("star", L04SeasonCopy.goldUpgrade, L04SeasonCopy.goldUpgradeBody)
                } else {
                    infoRow("sparkle", L04SeasonCopy.clue, hidden.hint)
                    infoRow("gift", L04SeasonCopy.whatIfFound, L04SeasonCopy.whatIfFoundBody)
                }
                related(skip: nil)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        } dock: {
            if found {
                CheinButton(L04SeasonCopy.shareImage.text(lang)) {
                    share(L04SeasonShareCard(title: hidden.name, pin: L04Pin(kind: .hiddenFound, size: 96)))
                }
            } else {
                CheinButton(L04SeasonCopy.gotIt.text(lang)) { dismiss() }
            }
        }
    }

    private func stampSheet(_ stamp: L04SeasonStamp) -> some View {
        let got = stamp.earned && !guest
        let merchantOn = got && stamp.merchantUnlocked
        let card = L04SeasonShareCard(
            title: CheinCopy(zh: stamp.name.zh + " · " + book.name.zh, en: stamp.name.en + " · " + book.name.en),
            pin: L04Pin(number: stamp.number, hasMerchant: stamp.merchant != nil, kind: merchantOn ? .merchant : .base, size: 96)
        )
        return CheinTallSheet(
            title: stamp.name.text(lang),
            subtitle: L04SeasonCopy.nth(book.name, stamp.number, book.total).text(lang),
            legal: nil
        ) {
            if got {
                CheinRoundButton(systemName: "square.and.arrow.up", label: L04SeasonCopy.share.text(lang)) { share(card) }
            }
        } content: {
            VStack(alignment: .leading, spacing: 0) {
                art(stamp, got: got, merchantOn: merchantOn)
                if got {
                    whenBlock(stamp.gotAt ?? L04SeasonCopy.stamped, L04SeasonCopy.earnedHow(stamp.station, stamp.people))
                } else {
                    whenBlock(L04SeasonCopy.notStamped, L04SeasonCopy.goStamp(stamp.station))
                }
                sectionTitle(L04SeasonCopy.merchantColour)
                merchantRow(stamp, merchantOn: merchantOn)
                Text(L04SeasonCopy.merchantNote.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap()
                    .padding(.horizontal, 4)
                related(skip: stamp.number)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.side)
        } dock: {
            if got {
                VStack(spacing: CheinPresentationStyle.pillGap) {
                    CheinButton(L04SeasonCopy.shareImage.text(lang)) { share(card) }
                    CheinButton(L04SeasonCopy.viewOnMap.text(lang), kind: .secondary, haptic: .light) {
                        say(L04SeasonCopy.markedOnMap(stamp.station))
                    }
                }
            } else if guest {
                CheinButton(L04SeasonCopy.login.text(lang)) { open(CheinLink.to("login"), "normal", [:]) }
            } else {
                CheinButton(L04SeasonCopy.goTo(stamp.station).text(lang)) { go(stamp) }
            }
        }
    }

    @ViewBuilder
    private func art(_ stamp: L04SeasonStamp, got: Bool, merchantOn: Bool) -> some View {
        if stamp.merchant != nil {
            HStack(alignment: .top, spacing: 22) {
                figure(L04Pin(number: stamp.number, kind: got ? .base : .empty, size: 150),
                       L04SeasonCopy.base.text(lang) + (got ? "" : " · " + L04SeasonCopy.notYet.text(lang)))
                figure(L04Pin(number: stamp.number, hasMerchant: true, kind: merchantOn ? .merchant : .empty, size: 150),
                       L04SeasonCopy.merchantColour.text(lang) + (merchantOn ? "" : " · " + L04SeasonCopy.notUnlocked.text(lang)))
                    .opacity(merchantOn ? 1 : 0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, CheinRadius.s)
        } else {
            L04Pin(number: stamp.number, kind: got ? .base : .empty, size: 220)
                .frame(maxWidth: .infinity)
                .padding(.vertical, CheinRadius.s)
        }
    }

    private func figure(_ pin: L04Pin, _ caption: String) -> some View {
        VStack(spacing: CheinRadius.xs + 2) {
            pin
            Text(caption)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
        }
    }

    private func whenBlock(_ title: CheinCopy, _ detail: CheinCopy) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.text(lang))
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(detail.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
        .padding(.bottom, CheinRadius.m - 2)
        .accessibilityElement(children: .combine)
    }

    private func sectionTitle(_ title: CheinCopy) -> some View {
        Text(title.text(lang))
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textTertiary)
            .padding(.horizontal, 4)
            .padding(.top, CheinRadius.m - 2)
            .padding(.bottom, CheinRadius.xs)
    }

    private func infoRow(_ symbol: String, _ title: CheinCopy, _ body: CheinCopy) -> some View {
        HStack(alignment: .top, spacing: CheinRadius.s) {
            Image(systemName: symbol)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(body.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
                    .l04Wrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, CheinRadius.m - 2)
        .padding(.vertical, CheinRadius.s)
        .background(CheinPresentationStyle.fieldFill, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.bottom, CheinRadius.xs)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func merchantRow(_ stamp: L04SeasonStamp, merchantOn: Bool) -> some View {
        if let merchant = stamp.merchant {
            HStack(spacing: CheinRadius.s) {
                L04Pin(number: stamp.number, hasMerchant: true, kind: merchantOn ? .merchant : .empty, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text((merchantOn ? L04SeasonCopy.unlocked(merchant.name) : L04SeasonCopy.locked(merchant.name)).text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text((merchantOn ? L04SeasonCopy.unlockedAt(merchant.unlockedAt ?? CheinCopy(zh: "", en: "")) : L04SeasonCopy.merchantHow).text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l04Wrap()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !merchantOn {
                    Button(L04SeasonCopy.viewShop.text(lang)) {
                        open(CheinLink.to("poi-detail"), "normal", ["id": "p1"])
                    }
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinRadius.s)
                    .frame(minHeight: CheinHit.minimum - 10)
                    .background(CheinColor.secondaryFill, in: Capsule())
                    .frame(minHeight: CheinHit.minimum)
                }
            }
            .padding(.horizontal, CheinRadius.m - 2)
            .padding(.vertical, CheinRadius.s)
            .background(CheinPresentationStyle.fieldFill, in: CheinRadius.continuous(CheinRadius.m))
            .padding(.bottom, CheinRadius.xs)
        } else {
            infoRow("info.circle", L04SeasonCopy.noMerchant, L04SeasonCopy.baseOnly)
        }
    }

    private func related(skip: Int?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle(L04SeasonCopy.otherStamps)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: CheinRadius.m - 2) {
                    ForEach(book.stamps.filter { $0.number != skip }) { other in
                        let got = other.earned && !guest
                        VStack(spacing: 4) {
                            L04Pin(number: other.number, hasMerchant: other.merchant != nil,
                                   kind: got ? (other.merchantUnlocked ? .merchant : .base) : .empty, size: 58)
                            Text(other.name.text(lang))
                                .font(.chein(.caption))
                                .foregroundStyle(CheinColor.textTertiary)
                                .lineLimit(1)
                        }
                        .frame(width: 64)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 2)
                .padding(.bottom, 6)
            }
        }
    }
}
