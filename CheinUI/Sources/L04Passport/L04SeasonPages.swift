import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(CoreImage)
import CoreImage
import CoreImage.CIFilterBuiltins
#endif

// passport-sets (Garmin badges + WHOOP filters + Mindvalley recent row), stamp-set (season header, earned / not
// yet filter, staggered enamel pins, type-D stamp sheet) and set-reward (numbered pin / postcard, pickup pass) —
// proto bets-passport/passport.js, 12-19 badge-led redesign. Pushes go through the lane session (system back).

// MARK: - passport-sets

struct L04PassportSetsPage: View {
    let state: String
    @State var filter = 0
    @State var rules = false
    @EnvironmentObject private var session: L04Session
    @Environment(\.cheinLang) private var lang

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L04SeasonLive.samples("passport-sets") }
    private var guest: Bool { state == "signed-out" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L04Header(title: CheinCopy(zh: "季节印章", en: "Season stamps"))
                content
            }
            .padding(.bottom, 40)
        }
        .l04Fill(CheinColor.ground)
        .toolbar {
            ToolbarItem(placement: .l04Trail) {
                Button { rules = true } label: { Image(systemName: "info.circle").foregroundStyle(CheinColor.textPrimary) }
                    .accessibilityLabel(Text(t("公平规则", "Fair rules")))
            }
        }
        .cheinSheet(isPresented: $rules) { L04RulesSheet() }
    }

    @ViewBuilder private var content: some View {
        if !samples {
            CheinUnavailable()
        } else {
            switch state {
            case "loading": L04SeasonSkeleton()
            case "error":
                L04StateBox(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "印章册没有读到", en: "Couldn't load the stamp books"),
                            detail: L04Copy.networkAgain, actionTitle: CheinCopy(zh: "重试", en: "Try again"), style: .halo) { session.open("passport-sets") }
            case "empty":
                VStack(spacing: 10) {
                    L04SeasonBadge(glyph: "?", kind: .hidden, size: 132)
                    Text(t("还没有季节印章", "No season stamps yet")).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
                    Text(t("上新时通知你", "We'll tell you when one opens")).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
                    CheinCapsuleButton(t("开启上新提醒", "Turn on reminders"), haptic: .light) {
                        session.say(CheinCopy(zh: "上新时会提醒你", en: "We'll remind you when one opens"))
                    }
                    .fixedSize()
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 40)
                .padding(.bottom, 28)
                L04FairRow { rules = true }
            default:
                hero
                if !guest { recent }
                CheinSealSectionHeader(t("印章册", "Stamp books"))
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 30)
                CheinSegmentedChoice(t("筛选", "Filter"), selection: $filter, options: [
                    (0, t("全部 \(books.count)", "All \(books.count)")),
                    (1, t("限时 \(count(.limited))", "Limited \(count(.limited))")),
                    (2, t("常驻 \(count(.always))", "Always \(count(.always))")),
                    (3, t("已结束 \(count(.ended))", "Ended \(count(.ended))"))
                ])
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 12)
                wall
                    .padding(.top, 22)
                L04FairRow { rules = true }
                    .padding(.top, 28)
            }
        }
    }

    private var books: [L04SeasonBook] { L04SeasonSample.books }
    private func count(_ kind: L04SeasonBook.Kind) -> Int { books.filter { $0.kind == kind }.count }

    private var hero: some View {
        let got = L04SeasonSample.gotCount
        let total = L04SeasonSample.total
        return Button { session.open(guest ? "login" : "stamp-set") } label: {
            VStack(spacing: 4) {
                L04SeasonBadge(glyph: "园", kind: guest ? .setLine : .set, size: 168)
                    .background {
                        if !guest {
                            Circle()
                                .fill(RadialGradient(colors: [CheinColor.collectionInk.opacity(0.32), .clear], center: .center, startRadius: 0, endRadius: 120))
                                .frame(width: 240, height: 240)
                        }
                    }
                    .padding(.bottom, 10)
                Text(t("本季限定 · 上海", "This season · Shanghai")).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.accent)
                Text(L04SeasonSample.name).font(.cheinSerif(30, relativeTo: .title)).foregroundStyle(CheinColor.textPrimary)
                    .padding(.vertical, 2)
                HStack(spacing: 10) {
                    L04MetaChip(text: t("还剩 72 天", "72 days left"))
                    Text(L04SeasonSample.from + " – " + L04SeasonSample.to).font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                }
                .padding(.top, 6)
                if guest {
                    Text(t("登录后记录进度", "Sign in to keep your progress")).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary).padding(.top, 6)
                    Text(t("登录", "Sign in"))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, 24)
                        .frame(minHeight: 44)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .padding(.top, 10)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("\(got)").font(.cheinSealNumber(size: 44)).foregroundStyle(CheinColor.textPrimary)
                        Text("/ \(total)").font(.chein(.body)).foregroundStyle(CheinColor.textSecondary)
                    }
                    .padding(.top, 14)
                    .padding(.bottom, 10)
                    L04SeasonSeals(glyphs: L04SeasonSample.glyphs, got: got)
                    Text(t("再盖 \(total - got) 枚 · 领限量编号徽章", "\(total - got) more · claim a numbered pin"))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.top, 12)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, CheinSpace.side)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinCard)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var recent: some View {
        let stamps = Array(L04SeasonSample.stamps.filter { $0.got != nil }.suffix(5).reversed())
        return VStack(alignment: .leading, spacing: 12) {
            CheinSealSectionHeader(t("最近盖到", "Stamped lately"), more: t("全部", "All")) { session.open("stamp-set") }
                .padding(.horizontal, CheinSpace.side)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    ForEach(stamps) { stamp in
                        Button { session.open("stamp-set") } label: {
                            VStack(spacing: 4) {
                                L04SeasonBadge(stamp: stamp, got: true, size: 92)
                                Text(stamp.name).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary).padding(.top, 4)
                                Text(stamp.date ?? "").font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                            }
                            .frame(width: 96)
                        }
                        .buttonStyle(.cheinCard)
                        .accessibilityLabel(Text(stamp.name))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.vertical, 4)
            }
        }
        .padding(.top, 30)
    }

    private var shownBooks: [L04SeasonBook] {
        switch filter {
        case 1: books.filter { $0.kind == .limited }
        case 2: books.filter { $0.kind == .always }
        case 3: books.filter { $0.kind == .ended }
        default: books
        }
    }

    private var wall: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 22) {
            ForEach(shownBooks) { book in
                L04BookBadge(book: book, guest: guest) {
                    if book.id == "winter-old" {
                        session.open("stamp-set")
                    } else if book.kind == .ended {
                        session.open("stamp-set", state: "ended")
                    } else {
                        session.say(CheinCopy(zh: "\(book.name) · \(book.got) / \(book.total)", en: "\(book.name) · \(book.got) / \(book.total)"))
                    }
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// `.bp-sb`: one book as a big badge with its progress on the badge.
struct L04BookBadge: View {
    let book: L04SeasonBook
    let guest: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    private var started: Bool { !guest && book.got > 0 }

    private var caption: String {
        let pct = book.total > 0 ? Int((Double(book.got) / Double(book.total) * 100).rounded()) : 0
        switch book.kind {
        case .always where !book.done: return book.got > 0 ? "常驻 · \(pct)%" : "常驻 · 还没开始"
        case .limited: return book.when.components(separatedBy: " · ").last ?? book.when
        default: return book.when.replacingOccurrences(of: "常驻 · ", with: "")
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                L04SeasonBadge(glyph: book.glyph, kind: started ? .set : .setLine, size: 118)
                    .overlay(alignment: .bottom) {
                        if !guest {
                            Text(book.done ? CheinCopy(zh: "已集齐", en: "Complete").text(lang) : "\(book.got)/\(book.total)")
                                .font(.chein(.caption, weight: .bold))
                                .monospacedDigit()
                                .foregroundStyle(book.kind == .ended ? CheinColor.textSecondary : (book.done ? CheinColor.d20Ink : CheinColor.primaryText))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(book.kind == .ended ? CheinColor.strong : (book.done ? CheinColor.d20Light : CheinColor.primaryFill), in: Capsule())
                                .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
                                .offset(y: 6)
                        }
                    }
                    .padding(.bottom, 8)
                Text(book.name).font(.chein(.body, weight: .bold)).foregroundStyle(CheinColor.textPrimary).multilineTextAlignment(.center)
                Text(caption).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                if book.hidden {
                    Text(CheinCopy(zh: "含隐藏款", en: "Has a hidden stamp").text(lang)).font(.chein(.caption)).foregroundStyle(CheinColor.d20Light)
                }
            }
            .frame(maxWidth: .infinity)
            .opacity(book.kind == .ended ? 0.5 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinCard)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(book.name)，\(guest ? "" : "\(book.got) / \(book.total)")"))
    }
}

// MARK: - stamp-set

struct L04StampPick: Identifiable, Hashable {
    /// Stop index into the book, or nil for the hidden variant.
    let stop: Int?
    var id: String { stop.map(String.init) ?? "h" }
}

struct L04StampSetPage: View {
    let state: String
    @State var filter = 0
    @State var pick: L04StampPick?
    @State var rules = false
    @State var earn = false
    @State var opened = false
    @EnvironmentObject private var session: L04Session
    @Environment(\.cheinLang) private var lang

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L04SeasonLive.samples("stamp-set") }
    private var guest: Bool { state == "signed-out" }
    private var complete: Bool { state == "complete" || state == "complete-hidden" }
    private var foundHidden: Bool { state == "complete-hidden" || state == "sheet-hidden-found" }
    private var ended: Bool { state == "ended" }

    private var stamps: [L04SeasonStamp] {
        L04SeasonSample.stamps.map { stamp in
            var next = stamp
            if complete && next.got == nil { next.got = "12月18日 16:20" }
            return next
        }
    }

    private var got: Int { guest ? 0 : stamps.filter { $0.got != nil }.count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L04Header(title: CheinCopy(zh: L04SeasonSample.name, en: "Winter · Old Town"))
                content
            }
            .padding(.bottom, 40)
        }
        .l04Fill(CheinColor.ground)
        .toolbar {
            if samples {
                ToolbarItem(placement: .l04Trail) {
                    L04PosterShare(poster: L04SeasonPoster(title: L04SeasonSample.name, subtitle: "城瘾 · 季节印章",
                                                           badge: L04SeasonBadge(glyph: "园", kind: .set, size: 150)))
                }
            }
        }
        .cheinSheet(isPresented: $rules) { L04RulesSheet() }
        .cheinSheet(item: $pick, kind: .tall) { pick in
            L04StampSheet(pick: pick, stamps: stamps, complete: complete, foundHidden: foundHidden) {
                self.pick = nil
                // One presentation at a time: the cover goes up once the sheet is down.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(450))
                    earn = true
                }
            }
            .environmentObject(session)
        }
        .cheinCover(isPresented: $earn) {
            L04StampEarnPage(initial: "locating") {
                earn = false
            }
            .environmentObject(session)
        }
        .onAppear(perform: openSheetState)
    }

    private func openSheetState() {
        guard samples, !opened else { return }
        opened = true
        let preset: [String: L04StampPick] = [
            "sheet-base": L04StampPick(stop: 1), "sheet-merchant": L04StampPick(stop: 0), "sheet-empty": L04StampPick(stop: 10),
            "sheet-hidden": L04StampPick(stop: nil), "sheet-hidden-found": L04StampPick(stop: nil)
        ]
        if let value = preset[state] {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                pick = value
            }
        }
    }

    @ViewBuilder private var content: some View {
        if !samples {
            CheinUnavailable()
        } else if state == "loading" {
            L04SeasonSkeleton(cells: 6)
        } else {
            header
            if !ended { rewardRow }
            CheinSegmentedChoice(t("筛选", "Filter"), selection: $filter, options: [
                (0, t("全部 \(L04SeasonSample.total)", "All \(L04SeasonSample.total)")),
                (1, t("已盖 \(got)", "Stamped \(got)")),
                (2, t("未盖 \(L04SeasonSample.total - got)", "Not yet \(L04SeasonSample.total - got)"))
            ])
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 6)
            hive
                .padding(.top, 18)
            CheinSealSectionHeader(t("隐藏款", "Hidden stamp"))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 30)
                .padding(.bottom, 12)
            hiddenRow
            L04FairRow { rules = true }
                .padding(.top, 28)
            HStack(spacing: 6) {
                L04MerchantDot()
                Text(t("商家彩色版", "Merchant colour version"))
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.top, 16)
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            Text((ended ? t("往季", "Past season") : t("本季限定", "This season")) + " · " + t("上海老城厢 12 站", "Shanghai old town · 12 stops"))
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.accent)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(got)").font(.cheinSealNumber(size: 56)).foregroundStyle(CheinColor.textPrimary)
                Text("/ \(L04SeasonSample.total)").font(.chein(.title3, weight: .semibold)).foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.top, 4)
            .accessibilityElement(children: .combine)
            HStack(spacing: 10) {
                L04MetaChip(text: ended ? t("已结束", "Ended") : t("还剩 72 天", "72 days left"))
                Text(ended ? t("11月30日结束", "Ended Nov 30") : L04SeasonSample.from + " – " + L04SeasonSample.to)
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.top, 8)
            L04SeasonSeals(glyphs: L04SeasonSample.glyphs, got: got)
                .padding(.top, 14)
            Text(headerLine)
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.top, 12)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
    }

    private var headerLine: String {
        if guest { return t("登录后记录进度", "Sign in to keep your progress") }
        if complete { return foundHidden ? t("集齐 12 枚 + 隐藏款 · 金卡", "All 12 + hidden · gold card") : t("已集齐 12 枚 · 白卡", "All 12 · white card") }
        if ended { return t("奖励已停领 · 印章一直留着", "Rewards closed · your stamps stay") }
        let next = L04SeasonSample.next?.name ?? ""
        return t("还差 \(L04SeasonSample.total - got) 枚 · 下一站 \(next)", "\(L04SeasonSample.total - got) to go · next \(next)")
    }

    private var rewardRow: some View {
        Button {
            session.open("set-reward", state: complete ? (foundHidden ? "claim-gold" : "normal") : "locked")
        } label: {
            HStack(spacing: 12) {
                L04SeasonBadge(glyph: "园", kind: foundHidden ? .rewardGold : (complete ? .reward : .setLine), size: 64)
                VStack(alignment: .leading, spacing: 2) {
                    Text(complete ? t("免费领取限量编号珐琅徽章", "Claim your free numbered enamel pin") : t("集齐 12 枚 · 限量编号珐琅徽章", "Collect 12 · numbered enamel pin"))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l04SeasonWrap()
                    Text(t("限量 \(L04SeasonSample.rewardTotal) 枚 · 还剩 \(L04SeasonSample.rewardLeft) 枚 · 到合作商家自取", "\(L04SeasonSample.rewardTotal) made · \(L04SeasonSample.rewardLeft) left · pick up at a partner shop"))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l04SeasonWrap()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if complete {
                    Text(t("可领取", "Ready"))
                        .font(.chein(.caption, weight: .bold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(CheinColor.success, in: Capsule())
                } else {
                    Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinCard)
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 16)
        .padding(.bottom, 18)
    }

    private var shownStops: [(Int, L04SeasonStamp)] {
        let all: [(Int, L04SeasonStamp)] = stamps.enumerated().map { ($0.offset, $0.element) }
        switch filter {
        case 1: return all.filter { !guest && $0.1.got != nil }
        case 2: return all.filter { guest || $0.1.got == nil }
        default: return all
        }
    }

    private var hive: some View {
        let stops = shownStops
        let staggered = filter == 0
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 0) {
            ForEach(stops.indices, id: \.self) { position in
                let stop = stops[position]
                L04StampCell(stamp: stop.1, got: !guest && stop.1.got != nil) { pick = L04StampPick(stop: stop.0) }
                    .offset(y: staggered && position % 3 == 1 ? 34 : 0)
            }
        }
        .padding(.horizontal, 10)
        .padding(.bottom, staggered ? 34 : 0)
    }

    private var hiddenRow: some View {
        Button { pick = L04StampPick(stop: nil) } label: {
            HStack(spacing: 16) {
                L04SeasonBadge(glyph: L04SeasonSample.hiddenGlyph, kind: foundHidden ? .hiddenFound : .hidden, size: 112)
                VStack(alignment: .leading, spacing: 4) {
                    Text(foundHidden ? L04SeasonSample.hiddenName : t("还没出现", "Not found yet"))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                    Text(foundHidden ? t("12月18日 21:06 · 全城 37 人找到", "Dec 18 21:06 · 37 found it") : t("线索：", "Clue: ") + L04SeasonSample.hiddenHint)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textTertiary)
                        .l04SeasonWrap()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinCard)
        .padding(.horizontal, CheinSpace.side)
    }
}

/// The gold corner dot: this stop has a merchant colour version not unlocked yet.
struct L04MerchantDot: View {
    var body: some View {
        Circle()
            .fill(LinearGradient(colors: [CheinColor.collectionPaper, CheinColor.d20Light], startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: 12, height: 12)
            .overlay(Circle().strokeBorder(CheinColor.ground, lineWidth: 2))
            .accessibilityHidden(true)
    }
}

/// `.bp-cell`: one pin of the hive.
struct L04StampCell: View {
    let stamp: L04SeasonStamp
    let got: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang

    private var merchantUnlocked: Bool { got && stamp.merchant?.got != nil }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                L04SeasonBadge(stamp: stamp, got: got, size: 96)
                    .overlay(alignment: .topTrailing) {
                        if stamp.merchant != nil && !merchantUnlocked { L04MerchantDot().offset(x: -2, y: 2) }
                    }
                Text(stamp.name)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(got ? CheinColor.textPrimary : CheinColor.textTertiary)
                    .padding(.top, 6)
                Text(got ? (stamp.date ?? "") : CheinCopy(zh: "未盖", en: "Not yet").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
            }
            .padding(.top, 6)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinCard)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(stamp.name + (got ? CheinCopy(zh: " 已盖", en: ", stamped").text(lang) : CheinCopy(zh: " 未盖", en: ", not yet").text(lang))
                                 + (merchantUnlocked ? CheinCopy(zh: " · 商家彩色版", en: " · merchant colour").text(lang) : "")))
    }
}

/// stamp detail — D tall sheet: big pin, when / how, merchant version, other stamps of the book (Garmin badge detail).
struct L04StampSheet: View {
    let pick: L04StampPick
    let stamps: [L04SeasonStamp]
    let complete: Bool
    let foundHidden: Bool
    let goEarn: () -> Void
    @EnvironmentObject private var session: L04Session
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        if let index = pick.stop, stamps.indices.contains(index) {
            stopSheet(stamps[index], index: index)
        } else {
            hiddenSheet
        }
    }

    private func stopSheet(_ stamp: L04SeasonStamp, index: Int) -> some View {
        let got = stamp.got != nil || complete
        let merchantGot = got && stamp.merchant?.got != nil
        return CheinTallSheet(title: stamp.name, subtitle: t("\(L04SeasonSample.name) · 第 \(index + 1) / \(L04SeasonSample.total) 枚", "\(L04SeasonSample.name) · \(index + 1) of \(L04SeasonSample.total)")) {
            VStack(alignment: .leading, spacing: 0) {
                art(stamp, got: got, merchantGot: merchantGot)
                when(got ? (stamp.got ?? "12月18日 16:20") : t("还没盖", "Not stamped yet"),
                     got ? t("\(stamp.station) · 全城 \(stamp.people) 人盖到", "\(stamp.station) · \(stamp.people) stamped it") : t("到\(stamp.station)扫站牌码 · 免费", "Scan the plate at \(stamp.station) · free"))
                sectionTitle(t("商家彩色版", "Merchant colour version"))
                merchantRow(stamp, merchantGot: merchantGot)
                related(skip: index)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 16)
        } dock: {
            if got {
                L04PosterShareButton(poster: L04SeasonPoster(title: stamp.name + " · " + L04SeasonSample.name, subtitle: "城瘾 · 季节印章",
                                                             badge: L04SeasonBadge(stamp: stamp, got: true, size: 120)))
                CheinCapsuleButton(t("在地图上看", "See on the map"), kind: .secondary, haptic: .light) {
                    session.say(CheinCopy(zh: "已在地图上标出" + stamp.station, en: "Marked " + stamp.station + " on the map"))
                }
            } else {
                CheinCapsuleButton(t("去\(stamp.station)", "Go to \(stamp.station)")) { goEarn() }
            }
        }
    }

    private var hiddenSheet: some View {
        CheinTallSheet(title: foundHidden ? L04SeasonSample.hiddenName : t("隐藏款", "Hidden stamp"),
                       subtitle: t("冬季·老城 · 不计入 12 枚", "Winter · Old Town · not counted in the 12")) {
            VStack(alignment: .leading, spacing: 0) {
                L04SeasonBadge(glyph: L04SeasonSample.hiddenGlyph, kind: foundHidden ? .hiddenFound : .hidden, size: 220)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 10)
                    .padding(.bottom, 18)
                if foundHidden {
                    when(t("12月18日 21:06", "Dec 18 21:06"), t("九曲桥 · 夜里下雪时出现 · 全城 \(L04SeasonSample.hiddenPeople) 人找到", "Zigzag Bridge · appears on snowy nights · \(L04SeasonSample.hiddenPeople) found it"))
                    detailRow("star", t("升级为金卡", "Upgrade to the gold card"), t("集齐 12 枚 + 它 = 金卡", "All 12 + this = gold card"))
                        .padding(.top, 14)
                } else {
                    when(t("还没出现", "Not found yet"), t("找到前只显示剪影", "Only a silhouette until you find it"))
                    detailRow("sparkles", t("线索", "Clue"), L04SeasonSample.hiddenHint).padding(.top, 14)
                    detailRow("gift", t("奖励升级", "Reward upgrade"), t("白卡 → 金卡 · 免费", "White → gold card · free"))
                }
                related(skip: nil)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 16)
        } dock: {
            if foundHidden {
                L04PosterShareButton(poster: L04SeasonPoster(title: L04SeasonSample.hiddenName, subtitle: "城瘾 · 季节印章",
                                                             badge: L04SeasonBadge(glyph: L04SeasonSample.hiddenGlyph, kind: .hiddenFound, size: 120)))
            } else {
                CheinCapsuleButton(t("知道了", "Got it"), haptic: .light) { dismiss() }
            }
        }
    }

    @ViewBuilder private func art(_ stamp: L04SeasonStamp, got: Bool, merchantGot: Bool) -> some View {
        if stamp.merchant != nil {
            HStack(spacing: 22) {
                figure(L04SeasonBadge(glyph: stamp.glyph, kind: got ? .base : .empty, index: stamp.index, size: 150),
                       caption: t("基础版", "Base") + (got ? "" : t(" · 未盖", " · not yet")))
                figure(L04SeasonBadge(glyph: stamp.glyph, kind: merchantGot ? .merchant : .empty, index: stamp.index, hasMerchant: true, size: 150),
                       caption: t("商家彩色版", "Merchant colour") + (merchantGot ? "" : t(" · 未解锁", " · locked")))
                    .opacity(merchantGot ? 1 : 0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 10)
            .padding(.bottom, 18)
        } else {
            L04SeasonBadge(glyph: stamp.glyph, kind: got ? .base : .empty, index: stamp.index, size: 220)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, 18)
        }
    }

    private func figure(_ badge: L04SeasonBadge, caption: String) -> some View {
        VStack(spacing: 10) {
            badge
            Text(caption).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
        }
    }

    private func when(_ title: String, _ detail: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.chein(.title3, weight: .bold)).foregroundStyle(CheinColor.textPrimary)
            Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).multilineTextAlignment(.center).l04SeasonWrap()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.chein(.footnote, weight: .semibold))
            .foregroundStyle(CheinColor.textSecondary)
            .padding(.top, 22)
            .padding(.bottom, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func detailRow(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.chein(.body)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                Text(detail).font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary).l04SeasonWrap()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(CheinColor.raised, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
        .padding(.bottom, 8)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private func merchantRow(_ stamp: L04SeasonStamp, merchantGot: Bool) -> some View {
        if let merchant = stamp.merchant {
            HStack(spacing: 12) {
                L04SeasonBadge(glyph: stamp.glyph, kind: merchantGot ? .merchant : .empty, index: stamp.index, hasMerchant: true, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(merchant.name + (merchantGot ? t(" · 已解锁", " · unlocked") : t(" · 未解锁", " · locked")))
                        .font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text(merchantGot ? (merchant.got ?? "") + t(" 到店核销解锁", " unlocked in the shop") : t("到店核销解锁", "Unlocked in the shop"))
                        .font(.chein(.footnote)).foregroundStyle(CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !merchantGot {
                    Button(t("看看这家店", "See the shop")) {
                        dismiss()
                        session.open("poi-detail", params: ["id": "p1"])
                    }
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 32)
                    .background(CheinColor.strong, in: Capsule())
                    .buttonStyle(.cheinPill)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(CheinColor.raised, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
        } else {
            detailRow("info.circle", t("这一站没有商家彩色版", "No merchant version at this stop"), t("只有基础印章", "Base stamp only"))
        }
    }

    private func related(skip: Int?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionTitle(t("同一册的其他印章", "Other stamps in this book"))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 12) {
                ForEach(stamps.indices.filter { $0 != skip }, id: \.self) { index in
                    VStack(spacing: 4) {
                        L04SeasonBadge(stamp: stamps[index], got: stamps[index].got != nil, size: 58)
                        Text(stamps[index].name).font(.chein(.caption)).foregroundStyle(CheinColor.textSecondary).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: - set-reward

struct L04SetRewardPage: View {
    @State var state: String
    @State var tier = 0
    @State var shop = 0
    @State var confirmClaim = false
    @State var confirmGiveUp = false
    @State var confirmGift = false
    @State var changeShop = false
    @State var remind = true
    @EnvironmentObject private var session: L04Session
    @Environment(\.cheinLang) private var lang

    init(state: String) { _state = State(initialValue: state) }

    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }
    private var samples: Bool { L04SeasonLive.samples("set-reward") }
    private var gold: Bool { state == "claim-gold" }
    private var item: String { tier == 0 ? t("珐琅徽章", "enamel pin") : t("明信片", "postcard") }
    private var shops: [L04SeasonShop] { L04SeasonSample.shops }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L04Header(title: CheinCopy(zh: "集齐奖励", en: "Set reward"))
                content
            }
            .padding(.bottom, 24)
        }
        .l04Fill(CheinColor.ground)
        .safeAreaInset(edge: .bottom, spacing: 0) { if samples { dock } }
        .cheinAlert(t("领取 #\(L04SeasonSample.rewardNumber) / \(L04SeasonSample.rewardTotal)？", "Claim #\(L04SeasonSample.rewardNumber) / \(L04SeasonSample.rewardTotal)?"),
                    message: t("号码为你保留 14 天，到「\(shops.indices.contains(shop) ? shops[shop].name : "")」出示取件码领取。", "We hold the number for 14 days; show the pickup code at \(shops.indices.contains(shop) ? shops[shop].name : "")."),
                    isPresented: $confirmClaim,
                    actions: [CheinPopupAction(t("领取", "Claim")) { state = "claimed" }])
        .cheinAlert(t("放弃领取？", "Give up the reward?"), message: t("号码会退回，本季不能再领。", "The number goes back and you can't claim again this season."),
                    isPresented: $confirmGiveUp,
                    actions: [CheinPopupAction(t("放弃领取", "Give up"), role: .destructive) { state = "normal" }],
                    cancel: t("再想想", "Not now"))
        .cheinAlert(t("转赠给好友？", "Gift it to a friend?"), message: t("取件码会发给好友。", "The pickup code goes to your friend."),
                    isPresented: $confirmGift,
                    actions: [CheinPopupAction(t("选择好友", "Choose a friend")) { session.open("follow-list") }])
        .cheinActions(t("换一家店领取", "Pick up somewhere else"), isPresented: $changeShop, actions: shops.indices.map { index in
            CheinPopupAction(shops[index].name + " · " + shops[index].distance) {
                shop = index
                session.say(CheinCopy(zh: "已改到 " + shops[index].name, en: "Changed to " + shops[index].name))
            }
        })
    }

    @ViewBuilder private var content: some View {
        if !samples {
            CheinUnavailable()
        } else {
            switch state {
            case "claimed", "picked-up": pickup(done: state == "picked-up")
            case "sold-out", "expired": closed(soldOut: state == "sold-out")
            case "locked": locked
            default: claim
            }
        }
    }

    @ViewBuilder private var dock: some View {
        switch state {
        case "claimed", "picked-up": EmptyView()
        case "sold-out", "expired":
            dockBox(terms: false) { CheinCapsuleButton(t("看看其他印章册", "Other stamp books")) { session.open("passport-sets") } }
        case "locked":
            dockBox(terms: true) { CheinCapsuleButton(t("去集印章", "Collect stamps")) { session.pop() } }
        default:
            dockBox(terms: true) { CheinCapsuleButton(t("免费领取 #\(L04SeasonSample.rewardNumber)", "Claim #\(L04SeasonSample.rewardNumber) free")) { confirmClaim = true } }
        }
    }

    private func dockBox<Action: View>(terms: Bool, @ViewBuilder _ button: () -> Action) -> some View {
        VStack(spacing: 10) {
            if terms {
                Text(t("免费 · 每人 1 份 · 可转赠 · 保留 14 天", "Free · one each · can be gifted · held 14 days"))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            button()
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 14)
        .padding(.bottom, 14)
        // The terms line used to sit in the transparent top of an in-bar gradient, over the last shop row. The kit
        // fade is a band above the bar, so the line and the button always stand on the solid ground.
        .cheinBottomFade(overlapping: 14)
    }

    private var art: some View {
        Group {
            if tier == 0 {
                L04SeasonBadge(glyph: "园", kind: gold ? .rewardGold : .reward, size: 180)
                    .overlay(alignment: .bottom) {
                        Text(verbatim: "#\(L04SeasonSample.rewardNumber) / \(L04SeasonSample.rewardTotal)")
                            .font(.chein(.caption, weight: .bold))
                            .monospaced()
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(CheinColor.primaryFill, in: Capsule())
                            .offset(y: 8)
                    }
            } else {
                HStack(spacing: 0) {
                    CheinPicture("gameplay/xm-sh.jpg").frame(width: 166)
                    VStack(spacing: 6) {
                        L04SeasonBadge(glyph: "园", kind: gold ? .rewardGold : .reward, size: 44)
                        Spacer(minLength: 0)
                        Text(L04SeasonSample.name).font(.cheinSerif(14, relativeTo: .footnote)).foregroundStyle(CheinColor.d20Ink)
                        Text(verbatim: "#\(L04SeasonSample.rewardNumber) / \(L04SeasonSample.rewardTotal)").font(.chein(.caption)).monospaced().foregroundStyle(CheinColor.d20Ink.opacity(0.7))
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                }
                .frame(width: 260, height: 172)
                .background(gold ? CheinColor.d20Light : CheinColor.collectionPaper)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: .black.opacity(0.5), radius: 20, y: 18)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 14)
        .padding(.bottom, 18)
    }

    private func titleBlock(_ title: String, _ subtitle: String) -> some View {
        VStack(spacing: 6) {
            Text(title).font(.cheinSerif(24, relativeTo: .title2)).foregroundStyle(CheinColor.textPrimary).multilineTextAlignment(.center)
            Text(subtitle).font(.chein(.subhead)).foregroundStyle(CheinColor.textTertiary).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
    }

    private var tierPicker: some View {
        CheinSegmentedChoice(t("奖励", "Reward"), selection: $tier, options: [(0, t("珐琅徽章", "Enamel pin")), (1, t("明信片", "Postcard"))])
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, 12)
    }

    private var stock: some View {
        L04BigStats(items: [
            ("\(L04SeasonSample.rewardTotal)", t("限量", "Made")),
            ("\(L04SeasonSample.rewardTotal - L04SeasonSample.rewardLeft)", t("已领", "Claimed")),
            ("\(L04SeasonSample.rewardLeft)", t("还剩", "Left"))
        ])
        .padding(.top, 10)
    }

    private var claim: some View {
        VStack(alignment: .leading, spacing: 0) {
            art
            titleBlock(t("冬季·老城 限量\(item)", "Winter · Old Town limited \(item)"),
                       t("你已集齐 12 枚\(gold ? " + 隐藏款" : "")，这一份是你的", "You collected all 12\(gold ? " + hidden" : "") — this one is yours"))
            tierPicker
            HStack(spacing: 12) {
                Text(gold ? t("金卡", "Gold") : t("白卡", "White"))
                    .font(.chein(.caption, weight: .heavy))
                    .foregroundStyle(gold ? CheinColor.d20Ink : CheinColor.primaryText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(gold ? CheinColor.d20Light : CheinColor.primaryFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(gold ? t("集齐 12 枚 + 隐藏款", "All 12 + hidden") : t("集齐 12 枚基础印章", "All 12 base stamps")).font(.chein(.subhead, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
                    Text(gold ? t("找到隐藏款 · 与消费无关", "Found the hidden one · nothing to do with spending") : t("找到隐藏款升级金卡", "Find the hidden one for the gold card")).font(.chein(.caption)).foregroundStyle(CheinColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
            .accessibilityElement(children: .combine)
            stock
            CheinSealSectionHeader(t("选一家店自取", "Pick a shop for pickup"))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 30)
                .padding(.bottom, 12)
            VStack(spacing: 0) {
                ForEach(shops.indices, id: \.self) { index in
                    if index > 0 { Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 50) }
                    Button { shop = index } label: {
                        HStack(spacing: 12) {
                            Image(systemName: shop == index ? "largecircle.fill.circle" : "circle")
                                .font(.chein(.title3))
                                .foregroundStyle(shop == index ? CheinColor.accent : CheinColor.textTertiary)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(shops[index].name).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                                Text(shops[index].address + " · " + shops[index].distance + t(" · 剩 \(shops[index].left) 份", " · \(shops[index].left) left"))
                                    .font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary).l04SeasonWrap()
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .frame(minHeight: 60)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.cheinRow)
                    .accessibilityAddTraits(shop == index ? .isSelected : [])
                }
            }
            .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
            .padding(.horizontal, CheinSpace.side)
            .cheinHaptic(.selection, trigger: shop)
        }
    }

    private var locked: some View {
        VStack(alignment: .leading, spacing: 0) {
            art
            titleBlock(t("冬季·老城 限量\(item)", "Winter · Old Town limited \(item)"), t("还差 3 枚就能免费领取", "3 more and it's yours, free"))
            tierPicker
            Capsule().fill(CheinColor.raised).frame(height: 6)
                .overlay { Capsule().fill(CheinColor.accent).scaleEffect(x: 0.75, y: 1, anchor: .leading) }
                .padding(.horizontal, CheinSpace.side)
                .accessibilityLabel(Text("9 / 12"))
            Text(t("9 / 12 · 露香园、乔家路、书隐楼", "9 / 12 · Luxiangyuan, Qiaojia Rd, Shuyinlou"))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            stock
            L04FairRow { session.say(CheinCopy(zh: "基础印章永远免费", en: "Base stamps are always free")) }
                .padding(.top, 24)
        }
    }

    private func closed(soldOut: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            art.opacity(0.45).grayscale(1)
            titleBlock(soldOut ? t("\(L04SeasonSample.rewardTotal) 份已全部领完", "All \(L04SeasonSample.rewardTotal) are claimed") : t("号码已过期", "The number expired"),
                       soldOut ? t("你的印章和集齐记录都在", "Your stamps and completion stay") : t("#378 超过 14 天未领", "#378 wasn't picked up within 14 days"))
            CheinToggleField(t("下一季开始时提醒我", "Remind me next season"), subtitle: t("只提醒一次", "Just once"), isOn: $remind)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 18)
        }
    }

    private func pickup(done: Bool) -> some View {
        let place = shops.indices.contains(shop) ? shops[shop] : nil
        return VStack(alignment: .leading, spacing: 0) {
            L04PickupPass(kicker: L04SeasonSample.name + " · " + item, number: "#\(L04SeasonSample.rewardNumber) / \(L04SeasonSample.rewardTotal)",
                          done: done, shop: place, code: "CY-739201", caption: "739 201",
                          note: done ? t("12月20日 14:32 已领取", "Picked up Dec 20 14:32") : t("到店出示 · 保留至 1月1日", "Show in the shop · held until Jan 1")) {
                session.open("poi-detail", params: ["id": "p1"])
            }
            .opacity(done ? 0.6 : 1)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, 10)
            if !done {
                VStack(spacing: 0) {
                    pickupRow(t("导航到店", "Directions to the shop")) { session.say(CheinCopy(zh: "已打开步行导航", en: "Walking directions opened")) }
                    Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 16)
                    pickupRow(t("换一家店领取", "Pick up somewhere else")) { changeShop = true }
                    Rectangle().fill(CheinColor.separator).frame(height: 0.5).padding(.leading, 16)
                    pickupRow(t("转赠给好友", "Gift to a friend")) { confirmGift = true }
                }
                .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 24)
                Button { confirmGiveUp = true } label: {
                    Text(t("放弃领取", "Give up the reward"))
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.destructive)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
                }
                .buttonStyle(.cheinRow)
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, 16)
            }
        }
    }

    private func pickupRow(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                Spacer()
                Image(systemName: "chevron.right").font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textTertiary).accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.cheinRow)
    }
}

/// The pickup pass (bencho · Ticket with a QR stub): kicker, number, status, shop rows, QR + code.
struct L04PickupPass: View {
    let kicker: String
    let number: String
    let done: Bool
    let shop: L04SeasonShop?
    let code: String
    let caption: String
    let note: String
    let openShop: () -> Void
    @Environment(\.cheinLang) private var lang
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(kicker).font(.chein(.footnote, weight: .semibold)).foregroundStyle(CheinColor.textSecondary)
                Text(number).font(.cheinSealNumber(size: 30)).foregroundStyle(CheinColor.textPrimary)
                Text(done ? t("已领取", "Picked up") : t("待领取", "Ready for pickup"))
                    .font(.chein(.caption, weight: .bold))
                    .foregroundStyle(done ? CheinColor.success : CheinColor.warning)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background((done ? CheinColor.success : CheinColor.warning).opacity(0.16), in: Capsule())
                if let shop {
                    VStack(spacing: 8) {
                        HStack {
                            Text(t("取件店", "Shop")).foregroundStyle(CheinColor.textSecondary)
                            Spacer()
                            Button(shop.name, action: openShop).foregroundStyle(CheinColor.accent)
                        }
                        passRow(t("地址", "Address"), shop.address)
                        passRow(t("营业", "Hours"), shop.hours)
                    }
                    .font(.chein(.subhead))
                    .padding(.top, 10)
                }
            }
            .padding(18)
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.2))
                .frame(height: 1)
                .mask(HStack(spacing: 4) { ForEach(0..<60, id: \.self) { _ in Rectangle().frame(width: 6) } })
                .padding(.horizontal, 18)
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                L04QRCode(text: code)
                    .frame(width: 150, height: 150)
                    .padding(10)
                    .background(CheinColor.collectionPaper, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Text(caption).font(.chein(.title3, weight: .semibold)).monospaced().foregroundStyle(CheinColor.textPrimary)
                Text(note).font(.chein(.footnote)).foregroundStyle(CheinColor.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(18)
        }
        .background(CheinColor.surface, in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
    }

    private func passRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label).foregroundStyle(CheinColor.textSecondary)
            Spacer(minLength: 12)
            Text(value).foregroundStyle(CheinColor.textPrimary).multilineTextAlignment(.trailing)
        }
    }
}

/// A QR code for the pickup pass (Core Image generator, nearest-neighbour scaled).
struct L04QRCode: View {
    let text: String

    var body: some View {
        Group {
            if let image = Self.render(text) {
                Image(decorative: image, scale: 1).interpolation(.none).resizable().scaledToFit()
            } else {
                Image(systemName: "qrcode").resizable().scaledToFit().foregroundStyle(CheinColor.ground)
            }
        }
        .accessibilityLabel(Text(text))
    }

    static func render(_ text: String) -> CGImage? {
        #if canImport(CoreImage)
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        return CIContext().createCGImage(output, from: output.extent)
        #else
        return nil
        #endif
    }
}

#if DEBUG
private struct L04SeasonPreview<Content: View>: View {
    @ViewBuilder let content: Content
    @StateObject var session = L04Session()
    var body: some View {
        NavigationStack { content }
            .environmentObject(session)
            .preferredColorScheme(.dark)
    }
}

#Preview("passport-sets normal") { L04SeasonPreview { L04PassportSetsPage(state: "normal") } }
#Preview("passport-sets loading") { L04SeasonPreview { L04PassportSetsPage(state: "loading") } }
#Preview("passport-sets empty") { L04SeasonPreview { L04PassportSetsPage(state: "empty") } }
#Preview("passport-sets error") { L04SeasonPreview { L04PassportSetsPage(state: "error") } }
#Preview("passport-sets signed-out") { L04SeasonPreview { L04PassportSetsPage(state: "signed-out") } }
#Preview("stamp-set normal") { L04SeasonPreview { L04StampSetPage(state: "normal") } }
#Preview("stamp-set complete") { L04SeasonPreview { L04StampSetPage(state: "complete") } }
#Preview("stamp-set complete-hidden") { L04SeasonPreview { L04StampSetPage(state: "complete-hidden") } }
#Preview("stamp-set ended") { L04SeasonPreview { L04StampSetPage(state: "ended") } }
#Preview("stamp-set signed-out") { L04SeasonPreview { L04StampSetPage(state: "signed-out") } }
#Preview("stamp-set loading") { L04SeasonPreview { L04StampSetPage(state: "loading") } }
#Preview("stamp-set sheet-base") { L04SeasonPreview { L04StampSetPage(state: "sheet-base") } }
#Preview("stamp-set sheet-merchant") { L04SeasonPreview { L04StampSetPage(state: "sheet-merchant") } }
#Preview("stamp-set sheet-empty") { L04SeasonPreview { L04StampSetPage(state: "sheet-empty") } }
#Preview("stamp-set sheet-hidden") { L04SeasonPreview { L04StampSetPage(state: "sheet-hidden") } }
#Preview("stamp-set sheet-hidden-found") { L04SeasonPreview { L04StampSetPage(state: "sheet-hidden-found") } }
#Preview("set-reward normal") { L04SeasonPreview { L04SetRewardPage(state: "normal") } }
#Preview("set-reward claim-gold") { L04SeasonPreview { L04SetRewardPage(state: "claim-gold") } }
#Preview("set-reward locked") { L04SeasonPreview { L04SetRewardPage(state: "locked") } }
#Preview("set-reward claimed") { L04SeasonPreview { L04SetRewardPage(state: "claimed") } }
#Preview("set-reward picked-up") { L04SeasonPreview { L04SetRewardPage(state: "picked-up") } }
#Preview("set-reward sold-out") { L04SeasonPreview { L04SetRewardPage(state: "sold-out") } }
#Preview("set-reward expired") { L04SeasonPreview { L04SetRewardPage(state: "expired") } }
#endif
