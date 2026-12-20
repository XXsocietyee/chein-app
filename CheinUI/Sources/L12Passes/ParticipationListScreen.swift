import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI

struct ParticipationListScreen: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var tab = 0
    @State private var sheet: L12Sheet?
    /// Live participations; nil keeps the sample records (previews, CheinHost, tests).
    @State private var feed: [L12Record]?

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        // Live: loading until the first read lands, so no sample row renders first.
        _live = State(initialValue: L12Live.data != nil && state == "normal" ? "loading" : state)
    }

    private var logInTitle: CheinCopy { CheinCopy(zh: "登录后查看", en: "Sign in to view") }
    private var logInDetail: CheinCopy {
        CheinCopy(zh: "登录后查看你参与过的活动", en: "Sign in to view events you’ve joined")
    }
    private var logIn: CheinCopy { CheinCopy(zh: "登录", en: "Sign in") }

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
                        CheinPaperUnavailable(
                            symbol: "person",
                            title: logInTitle.text(lang),
                            detail: logInDetail.text(lang),
                            actionTitle: logIn.text(lang)
                        ) { session.signIn() }
                    } else {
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
            .refreshable { await loadLive(quiet: true) }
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
        .task { await loadLive(quiet: false) }
    }

    @ViewBuilder
    private var list: some View {
        if live == "loading" {
            L12PaperSkeleton(rows: 4)
        } else if live == "error" {
            L12RetryStatus(
                symbol: "exclamationmark.triangle",
                title: L12Copy.historyFailed.text(lang),
                detail: L12Copy.networkLater.text(lang),
                retryTitle: L12Copy.retry.text(lang)
            ) {
                if L12Live.data != nil {
                    Task { @MainActor in await loadLive(quiet: true) }
                } else {
                    live = "normal"
                }
            }
        } else if live == "empty" || records.isEmpty {
            CheinPaperUnavailable(
                symbol: "flag",
                title: tab == 0 ? L12Copy.emptyParticipation.text(lang) : L12Copy.emptyFilter.text(lang),
                actionTitle: tab == 0 ? L12Copy.seeEvents.text(lang) : nil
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

    /// `.r2-row.r2ta-rec`: 60 pt cover, name, `type · date`, the state dot, chevron. Long-press offers the
    /// prototype's detail-sheet actions (报名凭证 / 完整详情 / 我的角色卡).
    private func row(_ record: L12Record, divider: Bool) -> some View {
        Button {
            session.open(CheinLink.to("participation-detail"), params: ["id": record.id])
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
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text([record.type.text(lang), record.date.text(lang)].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                        .lineLimit(1)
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
            Button {
                session.open(CheinLink.to("character"))
            } label: {
                Label(L12Copy.myCharacter.text(lang), systemImage: "person.crop.rectangle")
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
