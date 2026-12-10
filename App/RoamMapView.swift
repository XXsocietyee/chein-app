import SwiftUI

/// Presentation-only adapter. Coordinates, including player approximations, come
/// unchanged from the supplied read results. Map movement never reads or uploads.
struct RoamMapView: View {
    @Environment(\.locale) private var locale
    let area: RoamSearchArea
    let items: [RoamMapItem]
    var selectedID: String? = nil
    var interactionID: AnyHashable? = nil
    var fillsHeight = false
    /// Fog scrim over the map; nil (the default) leaves the map exactly as before.
    var fog: FogPresentation? = nil
    var reveal: RevealChoreographer? = nil
    /// Last point of the previous walk (`_syncSparkCircles` footprint circle). Nil draws nothing.
    var footprintHighlight: RoamCoordinate? = nil
    let onSelect: (RoamMapItem) -> Void
    private var pins: [SearchMapPin] {
        items.compactMap { item in
            guard let coordinate = item.coordinate else { return nil }
            return SearchMapPin(id: item.id,
                title: pinTitle(item),
                coordinate: coordinate, symbol: item.symbol, category: item.pinCategory)
        }
    }
    /// MP marker callout: `演示点 · 非真实` plus the name. Real pins keep their name.
    private func pinTitle(_ item: RoamMapItem) -> String {
        let name = item.title.isEmpty ? appLocalized("roam.unnamed", locale: locale) : item.title
        if case .place(let place) = item, place.isDemoBrowse {
            return appLocalized("roam.demo.markerPrefix", locale: locale) + name
        }
        return name
    }
    var body: some View {
        QuestifyDensityMap(area: area, pins: pins, selectedID: selectedID,
            mapHeight: 270, initialSpan: 0.045, interactionID: interactionID, pinIdentifierPrefix: "roam.pin.",
            pinHint: { id in
                if let item = items.first(where: { $0.id == id }) { return Text(item.kindLabel) }
                return Text("")
            }, onSelect: { id in
                // Never infer a business target from a cluster anchor or array order.
                let matches = items.filter { $0.id == id && $0.coordinate != nil }
                guard matches.count == 1, let item = matches.first else { return }
                onSelect(item)
            }, fillsHeight: fillsHeight, fog: fog, reveal: reveal, footprintHighlight: footprintHighlight)
            .accessibilityIdentifier("roam.map")
    }
}

extension RoamMapItem {
    /// MP pin artwork applies to places; routes, events and players keep their symbol markers.
    var pinCategory: RoamPinCategory? {
        if case .place(let place) = self { return RoamPinCategory(place: place) }
        return nil
    }
}
