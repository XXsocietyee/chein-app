import Foundation

/// pages/merchant/apply 主理人身份处理 (index.wxml:61-77; utils/merchant-identity-policy.js normalizeOwnedClubs):
/// `api/role/info` → `ownedClubs`. A row that breaks the contract voids the whole list (MP failRoleContract);
/// deleted clubs are skipped; only an active club (status 1) can be handed over.
public enum MerchantOwnedClubHandover {
    /// Localization keys for the status chip, by MP status.
    public static func statusKey(_ status: Int) -> String {
        switch status {
        case 1: return "merchantApply.club.status.active"
        case 0: return "merchantApply.club.status.pending"
        case 2: return "merchantApply.club.status.rejected"
        default: return "merchantApply.club.status.unknown"
        }
    }

    /// nil = the payload breaks the contract (not an array, or a malformed row).
    public static func normalize(_ rows: Any?) -> [MerchantOwnedClubHandoverItem]? {
        guard let rows = rows as? [Any] else { return nil }
        func number(_ value: Any?) -> Int? {
            if let number = value as? NSNumber { let double = number.doubleValue; return double == double.rounded() ? Int(exactly: double) : nil }
            if let text = (value as? String)?.trimmingCharacters(in: .whitespaces), let int = Int(text) { return int }
            return nil
        }
        var clubs: [MerchantOwnedClubHandoverItem] = []
        for raw in rows {
            guard let club = raw as? [String: Any], let id = number(club["id"]), id > 0 else { return nil }
            let rawDel = club["delFlag"]
            let delFlag: Int?
            if rawDel == nil || rawDel is NSNull || (rawDel as? String) == "" { delFlag = 0 } else { delFlag = number(rawDel) }
            guard let delFlag, delFlag == 0 || delFlag == 1, let status = number(club["status"]), (0...2).contains(status) else { return nil }
            if delFlag != 0 { continue }
            let name = (club["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            clubs.append(MerchantOwnedClubHandoverItem(id: id, name: name, statusText: statusKey(status), canTransfer: status == 1))
        }
        return clubs
    }

    /// Reads `ownedClubs` from a role/info envelope; nil when the envelope or list is not trustworthy.
    public static func parse(envelope: [String: Any]) -> [MerchantOwnedClubHandoverItem]? {
        let code = envelope["code"]
        let ok = (code as? Int) == 200 || (code as? String) == "200" || (code as? NSNumber)?.intValue == 200
        guard ok, let data = envelope["data"] as? [String: Any] else { return nil }
        return normalize(data["ownedClubs"])
    }
}

extension MemberHomeService {
    /// Same body-less `api/role/info` POST as `roleInfo`, read for `ownedClubs` only.
    public func ownedClubs(token: String) async throws -> [MerchantOwnedClubHandoverItem] {
        guard AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        let request = try AuthRequestBuilder.makeFormRequest(
            url: configurationBaseURL.appendingPathComponent(MemberRoleInfoReadRoute.path),
            fields: [:], token: token, includesBody: false)
        let (data, status) = try await send(request)
        if status == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(status), data.count <= 256 * 1024,
              let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw APIError.malformedResponse }
        if let code = (envelope["code"] as? NSNumber)?.intValue, code == 401 || code == 2 { throw APIError.unauthorized }
        guard let clubs = MerchantOwnedClubHandover.parse(envelope: envelope) else { throw APIError.malformedResponse }
        return clubs
    }
}

extension MemberHomeSessionReader {
    /// pages/merchant/apply roleGuard snapshot → 主理人身份处理. Needs the same role/info approval as `roleInfo`.
    public func ownedClubs() async throws -> [MerchantOwnedClubHandoverItem] {
        try await readApproved { try await $0.ownedClubs(token: $1) }
    }
}
