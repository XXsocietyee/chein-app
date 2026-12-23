import Foundation
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// What the support sheets may offer this player now.
public struct CheinSupportContact: Equatable, Sendable {
    /// The operator's phone line (`CheinSupportLine.display`).
    public var phone: Bool
    /// The support e-mail address; nil hides the e-mail row.
    public var email: String?
    /// The in-app support conversation.
    public var chat: Bool

    public init(phone: Bool, email: String? = nil, chat: Bool) {
        self.phone = phone
        self.email = email
        self.chat = chat
    }

    /// The review host and the approved pictures: phone and chat, no e-mail.
    public static let sample = CheinSupportContact(phone: true, email: nil, chat: true)

    /// One row of a support sheet, in the order the sheets draw them.
    public enum Row: Hashable, Identifiable, Sendable {
        case chat
        case phone
        case email(String)
        case complaint

        public var id: String {
            switch self {
            case .chat: return "chat"
            case .phone: return "phone"
            case .email: return "email"
            case .complaint: return "complaint"
            }
        }
    }

    /// The rows this player may use: 在线客服, the phone, 邮箱支持, then 投诉建议 (`complaint`, always there).
    public var rows: [Row] {
        var list: [Row] = []
        if chat { list.append(.chat) }
        if phone { list.append(.phone) }
        if let email, !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { list.append(.email(email)) }
        list.append(.complaint)
        return list
    }
}

/// The operator's support line, as published in the privacy policy and terms (Shanghai Chengyin Technology Co., Ltd.).
public enum CheinSupportLine {
    public static let digits = "15229020419"
    public static let display = "152 2902 0419"

    /// Set by the app with its live data: read on every draw, so a changed store account counts at once.
    /// Nil (review host, previews, tests): `CheinSupportContact.sample`.
    @MainActor public static var source: (@MainActor () -> CheinSupportContact)?

    /// What the support sheets draw.
    @MainActor public static var contact: CheinSupportContact {
        source?() ?? .sample
    }

    /// Opens the system call prompt; `failed` runs where the device cannot place the call.
    @MainActor
    public static func call(failed: @escaping @MainActor () -> Void) {
        #if canImport(UIKit)
        guard let url = URL(string: "tel://" + digits) else { failed(); return }
        UIApplication.shared.open(url) { opened in
            if !opened { Task { @MainActor in failed() } }
        }
        #else
        failed()
        #endif
    }
}

/// 邮箱支持: a mailto link with the address only (no subject, no body).
public enum CheinSupportMail {
    public static func url(_ address: String) -> URL? {
        let clean = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = clean
        return parts.url
    }

    @MainActor public static func open(_ address: String) {
        guard let url = url(address) else { return }
        #if canImport(UIKit)
        UIApplication.shared.open(url)
        #elseif canImport(AppKit)
        NSWorkspace.shared.open(url)
        #endif
    }
}
