import SwiftUI
import CheinRoute

/// DELETE THIS FILE when lane city-channel (#758) makes its channel sheet public.
///
/// The 消息 screen opens the channel from the team strip and from 找人一起玩 (BRIEF-5). The sheet, `L19CityChannel`, is
/// internal to L19Games, and only the bar button (`L19CityChannelButton`) can open it today. Until #758 adds
/// `public init(visit:close:signIn:)` to it, this returns nil and the screen leaves both entries out (the channel button in
/// the bar still opens it). When it lands, replace the body with
/// `AnyView(L19CityChannel(visit: visit, close: close, signIn: signIn))` and move it into CheinCityMessagesScreen.swift.
@MainActor
enum CheinCityScreensPending {
    static func channelSheet(visit: CheinCityShell.Visit, close: @escaping () -> Void, signIn: @escaping () -> Void) -> AnyView? {
        nil
    }

    static var opensChannel: Bool { false }
}
