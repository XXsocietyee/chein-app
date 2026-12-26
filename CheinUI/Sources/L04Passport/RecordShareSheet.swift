import SwiftUI
import MapKit
import CheinDesign
import CheinRoute

// ui-1 walk-share — design/ui1-1222 `ui1-play/index.html` phone B1 「分享这次漫游」.
// A system sheet over the 本次漫游 record: a flat dark MapKit map (whole walk dotted grey, the shared part white),
// 藏起出发和结束的一段 (10–40 %, default 10), 谁能看 (有链接的人 · 只有我; no 朋友, owner review on #700), one note line, one primary button, and
// 停止分享我的全部足迹 (system confirmation first). Close sits at the leading edge.
// Rules (trim before upload, places in a trimmed end lose their coordinates, 只有我 never makes a link, a failed revoke
// is retried before the next link) live in Core (`RoamWalkShareTrim`, `RoamWalkShareFlow`); the App maps them into the
// `RecordShareData` provider below. This file only shows them.

// MARK: - Values (lane types; no Core types in CheinUI)

public struct RecordSharePoint: Hashable, Sendable {
    public let lat: Double
    public let lng: Double
    public init(lat: Double, lng: Double) { self.lat = lat; self.lng = lng }
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: lat, longitude: lng) }
}

public struct RecordSharePlace: Hashable, Sendable {
    public let name: String
    public let point: RecordSharePoint
    public init(name: String, point: RecordSharePoint) { self.name = name; self.point = point }
}

/// 有链接的人 / 只有我. No 朋友: the server takes no audience and the app cannot limit a link to Moments.
public enum RecordShareAudience: String, CaseIterable, Sendable {
    case withLink, onlyMe
    public var makesLink: Bool { self != .onlyMe }
}

/// Why only 存成图片 is offered.
public enum RecordShareImageOnly: Sendable, Equatable {
    case signedOut, noSession, trackExpired
    /// This build may not make share links at all (no snapshot publisher): the sheet speaks of no link.
    case linkClosed

    /// What the sheet is told: without a publisher no other reason counts, since none of them would bring a link.
    public static func offered(linkOpen: Bool, reason: RecordShareImageOnly?) -> RecordShareImageOnly? {
        linkOpen ? reason : .linkClosed
    }
}

/// One walk as the sheet needs it. `imageOnly` non-nil: no link can be made.
public struct RecordShareWalk: Sendable {
    public let route: [RecordSharePoint]
    public let places: [RecordSharePlace]
    public let imageOnly: RecordShareImageOnly?
    public init(route: [RecordSharePoint], places: [RecordSharePlace], imageOnly: RecordShareImageOnly?) {
        self.route = route; self.places = places; self.imageOnly = imageOnly
    }
}

/// What the phone would upload for a trim value: the kept line and which places keep their coordinates.
public struct RecordShareKept: Sendable, Equatable {
    public let route: [RecordSharePoint]
    public let placeIndices: Set<Int>
    public init(route: [RecordSharePoint], placeIndices: Set<Int>) { self.route = route; self.placeIndices = placeIndices }
}

public enum RecordShareOutcome: Sendable, Equatable {
    case link(URL)
    case imageOnly
    /// An earlier 停止分享 did not go through and still fails: no new link.
    case revokeStillPending
    case failed
}

/// Live side: `App/CheinDataL04PassportLive.swift` (Core `RoamShareSnapshotPublisher`, `RoamPlayerExtrasService`).
@MainActor public protocol RecordShareData: AnyObject {
    func recordShareWalk(_ runID: String) async -> RecordShareWalk?
    func recordShareKept(_ runID: String, percent: Int) -> RecordShareKept
    func recordShareLink(_ runID: String, percent: Int, audience: RecordShareAudience) async -> RecordShareOutcome
    func recordShareStopAll() async -> Bool
}

// MARK: - Copy

enum RecordShareText {
    static func c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }
    static let title = c("分享这次漫游", "Share this roam")
    static let trim = c("隐藏起点和终点路段", "Hide the start and the end")
    static func each(_ percent: Int) -> CheinCopy { c("各 \(percent)%", "\(percent)% each") }
    static let audience = c("可见范围", "Who can see it")
    static let withLink = c("获得链接的人", "Anyone with the link")
    static let onlyMe = c("仅自己", "Only me")
    static let noteWithLink = c("获得链接的人可查看这段路线、距离和途经地点。", "Anyone with the link can see this part of the route, the distance and the places on it.")
    static let noteOnlyMe = c("不生成链接，仅可存成图片。", "No link. You can only save a picture.")
    static let pictureOnly = c("仅可存成图片。", "You can only save a picture.")
    static let shareLink = c("分享链接", "Share link")
    static let saveImage = c("存成图片", "Save as picture")
    static let sendLink = c("发送链接", "Send link")
    static let linkReady = c("链接已生成。", "The link is ready.")
    static let stopAll = c("停止分享我的全部足迹", "Stop sharing all my footprints")
    static let stopTitle = c("停止分享全部足迹？", "Stop sharing all footprints?")
    static let stopMessage = c("你发出的所有足迹链接都会失效，再次打开时显示「这条足迹已不再公开」。", "Every footprint link you sent stops working. People who open one see \u{201C}This footprint is no longer public\u{201D}.")
    static let stopConfirm = c("停止分享", "Stop sharing")
    static let stopped = c("已停止分享全部足迹。", "Stopped sharing all footprints.")
    static let stopFailed = c("停止分享失败，下次分享前会自动重试。", "Couldn't stop sharing. We'll retry before your next share.")
    static let cancel = c("取消", "Cancel")
    static let close = c("关闭", "Close")
    static let signedOut = c("登录后可分享链接。", "Sign in to share a link.")
    static let noSession = c("本次漫游未保存到账号，仅可存成图片。", "This roam isn't saved to your account. You can only save a picture.")
    static let expired = c("轨迹已过期，仅可存成图片。", "This track has expired. You can only save a picture.")
    static let revokePending = c("旧链接尚未停用，暂不能生成新链接。", "Old links aren't stopped yet, so no new link can be made.")
    static let failed = c("链接生成失败，请重试。", "Couldn't create the link. Try again.")
    static let retry = c("重试", "Retry")
    static let map = c("路线地图，隐藏的部分不会上传", "Route map. The hidden parts are not uploaded")

    static func label(_ audience: RecordShareAudience) -> CheinCopy {
        switch audience { case .withLink: withLink; case .onlyMe: onlyMe }
    }
    static func note(_ audience: RecordShareAudience) -> CheinCopy {
        switch audience { case .withLink: noteWithLink; case .onlyMe: noteOnlyMe }
    }
    static func button(_ audience: RecordShareAudience) -> CheinCopy {
        switch audience { case .withLink: shareLink; case .onlyMe: saveImage }
    }
    static func reason(_ imageOnly: RecordShareImageOnly) -> CheinCopy {
        switch imageOnly { case .signedOut: signedOut; case .noSession: noSession; case .trackExpired: expired; case .linkClosed: pictureOnly }
    }
}

// MARK: - Palette (design B1; neutral greys, red only for errors). For U10: see PR "For U10".

enum RecordShareInk {
    private static func grey(_ v: Double) -> Color { Color(white: v / 255) }
    /// `.sht` #161618 (neutral grey #161616 here; CheinDesign has no neutral sheet token yet)
    static let sheet = grey(22)
    /// `.mp` well #0C0C0C
    static let mapWell = grey(12)
    /// `.pA` dotted full route #7C7C80 (≈ #7D7D7D)
    static let route = grey(125)
    /// `.trk:before` track #3A3A3C (≈ #3A3A3A) and `.seg` well #232326 (≈ #232323)
    static let track = grey(58)
    static let segment = grey(35)
    /// `.nt` #98989D and `.tbtn` #8E8E93: the system greys of the dark scheme
    static let note = Color.secondary
    static let quiet = Color.gray
    /// Errors only: system red (#FF453A in dark)
    static let error = CheinColor.destructive
}

enum RecordShareMetric {
    static let side: CGFloat = 16
    static let mapHeight: CGFloat = 300
    static let mapLine: CGFloat = 4.5
    static let blockTop: CGFloat = 14
    static let noteSide: CGFloat = 18
    static let buttonHeight: CGFloat = 52
}

// MARK: - Model (the walk is read once when the sheet opens; each trim step is computed once, then reused)

@MainActor final class RecordShareModel: ObservableObject {
    @Published private(set) var walk: RecordShareWalk?
    @Published private(set) var loaded = false
    private var data: RecordShareData?
    private var runID = ""
    /// Not published: filling it while the body is built triggers no new render. The slider only picks a value.
    private var keptByStep: [Int: RecordShareKept] = [:]

    func load(_ data: RecordShareData?, runID: String) async {
        self.data = data
        self.runID = runID
        keptByStep = [:]
        walk = await data?.recordShareWalk(runID)
        loaded = true
    }

    func kept(_ percent: Int) -> RecordShareKept? {
        guard let walk, walk.route.count >= 2, let data else { return nil }
        if let hit = keptByStep[percent] { return hit }
        let value = data.recordShareKept(runID, percent: percent)
        keptByStep[percent] = value
        return value
    }
}

// MARK: - Presenting

extension View {
    /// Presents the share sheet for `runID`. `onSaveImage` runs after the sheet is gone (one sheet at a time).
    public func recordShareSheet(isPresented: Binding<Bool>, runID: String, onSaveImage: @escaping () -> Void) -> some View {
        modifier(RecordSharePresenter(isPresented: isPresented, runID: runID, onSaveImage: onSaveImage))
    }
}

private struct RecordSharePresenter: ViewModifier {
    @Binding var isPresented: Bool
    let runID: String
    let onSaveImage: () -> Void
    @State private var saveAfter = false

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: {
            if saveAfter { saveAfter = false; onSaveImage() }
        }) {
            CheinNavigationRoot {
                RecordShareSheet(runID: runID) { saveAfter = true; isPresented = false }
            }
            .cheinOwnsNavigation()
        }
    }
}

// MARK: - Sheet

@MainActor public struct RecordShareSheet: View {
    let runID: String
    let onSaveImage: () -> Void

    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var thumb

    @StateObject private var model = RecordShareModel()
    private var walk: RecordShareWalk? { model.walk }
    private var loaded: Bool { model.loaded }
    @State private var percent: Double = 10
    @State private var audience: RecordShareAudience = .withLink
    @State private var busy = false
    @State private var link: URL?
    @State private var problem: CheinCopy?
    @State private var confirmStop = false
    @State private var stopNote: CheinCopy?
    @State private var succeeded = 0
    @State private var failedTick = 0

    public init(runID: String, onSaveImage: @escaping () -> Void) {
        self.runID = runID
        self.onSaveImage = onSaveImage
    }

    private var data: RecordShareData? {
        if let live = l04Live(RecordShareData.self) { return live }
        #if DEBUG
        return CheinData.samplesAllowed ? RecordShareSample.shared : nil
        #else
        return nil
        #endif
    }

    private var step: Int { Int(percent.rounded()) }
    private var imageOnly: RecordShareImageOnly? {
        guard loaded else { return nil }
        guard let walk else { return .trackExpired }
        return walk.imageOnly
    }
    /// The link is offered only once the walk was read and nothing speaks against it.
    private var offersLink: Bool { loaded && imageOnly == nil }
    private var linkClosed: Bool { imageOnly == .linkClosed }
    private var effectiveAudience: RecordShareAudience { offersLink ? audience : .onlyMe }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                map
                // `.ws-h` (zzzzz-ui1-walk-share.js): the title stands below the map, not in the bar above it.
                Text(RecordShareText.title.text(lang))
                    .font(.chein(.body, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, RecordShareMetric.side)
                    .padding(.top, 20)
                    .padding(.bottom, 6)
                    .accessibilityAddTraits(.isHeader)
                // The hidden ends belong to the link; the picture has its own rule.
                if loaded && !linkClosed { trim }
                if offersLink { audiencePicker }
                note
                primary
                if imageOnly != .signedOut { stopButton }
            }
            .padding(.bottom, RecordShareMetric.side)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(RecordShareInk.sheet.ignoresSafeArea())
        .foregroundStyle(Color.white)
        .tint(Color.white)
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        #endif
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { dismiss() } label: {
                    Label(RecordShareText.close.text(lang), systemImage: "xmark").labelStyle(.iconOnly)
                }
                .accessibilityLabel(RecordShareText.close.text(lang))
            }
        }
        .environment(\.colorScheme, .dark)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(RecordShareInk.sheet)
        .alert(RecordShareText.stopTitle.text(lang), isPresented: $confirmStop) {
            Button(RecordShareText.stopConfirm.text(lang), role: .destructive) { Task { await stopAll() } }
            Button(RecordShareText.cancel.text(lang), role: .cancel) {}
        } message: {
            Text(RecordShareText.stopMessage.text(lang))
        }
        .cheinHaptic(.selection, trigger: step)
        .cheinHaptic(.selection, trigger: audience)
        .cheinHaptic(.success, trigger: succeeded)
        .cheinHaptic(.error, trigger: failedTick)
        .task(id: runID) {
            await model.load(data, runID: runID)
        }
        .onChange(of: step) { _, _ in link = nil; problem = nil }
        .onChange(of: audience) { _, _ in link = nil; problem = nil }
    }

    // MARK: Map (flat, dark; whole walk dotted grey, the shared part white; places that keep coordinates)

    @ViewBuilder private var map: some View {
        let route = walk?.route ?? []
        let kept = linkClosed ? RecordShareKept(route: route, placeIndices: Set((walk?.places ?? []).indices)) : model.kept(step)
        let shownPlaces = (walk?.places ?? []).enumerated().filter { kept?.placeIndices.contains($0.offset) == true }.map { $0.element }
        ZStack {
            RecordShareInk.mapWell
            if route.count >= 2 {
                Map(initialPosition: .rect(Self.rect(route)), interactionModes: []) {
                    MapPolyline(coordinates: route.map(\.coordinate))
                        .stroke(RecordShareInk.route, style: StrokeStyle(lineWidth: RecordShareMetric.mapLine * 0.7, lineCap: .round, dash: [1, 7]))
                    if let kept, kept.route.count >= 2 {
                        MapPolyline(coordinates: kept.route.map(\.coordinate))
                            .stroke(Color.white, style: StrokeStyle(lineWidth: RecordShareMetric.mapLine, lineCap: .round, lineJoin: .round))
                    }
                    ForEach(shownPlaces, id: \.self) { place in
                        Annotation(place.name, coordinate: place.point.coordinate, anchor: .center) {
                            Circle().fill(Color.black).frame(width: 10, height: 10)
                                .overlay(Circle().stroke(Color.white, lineWidth: 3))
                        }
                        .annotationTitles(.hidden)
                    }
                }
                .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
                .mapControlVisibility(.hidden)
                .allowsHitTesting(false)
            }
        }
        .frame(height: RecordShareMetric.mapHeight)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel((linkClosed ? L04RecordCopy.routeMap : RecordShareText.map).text(lang))
        .accessibilityHidden(route.count < 2)
    }

    static func rect(_ route: [RecordSharePoint]) -> MKMapRect {
        let points = route.map { MKMapPoint($0.coordinate) }
        var rect = MKMapRect.null
        for p in points { rect = rect.union(MKMapRect(origin: p, size: MKMapSize(width: 0, height: 0))) }
        let padW = max(rect.size.width * 0.15, 200), padH = max(rect.size.height * 0.15, 200)
        return rect.insetBy(dx: -padW, dy: -padH)
    }

    // MARK: 藏起出发和结束的一段

    private var trim: some View {
        VStack(alignment: .leading, spacing: 2) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { trimLabel; Spacer(minLength: 8); trimValue }
                VStack(alignment: .leading, spacing: 2) { trimLabel; trimValue }
            }
            Slider(value: $percent, in: 10...40, step: 1) {
                Text(RecordShareText.trim.text(lang))
            }
            // While the link is made its hidden share is fixed: the link must match what the map shows.
            .disabled(imageOnly != nil || busy)
            .frame(minHeight: 44)
            .accessibilityValue(RecordShareText.each(step).text(lang))
        }
        .padding(.horizontal, RecordShareMetric.side)
        .padding(.top, RecordShareMetric.blockTop)
    }
    private var trimLabel: some View { Text(RecordShareText.trim.text(lang)).font(.chein(.subhead)) }
    private var trimValue: some View {
        Text(RecordShareText.each(step).text(lang))
            .font(.chein(.subhead, weight: .semibold))
            .monospacedDigit()
            .accessibilityHidden(true)
    }

    // MARK: 谁能看

    /// `.seg`: two equal buttons on a #232326 well, the chosen one white with black text (design B1). Buttons, so
    /// VoiceOver reads each with its selected state; at accessibility sizes they stack.
    private var audiencePicker: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 3)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            ForEach(RecordShareAudience.allCases, id: \.self) { item in
                let on = item == audience
                Button {
                    if reduceMotion { audience = item } else { withAnimation(.easeOut(duration: 0.25)) { audience = item } }
                } label: {
                    Text(RecordShareText.label(item).text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .l04Wrap(.center)
                        .foregroundStyle(on ? Color.black : RecordShareInk.note)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .padding(.vertical, 3)
                        .background {
                            if on {
                                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white)
                                    .matchedGeometryEffect(id: "thumb", in: thumb)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(RecordShareInk.segment))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(RecordShareText.audience.text(lang))
        .disabled(busy)
        .padding(.horizontal, RecordShareMetric.side)
        .padding(.top, RecordShareMetric.blockTop)
    }

    // MARK: Note · primary · stop

    private var note: some View {
        let isError = problem != nil
        let copy: CheinCopy = problem ?? stopNote ?? (link != nil ? RecordShareText.linkReady
            : imageOnly.map(RecordShareText.reason) ?? RecordShareText.note(effectiveAudience))
        return Text(copy.text(lang))
            .font(.chein(.footnote))
            .foregroundStyle(isError ? RecordShareInk.error : RecordShareInk.note)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, RecordShareMetric.noteSide)
            .padding(.top, 8)
            .accessibilityAddTraits(.updatesFrequently)
    }

    @ViewBuilder private var primary: some View {
        Group {
            if let link {
                ShareLink(item: link) { primaryLabel(RecordShareText.sendLink) }
            } else {
                Button { Task { await go() } } label: {
                    primaryLabel(problem != nil ? RecordShareText.retry : RecordShareText.button(effectiveAudience))
                }
                .disabled(busy || !loaded)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, RecordShareMetric.side)
        .padding(.top, RecordShareMetric.blockTop)
    }

    private func primaryLabel(_ copy: CheinCopy) -> some View {
        HStack(spacing: 6) {
            if busy { ProgressView().tint(Color.black) }
            Text(copy.text(lang))
                .font(.chein(.body, weight: .semibold))
                .l04Wrap(.center)
        }
        .padding(.horizontal, RecordShareMetric.side)
        .foregroundStyle(Color.black)
        .frame(maxWidth: .infinity, minHeight: RecordShareMetric.buttonHeight)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.white))
        .contentShape(Capsule())
    }

    private var stopButton: some View {
        Button { confirmStop = true } label: {
            Text(RecordShareText.stopAll.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(RecordShareInk.quiet)
                .frame(maxWidth: .infinity, minHeight: 44)
                .multilineTextAlignment(.center)
        }
        .buttonStyle(.plain)
        .disabled(busy)
        .padding(.horizontal, RecordShareMetric.side)
        .padding(.top, 4)
    }

    // MARK: Actions (one submit at a time)

    private func go() async {
        guard !busy else { return }
        guard effectiveAudience.makesLink, let data else { onSaveImage(); return }
        busy = true; problem = nil; stopNote = nil
        defer { busy = false }
        switch await data.recordShareLink(runID, percent: step, audience: effectiveAudience) {
        case .link(let url): link = url; succeeded += 1
        case .imageOnly: onSaveImage()
        case .revokeStillPending: problem = RecordShareText.revokePending; failedTick += 1
        case .failed: problem = RecordShareText.failed; failedTick += 1
        }
    }

    private func stopAll() async {
        guard !busy, let data else { return }
        busy = true; problem = nil
        defer { busy = false }
        let ok = await data.recordShareStopAll()
        link = nil
        stopNote = ok ? RecordShareText.stopped : RecordShareText.stopFailed
        if ok { succeeded += 1 } else { failedTick += 1 }
    }
}

// MARK: - Samples (Debug only: previews, CheinHost, tests)

#if DEBUG
@MainActor final class RecordShareSample: RecordShareData {
    static let shared = RecordShareSample()
    var imageOnly: RecordShareImageOnly?
    var outcome: RecordShareOutcome = .link(URL(string: "https://example.invalid/s")!)
    /// A walk in Xuhui, Shanghai (sample geometry only).
    static let route: [RecordSharePoint] = [
        .init(lat: 31.2125, lng: 121.4520), .init(lat: 31.2118, lng: 121.4490), .init(lat: 31.2110, lng: 121.4460),
        .init(lat: 31.2090, lng: 121.4455), .init(lat: 31.2065, lng: 121.4452), .init(lat: 31.2060, lng: 121.4480),
        .init(lat: 31.2055, lng: 121.4510),
    ]
    static let places: [RecordSharePlace] = [
        .init(name: "永嘉路红砖街角", point: route[0]), .init(name: "嘉澜庭", point: route[3]), .init(name: "步高里牌楼", point: route[6]),
    ]
    func recordShareWalk(_ runID: String) async -> RecordShareWalk? {
        RecordShareWalk(route: Self.route, places: Self.places, imageOnly: imageOnly)
    }
    /// Sample only: drops whole points by share of the point count. The live provider uses Core's length-based trim.
    func recordShareKept(_ runID: String, percent: Int) -> RecordShareKept {
        let n = Self.route.count, cut = Int((Double(n - 1) * Double(percent) / 100).rounded(.up))
        let kept = Array(Self.route[min(cut, n - 2)...max(n - 1 - cut, min(cut, n - 2) + 1)])
        let indices = Set(Self.places.indices.filter { kept.contains(Self.places[$0].point) })
        return RecordShareKept(route: kept, placeIndices: indices)
    }
    func recordShareLink(_ runID: String, percent: Int, audience: RecordShareAudience) async -> RecordShareOutcome {
        audience.makesLink ? outcome : .imageOnly
    }
    func recordShareStopAll() async -> Bool { true }
}

#Preview("分享这次漫游") {
    Color.black.sheet(isPresented: .constant(true)) {
        CheinNavigationRoot { RecordShareSheet(runID: "s1", onSaveImage: {}) }.cheinOwnsNavigation()
    }
}
#endif
