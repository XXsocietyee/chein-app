import Foundation

// u3b · invite-resume (handoff/u3b/invite-resume.md): reads a pasted invitation.
// Accepts our own links only — team `/j/<code>`, invitation `/e/<token>`, theme `/t/<id>` — also inside a longer pasted
// text, and a bare team code. Hosts come from the link configuration (the App passes `AppSession.verifiedLinkOrigins()`,
// the same origins `AppUniversalLinkRouter` checks); no domain is written here. Reading grants nothing: the lookup and
// the join keep their own sign-in and server checks.

/// One invitation link the app can open.
public struct U3InviteResumeLink: Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable {
        /// `/j/<code>` or a bare join code.
        case team
        /// `/e/<token>`: an invitation to an event.
        case event
        /// `/t/<id>`: a theme (topic).
        case theme
    }

    public let kind: Kind
    /// The normalised code, token or id.
    public let value: String

    public init(kind: Kind, value: String) {
        self.kind = kind
        self.value = value
    }

    /// Longest pasted text that is read (the universal-link router caps a URL at 8192 bytes; a share text is shorter).
    public static let maxInput = 4096

    /// The first of our links in `text`, or a bare team code when the text holds nothing link-like. Nil = not ours.
    /// `hosts` may be bare host names or origins (`https://<host>`), as `AppSession.verifiedLinkOrigins()` returns them.
    public static func read(_ text: String, hosts: Set<String>) -> U3InviteResumeLink? {
        let known = normalizedHosts(hosts)
        let input = String(text.prefix(maxInput))
        let found = candidates(in: input, hosts: known)
        for candidate in found {
            if let link = parse(candidate, hosts: known) { return link }
        }
        // A foreign link next to six letters is still a foreign link: only a text with no link at all is read as a code.
        guard found.isEmpty, let code = teamCode(input) else { return nil }
        return U3InviteResumeLink(kind: .team, value: code)
    }

    /// `https://Links.Example/` → `links.example`. Anything that is not a plain host name is dropped.
    public static func normalizedHosts(_ raw: Set<String>) -> Set<String> {
        var out: Set<String> = []
        for entry in raw {
            var host = entry.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if host.hasPrefix("https://") { host.removeFirst("https://".count) }
            while host.hasSuffix("/") { host.removeLast() }
            guard !host.isEmpty, host.contains("."), !host.hasPrefix("."), !host.hasSuffix("."), !host.contains(".."),
                  host.unicodeScalars.allSatisfy({ isHostScalar($0) }) else { continue }
            out.insert(host)
        }
        return out
    }

    /// Mirror of `TeamInviteQRView.normalizeJoinCode` (Core/PlayerGapRoutes.swift): six-character codes are
    /// case-insensitive; the two legacy forms (22 url-safe, 32 hex) still pass.
    static func teamCode(_ text: String) -> String? {
        let code = text.filter { !$0.isWhitespace }
        let six = Set("23456789ABCDEFGHJKMNPQRSTUVWXYZ")
        if code.count == 6, code.uppercased().allSatisfy({ six.contains($0) }) { return code.uppercased() }
        if code.count == 22, code.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }) { return code }
        if code.count == 32, code.allSatisfy({ $0.isHexDigit }) { return code.lowercased() }
        return nil
    }

    /// An invitation token: 1–64 url-safe characters.
    static func eventToken(_ raw: String) -> String? {
        guard (1...64).contains(raw.count),
              raw.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }) else { return nil }
        return raw
    }

    /// A theme id: 1–18 digits, positive, no leading zero (as `AppUniversalLinkRouter.content(segments:)`).
    static func themeID(_ raw: String) -> String? {
        guard (1...18).contains(raw.count), raw.allSatisfy({ $0.isASCII && $0.isNumber }),
              let id = Int(raw), id > 0, String(id) == raw else { return nil }
        return raw
    }

    /// Link-like runs in a text: anything that starts with a scheme (`http://`, `https://`), or one of our hosts followed
    /// by `/` (share texts often drop the scheme). A run ends at the first character a URL cannot hold, so a link glued
    /// to Chinese text ("…https://h/j/ABCDEF点开") is cut at the Chinese.
    static func candidates(in text: String, hosts: Set<String>) -> [String] {
        let chars = Array(text)
        var out: [String] = []
        var i = 0
        while i < chars.count {
            guard startsCandidate(chars, at: i, hosts: hosts) else { i += 1; continue }
            var j = i
            while j < chars.count, isURLCharacter(chars[j]) { j += 1 }
            var run = String(chars[i..<j])
            while let last = run.last, ".,;:!?)]}'\"".contains(last) { run.removeLast() }
            out.append(run)
            i = max(j, i + 1)
        }
        return out
    }

    static func parse(_ candidate: String, hosts: Set<String>) -> U3InviteResumeLink? {
        let lower = candidate.lowercased()
        let full = lower.hasPrefix("https://") || lower.hasPrefix("http://") ? candidate : "https://" + candidate
        guard let parts = URLComponents(string: full), parts.scheme?.lowercased() == "https",
              let host = parts.host?.lowercased(), hosts.contains(host),
              parts.user == nil, parts.password == nil, parts.port == nil else { return nil }
        let segments = parts.path.split(separator: "/").map(String.init)
        guard segments.count == 2 else { return nil }
        switch segments[0].lowercased() {
        case "j": return teamCode(segments[1]).map { U3InviteResumeLink(kind: .team, value: $0) }
        case "e": return eventToken(segments[1]).map { U3InviteResumeLink(kind: .event, value: $0) }
        case "t": return themeID(segments[1]).map { U3InviteResumeLink(kind: .theme, value: $0) }
        default: return nil
        }
    }

    private static func startsCandidate(_ chars: [Character], at i: Int, hosts: Set<String>) -> Bool {
        if hasPrefix(chars, at: i, "https://") || hasPrefix(chars, at: i, "http://") { return true }
        if i > 0, let previous = chars[i - 1].unicodeScalars.first, chars[i - 1].unicodeScalars.count == 1,
           isHostScalar(previous) || previous == "/" || previous == "@" { return false }
        return hosts.contains { hasPrefix(chars, at: i, $0 + "/") }
    }

    private static func hasPrefix(_ chars: [Character], at i: Int, _ prefix: String) -> Bool {
        let p = Array(prefix)
        guard i + p.count <= chars.count else { return false }
        for k in 0..<p.count where chars[i + k].lowercased() != p[k].lowercased() { return false }
        return true
    }

    private static func isURLCharacter(_ c: Character) -> Bool {
        guard c.isASCII, !c.isWhitespace else { return false }
        return c.isLetter || c.isNumber || "-._~:/?#[]@!$&'()*+,;=%".contains(c)
    }

    private static func isHostScalar(_ s: Unicode.Scalar) -> Bool {
        (97...122).contains(s.value) || (65...90).contains(s.value) || (48...57).contains(s.value) || s == "-" || s == "."
    }
}
