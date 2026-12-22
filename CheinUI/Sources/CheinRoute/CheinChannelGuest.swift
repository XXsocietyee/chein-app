import CheinDesign
import SwiftUI

/// A game that appears on the channel page as one more server (city orienteering: its teams, players and activity above the
/// normal channels). The page is `ChannelRoot` in L01Frame, which cannot import a game's module, so the game puts its part
/// here. Without a guest the page is the normal channel tab.
public struct CheinChannelGuest: Identifiable {
    public struct MenuItem: Identifiable {
        public let id: String
        public let title: CheinCopy
        public let isDestructive: Bool
        public let action: @MainActor () -> Void

        public init(id: String, title: CheinCopy, isDestructive: Bool = false, action: @escaping @MainActor () -> Void) {
            self.id = id
            self.title = title
            self.isDestructive = isDestructive
            self.action = action
        }
    }

    /// The `server` value of the page, e.g. `city-game`.
    public let id: String
    public let name: CheinCopy
    /// Paths in CheinAssets, for `CheinPicture`.
    public let icon: String
    public let banner: String
    /// The line under the name, e.g. 23 在玩 · 上海.
    public let subtitle: CheinCopy
    /// Items of the server menu, in order.
    public let menu: [MenuItem]
    /// A tap on the name in the banner; nil: the name is not a button.
    public let info: (@MainActor () -> Void)?
    /// The 邀请 button of the header; nil: no such button.
    public let invite: (@MainActor () -> Void)?
    /// The game's groups, between the search field and the channel list. Hidden while the player searches. The view follows
    /// its own data and presents its own sheets.
    public let groups: @MainActor () -> AnyView

    public init(
        id: String, name: CheinCopy, icon: String, banner: String, subtitle: CheinCopy, menu: [MenuItem] = [],
        info: (@MainActor () -> Void)? = nil, invite: (@MainActor () -> Void)? = nil, groups: @escaping @MainActor () -> AnyView
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.banner = banner
        self.subtitle = subtitle
        self.menu = menu
        self.info = info
        self.invite = invite
        self.groups = groups
    }
}

/// The guests of the channel page. The game sets its guest while its channel is available and sets it again when the
/// subtitle or the menu changes; the page observes `all`.
@MainActor
public final class CheinChannelGuests: ObservableObject {
    public static let shared = CheinChannelGuests()

    @Published public private(set) var all: [CheinChannelGuest] = []

    public init() {}

    public func guest(_ id: String?) -> CheinChannelGuest? {
        all.first { $0.id == id }
    }

    /// Adds the guest, or replaces the one with the same id at its place.
    public func set(_ guest: CheinChannelGuest) {
        if let index = all.firstIndex(where: { $0.id == guest.id }) {
            all[index] = guest
        } else {
            all.append(guest)
        }
    }

    /// Nothing is published when there is no such guest.
    public func remove(_ id: String) {
        guard all.contains(where: { $0.id == id }) else { return }
        all.removeAll { $0.id == id }
    }
}
