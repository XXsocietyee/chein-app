import SwiftUI

public extension View {
    /// Stable UI-test anchor for one page: a containing accessibility element named `page.<id>`.
    /// `.contain` keeps every child element (and its own identifier) reachable, so nothing changes on screen or for
    /// VoiceOver reading order. Journey tests (`Tests/AppUITests/Journeys`) assert these to prove a page is mounted.
    func cheinPageMarker(_ id: String) -> some View {
        accessibilityElement(children: .contain)
            .accessibilityIdentifier("page.\(id)")
    }
}
