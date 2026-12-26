import SwiftUI

/// S11 arrive-and-punch sheet (Maps "Arrived" card plus the Wallet scan pattern), opened from the
/// peek, the next-stop row, the banner inside 50 m, or a leg row.
///
/// Behaviour is the existing one:
/// - 我已到达 is `PlayArrivalService.arrive` (the same service `PlayArrivalControl` uses), so the start
///   GPS lock (300 m, accuracy relax ≤ 200 m) and the server decision are unchanged.
/// - The local lock row is display only. It never blocks or sends anything by itself.
/// - P-057: a scan stop scans in place (VisionKit `DataScannerViewController` via `NativeQRScanner`) and
///   submits through the same review → confirm → `submit` path as the stop page (`/checkin`).
/// - Photo and answer still open the existing stop page: the system camera / photo picker are presented by the
///   play runtime root, which cannot present over the run sheets.
@MainActor struct CityOrientationPunchSheet: View {
    @Bindable var model: PlayExperienceCoordinator
    let nodeID: Int
    @ObservedObject var location: CityOrientationLocationObserver
    /// Opens the existing stop page (`PlayExperienceNodeView`): photo, scan and answer capture live there.
    let onOpenTask: (Int) -> Void
    /// The next control point after a punch, or a replacement offered by an arrival refusal.
    let onNext: (Int) -> Void
    /// MP `continueText` 查看城市足迹卡 (index.js:6585): every station done opens the finish card.
    var onFinish: (() -> Void)? = nil
    /// MP `onEnableLocation` (index.wxml:1199, 1214): this app's location setting.
    var onEnableLocation: (() -> Void)? = nil
    /// MP 导航 (`sheetNav`, index.wxml:1187): the existing external-maps chooser, only when the run provides it.
    var makeExternalMaps: (@MainActor () -> PlatformExternalMaps)? = nil
    var mediaScope: UUID? = nil
    @State private var arrival: PlayArrivalService?
    /// games-1223 #4: the guard appeal's loader and sheet sit on the stack below, which is always drawn.
    @State private var guardAppeal = PlayGuardAppealHost()
    /// P-057: the in-sheet scanner, the pending review it produced, and why a scan was refused.
    @State private var scanning = false
    @State private var review: PlayCompletionReview?
    @State private var confirmReview = false
    @State private var refusal: PlayReviewRefusal?
    /// The code the scanner returned; reviewed once the scanner has finished dismissing.
    @State private var scannedCode: String?
    /// This sheet submitted a scan, so the coordinator's next issue is shown here.
    @State private var submittedHere = false
    /// START-r11-1: 换个方式开局 sheet and the 桌面完成 confirmation (MP pages/play/utils/run-start-mode.js:57-79).
    @State private var startModesShown = false
    @State private var deskConfirmShown = false
    /// MP `previewNodeImages` (index.wxml:1139): the station's photos, full size.
    @State private var photosShown = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cyThemeLook) private var look

    private var surface: CYDSSurface { CYDSSurface(look: look) }
    private var cardRadius: CGFloat { look?.cardRadius ?? CYDS.Radius.card }
    private var cardShape: RoundedRectangle { RoundedRectangle(cornerRadius: cardRadius, style: .continuous) }

    private var node: PlayNode? { model.snapshot?.visibleNodes.first { $0.id == nodeID } }
    /// c1-P2-3 (MP `_hasStationCodes`): only routes with merchant stops have codes to scan; street routes never offer scanning.
    /// (`merchantId` is a node extra, read from the same nodes response.)
    private var hasStationCodes: Bool { model.snapshot?.visibleNodes.contains { (model.extras[$0.id]?.merchantID ?? 0) > 0 } == true }
    private var stopName: String { node?.playerName ?? appLocalized("playRoute.unnamedStop", locale: locale) }
    private var done: Bool {
        guard let snapshot = model.snapshot, let node else { return false }
        return snapshot.isDone(node)
    }
    private var distance: Double? { location.distance(toLatitude: node?.latitude, longitude: node?.longitude) }
    /// The stop's own game comes first: until it is done every scan is refused, and the stop page is where it is played.
    private var gameComesFirst: Bool { model.reviewRefusal(nodeID: nodeID) == .advancedRequired }
    /// Scan stops capture in this sheet; every other task keeps the stop page.
    private var scansInPlace: Bool {
        guard let snapshot = model.snapshot, let node, !gameComesFirst else { return false }
        let task = PlayNodeTask.resolve(mode: snapshot.result.mode, node: node)
        return task == .scan || task == .merchantScan
    }
    /// MP `onScanArrive` (index.js:6711-6732): 扫码到达 sends the station code to /checkin. It is offered only where
    /// `PlayExperienceCoordinator.review` takes a scan, and only where there is a code to scan: a scan task asks for one
    /// itself, any other stop needs a route with station codes. Photo stops keep the stop page, where the camera lives.
    private var scanArrives: Bool {
        guard let snapshot = model.snapshot, let node, !gameComesFirst else { return false }
        return Self.takesStationCode(task: PlayNodeTask.resolve(mode: snapshot.result.mode, node: node), node: node,
                                hasStationCodes: hasStationCodes)
    }
    static func takesStationCode(task: PlayNodeTask, node: PlayNode, hasStationCodes: Bool) -> Bool {
        switch task {
        case .scan, .merchantScan: return true
        case .arrive: return hasStationCodes
        case .answer: return node.arrived != true && (node.needScan == true || (node.needGPS == true && hasStationCodes))
        default: return false
        }
    }
    private var nextNode: PlayNode? {
        guard let id = nextNodeID else { return nil }
        return model.snapshot?.visibleNodes.first { $0.id == id }
    }
    private var nextDistance: Double? { location.distance(toLatitude: nextNode?.latitude, longitude: nextNode?.longitude) }
    private var nextNodeID: Int? {
        guard let snapshot = model.snapshot, let next = PlayTaskSummaryPresentation(snapshot: snapshot).currentNodeID,
              next != nodeID else { return nil }
        return next
    }

    var body: some View {
        NavigationStack {
            content
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    // The sheet also closes without a swipe (VoiceOver, Switch Control).
                    ToolbarItem(placement: .cancellationAction) {
                        Button("nativeR2.city.close") { dismiss() }
                            .accessibilityIdentifier("nativeR2.city.punch.close")
                    }
                }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        // G11: the station half-sheet takes the look's pop-up surface inside theme play (STARDUST jelly glass).
        .cyLookSheetSurface()
        .onAppear {
            if arrival == nil { arrival = PlayArrivalService(runtime: model, location: RuntimeNativeLocationProvider(enabled: true)) }
        }
        .onDisappear { arrival?.cancel(); if review != nil { model.cancelReview(); review = nil } }
        .sensoryFeedback(.success, trigger: done, condition: CYHapticTransition.turnedOn)
        .onChange(of: done) { old, new in
            // P-054: the punch is announced, not only shown.
            if !old, new { AccessibilityNotification.Announcement(appLocalized("nativeR2.city.punch.done", locale: locale)).post() }
            if !old, new { MotionR2Checklist.shared.mark(.punch) } // motion r2 R10
        }
        .motionR2EdgeGlow(when: done) // motion r2 R8
        // MP index.js:7987 closes the card before `+N 探索值` rises; the sheet stays open here, so the number rises over it.
        .modifier(PlayFlyScoreOverlay(receipt: model.reward, announces: false))
        .cySheet(isPresented: $photosShown) {
            CityOrientationStationPhotos(sources: stationPhotos, title: node?.name ?? "")
                .cySheet(detents: [.large])
        }
        .cyFullScreenCover(isPresented: $scanning, onDismiss: {
            if let code = scannedCode { scannedCode = nil; prepareScan(code) }
        }) {
            NativeQRScanner { code in
                scannedCode = code
                scanning = false
            }
        }
        .confirmationDialog(Text("playx.review"), isPresented: $confirmReview, titleVisibility: .visible) {
            Button("playx.submit") {
                guard let pending = review else { return }
                review = nil // consumed before the dialog's own dismissal
                submittedHere = true
                Task { await model.submit(pending) }
            }
            .accessibilityIdentifier("playx.confirm")
            Button("playx.cancel", role: .cancel) { model.cancelReview(); review = nil }
        } message: {
            Text("playx.review.detail")
        }
        .onChange(of: confirmReview) { _, visible in
            if !visible, review != nil { model.cancelReview(); review = nil }
        }
        .sensoryFeedback(.error, trigger: NativeR2Flags.motion && model.arrivalFailure?.nodeID == nodeID, condition: CYHapticTransition.turnedOn)
        .sensoryFeedback(.error, trigger: refusal, condition: CYHapticTransition.isSet)
        .modifier(CityOrientationStartModeDialogs(arrival: arrival, model: model, nodeID: nodeID,
                                                  startModesShown: $startModesShown, deskConfirmShown: $deskConfirmShown))
        .accessibilityIdentifier("nativeR2.city.punch")
    }

    /// START-r11-1: after a refused start (too far / no fix) the MP offers 换个方式 (pages/play/index.js:7601-7604).
    private var offersStartModes: Bool {
        guard let arrival, arrival.startChoices(for: nodeID) != nil else { return false }
        switch arrival.phase {
        case .rejected, .locationUnavailable: return true
        default: return false
        }
    }

    @ViewBuilder private var content: some View {
        if let snapshot = model.snapshot, let node {
            if snapshot.isLocked(node) {
                ContentUnavailableView {
                    Label("nativeR2.city.punch.locked", systemImage: "lock")
                } description: {
                    // MP index.js:2889-2908 `_lockedTip`: the server reason, else 先完成「X」才会解锁, else 前路未知.
                    if let reason = CityOrientationServerLine.lockReason(node, in: snapshot, locale: locale) { Text(verbatim: reason) }
                    else if let name = node.unlockAfterNodeID.flatMap({ id in snapshot.result.nodes.first(where: { $0.id == id }) })?.name, !name.isEmpty {
                        Text("nativeR2.city.punch.lockedAfter \(name)")
                    } else {
                        Text("nativeR2.city.punch.lockedUnknown")
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(surface.bg)
            } else {
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
                            stationHeader(snapshot: snapshot, node: node)
                            taskSection(snapshot: snapshot, node: node)
                            arrivalSection(snapshot: snapshot, node: node)
                            if let failure = model.arrivalFailure, failure.nodeID == nodeID, !done {
                                PlayArrivalFailureSection(failure: failure,
                                                          onScan: { if scanArrives { startScan() } else { onOpenTask(nodeID) } },
                                                          onRefresh: { Task { await model.load() } },
                                                          onOpenNode: onNext)
                            }
                            // WP-02 (MP index.wxml:1207-1212): the guard appeal for this stop, as on the stop page.
                            PlayGuardAppealSection(scope: model.scope, nodeID: nodeID,
                                                   reference: model.arrivalFailure?.nodeID == nodeID ? model.arrivalFailure?.guardReference : nil,
                                                   host: guardAppeal)
                            if let reason = refusal, !done {
                                PlayReviewRefusalRow(refusal: reason, identifier: "nativeR2.city.punch.refusal")
                                    .padding(CYDS.Space.x4)
                                    .background(surface.card, in: cardShape)
                            }
                            if submittedHere, !done, model.phase != .submitting, let issue = model.issue {
                                VStack(alignment: .leading, spacing: CYDS.Space.x2) {
                                    PlayExperienceIssueView(issue: issue)
                                    refreshButton
                                }
                                    .padding(CYDS.Space.x4)
                                    .background(surface.card, in: cardShape)
                            }
                            if let card = model.aiScores[nodeID] {
                                PlayAIScoreSection(card: card)
                                    .padding(CYDS.Space.x4)
                                    .background(surface.card, in: cardShape)
                            }
                            // At accessibility sizes the pinned buttons would cover the page, so they scroll with it.
                            if typeSize.isAccessibilitySize { bottomActions }
                        }
                        .playGuardAppealHost(guardAppeal, scope: model.scope,
                                             reference: model.arrivalFailure?.nodeID == nodeID ? model.arrivalFailure?.guardReference : nil)
                        .padding(.horizontal, CYDS.Space.pageX)
                        .padding(.top, CYDS.Space.x3)
                        .padding(.bottom, CYDS.Space.x4)
                    }
                    .scrollIndicators(.hidden)
                    if !typeSize.isAccessibilitySize { bottomActions }
                }
                .background(surface.bg)
            }
        } else if model.snapshot == nil, ![.idle, .loading, .submitting].contains(model.phase) {
            // The read has ended without a route: say so and offer another try, never a placeholder for good.
            CYErrorState("playx.error", retryTitle: "playx.refresh") { Task { await model.load() } }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(surface.bg)
                .accessibilityIdentifier("nativeR2.city.punch.failed")
        } else if model.snapshot == nil {
            // The route is being read again: nothing is known about this stop yet.
            CYSkeleton(variant: .detail, label: "playx.loading")
                .padding(CYDS.Space.pageX)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(surface.bg)
        } else {
            CYEmptyState(systemImage: "mappin.slash", "nativeR2.city.punch.missing")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(surface.bg)
        }
    }

    // MARK: station header (S1 Visual Focal Sheet)

    /// S1 Visual Focal Sheet: crisp full-width rounded station cover image right at the top (frosted glass
    /// `第 N 站` pill in top-left, status badge in bottom-left), with station title + single compact
    /// address/hours line directly below — zero extra grey box wrapper.
    @ViewBuilder private func stationHeader(snapshot: PlaySnapshot, node: PlayNode) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            PlayStationArtwork(image: PlayStationImageResolver.station(for: node, in: snapshot.result),
                               title: node.name ?? "",
                               aspectRatio: 2.4,
                               cornerRadius: cardRadius)
                .overlay {
                    LinearGradient(
                        colors: [Color.black.opacity(0.0), Color.black.opacity(0.16), Color.black.opacity(0.56)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .clipShape(cardShape)
                    .allowsHitTesting(false)
                }
                .overlay(alignment: .topLeading) {
                    coverTag(snapshot: snapshot, node: node)
                        .cyText(.caption, weight: .semibold)
                        .fontDesign(look?.buttonDesign ?? .default)
                        .foregroundStyle(surface.text)
                        .padding(.horizontal, CYDS.Space.x3)
                        .padding(.vertical, CYDS.Space.x1)
                        .cyGlass(in: Capsule())
                        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                        .padding(CYDS.Space.x3)
                }
                .overlay(alignment: .topTrailing) {
                    if done {
                        Image(systemName: "checkmark.circle.fill")
                            .cyText(.sheetTitle)
                            .symbolRenderingMode(.multicolor)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                            .padding(CYDS.Space.x3)
                            .accessibilityLabel(Text("playRoute.state.completed"))
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    // MP `cover-open` (index.wxml:1147-1150, utils/play-open-state.js): 营业中 / 即将打烊 / 已打烊.
                    if let open = PlayOpenState.resolve(openStatus: node.openStatus, businessTime: node.businessTime) {
                        coverOpenBadge(open)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                            .padding(CYDS.Space.x3)
                            .accessibilityIdentifier("nativeR2.city.punch.openState")
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    // MP `cover-photos` (index.wxml:1139, 1143): 「N 图 · 点击查看」 opens the photos.
                    if stationPhotos.count > 1 {
                        Button { photosShown = true } label: {
                            Label { Text("nativeR2.city.punch.photos \(stationPhotos.count)") } icon: { Image(systemName: "photo.on.rectangle") }
                                .cyText(.caption, weight: .semibold)
                                .fontDesign(look?.buttonDesign ?? .default)
                                .foregroundStyle(surface.text)
                                .padding(.horizontal, CYDS.Space.x3)
                                .padding(.vertical, CYDS.Space.x1)
                                .cyGlass(in: Capsule())
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                        .padding(.horizontal, CYDS.Space.x3)
                        .accessibilityIdentifier("nativeR2.city.punch.photos")
                    }
                }
                .accessibilityIdentifier("nativeR2.city.punch.cover")

            VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                Text(verbatim: stopName)
                    .cyText(.sheetTitle)
                    .foregroundStyle(surface.text)
                    .cyLookTitle()
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                // MP `metaLine` (index.js:6566-6573): (address || 此处) + (hours ? ' · ' + hours : ''); all-day hours are dropped.
                metaLine(node: node)
                    .cyText(.meta)
                    .foregroundStyle(surface.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // MP index.js:6578: a description that only repeats the station name is not written again.
            if snapshot.isStoryLocked(node) == false, let body = node.description?.trimmingCharacters(in: .whitespacesAndNewlines), !body.isEmpty,
               (node.name ?? "").contains(body) == false {
                Text(verbatim: body)
                    .cyText(.body)
                    .foregroundStyle(surface.text2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            placeFacts(snapshot: snapshot, node: node)
        }
    }

    /// MP index.wxml:1145: 延伸 for sort ≥ 100; else 第 N 站 where N counts only visible stations with coordinates
    /// (index.js:5416-5418); a station without coordinates is 故事.
    private func coverTag(snapshot: PlaySnapshot, node: PlayNode) -> Text {
        if let sort = node.sortID, sort >= 100 { return Text("nativeR2.city.punch.tag.extension") }
        let placed = snapshot.visibleNodes.filter { $0.latitude != nil && $0.longitude != nil }
        if let index = placed.firstIndex(where: { $0.id == node.id }) { return Text("u10.template.stopNo \(index + 1)") }
        return Text("play.story")
    }

    private var stationPhotos: [String] {
        guard let node, node.imgHidden != true else { return [] }
        return PlayStationImageResolver.list(node.imageURL)
    }

    private func metaLine(node: PlayNode) -> Text {
        let address = node.address?.trimmingCharacters(in: .whitespacesAndNewlines)
        let place = (address?.isEmpty == false) ? Text(verbatim: address ?? "") : Text("nativeR2.city.punch.here")
        guard let hours = node.businessTime?.trimmingCharacters(in: .whitespacesAndNewlines), !hours.isEmpty,
              !CityOrientationPlaceFacts.isAllDay(hours) else { return place }
        return place + Text(verbatim: " · " + hours)
    }

    private func coverOpenBadge(_ open: PlayOpenState) -> some View {
        let (text, dotColor): (String, Color) = switch open {
        case .open(let value): (value, CYDS.Tone.success)
        case .soon(let value): (value, CYCollectiblePalette.amber)
        case .off(let value): (value, CYDS.Tone.text3)
        }
        return HStack(spacing: CYDS.Space.x1) {
            Circle()
                .fill(dotColor)
                .frame(width: 7, height: 7)
            Text(verbatim: text)
                .cyText(.caption, weight: .semibold)
                .foregroundStyle(CYDS.Tone.onMedia)
        }
        .padding(.horizontal, CYDS.Space.x3)
        .padding(.vertical, CYDS.Space.x1)
        .background(Color.black.opacity(0.55), in: Capsule())
    }

    /// MP `sheetFacts` (utils/play-stage-pops.js:59-88): only the numbers it can read. Distance from the live fix, else
    /// from the last done station; walk minutes at 80 m/min up to an hour; compact opening hours.
    @ViewBuilder private func placeFacts(snapshot: PlaySnapshot, node: PlayNode) -> some View {
        let meters = distance ?? lastDoneDistance(snapshot: snapshot, node: node)
        let walk = CityOrientationPlaceFacts.walkMinutes(meters)
        let hours = CityOrientationPlaceFacts.compactHours(node.businessTime)
        let items: [(id: String, value: String, label: LocalizedStringKey)] = [
            meters.map { ("distance", PlayHUDGeometry.distanceText($0, chinese: locale.language.languageCode?.identifier == "zh"), "nativeR2.city.metric.distance") },
            walk.map { ("walk", String($0), "nativeR2.city.punch.walk") },
            hours.map { ("open", $0, "nativeR2.city.punch.open") },
        ].compactMap { $0 }
        if !items.isEmpty {
            // Three columns cut their words at accessibility sizes; there the facts stack.
            let stacked = typeSize.isAccessibilitySize
            (stacked ? AnyLayout(VStackLayout(spacing: CYDS.Space.x3)) : AnyLayout(HStackLayout(spacing: 0))) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0, !stacked {
                        Divider()
                            .frame(height: 28)
                            .overlay(surface.hairline)
                    }
                    factColumn(item.value, label: item.label)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, CYDS.Space.x3)
            .background(surface.card, in: cardShape)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("nativeR2.city.punch.facts")
        }
    }

    private func factColumn(_ value: String, label: LocalizedStringKey) -> some View {
        VStack(spacing: CYDS.Space.x1) {
            Text(verbatim: value)
                .cyText(.numericTitle)
                .fontDesign(look?.titleDesign ?? .default)
                .foregroundStyle(surface.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(label)
                .cyText(.caption)
                .foregroundStyle(surface.text2)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        }
        .padding(.horizontal, CYDS.Space.x2)
    }

    /// MP `_distText` (index.js:5717-5729): without a fix, the distance from the last done station.
    private func lastDoneDistance(snapshot: PlaySnapshot, node: PlayNode) -> Double? {
        guard let latitude = node.latitude, let longitude = node.longitude,
              let last = snapshot.visibleNodes.last(where: { $0.id != node.id && snapshot.isDone($0) && $0.latitude != nil && $0.longitude != nil }),
              let fromLatitude = last.latitude, let fromLongitude = last.longitude else { return nil }
        let meters: Double? = PlayArrivalPolicy.distanceMeters(latitude: fromLatitude, longitude: fromLongitude,
                                                               toLatitude: latitude, toLongitude: longitude)
        return meters
    }

    // MARK: arrival lock

    @ViewBuilder private func arrivalSection(snapshot: PlaySnapshot, node: PlayNode) -> some View {
        let offer = arrival?.offer(for: nodeID)
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("nativeR2.city.punch.arrival")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(surface.text2)
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                if done {
                    // comp-r1 C6 arrival confirmation (MP index.wxml:1104-1110 这一关你已通关 → 前往下一站).
                    CityOrientationArrivalCard(doneCount: snapshot.visibleNodes.filter { snapshot.isDone($0) }.count,
                                               total: snapshot.visibleNodes.count,
                                               nextName: nextNode?.name, nextMeters: nextDistance,
                                               points: node.xp)
                } else {
                    if let accuracy = location.freshFix?.accuracyMeters {
                        LabeledContent("nativeR2.city.punch.accuracy") {
                            Text(verbatim: "±\(Int(accuracy.rounded())) m").monospacedDigit()
                        }
                        .cyText(.body)
                        .foregroundStyle(surface.text)
                        Divider().overlay(surface.hairline)
                    }
                    LabeledContent("nativeR2.city.punch.lock") {
                        Text(LocalizedStringKey(lockKey(offer: offer)))
                            .foregroundStyle(surface.text2)
                    }
                    .cyText(.body)
                    .foregroundStyle(surface.text)
                    .accessibilityIdentifier("nativeR2.city.punch.lock")
                    if let arrival { arrivalPhaseRows(arrival) }
                    if offersStartModes {
                        Button("playStart.modes.action") { startModesShown = true }
                            .buttonStyle(.cy(.link))
                            .accessibilityIdentifier("nativeR2.city.punch.startModes")
                    }
                    locationNote(snapshot: snapshot, node: node)
                }
            }
            .padding(CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(surface.card, in: cardShape)
        }
    }

    /// MP index.wxml:1199, 1214: before the first stop with location refused, 首站尚未到达… plus 开启定位 · 扫码到达;
    /// otherwise a low-accuracy fix says 定位精度不足 · 可扫码完成, and refused location offers 开启定位.
    @ViewBuilder private func locationNote(snapshot: PlaySnapshot, node: PlayNode) -> some View {
        if node.latitude != nil {
            let anyDone = snapshot.visibleNodes.contains { snapshot.isDone($0) }
            if !anyDone, location.access == .denied {
                // c1-P2-3 (MP `_hasStationCodes`): a stop that takes no code never offers scanning.
                Text(LocalizedStringKey(scanArrives ? "nativeR2.city.punch.startFooter" : "nativeR2.city.punch.locationOffNoCode"))
                    .cyText(.meta).foregroundStyle(surface.text2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("nativeR2.city.punch.firstStopNote")
                enableLocationButton
                if scanArrives {
                    Button("nativeR2.city.punch.scan") { startScan() }
                        .buttonStyle(.cy(.link))
                        .disabled(model.phase == .submitting)
                        .accessibilityIdentifier("nativeR2.city.punch.firstStopScan")
                }
            } else if scanArrives, PlayArrivalAccuracy.isLow(location.fix?.accuracyMeters) {
                Text("playx.device.lowAccuracy").cyText(.meta).foregroundStyle(surface.text2)
                    .accessibilityIdentifier("nativeR2.city.punch.lowAccuracy")
            } else if location.access == .denied {
                enableLocationButton
            }
        }
    }

    @ViewBuilder private var enableLocationButton: some View {
        if let onEnableLocation {
            Button("nativeR2.city.enableLocation", action: onEnableLocation)
                .buttonStyle(.cy(.link))
                .accessibilityIdentifier("nativeR2.city.punch.enableLocation")
        }
    }

    /// Without a position: location is off when it is refused, was not asked for yet, or was stopped on the privacy page.
    /// With permission and no reading yet (the run is opening, or the app was in the background) it is still being waited for.
    static func waitingKey(access: CityOrientationLocationObserver.Access, held: Bool, revoked: Bool, signalLost: Bool, scans: Bool) -> String {
        if access == .denied || (!held && (access != .granted || revoked)) {
            return scans ? "nativeR2.city.lock.locationOff" : "nativeR2.city.lock.locationOffNoCode"
        }
        return signalLost ? "nativeR2.city.lock.noSignal" : "nativeR2.city.lock.noFix"
    }

    /// Display only: what the existing arrival rule would say about the last fix.
    private func lockKey(offer: PlayArrivalService.Kind?) -> String {
        switch offer {
        case .start?:
            guard let fix = location.freshFix, let distance else {
                return Self.waitingKey(access: location.access, held: location.isHeld, revoked: location.revoked,
                                       signalLost: location.signalLost, scans: scanArrives)
            }
            switch PlayArrivalPolicy.start(distanceMeters: distance, accuracyMeters: fix.accuracyMeters) {
            case .pass: return "nativeR2.city.lock.pass"
            case .tooFar: return "nativeR2.city.lock.tooFar"
            case .accuracyLow: return "nativeR2.city.lock.accuracyLow"
            }
        case .stationTap?, .freeVisit?: return "nativeR2.city.lock.station"
        case nil: return "nativeR2.city.lock.task"
        }
    }

    /// The same phase copy as `PlayArrivalControl`.
    @ViewBuilder private func arrivalPhaseRows(_ arrival: PlayArrivalService) -> some View {
        switch arrival.phase {
        case .locating: ProgressView("playArrival.locating")
        case .submitting: ProgressView("playArrival.submitting")
        case .succeeded: Label("playArrival.succeeded", systemImage: "checkmark.circle")
        case .rejected(let rejection):
            if let message = CityOrientationServerLine.rejection(rejection, locale: locale) {
                Label { Text(verbatim: message) } icon: { Image(systemName: "exclamationmark.triangle") }
            } else {
                Label { Text(LocalizedStringKey(rejection.reason.localizationKey)) } icon: { Image(systemName: "exclamationmark.triangle") }
            }
            if let distance = rejection.distanceMeters { Text("playArrival.distance \(distance)").foregroundStyle(.secondary) }
        case .unknown:
            Text("playArrival.unknown")
            Button("playArrival.reread") { Task { await arrival.reread() } }
                .buttonStyle(.cy(.link))
        case .unavailable:
            Text("playArrival.unavailable")
            refreshButton
        case .locationUnavailable: Text("playArrival.location.unavailable")
        case .idle: EmptyView()
        }
    }

    /// Reads the route again; nothing is sent. A submission without an answer is settled by this read.
    private var refreshButton: some View {
        Button("playx.refresh") {
            arrival?.cancel()
            Task { await model.load() }
        }
        .buttonStyle(.cy(.link))
        .disabled(model.phase == .submitting)
        .accessibilityIdentifier("nativeR2.city.punch.refresh")
    }

    // MARK: task

    /// Motion r2 R16: the same three entries as the plain rows below (photo task, scan in place, task page).
    private func captureActions(task: PlayNodeTask, node: PlayNode) -> [MotionR2CaptureAction] {
        var actions: [MotionR2CaptureAction] = []
        if node.validationMethod == 2 {
            actions.append(MotionR2CaptureAction(id: "camera", titleKey: "motion2.capture.camera", systemImage: "camera") { onOpenTask(nodeID) })
        }
        if scansInPlace, model.phase != .submitting {
            actions.append(MotionR2CaptureAction(id: "scan", titleKey: "motion2.capture.scan", systemImage: "qrcode.viewfinder") { startScan() })
        }
        if task != .arrive || actions.isEmpty {
            actions.append(MotionR2CaptureAction(id: "task", titleKey: "motion2.capture.task", systemImage: "list.bullet.clipboard") { onOpenTask(nodeID) })
        }
        return actions
    }

    @ViewBuilder private func taskSection(snapshot: PlaySnapshot, node: PlayNode) -> some View {
        let task = PlayNodeTask.resolve(mode: snapshot.result.mode, node: node)
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text("nativeR2.city.punch.taskHeader")
                .cyText(.meta, weight: .semibold)
                .foregroundStyle(surface.text2)
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                // MP game card (index.wxml:1181-1186): the game photo, its title and a one-sentence lede.
                if let title = node.gameTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
                    HStack(alignment: .top, spacing: CYDS.Space.x3) {
                        if let cover = PlayStationImageResolver.first(node.storyImage) {
                            PlayStationArtwork(image: PlayStationImage(source: cover, tier: .game), title: title, aspectRatio: 1, cornerRadius: CYDS.Radius.inner)
                                .frame(width: 64)
                                .accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                            Text(verbatim: title)
                                .cyText(.cardTitle)
                                .foregroundStyle(surface.text)
                                .cyLookTitle()
                                .fixedSize(horizontal: false, vertical: true)
                            if let lede = CityOrientationPlaceFacts.lede(node.storyText) {
                                Text(verbatim: lede)
                                    .cyText(.meta)
                                    .foregroundStyle(surface.text2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("nativeR2.city.punch.game")
                    Divider().overlay(surface.hairline)
                }
                LabeledContent("nativeR2.city.punch.requirement") {
                    Text(LocalizedStringKey("playx.task." + task.rawValue))
                        .foregroundStyle(surface.text2)
                }
                .cyText(.body)
                .foregroundStyle(surface.text)
                if let requirement = node.photoRequirement?.trimmingCharacters(in: .whitespacesAndNewlines), !requirement.isEmpty {
                    Text(verbatim: requirement)
                        .cyText(.meta)
                        .foregroundStyle(surface.text2)
                }
                if !done, NativeR2Flags.motion2 {
                    // Motion r2 R16: the capture actions this stop accepts, in one expanding bar.
                    MotionR2CaptureMenu(actions: captureActions(task: task, node: node))
                    if model.phase == .submitting { ProgressView("nativeR2.city.punch.submitting") }
                } else if !done {
                    if node.validationMethod == 2 {
                        Button { onOpenTask(nodeID) } label: { Label("nativeR2.city.punch.photo", systemImage: "camera") }
                            .buttonStyle(.cy(.link))
                            .accessibilityIdentifier("nativeR2.city.punch.photo")
                    } else if scansInPlace {
                        Button { startScan() } label: { Label("nativeR2.city.punch.scanTask", systemImage: "qrcode.viewfinder") }
                            .buttonStyle(.cy(.link))
                            .disabled(model.phase == .submitting)
                            .accessibilityIdentifier("nativeR2.city.punch.task")
                        if model.phase == .submitting { ProgressView("nativeR2.city.punch.submitting") }
                    } else if task != .arrive {
                        Button { onOpenTask(nodeID) } label: { Label("nativeR2.city.punch.task", systemImage: "list.bullet.clipboard") }
                            .buttonStyle(.cy(.link))
                            .accessibilityIdentifier("nativeR2.city.punch.task")
                    }
                } else {
                    Button { onOpenTask(nodeID) } label: { Label("referenceTask.open", systemImage: "doc.text") }
                        .buttonStyle(.cy(.link))
                        .accessibilityIdentifier("nativeR2.city.punch.open")
                }
            }
            .padding(CYDS.Space.x4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(surface.card, in: cardShape)
        }
    }

    // MARK: scan in place (P-057)

    /// The stop page's `prepare`: the coordinator reviews the evidence (nothing is sent), then the confirm dialog
    /// submits it. A refusal shows its reason in the sheet and as an error haptic.
    private func startScan() {
        refusal = nil
        submittedHere = false
        scanning = true
    }
    private func prepareScan(_ code: String) {
        let evidence = PlayCompletionEvidence.scan(code)
        do {
            review = try model.review(nodeID: nodeID, evidence: evidence, context: model.interactionContext)
            refusal = nil
            confirmReview = true
        } catch {
            refusal = model.reviewRefusal(nodeID: nodeID, evidence: evidence) ?? PlayReviewRefusal(error: error)
        }
    }

    // MARK: actions

    /// The one white primary of the sheet (v3 §5): the states never show together, so a single button changes its
    /// label and action — 查看城市足迹卡 / 去下一站 once punched, 我已到达 / 开始 before.
    private enum PunchPrimary: Equatable {
        case footprint
        case next(Int)
        case arrive
    }

    private var punchPrimary: PunchPrimary? {
        if done {
            // MP `continueText` (index.js:6585): every station done → 查看城市足迹卡.
            if model.snapshot?.result.allDone == true, onFinish != nil { return .footprint }
            if let next = nextNodeID { return .next(next) }
            return nil
        }
        return arrival?.offer(for: nodeID) != nil ? .arrive : nil
    }

    private var bottomActions: some View {
        let offersArrival = arrival?.offer(for: nodeID) != nil
        return VStack(spacing: CYDS.Space.x2) {
            if !done { navigateButton }
            if let primary = punchPrimary { primaryButton(primary) }
            if !done {
                // S1 Visual Focal Sheet: when arrival isn't offered (e.g. scan/stop card), 扫码到达 IS the
                // solid white primary CTA; next to 我已到达 it is the secondary capsule.
                Button { if scanArrives { startScan() } else { onOpenTask(nodeID) } } label: {
                    // A stop that does not scan here opens its task page, and the button says so.
                    if scanArrives { Label("nativeR2.city.punch.scan", systemImage: "qrcode.viewfinder") }
                    else if node?.validationMethod == 2 { Label("nativeR2.city.punch.photo", systemImage: "camera") }
                    else { Label("nativeR2.city.punch.task", systemImage: "list.bullet.clipboard") }
                }
                .buttonStyle(.cy(offersArrival ? .secondary : .primary, fullWidth: true))
                .disabled(scanArrives && model.phase == .submitting)
                .accessibilityIdentifier("nativeR2.city.punch.scan")
            }
        }
        .padding(.horizontal, CYDS.Space.pageX)
        .padding(.top, CYDS.Space.x2)
        .padding(.bottom, CYDS.Space.x3)
    }

    private func primaryButton(_ primary: PunchPrimary) -> some View {
        let arriving = primary == .arrive
        let busy = arriving && arrival?.isBusy == true
        let blocked = arriving && (arrival?.phase == .unknown || arrival?.phase == .succeeded)
        return Button { performPrimary(primary) } label: { primaryLabel(primary) }
            .buttonStyle(.cy(.primary, fullWidth: true, isLoading: busy))
            .disabled(busy || blocked)
            .accessibilityIdentifier(primaryIdentifier(primary))
    }

    @ViewBuilder private func primaryLabel(_ primary: PunchPrimary) -> some View {
        switch primary {
        case .footprint:
            Label("nativeR2.city.punch.footprint", systemImage: "rosette")
        case .next:
            Label("nativeR2.city.punch.goNext", systemImage: "arrow.right")
        case .arrive:
            // MP index.wxml:1205: 开始 for a station without coordinates, else 我已到达.
            Label(LocalizedStringKey(node?.latitude == nil ? "playArrival.start" : "playArrival.action"), systemImage: "location.fill")
        }
    }

    private func primaryIdentifier(_ primary: PunchPrimary) -> String {
        switch primary {
        case .footprint: return "nativeR2.city.punch.footprint"
        case .next: return "nativeR2.city.punch.next"
        case .arrive: return "playArrival.action"
        }
    }

    private func performPrimary(_ primary: PunchPrimary) {
        switch primary {
        case .footprint:
            onFinish?()
        case .next(let id):
            onNext(id)
        case .arrive:
            guard let arrival else { return }
            let context = model.interactionContext
            Task { await arrival.arrive(nodeID: nodeID, context: context) }
        }
    }

    /// MP 导航 (index.wxml:1187, 1203): only for a station with coordinates, through the existing maps chooser.
    @ViewBuilder private var navigateButton: some View {
        if let node, node.latitude != nil, node.longitude != nil, let makeExternalMaps, let mediaScope, model.hasCurrentMediaSnapshot {
            PlatformExternalMapHost(destination: .init(name: stopName, address: node.address,
                                                       latitude: node.latitude, longitude: node.longitude),
                                    scope: mediaScope, makeModel: makeExternalMaps)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("nativeR2.city.punch.navigate")
        }
    }
}

/// The server writes its reasons in Chinese. Chinese shows them; English shows the app's own line for the same case.
enum CityOrientationServerLine {
    static func isChinese(_ locale: Locale) -> Bool { locale.language.languageCode?.identifier == "zh" }

    /// A sentence for people that fits this page. A code, a technical text and a long one are not shown.
    static let longestReason = 80
    private static func sentence(_ message: String?) -> String? {
        guard let text = PlayerSafeMessage.display(message), text.count <= longestReason else { return nil }
        return text
    }

    /// Nil leaves the line to the caller (先完成「X」 / 前路未知).
    static func lockReason(_ node: PlayNode, in snapshot: PlaySnapshot, locale: Locale) -> String? {
        guard let fromServer = snapshot.route?.lockReasons[node.id] ?? node.lockReason else { return snapshot.lockReason(node) }
        return isChinese(locale) ? sentence(fromServer) : nil
    }

    /// Nil shows the reason's own line (`playArrival.rejected.…`).
    static func rejection(_ rejection: PlayArrivalRejection, locale: Locale) -> String? {
        if isChinese(locale) { return sentence(rejection.message) }
        if case .server(let code) = rejection.reason { return BackendErrorCatalog.sentence(code: code, language: .en) }
        return nil
    }
}

/// MP station-card numbers and lede (pages/play/index.js:6566-6578; utils/play-stage-pops.js:59-88).
enum CityOrientationPlaceFacts {
    /// 00:00–23:59 is not useful opening information. `\x{81F3}` is the server's 至 ("to") separator.
    static func isAllDay(_ hours: String) -> Bool {
        hours.range(of: #"^\s*00:00\s*[-–~\x{81F3}]\s*23:59\s*$"#, options: .regularExpression) != nil
    }
    /// `9:00-18:00` → `9–18`; anything that is not a plain time range is left out.
    static func compactHours(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty, !isAllDay(raw) else { return nil }
        var hours = raw.replacingOccurrences(of: ":00", with: "")
        if let range = hours.range(of: #"\s*[-~\x{81F3}]\s*"#, options: .regularExpression) { hours.replaceSubrange(range, with: "–") }
        hours = hours.trimmingCharacters(in: .whitespacesAndNewlines)
        guard hours.range(of: #"^\d{1,2}(:\d{2})?–\d{1,2}(:\d{2})?$"#, options: .regularExpression) != nil else { return nil }
        return hours
    }
    /// 80 m a minute, at least 1, only up to an hour.
    static func walkMinutes(_ meters: Double?) -> Int? {
        guard let meters, meters.isFinite, meters > 0 else { return nil }
        let minutes = max(1, Int((meters / 80).rounded(.up)))
        return minutes <= 60 ? minutes : nil
    }
    /// The first sentence of the story; cut to 38 characters + … only when longer than 40.
    static func lede(_ story: String?) -> String? {
        guard let story, !story.isEmpty else { return nil }
        var sentence = ""
        for character in story {
            sentence.append(character)
            // Sentence ends: 。！？ (spelled as escapes) and their ASCII forms.
            if "\u{3002}\u{FF01}\u{FF1F}!?".contains(character) { break }
        }
        guard !sentence.isEmpty else { return nil }
        return sentence.count <= 40 ? sentence : String(sentence.prefix(38)) + "…"
    }
}

/// MP `previewNodeImages`: the station's photos, one after another, full width.
private struct CityOrientationStationPhotos: View {
    let sources: [String]
    let title: String
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: CYSpacing.md) {
                    ForEach(Array(sources.enumerated()), id: \.offset) { index, source in
                        PlayStationArtwork(image: PlayStationImage(source: source, tier: .station), title: title, aspectRatio: 4.0 / 3.0)
                            .accessibilityElement()
                            .accessibilityLabel(Text(verbatim: title + " ") + CYFractionSpeech.label("\(index + 1)/\(sources.count)"))
                            .accessibilityAddTraits(.isImage)
                    }
                }
                .padding()
            }
            .navigationTitle(Text(verbatim: title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("nativeR2.city.close") { dismiss() } }
            }
        }
    }
}

/// The control point whose punch sheet is open.
struct CityOrientationPunchTarget: Identifiable, Hashable {
    let id: Int
}

/// START-r11-1 (CG-ALL-11): 换个方式开局. One row per alt station (改在「X」开局), then 桌面完成 with its note.
/// The choice rides on the run's first `/api/play/arrive` (`startMode` / `altStationId`).
/// MP pages/play/utils/run-start-mode.js:28-31, :67-79; play-help.wxml:70.
@MainActor struct CityOrientationStartModeDialogs: ViewModifier {
    let arrival: PlayArrivalService?
    let model: PlayExperienceCoordinator
    let nodeID: Int
    @Binding var startModesShown: Bool
    @Binding var deskConfirmShown: Bool
    @Environment(\.locale) private var locale

    private var stations: [PlayAltStation] { arrival?.startChoices(for: nodeID) ?? [] }

    func body(content: Content) -> some View {
        content
            .confirmationDialog(Text("playStart.modes.action"), isPresented: $startModesShown, titleVisibility: .visible) {
                startButtons
            }
            .cyRevolutConfirmModal(
                isPresented: $deskConfirmShown,
                title: appLocalized("playStart.modes.desk", locale: locale),
                message: appLocalized("playStart.modes.deskNote", locale: locale),
                primaryTitle: appLocalized("playStart.modes.deskStart", locale: locale),
                secondaryTitle: appLocalized("playStart.modes.deskCancel", locale: locale),
                onPrimary: {
                    deskConfirmShown = false
                    start(try? PlayRunStartRequest(mode: .desk))
                },
                onSecondary: {
                    deskConfirmShown = false
                }
            )
    }

    @ViewBuilder private var startButtons: some View {
        ForEach(stations) { station in
            Button {
                start(try? PlayRunStartRequest(mode: .alt, altStationID: station.id, offered: stations))
            } label: {
                Text("playStart.modes.alt \(station.name ?? "")")
            }
        }
        Button("playStart.modes.desk") { deskConfirmShown = true }
            .accessibilityIdentifier("nativeR2.city.punch.desk")
        Button("playx.cancel", role: .cancel) {}
    }

    private func start(_ request: PlayRunStartRequest?) {
        guard let arrival, let request else { return }
        let context = model.interactionContext
        Task { await arrival.arrive(nodeID: nodeID, context: context, start: request) }
    }
}
