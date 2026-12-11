import SwiftUI

// pq-last 12-10: the two join-view shapes of MP `pages/topic/merchantinfo` that pq-merchant left out.
// 1. Multi-station switcher (MP components/project-join wxml:12-21, merchantinfo.js:2020-2029 + 2105-2116): a merchant
//    may run several stations on one topic (`project/home` → `join.registrations`, PR #585). With two or more, a strip
//    「你在本主题承接了 N 站」 + one chip per station sits above the hero; picking a chip re-reads that registration
//    through the same `api/registration/merchant/info` detail (MerchantInfoWorkspace.loadJoinDetail) — "the same page,
//    another record", never a new shape. One station renders nothing, exactly like the MP.
// 2. chapterProject join variant (MP project-join wxml:80-128, merchantinfo.js:2120-2150): a free-exploration chapter
//    merchant has `join.chapterApplications` and no registration. The page shows 我的节点 (`api/merchant/chapter-node/mine`,
//    the existing `.chapterNodes(topicID:)` read) and 我的章节供给 (the applications from `project/home`), and none of the
//    registration sections or the bottom bar. 节点NPC and 配置节点 open the existing native routes; 填写实际供给 / 撤回申请 /
//    供给无变化，重新确认 / 暂停供给 have no reviewed native write here and stay gated (the workspace explainer).

struct MerchantInfoStation: Identifiable, Equatable {
    let id: Int
    /// MP `r.nodeName || r.chapterName`; nil shows 未命名节点.
    let name: String?

    /// MP js:2110-2112: only two or more stations become a switcher.
    static func list(home: MerchantContentValue) -> [MerchantInfoStation] {
        let all: [MerchantInfoStation] = (home["join"]["registrations"].array ?? []).compactMap { row in
            guard let id = row["id"].integer, id > 0 else { return nil }
            let name = [row["nodeName"].text, row["chapterName"].text]
                .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty }
            return MerchantInfoStation(id: id, name: name)
        }
        return all.count > 1 ? all : []
    }
}

/// MP `.my-stations`: hint line over a horizontally scrolling chip bar; the active station is the selected chip.
@MainActor struct MerchantInfoStationSwitcher: View {
    let stations: [MerchantInfoStation]
    let activeID: Int?
    let onSelect: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("pql.merchantinfo.stations.hint \(stations.count)")
                .cyText(.meta)
                .foregroundStyle(.secondary)
            ScrollView(.horizontal) {
                HStack(spacing: CYDS.Space.x2) {
                    ForEach(stations) { station in
                        Group {
                            if let name = station.name {
                                CYFilterChip(verbatim: name, systemImage: "mappin.and.ellipse", isSelected: station.id == activeID) {
                                    select(station.id)
                                }
                            } else {
                                CYFilterChip("pql.merchantinfo.stations.unnamed", systemImage: "mappin.and.ellipse", isSelected: station.id == activeID) {
                                    select(station.id)
                                }
                            }
                        }
                        .accessibilityIdentifier("pql.merchantinfo.station.\(station.id)")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .accessibilityIdentifier("pql.merchantinfo.stations")
    }

    private func select(_ id: Int) {
        // MP switchStation: the current station is a no-op.
        guard id != activeID else { return }
        onSelect(id)
    }
}

/// MP project-join `<block wx:if="{{ chapterProject }}">`: 我的节点 then 我的章节供给.
@MainActor struct MerchantInfoChapterProjectSections: View {
    let service: any MerchantContentServing
    @ObservedObject var workspace: MerchantInfoWorkspace
    let applications: [MerchantContentValue]
    let topicID: Int?
    let readOnly: Bool

    private enum NodesPhase: Equatable { case loading, failed, loaded([MerchantContentValue]) }
    @State private var nodes: NodesPhase = .loading
    @State private var attempt = 0
    @Environment(\.locale) private var locale

    var body: some View {
        Section {
            switch nodes {
            case .loading:
                CYSkeleton(variant: .row, label: "pql.merchantinfo.chapter.nodesLoading")
            case .failed:
                // MP cy-error 我的节点加载失败 · 重试 (retryMyChapterNodes).
                Text("pql.merchantinfo.chapter.nodesFailed").cyText(.meta)
                Button("action.retry") { attempt += 1 }
                    .accessibilityIdentifier("pql.merchantinfo.chapter.nodesRetry")
            case .loaded(let rows) where rows.isEmpty:
                Text("pql.merchantinfo.chapter.noNodes").cyText(.meta).foregroundStyle(.secondary)
            case .loaded(let rows):
                ForEach(Array(rows.enumerated()), id: \.offset) { _, node in nodeRow(node) }
            }
        } header: {
            Text("pql.merchantinfo.chapter.myNodes")
                .task(id: "\(topicID ?? 0)|\(attempt)|\(service.scope.uuidString)") { await loadNodes() }
        }
        .accessibilityIdentifier("pql.merchantinfo.chapter.nodes")
        Section {
            ForEach(Array(applications.enumerated()), id: \.offset) { _, row in applicationRow(row) }
        } header: { Text("pql.merchantinfo.chapter.mySupply") }
        .accessibilityIdentifier("pql.merchantinfo.chapter.supply")
    }

    // MARK: 我的节点

    @ViewBuilder private func nodeRow(_ node: MerchantContentValue) -> some View {
        let audit = node["nodeAuditStatus"].integer ?? 0
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            Group {
                if let name = trimmed(node["name"].text) { Text(verbatim: name) } else { Text("pql.merchantinfo.stations.unnamed") }
            }
            .cyText(.body)
            HStack(spacing: 0) {
                if let address = trimmed(node["address"].text) { Text(verbatim: address) } else { Text("pql.merchantinfo.chapter.noAddress") }
                Text(verbatim: " · ")
                Text(LocalizedStringKey(Self.auditKey(audit)))
            }
            .cyText(.meta)
            .foregroundStyle(.secondary)
            if let reason = trimmed(node["nodeAuditReason"].text) {
                Text("pql.merchantinfo.chapter.rejectReason \(reason)").cyText(.meta).foregroundStyle(.secondary)
            }
            if audit == 1, !readOnly, let id = node["id"].integer, id > 0 {
                NavigationLink { MerchantContentDocumentView(service: service, query: .npc(nodeID: id)) } label: {
                    Text("pql.merchantinfo.chapter.nodeNpc")
                }
                .accessibilityIdentifier("pql.merchantinfo.chapter.npc.\(id)")
            } else if audit == 2 {
                Text("pql.merchantinfo.chapter.afterApproval").cyText(.meta).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: 我的章节供给

    @ViewBuilder private func applicationRow(_ row: MerchantContentValue) -> some View {
        let status = row["status"].integer ?? 0
        let offerState = row["offerState"].text
        let withdrawn = offerState == "WITHDRAWN"
        let active = !withdrawn && (row["offerActive"].flag == true || row["offerActive"].integer == 1)
        let replacement = (row["replacementOfOfferId"].integer ?? 0) > 0
        let pendingReview = replacement && status == 1 && (row["offerId"].integer ?? 0) > 0 && offerState == "INACTIVE" && !active
            && trimmed(row["offerWithdrawReason"].text) == nil
        let termsKey = Self.termsKey(row["termsMode"].text)
        let chapterID = row["chapterId"].integer ?? 0
        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
            HStack(spacing: 0) {
                if let name = trimmed(row["chapterName"].text) { Text(verbatim: name) } else { Text("pql.merchantinfo.chapter.unnamedChapter") }
                Text(verbatim: " · ")
                Text(LocalizedStringKey(Self.statusKey(status: status, source: row["source"].integer, withdrawn: withdrawn)))
            }
            .cyText(.body)
            if let termsKey { Text(LocalizedStringKey(termsKey)).cyText(.meta).foregroundStyle(.secondary) }
            if active {
                supplyActiveLine(row)
            }
            if pendingReview { Text("pql.merchantinfo.chapter.offerPending").cyText(.meta).foregroundStyle(.secondary) }
            if withdrawn, let reason = trimmed(row["offerWithdrawReason"].text) {
                Text(verbatim: reason).cyText(.meta).foregroundStyle(.secondary)
            }
            if !readOnly {
                // MP canConfigureNode (status 0/1, offer not withdrawn) → 配置节点 (the existing node authoring form).
                if !withdrawn, status == 0 || status == 1, chapterID > 0 {
                    NavigationLink { MerchantContentEditView(service: service, query: .nodeAuthoring(chapterID: chapterID), kind: .chapterNode(chapterID)) } label: {
                        Text("pql.merchantinfo.chapter.configureNode")
                    }
                    .accessibilityIdentifier("pql.merchantinfo.chapter.configure.\(chapterID)")
                }
                // MP canSubmitOffer / canWithdraw / canReconfirmCircleSupply: writes with no reviewed native route here.
                if !withdrawn, !pendingReview, status == 1, !active, termsKey != nil {
                    gatedButton("pql.merchantinfo.chapter.submitOffer")
                }
                if !withdrawn, status == 0 {
                    gatedButton("pql.merchantinfo.chapter.withdraw")
                }
                if active, (row["offerId"].integer ?? 0) > 0, trimmed(row["circleThemeCode"].text) != nil {
                    gatedButton("pql.merchantinfo.chapter.reconfirm")
                    gatedButton("pql.merchantinfo.chapter.pause")
                }
            }
            if status == 1, !active, !withdrawn, !pendingReview, termsKey == nil {
                Text("pql.merchantinfo.chapter.termsUnread").cyText(.meta).foregroundStyle(.secondary)
            }
        }
    }

    /// 实际供给已生效 · 剩余 X / Y · 最近确认 YYYY-MM-DD (MP quotaLeftText / circleSupplyCheckedAtText).
    @ViewBuilder private func supplyActiveLine(_ row: MerchantContentValue) -> some View {
        let total = row["offerQuotaTotal"].integer ?? 0
        let used = row["offerQuotaUsed"].integer ?? 0
        let checked = trimmed(row["circleSupplyCheckedAt"].text).map { String($0.prefix(10)) }
        VStack(alignment: .leading, spacing: 2) {
            Text("pql.merchantinfo.chapter.offerActive")
            if total > 0 {
                Text("pql.merchantinfo.chapter.quotaLeft \(LocaleDisplay.number(max(0, total - used), locale: locale)) \(LocaleDisplay.number(total, locale: locale))")
            }
            if let checked { Text("pql.merchantinfo.chapter.checkedAt \(checked)") }
        }
        .cyText(.meta)
        .foregroundStyle(.secondary)
    }

    private func gatedButton(_ title: LocalizedStringKey) -> some View {
        Button { workspace.open(.support) } label: { Text(title) }
            .buttonStyle(.cy(.link, fullWidth: false))
            .frame(minHeight: CYSpacing.minTouchTarget, alignment: .leading)
    }

    private func loadNodes() async {
        guard let topicID else { nodes = .failed; return }
        nodes = .loading
        do {
            let snapshot = try await service.load(.chapterNodes(topicID: topicID))
            guard !Task.isCancelled else { return }
            guard snapshot.scope == service.scope else { nodes = .failed; return }
            let rows = snapshot.value.array ?? snapshot.value["rows"].array
            nodes = rows.map { NodesPhase.loaded($0) } ?? .failed
        } catch {
            guard !Task.isCancelled else { return }
            nodes = .failed
        }
    }

    private func trimmed(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }

    /// MP chapterNodeAuditLabel: 1 已通过 · 2 已驳回 · else 待审核.
    static func auditKey(_ status: Int) -> String {
        switch status { case 1: return "pql.merchantinfo.chapter.approved"; case 2: return "pql.merchantinfo.chapter.rejected"; default: return "pql.merchantinfo.chapter.pending" }
    }

    /// MP statusLabel: 已退出供给 / 待接受邀请 (status 0, source 1) / chapterApplicationStatusLabel.
    static func statusKey(status: Int, source: Int?, withdrawn: Bool) -> String {
        if withdrawn { return "pql.merchantinfo.chapter.withdrawn" }
        if status == 0, source == 1 { return "pql.merchantinfo.chapter.awaitingInvite" }
        return auditKey(status)
    }

    /// MP termsModeLabel: PERK 权益承接 · REVSHARE 计酬承接 · TRAFFIC 引流承接.
    static func termsKey(_ mode: String?) -> String? {
        switch mode {
        case "PERK": return "pql.merchantinfo.chapter.terms.perk"
        case "REVSHARE": return "pql.merchantinfo.chapter.terms.revshare"
        case "TRAFFIC": return "pql.merchantinfo.chapter.terms.traffic"
        default: return nil
        }
    }
}
