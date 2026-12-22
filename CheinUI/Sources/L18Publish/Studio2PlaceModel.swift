import CheinDesign
import CheinRoute
import CoreLocation
import Foundation
import MapKit

/// A request to move the map's camera.
struct Studio2PlaceFly: Equatable {
    var latitude: Double
    var longitude: Double
    var animated: Bool
    var token = UUID()

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    init(_ c: CLLocationCoordinate2D, animated: Bool) {
        latitude = c.latitude
        longitude = c.longitude
        self.animated = animated
    }
}

/// studio2-place: loads one chapter of a draft, follows the map under the pin, looks the place up, searches, and saves
/// only that chapter's place back through `Studio2DraftStore`.
@MainActor
final class Studio2PlaceModel: NSObject, ObservableObject {
    enum Phase: Equatable {
        case loading
        case ready
        case signedOut
        /// The draft file is there but could not be read. The file is left as it is.
        case unreadable
        /// No draft or chapter with these route params.
        case missing
    }

    /// What the card says about the point under the pin.
    enum Lookup: Equatable {
        case known
        case moving
        case looking
        case unnamed
        case offline
    }

    enum SearchStatus: Equatable {
        case idle
        case results
        case noResults
        case offline
        case failed
    }

    struct Row: Identifiable, Equatable {
        var id: String
        var title: String
        var subtitle: String
        var ranges: [NSRange]
        var distance: Double?
    }

    struct Other: Identifiable, Equatable {
        var id: String
        var number: Int
        var name: String
        var latitude: Double
        var longitude: Double
        var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    }

    let draftID: String
    let chapterID: String

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var lookup: Lookup = .known
    @Published private(set) var name = ""
    @Published private(set) var address = ""
    @Published var radius = 50
    @Published private(set) var chapterNumber = 1
    @Published private(set) var chapterTitle = ""
    @Published private(set) var others: [Other] = []
    /// The point the card describes, in the map's system (GCJ-02 in mainland China). Nil until known.
    @Published private(set) var centre: CLLocationCoordinate2D?
    /// The chapter's place as it was when the page opened (回到这一章的地点 puts it back exactly).
    @Published private(set) var saved: Studio2Place?
    /// Where the map opens. Set once, before the map is shown, so no first camera event can replace the saved place.
    private(set) var initialCamera: CLLocationCoordinate2D?
    @Published private(set) var fly: Studio2PlaceFly?
    /// Counts landings of the author's own moves (the light haptic); flies and page open do not count.
    @Published private(set) var landings = 0
    @Published var query = "" {
        didSet { if query != oldValue { search() } }
    }
    @Published private(set) var rows: [Row] = []
    @Published private(set) var searchStatus: SearchStatus = .idle
    /// The distance column: only when location may already be read or the author tapped locate.
    @Published private(set) var showsDistance = false
    @Published private(set) var locationDenied = false
    @Published private(set) var saving = false
    @Published private(set) var saveFailed = false
    /// DEBUG / CheinHost sample draft: nothing is written.
    private(set) var isSample = false

    private var store: Studio2DraftStore?
    private var gate: Studio2Account?
    private var english = false
    /// The place a fly carries, kept when the map settles where the fly asked (`Studio2PlaceLanding`).
    private var pending: Studio2PlaceLanding.Pending?
    /// The author typed the name since the map last moved.
    private var nameTyped = false
    /// The first landing is the page opening; it never plays the landing haptic.
    private var settledOnce = false
    /// The lookup for `centre` has answered (or `centre` came from a kept place), so an unmoved landing can stay.
    private var centreLookedUp = false
    /// How long 放在这里 waits for a running lookup before saving with the typed or an empty name.
    static let saveLookupWait: UInt64 = 5_000_000_000
    private var lastCameraCentre: CLLocationCoordinate2D?
    private var lastUnderPin: CLLocationCoordinate2D?
    private var lookupTask: Task<Void, Never>?
    private var distanceTask: Task<Void, Never>?
    private let geocoder = CLGeocoder()
    private let completer = MKLocalSearchCompleter()
    private var completions: [String: MKLocalSearchCompletion] = [:]
    private var resolved: [String: MKMapItem] = [:]
    #if os(iOS)
    private let locator = CLLocationManager()
    /// The device location converted to GCJ-02 (`Studio2PlaceGeo`). Memory only: never stored, logged or sent.
    private var me: CLLocationCoordinate2D?
    private var flyToMe = false
    #endif

    init(draftID: String, chapterID: String) {
        self.draftID = draftID
        self.chapterID = chapterID
        super.init()
        completer.delegate = self
        completer.resultTypes = [.pointOfInterest, .address]
        #if os(iOS)
        locator.delegate = self
        #endif
    }

    // MARK: load

    func load(english: Bool) async {
        self.english = english
        phase = .loading
        guard let source = CheinData.resolve(Studio2Account.self) else {
            #if DEBUG
            if CheinData.samplesAllowed {
                isSample = true
                show(Self.sample, chapterID: Self.sample.chapters[1].id)
                return
            }
            #endif
            // Studio2Account: without a registered account the pages show their signed-out state.
            phase = .signedOut
            return
        }
        gate = source
        guard let account = source.id() else {
            phase = .signedOut
            return
        }
        guard !draftID.isEmpty, !chapterID.isEmpty else {
            phase = .missing
            return
        }
        do {
            let store = try Studio2DraftStore(accountID: account)
            self.store = store
            let id = draftID
            let draft = try await Task.detached { try store.load(id) }.value
            guard let draft, Studio2PlaceDraftEdit.chapter(chapterID, in: draft) != nil else {
                phase = .missing
                return
            }
            show(draft, chapterID: chapterID)
        } catch {
            phase = .unreadable
        }
    }

    private func show(_ draft: Studio2Draft, chapterID: String) {
        let index = draft.chapters.firstIndex(where: { $0.id == chapterID }) ?? 0
        let chapter = draft.chapters[index]
        chapterNumber = index + 1
        chapterTitle = chapter.title
        others = Studio2PlaceDraftEdit.others(in: draft, excluding: chapterID).map {
            Other(id: $0.chapter.id, number: $0.number, name: $0.place.name, latitude: $0.place.latitude, longitude: $0.place.longitude)
        }
        if let place = chapter.place {
            let c = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
            saved = place
            name = place.name
            address = place.address
            radius = Studio2PlaceRadius.clamped(place.radius)
            lookup = place.name.isEmpty ? .unnamed : .known
            centre = c
            // The map opens on the saved point; landing there keeps the place exactly as it was.
            initialCamera = c
            pending = Studio2PlaceLanding.Pending(requested: c, target: place)
        } else if let near = others.last {
            // A new place starts next to the chapter before it; the lookup names it when the map settles.
            lookup = .looking
            initialCamera = near.coordinate
        } else {
            lookup = .unnamed
            #if os(iOS)
            if mayReadLocationSilently {
                flyToMe = true
                locator.requestLocation()
            }
            #endif
        }
        #if os(iOS)
        if mayReadLocationSilently {
            showsDistance = true
            locator.requestLocation()
        }
        #endif
        phase = .ready
    }

    // MARK: the map under the pin

    /// The map is moving (a drag, a fly, a zoom). Only the author's own moves count as moving: a fly keeps its place.
    func cameraMoving(cameraCentre: CLLocationCoordinate2D, underPin: CLLocationCoordinate2D?) {
        lastCameraCentre = cameraCentre
        lastUnderPin = underPin
        guard pending == nil, lookup != .moving else { return }
        // The keyboard changing the visible area, or a zoom about the same point, is not a move.
        guard Studio2PlaceLanding.hasMoved(from: centre, to: underPin) else { return }
        lookupTask?.cancel()
        geocoder.cancelGeocode()
        lookup = .moving
    }

    /// The map came to rest. Keep a fly's place when it landed where it asked; otherwise look the point up once.
    func cameraSettled(cameraCentre: CLLocationCoordinate2D, underPin: CLLocationCoordinate2D?) {
        lastCameraCentre = cameraCentre
        lastUnderPin = underPin
        let first = !settledOnce
        settledOnce = true
        switch Studio2PlaceLanding.decide(cameraCentre: cameraCentre, underPin: underPin, pending: pending,
                                          centre: centre, centreLookedUp: centreLookedUp) {
        case .stay:
            break
        case .keep:
            guard let kept = pending?.target else { return }
            pending = nil
            centre = CLLocationCoordinate2D(latitude: kept.latitude, longitude: kept.longitude)
            if !nameTyped { name = kept.name }
            address = kept.address
            lookup = name.isEmpty ? .unnamed : .known
            centreLookedUp = true
        case .correct:
            guard var next = pending else { return }
            let target = next.targetCoordinate
            let camera = Studio2PlaceLanding.cameraCentre(for: target, cameraCentre: cameraCentre, underPin: underPin)
            next = Studio2PlaceLanding.Pending(requested: camera, target: next.target, corrected: true)
            pending = next
            fly = Studio2PlaceFly(camera, animated: false)
        case .lookUp:
            let point = underPin ?? cameraCentre
            guard Studio2PlaceGeo.isValid(point) else { return }
            pending = nil
            // A typed name is dropped only when the point really moved.
            if Studio2PlaceLanding.hasMoved(from: centre, to: point) { nameTyped = false }
            centreLookedUp = false
            centre = point
            if !first { landings += 1 }
            completer.region = MKCoordinateRegion(center: point, latitudinalMeters: 4000, longitudinalMeters: 4000)
            lookup = .looking
            lookupTask?.cancel()
            geocoder.cancelGeocode()
            lookupTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 350_000_000)
                guard !Task.isCancelled, let self else { return }
                await self.reverseLookup(point)
            }
        }
    }

    /// The name field: what the author types stays until the map is moved again.
    func typeName(_ text: String) {
        guard text != name else { return }
        name = text
        nameTyped = true
        if lookup == .unnamed, !text.isEmpty { lookup = .known }
    }

    private func reverseLookup(_ c: CLLocationCoordinate2D) async {
        let locale = Locale(identifier: english ? "en" : "zh-Hans")
        do {
            let marks = try await geocoder.reverseGeocodeLocation(CLLocation(latitude: c.latitude, longitude: c.longitude), preferredLocale: locale)
            guard !Task.isCancelled else { return }
            let mark = marks.first
            let found = mark.map {
                Studio2PlaceAddress.name(areaOfInterest: $0.areasOfInterest?.first, name: $0.name,
                                         thoroughfare: $0.thoroughfare, subThoroughfare: $0.subThoroughfare)
            }
            name = Studio2PlaceNaming.afterLookup(found: found, current: name, typed: nameTyped)
            address = mark.map {
                Studio2PlaceAddress.address(thoroughfare: $0.thoroughfare, subThoroughfare: $0.subThoroughfare,
                                            subLocality: $0.subLocality, locality: $0.locality)
            } ?? ""
            lookup = name.isEmpty ? .unnamed : .known
            centreLookedUp = true
        } catch {
            guard !Task.isCancelled else { return }
            let code = (error as? CLError)?.code
            if code == .geocodeCanceled { return }
            centreLookedUp = true
            name = Studio2PlaceNaming.afterLookup(found: nil, current: name, typed: nameTyped)
            address = ""
            if code == .network || (error as NSError).domain == NSURLErrorDomain {
                // Keep the coordinate; the author types the name.
                lookup = .offline
            } else {
                lookup = name.isEmpty ? .unnamed : .known
            }
        }
    }

    /// 回到这一章的地点: the saved point, name and address come back exactly (no lookup).
    func returnToSaved() {
        guard let saved else { return }
        nameTyped = false
        flyTo(saved)
    }

    private func flyTo(_ place: Studio2Place) {
        let target = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
        lookupTask?.cancel()
        geocoder.cancelGeocode()
        centre = target
        centreLookedUp = true
        if !nameTyped { name = place.name }
        address = place.address
        lookup = name.isEmpty ? .unnamed : .known
        let camera = Studio2PlaceLanding.cameraCentre(for: target, cameraCentre: lastCameraCentre, underPin: lastUnderPin)
        pending = Studio2PlaceLanding.Pending(requested: camera, target: place)
        fly = Studio2PlaceFly(camera, animated: true)
    }

    // MARK: search

    private func search() {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        distanceTask?.cancel()
        guard !q.isEmpty else {
            completer.cancel()
            rows = []
            searchStatus = .idle
            return
        }
        if let centre { completer.region = MKCoordinateRegion(center: centre, latitudinalMeters: 4000, longitudinalMeters: 4000) }
        completer.queryFragment = q
    }

    private func take(_ results: [MKLocalSearchCompletion]) {
        var next: [Row] = []
        var map: [String: MKLocalSearchCompletion] = [:]
        for r in results.prefix(8) {
            let id = r.title + "\u{1F}" + r.subtitle
            guard map[id] == nil else { continue }
            map[id] = r
            next.append(Row(id: id, title: r.title, subtitle: r.subtitle, ranges: r.titleHighlightRanges.map(\.rangeValue), distance: nil))
        }
        completions = map
        rows = next
        searchStatus = next.isEmpty ? .noResults : .results
        refreshDistances()
        resolveDistances()
    }

    private func fail(_ error: Error) {
        let ns = error as NSError
        let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError
        rows = []
        if (error as? MKError)?.code == .placemarkNotFound {
            searchStatus = .noResults
        } else if ns.domain == NSURLErrorDomain || underlying?.domain == NSURLErrorDomain || (error as? MKError)?.code == .serverFailure {
            searchStatus = .offline
        } else {
            searchStatus = .failed
        }
    }

    /// Distances need coordinates, which completions do not carry: once typing pauses, resolve the first five rows.
    private func resolveDistances() {
        distanceTask?.cancel()
        guard showsDistance else { return }
        let pending = rows.prefix(5).compactMap { row in resolved[row.id] == nil ? completions[row.id].map { (row.id, $0) } : nil }
        guard !pending.isEmpty else { return }
        distanceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            for (id, completion) in pending {
                guard !Task.isCancelled, let self else { return }
                if let item = try? await MKLocalSearch(request: MKLocalSearch.Request(completion: completion)).start().mapItems.first {
                    guard !Task.isCancelled else { return }
                    self.resolved[id] = item
                    self.refreshDistances()
                }
            }
        }
    }

    private func refreshDistances() {
        #if os(iOS)
        guard showsDistance, let me else { return }
        rows = rows.map { row in
            var row = row
            if let item = resolved[row.id] { row.distance = Studio2PlaceGeo.metres(me, item.placemark.coordinate) }
            return row
        }
        #endif
    }

    /// Choosing a result flies the map there and names the card; returns false when the place could not be fetched.
    func pick(_ row: Row) async -> Bool {
        var item = resolved[row.id]
        if item == nil, let completion = completions[row.id] {
            do {
                item = try await MKLocalSearch(request: MKLocalSearch.Request(completion: completion)).start().mapItems.first
            } catch {
                fail(error)
                return false
            }
        }
        guard let item else {
            searchStatus = .noResults
            return false
        }
        let c = item.placemark.coordinate
        guard Studio2PlaceGeo.isValid(c) else { return false }
        nameTyped = false
        flyTo(Studio2Place(name: item.name ?? row.title, address: row.subtitle, latitude: c.latitude, longitude: c.longitude, radius: radius))
        return true
    }

    // MARK: location (never asked when the page opens; every read waits for the user agreement)

    #if os(iOS)
    private var hasLocationPermission: Bool {
        let s = locator.authorizationStatus
        return s == .authorizedWhenInUse || s == .authorizedAlways
    }

    /// Page open: read only when the agreement allows it and permission already exists. Never asks.
    private var mayReadLocationSilently: Bool {
        hasLocationPermission && (gate?.locationAllowed() ?? isSample)
    }
    #endif

    /// The locate button (a tap): asks for the agreement first, then for permission, then shows distances and flies to the author.
    func locate() async {
        #if os(iOS)
        if let gate {
            guard await gate.askForLocation() else { return }
        } else if !isSample {
            return
        }
        switch locator.authorizationStatus {
        case .notDetermined:
            flyToMe = true
            locator.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            showsDistance = true
            if let me {
                nameTyped = false
                pending = nil
                fly = Studio2PlaceFly(Studio2PlaceLanding.cameraCentre(for: me, cameraCentre: lastCameraCentre, underPin: lastUnderPin), animated: true)
            } else {
                flyToMe = true
            }
            locator.requestLocation()
            resolveDistances()
        default:
            locationDenied = true
        }
        #endif
    }

    // MARK: save

    /// Writes only this chapter's place. Waits for a lookup still running, so the name belongs to the point, and
    /// re-reads the draft first so edits made elsewhere are kept.
    func save() async -> Bool {
        saveFailed = false
        saving = true
        defer { saving = false }
        if let running = lookupTask, !centreLookedUp {
            _ = await Studio2PlaceLookupWait.wait(for: running, limit: Self.saveLookupWait) { [weak self] in
                self?.geocoder.cancelGeocode()
            }
            if !centreLookedUp {
                // A weak network: save the point with the typed name, or none, rather than wait on.
                if !nameTyped { name = "" }
                address = ""
                lookup = name.isEmpty ? .unnamed : .known
                centreLookedUp = true
            }
        }
        guard let centre, lookup != .moving else { return false }
        let place = Studio2PlaceDraftEdit.place(name: name, address: lookup == .offline ? "" : address, at: centre, radius: radius)
        if isSample { return true }
        guard let store else {
            saveFailed = true
            return false
        }
        let id = draftID, chapter = chapterID
        do {
            try await Task.detached {
                guard let current = try store.load(id) else { throw Studio2PlaceDraftEdit.Failure.chapterMissing }
                try store.save(try Studio2PlaceDraftEdit.applying(place, chapterID: chapter, to: current))
            }.value
            return true
        } catch {
            saveFailed = true
            return false
        }
    }

    #if DEBUG
    /// Previews and CheinHost only (`CheinData.samplesAllowed`). GCJ-02 points around the Bund.
    static let sample = Studio2Draft(id: "sample", title: "雨夜的来信", chapters: [
        Studio2Chapter(id: "c1", title: "外滩源", place: Studio2Place(name: "外滩源 33 号", address: "中山东一路 33 号", latitude: 31.2428, longitude: 121.4905)),
        Studio2Chapter(id: "c2", title: "钟楼下", place: Studio2Place(name: "海关大楼", address: "中山东一路 13 号", latitude: 31.2386, longitude: 121.4907)),
        Studio2Chapter(id: "c3", title: "靠窗的位子", place: Studio2Place(name: "圆明园路", address: "近北京东路", latitude: 31.2419, longitude: 121.4882, radius: 30)),
        Studio2Chapter(id: "c4", title: "外白渡桥"),
    ])
    #endif
}

extension Studio2PlaceModel: MKLocalSearchCompleterDelegate {
    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        MainActor.assumeIsolated { self.take(completer.results) }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        MainActor.assumeIsolated { self.fail(error) }
    }
}

#if os(iOS)
extension Studio2PlaceModel: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            // Only a read the author asked for (flyToMe) or one the agreement already allows.
            let allowed = self.flyToMe || self.mayReadLocationSilently
            if self.hasLocationPermission, allowed {
                self.locationDenied = false
                self.showsDistance = true
                self.locator.requestLocation()
                self.resolveDistances()
            } else if self.flyToMe, manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted {
                self.flyToMe = false
                self.locationDenied = true
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        let wgs = last.coordinate
        MainActor.assumeIsolated {
            let here = Studio2PlaceGeo.gcj02(fromWGS84: wgs)
            self.me = here
            self.refreshDistances()
            self.resolveDistances()
            if self.flyToMe {
                self.flyToMe = false
                self.nameTyped = false
                self.pending = nil
                self.fly = Studio2PlaceFly(Studio2PlaceLanding.cameraCentre(for: here, cameraCentre: self.lastCameraCentre, underPin: self.lastUnderPin), animated: true)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { self.flyToMe = false }
    }
}
#endif

/// Waits for a running lookup, but at most `limit`: a timer cancels the lookup when the limit passes, so the wait
/// really ends then (a task group would wait for its child that awaits the lookup).
@MainActor
enum Studio2PlaceLookupWait {
    @MainActor
    private final class Flag {
        var timedOut = false
    }

    /// True when the lookup ended by itself; false when the limit cancelled it.
    static func wait(for running: Task<Void, Never>, limit: UInt64, onTimeout: @escaping @MainActor () -> Void) async -> Bool {
        let flag = Flag()
        let timer = Task { @MainActor in
            try? await Task.sleep(nanoseconds: limit)
            guard !Task.isCancelled else { return }
            flag.timedOut = true
            running.cancel()
            onTimeout()
        }
        await running.value
        timer.cancel()
        return !flag.timedOut
    }
}
