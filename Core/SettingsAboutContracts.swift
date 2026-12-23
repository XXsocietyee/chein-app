import Foundation

public struct SettingsAppInformation: Equatable {
    public let displayName: String?
    public let version: String?
    public let build: String?
    /// ICP 备案号 from `QUESTIFY_ICP_FILING` (Info.plist `QuestifyICPFiling`); nil hides the About row.
    public let icpFiling: String?
    public init(info: [String: Any]) {
        func value(_ key: String) -> String? {
            guard let string = info[key] as? String else { return nil }
            let clean = string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty, !clean.contains("$(") else { return nil }
            return clean
        }
        displayName = value("CFBundleDisplayName") ?? value("CFBundleName")
        version = value("CFBundleShortVersionString")
        build = value("CFBundleVersion")
        icpFiling = value("QuestifyICPFiling")
    }
    public static func current(bundle: Bundle = .main) -> Self { Self(info: bundle.infoDictionary ?? [:]) }
}
public struct SettingsSourceAttribution: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let detail: String
    public let sourceURL: String
    /// When set, the about page paints this line and does not offer 复制来源地址.
    /// Lucide at pages/shezhi/about/index.wxml (de13d8e3) is plain text, not a copy control.
    public var plainLine: String? = nil
    public var offersCopy: Bool { plainLine == nil }
    public var copyTitleKey: String { "settingsNative.attribution.copy.\(id)" }
    /// Exact Flutter settings-page attribution; retain offline. No third-party artwork is imported.
    public static let all: [Self] = [
        .init(id: "game-icons", title: "game-icons.net 游戏图标 · Creative Commons BY 3.0（要求署名）",
              detail: "作者：Delapouite、Lorc、Skoll、Sbed、Quoting、Lord Berandas", sourceURL: "https://game-icons.net/"),
        .init(id: "ansimuz", title: "像素城市场景 · Luis Zuno（ansimuz）· CC0 1.0",
              detail: "底图：Synth Cities、Warped City、Warped Miami Synth", sourceURL: "https://ansimuz.itch.io/"),
        // MP pages/shezhi/about/index.wxml: the Lucide block keeps its name and copyright body,
        // then a plain source line. No copy control.
        .init(id: "lucide", title: "Lucide 图标 · ISC License",
              detail: "Lucide Contributors；部分图形源自 Feather · Cole Bemis · MIT License。完整版权与许可声明随图标文件保留。",
              sourceURL: "https://lucide.dev/license",
              plainLine: "来源：lucide.dev · 许可：lucide.dev/license")
    ]
}

/// Credits that are plain lines on pages/shezhi/about. Kept off `SettingsSourceAttribution.all`
/// so the three copyable source rows stay the offline game-icons / ansimuz / Lucide records.
public struct SettingsPlainCreditLine: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let detail: String
    /// pages/shezhi/about/index.wxml long-cang block (de13d8e3). No source address and no copy control.
    public static let longCang = Self(
        id: "longcang",
        title: "龙藏体 Long Cang · SIL Open Font License 1.1",
        detail: "Copyright 2018 The LongCang Project Authors · 设计：ZhongQi。故事正文所用字体。"
    )
}
public enum SettingsSourceContact {
    /// CN source only. Do not silently advertise this contact as a US support service.
    public static func phone(market: RegionalMarket?) -> String? { market == .china ? "15229020419" : nil }

    /// US support e-mail, set by the owner. Empty = the e-mail row is hidden on every page.
    public static let usSupportEmail = ""

    /// QA-414: US players get this address next to the in-app support page; China keeps the phone and gets none.
    /// Nil for China, for an unknown market and while the address is empty or blank.
    public static func email(market: RegionalMarket?, address: String = usSupportEmail) -> String? {
        guard market == .unitedStates else { return nil }
        let clean = address.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty ? nil : clean
    }
}

/// AccountApi.playerCode source response contract. Not a local/generated QR. No service is
/// installed: the source POST can generate/reuse a personal code and needs reviewed access first.
public struct SettingsPlayerCode: Decodable, Equatable {
    public let imageURL: URL
    private enum CodingKeys: String, CodingKey { case qr }
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let raw = try container.decode(String.self, forKey: .qr).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: raw), url.scheme?.lowercased() == "https", url.host != nil,
              url.user == nil, url.password == nil, url.fragment == nil else {
            throw DecodingError.dataCorruptedError(forKey: .qr, in: container, debugDescription: "Personal-code image URL is unavailable or unsafe")
        }
        imageURL = url
    }
}
public enum SettingsUnavailableFeature: String, CaseIterable, Identifiable {
    case locationConsent, marketingConsent, accountDeletion
    public var id: String { rawValue }
    public var titleKey: String { "settingsNative.blocked.\(rawValue).title" }
    public var messageKey: String { "settingsNative.blocked.\(rawValue).message" }
}
