import SwiftUI
import MapKit
import CheinDesign
import CheinRoute

// MARK: - roam-record live data (std-roam-1223)

/// One lit place of a walk. `poiID` only when the record names the node (then the row opens poi-detail).
public struct L04LiveRecordPlace: Sendable, Equatable {
    public let name: String
    public let poiID: String?
    public init(name: String, poiID: String?) {
        self.name = name
        self.poiID = poiID
    }
}

/// One finished walk as the record page shows it. A value the read did not send is nil and its figure shows 「—」;
/// nothing is invented.
public struct L04LiveRecord: Sendable, Equatable {
    /// The id the page was opened with (`server:<sessionId>` or a device timestamp).
    public let id: String
    /// The device record behind this walk (its ms timestamp as text), nil when this phone has none: 分享这次漫游 needs it.
    public let shareRunID: String?
    public let zone: String?
    public let startedAtMs: Int64
    public let kilometers: Double?
    public let seconds: Int?
    public let explorePct: Int?
    public let shops: Int?
    public let arrived: Int?
    public let stamps: Int?
    public let places: [L04LiveRecordPlace]
    public let medals: [String]
    public let track: [RecordSharePoint]
    /// The settled counts kept with the walk (新地点 / 新地块) when it has no place list.
    public let newPlaces: Int?
    public let newTiles: Int?
    /// False when `startedAtMs` is the finish: the server sent no start, so no 出发 time is shown.
    public let startKnown: Bool

    public init(id: String, shareRunID: String?, zone: String?, startedAtMs: Int64, kilometers: Double?, seconds: Int?,
                explorePct: Int?, shops: Int?, arrived: Int?, stamps: Int?, places: [L04LiveRecordPlace], medals: [String],
                track: [RecordSharePoint], newPlaces: Int? = nil, newTiles: Int? = nil,
                startKnown: Bool = true) {
        self.id = id
        self.shareRunID = shareRunID
        self.zone = zone
        self.startedAtMs = startedAtMs
        self.kilometers = kilometers
        self.seconds = seconds
        self.explorePct = explorePct
        self.shops = shops
        self.arrived = arrived
        self.stamps = stamps
        self.places = places
        self.medals = medals.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        self.track = track
        self.newPlaces = newPlaces
        self.newTiles = newTiles
        self.startKnown = startKnown
    }

    /// Lit places and rewards are kept only by the phone that walked. Without its record they are not known, so the page
    /// says nothing about them (没有点亮新地点 would be a claim).
    var knowsPlaces: Bool { shareRunID != nil || !places.isEmpty }
    var knowsRewards: Bool { shareRunID != nil || !medals.isEmpty }
}

public enum L04RecordRead: Sendable, Equatable {
    case loaded(L04LiveRecord)
    case notFound
    case signedOut
    case failed
}

/// Live data for `roam-record`. The app registers it (App/CheinDataL04PassportLive.swift): the server record
/// (`api/roam/passport/record`) for `server:<id>`, this phone's walk history for a timestamp.
@MainActor public protocol L04RecordData: AnyObject {
    func l04Record(id: String) async -> L04RecordRead
    /// 存成图片 in 分享这次漫游: the app's picture sheet for this phone's walk (`RoamSessionShareSheet`, the same card the
    /// old record screen saved; its message comes only after Photos answered). nil: no picture, so no 分享 at all.
    func l04RecordPicture(runID: String) -> AnyView?
}

extension L04RecordData {
    public func l04RecordPicture(runID: String) -> AnyView? { nil }
}

@MainActor public final class L04RecordLive: L04RecordData {
    private let read: @MainActor (String) async -> L04RecordRead
    private let picture: (@MainActor (String) -> AnyView)?
    public init(read: @escaping @MainActor (String) async -> L04RecordRead, picture: (@MainActor (String) -> AnyView)? = nil) {
        self.read = read
        self.picture = picture
    }
    public func l04Record(id: String) async -> L04RecordRead {
        guard L04RecordWire.isRecordID(id) else { return .notFound }
        return await read(id)
    }
    public func l04RecordPicture(runID: String) -> AnyView? {
        guard let picture, let ts = Int64(runID), ts > 0 else { return nil }
        return picture(runID)
    }
}

enum L04RecordWire {
    @MainActor static var data: L04RecordData? { l04Live(L04RecordData.self) }

    /// `server:<digits>` or a positive device timestamp; anything else names no walk.
    static func isRecordID(_ raw: String) -> Bool {
        if raw.hasPrefix("server:") {
            let rest = raw.dropFirst("server:".count)
            return !rest.isEmpty && rest.allSatisfy(\.isASCII) && rest.allSatisfy(\.isNumber)
        }
        guard let ts = Int64(raw) else { return false }
        return ts > 0
    }

    /// The record page's 用时: h:mm.
    static func clock(_ seconds: Int?) -> String {
        guard let seconds, seconds >= 0 else { return "—" }
        return "\(seconds / 3600):" + String(format: "%02d", seconds % 3600 / 60)
    }

    static func kilometers(_ value: Double?) -> String {
        guard let value, value.isFinite, value >= 0 else { return "—" }
        return String(format: "%.1f", value)
    }

    static func count(_ value: Int?) -> String { value.map { String(max(0, $0)) } ?? "—" }

    /// 点亮的地点 of a walk without a place list: the settled counts the finish recap showed (`RoamRecordLitSummary`),
    /// else 这次没有点亮新地点.
    static func litLine(places: Int?, tiles: Int?) -> CheinCopy {
        let places = max(0, places ?? 0), tiles = max(0, tiles ?? 0)
        var parts: [CheinCopy] = []
        if places > 0 {
            parts.append(CheinCopy(zh: "\(places) 个新地点", en: places == 1 ? "1 new place" : "\(places) new places"))
        }
        if tiles > 0 {
            parts.append(CheinCopy(zh: "\(tiles) 个新地块", en: tiles == 1 ? "1 new tile" : "\(tiles) new tiles"))
        }
        guard !parts.isEmpty else { return L04Copy.noNewPlaces }
        let zh = parts.map(\.zh).joined(separator: "、")
        let en = parts.map(\.en).joined(separator: " and ")
        return CheinCopy(zh: "这次点亮了 \(zh)", en: "Lit \(en) this time")
    }

    /// Date and start in the phone's zone (`CheinZone` rule 1, as 漫游记录 groups the walk).
    /// Without a start only the day shows; without any time there is no line.
    static func setOut(_ ms: Int64, startKnown: Bool = true, zone: TimeZone = CheinZone.player) -> CheinCopy? {
        guard ms > 0 else { return nil }
        let parts = CheinZone.calendar(zone).dateComponents([.year, .month, .day, .hour, .minute], from: Date(timeIntervalSince1970: Double(ms) / 1000))
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let year = parts.year ?? 0, month = parts.month ?? 1, day = parts.day ?? 1
        let date = CheinCopy(zh: "\(year)年\(month)月\(day)日", en: "\(months[max(0, min(11, month - 1))]) \(day), \(year)")
        guard startKnown else { return date }
        return L04Copy.setOut(date, String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0))
    }
}

// MARK: - Page

/// roam-record with the real walk: the R4 page of the approved HTML (moment title, map card, 3 × 2 figures,
/// 点亮的地点, 解锁奖励, 分享这次漫游). The map draws the recorded track; 回放 is not offered: L03Replay draws only the
/// prototype line, not real points. 分享这次漫游 shows only when 存成图片 can save the real card (`l04RecordPicture`).
struct RecordLivePage: View {
    let data: L04RecordData
    let recordID: String?
    @Environment(\.cheinLang) private var lang
    @EnvironmentObject private var session: L04Session
    @State private var read: L04RecordRead?
    @State private var attempt = 0
    @State private var showWalkShare = false
    @State private var showPicture = false

    private var record: L04LiveRecord? {
        if case .loaded(let value)? = read { return value }
        return nil
    }

    /// 分享这次漫游 needs this phone's walk and the app's picture sheet (存成图片 must save the real card).
    private var shareRunID: String? {
        guard let id = record?.shareRunID, data.l04RecordPicture(runID: id) != nil else { return nil }
        return id
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                L04Header(title: L04Copy.thisRoam, showsShare: shareRunID != nil, onShare: { showWalkShare = true })
                VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                    content
                }
                .padding(.top, CheinSpace.side)
            }
            .padding(.bottom, CheinSpace.sectionTop)
        }
        .l04Fill(CheinColor.ground)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if shareRunID != nil {
                CheinButton(RecordShareText.title.text(lang)) { showWalkShare = true }
                    .padding(.horizontal, CheinPaperMetric.side)
                    .padding(.top, 14)
                    .padding(.bottom, 10)
                    .cheinBottomFade(overlapping: 14)
            }
        }
        // 存成图片 (only-me, signed out, not on the account, expired): the share sheet closes first, then the picture
        // sheet opens with the real card; its 保存 asks Photos and only then says 已保存 or 保存失败.
        .recordShareSheet(isPresented: $showWalkShare, runID: shareRunID ?? "", onSaveImage: { showPicture = shareRunID != nil })
        .cheinSheet(isPresented: $showPicture, kind: .tall) {
            if let id = shareRunID, let picture = data.l04RecordPicture(runID: id) { picture }
        }
        .task(id: attempt) { await load() }
    }

    private func load() async {
        guard let recordID else { return }
        let result = await data.l04Record(id: recordID)
        guard !Task.isCancelled else { return }
        // Read again on the way back from a place: a lost connection keeps the walk that is already shown.
        if case .failed = result, record != nil { return }
        read = result
    }

    @ViewBuilder private var content: some View {
        if recordID == nil {
            L04StateBox(symbol: "info.circle", title: L04Copy.missingRoam, actionTitle: L04Copy.backToHistory, style: .halo) {
                session.pop()
            }
        } else {
            switch read {
            case nil:
                L04RecordLoading()
            case .notFound?:
                L04StateBox(symbol: "info.circle", title: L04Copy.missingRoam, actionTitle: L04Copy.backToHistory, style: .halo) {
                    session.pop()
                }
            case .signedOut?:
                L04StateBox(symbol: "person", title: L04RecordCopy.signIn, actionTitle: L04RecordCopy.signInAction, style: .halo) {
                    session.open(CheinLink.to("login"))
                }
            case .failed?:
                L04StateBox(symbol: "exclamationmark.triangle", title: L04Copy.cannotOpenRoam, detail: L04Copy.networkAgain, actionTitle: L04Copy.retry, style: .plain) {
                    read = nil
                    attempt += 1
                }
            case .loaded(let value)?:
                recordBody(value)
            }
        }
    }

    private func recordBody(_ record: L04LiveRecord) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            L04Moment(title: record.zone.flatMap { $0.isEmpty ? nil : $0 } ?? L04Copy.cityRoam.text(lang),
                      kicker: L04RecordWire.setOut(record.startedAtMs, startKnown: record.startKnown)?.text(lang))
            Group {
                if record.track.count >= 2 { map(record) } else { noMap(record) }
            }
            .padding(.top, 18)
            CheinPaperStats([
                CheinPaperStat(L04Copy.distanceShort.text(lang), value: L04RecordWire.kilometers(record.kilometers), unit: record.kilometers == nil ? nil : "km"),
                CheinPaperStat(L04Copy.timeTaken.text(lang), value: L04RecordWire.clock(record.seconds)),
                CheinPaperStat(L04Copy.explored.text(lang), value: record.explorePct.map { "\(max(0, $0))%" } ?? "—"),
                CheinPaperStat(L04Copy.shopsShort.text(lang), value: L04RecordWire.count(record.shops)),
                CheinPaperStat(L04Copy.arrivedShort.text(lang), value: L04RecordWire.count(record.arrived)),
                CheinPaperStat(L04Copy.sealsShort.text(lang), value: L04RecordWire.count(record.stamps))
            ], size: 30, columns: 3)
            .padding(.top, 24)
            if record.knowsPlaces {
                CheinPaperGroupTitle(L04Copy.placesLit.text(lang))
                if record.places.isEmpty {
                    L04SealNote(text: L04RecordWire.litLine(places: record.newPlaces, tiles: record.newTiles).text(lang))
                } else {
                    L04SealList {
                        ForEach(Array(record.places.enumerated()), id: \.offset) { index, place in
                            placeRow(place, divider: index > 0)
                        }
                    }
                }
            }
            if record.knowsRewards {
                CheinPaperGroupTitle(L04Copy.rewardsUnlocked.text(lang))
                if record.medals.isEmpty {
                    L04SealNote(text: L04Copy.noNewRewards.text(lang))
                } else {
                    L04SealList {
                        ForEach(Array(record.medals.enumerated()), id: \.offset) { index, medal in
                            L04SealRow(lead: .seal("行", .gold), title: medal, sub: L04Copy.achievement.text(lang), divider: index > 0) {
                                session.open(CheinLink.to("p3-badge-wall"))
                            }
                        }
                    }
                }
            }
        }
    }

    private func placeRow(_ place: L04LiveRecordPlace, divider: Bool) -> L04SealRow {
        let glyph = String(place.name.prefix(1))
        if let poi = place.poiID {
            return L04SealRow(lead: .seal(glyph, .on), title: place.name, sub: L04Copy.litSuffix.text(lang), divider: divider) {
                session.open(CheinLink.to("poi-detail"), params: ["id": poi])
            }
        }
        return L04SealRow(lead: .seal(glyph, .on), title: place.name, sub: L04Copy.litSuffix.text(lang), divider: divider)
    }

    /// `.r4-map`: the 220 pt card (20 pt corners) with the walked line.
    private func map(_ record: L04LiveRecord) -> some View {
        Map(initialPosition: .rect(RecordShareMapRect.rect(record.track)), interactionModes: []) {
            MapPolyline(coordinates: record.track.map(\.coordinate))
                .stroke(CheinPaper.ink, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .mapControlVisibility(.hidden)
        .allowsHitTesting(false)
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .clipShape(RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L04RecordCopy.routeMap.text(lang)))
        .padding(.horizontal, CheinPaperMetric.side)
    }

    /// `.r4-nomap`: no continuous track — the route glyph and one line.
    /// A walk kept by the platform alone (`server:` with no record on this phone) says that: its track is not here,
    /// which is no broken track.
    private func noMap(_ record: L04LiveRecord) -> some View {
        let platform = record.id.hasPrefix("server:") && record.shareRunID == nil
        return VStack(spacing: 8) {
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                .font(.chein(.title2))
                .accessibilityHidden(true)
            Text((platform ? L04Copy.platformOnly : L04Copy.noTrack).text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinPaper.ink)
                .l04Wrap(.center)
        }
        .foregroundStyle(CheinPaper.ink2)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .padding(.horizontal, 16)
        .background(CheinPaper.card, in: RoundedRectangle(cornerRadius: CheinPaperMetric.a1Radius, style: .continuous))
        .padding(.horizontal, CheinPaperMetric.side)
    }
}

/// roam-record@loading: 正在读取本次漫游 over three 48 pt blocks.
struct L04RecordLoading: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L04Copy.readingThis.text(lang))
                .font(.chein(.footnote))
                .foregroundStyle(CheinColor.textSecondary)
                .l04Wrap()
                .accessibilityAddTraits(.updatesFrequently)
            VStack(spacing: 12) {
                ForEach(0..<3, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(height: 48)
                }
            }
            .l04Shimmer()
            .accessibilityHidden(true)
        }
        .padding(.horizontal, CheinSpace.side)
    }
}

/// roam-record without a live read outside the review host: the missing state, never a sample walk.
struct RecordMissingPage: View {
    @EnvironmentObject private var session: L04Session

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L04Header(title: L04Copy.thisRoam)
                L04StateBox(symbol: "info.circle", title: L04Copy.missingRoam, actionTitle: L04Copy.backToHistory, style: .halo) {
                    session.open(CheinLink.to("roam-history"))
                }
            }
        }
        .l04Fill(CheinColor.ground)
    }
}

enum RecordShareMapRect {
    static func rect(_ route: [RecordSharePoint]) -> MKMapRect {
        var rect = MKMapRect.null
        for point in route { rect = rect.union(MKMapRect(origin: MKMapPoint(point.coordinate), size: MKMapSize(width: 0, height: 0))) }
        let padW = max(rect.size.width * 0.15, 200), padH = max(rect.size.height * 0.15, 200)
        return rect.insetBy(dx: -padW, dy: -padH)
    }
}

enum L04RecordCopy {
    static let signIn = CheinCopy(zh: "登录后查看", en: "Sign in to view")
    static let signInAction = CheinCopy(zh: "登录", en: "Sign in")
    static let routeMap = CheinCopy(zh: "路线地图", en: "Route map")
}

/// city-stamp opened by a link while `CheinCityStampGate.isOpen` is false: say so at once, before any writing or shooting.
/// A signed-out player is asked to log in; a signed-in one reads the server's answer (the stamp write is not approved).
struct CityStampClosedPage: View {
    @EnvironmentObject private var session: L04Session

    private var signedOut: Bool { l04Live(L04PassportData.self).map { $0.l04SignedIn == false } ?? false }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinSpace.sectionTop) {
                L04Header(title: L04Copy.cityStamp)
                if signedOut {
                    L04StateBox(symbol: "person", title: L04RecordCopy.signIn, actionTitle: L04RecordCopy.signInAction, style: .halo) {
                        session.open(CheinLink.to("login"))
                    }
                } else {
                    L04StateBox(symbol: "info.circle", title: L04Copy.stampOff, actionTitle: L04Copy.back, style: .halo) {
                        session.pop()
                    }
                }
            }
        }
        .l04Fill(CheinColor.ground)
    }
}
