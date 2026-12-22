import Foundation

// u3 · search-area (搜这一片), a state of search-map. handoff/u3b/search-area.md.
// The rule for when the button shows, and the last searched area. No SwiftUI here, so the tests stay plain.

/// One reading of the map camera: centre and visible size in one plane and one unit.
/// MapKit: x = longitude, y = latitude, width / height = the visible spans in degrees.
/// The drawn map of search-map: points, with the screen size as width / height.
struct U3SearchAreaViewport: Equatable, Sendable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double

    init?(x: Double, y: Double, width: Double, height: Double) {
        guard x.isFinite, y.isFinite, width.isFinite, height.isFinite, width > 0, height > 0 else { return nil }
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    /// Zoom in steps: halving the visible width is one step in.
    var zoom: Double { -log2(width) }

    /// How far the centre moved, in screens of `self` (1 = one whole screen).
    func screens(from other: U3SearchAreaViewport) -> Double {
        hypot((x - other.x) / width, (y - other.y) / height)
    }
}

/// What the search after a tap returned.
enum U3SearchAreaOutcome: Equatable, Sendable {
    case found(Int)
    case empty
    case failed
}

struct U3SearchAreaModel: Equatable, Sendable {
    /// The button appears this long after the map stops.
    static let settleDelay: TimeInterval = 0.3
    /// 这一片还没有 stays in the result button this long.
    static let emptyNotice: TimeInterval = 2
    /// New pins pop in one after another, this far apart, at most `popLimit` of them staggered.
    static let popStagger: TimeInterval = 0.04
    static let popLimit = 12
    /// More than half a screen, or more than one zoom step, since the last search.
    static let moveLimit = 0.5
    static let zoomLimit = 1.0

    enum Phase: Equatable, Sendable {
        case idle
        case searching(U3SearchAreaViewport)
        /// The last area search failed: the button stays so it can be tapped again.
        case failed
    }

    /// The area of the last search. nil until the first results have loaded (first open).
    private(set) var searched: U3SearchAreaViewport?
    private(set) var current: U3SearchAreaViewport?
    private(set) var isMoving = false
    /// When the map last stopped.
    private(set) var stoppedAt: TimeInterval?
    private(set) var phase: Phase = .idle
    /// After a search that found nothing the button stays until the map moves again.
    private(set) var keepsAfterEmpty = false
    private(set) var emptyNoticeUntil: TimeInterval?
    /// VoiceOver says 可以搜这一片 once per visit.
    private(set) var announced = false

    init() {}

    var isSearching: Bool {
        if case .searching = phase { return true }
        return false
    }

    /// The first results are in (found, empty or failed): the shown area becomes the last searched one.
    mutating func firstLoadFinished(_ viewport: U3SearchAreaViewport) {
        guard searched == nil else { return }
        searched = viewport
        current = current ?? viewport
    }

    /// Every camera change. `moving` is true while a finger drags or pinches, false when the map has stopped
    /// (also after 回到我的位置, which counts as moving).
    mutating func camera(_ viewport: U3SearchAreaViewport, moving: Bool, now: TimeInterval) {
        current = viewport
        if moving {
            isMoving = true
            stoppedAt = nil
            keepsAfterEmpty = false
            if phase == .failed { phase = .idle }
        } else {
            isMoving = false
            stoppedAt = now
            keepsAfterEmpty = false
            if phase == .failed { phase = .idle }
        }
    }

    /// True when the current camera is far enough from the last search.
    var movedEnough: Bool {
        guard let searched, let current else { return false }
        return current.screens(from: searched) > Self.moveLimit || abs(current.zoom - searched.zoom) > Self.zoomLimit
    }

    func showsButton(at now: TimeInterval) -> Bool {
        guard searched != nil, !isMoving else { return false }
        switch phase {
        case .searching, .failed: return true
        case .idle: break
        }
        if keepsAfterEmpty { return true }
        guard let stoppedAt, now - stoppedAt >= Self.settleDelay else { return false }
        return movedEnough
    }

    func showsEmptyNotice(at now: TimeInterval) -> Bool {
        guard let emptyNoticeUntil else { return false }
        return now < emptyNoticeUntil
    }

    /// The next moment the answer of `showsButton` / `showsEmptyNotice` can change by itself, for the view's timer.
    func nextChange(after now: TimeInterval) -> TimeInterval? {
        var times: [TimeInterval] = []
        if let stoppedAt, !isMoving, stoppedAt + Self.settleDelay > now { times.append(stoppedAt + Self.settleDelay) }
        if let emptyNoticeUntil, emptyNoticeUntil > now { times.append(emptyNoticeUntil) }
        return times.min()
    }

    /// True once, the first time the button shows: post 可以搜这一片 then.
    mutating func takeAnnouncement(at now: TimeInterval) -> Bool {
        guard !announced, showsButton(at: now), !isSearching else { return false }
        announced = true
        return true
    }

    /// A tap on 搜这一片. Returns the area to search, or nil when the button is not there or a search runs.
    mutating func tap(at now: TimeInterval) -> U3SearchAreaViewport? {
        guard showsButton(at: now), !isSearching, let current else { return nil }
        phase = .searching(current)
        return current
    }

    mutating func finish(_ outcome: U3SearchAreaOutcome, at now: TimeInterval) {
        guard case .searching(let area) = phase else { return }
        switch outcome {
        case .found:
            searched = area
            phase = .idle
            keepsAfterEmpty = false
            emptyNoticeUntil = nil
        case .empty:
            searched = area
            phase = .idle
            keepsAfterEmpty = true
            emptyNoticeUntil = now + Self.emptyNotice
        case .failed:
            phase = .failed
        }
    }

    /// Delay before the new pin at `index` pops in.
    static func popDelay(index: Int) -> TimeInterval {
        popStagger * Double(min(max(index, 0), popLimit - 1))
    }
}

/// The server read for an area: the visible centre and a radius, inside the limits the old search uses
/// (Core/MapPublicLayerService.swift `MapPublicLayerBoundingBox.fromConfirmedCenter`: half span 0.005°…0.4°).
struct U3SearchAreaRequest: Equatable, Sendable {
    static let minHalfSpan = 0.005
    static let maxHalfSpan = 0.4
    static let metersPerDegree = 111_320.0

    let latitude: Double
    let longitude: Double
    let halfLatitudeSpan: Double
    let halfLongitudeSpan: Double

    /// `viewport` in degrees (x = longitude, y = latitude). nil outside the globe.
    init?(viewport: U3SearchAreaViewport) {
        guard abs(viewport.y) <= 85, abs(viewport.x) <= 180 else { return nil }
        latitude = viewport.y
        longitude = viewport.x
        halfLatitudeSpan = min(Self.maxHalfSpan, max(Self.minHalfSpan, viewport.height / 2))
        halfLongitudeSpan = min(Self.maxHalfSpan, max(Self.minHalfSpan, viewport.width / 2))
    }

    /// The circle that covers the clamped box.
    var radiusMeters: Double {
        let north = halfLatitudeSpan * Self.metersPerDegree
        let east = halfLongitudeSpan * Self.metersPerDegree * cos(latitude * .pi / 180)
        return hypot(north, east)
    }
}
