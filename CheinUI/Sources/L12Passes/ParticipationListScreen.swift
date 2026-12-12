import CheinDesign
import SwiftUI

struct ParticipationListScreen: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var live: String
    @State private var tab = 0
    @State private var sheet: L12Sheet?

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        _live = State(initialValue: state)
    }

    private var records: [L12Record] {
        guard live != "empty" else { return [] }
        if tab == 0 { return L12Data.records }
        return L12Data.records.filter { $0.tab == tab }
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L12LargeTitle(text: L12Copy.myParticipation.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                    if live == "signed-out" {
                        L12Status(
                            symbol: "person",
                            title: L12Copy.signInTitle.text(lang),
                            detail: L12Copy.participationSigned.text(lang),
                            actionTitle: L12Copy.login.text(lang)
                        ) { session.open("login") }
                    } else {
                        L12Tabs(
                            titles: [
                                L12Copy.all.text(lang),
                                L12Copy.notStarted.text(lang),
                                L12Copy.inProgress.text(lang),
                                L12Copy.completed.text(lang)
                            ],
                            selection: $tab
                        )
                        list
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
            }
        }
        .onAppear {
            if live == "privacy" { sheet = .privacy }
        }
        .sheet(item: $sheet) { item in
            if item == .privacy {
                privacy
            }
        }
    }

    @ViewBuilder
    private var list: some View {
        if live == "loading" {
            L12Skeleton()
        } else if live == "error" {
            L12Status(
                symbol: "exclamationmark.triangle",
                title: L12Copy.historyFailed.text(lang),
                detail: L12Copy.networkLater.text(lang),
                actionTitle: L12Copy.retry.text(lang)
            ) { live = "normal" }
        } else if records.isEmpty {
            L12Status(
                symbol: "flag",
                title: tab == 0 ? L12Copy.emptyParticipation.text(lang) : L12Copy.emptyFilter.text(lang),
                actionTitle: L12Copy.seeEvents.text(lang)
            ) { session.open("activity-list") }
        } else {
            VStack(spacing: CheinSpace.cardGap) {
                ForEach(records) { record in
                    card(record)
                }
            }
            .padding(.horizontal, CheinSpace.side)
        }
    }

    private func card(_ record: L12Record) -> some View {
        VStack(alignment: .leading, spacing: L12Metric.tight) {
            Button {
                session.open("participation-detail", params: ["id": record.id])
            } label: {
                HStack(alignment: .top, spacing: CheinSpace.side) {
                    Image(systemName: record.symbol)
                        .font(.chein(.title2))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: L12Metric.thumb, height: L12Metric.thumb)
                        .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                    VStack(alignment: .leading, spacing: L12Metric.tight) {
                        L12Badge(title: record.status.text(lang), tone: record.tone)
                        Text(record.name.text(lang))
                            .font(.chein(.body, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        meta(symbol: "calendar", text: record.date.text(lang))
                        meta(symbol: "mappin", text: "\(record.type.text(lang)) · \(record.address.text(lang))")
                        if let verify = record.verify {
                            L12Badge(title: verify.text(lang))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(record.name.text(lang))
            if record.voucher {
                L12CompactButton(title: L12Copy.viewReceipt.text(lang)) {
                    session.open("ticket-detail", params: ["id": "k1"])
                }
            }
        }
        .padding(CheinSpace.side)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func meta(symbol: String, text: String) -> some View {
        HStack(alignment: .top, spacing: L12Metric.hair) {
            Image(systemName: symbol)
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
                .frame(minWidth: CheinSpace.titleToContent, minHeight: CheinSpace.titleToContent)
            Text(text)
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var privacy: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack {
                Image(systemName: "lock")
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(L12Copy.privacy.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Spacer()
                CheinGlassClose { sheet = nil }
            }
            VStack(alignment: .leading, spacing: L12Metric.tight) {
                Text("• \(L12Copy.privacyCollect.text(lang))")
                Text("• \(L12Copy.privacyWithdraw.text(lang))")
            }
            .font(.chein(.footnote))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
            VStack(alignment: .leading, spacing: L12Metric.tight) {
                Text(L12Copy.continueAgree.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    session.open("legal")
                } label: {
                    Text(L12Copy.terms.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
                Button {
                    session.open("privacy")
                } label: {
                    Text(L12Copy.privacyGuide.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
            CheinButton(L12Copy.agreeContinue.text(lang)) {
                live = "normal"
                sheet = nil
            }
            CheinButton(L12Copy.notNow.text(lang), kind: .secondary) {
                sheet = nil
                session.back()
            }
        }
        .padding(CheinSpace.side)
        .l12Sheet(true)
    }
}
