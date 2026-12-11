import SwiftUI
import UIKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

// MARK: - POI Challenge View (Ported from pages/play/poi-challenge/index.wxml & index.js)

/// Challenge screen: header, step checklist, photo + quiz inputs and a submit area.
/// When a live writer is not installed, the submit area carries the "not available yet" banner
/// and `readyButBlocked` explains that a valid attempt was not sent.
@available(macOS 14.0, *)
@MainActor struct ChallengePOIView: View {
    @Bindable var coordinator: ChallengePOICoordinator
    let onRefresh: () async -> Void
    let onSubmit: () async -> Void
    /// Validation message from the last submit attempt (never a success message).
    var submitFeedback: String? = nil
    /// True when the last attempt passed local validation but could not be sent.
    var readyButBlocked: Bool = false
    /// Optional action to open the city-slip / stamp flow after completing the challenge.
    var onWriteCitySlip: (() -> Void)? = nil
    /// PLAYPOI-4: MP 查看徽章墙 (badgeCode) secondary on the medal screen.
    var onOpenBadgeWall: (() -> Void)? = nil
    /// PLAYPOI-5: MP 返回地图 on the error state. A deep link redirects to nearby; an in-app push navigates back.
    var onBackToMap: (() -> Void)? = nil
    /// PLAYPOI-1: scoped uploader for the camera photo step; nil keeps the step disabled with a note.
    var photoUploader: (any RetainedImageUploading)? = nil
    @Environment(\.cyPalette) private var palette
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    /// MP 8a9e0242: 重试 only while retryable (always when there is no 返回地图 to offer instead).
    private var showsRetry: Bool { coordinator.retryable || onBackToMap == nil }

    private var errorPrimary: (title: LocalizedStringKey, action: () -> Void) {
        if showsRetry { return (title: "playx.poi.retry", action: { _ = Task { await onRefresh() } }) }
        let back = onBackToMap
        return (title: "playx.poi.backToMap", action: { back?() })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.xl) {
            switch coordinator.state {
            case .loading:
                VStack(alignment: .leading, spacing: CYSpacing.md) {
                    // MP poi-challenge loading is the skeleton alone (no line of text); VoiceOver keeps the label.
                    CYSkeleton()
                }
                // MP .pc-page__state: 240 rpx above the state.
                .padding(.top, POIMP.rpx(240))
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text("playx.poi.loading"))

            case .error:
                CYStateLayout(
                    kind: .failure,
                    title: Text("playx.poi.loadFailed"),
                    detail: coordinator.errorMessage.isEmpty ? Text("playx.poi.checkNetwork") : Text(verbatim: readable(coordinator.errorMessage)),
                    // MP 8a9e0242: 重试 only when a retry can change the answer; otherwise 返回地图 is the one action.
                    primary: errorPrimary,
                    primaryStyle: showsRetry ? .secondary : .primary,
                    secondaryVerbatim: showsRetry
                        ? onBackToMap.map { back in (title: appLocalized("playx.poi.backToMap", locale: locale), action: back) } : nil
                )

            case .photo, .quiz:
                if let node = coordinator.node {
                    // vf 12-11: the MP page is one kit per screen (cy-playkit-photocheck / cy-playkit-qa) with no place
                    // card or step checklist above it; the place name is the bar title, the distance is the floating
                    // 还差 … 米 · 导航 capsule (`.pc-page__gap`, ChallengePOIGapCapsule on the host).

                    // mp-journey r3 (MP poi-challenge: 一次一屏): the photo step and the quiz step never share a screen.
                    // A confirmed photo moves the coordinator on to .quiz.
                    if coordinator.state == .photo {
                        // MP photocheck title: templateTitle || name.
                        let place = node.title.isEmpty ? node.name : node.title
                        if !place.isEmpty, !isRawKey(place) {
                            Text(verbatim: place).cyText(.sheetTitle).foregroundStyle(palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                        }
                        photoCard
                    } else {
                        // MP onShoot (validationMethod 3): 照片已保存，接下来答一道题 before the question.
                        if node.photoRequired, !coordinator.uploadedPhotoUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            note(G1TJ.string("g1tj.poi.photoSavedNext"), symbol: "checkmark.circle.fill", tone: .success)
                                .accessibilityIdentifier("playx.poi.photoSavedNext")
                        }
                        quizCard(node)
                    }

                    if !coordinator.errorMessage.isEmpty {
                        note(readable(coordinator.errorMessage), symbol: "exclamationmark.triangle.fill", tone: .danger)
                    }

                    // The photo screen of a node that still has a question has no submit: the quiz screen sends both.
                    if !(coordinator.state == .photo && Self.hasQuiz(node)) {
                        submitArea
                    }
                }

            case .done:
                doneCard
            }
        }
        .cyAnimation(value: coordinator.state)
        .cyHaptic(.success, trigger: coordinator.state == .done, where: CYHapticTransition.turnedOn)
    }

    static func hasQuiz(_ node: ChallengePOINode) -> Bool { !node.question.isEmpty || !node.options.isEmpty }

    private var photoCard: some View {
        ChallengePOIPhotoCapture(
            lead: coordinator.node?.photoRequireDesc,
            uploader: photoUploader,
            confirmed: !coordinator.uploadedPhotoUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
            onUploaded: { coordinator.confirmPhotoUploaded($0) }
        )
    }

    /// MP cy-playkit-qa (mode pick, dark): the question in sheet-title type (22 px / 700 / 1.5, 35 rpx under it), then
    /// the option rows of the play kit (`.gk-opt`: tile fill, ≥108 rpx, 27/35 rpx inset, a 20 px ring on the left;
    /// selected = white fill, dark ink, thick ring). No card around it.
    @ViewBuilder
    private func quizCard(_ node: ChallengePOINode) -> some View {
        if !node.question.isEmpty || !node.options.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                if !node.question.isEmpty {
                    Text(verbatim: readable(node.question))
                        .cyText(.sheetTitle)
                        .foregroundStyle(palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, POIMP.rpx(35))
                        .accessibilityAddTraits(.isHeader)
                }
                // MP cy-playkit-qa pick mode lists the options inline; no extra 选择答案 sheet.
                if !node.options.isEmpty {
                    VStack(spacing: POIMP.rpx(20)) {
                        ForEach(Array(node.options.enumerated()), id: \.offset) { idx, option in
                            optionRow(readable(option), selected: coordinator.selectedOptionIndex == idx) {
                                coordinator.selectedOptionIndex = idx
                                // L02-002: an unknown result only toasts. The options stay up, and the next tap submits again.
                                if coordinator.unknownSubmission {
                                    Task { await onSubmit() }
                                }
                            }
                            .accessibilityLabel(Text(verbatim: readable(option)))
                            // a11y-dt r3: the value repeated the option and an empty question was hinted "dash"; the hint is the question only.
                            .accessibilityHint(questionHint(node))
                        }
                    }
                } else {
                    // pq-publish: Liquid Dark pill field (std-api CYField) instead of a raw TextField.
                    CYField(label: appLocalized("playx.poi.answerPlaceholder", locale: locale),
                            text: $coordinator.textAnswer)
                        .accessibilityLabel(Text("playx.poi.answerPlaceholder"))
                        .accessibilityHint(questionHint(node))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// One MP `.qa__opt.gk-opt` row.
    private func optionRow(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: POIMP.rpx(23)) {
                ZStack {
                    Circle().strokeBorder(selected ? POIMP.optionOnInk : palette.textPrimary.opacity(0.55),
                                          lineWidth: selected ? POIMP.rpx(12) : POIMP.rpx(3))
                }
                .frame(width: POIMP.rpx(40), height: POIMP.rpx(40))
                .accessibilityHidden(true)
                Text(verbatim: label)
                    .cyText(.body, weight: selected ? .semibold : .regular)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .foregroundStyle(selected ? POIMP.optionOnInk : palette.textPrimary)
            .padding(.horizontal, POIMP.rpx(35)).padding(.vertical, POIMP.rpx(27))
            .frame(maxWidth: .infinity, minHeight: POIMP.rpx(108), alignment: .leading)
            .background(selected ? Color.white : POIMP.tile,
                        in: RoundedRectangle(cornerRadius: POIMP.optionRadius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.cyPressable)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: selected)
    }

    /// The question as the answer controls' hint; no hint when the node has no question text.
    private func questionHint(_ node: ChallengePOINode) -> Text {
        let question = node.question.trimmingCharacters(in: .whitespacesAndNewlines)
        return question.isEmpty ? Text(verbatim: "") : Text(verbatim: readable(node.question))
    }

    private var submitArea: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            if !ChallengePOIWriterFactory.isLive {
                PlayWriteUnavailableBanner(surface: .challengeSubmit)
            }

            if let submitFeedback, !submitFeedback.isEmpty {
                note(readable(submitFeedback), symbol: "exclamationmark.triangle.fill", tone: .danger)
                    .accessibilityIdentifier("playx.poi.feedback")
            } else if readyButBlocked {
                note(appLocalized("playx.poi.readyBlocked", locale: locale),
                     symbol: "paperplane.circle", tone: .neutral)
                    .accessibilityIdentifier("playx.poi.readyBlocked")
            }

            // MP cy-playkit-qa `.g-btn`: the one white pill, word only.
            CYPillButton("playx.poi.submit") {
                Task { await onSubmit() }
            }
            .disabled(coordinator.submitting)
            .accessibilityIdentifier("playx.poi.submit")
            .accessibilityLabel(Text("playx.poi.submit"))
            // a11y-dt r3: value only while submitting; the hint no longer repeats the label.
            .accessibilityValue(coordinator.submitting ? Text("playx.poi.loading") : Text(verbatim: ""))
        }
    }

    /// MP cy-medal-screen (v13): the hexagon medal (place cover, else the `mic_key` glyph), medal name over the place,
    /// the headline and its grey line, then two equal pills — secondary 查看徽章墙 left, white 写一张城市签 right.
    private var doneCard: some View {
        let place = coordinator.node.map { $0.title.isEmpty ? $0.name : $0.title }.flatMap { isRawKey($0) ? nil : $0 } ?? ""
        let medalName = coordinator.medal.flatMap { isRawKey($0.name) || $0.name.isEmpty ? nil : $0.name }
        let coverURL = coordinator.node.flatMap { Self.validImageURL($0.coverUrl) }
            ?? coordinator.medal.flatMap { Self.validImageURL($0.iconUrl) }
        let name = medalName ?? (place.isEmpty ? appLocalized("playx.poi.completed", locale: locale) : place)
        let item = CYMedalItem(id: "poi", name: name, subtitle: place.isEmpty ? nil : place,
                               imageURL: coverURL?.absoluteString, systemImage: "key")
        return VStack(spacing: 0) {
            CYMedalFace(item: item, side: POIMP.rpx(288))
                .padding(.top, POIMP.rpx(96))
            // MP .mname: 29 rpx bold name, 23 rpx hex 8E8E93 place under it.
            VStack(spacing: POIMP.rpx(6)) {
                Text(verbatim: name).cyText(.label, weight: .bold).foregroundStyle(palette.textPrimary)
                if !place.isEmpty, place != name {
                    Text(verbatim: place).cyText(.caption).foregroundStyle(CYDS.Tone.text2)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .padding(.top, POIMP.rpx(36))
            // MP .md__txt: 50 rpx bold headline, 25 rpx hex 8E8E93 line (勋章已放进徽章墙 / 再完成一次不会重复发放).
            VStack(spacing: POIMP.rpx(12)) {
                Text(LocalizedStringKey(coordinator.alreadyClaimed ? "playx.poi.alreadyClaimed" : "playx.poi.medalDone"))
                    .cyText(.pageTitle).foregroundStyle(palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(LocalizedStringKey(coordinator.alreadyClaimed ? "playx.poi.claimedAgain" : "playx.poi.medalStored"))
                    .cyText(.caption).foregroundStyle(CYDS.Tone.text2)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, POIMP.rpx(40))
            // MP medal screen: primary 写一张城市签 (citystamp kind=sign), secondary 查看徽章墙.
            ChallengePOIDoneActions(onWriteCitySlip: onWriteCitySlip, onOpenBadgeWall: onOpenBadgeWall)
                .padding(.top, POIMP.rpx(96))
        }
        .frame(maxWidth: .infinity)
    }

    private static func validImageURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed), url.host != nil else { return nil }
        return url
    }

    fileprivate static func navigationURL(for node: ChallengePOINode) -> URL? {
        guard let lat = node.latitude, let lng = node.longitude, lat.isFinite, lng.isFinite else { return nil }
        var components = URLComponents(string: "https://maps.apple.com/")
        components?.queryItems = [
            URLQueryItem(name: "daddr", value: "\(lat),\(lng)"),
            URLQueryItem(name: "q", value: node.title.isEmpty ? node.name : node.title),
        ]
        return components?.url
    }

    /// N-POICH (r10): a system Label in the semantic tone colour; no tinted rounded box (MP pages/play/poi-challenge.wxml notes).
    private func note(_ text: String, symbol: String, tone: CYStatusTone) -> some View {
        let foreground: Color = tone == .danger ? palette.danger : tone == .success ? palette.success : palette.textPrimary
        return Label {
            Text(verbatim: text)
                .cyText(.bodyCompact)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).accessibilityHidden(true)
        }
        .foregroundStyle(foreground)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func isRawKey(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.range(of: #"^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z0-9_]+)+$"#, options: .regularExpression) != nil
    }

    private func readable(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "—" }
        guard isRawKey(trimmed) else { return trimmed }
        let resolved = String(localized: String.LocalizationValue(stringLiteral: trimmed))
        return resolved == trimmed ? "—" : resolved
    }
}

/// `pages/play/poi-challenge?poiId=`. PLAYPOI-2: the node is read from `GET /api/city/nodes/{id}` (status, photo,
/// quiz A–D, badge code) when a roam reader is present; the already-read roam node only seeds the first frame.
/// Submissions run through `ChallengePOIWriterFactory.makeWriter()` with foreground GCJ-02 coordinates.
@available(macOS 14.0, *)
@MainActor struct ChallengePOIHostView: View {
    let poiID: Int
    var seed: RoamNodeDetail? = nil
    var reader: (any RoamReading)? = nil
    /// MP `onLoad(q)` `photo=`: a photo the map spot-camera already uploaded; it fills the photo step once.
    var prefilledPhotoURL: String? = nil
    /// Deep-link 返回地图: `redirectTo /subpackageRoam/nearby/index`. Nil keeps navigateBack.
    var onExit: (() -> Void)? = nil
    @Environment(\.playEmergencyLocationProvider) private var locationProvider
    @Environment(\.challengePOIPhotoUploader) private var makePhotoUploader
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @State private var coordinator: ChallengePOICoordinator?
    @State private var feedback: String?
    @State private var readyButBlocked = false
    @State private var showingCitySign = false
    @State private var showingBadgeWall = false
    @State private var placeName: String?
    @State private var badgeCode: String?
    @StateObject private var submitModel = ChallengePOISubmitModel(writer: ChallengePOIWriterFactory.makeWriter())

    init(node: RoamNodeDetail, reader: (any RoamReading)? = nil) {
        poiID = node.poiId; seed = node; self.reader = reader
    }
    init(poiID: Int, reader: (any RoamReading)?, photoURL: String? = nil, onExit: (() -> Void)? = nil) {
        self.poiID = poiID; self.reader = reader; self.prefilledPhotoURL = photoURL; self.onExit = onExit
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.xl) {
                if let coordinator {
                    ChallengePOIView(
                        coordinator: coordinator,
                        onRefresh: {
                            feedback = nil
                            readyButBlocked = false
                            await load(coordinator)
                            applyPrefilledPhoto(to: coordinator)
                            await submitPrefilledPhotoOnly(coordinator)
                        },
                        onSubmit: {
                            let coords = await currentGCJ02Coordinate()
                            await submitModel.submit(coordinator: coordinator, userLat: coords?.latitude, userLon: coords?.longitude)
                            switch submitModel.state {
                            case .unavailable: feedback = nil; readyButBlocked = true
                            case .invalid(let message), .rejected(let message), .unconfirmed(let message):
                                feedback = message; readyButBlocked = false
                            case .idle, .submitting, .done: feedback = nil; readyButBlocked = false
                            }
                        },
                        submitFeedback: feedback,
                        readyButBlocked: readyButBlocked,
                        onWriteCitySlip: { showingCitySign = true },
                        onOpenBadgeWall: { showingBadgeWall = true },
                        onBackToMap: { if let onExit { onExit() } else { dismiss() } },
                        photoUploader: ChallengePOIWriterFactory.isLive ? makePhotoUploader?(poiID) : nil
                    )
                } else {
                    CYSkeleton()
                        .accessibilityLabel(Text("playx.poi.loading"))
                }
            }
            .padding(.horizontal, CYSpacing.pageHorizontal)
            .padding(.top, CYSpacing.lg)
            .padding(.bottom, CYSpacing.xxl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            if let coordinator { ChallengePOIGapCapsule(coordinator: coordinator) }
        }
        .cyDomainPageBackground()
        .themeDomain(.player)
        // PLAYPOI-3: one inline bar title, the place name once it is known.
        .modifier(ChallengePOITitle(name: placeName))
        .navigationDestination(isPresented: $showingCitySign) {
            // PLAYPOI-4: MP 写一张城市签 → subpackageRoam/citystamp?kind=sign&place=
            SessionRoamCityStampFlowView(kind: "sign", place: placeName)
        }
        .navigationDestination(isPresented: $showingBadgeWall) {
            ChallengePOIBadgeWallDestination(badgeCode: badgeCode)
        }
        .task {
            guard coordinator == nil else { return }
            let model = ChallengePOICoordinator(nodeId: poiID)
            if let seed { apply(seed, to: model) }
            coordinator = model
            await load(model)
            applyPrefilledPhoto(to: model)
            await submitPrefilledPhotoOnly(model)
        }
    }

    /// MP `_load`: photo already taken, no quiz → `_submit('')` while the skeleton is up.
    /// Any failure shows that message on the error step. A missing location never posts /complete.
    private func submitPrefilledPhotoOnly(_ model: ChallengePOICoordinator) async {
        guard ChallengePOIWriterFactory.isLive,
              model.state != .error,
              let node = model.node, !node.completed,
              !ChallengePOIView.hasQuiz(node),
              !model.uploadedPhotoUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return }
        model.holdForPhotoOnlySubmit()
        let coords = await currentGCJ02Coordinate()
        await submitModel.submit(coordinator: model, userLat: coords?.latitude, userLon: coords?.longitude)
        switch submitModel.state {
        case .done:
            feedback = nil
            readyButBlocked = false
        case .unavailable:
            model.cancelPhotoOnlySubmitHold()
            feedback = nil
            readyButBlocked = true
        case .invalid(let message), .rejected(let message), .unconfirmed(let message):
            feedback = nil
            readyButBlocked = false
            model.presentPhotoOnlySubmitFailure(message)
        case .idle, .submitting:
            feedback = nil
            readyButBlocked = false
            model.presentPhotoOnlySubmitFailure(ChallengePOIRules.unconfirmedNotice)
        }
    }

    /// Only an absolute https upload, only for an open photo step that has no photo yet; the server still checks
    /// that the photo belongs to this account (MP 照片未上传成功或不属于当前账号).
    private func applyPrefilledPhoto(to model: ChallengePOICoordinator) {
        guard let raw = prefilledPhotoURL?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty,
              let url = URL(string: raw), url.scheme?.lowercased() == "https", url.host != nil, url.user == nil, url.password == nil,
              let node = model.node, node.photoRequired, !node.completed,
              model.uploadedPhotoUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        model.confirmPhotoUploaded(raw)
    }

    private func load(_ model: ChallengePOICoordinator) async {
        guard let reader else {
            if let seed { apply(seed, to: model) } else { model.applyLoadError(appLocalized("playx.poi.notFound", locale: locale), retryable: false) }
            return
        }
        do {
            let node = try await reader.roamNodeDetail(id: poiID)
            // MP `_load`: another node on a 200 is 地点暂时打不开 and a retry would not change it.
            guard node.poiId == poiID else {
                model.applyLoadError(G5J.string("g5j.poi.cannotOpen", locale: locale), retryable: false)
                return
            }
            apply(node, to: model)
        } catch is CancellationError {
            return
        } catch {
            let retryable = ChallengePOIRules.loadRetryable(error)
            model.applyLoadError(retryable ? appLocalized("playx.poi.checkNetwork", locale: locale)
                                           : G5J.string("g5j.poi.cannotOpen", locale: locale), retryable: retryable)
        }
    }

    /// MP `_load`: completed → medal (已收藏); status ≠ 1 → 暂未开放; quiz = validationMethod 3 with options;
    /// photoRequired → photo step; neither → 还没有配置挑战.
    private func apply(_ node: RoamNodeDetail, to model: ChallengePOICoordinator) {
        placeName = node.name.isEmpty ? nil : node.name
        badgeCode = node.badgeCode
        let quiz = node.isQuiz
        model.applyLoadedNode(ChallengePOINode(
            id: node.poiId, name: node.name, title: node.name, description: node.description ?? "",
            latitude: node.coordinate?.latitude, longitude: node.coordinate?.longitude,
            radiusM: Double(node.radiusM ?? 100), photoRequired: node.photoRequired,
            question: quiz ? (node.questionName ?? "") : "",
            options: quiz ? node.quizOptions.map(\.text) : [],
            completed: node.completed,
            optionIDs: quiz ? node.quizOptions.map(\.id) : nil,
            photoRequireDesc: node.photoRequireDesc, badgeCode: node.badgeCode))
        guard !node.completed else { return }
        if node.status != 1 { model.applyLoadError(appLocalized("playx.poi.notOpen", locale: locale), retryable: false); return }
        if !quiz && !node.photoRequired { model.applyLoadError(appLocalized("playx.poi.notConfigured", locale: locale), retryable: false) }
    }

    private func currentGCJ02Coordinate() async -> (latitude: Double, longitude: Double)? {
        guard let raw = await locationProvider?.currentCoordinate(),
              let roam = RoamCoordinate(latitude: raw.latitude, longitude: raw.longitude) else {
            return nil
        }
        if let gcj = try? RuntimeLocationProjection.gcj02MapCenter(RuntimeLocationProjection.MapCenter(coordinate: roam, datum: .wgs84)) {
            return (gcj.coordinate.latitude, gcj.coordinate.longitude)
        }
        return raw
    }
}

/// The done state's actions. The done case replaces the submit area (`switch coordinator.state`), so this is the
/// done screen's one primary: 写一张城市签, with 查看徽章墙 secondary.
private struct ChallengePOIDoneActions: View {
    let onWriteCitySlip: (() -> Void)?
    let onOpenBadgeWall: (() -> Void)?

    /// MP `.md__btns`: one row, 19 rpx apart; `.pill` 96 rpx tall, 31 rpx semibold; `.pill--s` hex 2C2C2E, `.pill--w` white.
    var body: some View {
        HStack(spacing: POIMP.rpx(19)) {
            if let onOpenBadgeWall {
                pill("playx.poi.openBadgeWall", fill: CYDS.Tone.raised, ink: CYDS.Tone.text, action: onOpenBadgeWall)
                    .accessibilityIdentifier("playx.poi.openBadgeWall")
            }
            if let onWriteCitySlip {
                pill("playx.poi.writeCitySlip", fill: Color.white, ink: POIMP.optionOnInk, action: onWriteCitySlip)
                    .accessibilityIdentifier("playx.poi.writeCitySlip")
            }
        }
    }

    private func pill(_ title: LocalizedStringKey, fill: Color, ink: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).cyText(.bodyCompact, weight: .semibold).foregroundStyle(ink)
                .multilineTextAlignment(.center)
                .padding(.horizontal, POIMP.rpx(24))
                .frame(maxWidth: .infinity, minHeight: POIMP.rpx(96))
                .background(fill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.cyPressable)
    }
}

/// MP `.pc-page__gap` (A3.6): still too far — a floating capsule, play-elevated fill, label-size bold 还差 N 米 and a
/// white 导航 that opens the place in Maps. Only on the photo and quiz screens.
@available(macOS 14.0, *)
@MainActor private struct ChallengePOIGapCapsule: View {
    let coordinator: ChallengePOICoordinator
    @Environment(\.openURL) private var openURL

    var body: some View {
        if coordinator.state == .photo || coordinator.state == .quiz,
           !coordinator.withinRange, let node = coordinator.node, let distance = coordinator.distanceMeters {
            let gap = max(1, distance - Int(node.radiusM.rounded()))
            let url = ChallengePOIView.navigationURL(for: node)
            Button { if let url { openURL(url) } } label: {
                HStack(spacing: POIMP.rpx(24)) {
                    Text("playx.poi.gap \(gap)").foregroundStyle(CYColor.textPrimary)
                    Text("playx.poi.navigate").foregroundStyle(Color.white)
                }
                .cyText(.caption, weight: .bold)
                .padding(.horizontal, POIMP.rpx(32))
                .frame(minHeight: POIMP.rpx(88))
                .background(POIMP.elevated, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.cyPressable)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("playx.poi.navigate")
            .frame(maxWidth: .infinity)
            .padding(.bottom, POIMP.rpx(32))
        }
    }
}

/// Mini-program pages/play/poi-challenge + playkit-qa / medal-screen values with no shared token.
fileprivate enum POIMP {
    /// Mini-program rpx → pt (screen width / 750; 375 pt board fallback).
    static func rpx(_ v: CGFloat) -> CGFloat { v * scale }
    static var scale: CGFloat { MainActor.assumeIsolated { () -> CGFloat in
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let w = scenes.first.map { min($0.screen.bounds.width, $0.screen.bounds.height) } ?? 375
        return (w > 0 ? w : 375) / 750 } }
    /// `--gk-tile` (no look): rgba(255,255,255,.09).
    static let tile = Color.white.opacity(0.09)
    /// `--gk-on` hex 0B0B0F, ink on the white selected row / white pill.
    static let optionOnInk = CYDS.Tone.onAccent
    /// `--cy-color-play-elevated` hex 181818.
    static let elevated = CYColor.bgSurfaceSubtle
    /// `--gk-tr` 31 rpx.
    static var optionRadius: CGFloat { rpx(31) }
}

private struct ChallengePOITitle: ViewModifier {
    let name: String?
    func body(content: Content) -> some View {
        if let name { content.cyPageTitle(verbatim: name) } else { content.cyPageTitle("playx.poi.title") }
    }
}

/// 查看徽章墙 with the earned badge focused; uses the session profile reader when the app session is present.
@MainActor private struct ChallengePOIBadgeWallDestination: View {
    let badgeCode: String?
    @EnvironmentObject private var session: AppSession
    var body: some View {
        // G1-collect: MP badge-wall?badgeCode opens inside 收集册 (album-head), on the 勋章 segment.
        SessionCollectionAlbumView(initial: .medal, focusBadgeCode: badgeCode)
    }
}

/// `pages/play/poi-challenge`. A poiId opens the challenge. 返回地图 on a link redirects to nearby.
/// No poiId is the same failure (挑战暂时打不开), not the generic unavailable page.
@available(macOS 14.0, *)
@MainActor struct ChallengePOIPageLink: View {
    let poiID: Int?
    var photoURL: String? = nil
    var onSignIn: (() -> Void)? = nil
    @EnvironmentObject private var session: AppSession
    @State private var showNearby = false

    var body: some View {
        if showNearby {
            SessionRoamNearbyTeamsView(onSignIn: onSignIn)
        } else if let poiID {
            ChallengePOIHostView(poiID: poiID, reader: session.roamReader, photoURL: photoURL, onExit: { showNearby = true })
        } else {
            CYStateLayout(
                kind: .failure,
                title: Text("playx.poi.loadFailed"),
                primary: (title: "playx.poi.backToMap", action: { showNearby = true }),
                primaryStyle: .secondary,
                primaryIdentifier: "playx.poi.backToMap"
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityIdentifier("playx.poi.loadFailed")
        }
    }
}

#if DEBUG
#Preview("Challenge · photo + quiz") {
    let model = ChallengePOICoordinator(nodeId: 7)
    model.applyLoadedNode(ChallengePOINode(
        id: 7, name: "Clock Tower", description: "Find the mural behind the clock.",
        radiusM: 100, photoRequired: true, question: "Which year was it built?", options: ["1921", "1934"]))
    return ScrollView {
        VStack(alignment: .leading, spacing: CYSpacing.lg) {
            ChallengePOIView(coordinator: model, onRefresh: {}, onSubmit: {}, readyButBlocked: true)
        }
        .padding(.horizontal, CYSpacing.pageHorizontal)
    }
    .cyDomainPageBackground()
    .themeDomain(.player)
    .cyHeroScreen()
}

#Preview("Challenge · load failed") {
    let model = ChallengePOICoordinator(nodeId: 7)
    model.applyLoadError("")
    return ScrollView {
        ChallengePOIView(coordinator: model, onRefresh: {}, onSubmit: {})
            .padding(.horizontal, CYSpacing.pageHorizontal)
    }
    .cyDomainPageBackground()
    .themeDomain(.player)
}
#endif
