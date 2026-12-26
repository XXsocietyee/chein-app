import CheinDesign

/// The phone country of the sign-in form: its label, dial code, validation, formatting and SMS copy. The host says which
/// ones can be chosen and which one is shown.
public struct L01PhoneRegion: Sendable {
    public let id: String
    let name: CheinCopy
    public let dialCode: String
    public let rule: CheinFieldRule
    /// The message under an incomplete number.
    let invalid: CheinCopy
    let smsNote: CheinCopy
    /// The field's text while typing.
    let typing: @Sendable (String) -> String
    /// The number as read back on the confirm card and the code step.
    let display: @Sendable (String) -> String

    /// `+86 138 0000 0000`
    public func full(_ raw: String) -> String { dialCode + " " + display(raw) }

    private static let elevenDigits = CheinCopy(zh: "请输入 11 位手机号", en: "Enter an 11-digit phone number")

    public static let mainlandChina = L01PhoneRegion(
        id: "CN",
        name: CheinCopy(zh: "中国大陆", en: "Mainland China"),
        dialCode: "+86",
        rule: CheinFieldRule(pattern: .mobile, message: elevenDigits),
        invalid: elevenDigits,
        smsNote: CheinCopy(zh: "我们会发送一条短信验证码，可能产生运营商短信费用。", en: "We'll send a text with a code; carrier fees may apply."),
        typing: { $0 },
        display: { L01SignInForm.grouped($0) }
    )

    /// `typing` is the app's US formatter: `(415) 555-0132`. The rule reads that text (area code and exchange start 2-9).
    public static func unitedStates(typing: @escaping @Sendable (String) -> String) -> L01PhoneRegion {
        let invalid = CheinCopy(zh: "请输入 10 位美国手机号", en: "Enter a 10-digit US phone number")
        return L01PhoneRegion(
            id: "US",
            name: CheinCopy(zh: "美国", en: "United States"),
            dialCode: "+1",
            rule: CheinFieldRule(pattern: .custom("^\\([2-9][0-9]{2}\\) [2-9][0-9]{2}-[0-9]{4}$"), message: invalid),
            invalid: invalid,
            smsNote: CheinCopy(zh: "我们会发送一条短信验证码，可能产生短信和流量费用。", en: "We'll text you a code. Message and data rates may apply."),
            typing: typing,
            display: typing
        )
    }
}
