import CheinDesign
import CheinRoute
import CoreLocation
import Foundation
import MapKit

/// Who is signed in, for `Studio2DraftStore` (drafts live in one folder per account).
/// The app registers it at launch (see the PR's shared entries); nil means signed out.
@MainActor
public final class Studio2PlaceAccount {
    let accountID: @MainActor () -> String?

    public init(accountID: @escaping @MainActor () -> String?) {
        self.accountID = accountID
    }
}

/// A request to move the map: the view animates its camera to `coordinate`.
struct Studio2PlaceFly: Equatable {
    var latitude: Double
    var longitude: Double
    var token = UUID()

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    init(_ c: CLLocationCoordinate2D) {
        latitude = c.latitude
        longitude = c.longitude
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
    @Published var name = ""
    @Published private(set) var address = ""
    @Published var radius = 50
    @Published private(set) var chapterNumber = 1
    @Published private(set) var chapterTitle = ""
    @Published private(set) var others: [Other] = []
    /// The point under the pin, in the map's system (GCJ-02 in mainland China). Nil until the map has a camera.
    @Published private(set) var centre: CLLocationCoordinate2D?
    /// Where the chapter's place was when the page opened (for 回到这一章的地点).
    @Published private(set) var saved: CLLocationCoordinate2D?
    @Published private(set) var fly: Studio2PlaceFly?
    @Published var query = "" {
        didSet { if query != oldValue { search() } }
    }
    @Published private(set) var rows: [Row] = []
    @Published private(set) var searchStatus: SearchStatus = .idle
    /// The distance column: only when location permission already exists or the author tapped locate.
    @Published private(set) var showsDistance = false
    @Published private(set) var locationDenied = false
    @Published private(set) var saving = false
    @Published private(set) var saveFailed = false
    /// DEBUG / CheinHost sample draft: nothing is written.
    private(set) var isSample = false

    private var store: Studio2DraftStore?
    private var english = false
    private var skipNextLookup = false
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
        guard let source = CheinData.resolve(Studio2PlaceAccount.self) else {
            #if DEBUG
            if CheinData.samplesAllowed {
                show(Self.sample, chapterID: Self.sample.chapters[1].id)
                isSample = true
                return
            }
            #endif
            phase = .unreadable
            return
        }
        guard let account = source.accountID() else {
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
            name = place.name
            address = place.address
            radius = Studio2PlaceRadius.clamped(place.radius)
            lookup = place.name.isEmpty ? .unnamed : .known
            saved = c
            centre = c
            skipNextLookup = true
            fly = Studio2PlaceFly(c)
        } else if let near = others.last {
            // A new place starts next to the chapter before it; the lookup names it when the map settles.
            lookup = .looking
            fly = Studio2PlaceFly(near.coordinate)
        } else {
            lookup = .unnamed
            #if os(iOS)
            if hasLocationPermission {
                flyToMe = true
                locator.requestLocation()
            }
            #endif
        }
        #if os(iOS)
        if hasLocationPermission {
            showsDistance = true
            locator.requestLocation()
        }
        #endif
        phase = .ready
    }

    // MARK: the map under the pin

    /// The map started moving (a drag, a fly, a zoom): cancel the lookup in flight; one request per landing.
    func cameraMoving() {
        guard lookup != .moving else { return }
        lookupTask?.cancel()
        geocoder.cancelGeocode()
        if !skipNextLookup { lookup = .moving }
    }

    /// The map came to rest with `c` under the pin. After a short pause the card is looked up once.
    func cameraSettled(at c: CLLocationCoordinate2D) {
        guard Studio2PlaceGeo.isValid(c) else { return }
        centre = c
        completer.region = MKCoordinateRegion(center: c, latitudinalMeters: 4000, longitudinalMeters: 4000)
        if skipNextLookup {
            skipNextLookup = false
            if lookup == .moving { lookup = name.isEmpty ? .unnamed : .known }
            return
        }
        lookup = .looking
        lookupTask?.cancel()
        lookupTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled, let self else { return }
            await self.reverseLookup(c)
        }
    }

    private func reverseLookup(_ c: CLLocationCoordinate2D) async {
        geocoder.cancelGeocode()
        let locale = Locale(identifier: english ? "en" : "zh-Hans")
        do {
            let marks = try await geocoder.reverseGeocodeLocation(CLLocation(latitude: c.latitude, longitude: c.longitude), preferredLocale: locale)
            guard !Task.isCancelled else { return }
            guard let mark = marks.first else { return markUnnamed() }
            let found = Studio2PlaceAddress.name(areaOfInterest: mark.areasOfInterest?.first, name: mark.name,
                                                 thoroughfare: mark.thoroughfare, subThoroughfare: mark.subThoroughfare)
            name = found
            address = Studio2PlaceAddress.address(thoroughfare: mark.thoroughfare, subThoroughfare: mark.subThoroughfare,
                                                  subLocality: mark.subLocality, locality: mark.locality)
            lookup = found.isEmpty ? .unnamed : .known
        } catch {
            guard !Task.isCancelled else { return }
            let code = (error as? CLError)?.code
            if code == .geocodeCanceled { return }
            if code == .network || (error as NSError).domain == NSURLErrorDomain {
                // Keep the coordinate; the author types the name.
                address = ""
                lookup = .offline
            } else {
                markUnnamed()
            }
        }
    }

    private func markUnnamed() {
        name = ""
        address = ""
        lookup = .unnamed
    }

    /// 回到这一章的地点.
    func returnToSaved() {
        guard let saved else { return }
        fly = Studio2PlaceFly(saved)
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
            if let item = resolved[row.id] { row.distance = Studio2PlaceGeo.distance(me, item.placemark.coordinate) }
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
        lookupTask?.cancel()
        name = item.name ?? row.title
        address = row.subtitle
        lookup = .known
        centre = c
        skipNextLookup = true
        fly = Studio2PlaceFly(c)
        return true
    }

    // MARK: location (never asked when the page opens)

    #if os(iOS)
    private var hasLocationPermission: Bool {
        let s = locator.authorizationStatus
        return s == .authorizedWhenInUse || s == .authorizedAlways
    }
    #endif

    /// The locate button: asks for permission only here, then shows distances and flies to the author.
    func locate() {
        #if os(iOS)
        switch locator.authorizationStatus {
        case .notDetermined:
            flyToMe = true
            locator.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            showsDistance = true
            flyToMe = true
            if let me { flyToMe = false; fly = Studio2PlaceFly(me) }
            locator.requestLocation()
        default:
            locationDenied = true
        }
        #endif
    }

    // MARK: save

    /// Writes only this chapter's place. Re-reads the draft first so edits made elsewhere are kept.
    func save() async -> Bool {
        guard let centre else { return false }
        saveFailed = false
        let place = Studio2PlaceDraftEdit.place(name: name, address: lookup == .offline ? "" : address, at: centre, radius: radius)
        if isSample { return true }
        guard let store else {
            saveFailed = true
            return false
        }
        saving = true
        defer { saving = false }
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
            if self.hasLocationPermission {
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
                self.fly = Studio2PlaceFly(here)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { self.flyToMe = false }
    }
}
#endif
