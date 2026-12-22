#if DEBUG
import CheinRoute
import Foundation
import SwiftUI

/// The live channel page with scripted answers: `channel` states `live` (a club) and `live-dm` (消息) in CheinHost and
/// previews, beside the approved page's `normal` and `dm`. The app itself never shows it.
struct U3ChannelLiveSampleRoot: View {
    init() {
        U3ChannelLiveStore.shared.source = { U3ChannelLiveSample.shared }
    }

    var body: some View { U3ChannelLiveRoot() }
}

@MainActor
private final class U3ChannelLiveSample: U3ChannelLiveData {
    static let shared = U3ChannelLiveSample()

    let isSignedIn = true
    let accountKey = "sample"

    private var list: [U3ChannelLiveChat] = {
        func row(_ id: Int, _ kind: U3ChannelLiveChat.Kind, _ title: String, club: String? = nil, main: Bool = false, minutes: Double,
                 unread: Int = 0, muted: Bool = false) -> U3ChannelLiveChat {
            U3ChannelLiveChat(id: id, kind: kind, title: title, clubID: club, isClubMain: main, at: Date(timeIntervalSinceNow: -minutes * 60),
                              unread: unread, muted: muted, canRemove: kind == .direct || kind == .system)
        }
        return [
            row(1, .group, "外滩夜行俱乐部", club: "101", main: true, minutes: 27, unread: 1),
            row(2, .group, "集合点", club: "101", minutes: 40, unread: 1),
            row(3, .group, "照片墙", club: "101", minutes: 90, muted: true),
            row(4, .group, "苏州河摄影社", club: "102", main: true, minutes: 600),
            row(5, .direct, "阿柚", minutes: 26, unread: 2),
            row(6, .team, "二队 · 外滩夜行", minutes: 42, unread: 4),
            row(7, .system, "", minutes: 580, unread: 1),
            row(8, .direct, "林野", minutes: 1500, muted: true),
            row(9, .merchant, "老码头咖啡", minutes: 4400)
        ]
    }()

    func clubs() async -> U3ChannelLiveRead<[U3ChannelLiveClub]> {
        .loaded([
            U3ChannelLiveClub(id: "101", name: "外滩夜行俱乐部", members: 26, logo: Self.picture("fe-night.jpg"), cover: Self.picture("fe-night.jpg")),
            U3ChannelLiveClub(id: "102", name: "苏州河摄影社", members: 58, logo: Self.picture("shanghai-slice.jpg"), cover: Self.picture("shanghai-slice.jpg")),
            U3ChannelLiveClub(id: "103", name: "寻味城市小队", members: 12, logo: nil, cover: nil)
        ])
    }

    func chats() async -> U3ChannelLiveRead<[U3ChannelLiveChat]> { .loaded(list) }

    func markRead(chatID: Int) async -> Bool { edit(chatID) { $0.unread = 0 } }
    func setMuted(_ muted: Bool, chatID: Int) async -> Bool { edit(chatID) { $0.muted = muted } }
    func remove(chatID: Int) async -> Bool {
        list.removeAll { $0.id == chatID }
        return true
    }

    private func edit(_ id: Int, _ change: (inout U3ChannelLiveChat) -> Void) -> Bool {
        guard let index = list.firstIndex(where: { $0.id == id }) else { return false }
        change(&list[index])
        return true
    }

    /// A bundled picture by address, so the page loads it the way it loads a server's.
    private static func picture(_ path: String) -> URL? {
        Bundle.main.url(forResource: "CheinUI_CheinAssets", withExtension: "bundle").flatMap(Bundle.init(url:))?
            .url(forResource: path, withExtension: nil, subdirectory: "assets")
    }
}

#Preview("channel live") {
    L01FrameShell(page: "channel", state: "live")
}

#Preview("channel live, messages") {
    L01FrameShell(page: "channel", state: "live-dm")
}
#endif
