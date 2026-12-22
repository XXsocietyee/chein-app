import CheinDesign
import CheinRoute
import Foundation

/// sc-collection: what the cabinet shows and which object stands under the lamp.
///
/// - The first read shows the loading state. Coming back (from sc-item, the shop, the background) reads again quietly:
///   the page, the selected object and the scroll position stay; a failed quiet read keeps what is there.
/// - Every read has a number; an answer to an older read (another city asked for since, another account) is dropped.
/// - The title's numbers for the shown city come from the collection itself; `cities` only names the others.
@MainActor
final class L21CabinetFlow: ObservableObject {
    @Published private(set) var phase: L21CabinetPhase = .loading
    @Published private(set) var cities: [L21CabinetCity] = []
    @Published private(set) var selectedID: String?
    /// The item view of the object under the lamp (with its model); nil while it loads or when not found.
    @Published private(set) var lampItem: L21ShopItem?
    /// The city asked for; nil is the server's default.
    @Published private(set) var city: String?

    /// The account the page was read for (`Studio2Account.id()`); nil when signed out or none is registered.
    private(set) var account: String?

    private let source: any L21CabinetSource
    private let shopSource: any L21ShopSource
    private var lampTask: Task<Void, Never>?
    /// Bumped by every read and every restart: an answer is used only while its number is still the last one.
    private var reads = 0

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

    /// The title: the shown city with the collection's own found / total. While another city loads or failed to
    /// load, the city asked for, as the city list names it.
    var currentCity: L21CabinetCity? {
        if let collection {
            return L21CabinetCity(name: collection.cityName, total: collection.total, found: collection.found)
        }
        guard let city else { return nil }
        return cities.first { $0.name == city }
    }

    /// The menu: the shown city with the collection's numbers, the others as the city list sends them.
    var menuCities: [L21CabinetCity] {
        guard let shown = collection else { return cities }
        return cities.map { $0.name == shown.cityName ? L21CabinetCity(name: shown.cityName, total: shown.total, found: shown.found) : $0 }
    }

    // MARK: reading

    /// The first read (and 重试): the loading state, then the answer with the newest found object under the lamp.
    func load() async {
        reads += 1
        let run = reads
        phase = .loading
        select(nil)
        do {
            let answer = try await source.collection(city: city)
            guard run == reads else { return }
            show(answer, pick: nil)
        } catch {
            guard run == reads else { return }
            phase = L21CabinetPhase.phase(for: error)
            return
        }
        await readCities(run)
    }

    /// Coming back: read again without the loading state. The selected object stays if it is still in the answer
    /// (its model stays too unless it was just found); a failure keeps what is on the screen.
    func refresh() async {
        guard collection != nil else {
            // Nothing on the screen to keep (a failed or signed-out page): an ordinary read.
            if phase != .loading { await load() }
            return
        }
        reads += 1
        let run = reads
        guard let answer = try? await source.collection(city: city), run == reads else { return }
        let before = selected
        phase = .loaded(answer)
        if let before, let now = answer.items.first(where: { $0.id == before.id }) {
            // Just found: it turns to colour and loads its model. A found object whose model is not there and not on
            // its way (an earlier request failed) asks again. Otherwise the lamp keeps what it has.
            if now.isFound != before.isFound || (now.isFound && lampItem == nil && lampTask == nil) { select(now.id) }
        } else {
            select(L21Cabinet.firstPick(answer.items))
        }
        await readCities(run)
    }

    private func readCities(_ run: Int) async {
        // The picker is a convenience: without it the title still names the city.
        guard let list = try? await source.cities(), run == reads else { return }
        cities = list
    }

    func choose(city name: String) async {
        guard name != collection?.cityName || collection == nil else { return }
        city = name
        await load()
    }

    // MARK: account

    /// Remembers the account of the first read.
    func remember(account: String?) { self.account = account }

    /// Another account (or none): nothing of the old collection stays, not even for a moment. Answers still on the way
    /// for the old account are dropped.
    func restart(for account: String?) {
        reads += 1
        self.account = account
        lampTask?.cancel()
        lampTask = nil
        lampItem = nil
        selectedID = nil
        cities = []
        city = nil
        phase = .loading
    }

    // MARK: the lamp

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
        // The lamp needs no read number: the selected id and the cancelled task are enough (restart cancels too).
        let shop = shopSource
        lampTask = Task { [weak self] in
            let item = try? await shop.item(id: id)
            guard !Task.isCancelled, let self, self.selectedID == id else { return }
            self.lampTask = nil
            if let item { self.lampItem = item }
        }
    }

    #if DEBUG
    /// Review only (CheinHost, previews): the route's state with the sample answer.
    func review(_ state: String) async {
        let full = L21CabinetSampleSource.collection(nothingFound: false)
        let list = [L21CabinetCity(name: full.cityName, total: full.total, found: full.found),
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
