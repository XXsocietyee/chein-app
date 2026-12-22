import SwiftUI
import UIKit

/// Share card composer for a saved walk. The user can save the rendered card to Photos or choose a
/// system-sheet recipient. ROAM-r11-9: with 公开 and community write open, 发到广场 posts the same card
/// through `RoamSquareSharePoster` (MP pages/roam/index.js:5136-5233); no private URL or tracking token here.
/// Privacy: the neighbourhood name and the clipped route sketch are both opt-in toggles (default off);
/// a missing value is an em dash, never a zero. Preview and export are the same `CYShareCard` view.
/// Flow state lives in `CYShareComposerMachine`; the rendered-receipt fields below are privacy gates, not flow flags.
@MainActor struct RoamHistoryShareView: View {
    let record: RoamHistoryRecord
    let reader: any RoamExperienceReading
    /// Session deep-link sheet only. While the card is drawing the status is 正在生成足迹卡, and the close control is 返回本次漫游.
    /// Other callers keep 生成足迹卡供核对 and 完成.
    let sessionFootprintCopy: Bool
    private let presentationOwner: RoamHistoryLiveOwner
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.roamSquareShare) private var squareShare
    @QuestifyReduceMotion private var reduceMotion
    @StateObject private var photoSave: RoamSharePhotoSaveModel
    @StateObject private var presentation: RoamSharePresentationLifetime
    @State private var includeRoute = false
    /// ROAM-r11-9: this share only; not stored (MP `onShareVisibility`).
    @State private var shareVisibility: RoamShareVisibility = .public
    @State private var includePlace = false
    @State private var style = CYShareCardStyle(template: .poster, ratio: .story, tint: .ink)
    @State private var caption = ""
    @State private var channelPolicy = RoamShareChannelPolicy()
    @State private var machine = CYShareComposerMachine()
    @State private var renderedRecord: RoamHistoryRecord?
    @State private var renderedIncludeRoute = false
    @State private var renderedOwner: RoamHistoryLiveOwner?
    @State private var albumGuide = RoamShareAlbumGuideState()
    @State private var guideSourceChanged = false
    @State private var systemShare: RoamHistorySystemShareRequest?
    @State private var toast: LocalizedStringKey?
    /// Channel code waiting for the photo-save outcome (`album` / `moments` / `xhs`).
    @State private var pendingShareCode: String?
    /// ROAM-r11-9 发到广场 state (MP `share.communityWrite`, `share.squarePostUnknown`).
    @State private var squareWritable = false
    @State private var squareComposing = false
    @State private var squareText = ""
    @State private var squarePosting = false
    @State private var squareUnknown = false
    init(record: RoamHistoryRecord, reader: any RoamExperienceReading, photoSaveModel: RoamSharePhotoSaveModel? = nil, sessionFootprintCopy: Bool = false) {
        let model = photoSaveModel ?? RoamSharePhotoSaveModel()
        _photoSave = StateObject(wrappedValue: model)
        _presentation = StateObject(wrappedValue: .init(photoSave: model))
        self.record = record; self.reader = reader
        self.sessionFootprintCopy = sessionFootprintCopy
        presentationOwner = RoamHistoryLiveOwner(reader: reader)
    }
    private var isBusy: Bool { photoSave.inFlight || albumGuide.pending != nil || machine.state.isExporting }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CYSpacing.xl) {
                // RSESS-5: a sheet takes the system inline title; the privacy line stays as body copy.
                Text("roam.share.privacy").cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                CYShareComposer(content: cardContent, style: $style, caption: $caption,
                                captionPlaceholder: appLocalized("roam.share.caption.placeholder", locale: locale),
                                accessibilityPrefix: "roam.share.composer") {
                    privacyControls
                } actions: {
                    actionsSection
                        .animation(reduceMotion ? CYMotion.fade : CYMotion.smooth, value: machine.state)
                }
                RoamShareLinkRow(record: record, includeRoute: includeRoute, routeName: record.meaningfulZone)
                RoamShareRevokeEntry()
            }.padding(.horizontal, CYSpacing.lg).padding(.bottom, CYSpacing.xxxl)
        }
            .background(CYColor.bgPage.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .cyPageTitle("roam.share.title")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        presentation.retire(); invalidateImage(); dismiss()
                    } label: {
                        if sessionFootprintCopy {
                            Text(verbatim: locale.pick("返回本次漫游", "Back to this roam"))
                        } else {
                            Text("action.done")
                        }
                    }
                    .accessibilityIdentifier("roam.share.done")
                }
            }
            .background(RoamShareNativeLifetime(presentation: presentation).frame(width: 0, height: 0))
            .onAppear { presentation.appear() }
            .modifier(RoamShareSquareCompose(isPresented: $squareComposing, text: $squareText, onPublish: publishToSquare))
            .task(id: record.ts) { await refreshSquareGate() } // community gate read only; no photo permission here
            .onChange(of: record) { _, _ in includeRoute = false; includePlace = false; channelPolicy.reset(); invalidateImage() }
            .onChange(of: RoamHistoryLiveOwner(reader: reader)) { _, _ in includeRoute = false; includePlace = false; channelPolicy.reset(); invalidateImage() }
            .onChange(of: includeRoute) { _, _ in invalidateImage() }
            .onChange(of: includePlace) { _, _ in invalidateImage() }
            .onChange(of: style) { _, _ in invalidateImage(.styleChanged) }
            .onChange(of: caption) { _, _ in invalidateImage(.captionChanged) }
            .onChange(of: photoSave.state.phase) { _, phase in
                receiveAlbumGuide(phase)
                switch phase {
                case .saved:
                    finishShare(ok: true)
                    finishExport(success: true, toastKey: "roam.share.savedPhotos")
                case .permissionDenied, .restricted, .unavailable, .sourceChanged, .failed:
                    finishShare(ok: false)
                    machine.send(.exportFinished(false))
                default: break
                }
            }
            .onChange(of: machine.readyTick) { _, _ in CYShareAnnouncer.announce(appLocalized("roam.share.ready", locale: locale)) }
            .cyHaptic(.impactLight, trigger: machine.readyTick)
            .cyHaptic(.success, trigger: machine.doneTick)
            .cyToast(message: $toast)
            .cySheet(item: Binding(get: { albumGuide.guide }, set: { if $0 == nil { albumGuide.dismissGuide() } })) { guide in
                if permitsAlbumGuide(guide.destination) { RoamShareAlbumGuideView(guide: guide) }
            }
            .cySheet(item: $systemShare, onDismiss: { if machine.state.isExporting { machine.send(.exportFinished(false)) } }) { request in Group {
                // Recheck after the tap as well: a local record or owner may have
                // changed before SwiftUI actually presents the system sheet.
                if channelPolicy.permits(.systemShare), machine.image === request.image,
                   preparedSelection == request.selection, request.isCurrent(reader: reader) {
                    RoamHistorySystemShareSheet(request: request, reader: reader) { completed in
                        if completed { finishExport(success: true, toastKey: "roam.share.sharedToast") } else { machine.send(.exportFinished(false)) }
                    }
                } else {
                    Text("roam.share.photoSaveSourceChanged").foregroundStyle(.secondary)
                }
            }
            .cySheet(detents: [.medium, .large]) }
            // Cover/permission alerts are not departures. The native attachment owns true
            // removal even when a guide or system sheet already covers this presenter.
    }

    // MARK: Card content (what the exported image contains, and nothing else)

    private var cardContent: CYShareCardContent {
        let sketch = RoamShareRoutePrivacy.sketch(for: record)
        // MP C2 share card `.rsh-stats` (pages/roam/index.wxml:1015-1019): 处到达 → km → 探索度, nothing else.
        let stats = [
            CYShareStat(appLocalized("roam.share.card.footprints", locale: locale), String(record.footprintCount)),
            CYShareStat(appLocalized("roam.experience.distance", locale: locale), record.distance.flatMap { LocaleDisplay.isChinese(locale) ? String(format: "%.1f km", $0) : LocaleDisplay.distance(kilometers: $0, locale: locale) }),
            CYShareStat(appLocalized("roam.experience.explorePct", locale: locale), record.explorePct.map { "\($0)%" }),
        ]
        return CYShareCardContent(
            kind: .walk,
            eyebrow: appLocalized("roam.share.card.eyebrow", locale: locale),
            title: appLocalized("roam.experience.cityWalk", locale: locale),
            subtitle: record.recordedAt.map { RoamShanghaiCalendar.formatted($0, .dateTime.year().month().day().locale(locale)) },
            place: includePlace ? record.meaningfulZone : nil,
            stats: stats,
            silhouette: includeRoute ? sketch.track.map { CGPoint(x: $0.x, y: $0.y) } : [],
            artSeed: "walk-\(record.ts)",
            artSymbol: "figure.walk",
            caption: caption,
            brand: appLocalized("roamSub.w208.share.brand.session", locale: locale),
            // QA-261: no illustrated (fake) route behind the card; the real track is drawn only when the user includes it.
            debugArt: false,
            mpRouteArt: false)
    }

    // MARK: Controls

    @ViewBuilder private var privacyControls: some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            if record.meaningfulZone != nil {
                Toggle("roam.share.includePlace", isOn: $includePlace)
                    .accessibilityIdentifier("roam.share.includePlace")
                    .accessibilityHint(Text("roam.share.includePlaceHint"))
                Text("roam.share.includePlaceHint").cyText(.meta).foregroundStyle(CYColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
            if !record.track.isEmpty {
                Toggle("roam.share.includeRoute", isOn: $includeRoute)
                    .accessibilityIdentifier("roam.share.includeRoute")
            }
            // ROAM-r11-9: 谁能看到 is a gate, not a label (MP pages/roam/index.wxml:1031-1040, index.js:5045-5050).
            Picker("roam.share.visibility.title", selection: $shareVisibility) {
                ForEach(RoamShareVisibility.allCases) { value in
                    Text(LocalizedStringKey("roam.share.visibility." + value.rawValue)).tag(value)
                }
            }
            .cyAdaptiveSegmented()
            .disabled(isBusy)
            .accessibilityIdentifier("roam.share.visibility")
            RoamShareChannelPicker(mode: Binding(get: { channelPolicy.mode }, set: { mode in
                if channelPolicy.select(mode, operationInFlight: isBusy) {
                    // Retire guide callbacks synchronously. The image has not changed, so keep
                    // any completed save receipt rather than writing the same card twice.
                    albumGuide.invalidate(); guideSourceChanged = false
                }
            }), isBusy: isBusy)
        }
        .padding(CYSpacing.lg)
        .background(CYColor.bgElevated, in: RoundedRectangle(cornerRadius: CYRadius.md, style: .continuous))
    }

    @ViewBuilder private var actionsSection: some View {
        if case .renderFailed = machine.state { Text("roam.share.renderFailed.session").foregroundStyle(.secondary) }
        if guideSourceChanged { Text("roam.share.photoSaveSourceChanged").foregroundStyle(.secondary) }
        if let image = machine.image, renderedRecord == record, renderedIncludeRoute == includeRoute,
           renderedOwner == RoamHistoryLiveOwner(reader: reader) {
            CYShareReadyRow(image: image, title: "roam.share.ready", hint: "roam.share.readyHint",
                            previewLabel: "roam.share.previewLabel", identifier: "roam.share.preview")
            photoSaveControls(image)
            if !allowedAlbumDestinations.isEmpty { albumGuideControls(image) }
            if squareWritable, shareVisibility == .public {
                CYPillButton(LocalizedStringKey(squareUnknown ? "roam.share.square.pending" : "roam.share.square"), style: .secondary, systemImage: "square.text.square") { beginSquare() }
                    .disabled(isBusy || squarePosting)
                    .accessibilityIdentifier("roam.share.square")
            }
            if channelPolicy.permits(.systemShare) {
                CYPillButton("roam.share.system", style: .secondary, systemImage: "square.and.arrow.up") { beginSystemShare(image) }
                    .disabled(isBusy || systemShare != nil || photoSave.state.phase == .sourceChanged)
                    .accessibilityIdentifier("roam.share.system")
            }
        } else if sessionFootprintCopy, machine.state.isRendering {
            ProgressView {
                Text(verbatim: locale.pick("正在生成足迹卡", "Generating the footprint card"))
            }
            .accessibilityIdentifier("roam.share.sessionPreparing")
        } else {
            CYSharePrepareButton(title: "roam.share.prepare", state: machine.state, identifier: "roam.share.prepare") { prepare() }
        }
    }

    /// Render off the press frame: `.rendering` commits first, the bitmap and its receipt land in the next main-actor turn.
    private func prepare() {
        guard sourceIsCurrent else { invalidateImage(); return }
        machine.send(.prepare)
        let renderContent = cardContent, renderStyle = style, renderRoute = includeRoute, renderOwner = presentationOwner, renderRecord = record
        Task { @MainActor in
            let rendered = CYShareCardRenderer.render(renderContent, style: renderStyle)
            renderedRecord = rendered == nil ? nil : renderRecord
            renderedIncludeRoute = renderRoute
            renderedOwner = rendered == nil ? nil : renderOwner
            machine.send(.rendered(rendered))
        }
    }
    private func finishExport(success: Bool, toastKey: String) {
        machine.send(.exportFinished(success))
        guard success else { return }
        toast = LocalizedStringKey(toastKey)
        CYShareAnnouncer.announce(appLocalized(String.LocalizationValue(stringLiteral: toastKey), locale: locale))
    }

    // MARK: Export plumbing (unchanged privacy gates)

    private func invalidateImage(_ event: CYShareComposerEvent = .invalidate) {
        photoSave.invalidate()
        albumGuide.invalidate()
        systemShare = nil
        guideSourceChanged = false
        renderedRecord = nil; renderedOwner = nil
        machine.send(event)
    }
    private func beginSystemShare(_ image: UIImage) {
        guard channelPolicy.permits(.systemShare), !photoSave.inFlight,
              albumGuide.pending == nil, albumGuide.guide == nil, systemShare == nil else { return }
        guard machine.image === image, let selection = preparedSelection,
              let request = RoamHistorySystemShareRequest(image: image, selection: selection,
                  owner: presentationOwner, reader: reader, presentation: presentation) else {
            invalidateImage(); guideSourceChanged = true; return
        }
        systemShare = request
        machine.send(.export(.system))
    }
    private var sourceIsCurrent: Bool {
        guard presentation.isActive, presentationOwner == RoamHistoryLiveOwner(reader: reader), presentationOwner.isAuthorized else { return false }
        return (try? reader.history().first { $0.ts == record.ts }) == record
    }
    private var preparedSelection: RoamSharePhotoSaveState.Selection? {
        guard machine.image != nil, renderedRecord == record, renderedIncludeRoute == includeRoute,
              renderedOwner == presentationOwner else { return nil }
        return .init(record: record, includeRoute: includeRoute)
    }
    private func permitsAlbumGuide(_ destination: RoamShareAlbumGuideState.Destination) -> Bool {
        let channel: RoamShareChannelPolicy.Channel = destination == .moments ? .momentsGuide : .xiaohongshuGuide
        return channelPolicy.permits(channel) && shareVisibility.allows(channel)
    }
    private var allowedAlbumDestinations: [RoamShareAlbumGuideState.Destination] {
        RoamShareAlbumGuideState.Destination.allCases.filter(permitsAlbumGuide)
    }
    private func albumGuideControls(_ image: UIImage) -> some View {
        VStack(alignment: .leading, spacing: CYSpacing.md) {
            CYSectionHeader("roam.albumGuide.choose")
            Text("roam.albumGuide.beforeSave").cyText(.meta).foregroundStyle(CYColor.textSecondary)
            ForEach(allowedAlbumDestinations) { destination in
                CYPillButton(LocalizedStringKey(destination == .moments ? "roam.albumGuide.momentsAction" : "roam.albumGuide.xiaohongshuAction"),
                             style: .secondary, systemImage: "photo.on.rectangle") {
                    beginAlbumGuide(destination, image: image)
                }
                    .disabled(isBusy || photoSave.state.phase == .sourceChanged)
                    .accessibilityIdentifier("roam.albumGuide.open." + destination.rawValue)
            }
        }
    }
    private func beginAlbumGuide(_ destination: RoamShareAlbumGuideState.Destination, image: UIImage) {
        guard permitsAlbumGuide(destination) else { return }
        guard let selection = preparedSelection, sourceIsCurrent else {
            invalidateImage(); guideSourceChanged = true; return
        }
        guard let request = albumGuide.begin(destination: destination, selection: selection, saveInFlight: photoSave.inFlight) else { return }
        let raw = destination == .moments ? "朋友圈" : "小红书"
        let code = destination == .moments ? "moments" : "xhs"
        if photoSave.state.phase == .saved, photoSave.state.selection == selection {
            beginShare(raw: raw, code: code)
            finishShare(ok: true)
            // The identical prepared card was already saved in this presentation.
            // Reuse its receipt rather than writing a duplicate just to show instructions.
            albumGuide.receive(request, phase: .saved, current: selection, sourceIsCurrent: sourceIsCurrent)
            return
        }
        beginShare(raw: raw, code: code)
        machine.send(.export(.albumGuide))
        photoSave.save(image, selection: selection) {
            permitsAlbumGuide(destination) && albumGuide.accepts(request) && preparedSelection == selection && sourceIsCurrent
        }
    }
    private func receiveAlbumGuide(_ phase: RoamSharePhotoSaveState.Phase) {
        guard let request = albumGuide.pending else { return }
        guard permitsAlbumGuide(request.destination) else { albumGuide.invalidate(); return }
        guard let selection = preparedSelection else { albumGuide.invalidate(); return }
        albumGuide.receive(request, phase: phase, current: selection, sourceIsCurrent: sourceIsCurrent)
    }
    @ViewBuilder private func photoSaveControls(_ image: UIImage) -> some View {
        let phase = photoSave.state.phase
        Button {
            beginShare(raw: "保存", code: "album")
            let selection = RoamSharePhotoSaveState.Selection(record: record, includeRoute: includeRoute)
            machine.send(.export(.photos))
            photoSave.save(image, selection: selection) {
                // Read the existing local history again after permission, before writing.
                // A matching timestamp alone does not authorize an edited record.
                guard renderedRecord == record, renderedIncludeRoute == includeRoute,
                      selection.includeRoute == includeRoute, renderedOwner == presentationOwner else { return false }
                return sourceIsCurrent
            }
        } label: {
            savePhotosLabel.frame(maxWidth: .infinity)
        }.modifier(CYNativeButtonChrome(style: .primary, size: .regular))
            .disabled(photoSave.inFlight || phase == .saved || phase == .sourceChanged)
            .accessibilityIdentifier(photoSave.inFlight ? "roam.share.savingPhotos" : "roam.share.savePhotos")
        if !photoSave.inFlight, let key = saveStatusKey {
            Text(LocalizedStringKey(key)).cyText(.meta).foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("roam.share.photoSaveStatus")
        }
        if phase == .permissionDenied, !photoSave.inFlight {
            CYPillButton("roam.share.openPhotoSettings", style: .secondary) {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }.accessibilityIdentifier("roam.share.openPhotoSettings")
                .accessibilityLabel(Text("roam.share.openPhotoSettings"))
                .accessibilityValue(Text("roam.share.photoPermissionDenied"))
                .accessibilityHint(Text("roam.share.openPhotoSettings"))
        }
    }
    // MARK: 发到广场 (ROAM-r11-9, MP pages/roam/index.js:5136-5233)

    private func refreshSquareGate() async {
        guard let squareShare else { squareWritable = false; return }
        squareWritable = await squareShare.canWrite()
        if let id = record.serverSessionID { squareUnknown = squareShare.isUnknown(sessionID: id) }
    }
    private func beginSquare() {
        guard shareVisibility == .public, squareShare != nil else { toast = "roam.share.square.visibilityBlocked"; return }
        guard record.serverSessionID != nil else { toast = "roam.share.square.noSession"; return }
        guard !squareUnknown else { toast = "roam.share.square.unknown"; return }
        let trimmed = caption.trimmingCharacters(in: .whitespacesAndNewlines)
        squareText = trimmed.isEmpty ? squareCopy : trimmed
        squareComposing = true
    }
    /// MP `_shareCopy()` (index.js): date, shops, km, explore % and the #城瘾CityFog tag; a missing value reads 0.
    private var squareCopy: String {
        let date = record.recordedAt.map { RoamShanghaiCalendar.formatted($0, .dateTime.month().day().locale(locale)) } ?? ""
        let km = record.distance ?? 0
        let distance = LocaleDisplay.distanceArgument(meters: km * 1000, zhText: String(format: "%.1fkm", km), locale: locale)
        return String(format: appLocalized("roam.share.square.copyDistance", locale: locale), date,
                      record.shops ?? 0, distance, record.explorePct ?? 0)
    }
    private func publishToSquare() {
        let text = squareText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { toast = "roam.share.square.empty"; return }
        guard let squareShare, let sessionID = record.serverSessionID, shareVisibility == .public, !squarePosting else { return }
        guard let image = machine.image, preparedSelection != nil, sourceIsCurrent, let png = image.pngData() else {
            invalidateImage(); guideSourceChanged = true; return
        }
        squarePosting = true
        beginShare(raw: "广场", code: "square")
        Task { @MainActor in
            let outcome = await squareShare.post(png: png, contents: text, sessionID: sessionID)
            squarePosting = false
            squareUnknown = squareShare.isUnknown(sessionID: sessionID)
            switch outcome {
            case .published: toast = "roam.share.square.published"; finishShare(ok: true)
            case .submitted: toast = "roam.share.square.submitted"; finishShare(ok: true)
            case .unknown: toast = "roam.share.square.unknown"; finishShare(ok: false)
            case .rejected: toast = "roam.share.square.failed"; finishShare(ok: false)
            case .closed: toast = "roam.share.square.closed"; finishShare(ok: false)
            case .busy: toast = "roam.share.square.busy"
            }
        }
    }

    private func beginShare(raw: String, code: String) {
        pendingShareCode = code
        MiniProgramAnalytics.track(analytics, "roam_share_channel", bizType: "roam",
            bizID: MiniProgramAnalytics.bizID(record.serverSessionID), pagePath: "/pages/roam/index",
            properties: ["channel": .string(raw)])
    }
    private func finishShare(ok: Bool) {
        guard let code = pendingShareCode else { return }
        pendingShareCode = nil
        let name = ok ? "roam_share_complete" : "roam_share_fail"
        var properties: [String: PlayWireValue] = ["channel": .string(code)]
        if !ok { properties["reason"] = .string("failed") }
        MiniProgramAnalytics.track(analytics, name, bizType: "roam",
            bizID: MiniProgramAnalytics.bizID(record.serverSessionID), pagePath: "/pages/roam/index", properties: properties)
    }
    /// P10 / k60 #281: while saving, the button itself shows a small progress view before 正在保存 (no page skeleton).
    @ViewBuilder private var savePhotosLabel: some View {
        if photoSave.inFlight {
            CYBusyLabel(busy: true) { Text("roam.share.savingPhotos") }
        } else {
            Label(LocalizedStringKey(saveButtonKey), systemImage: "square.and.arrow.down")
        }
    }
    private var saveButtonKey: String {
        switch photoSave.state.phase {
        case .permissionDenied, .restricted, .failed: return "roam.share.retrySavePhotos"
        case .saved: return "roam.share.savedPhotos"
        default: return "roam.share.savePhotos"
        }
    }
    private var saveStatusKey: String? {
        switch photoSave.state.phase {
        case .saved: return "roam.share.savedPhotos"
        case .permissionDenied: return "roam.share.photoPermissionDenied"
        case .restricted: return "roam.share.photoPermissionRestricted"
        case .unavailable: return "roam.share.photoSaveUnavailable"
        case .sourceChanged: return "roam.share.photoSaveSourceChanged"
        case .failed: return "roam.share.photoSaveFailed"
        default: return nil
        }
    }
}

/// A system export uses the same prepared image, but not a stale local-history
/// receipt. This is read-only and retains the share surface's existing owner gate.
@MainActor struct RoamHistorySystemShareRequest: Identifiable {
    let id = UUID()
    let image: UIImage
    let selection: RoamSharePhotoSaveState.Selection
    private let owner: RoamHistoryLiveOwner
    private weak var presentation: RoamSharePresentationLifetime?
    private let requiresPresentation: Bool
    private var presentationIsCurrent: Bool { !requiresPresentation || presentation?.isActive == true }

    init?(image: UIImage, selection: RoamSharePhotoSaveState.Selection,
          owner: RoamHistoryLiveOwner, reader: any RoamExperienceReading,
          presentation: RoamSharePresentationLifetime? = nil) {
        self.image = image; self.selection = selection; self.owner = owner
        self.presentation = presentation; requiresPresentation = presentation != nil
        guard isCurrent(reader: reader) else { return nil }
    }
    func isCurrent(reader: any RoamExperienceReading) -> Bool {
        guard presentationIsCurrent, owner.isAuthorized, owner == RoamHistoryLiveOwner(reader: reader),
              let records = try? reader.history(), owner == RoamHistoryLiveOwner(reader: reader), presentationIsCurrent else { return false }
        let matching = records.filter { $0.ts == selection.record.ts }
        return matching.count == 1 && matching.first == selection.record
    }
    func makeActivityController(reader: any RoamExperienceReading) -> UIActivityViewController? {
        // UIKit may create the controller after SwiftUI evaluated the sheet body.
        guard isCurrent(reader: reader) else { return nil }
        return UIActivityViewController(activityItems: [image], applicationActivities: nil)
    }
}

@MainActor private struct RoamHistorySystemShareSheet: UIViewControllerRepresentable {
    let request: RoamHistorySystemShareRequest
    let reader: any RoamExperienceReading
    /// Called once the system sheet closes; `true` only when the user completed an activity.
    var onComplete: ((Bool) -> Void)? = nil
    func makeUIViewController(context: Context) -> UIViewController {
        if let controller = request.makeActivityController(reader: reader) {
            let onComplete = self.onComplete
            controller.completionWithItemsHandler = { _, completed, _, _ in onComplete?(completed) }
            return controller
        }
        return UIViewController()
    }
    func updateUIViewController(_ controller: UIViewController, context: Context) {}
}

/// ROAM-r11-9: MP `VISIBILITY_CHANNELS` (utils/roam-route-privacy.js:39-43): 公开 = 广场/朋友圈/小红书/保存,
/// 仅好友 = 朋友圈/保存, 仅自己 = 保存. 更多 (system share) follows 保存, as the MP `shareMore` does.
enum RoamShareVisibility: String, CaseIterable, Identifiable {
    case `public`, friends, `private`
    var id: Self { self }
    func allows(_ channel: RoamShareChannelPolicy.Channel) -> Bool {
        switch channel {
        case .savePhoto, .systemShare: return true
        case .momentsGuide: return self != .private
        case .xiaohongshuGuide: return self == .public
        }
    }
}

/// ROAM-r11-9: MP `cyModal` 发到广场 (editable, placeholder 说点什么…, confirm 发布).
private struct RoamShareSquareCompose: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var text: String
    let onPublish: () -> Void
    @Environment(\.locale) private var locale
    func body(content: Content) -> some View {
        content.cyModal(isPresented: isPresented, onDismiss: { isPresented = false }) {
            CYModalPanel("roam.share.square.title") {
                CYRevolutField(
                    label: appLocalized("roam.share.square.placeholder", locale: locale),
                    text: $text
                )
                .accessibilityIdentifier("roam.share.square.text")
            } footer: {
                VStack(spacing: 10) {
                    Button {
                        isPresented = false
                        onPublish()
                    } label: {
                        Text("roam.share.square.publish")
                    }
                    .buttonStyle(.cy(.primary))

                    Button {
                        isPresented = false
                    } label: {
                        Text("action.cancel")
                    }
                    .buttonStyle(.cy(.secondary))
                }
            }
        }
    }
}

private struct RoamSquareShareKey: EnvironmentKey {
    static let defaultValue: RoamSquareSharePoster? = nil
}

extension EnvironmentValues {
    /// ROAM-r11-9: nil keeps 发到广场 hidden (fixtures, signed out).
    var roamSquareShare: RoamSquareSharePoster? {
        get { self[RoamSquareShareKey.self] }
        set { self[RoamSquareShareKey.self] = newValue }
    }
}
