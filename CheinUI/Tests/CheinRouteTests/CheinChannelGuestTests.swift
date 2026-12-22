import CheinDesign
import SwiftUI
import Testing
@testable import CheinRoute

@MainActor
@Suite("Guests of the channel page")
struct CheinChannelGuestTests {
    private func guest(_ id: String, playing: Int = 1) -> CheinChannelGuest {
        CheinChannelGuest(
            id: id, name: CheinCopy(zh: "城市定向", en: "City Orienteering"), icon: "icon.webp", banner: "banner.webp",
            subtitle: CheinCopy(zh: "\(playing) 在玩", en: "\(playing) playing"), groups: { AnyView(EmptyView()) }
        )
    }

    @Test("No guest: the page finds nothing for any server")
    func empty() {
        let guests = CheinChannelGuests()
        #expect(guests.all.isEmpty)
        #expect(guests.guest("city-game") == nil)
        #expect(guests.guest(nil) == nil)
    }

    @Test("Setting a guest again replaces it at its place")
    func replaces() {
        let guests = CheinChannelGuests()
        guests.set(guest("city-game"))
        guests.set(guest("other"))
        guests.set(guest("city-game", playing: 23))
        #expect(guests.all.map(\.id) == ["city-game", "other"])
        #expect(guests.guest("city-game")?.subtitle.en == "23 playing")
    }

    @Test("Removing publishes only when there was such a guest")
    func removes() {
        let guests = CheinChannelGuests()
        guests.set(guest("city-game"))
        var published = 0
        let watch = guests.objectWillChange.sink { published += 1 }
        guests.remove("other")
        #expect(published == 0)
        guests.remove("city-game")
        #expect(published == 1)
        #expect(guests.all.isEmpty)
        watch.cancel()
    }
}
