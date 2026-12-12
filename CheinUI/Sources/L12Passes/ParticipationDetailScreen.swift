import CheinDesign
import SwiftUI

struct ParticipationDetailScreen: View {
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    let recordID: String?
    @State private var live: String
    @State private var sheet: L12Sheet?
    @State private var confirmCancel = false
    @State private var askedCancel = false
    @State private var scanBusy = false
    @State private var saveBusy = false

    init(state: String, showsBack: Bool, recordID: String?) {
        self.state = state
        self.showsBack = showsBack
        self.recordID = recordID
        _live = State(initialValue: state)
    }

    private var record: L12Record { L12Data.record(recordID) }
    private var done: Bool { live == "completed" }

    @ViewBuilder
    var body: some View {
        L12Nav(title: "", showsBack: showsBack) {
            if live == "missing-param" {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L12LargeTitle(text: L12Copy.detailTitle.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                    L12Status(
                        symbol: "exclamationmark.triangle",
                        title: L12Copy.missingRecord.text(lang),
                        detail: L12Copy.linkIncomplete.text(lang),
                        actionTitle: L12Copy.backToList.text(lang)
                    ) { session.back() }
                }
            } else if live == "loading" {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L12LargeTitle(text: L12Copy.detailTitle.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                    L12Skeleton(rows: 3, tall: true)
                }
            } else if live == "error" {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L12LargeTitle(text: L12Copy.detailTitle.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                    L12Status(symbol: "exclamationmark.triangle", title: L12Copy.detailFailed.text(lang), actionTitle: L12Copy.retry.text(lang)) {
                        live = "normal"
                    }
                }
            } else if live == "cancelled" {
                VStack(alignment: .leading, spacing: CheinSpace.side) {
                    L12LargeTitle(text: L12Copy.detailTitle.text(lang))
                        .padding(.horizontal, CheinSpace.side)
                    L12Status(
                        symbol: "checkmark",
                        title: L12Copy.signupCanceled.text(lang),
                        detail: L12Copy.refundSoon.text(lang),
                        actionTitle: L12Copy.viewOrder.text(lang)
                    ) { session.open("order-detail", params: ["id": "o1"]) }
                }
            } else {
                detail
            }
        }
        .onAppear {
            if live == "cancel-confirm", !askedCancel {
                askedCancel = true
                confirmCancel = true
            }
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .share: L12ShareSheet { sheet = nil }
            case .redeemQR: codeSheet
            case .scanVenue: scanSheet
            case .editSignup: editSheet
            case .support: supportSheet
            default: EmptyView()
            }
        }
        .overlay {
            if confirmCancel {
                L12DialogCover(
                    title: L12Copy.cancelSignupTitle.text(lang),
                    message: L12Copy.cancelSignupBody.text(lang),
                    confirm: L12Copy.cancelSignup.text(lang),
                    cancel: L12Copy.cancel.text(lang),
                    danger: true,
                    onConfirm: {
                        confirmCancel = false
                        live = "cancelled"
                    },
                    onCancel: { confirmCancel = false }
                )
            }
        }
    }

    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                L12LargeTitle(text: L12Copy.detailTitle.text(lang))
                    .padding(.horizontal, CheinSpace.side)
                HStack(alignment: .center, spacing: CheinSpace.side) {
                    Text(record.shortName.text(lang))
                        .font(.chein(.title2, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: CheinSpace.side)
                    Text(record.date.text(lang))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, L12Metric.tight)
                        .padding(.vertical, L12Metric.hair)
                        .background(CheinColor.primaryFill, in: Capsule())
                }
                .padding(.horizontal, CheinSpace.side)
                progressCard
                L12Group {
                    L12Cell(title: L12Copy.clues.text(lang), subtitle: (done ? L12Copy.cluesAll : L12Copy.cluesSome).text(lang), symbol: "map", chevron: true) {
                        session.open("roam-session")
                    }
                    Divider().padding(.leading, CheinSpace.side)
                    L12Cell(title: L12Copy.receipt.text(lang), subtitle: L12Copy.standardTicket.text(lang), symbol: "ticket", chevron: true) {
                        session.open("ticket-detail", params: ["id": "k1"])
                    }
                    Divider().padding(.leading, CheinSpace.side)
                    L12Cell(title: L12Copy.orderDetail.text(lang), symbol: "bag", chevron: true) {
                        session.open("order-detail", params: ["id": "o1"])
                    }
                    if done {
                        Divider().padding(.leading, CheinSpace.side)
                        L12Cell(title: L12Copy.badges.text(lang), subtitle: L12Copy.nightWalker.text(lang), symbol: "seal", chevron: true) {
                            session.open("badges")
                        }
                    }
                }
                if done { score }
                Text(L12Copy.onSite.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                actions
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .safeAreaInset(edge: .bottom) { bar }
    }

    private var progressCard: some View {
        Button {
            session.open("activity-detail", params: ["id": record.activityID])
        } label: {
            VStack(alignment: .leading, spacing: L12Metric.tight) {
                HStack(spacing: L12Metric.tight) {
                    L12Badge(title: L12Copy.classic.text(lang), tone: .accent)
                    Text(done ? L12Copy.completed.text(lang) : L12Copy.inProgress.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                }
                Text(L12Copy.alongRiver.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                L12Progress(fraction: done ? CGFloat(1) : CGFloat(0.4), fill: done ? CheinColor.success : CheinColor.primaryFill)
                Text(done ? L12Copy.nodesDone.text(lang) : L12Copy.nodesOpen.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, CheinSpace.side)
    }

    private var score: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            Image(systemName: "person.fill")
                .font(.chein(.title3))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(CheinColor.secondaryFill, in: Circle())
            VStack(alignment: .leading, spacing: L12Metric.hair) {
                Text(L12Copy.roleTitle.text(lang))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(L12Copy.roleMeta.text(lang))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
        .accessibilityElement(children: .combine)
    }

    private var actions: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: CheinSpace.side), GridItem(.flexible(), spacing: CheinSpace.side)],
            spacing: L12Metric.tight
        ) {
            tile(symbol: "qrcode", title: L12Copy.showCode, subtitle: L12Copy.staffScan) { sheet = .redeemQR }
            tile(symbol: "camera", title: L12Copy.scanVenue, subtitle: L12Copy.gpsOff) { sheet = .scanVenue }
            if done {
                tile(symbol: "star", title: L12Copy.roleScore, subtitle: L12Copy.thisRound) { session.open("character") }
            } else {
                tile(symbol: "pencil", title: L12Copy.editSignup, subtitle: L12Copy.editFields) { sheet = .editSignup }
            }
            tile(symbol: "bubble.left", title: L12Copy.support, subtitle: L12Copy.hours) { sheet = .support }
            if !done {
                tile(symbol: "trash", title: L12Copy.cancelSignup, subtitle: L12Copy.fullRefund, danger: true) {
                    confirmCancel = true
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func tile(symbol: String, title: CheinCopy, subtitle: CheinCopy, danger: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: L12Metric.tight) {
                Image(systemName: symbol)
                    .font(.chein(.title3))
                    .foregroundStyle(danger ? CheinColor.destructive : CheinColor.textPrimary)
                    .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum, alignment: .leading)
                Text(title.text(lang))
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(danger ? CheinColor.destructive : CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle.text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: L12Metric.tile, alignment: .leading)
            .padding(CheinSpace.side)
            .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title.text(lang))
    }

    private var bar: some View {
        HStack(spacing: CheinSpace.side) {
            if done {
                CheinButton(L12Copy.writeReview.text(lang), kind: .secondary) {
                    session.open("activity-detail", params: ["id": record.activityID])
                }
                CheinButton(L12Copy.shareScore.text(lang)) { sheet = .share }
            } else {
                CheinButton(L12Copy.startGame.text(lang)) {
                    session.open("play-session", params: ["id": record.id])
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, L12Metric.tight)
        .background {
            Rectangle().fill(CheinColor.ground).ignoresSafeArea()
        }
    }

    private var codeSheet: some View {
        VStack(spacing: CheinSpace.side) {
            sheetHead(L12Copy.showCodeTitle.text(lang))
            Image(systemName: "qrcode")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: L12Metric.hero, height: L12Metric.hero)
                .background(CheinColor.secondaryFill, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityLabel(L12Copy.showCodeTitle.text(lang))
            Text(L12Copy.codeDigits.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
            Text(L12Copy.codeHelp.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            CheinButton(L12Copy.brighter.text(lang), kind: .secondary) {
                session.report(L12Copy.brighterDone, lang: lang, haptic: .success)
            }
            if let toast = session.toast { L12ToastBanner(text: toast) }
        }
        .padding(CheinSpace.side)
        .l12Sheet(true)
    }

    private var scanSheet: some View {
        VStack(spacing: CheinSpace.side) {
            sheetHead(L12Copy.scanTitle.text(lang))
            Image(systemName: "camera")
                .font(.chein(.largeTitle))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: L12Metric.hero, height: L12Metric.hero)
                .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.m))
                .overlay {
                    RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                        .stroke(CheinColor.textTertiary)
                }
            Text(L12Copy.scanHelp.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if scanBusy {
                L12BusyButton()
            } else {
                CheinButton(L12Copy.simulateScan.text(lang)) { simulateScan() }
            }
            if let toast = session.toast { L12ToastBanner(text: toast) }
        }
        .padding(CheinSpace.side)
        .l12Sheet(true)
    }

    private var editSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            sheetHead(L12Copy.editSignup.text(lang))
            L12Group {
                L12Cell(title: L12Copy.attendee.text(lang), value: L12Copy.linYe.text(lang), chevron: true) {
                    sheet = nil
                    session.open("participant-pick")
                }
                Divider().padding(.leading, CheinSpace.side)
                L12Cell(title: L12Copy.phone.text(lang), value: L12Copy.maskedPhone.text(lang), chevron: true) {
                    session.report(L12Copy.codeSent, lang: lang, haptic: .success)
                }
                Divider().padding(.leading, CheinSpace.side)
                L12Cell(title: L12Copy.session.text(lang), value: L12Copy.sessionWhen.text(lang), chevron: true) {
                    session.report(L12Copy.samePrice, lang: lang, haptic: .warning)
                }
            }
            Text(L12Copy.editFoot.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, CheinSpace.side)
            if saveBusy {
                L12BusyButton().padding(.horizontal, CheinSpace.side)
            } else {
                CheinButton(L12Copy.saveEdits.text(lang)) { saveEdits() }
                    .padding(.horizontal, CheinSpace.side)
            }
            if let toast = session.toast { L12ToastBanner(text: toast) }
        }
        .padding(.vertical, CheinSpace.side)
        .l12Sheet(true)
    }

    private var supportSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            sheetHead(L12Copy.support.text(lang))
            L12Group {
                L12Cell(title: L12Copy.liveSupport.text(lang), subtitle: L12Copy.replyTime.text(lang), symbol: "bubble.left", chevron: true) {
                    sheet = nil
                    session.open("im-chat", params: ["id": "sys"])
                }
                Divider().padding(.leading, CheinSpace.side)
                L12Cell(title: L12Copy.supportPhone.text(lang), subtitle: L12Copy.supportNumber.text(lang), symbol: "phone", chevron: true) {
                    session.clipboard = L12Data.supportDial
                    session.report(L12Copy.phoneCopied, lang: lang, haptic: .success)
                }
            }
            if let toast = session.toast { L12ToastBanner(text: toast) }
        }
        .padding(.vertical, CheinSpace.side)
        .l12Sheet(false)
    }

    private func sheetHead(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CheinSpace.side)
            CheinGlassClose { sheet = nil }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func simulateScan() {
        scanBusy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            scanBusy = false
            session.report(L12Copy.checkedIn, lang: lang, haptic: .success)
        }
    }

    private func saveEdits() {
        saveBusy = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 900_000_000)
            saveBusy = false
            sheet = nil
            session.report(L12Copy.editsSaved, lang: lang, haptic: .success)
        }
    }
}
