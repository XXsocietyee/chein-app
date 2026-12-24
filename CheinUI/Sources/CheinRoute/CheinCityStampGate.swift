import Foundation

/// 今日城市签 (`city-stamp`): the live app answers whether the stamp camera may upload and create a stamp for this
/// account (L04 `l04CityStampEnabled`). Every way into the page asks `CheinCityStampGate.isOpen` first, so a player
/// never writes and shoots and only then reads 暂未开放.
@MainActor public protocol CheinCityStampGateData: AnyObject {
    var cityStampOpen: Bool { get }
}

@MainActor public enum CheinCityStampGate {
    /// True only when the live provider says the stamp may be written, or in previews and unit tests (samples).
    public static var isOpen: Bool {
        if let gate = CheinData.resolve((any CheinCityStampGateData).self) { return gate.cityStampOpen }
        return CheinData.samplesAllowed
    }
}
