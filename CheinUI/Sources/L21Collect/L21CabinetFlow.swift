import CheinDesign
import CheinRoute
import Foundation

/// sc-collection: what the cabinet shows and which object stands under the lamp.
@MainActor
final class L21CabinetFlow: ObservableObject {
    @Published private(set) var phase: L21CabinetPhase = .loading
    @Published private(set) var cities: [L21CabinetCity] = []
    @Published private(set) var selectedID: String?
    /// The item view of the object under the lamp (with its model); nil while it loads or when not found.
    @Published private(set) var lampItem: L21ShopItem?

    private let source: any L21CabinetSource
    private let shopSource: any L21ShopSource
    private var city: String?
    private var lampTask: Task<Void, Never>?

    init(source: any L21CabinetSource, shopSource: any L21ShopSource) {
        self.source = source
        self.shopSource = shopSource
    }

    var collection: L21CabinetCollection? {
        if case let .loaded(collection) = phase { return collection }
        return nil
    }

    var shelves: [L21CabinetShelf] { collection.map(L21Cabinet.shelves) ?? [] }

    var selected: L21CabinetEntry? {
        guard let selectedID else { return nil }
        return collection?.items.first { $0.id == selectedID }
    }

    /// The city name and found / total for the title, as sent.
    var currentCity: L21CabinetCity? {
        guard let collection else { return nil }
        return cities.first { $0.name == collection.cityName }
            ?? L21CabinetCity(name: collection.cityName, total: collection.total, found: collection.found)
    }

    func load() async {
        phase = .loading
        select(nil)
        do {
            let answer = try await source.collection(city: city)
            show(answer, pick: nil)
        } catch {
            phase = L21CabinetPhase.phase(for: error)
            return
        }
        // The picker is a convenience: without it the title still names the city.
        if let list = try? await source.cities() { cities = list }
    }

    func choose(city name: String) async {
        guard name != collection?.cityName || collection == nil else { return }
        city = name
        await load()
    }

    /// Puts an answer on the shelves and the newest found object (or `pick`) under the lamp.
    func show(_ answer: L21CabinetCollection, pick: String?) {
        phase = .loaded(answer)
        let wanted = pick.flatMap { id in answer.items.contains { $0.id == id } ? id : nil }
        select(wanted ?? L21Cabinet.firstPick(answer.items))
    }

    /// One object under the lamp. Only a found one loads its item view (and model); the old one is let go first, so
    /// one model at a time.
    func select(_ id: String?) {
        lampTask?.cancel()
        lampTask = nil
        lampItem = nil
        selectedID = id
        guard let id, let entry = collection?.items.first(where: { $0.id == id }), entry.isFound else { return }
        let shop = shopSource
        lampTask = Task { [weak self] in
            let item = try? await shop.item(id: id)
            guard !Task.isCancelled, let self, self.selectedID == id, let item else { return }
            self.lampItem = item
        }
    }

    #if DEBUG
    /// Review only (CheinHost, previews): the route's state with the sample answer.
    func review(_ state: String) async {
        let full = L21CabinetSampleSource.collection(nothingFound: false)
        let list = [L21CabinetCity(name: full.cityName, total: full.total, found: state == "empty" ? 0 : full.found),
                    L21CabinetCity(name: L21CabinetSampleSource.hangzhou, total: 0, found: 0)]
        switch state {
        case "loading": await load(); return
        case "error": phase = .failed; return
        case "offline": phase = .offline; return
        case "signed-out": phase = .signedOut; return
        case "not-open": phase = .notOpen; return
        case "no-shops":
            city = L21CabinetSampleSource.hangzhou
            show(L21CabinetSampleSource.noShops, pick: nil)
        case "empty": show(L21CabinetSampleSource.collection(nothingFound: true), pick: nil)
        case "silhouette": show(full, pick: "c8")
        case "covered": show(full, pick: "c9")
        default: show(full, pick: nil)
        }
        cities = list
    }
    #endif
}
