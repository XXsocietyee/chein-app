import Foundation

/// Public share links, built from `QUESTIFY_SHARE_BASE_URL` (Info.plist `QuestifyShareBaseURL`).
/// Empty, unexpanded or non-https: `base` is nil and every copy-link action stays hidden.
public enum CheinShareLink {
    public static var base: URL? { parse(Bundle.main.infoDictionary?["QuestifyShareBaseURL"] as? String) }

    public static var isAvailable: Bool { base != nil }

    /// The base joined with `path` ("" is the base itself); nil when no base is set.
    public static func link(_ path: String = "") -> String? {
        guard let base else { return nil }
        let root = base.absoluteString.hasSuffix("/") ? String(base.absoluteString.dropLast()) : base.absoluteString
        let tail = path.hasPrefix("/") ? String(path.dropFirst()) : path
        return tail.isEmpty ? root : root + "/" + tail
    }

    static func parse(_ raw: String?) -> URL? {
        guard let clean = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !clean.isEmpty, !clean.contains("$("),
              let url = URL(string: clean), url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else { return nil }
        return url
    }
}
