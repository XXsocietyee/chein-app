import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

struct ParticipationListScreen: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var tab: Int
    @State private var sheet: L12Sheet?
    /// The record whose `detail` sheet (参与详情) is open; a row tap opens it (proto `data-sheet="detail"`).
    @State private var picked: L12Record?
    /// True while the system pull-to-refresh runs (proto `refreshing`: 正在更新参与记录 above the filter).
    @State private var refreshing: Bool
    /// Live participations; nil keeps the sample records (previews, CheinHost, tests).
    @State private var feed: [L12Record]?
    /// Live 我的角色卡, per record id: the theme id when its role card exists, "" when it does not. Filled only by the
    /// probe of a record's sheet, never for the whole list; the long-press menu offers the row once it is known.
    @State private var characterTopics: [String: String] = [:]

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        // `detail`, `filter-empty` and `refreshing` are the list itself with the sheet open, the 未开始 filter
        // selected (no sample record is upcoming) or a pull-to-refresh in flight.
        let base = ["detail", "filter-empty", "refreshing"].contains(state) ? "normal" : state
        // Live: loading until the first read lands, so no sample row renders first.
        _live = State(initialValue: L12Live.data != nil && base == "normal" ? "loading" : base)
        _tab = State(initialValue: state == "filter-empty" ? 1 : 0)
        _refreshing = State(initialValue: state == "refreshing")
        _picked = State(initialValue: state == "detail" && L12Live.data == nil ? L12Data.records.first : nil)
    }

    /// Pull-to-refresh: the live read, or a short beat on the sample path so the state is visible.
    private func refresh() async {
        refreshing = true
        if L12Live.data != nil {
            await loadLive(quiet: true)
        } else {
            try? await Task.sleep(nanoseconds: 900_000_000)
        }
        refreshing = false
    }

    private var records: [L12Record] {
        guard live != "empty" else { return [] }
        let all = feed ?? L12Data.records
        if tab == 0 { return all }
        return all.filter { $0.tab == tab }
    }

    private func loadLive(quiet: Bool) async {
        guard let data = L12Live.data else { return }
        guard data.isSignedIn else {
            feed = nil
            live = "signed-out"
            return
        }
        if !quiet || feed == nil { live = "loading" }
        let result = await data.participations()
        switch result {
        case .loaded(let values):
            feed = values.map(L12Live.record)
            live = values.isEmpty ? "empty" : "normal"
        case .empty:
            feed = []
            live = "empty"
        case .failed:
            // mycanyu keeps an existing snapshot silently when a refresh fails.
            if feed == nil { live = "error" }
        case .loading:
            break
        }
    }

    var body: some View {
        L12ParticipationNav(showsBack: showsBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    L12PaperTitle(text: L12Copy.myParticipation.text(lang))
                    if live == "signed-out" {
                        L12Unavailable(
                            symbol: "person.fill",
                            title: L12Copy.r2SignInTitle.text(lang),
                            actionTitle: L12Copy.r2SignIn.text(lang)
                        ) { session.signIn() }
                    } else {
                        if refreshing {
                            L12RefreshingLine(text: L12Copy.refreshingRecords.text(lang))
                                .transition(.opacity)
                        }
                        L12Segment(
                            titles: [
                                L12Copy.all.text(lang),
                                L12Copy.notStarted.text(lang),
                                L12Copy.inProgress.text(lang),
                                L12Copy.completed.text(lang)
                            ],
                            selection: $tab
                        )
                        list
                            .id(tab)
                            .transition(.opacity)
                            .padding(.top, 14)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
            .refreshable { await refresh() }
        }
        // The kit sheet frame (C · medium): detents, drag indicator and corner radius come from CheinDesign.
        .cheinSheet(item: $picked) { record in
            L12RecordSheet(record: record, receiptID: feed == nil ? "k1" : record.id, showsCharacter: feed == nil,
                           probesCharacter: feed != nil, knownCharacterTopic: characterTopics[record.id],
                           foundCharacter: { topic in characterTopics[record.id] = topic }) { id, params in
                picked = nil
                session.open(CheinLink.to(id), params: params)
            }
        }
        .task(id: live) {
            guard live == "privacy" else { return }
            try? await Task.sleep(nanoseconds: 380_000_000)
            guard !Task.isCancelled, live == "privacy" else { return }
            sheet = .privacy
        }
        .overlay {
            if sheet == .privacy {
                L12LibraryDragSheet(onDismiss: { sheet = nil }) { dismiss in
                    L12SheetTitle(
                        title: L12Copy.privacy.text(lang), dismiss: dismiss,
                        primary: (L12Copy.agreeContinue.text(lang), false, acceptPrivacy)
                    )
                    privacy
                }
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: tab)
        .animation(reduceMotion ? nil : CheinMotion.push, value: live)
        .animation(reduceMotion ? nil : CheinMotion.glass, value: refreshing)
        .task { await loadLive(quiet: false) }
    }

    @ViewBuilder
    private var list: some View {
        if live == "loading" {
            L12PaperSkeleton(kind: .list)
        } else if live == "error" {
            L12RetryStatus(
                symbol: "wifi.slash",
                title: L12Copy.r2HistoryFailed.text(lang),
                detail: L12Copy.r2CheckNetwork.text(lang),
                retryTitle: L12Copy.r2TryAgain.text(lang)
            ) {
                if L12Live.data != nil {
                    await loadLive(quiet: true)
                    return live != "error"
                }
                live = "normal"
                return true
            }
        } else if live == "empty" || records.isEmpty {
            L12Unavailable(
                seal: "参",
                title: tab == 0 ? L12Copy.r2EmptyRecords.text(lang) : L12Copy.r2EmptyRecordFilter.text(lang),
                actionTitle: tab == 0 ? L12Copy.r2BrowseEvents.text(lang) : nil
            ) { session.open(CheinLink.to("activity-list")) }
        } else {
            L12PaperList {
                ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                    row(record, divider: index > 0)
                        .modifier(L12Rise(index: index, reduceMotion: reduceMotion))
                }
            }
        }
    }

    /// `.r2-row.r2ta-rec`: 60 pt cover, name, `type · date`, the state dot, chevron. A tap opens the 参与详情
    /// sheet; long-press offers the same actions (报名凭证 / 完整详情 / 我的角色卡).
    private func row(_ record: L12Record, divider: Bool) -> some View {
        Button {
            picked = record
        } label: {
            HStack(alignment: .center, spacing: 14) {
                L12LeadPicture(path: record.img)
                    .frame(width: 60, height: 60)
                    .background(CheinPaper.raised)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(record.name.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
                    // Largest text: name and `type · date` are whole, never "…".
                    Text([record.type.text(lang), record.date.text(lang)].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                        .fixedSize(horizontal: false, vertical: typeSize.isAccessibilitySize)
                    CheinStatusDot(record.status.text(lang), tone: tone(record))
                        .padding(.top, 7)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinPaper.ink3)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 95, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(CheinPaperRowPress())
        .overlay(alignment: .top) {
            if divider { CheinPaperHairline(inset: 90) }
        }
        .accessibilityElement(children: .combine)
        .contextMenu {
            if record.voucher {
                Button {
                    session.open(CheinLink.to("ticket-detail"), params: ["id": feed == nil ? "k1" : record.id])
                } label: {
                    Label(L12Copy.receipt.text(lang), systemImage: "ticket")
                }
            }
            Button {
                session.open(CheinLink.to("participation-detail"), params: ["id": record.id])
            } label: {
                Label(L12Copy.fullDetails.text(lang), systemImage: "doc.text")
            }
            // Live: only once the record's sheet found its role card (`characterTopics`); `character` takes the theme id.
            if feed == nil || !(characterTopics[record.id] ?? "").isEmpty {
                Button {
                    if feed == nil {
                        session.open(CheinLink.to("character"))
                    } else if let topic = characterTopics[record.id], !topic.isEmpty {
                        session.open(CheinLink.to("character"), params: ["param": topic])
                    }
                } label: {
                    Label(L12Copy.myCharacter.text(lang), systemImage: "person.crop.rectangle")
                }
            }
        }
    }

    /// State is never colour alone: the word sits beside the dot.
    private func tone(_ record: L12Record) -> CheinStatusDot.Tone {
        switch record.tab {
        case 1: .warn
        case 2, 3: .ok
        default: .off
        }
    }

    private var agreeLine: some View {
        Text(L12Copy.continueAgree.text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func agreeLink(_ title: String, fills: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: fills ? .infinity : nil, minHeight: CheinHit.minimum, alignment: .leading)
        }
        .buttonStyle(L12LibraryPressStyle())
    }

    private func acceptPrivacy() {
        live = "normal"
        sheet = nil
    }

    private var privacy: some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            VStack(alignment: .leading, spacing: L12Metric.tight) {
                Text(CheinCopy(zh: "• 仅在你使用对应功能时收集必要信息", en: "• Collects only the necessary information when you use the related feature").text(lang))
                Text(CheinCopy(zh: "• 可随时在「设置 · 隐私与定位」中撤回授权", en: "• You can withdraw permission anytime in Settings · Privacy & Location").text(lang))
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: L12Metric.tight) {
                    agreeLine
                    agreeLink(L12Copy.terms.text(lang)) {
                        sheet = nil
                        session.open(CheinLink.to("legal"))
                    }
                    agreeLink(L12Copy.privacyGuide.text(lang)) {
                        sheet = nil
                        session.open(CheinLink.to("privacy"))
                    }
                }
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    agreeLine
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    agreeLink(L12Copy.terms.text(lang), fills: true) {
                        sheet = nil
                        session.open(CheinLink.to("legal"))
                    }
                    agreeLink(L12Copy.privacyGuide.text(lang), fills: true) {
                        sheet = nil
                        session.open(CheinLink.to("privacy"))
                    }
                }
            }
            CheinButton(L12Copy.agreeContinue.text(lang), action: acceptPrivacy)
            CheinButton(L12Copy.notNow.text(lang), kind: .secondary) {
                sheet = nil
                session.back()
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
        .padding(.bottom, CheinHit.minimum)
    }
}

/// proto `live(...)`: the pulsing jade dot and one footnote line while a refresh runs.
private struct L12RefreshingLine: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let text: String
    @State private var pulse = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(CheinPaper.jade)
                .frame(width: 7, height: 7)
                .background {
                    Circle()
                        .fill(CheinPaper.jade.opacity(0.35))
                        .frame(width: 13, height: 13)
                        .scaleEffect(pulse ? 1.25 : 0.85)
                }
                .accessibilityHidden(true)
            Text(text)
                .font(.chein(.footnote, weight: .medium))
                .foregroundStyle(CheinPaper.ink2)
        }
        .padding(.horizontal, L12Paper.side)
        .padding(.bottom, 10)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
    }
}

/// proto `pl.sheets.detail`: medium system sheet — square stamp, status kicker, serif name, address, then
/// 报名凭证 / 完整详情 / 我的角色卡. Close leading in `.cancellationAction`.
private struct L12RecordSheet: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    let record: L12Record
    let receiptID: String
    /// Previews: the sample row without a theme id.
    let showsCharacter: Bool
    /// Live: probe this record's role card once when the sheet opens, unless `knownCharacterTopic` already answers.
    let probesCharacter: Bool
    /// The list's earlier answer for this record: a theme id, "" for no card, nil when not asked yet.
    let knownCharacterTopic: String?
    let foundCharacter: (String) -> Void
    let open: (String, [String: String]) -> Void
    @State private var probedCharacterTopic: String?

    private var characterTopic: String? {
        let topic: String? = knownCharacterTopic ?? probedCharacterTopic
        guard let topic, !topic.isEmpty else { return nil }
        return topic
    }

    private var dot: Color {
        switch record.tab {
        case 1: CheinPaper.warn
        case 2, 3: CheinPaper.jade
        default: CheinPaper.ink3
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .center, spacing: 16) {
                        CheinPaperStamp(border: 7, hole: 3.2, pitch: 9) {
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .overlay { L12Cover(path: record.img) }
                                .clipped()
                        }
                        .frame(width: 120)
                        .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 6) {
                            L12Kicker(dot: dot, parts: [record.status.text(lang), record.type.text(lang)])
                                .font(.chein(.footnote, weight: .medium))
                                .foregroundStyle(CheinPaper.ink2)
                            Text(record.name.text(lang))
                                .font(.cheinSerif(24, relativeTo: .title2))
                                .foregroundStyle(CheinPaper.ink)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            if !record.address.text(lang).isEmpty {
                                Text(record.address.text(lang))
                                    .font(.chein(.subhead))
                                    .foregroundStyle(CheinPaper.ink2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, L12Paper.side)
                    L12PaperList {
                        if record.voucher {
                            CheinPaperA1Row(lead: .well("ticket.fill"), title: L12Copy.receipt.text(lang), action: {
                                open("ticket-detail", ["id": receiptID])
                            })
                        }
                        CheinPaperA1Row(lead: .well("doc.text.fill"), title: L12Copy.fullDetails.text(lang), divider: record.voucher, action: {
                            open("participation-detail", ["id": record.id])
                        })
                        if showsCharacter {
                            CheinPaperA1Row(lead: .well("person.fill"), title: L12Copy.myCharacter.text(lang), divider: true, action: {
                                open("character", [:])
                            })
                        } else if let topic = characterTopic {
                            CheinPaperA1Row(lead: .well("person.fill"), title: L12Copy.myCharacter.text(lang), divider: true, action: {
                                open("character", ["param": topic])
                            })
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(CheinPaper.ground)
            .navigationTitle(L12Copy.r2DetailTitle.text(lang))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.chein(.body, weight: .semibold))
                    }
                    .foregroundStyle(CheinPaper.ink)
                    .accessibilityLabel(Text(L12Copy.closeSheet.text(lang)))
                }
            }
        }
        .task(id: record.id) {
            guard probesCharacter, knownCharacterTopic == nil, let data = L12Live.data else { return }
            let asked: String = record.id
            let topic: String? = await data.characterCardTopic(recordID: asked)
            guard !Task.isCancelled, record.id == asked else { return }
            probedCharacterTopic = topic ?? ""
            foundCharacter(topic ?? "")
        }
    }
}
