import CheinDesign
import CheinRoute
import Foundation

// st-update (ui-1 12-22, design ui1-settings D2): the two rows 设置 gains.
// 登录的设备 (page `signed-in-devices`, lane st-devices) under 隐私与定位, with the number of devices when known;
// 客服记录 (page `support-requests`, lane st-support) under 投诉建议.
// Both only when signed in, when the server offers the feature, and once the page is registered. Without a provider
// (the app has not wired the lane yet) the live app shows neither; previews and CheinHost show the D2 sample.

public enum L15SettingsEntryOffer: Sendable, Equatable {
    /// The server does not offer it (switch off, route answers "not found" / 403 / 409), or it is unknown: no row.
    case hidden
    /// The row is shown; `count` is the number to its right, nil when the server did not send one.
    case offered(count: Int?)
}

/// Registered by the app (`CheinData.register(L15SettingsEntriesData.self, …)`) from the st-devices and st-support
/// clients. Never throws or shows an error: anything but a clear "offered" answer hides the row.
@MainActor public protocol L15SettingsEntriesData: AnyObject {
    /// `POST /api/session/devices/list` → `devices.count` (several mini-program sessions count once, as on that page).
    func settingsSignedInDevices() async -> L15SettingsEntryOffer
    /// `POST /api/support/tickets/list` answers (switch `supportTickets` on; 409 = off). No count on this row.
    func settingsSupportRequests() async -> L15SettingsEntryOffer
}

public struct L15SettingsEntries: Sendable, Equatable {
    public var devices: L15SettingsEntryOffer
    public var support: L15SettingsEntryOffer

    public init(devices: L15SettingsEntryOffer = .hidden, support: L15SettingsEntryOffer = .hidden) {
        self.devices = devices
        self.support = support
    }

    public static let devicesPage = "signed-in-devices"
    public static let supportPage = "support-requests"

    /// D2's sample (登录的设备 4, 客服记录). Previews / CheinHost only.
    public static let sample = L15SettingsEntries(devices: .offered(count: 4), support: .offered(count: nil))

    /// The rule for both rows, as a plain function for tests.
    public static func shows(_ offer: L15SettingsEntryOffer, signedIn: Bool, pageRegistered: Bool) -> Bool {
        guard signedIn, pageRegistered, case .offered = offer else { return false }
        return true
    }

    /// The text right of 登录的设备: the count when the server sent one (a negative or zero count shows nothing).
    public static func countText(_ offer: L15SettingsEntryOffer) -> String? {
        guard case .offered(let count?) = offer, count > 0 else { return nil }
        return String(count)
    }
}

@MainActor enum L15SettingsEntriesSource {
    static var data: L15SettingsEntriesData? { CheinData.resolve(L15SettingsEntriesData.self) }

    /// Live: both answers from the provider. No provider: the D2 sample where samples are allowed, else nothing.
    static func load() async -> L15SettingsEntries {
        guard let data else { return CheinData.samplesAllowed ? .sample : L15SettingsEntries() }
        async let devices = data.settingsSignedInDevices()
        async let support = data.settingsSupportRequests()
        return await L15SettingsEntries(devices: devices, support: support)
    }

    /// A row links only to a page some lane has registered, so it is never a dead end.
    static func registered(_ page: String) -> Bool {
        CheinRoute.canOpen(page) || CheinData.samplesAllowed && data == nil
    }
}
