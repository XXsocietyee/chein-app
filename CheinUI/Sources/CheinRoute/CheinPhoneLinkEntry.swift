import CheinDesign
import SwiftUI

/// How the phone-link form ended (storyboard `handoff/ACCOUNT-LINK-STORYBOARD-1222.md`, frames 9 to 11).
/// It carries the masked number only.
public enum CheinPhoneLinkResult: Equatable, Sendable {
    case linked(maskedPhone: String, memberChanged: Bool)
    /// Checkout only: the order may use the number that was just verified.
    case payWith(maskedPhone: String)
    /// `reviewOpen`: a support case exists.
    case contactSupport(reviewOpen: Bool)
    /// The join question waited too long.
    case expired
    /// The answer to the join never arrived.
    case signInAgain(maskedPhone: String)
    /// The server has the feature off: hide the entry.
    case unavailable
    /// 取消, or the sign-in ended. Nothing changed.
    case closed
}

public enum CheinPhoneLinkText {
    public static let linked = CheinCopy(zh: "已绑定手机号", en: "Phone number linked")
    public static let expired = CheinCopy(zh: "确认已过期，请重新验证手机号", en: "This took too long. Confirm your number again.")
    public static let unavailable = CheinCopy(zh: "暂时不能绑定手机号", en: "Linking a phone isn't available right now")
    public static let joining = CheinCopy(zh: "合并处理中", en: "Joining accounts")
    public static let signInAgainTitle = CheinCopy(zh: "请重新登录", en: "Sign in again")
    public static func signInAgain(_ masked: String) -> CheinCopy {
        CheinCopy(zh: "没有收到合并结果。请用 \(masked) 重新登录，会进入正确的账号。", en: "We didn't get the result. Sign in again with \(masked) to reach the right account.")
    }
    public static let phone = CheinCopy(zh: "手机号", en: "Phone")
    public static let linkRow = CheinCopy(zh: "绑定手机号", en: "Link a phone number")
    public static let alreadyPurchased = CheinCopy(zh: "已购买本主题", en: "Already purchased")
    public static let keepPlaying = CheinCopy(zh: "继续游玩", en: "Keep playing")
    public static let supportHours = CheinCopy(zh: "客服时间 9:00–21:00", en: "Support hours 9:00–21:00")
    public static func call(_ number: String) -> CheinCopy { CheinCopy(zh: "拨打 \(number)", en: "Call \(number)") }
    public static let copyNumber = CheinCopy(zh: "复制客服电话", en: "Copy support number")
    public static let copied = CheinCopy(zh: "已复制", en: "Copied")
    public static let feedback = CheinCopy(zh: "投诉建议", en: "Feedback")
    public static let gotIt = CheinCopy(zh: "知道了", en: "Got it")

    /// VoiceOver reads a masked number digit by digit in two groups: 138****8001 → "1 3 8, 8 0 0 1".
    public static func spoken(_ masked: String) -> String {
        masked.split(whereSeparator: { !$0.isNumber })
            .map { $0.map(String.init).joined(separator: " ") }
            .joined(separator: ", ")
    }
}

#if DEBUG
/// Review host and previews only. The form lives in L01Frame, which the account and topic lanes cannot import, so
/// `CheinApp.install` sets it. `state` is a page state of #667 (`link-phone`, `link-code-wrong`, …).
@MainActor
public enum CheinPhoneLinkSample {
    public static var form: (@MainActor (_ state: String, _ checkout: Bool, _ finish: @escaping (CheinPhoneLinkResult) -> Void) -> AnyView)?

    public static let maskedPhone = "138****8001"

    /// Page states that open the form at once.
    public static let formStates = [
        "link-phone", "link-phone-filled", "link-confirm", "link-phone-daily", "link-code", "link-code-wrong", "link-code-locked",
        "link-code-daily", "link-code-offline", "link-join", "link-join-empty", "link-both", "link-frozen"
    ]
    /// Page states that show where the person comes back to.
    public static let pageStates = ["link-start", "link-done", "link-done-empty", "link-done-switched", "link-expired", "link-cancelled"]
}
#endif
