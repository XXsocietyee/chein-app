#if canImport(UIKit)
import Foundation
import SRCore
import SRStory

extension SRPassportContent {
    static func completed(run: RunState?, page: StoryRunPage, ending: StoryEnding) -> Self? {
        let lines = ending.blocks.compactMap { block -> String? in
            if case .text(let line) = block.kind { return line }
            return nil
        }
        guard let data = RunPassport(run, sessionID: page.run, ending: lines.joined(separator: "\n")) else { return nil }
        let stops = page.routeStops.filter(\.isDone).map { stop -> Stop in
            var point: CGPoint?
            if stop.hasPosition, let lat = stop.latitude, let lng = stop.longitude {
                point = CGPoint(x: lng, y: -lat)
            }
            return Stop(name: stop.name, day: "", photo: nil, point: point)
        }
        let names = page.tools?.bag?.items.filter { !$0.waiting }.map(\.name)
            ?? run?.items.filter { $0.in == .bag }.map(\.name) ?? []
        let items = names.filter { !$0.isEmpty }.prefix(12).map { Item(name: $0, picture: nil) }
        return Self(title: page.title, city: "", number: data.serial, date: data.date, echo: data.said,
                    start: [], end: [], kilometres: nil, stops: stops, items: items, dice: data.dice,
                    ending: data.ending, sticker: nil)
    }
}
#endif
