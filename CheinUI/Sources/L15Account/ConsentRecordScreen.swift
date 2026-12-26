import CheinRoute
import CheinDesign
import SwiftUI

// ui-1 st-privacy (WIP) — design/ui1-1222 ui1-settings phone A4: 同意记录 (page id `consent-record`).
// GET /api/compliance/usage-records?beforeId= (pages of 50, newest first) and /usage-records/request?requestId= for the
// original text. Grouped by month, loads more while scrolling. A row opens the original unless the
// server says the text was not kept (in the list or in its answer to the tap); it then says 原文未保存, is dimmed and
// does not react to a tap.
// States: normal, loading, loading-more, end, empty, error, signed-out.

struct ConsentRecordScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var hub: AccountHub
    @StateObject private var deck = LaneDeck()
    let state: String

    @State private var phase: String
    @State private var items: [ConsentRecordItem] = []
    @State private var next: String?
    @State private var loadingMore = false
    /// Earlier records did not load: the footer offers 重试 instead of a spinner that waits for nothing.
    @State private var moreFailed = false
    /// Records whose original the server said it does not have, learned from a tap.
    @State private var notKept: Set<String> = []
    @State private var openingID: String?

    init(state: String) {
        self.state = state
        _phase = State(initialValue: state)
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav()
            ScrollView {
                AccountLargeTitle(title: C("同意记录", "Consent history"))
                content
            }
            // Records come from the server: pull to read them again (the rows stay while reading).
            // Its own task: a pull whose page redraws is cancelled by the system, and the answer would be dropped.
            .refreshable { await Task { @MainActor in await load() }.value }
        }
        .task(id: state) { await load() }
        .modifier(LaneChrome())
        .environmentObject(deck)
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case "signed-out":
            AccountStatus(systemImage: "person", title: C("登录后查看同意记录", "Sign in to see your consent history"),
                          detail: C("登录城瘾，同步你的票夹、俱乐部和城市印记", "Sign in to Chein to sync your ticket wallet, clubs, and city stamps"), actionTitle: C("登录", "Sign in")) {
                hub.go("login")
            }
        case "loading":
            AccountSkeleton(kind: .list)
        case "error":
            AccountStatus(systemImage: "exclamationmark.triangle", title: C("同意记录加载失败", "Couldn't load your consent history"),
                          detail: C("网络异常，请稍后重试", "Network error. Please try again later"), actionTitle: C("重试", "Try again")) {
                Task { @MainActor in await load(force: true) }
            }
        case "empty":
            AccountStatus(systemImage: "doc.text", title: C("还没有同意记录", "No consent records yet"))
        default:
            list
        }
    }

    private var list: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(ConsentRecordMonths.group(items, now: Date(), zone: zone), id: \.key) { month in
                Text(hub.text(month.title))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, CheinSpace.side)
                    .padding(.bottom, ConsentRecordMetrics.monthBottom)
                    .accessibilityAddTraits(.isHeader)
                ForEach(month.items) { item in
                    row(item)
                }
            }
            footer
        }
        // The page margin of the settings pages (`.stp-cs` renders at 16 pt).
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, ConsentRecordMetrics.listTop)
        .padding(.bottom, ConsentRecordMetrics.moreBottom)
    }

    @ViewBuilder private var footer: some View {
        if moreFailed, next != nil {
            Button {
                moreFailed = false
                loadMore()
            } label: {
                Text(hub.text(C("重试", "Try again")))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(AccountPressStyle())
            .accessibilityHint(Text(hub.text(C("更早的记录加载失败", "Couldn't load earlier records"))))
            .padding(.top, CheinSpace.side)
        } else if next != nil || phase == "loading-more" {
            HStack(spacing: AccountMetrics.tight) {
                AccountSpinner()
                Text(hub.text(C("正在加载更早的记录", "Loading earlier records")))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, ConsentRecordMetrics.moreTop)
            .accessibilityElement(children: .combine)
            .onAppear { loadMore() }
        } else if !items.isEmpty {
            Text(hub.text(C("没有更早的记录了", "No earlier records")))
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.top, ConsentRecordMetrics.moreTop)
        }
    }

    private func opens(_ item: ConsentRecordItem) -> Bool { item.sourceAvailable && !notKept.contains(item.id) }

    private func meta(_ item: ConsentRecordItem) -> CheinCopy {
        let version = item.version.allSatisfy(\.isNumber) ? C("第 \(item.version) 版", "Version \(item.version)") : C(item.version, item.version)
        var zh = version.zh, en = version.en
        if let date = item.date {
            let day = ConsentRecordMonths.day(date, zone: zone)
            zh += " · " + day.zh; en += " · " + day.en
        }
        if item.revoked { zh += " · 已撤回"; en += " · Withdrawn" }
        if !opens(item) { zh += " · 原文未保存"; en += " · Original not kept" }
        return C(zh, en)
    }

    @ViewBuilder private func row(_ item: ConsentRecordItem) -> some View {
        let label = HStack(spacing: 12) {
            ConsentRecordPage()
                .opacity(opens(item) ? 1 : 0.35)
            VStack(alignment: .leading, spacing: 2) {
                Text(hub.text(C(item.titleZh, item.titleEn)))
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(hub.text(meta(item)))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinPaper.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if opens(item) {
                if openingID == item.id {
                    AccountSpinner()
                } else {
                    Image(systemName: "chevron.right")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink3)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.vertical, AccountMetrics.hair + 1)
        .frame(minHeight: CheinHit.minimum)
        .contentShape(Rectangle())

        if opens(item) {
            Button { open(item) } label: { label }
                .buttonStyle(AccountPressStyle())
                .disabled(openingID != nil)
        } else {
            // Not a button: nothing opens. Read as one line.
            label.accessibilityElement(children: .combine)
        }
    }

    /// An agreement is something the player did: live rows use the phone's zone (`CheinZone` rule 1). The sample rows
    /// keep Shanghai, so their pictures do not change.
    private var zone: TimeZone { PrivacyYourDataResolver.source == nil ? ConsentRecordMonths.sampleZone : CheinZone.player }

    // MARK: data

    private func load(force: Bool = false) async {
        guard let source = PrivacyYourDataResolver.source else {
            guard CheinData.showsSample("consent-record") else { phase = "error"; return }
            phase = ["loading-more", "end"].contains(state) ? "normal" : state
            items = ConsentRecordSamples.items(more: state == "end")
            next = state == "loading-more" || state == "normal" ? "sample" : nil
            return
        }
        // Records belong to an account: a guest is asked to sign in, never told there are none.
        if L15SettingsSource.data?.isSignedIn == false {
            items = []; next = nil; phase = "signed-out"
            return
        }
        if phase == "signed-out" { phase = "loading" }
        if force || items.isEmpty { phase = "loading" }
        moreFailed = false
        let read = await source.consentRecords(before: nil)
        guard !Task.isCancelled else { return }
        switch read {
        case .notOffered:
            // The entry is hidden in this case; a deep link shows the empty page, never an error.
            items = []; next = nil; phase = "empty"
        case .failed:
            // A failed pull to refresh keeps the rows and says so once.
            if force || items.isEmpty { phase = "error" } else { hub.say(C("刷新失败，请重试", "Couldn't refresh. Try again"), haptic: .warning) }
        case .page(let page, let cursor):
            items = page; next = cursor
            phase = page.isEmpty ? "empty" : "normal"
        }
    }

    private func loadMore() {
        guard !loadingMore, let cursor = next else { return }
        guard let source = PrivacyYourDataResolver.source else {
            if state == "loading-more" { return } // review state keeps the spinner
            loadingMore = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(800))
                withAnimation(reduceMotion ? nil : CheinMotion.push) { items = ConsentRecordSamples.items(more: true); next = nil }
                loadingMore = false
            }
            return
        }
        loadingMore = true
        Task { @MainActor in
            let read = await source.consentRecords(before: cursor)
            loadingMore = false
            switch read {
            case .page(let more, let cursor):
                let known = Set(items.map(\.id))
                withAnimation(reduceMotion ? nil : CheinMotion.push) {
                    items += more.filter { !known.contains($0.id) }; next = cursor
                }
            case .failed, .notOffered:
                // Keep what is shown; the footer turns into 重试.
                moreFailed = true
                hub.say(C("更早的记录加载失败", "Couldn't load earlier records"), haptic: .warning)
            }
        }
    }

    private func open(_ item: ConsentRecordItem) {
        guard opens(item), openingID == nil else { return }
        guard let source = PrivacyYourDataResolver.source else {
            hub.pulse(.light)
            deck.sheet { ConsentRecordOriginalSheet(original: ConsentRecordOriginal(title: item.titleZh, content: "（示例原文）", version: item.version)) }
            return
        }
        openingID = item.id
        Task { @MainActor in
            let read = await source.consentRecordOriginal(item.id)
            openingID = nil
            switch read {
            case .text(let original):
                hub.pulse(.light)
                deck.sheet { ConsentRecordOriginalSheet(original: original) }
            case .notKept:
                notKept.insert(item.id)
                hub.say(C("原文未保存", "Original not kept"), haptic: .warning)
            case .failed:
                hub.say(C("原文加载失败，请重试", "Couldn't open the original. Try again"), haptic: .warning)
            }
        }
    }
}

/// 同意记录 as the approved page renders it (`.stp-cs`, `.stp-more`).
enum ConsentRecordMetrics {
    static let listTop: CGFloat = 6
    static let monthBottom: CGFloat = 6
    static let moreTop: CGFloat = 18
    static let moreBottom: CGFloat = 40
}

/// The small white page drawn in front of each row (A4 `.pg`). Decoration only.
private struct ConsentRecordPage: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // `.pg:before` near black, the lines grey, on light paper.
            Capsule().fill(CheinPaper.card).frame(width: 19, height: 4).padding(.bottom, 1)
            ForEach(0..<4, id: \.self) { index in
                Capsule().fill(CheinPaper.ink3).frame(width: index == 3 ? 20 : 32, height: 2)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 9)
        .padding(.horizontal, 7)
        .frame(width: 46, height: 60, alignment: .topLeading)
        .background(CheinColor.textPrimary.opacity(0.92), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
        .accessibilityHidden(true)
    }
}

private struct ConsentRecordOriginalSheet: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.laneDismiss) private var dismiss
    let original: ConsentRecordOriginal

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AccountMetrics.tight) {
                // proto stpDoc: 原文 · 第 N 版.
                Text(hub.text(ConsentRecordOriginal.versionLine(original.version)))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinPaper.ink3)
                    .fixedSize(horizontal: false, vertical: true)
                Text(original.content)
                    .font(.chein(.footnote))
                    .lineSpacing(3)
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                // proto stpDoc: the secondary 关闭 under the text.
                CheinButton(hub.text(C("关闭", "Close")), kind: .secondary, haptic: .light, action: dismiss)
                    .padding(.top, AccountMetrics.tight)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(CheinSpace.side)
        }
        // proto stpDoc: the document's title is the title of the sheet.
        .cheinSheetBar(original.title, close: dismiss)
    }
}

extension ConsentRecordOriginal {
    /// proto stpDoc `原文 · 第 N 版`; a version that is not a number is shown as the server wrote it.
    static func versionLine(_ version: String) -> CheinCopy {
        let trimmed = version.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return C("原文", "Original text") }
        if trimmed.allSatisfy(\.isNumber) { return C("原文 · 第 \(trimmed) 版", "Original text · Version \(trimmed)") }
        return C("原文 · \(trimmed)", "Original text · \(trimmed)")
    }
}

/// Month grouping is a plain function so it can be tested without a view.
enum ConsentRecordMonths {
    struct Month: Equatable {
        let key: String
        let title: CheinCopy
        let items: [ConsentRecordItem]
        static func == (lhs: Month, rhs: Month) -> Bool { lhs.key == rhs.key && lhs.items == rhs.items }
    }

    /// The sample rows' zone (Shanghai), so the sample pictures stay the same on any machine.
    static let sampleZone = TimeZone(identifier: "Asia/Shanghai") ?? .current

    /// The samples' calendar.
    static var calendar: Calendar { CheinZone.calendar(sampleZone) }

    /// Keeps the server's order (newest first). Rows without a date go to one group at the end, titled 日期未知.
    /// Months are those of `zone`: the phone's for live rows.
    static func group(_ items: [ConsentRecordItem], now: Date, zone: TimeZone = CheinZone.player) -> [Month] {
        let calendar = CheinZone.calendar(zone)
        var order: [String] = []
        var buckets: [String: [ConsentRecordItem]] = [:]
        for item in items {
            let key = item.date.map { d in
                let c = calendar.dateComponents([.year, .month], from: d)
                return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
            } ?? "none"
            if buckets[key] == nil { order.append(key) }
            buckets[key, default: []].append(item)
        }
        if let i = order.firstIndex(of: "none") { order.append(order.remove(at: i)) }
        let thisYear = calendar.component(.year, from: now)
        return order.map { key in
            Month(key: key, title: title(key, thisYear: thisYear), items: buckets[key] ?? [])
        }
    }

    private static let english: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); return f
    }()

    static func title(_ key: String, thisYear: Int) -> CheinCopy {
        guard key != "none" else { return C("日期未知", "Date unknown") }
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2 else { return C(key, key) }
        let en = english.monthSymbols[max(0, min(11, parts[1] - 1))]
        if parts[0] == thisYear { return C("\(parts[1])月", en) }
        return C("\(parts[0])年\(parts[1])月", "\(en) \(parts[0])")
    }

    static func day(_ date: Date, zone: TimeZone = CheinZone.player) -> CheinCopy {
        let c = CheinZone.calendar(zone).dateComponents([.month, .day], from: date)
        let en = english.shortMonthSymbols[max(0, min(11, (c.month ?? 1) - 1))]
        return C("\(c.month ?? 0)月\(c.day ?? 0)日", "\(en) \(c.day ?? 0)")
    }
}

#if DEBUG
/// The design's rows (A4). Debug previews and CheinHost only.
enum ConsentRecordSamples {
    static func items(more: Bool) -> [ConsentRecordItem] {
        let c = ConsentRecordMonths.calendar
        func d(_ y: Int, _ m: Int, _ day: Int) -> Date? { c.date(from: DateComponents(year: y, month: m, day: day, hour: 12)) }
        var list = [
            ConsentRecordItem(id: "s1", titleZh: "漫游定位", titleEn: "Roam location", version: "2", date: d(2026, 12, 18), revoked: false, sourceAvailable: true),
            ConsentRecordItem(id: "s2", titleZh: "俱乐部报名须知", titleEn: "Club sign-up notice", version: "1", date: d(2026, 12, 6), revoked: false, sourceAvailable: true),
            ConsentRecordItem(id: "s3", titleZh: "隐私政策", titleEn: "Privacy policy", version: "3", date: d(2026, 11, 2), revoked: false, sourceAvailable: true),
            ConsentRecordItem(id: "s4", titleZh: "用户协议", titleEn: "Terms of service", version: "3", date: d(2026, 11, 2), revoked: false, sourceAvailable: true),
            ConsentRecordItem(id: "s5", titleZh: "隐私政策", titleEn: "Privacy policy", version: "2", date: d(2026, 8, 9), revoked: false, sourceAvailable: false)
        ]
        if more {
            list += [
                ConsentRecordItem(id: "s6", titleZh: "用户协议", titleEn: "Terms of service", version: "2", date: d(2026, 6, 1), revoked: false, sourceAvailable: true),
                ConsentRecordItem(id: "s7", titleZh: "隐私政策", titleEn: "Privacy policy", version: "1", date: d(2026, 6, 1), revoked: false, sourceAvailable: false)
            ]
        }
        return list
    }
}
#else
enum ConsentRecordSamples {
    static func items(more: Bool) -> [ConsentRecordItem] { [] }
}
#endif

#if os(iOS) || os(macOS)
#Preview("consent-record") { ConsentRecordScreen(state: "normal").environmentObject(AccountHub()) }
#endif
