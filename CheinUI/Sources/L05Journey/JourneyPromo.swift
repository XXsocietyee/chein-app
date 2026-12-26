import SwiftUI
import CheinDesign

struct JourneyPromoPage: View {
    @Binding var state: String
    @Environment(\.l05) private var l05
    @State private var covers: [L05Cover] = []
    @State private var toast: CheinCopy?
    @State private var successes = 0
    @State private var warnings = 0
    /// Live summary (nil = prototype samples).
    @State private var summary: L05JourneyPromoLive?
    /// The invitation a live 有效 row shares: its title and its own link. Nil: the prototype share.
    @State private var sharing: (title: CheinCopy, link: String)?
    /// Counts the reads: only the newest one draws (an answer for the account before may still arrive).
    @State private var reads = 0

    var body: some View {
        L05Screen(title: CheinCopy(zh: "邀请与收益", en: "Invites & earnings")) {
            if state == "normal", let summary {
                // Earnings and links change on the server: pull to read them again.
                ScrollView { liveBody(summary) }
                    .refreshable { await refresh() }
            } else if state == "normal" && L05JourneyLive.data != nil {
                // Live, before the summary arrives: never the sample earnings and invite links.
                ScrollView { L05InvSkeleton(kind: .list) }
            } else if state == "normal" {
                ScrollView { live }
            } else {
                ScrollView { blockedBody }
                    .refreshable { if state == "empty" { await refresh() } }
            }
        }
        .l05TitleGap()
        .overlay {
            L05SheetStack(covers: $covers) { _ in
                if let sharing {
                    L05ShareSheet(name: sharing.title, link: sharing.link) { said($0) }
                } else {
                    L05ShareSheet { said($0) }
                }
            }
        }
        .l05Toast($toast, haptic: nil)
        .cheinHaptic(.success, trigger: successes)
        .cheinHaptic(.warning, trigger: warnings)
        .task { await load() }
        .onChange(of: accountEpoch) { _, _ in
            Task { await load() }
        }
    }

    /// What the share sheet did (copied).
    private func said(_ outcome: CheinCopy) {
        toast = outcome
        successes += 1
    }

    private var accountEpoch: Int { L05JourneyLive.data?.l05AccountEpoch ?? 0 }

    /// Pull to refresh: the shown summary stays while reading; a failed read keeps it and says so once.
    private func refresh() async {
        guard let data = L05JourneyLive.data, data.l05IsSignedIn else { return }
        reads += 1
        let read = reads
        let answer = await data.l05Promo()
        guard read == reads, !Task.isCancelled else { return }
        switch answer {
        case .loaded(let value):
            summary = value
            state = value.hasRecords || !value.links.isEmpty ? "normal" : "empty"
        case .empty:
            state = "empty"
        case .failed(let message):
            // A refusal changes the page as the first read does; only a connection or server failure keeps it.
            let failed: String = L05JourneyLive.failedState(message)
            if failed == "error" {
                toast = CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")
                warnings += 1
            } else {
                state = failed == "no-permission" ? "error" : failed
            }
        case .loading:
            break
        }
    }

    /// Live: `affiliate/summary`. Signed out or 401 → `signed-out`; links alone still read 暂无可核实记录 (MP `hasRecords`).
    private func load() async {
        guard let data = L05JourneyLive.data else { return }
        reads += 1
        let read = reads
        // Before the sign-in: nobody signs in for a page that cannot be read here.
        guard !L05JourneyLive.runsClosed else {
            summary = nil
            state = "unavailable"
            return
        }
        guard data.l05IsSignedIn else {
            summary = nil
            state = "signed-out"
            return
        }
        state = "loading"
        let answer = await data.l05Promo()
        // Left the page while reading: it reads again when it comes back.
        guard read == reads, !Task.isCancelled else { return }
        switch answer {
        case .loaded(let value):
            summary = value
            state = value.hasRecords || !value.links.isEmpty ? "normal" : "empty"
        case .empty:
            state = "empty"
        case .failed(let message):
            state = Self.failedState(message)
        case .loading:
            state = "loading"
        }
    }

    /// journey-promo has no `no-permission` state: the error box instead of a blank page. A build without the read has
    /// no retry.
    static func failedState(_ message: String) -> String {
        if message == L05JourneyLive.unavailable { return "unavailable" }
        let failed: String = L05JourneyLive.failedState(message)
        return failed == "no-permission" ? "error" : failed
    }

    private func retry() {
        if L05JourneyLive.data != nil {
            Task { await load() }
        } else {
            state = "normal"
        }
    }

    private static func bucketTitle(_ kind: String) -> CheinCopy {
        switch kind {
        case "pending": return CheinCopy(zh: "待确认", en: "Pending")
        case "confirmed": return CheinCopy(zh: "已确认", en: "Confirmed")
        case "paid": return CheinCopy(zh: "已标记付款", en: "Marked paid")
        default: return CheinCopy(zh: "已冲销", en: "Reversed")
        }
    }

    /// 12月20日 过期 / Expires Dec 20.
    private static func expiry(_ raw: String?) -> CheinCopy? {
        L05Day.copy(raw).map { CheinCopy(zh: $0.zh + " 过期", en: "Expires " + $0.en) }
    }

    private static func countText(_ value: Int?) -> CheinCopy {
        guard let value else { return CheinCopy(zh: "未知", en: "Unknown") }
        return CheinCopy(zh: "\(value)", en: "\(value)")
    }

    private static func amount(_ bucket: L05JourneyPromoBucket) -> CheinCopy {
        if let amount = bucket.amount { return CheinCopy(zh: amount, en: amount) }
        if bucket.multiCurrency { return CheinCopy(zh: "多币种暂不合计", en: "Not summed across currencies") }
        return CheinCopy(zh: "未知", en: "Unknown")
    }

    /// MP promo wxml:19 — 来源 N · 已付 M (· 退款 K); a count the server did not send reads 未知.
    private static func dealLine(_ deal: L05JourneyPromoDeal) -> CheinCopy {
        let attributed: CheinCopy = countText(deal.attributed)
        let paid: CheinCopy = countText(deal.paid)
        var zh: String = "来源 " + attributed.zh + " · 已付 " + paid.zh
        var en: String = attributed.en + (deal.attributed == 1 ? " referral" : " referrals") + " · " + paid.en + " paid"
        if let refunded = deal.refunded, refunded > 0 {
            zh += " · 退款 \(refunded)"
            en += " · \(refunded) refunded"
        }
        return CheinCopy(zh: zh, en: en)
    }

    private func liveBody(_ value: L05JourneyPromoLive) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !value.buckets.isEmpty || value.heldOrders != nil {
                PromoGroup {
                    ForEach(value.buckets) { bucket in
                        if bucket.kind == "paid" {
                            // Live: no arrow and no tap. withdraw-history lists the wallet's withdrawals only, never
                            // invitation income; the sample 已到账 row keeps its arrow as the approved HTML has it.
                            L05Cell(
                                title: Self.bucketTitle(bucket.kind),
                                subtitle: bucket.count.map { CheinCopy(zh: "\($0) 笔", en: $0 == 1 ? "1 payout" : "\($0) payouts") },
                                value: Self.amount(bucket),
                                strong: true
                            )
                        } else {
                            L05Cell(
                                title: Self.bucketTitle(bucket.kind),
                                subtitle: bucket.count.map { CheinCopy(zh: "\($0) 笔", en: $0 == 1 ? "1 payout" : "\($0) payouts") },
                                value: Self.amount(bucket),
                                strong: bucket.kind == "confirmed"
                            )
                        }
                    }
                    if let held = value.heldOrders {
                        L05Cell(
                            title: CheinCopy(zh: "待核算", en: "Awaiting calculation"),
                            value: CheinCopy(zh: "\(held) 笔待核算", en: "\(held) pending")
                        )
                    }
                }
            }
            if !value.deals.isEmpty {
                PromoGroupTitle(title: CheinCopy(zh: "成交", en: "Sales"))
                PromoGroup {
                    ForEach(value.deals) { deal in
                        L05Cell(
                            title: deal.title.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "主题", en: "Theme"),
                            subtitle: Self.dealLine(deal)
                        )
                    }
                }
            }
            if !value.hasRecords {
                L05Status(symbol: "tray", title: CheinCopy(zh: "暂无可核实记录", en: "No verifiable records"), boxed: true)
            }
            if !value.links.isEmpty {
                PromoGroupTitle(title: CheinCopy(zh: "我的邀请链接", en: "My invite link"))
                PromoGroup {
                    ForEach(value.links) { link in
                        if link.active, let shareLink = link.shareLink {
                            // An active invite link shares exactly its own link (with its token), never the app link.
                            let title: CheinCopy = link.title.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "主题", en: "Theme")
                            L05Cell(
                                title: title,
                                subtitle: Self.expiry(link.expires),
                                value: CheinCopy(zh: "有效", en: "Valid"),
                                chevron: true
                            ) {
                                sharing = (title, shareLink)
                                covers.append(L05Cover(kind: "share", full: false, title: CheinCopy(zh: "分享", en: "Share")))
                            }
                        } else if link.active {
                            // No link of its own: the row shows its state only.
                            L05Cell(
                                title: link.title.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "主题", en: "Theme"),
                                subtitle: Self.expiry(link.expires),
                                value: CheinCopy(zh: "有效", en: "Valid")
                            )
                        } else {
                            L05Cell(
                                title: link.title.map { CheinCopy(zh: $0, en: $0) } ?? CheinCopy(zh: "主题", en: "Theme"),
                                subtitle: Self.expiry(link.expires),
                                value: CheinCopy(zh: "已失效", en: "Expired")
                            )
                        }
                    }
                }
            }
            Color.clear.frame(height: CheinSpace.titleToContent)
        }
    }

    @ViewBuilder
    private var blockedBody: some View {
        switch state {
        case "loading":
            L05InvSkeleton(kind: .list)
        case "signed-out":
            L05Status(symbol: "person", title: CheinCopy(zh: "登录后查看", en: "Sign in to view"), actionTitle: CheinCopy(zh: "登录", en: "Sign in"), boxed: true) {
                l05.open(CheinLink.to("login"))
            }
        case "error":
            L05Status(symbol: "exclamationmark.triangle", title: CheinCopy(zh: "收益暂未加载", en: "Earnings not loaded yet"), detail: CheinCopy(zh: "网络异常，请稍后重试", en: "Network error. Please try again later."), actionTitle: CheinCopy(zh: "重新加载", en: "Reload"), boxed: true, busy: true) {
                retry()
            }
        case "missing-param":
            L05Status(symbol: "point.topleft.down.to.point.bottomright.curvepath", title: CheinCopy(zh: "链接已失效", en: "Link has expired"), actionTitle: CheinCopy(zh: "返回", en: "Back"), boxed: true) {
                l05.back()
            }
        case "unavailable":
            L05Unavailable()
        case "empty":
            L05Status(symbol: "tray", title: CheinCopy(zh: "暂无可核实记录", en: "No verifiable records"), boxed: true)
        default:
            EmptyView()
        }
    }

    private var live: some View {
        VStack(alignment: .leading, spacing: 0) {
            PromoGroup {
                L05Cell(
                    title: CheinCopy(zh: "已到账", en: "Received"),
                    subtitle: CheinCopy(zh: "3 笔", en: "3 payouts"),
                    value: CheinCopy(zh: "¥ 36.00", en: "¥ 36.00"),
                    strong: true,
                    chevron: true
                ) { l05.open(CheinLink.to("withdraw-history")) }
                L05Cell(
                    title: CheinCopy(zh: "待结算", en: "Awaiting settlement"),
                    subtitle: CheinCopy(zh: "1 笔", en: "1 payout"),
                    value: CheinCopy(zh: "¥ 12.00", en: "¥ 12.00"),
                    strong: true
                )
                L05Cell(title: CheinCopy(zh: "待核算", en: "Awaiting calculation"), value: CheinCopy(zh: "¥ 8.00", en: "¥ 8.00"))
            }
            PromoGroupTitle(title: CheinCopy(zh: "成交", en: "Sales"))
            PromoGroup {
                L05Cell(title: CheinCopy(zh: "外滩夜行 · 圣诞颂歌", en: "Bund Night Walk · Christmas Carol"), subtitle: CheinCopy(zh: "来源 5 · 已付 3 · 退款 1", en: "5 referrals · 3 paid · 1 refunded"))
                L05Cell(title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"), subtitle: CheinCopy(zh: "来源 2 · 已付 1", en: "2 referrals · 1 paid"))
            }
            PromoGroupTitle(title: CheinCopy(zh: "我的邀请链接", en: "My invite link"))
            PromoGroup {
                L05Cell(
                    title: CheinCopy(zh: "外滩夜行 · 圣诞颂歌", en: "Bund Night Walk · Christmas Carol"),
                    subtitle: CheinCopy(zh: "12月20日 过期", en: "Expires Dec 20"),
                    value: CheinCopy(zh: "有效", en: "Valid"),
                    chevron: true
                ) { covers.append(L05Cover(kind: "share", full: false, title: CheinCopy(zh: "分享", en: "Share"))) }
                L05Cell(
                    title: CheinCopy(zh: "街头寻味猎人", en: "Street Food Hunter"),
                    subtitle: CheinCopy(zh: "12月1日 过期", en: "Expires Dec 1"),
                    value: CheinCopy(zh: "已过期", en: "Expired")
                )
            }
            .padding(.bottom, CheinSpace.titleToContent)
        }
    }
}

/// The promo list card (`.group{padding:6px 0}`); a row with a second line is 70 pt high by its own padding.
private struct PromoGroup<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }
            .padding(.vertical, 6)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
            .padding(.horizontal, CheinSpace.side)
    }
}

/// The promo group heading (成交 / 我的邀请链接): 15 pt semibold secondary, 30 pt above, 32 pt from the edge, 12 pt over its card.
private struct PromoGroupTitle: View {
    let title: CheinCopy

    var body: some View {
        L05Text(copy: title, style: .subhead, weight: .semibold, color: CheinColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, CheinSpace.side * 2)
            .padding(.top, CheinSpace.sectionTop)
            .padding(.bottom, CheinRadius.s)
            .accessibilityAddTraits(.isHeader)
    }
}
