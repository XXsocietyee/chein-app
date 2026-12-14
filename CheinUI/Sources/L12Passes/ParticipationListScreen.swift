import CheinAssets
import CheinDesign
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
    @State private var emptyActionTaps = 0

    init(state: String, showsBack: Bool) {
        self.state = state
        self.showsBack = showsBack
        _live = State(initialValue: state)
    }

    private var logInTitle: CheinCopy { CheinCopy(zh: "登录后查看", en: "Sign in to view") }
    private var logInDetail: CheinCopy {
        CheinCopy(zh: "登录后查看你参与过的活动", en: "Sign in to view events you’ve joined")
    }
    private var logIn: CheinCopy { CheinCopy(zh: "登录", en: "Sign in") }

    private var records: [L12Record] {
        guard live != "empty" else { return [] }
        if tab == 0 { return L12Data.records }
        return L12Data.records.filter { $0.tab == tab }
    }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: L12Metric.none) {
                    L12LargeTitle(text: L12Copy.myParticipation.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, L12Metric.tight)
                        .padding(.bottom, CheinSpace.titleToContent)
                    if live == "signed-out" {
                        L12Status(
                            symbol: "person",
                            title: logInTitle.text(lang),
                            detail: logInDetail.text(lang),
                            actionTitle: logIn.text(lang)
                        ) { session.open(CheinLink.to("login")) }
                    } else {
                        L12FillTabs(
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
                            .padding(.top, L12PassMetric.tilePad)
                    }
                }
                .padding(.bottom, CheinSpace.sectionTop)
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
                L12LibraryDragSheet(onDismiss: { sheet = nil }) { privacy }
            }
        }
        .animation(reduceMotion ? nil : CheinMotion.glass, value: tab)
        .animation(reduceMotion ? nil : CheinMotion.push, value: live)
        .l12EdgeBack(enabled: showsBack && sheet == nil) { session.back() }
    }

    @ViewBuilder
    private var list: some View {
        if live == "loading" {
            L12RowSkeleton()
        } else if live == "error" {
            L12RetryStatus(
                symbol: "exclamationmark.triangle",
                title: L12Copy.historyFailed.text(lang),
                detail: L12Copy.networkLater.text(lang),
                retryTitle: L12Copy.retry.text(lang)
            ) { live = "normal" }
        } else if live == "empty" || records.isEmpty {
            VStack(spacing: CheinSpace.side) {
                Image(systemName: "flag")
                    .font(.chein(.title2))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(width: CheinSpace.fieldHeight, height: CheinSpace.fieldHeight)
                    .background(CheinColor.textPrimary.opacity(0.08), in: Circle())
                Text(tab == 0 ? L12Copy.emptyParticipation.text(lang) : L12Copy.emptyFilter.text(lang))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    emptyActionTaps += 1
                    session.open(CheinLink.to("activity-list"))
                } label: {
                    Text(L12Copy.seeEvents.text(lang))
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side + L12PassMetric.chipGap)
                        .frame(height: CheinHit.minimum)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .buttonStyle(L12LibraryPressStyle())
                .cheinHaptic(.medium, trigger: emptyActionTaps)
            }
            .padding(.vertical, CheinSpace.sectionTop)
            .padding(.horizontal, CheinSpace.side)
            .frame(maxWidth: .infinity)
            .overlay { CheinRadius.continuous(CheinRadius.card).stroke(CheinColor.textPrimary.opacity(0.12)) }
            .padding(.horizontal, CheinSpace.side)
        } else if live == "normal" || live == "privacy" {
            VStack(spacing: L12PassMetric.tilePad) {
                ForEach(Array(records.enumerated()), id: \.element.id) { index, record in
                    card(record)
                        .modifier(L12Rise(index: index, reduceMotion: reduceMotion))
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .animation(reduceMotion ? nil : CheinMotion.glass, value: tab)
        }
    }

    private func card(_ record: L12Record) -> some View {
        VStack(alignment: .leading, spacing: L12Metric.hair) {
            Group {
                HStack(alignment: .top, spacing: L12PassMetric.gap) {
                    thumb(record)
                    VStack(alignment: .leading, spacing: L12Metric.hair) {
                        statusBadge(record)
                        Text(record.name.text(lang))
                            .font(.chein(.subhead, weight: .bold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        meta(symbol: "calendar", text: record.date.text(lang))
                        meta(symbol: "mappin", text: "\(record.type.text(lang)) · \(record.address.text(lang))")
                        if let verify = record.verify {
                            // A.badge(verify, 'gray'): white .16 wash, primary ink
                            L12TintChip(title: verify.text(lang), tint: CheinColor.textPrimary, fill: CheinColor.textPrimary.opacity(0.16))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .allowsHitTesting(false)
            if record.voucher {
                HStack(alignment: .center, spacing: L12PassMetric.gap) {
                    Color.clear
                        .frame(width: L12PassMetric.thumb)
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                    Button {
                        session.open(CheinLink.to("ticket-detail"), params: ["id": "k1"])
                    } label: {
                        Text(L12Copy.viewReceipt.text(lang))
                            .font(.chein(.footnote, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinHit.minimum)
                            .background(CheinColor.textPrimary.opacity(0.08), in: Capsule())
                            .overlay {
                                Capsule().stroke(CheinColor.textPrimary.opacity(0.14), lineWidth: L12Metric.hair / 8)
                            }
                    }
                    .buttonStyle(L12LibraryPressStyle())
                }
            }
        }
        .padding(L12PassMetric.inset)
        .background {
            Button {
                session.open(CheinLink.to("participation-detail"), params: ["id": record.id])
            } label: {
                CheinRadius.continuous(CheinRadius.m).fill(CheinColor.surface)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L12LibraryPressStyle())
            .accessibilityLabel(record.name.text(lang))
        }
    }

    private func thumb(_ record: L12Record) -> some View {
        ZStack {
            CheinColor.secondaryFill
            CheinPicture(record.img)
        }
        .frame(width: L12PassMetric.thumb, height: L12PassMetric.thumb)
        .clipShape(CheinRadius.continuous(CheinRadius.s))
        .accessibilityHidden(true)
    }

    private func statusBadge(_ record: L12Record) -> some View {
        let tint = toneInk(record.tone)
        return L12TintChip(
            title: record.status.text(lang),
            tint: record.tone == .neutral ? CheinColor.textPrimary : tint,
            fill: record.tone == .neutral ? CheinColor.textPrimary.opacity(0.16) : tint.opacity(0.2)
        )
    }

    private func toneInk(_ tone: L12Tone) -> Color {
        switch tone {
        case .success: CheinColor.success
        case .accent: CheinColor.accent
        case .neutral: CheinColor.textSecondary
        }
    }

    private func meta(symbol: String, text: String) -> some View {
        // .m: 12 pt ink3 line, 12 pt glyph, 4 pt gap
        HStack(alignment: .firstTextBaseline, spacing: L12Metric.hair) {
            Image(systemName: symbol)
                .font(.chein(.caption))
                .frame(minWidth: L12Metric.tight + L12Metric.hair)
            Text(text)
                .font(.chein(.caption))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(CheinColor.textTertiary)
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

    private var privacy: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L12SheetTitle(title: L12Copy.privacy.text(lang), symbol: "lock")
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
        }
    }
}
