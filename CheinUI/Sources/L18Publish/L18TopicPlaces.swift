import CheinRoute
import Combine
import Foundation

// publish-topic · 节点地点: live place search for the stop sheet, and the route's one country.

extension L18PublishPlace {
    /// `failed(message:)` of `l18SearchPlaces` when the device has no connection (网络异常).
    public static let networkFailure = "network"

    /// ISO 3166 alpha-2 as the server wants it: exactly two capital ASCII letters, otherwise nil. Nothing is guessed.
    public static func normalizedCountry(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let scalars = Array(raw.unicodeScalars)
        guard scalars.count == 2, scalars.allSatisfy({ $0.value >= 65 && $0.value <= 90 }) else { return nil }
        return raw
    }

    /// True when this result carries a usable map position (both numbers present and in range, not 0, 0).
    var hasCoordinates: Bool {
        L18TopicPlaces.usable(latitude: latitude, longitude: longitude)
    }
}

enum L18TopicPlaces {
    static func usable(latitude: Double?, longitude: Double?) -> Bool {
        guard let latitude, let longitude, latitude.isFinite, longitude.isFinite else { return false }
        return latitude != 0 && longitude != 0 && (-90...90).contains(latitude) && (-180...180).contains(longitude)
    }

    /// The decimal text `ProjectEditNode` expects: Swift's shortest exact form of the MapKit number (no rounding).
    static func text(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "" }
        return String(value)
    }
}

extension L18TopicStop {
    /// `ProjectEditNode.latitude` / `.longitude`: empty when no place was picked for this stop.
    public var latitudeText: String { hasCoordinates ? L18TopicPlaces.text(latitude) : "" }
    public var longitudeText: String { hasCoordinates ? L18TopicPlaces.text(longitude) : "" }

    public var hasCoordinates: Bool { L18TopicPlaces.usable(latitude: latitude, longitude: longitude) }
}

extension L18TopicDraft {
    /// Country codes of the stops that have coordinates, first appearance first. Stops without a code are left out.
    public var stopCountryCodes: [String] {
        var codes: [String] = []
        for chapter in chapters {
            for stop in chapter.stops where stop.hasCoordinates {
                if let code = stop.countryCode, !codes.contains(code) { codes.append(code) }
            }
        }
        return codes
    }

    /// The one country of the route: the code every stop with coordinates shares. Nil when no stop has coordinates,
    /// when one of them has no code, or when they differ (`mixedCountries`). Sent by the route-country call.
    public var countryCode: String? {
        let codes = stopCountryCodes
        guard codes.count == 1 else { return nil }
        for chapter in chapters {
            for stop in chapter.stops where stop.hasCoordinates && stop.countryCode == nil { return nil }
        }
        return codes[0]
    }

    /// Stops with coordinates lie in more than one country; the page refuses to send.
    public var mixedCountries: Bool { stopCountryCodes.count > 1 }
}

/// The stop sheet's place search: starts when typing pauses, cancels the older search, and never lets an older
/// answer replace a newer one (each answer is checked against the latest ticket).
@MainActor
final class L18TopicPlaceSearch: ObservableObject {
    enum Phase: Equatable {
        case idle
        case searching
        case loaded([L18PublishPlace])
        case empty
        case failed(network: Bool)
    }

    typealias Search = @MainActor (String) async -> CheinLoad<[L18PublishPlace]>

    @Published private(set) var phase: Phase = .idle
    /// The query the current phase belongs to (trimmed).
    @Published private(set) var query: String = ""
    private var task: Task<Void, Never>?
    private var ticket = 0
    /// Searches that ran to the end (answered or dropped as outdated). Tests wait on it.
    private(set) var finished = 0
    let pause: UInt64

    /// `pause` in nanoseconds (about 400 ms while typing).
    init(pause: UInt64 = 400_000_000) {
        self.pause = pause
    }

    var places: [L18PublishPlace] {
        if case .loaded(let rows) = phase { return rows }
        return []
    }

    func update(_ text: String, search: @escaping Search) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == query, phase != .idle, !isFailed { return }
        start(trimmed, search: search)
    }

    /// 重试: the same query again, without the typing pause.
    func retry(search: @escaping Search) {
        start(query, search: search, wait: false)
    }

    func cancel() {
        ticket += 1
        task?.cancel()
        task = nil
        query = ""
        phase = .idle
    }

    private var isFailed: Bool {
        if case .failed = phase { return true }
        return false
    }

    private func start(_ trimmed: String, search: @escaping Search, wait: Bool = true) {
        ticket += 1
        let mine = ticket
        task?.cancel()
        query = trimmed
        guard !trimmed.isEmpty else {
            task = nil
            phase = .idle
            return
        }
        phase = .searching
        let pause = wait ? self.pause : 0
        task = Task { @MainActor [weak self] in
            if pause > 0 {
                try? await Task.sleep(nanoseconds: pause)
            }
            guard let self else { return }
            guard !Task.isCancelled, mine == self.ticket else {
                self.finished += 1
                return
            }
            let result: CheinLoad<[L18PublishPlace]> = await search(trimmed)
            self.finished += 1
            self.accept(result, ticket: mine)
        }
    }

    /// Applies an answer only when it belongs to the latest search.
    func accept(_ result: CheinLoad<[L18PublishPlace]>, ticket answered: Int) {
        guard answered == ticket else { return }
        switch result {
        case .loaded(let rows):
            let usable = rows.filter(\.hasCoordinates)
            phase = usable.isEmpty ? .empty : .loaded(usable)
        case .empty:
            phase = .empty
        case .failed(let message):
            phase = .failed(network: message == L18PublishPlace.networkFailure)
        case .loading:
            phase = .searching
        }
        task = nil
    }
}
