import SwiftUI
import CheinDesign
import CheinRoute

// poi-detail live parts (std-poi-detail-1223): 我的进度 (check-in, its pending journal, the code entry) and 玩家评价 ·
// 网上怎么说 · 资料来源. Each observes the app's model through the module's base class; the words are the old screen's.

private enum L03CheckInSheet: Identifiable {
    case answer, choice
    var id: Self { self }
}

private enum L03CheckInCover: Identifiable {
    case photo, scanner
    var id: Self { self }
}

/// 我的进度: done / not done, the check-in radius, the check-in itself (by the node's method: answer, choice, photo,
/// code or the location alone), its pending, failed and done lines, and 出示据点核销码.
struct L03LiveProgressSection: View {
    @ObservedObject var progress: L03PlaceProgress
    let place: L03LivePlaceDetail
    let codeOpen: Bool
    let rereading: Bool
    /// Bumped by 重新核验 under the challenge card: run the check-in again on the open attempt.
    let reverifyTick: Int
    let reread: () -> Void
    /// The check-in finished the place: 评价 may be offered now.
    let finished: () -> Void
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    @State private var sheet: L03CheckInSheet?
    @State private var cover: L03CheckInCover?
    @State private var coverAnswered = false
    /// The engines of the open cover, made when it opens so a redraw keeps the same picture and scanner session.
    @State private var photoEngine: L03PhotoEngine?
    @State private var scanEngine: L03ScanEngine?
    @State private var answer = ""
    /// The uploaded photo of this check-in (`photoRequired` shoots first, then the method).
    @State private var photo = ""
    @State private var successTaps = 0
    @State private var failTaps = 0

    private var snap: L03ProgressSnapshot { progress.snapshot }
    private var done: Bool { snap.completed ?? place.completed }
    private var redeem: Bool { snap.needRedeem ?? place.pendingRedeem }
    private var rule: L03CheckInRule { place.checkIn }
    private var needsPhoto: Bool { rule.photoFirst || rule.method == .photo }

    /// The check-in is offered only where every step it needs works here.
    private var canCheckIn: Bool {
        guard place.published, !done else { return false }
        if needsPhoto, !progress.photoAvailable { return false }
        if rule.method == .code, !progress.scannerAvailable { return false }
        return true
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L03R4Header(text: L03PartsCopy.progress.text(lang))
            L03R4Group { rows }
        }
        .overlay {
            L03SheetStack(items: sheet.map { [$0] } ?? [], tall: { _ in false }, onPop: {
                sheet = nil
                progress.disarmReverify()
            }) { item in
                sheetBody(item)
                    .accessibilityElement(children: .contain)
                    .accessibilityAddTraits(.isModal)
            }
        }
        .cheinCover(item: $cover, showsClose: false, onDismiss: {
            if !coverAnswered { progress.disarmReverify() }
            // The next cover may already be open (photo first, then the scanner): keep its engine.
            if cover != .photo { photoEngine = nil }
            if cover != .scanner { scanEngine = nil }
        }) { item in
            coverBody(item)
        }
        .onChange(of: reverifyTick) { _, _ in
            progress.armReverify()
            start()
        }
        .onChange(of: snap.receipt) { _, next in
            if next != nil { successTaps += 1 }
            if next == .done || next == .already { finished() }
        }
        .onChange(of: snap.failure) { _, next in
            if next != nil { failTaps += 1 }
            // 到店打卡 above the error takes a new photo too, never the refused one.
            if case .photoRejected? = next { photo = "" }
        }
        .cheinHaptic(.success, trigger: successTaps)
        .cheinHaptic(.warning, trigger: failTaps)
    }

    // MARK: Rows

    @ViewBuilder private var rows: some View {
        L03R4Row(
            lead: .symbol(done ? "checkmark.circle" : "circle"),
            title: (done ? L03PartsCopy.completed : L03PartsCopy.notCompleted).text(lang),
            value: redeem ? L03PartsCopy.checkInRedeem.text(lang) : nil,
            chevron: false
        )
        .accessibilityElement(children: .combine)
        if let radius = rule.radiusMeters {
            L03R4Row(title: L03PartsCopy.radius.text(lang), value: L03PartsCopy.meters(radius).text(lang), chevron: false, divider: true)
                .accessibilityElement(children: .combine)
        }
        if snap.storageFailed && !done {
            Button { reread() } label: {
                L03R4Row(lead: .symbol("clock.badge.questionmark"), title: L03PartsCopy.storageTitle.text(lang),
                         value: L03Text.checkStatus.text(lang), divider: true)
            }
            .buttonStyle(L03R4RowStyle())
            .disabled(rereading)
        } else if snap.pending && !done {
            L03R4Row(lead: .symbol("clock.badge.questionmark"), title: L03PartsCopy.pendingTitle.text(lang),
                     subtitle: snap.pendingNotShown.map { ($0 ? L03PartsCopy.notShown : L03PartsCopy.unresolved).text(lang) },
                     chevron: false, divider: true)
                .accessibilityElement(children: .combine)
        } else if canCheckIn {
            Button { start() } label: {
                L03R4Row(lead: .symbol("mappin.and.ellipse"),
                         title: (redeem ? L03PartsCopy.checkInRedeem : L03PartsCopy.checkIn).text(lang),
                         chevron: !snap.working && !redeem, divider: true)
                    .overlay(alignment: .trailing) {
                        if snap.working {
                            ProgressView()
                                .tint(CheinColor.textSecondary)
                                .padding(.trailing, 18)
                        }
                    }
            }
            .buttonStyle(L03R4RowStyle())
            .disabled(snap.working || redeem)
        }
        if let recovered = snap.recovered {
            L03R4Row(lead: .symbol("checkmark.seal.fill"),
                     title: (recovered ? L03PartsCopy.recoveredRedeem : L03PartsCopy.recoveredDone).text(lang),
                     chevron: false, divider: true)
                .accessibilityElement(children: .combine)
        }
        if let failure = snap.failure {
            failureRow(failure)
        }
        if let receipt = snap.receipt {
            L03R4Row(lead: .symbol("checkmark.seal.fill"), title: receiptText(receipt).text(lang), chevron: false, divider: true)
                .accessibilityElement(children: .combine)
        }
        if codeOpen {
            Button { chrome.go(CheinLink.to("citynode-code"), params: ["poiId": String(place.id)]) } label: {
                L03R4Row(lead: .symbol("qrcode"), title: L03PartsCopy.code.text(lang), divider: true)
            }
            .buttonStyle(L03R4RowStyle())
        }
    }

    private func receiptText(_ receipt: L03CheckInReceipt) -> CheinCopy {
        switch receipt {
        case .done: L03PartsCopy.receiptDone
        case .already: L03PartsCopy.receiptAlready
        case .needRedeem: L03PartsCopy.receiptRedeem
        }
    }

    /// While an attempt is open, a plain check-in is refused by the pending journal and 重试 did nothing: the tap goes out
    /// as 重新核验 on that attempt.
    private func rearm() {
        if L03CheckInAgain.reusesOpenAttempt(snap) { progress.armReverify() }
    }

    /// One short line and one action, as the old screen's failure rows: 打开设置, 重试 or 登录.
    @ViewBuilder private func failureRow(_ failure: L03CheckInFailure) -> some View {
        switch failure {
        case .locationDenied:
            errorRow(L03PartsCopy.deniedTitle.text(lang), action: L03PartsCopy.openSettings.text(lang)) { progress.openSettings() }
        case .locationUnavailable:
            errorRow(L03PartsCopy.locationUnavailable.text(lang), action: L03Text.retry.text(lang)) { again() }
        case .rejected(let message) where rule.method == .code:
            // The server refused the scanned code: sending the same code again cannot help, so scan again.
            errorRow(L03ServerLine.shown(message, lang, own: L03ServerLine.refused), action: L03CaptureCopy.scanAgain.text(lang)) {
                rearm()
                open(.scanner)
            }
        case .photoRejected(let message) where needsPhoto && progress.photoAvailable:
            // The kept photo was refused: sending it again cannot help, so it is dropped and taken again.
            errorRow(L03ServerLine.shown(message, lang, own: L03ServerLine.refused), action: L03CaptureCopy.retake.text(lang)) {
                rearm()
                photo = ""
                open(.photo)
            }
        case .rejected(let message), .photoRejected(let message):
            errorRow(L03ServerLine.shown(message, lang, own: L03ServerLine.refused), action: L03Text.retry.text(lang)) { again() }
        case .network:
            errorRow(L03PartsCopy.actionFailed.text(lang), action: L03Text.retry.text(lang)) { again() }
        case .signIn:
            errorRow(L03PartsCopy.signInNeeded.text(lang), action: L03Text.signIn.text(lang)) { chrome.go(CheinLink.to("login")) }
        }
    }

    /// 重试: the same evidence again.
    private func again() {
        rearm()
        progress.retry()
    }

    private func errorRow(_ title: String, action: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            L03R4Row(lead: .symbol("exclamationmark.triangle"), title: title, value: action, divider: true)
        }
        .buttonStyle(L03R4RowStyle())
        .disabled(snap.working)
    }

    // MARK: Flow (`RoamPOIActionRows.startCheckIn`)

    /// photoRequired shoots first; then 1 answer, 3 choice, 2 photo, 4 code, otherwise the location alone.
    private func start() {
        guard !snap.working else { return }
        if rule.photoFirst && photo.isEmpty {
            open(.photo)
            return
        }
        switch rule.method {
        case .answer:
            answer = ""
            sheet = .answer
        case .choice:
            sheet = .choice
        case .photo:
            if photo.isEmpty { open(.photo) } else { progress.checkIn(L03CheckInEvidence(photoURL: photo)) }
        case .code:
            open(.scanner)
        case .plain:
            progress.checkIn(L03CheckInEvidence(photoURL: photo))
        }
    }

    /// Opens a cover only with its engine, so a cover is never empty.
    private func open(_ next: L03CheckInCover) {
        coverAnswered = false
        switch next {
        case .photo:
            guard let engine = progress.photoEngine() else { return }
            photoEngine = engine
        case .scanner:
            guard let engine = progress.scanEngine() else { return }
            scanEngine = engine
        }
        cover = next
    }

    @ViewBuilder private func coverBody(_ item: L03CheckInCover) -> some View {
        switch item {
        case .photo:
            if let photoEngine {
                L03PhotoCapturePage(engine: photoEngine, lead: rule.photoNote, done: { url in photoTaken(url) }, cancel: { cover = nil })
            } else {
                // Never an empty cover without a way out.
                Color.black.onAppear { cover = nil }
            }
        case .scanner:
            if let scanEngine {
                L03ScannerPage(engine: scanEngine, done: { code in codeScanned(code) }, cancel: { cover = nil })
            } else {
                Color.black.onAppear { cover = nil }
            }
        }
    }

    private func photoTaken(_ url: String) {
        coverAnswered = true
        photo = url
        cover = nil
        if rule.method == .photo {
            progress.checkIn(L03CheckInEvidence(photoURL: url))
        } else {
            // The method's own step opens once the camera cover has gone.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                start()
            }
        }
    }

    private func codeScanned(_ code: String) {
        coverAnswered = true
        cover = nil
        progress.checkIn(L03CheckInEvidence(photoURL: photo, code: code))
    }

    // MARK: Sheets

    @ViewBuilder private func sheetBody(_ item: L03CheckInSheet) -> some View {
        switch item {
        case .answer:
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                TextField(L03PartsCopy.answerHint.text(lang), text: $answer)
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .submitLabel(.done)
                    .padding(.horizontal, CheinSpace.side)
                    .frame(minHeight: CheinSpace.fieldHeight)
                    .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
                    .accessibilityLabel(L03PartsCopy.answerHint.text(lang))
                CheinButton(L03Text.submit.text(lang), enabled: !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                    let text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
                    sheet = nil
                    progress.checkIn(L03CheckInEvidence(answer: text, photoURL: photo))
                }
            }
            .padding(CheinSpace.side)
            .l03SheetBody(L03PartsCopy.answerTitle.text(lang)) {
                sheet = nil
                progress.disarmReverify()
            }
            // Native behaviour 6: scrolling the sheet puts the keyboard away.
            .scrollDismissesKeyboard(.interactively)
        case .choice:
            VStack(alignment: .leading, spacing: L03Measure.tight) {
                ForEach(rule.options) { option in
                    Button {
                        sheet = nil
                        progress.checkIn(L03CheckInEvidence(answer: option.id, photoURL: photo))
                    } label: {
                        Text(option.id + ". " + option.text)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .l03Fit()
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                            .padding(.horizontal, CheinSpace.side)
                            .background(CheinColor.secondaryFill, in: Capsule())
                    }
                    .buttonStyle(L03L03MapPressStyle())
                }
            }
            .padding(CheinSpace.side)
            .l03SheetBody(rule.question ?? L03PartsCopy.answerTitle.text(lang)) {
                sheet = nil
                progress.disarmReverify()
            }
        }
    }
}

/// The sheets of the review section: 写评价 and 举报评价.
private enum L03ExtrasSheet: Identifiable {
    case write
    case report(CheinReportTarget)

    var id: String {
        switch self {
        case .write: return "write"
        case .report(let target): return "report-\(target)"
        }
    }
}

/// 玩家评价 (the review read; ⋯ 屏蔽 / 举报 through the kit's safety provider), 写评价 (opened by the 评价 tile),
/// 网上怎么说 and 资料来源. Nothing shows before the first read answered.
struct L03LiveExtrasSection: View {
    @ObservedObject var extras: L03PlaceExtras
    let place: L03LivePlaceDetail
    @Binding var writing: Bool
    @EnvironmentObject private var chrome: L03Chrome
    @Environment(\.cheinLang) private var lang
    /// Blocked authors (fed by the app's safety provider): their reviews disappear at once.
    @ObservedObject private var blocked = CheinBlocked.shared
    @State private var reporting: CheinReportTarget?
    @State private var blockTicks = 0
    /// The review whose 删除 is on its way.
    @State private var deleting: String?
    @State private var stars = 0
    @State private var text = ""
    @State private var sourcesOpen = false
    @State private var starTaps = 0

    private var ready: Bool {
        stars > 0 && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let snap = extras.snapshot {
                reviews(snap)
                if !snap.quotes.isEmpty { quotes(snap.quotes) }
                if !snap.sources.isEmpty || snap.credit != nil { sources(snap) }
            }
        }
        .overlay {
            L03SheetStack(items: sheets, tall: { item in
                if case .report = item { return true }
                return false
            }, onPop: {
                writing = false
                reporting = nil
            }) { item in
                Group {
                    switch item {
                    case .write:
                        writeSheet
                    case .report(let target):
                        L03ReviewReportSheet(target: target) { line in
                            reporting = nil
                            if let line { chrome.say(line, lang) }
                        }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)
            }
        }
        .onChange(of: writing) { _, next in
            if next { reporting = nil }
        }
        .onChange(of: extras.snapshot?.published ?? 0) { old, new in
            guard new > old else { return }
            writing = false
            stars = 0
            text = ""
            chrome.say(L03PartsCopy.reviewPublished, lang)
        }
        .cheinHaptic(.selection, trigger: starTaps)
        .cheinHaptic(.warning, trigger: blockTicks)
    }

    private var sheets: [L03ExtrasSheet] {
        if let reporting { return [.report(reporting)] }
        return writing ? [.write] : []
    }

    /// 屏蔽 asks first; the line says 已屏蔽 only after the server accepted it, and the review then disappears.
    private func askBlock(_ review: L03LiveReview) {
        guard let author = review.memberID, author > 0 else { return }
        let name = review.name ?? L03SafetyCopy.player.text(lang)
        chrome.ask(L03Dialog(
            title: L03SafetyCopy.blockTitle(name),
            message: L03SafetyCopy.blockMessage,
            confirm: L03SafetyCopy.block,
            destructive: true
        ) { [chrome, lang] in
            guard let safety = CheinSafety.data else {
                chrome.say(L03ReviewSafetyRule.blockReply(.failed(message: nil)), lang)
                return
            }
            Task { @MainActor in
                let result = await safety.block(memberID: author, name: name)
                chrome.say(L03ReviewSafetyRule.blockReply(result), lang)
                if result == .done { blockTicks += 1 }
            }
        })
    }

    /// 删除我的评价 asks first (HTML dialog); the line and the list follow the server's answer.
    private func askDelete(_ review: L03LiveReview) {
        guard deleting == nil else { return }
        chrome.ask(L03Dialog(title: L03Text.deleteReview, message: nil, confirm: L03Text.delete, destructive: true) { [chrome, lang, extras] in
            guard deleting == nil else { return }
            deleting = review.id
            Task { @MainActor in
                let result = await extras.delete(review)
                deleting = nil
                chrome.say(L03OwnReview.reply(result), lang)
            }
        })
    }

    private func report(_ review: L03LiveReview) {
        guard let target = L03ReviewSafetyRule.target(review) else { return }
        writing = false
        // The system menu has to finish closing before the sheet presents.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(350))
            reporting = target
        }
    }

    // MARK: 玩家评价

    @ViewBuilder private func reviews(_ snap: L03ExtrasSnapshot) -> some View {
        // A blocked author's reviews are gone; when every review was theirs, the section goes too.
        let shown = snap.reviews.filter { !L03ReviewSafetyRule.hidden($0, blocked: blocked.ids) }
        if snap.reviews.isEmpty ? (snap.reviewsFailed || snap.reviewsLoaded) : !shown.isEmpty {
            L03R4Section(title: L03Text.reviews.text(lang))
            if let score = L03PartsCopy.score(place.rating, count: place.ratingCount), place.ratingCount != nil {
                Text(score.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
            }
        }
        if snap.reviews.isEmpty {
            if snap.reviewsFailed {
                L03Banner(text: L03PartsCopy.reviewsFailed.text(lang), symbol: "exclamationmark.triangle", tone: .error,
                          actionTitle: L03Text.retry.text(lang)) { extras.load() }
            } else if snap.reviewsLoaded {
                Text(L03PartsCopy.reviewsEmpty.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .l03Fit()
                    .padding(.horizontal, CheinSpace.side)
            }
        } else {
            if !shown.isEmpty {
                L03R4Group {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, review in
                        extras.review(review, card: AnyView(reviewRow(review, divider: index > 0)))
                    }
                }
            }
        }
    }

    private func reviewRow(_ review: L03LiveReview, divider: Bool) -> some View {
        let name = review.name ?? L03PartsCopy.player.text(lang)
        return HStack(alignment: .top, spacing: 14) {
            Circle()
                .fill(CheinColor.primaryFill)
                .frame(width: 36, height: 36)
                .overlay {
                    Text(String(name.prefix(1)))
                        .font(.chein(.subhead, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                L03AdaptiveRow(alignment: .firstTextBaseline) {
                    Text(name)
                        .font(.chein(.body, weight: .medium))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l03Fit()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let time = review.time {
                        Text(time)
                            .font(.chein(.caption))
                            .foregroundStyle(CheinColor.textTertiary)
                            .l03Fit()
                    }
                }
                if let count = review.stars {
                    // `.r4-stars`: filled stars, the rest in the hairline colour.
                    HStack(spacing: 1) {
                        ForEach(0..<5, id: \.self) { star in
                            Text(verbatim: "★")
                                .font(.chein(.caption))
                                .foregroundStyle(star < count ? CheinColor.warning : CheinColor.separator)
                        }
                    }
                    .accessibilityHidden(true)
                }
                Text(review.text)
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                    .padding(.top, 1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel([name, review.stars.map { L03PartsCopy.stars($0).text(lang) }, review.text].compactMap { $0 }.joined(separator: L03Text.comma(lang)))
            let actions = L03ReviewSafetyRule.actions(review, viewerID: CheinSafety.data?.viewerID)
            if !actions.isEmpty {
                L03ReviewMore(review: review, actions: actions, onBlock: { askBlock(review) }, onReport: { report(review) })
                    .padding(.top, -12)
                    .padding(.trailing, -12)
            }
            if L03OwnReview.deletable(review, viewerID: CheinSafety.data?.viewerID, open: extras.canDeleteReviews) {
                Button { askDelete(review) } label: {
                    Image(systemName: "trash")
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(L03PressStyle())
                .disabled(deleting != nil)
                .accessibilityLabel(L03POICopy.deleteMine.text(lang))
                .padding(.top, -12)
                .padding(.trailing, -12)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) {
            if divider {
                CheinColor.separator.frame(height: 0.5).padding(.leading, 68)
            }
        }
    }

    // MARK: 网上怎么说 · 资料来源

    private func quotes(_ items: [L03LiveQuote]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L03R4Header(text: L03PartsCopy.quotes.text(lang))
            L03R4Group {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, quote in
                    Link(destination: quote.url) {
                        L03R4Row(title: quote.text, subtitle: quote.source + " · " + L03PartsCopy.readSource.text(lang), divider: index > 0)
                    }
                    .buttonStyle(L03R4RowStyle())
                }
            }
        }
    }

    private func sources(_ snap: L03ExtrasSnapshot) -> some View {
        VStack(alignment: .leading, spacing: L03Measure.tight) {
            Button { sourcesOpen.toggle() } label: {
                Text((sourcesOpen ? L03PartsCopy.sourcesHide : L03PartsCopy.sourcesShow).text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .l03Fit()
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(L03L03MapPressStyle())
            .accessibilityValue(sourcesOpen ? L03PartsCopy.sourcesHide.text(lang) : "")
            if sourcesOpen {
                ForEach(Array(snap.sources.enumerated()), id: \.offset) { index, url in
                    Link(destination: url) {
                        Text(L03PartsCopy.source(index + 1).text(lang))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                            .underline()
                            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(L03PressStyle())
                }
                if let credit = snap.credit {
                    Text(credit)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l03Fit()
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.sectionTop)
    }

    // MARK: 写评价

    private var writeSheet: some View {
        VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
            HStack {
                ForEach(1...5, id: \.self) { index in
                    Button {
                        stars = index
                        starTaps += 1
                    } label: {
                        Image(systemName: index <= stars ? "star.fill" : "star")
                            .font(.chein(.title2))
                            .foregroundStyle(index <= stars ? CheinColor.warning : CheinColor.textTertiary)
                            .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    }
                    .buttonStyle(L03L03MapPressStyle())
                    .accessibilityLabel(L03PartsCopy.stars(index).text(lang))
                    .accessibilityAddTraits(index <= stars ? .isSelected : [])
                }
            }
            TextField(L03Text.reviewHint.text(lang), text: $text, axis: .vertical)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textPrimary)
                .lineLimit(3...8)
                .padding(CheinSpace.side)
                .frame(minHeight: CheinSpace.fieldHeight, alignment: .topLeading)
                .background(CheinColor.raised, in: CheinRadius.continuous(CheinRadius.m))
                .accessibilityLabel(L03PartsCopy.writeReview.text(lang))
                .onChange(of: text) { _, next in
                    // The server takes at most 200 UTF-16 units (`api/comment/add`).
                    if next.utf16.count > 200 {
                        var trimmed = next
                        while trimmed.utf16.count > 200 { trimmed.removeLast() }
                        text = trimmed
                    }
                }
            if let error = extras.snapshot?.error {
                Text(L03ServerLine.shown(error, lang, own: L03Text.reviewFail))
                    .font(.chein(.footnote))
                    .foregroundStyle(CheinColor.destructive)
                    .l03Fit()
            }
            CheinButton(L03Text.submitReview.text(lang), enabled: extras.snapshot?.busy != true) {
                guard ready else {
                    chrome.say(stars == 0 ? L03Text.needStars : L03Text.needWords, lang)
                    return
                }
                extras.publish(stars: stars, text: text.trimmingCharacters(in: .whitespacesAndNewlines))
            }
        }
        .padding(CheinSpace.side)
        .l03SheetBody(L03Text.rate.text(lang)) { writing = false }
        // Native behaviour 6: scrolling the sheet puts the keyboard away.
        .scrollDismissesKeyboard(.interactively)
    }
}
