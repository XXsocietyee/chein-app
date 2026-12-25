import CheinDesign
import CheinRoute
import SwiftUI

/// Prototype `zzzzz-forms-1219g` login states (`P.fk.wrap('login', …)`): sample input for the CheinHost / #Preview
/// state path only — the host's live form never reads these.
/// normal → f-empty, submitting → f-loading, error → f-error; code / code-filled / code-error / code-loading are the
/// 输入验证码 step drawn as f-focused / f-filled / f-error / f-loading; consent is the 开始之前 page.
enum L01LoginFixture {
    static func phone(for state: String) -> String {
        #if DEBUG
        switch state {
        case "f-focused": return "138 0000"
        case "f-error", "error": return "138 0000 00"
        case "f-filled", "f-loading", "submitting": return "138 0000 0000"
        case _ where isCodeStep(state) || isPassword(state): return "138 0000 0000"
        default: return ""
        }
        #else
        return ""
        #endif
    }

    static func code(for state: String) -> String {
        switch state {
        case "code": return "48"
        case "code-filled", "code-error", "code-loading": return "482913"
        default: return ""
        }
    }

    /// The phone step while the server offers a password: the code form with the switch, then the password filled in, wrong
    /// and locked. Release has none.
    static var passwordStates: [String] {
        #if DEBUG
        return ["password-offered", "password", "password-error", "password-locked"]
        #else
        return []
        #endif
    }
    static func offersPassword(_ state: String) -> Bool { passwordStates.contains(state) }
    static func isPassword(_ state: String) -> Bool { offersPassword(state) && state != "password-offered" }
    static func password(for state: String) -> String {
        #if DEBUG
        return isPassword(state) && state != "password-error" ? "sample-text" : ""
        #else
        return ""
        #endif
    }

    static func isCodeStep(_ state: String) -> Bool {
        ["code", "code-filled", "code-error", "code-loading"].contains(state)
    }

    /// `FK.otp({ wait })`: 57 s left while typing, 0 (重新发送 live) once the code is in; a real send restarts 60 s.
    static func resendWait(for state: String) -> Int {
        switch state {
        case "code": return 57
        case "code-filled", "code-error", "code-loading": return 0
        default: return 60
        }
    }
}

/// `login@consent` (`consentHtml`): 开始之前 — what Chein uses and why, the three documents, 同意并继续 → the phone step.
struct L01LoginConsent: View {
    @Environment(\.cheinLang) private var lang
    let onBack: () -> Void
    let onDocument: (String) -> Void
    let onAgree: () -> Void

    var body: some View {
        CheinConsentPage(
            title: CheinCopy(zh: "开始之前", en: "Before you start").text(lang),
            subtitle: CheinCopy(zh: "城瘾需要你的同意才能使用这些信息", en: "Chein needs your consent to use this information").text(lang),
            items: [
                CheinConsentItem(
                    id: "location", systemImage: "mappin", tint: CheinPaper.seal,
                    title: CheinCopy(zh: "位置", en: "Location").text(lang),
                    body: CheinCopy(zh: "首页城市、附近内容、到点打卡、现场玩法和漫游记录。只有你开启共享，其他玩家才能看到；可随时关闭。", en: "Home city, nearby results, check-ins, on-site play and roam records. Other players see it only if you turn on sharing. Turn it off any time.").text(lang)
                ),
                CheinConsentItem(
                    id: "phone", systemImage: "iphone", tint: CheinPaper.tileGreen,
                    title: CheinCopy(zh: "手机号", en: "Phone number").text(lang),
                    body: CheinCopy(zh: "登录和活动当天联系。不会展示给其他玩家。", en: "Sign-in and contact on event day. Never shown to other players.").text(lang)
                ),
                CheinConsentItem(
                    id: "minor", systemImage: "checkmark.shield.fill", tint: CheinPaper.tileOchre,
                    title: CheinCopy(zh: "未成年人保护", en: "Protecting minors").text(lang),
                    body: L01AgeCopy.consentMinor(CheinAgeGate.current).text(lang)
                )
            ],
            documents: [
                CheinConsentDocument(id: "legal", title: CheinCopy(zh: "用户服务协议", en: "Terms of Service").text(lang)),
                CheinConsentDocument(id: "privacy", title: CheinCopy(zh: "隐私政策", en: "Privacy Policy").text(lang)),
                CheinConsentDocument(id: "minor-mode", title: CheinCopy(zh: "儿童个人信息保护规则", en: "Children's Personal Information Rules").text(lang))
            ],
            legal: CheinCopy(zh: "点「同意并继续」即表示你已阅读并同意以上文件", en: "Tapping “Agree and continue” means you have read and agree to the documents above").text(lang),
            agree: CheinCopy(zh: "同意并继续", en: "Agree and continue").text(lang),
            decline: CheinCopy(zh: "暂不同意", en: "Not now").text(lang),
            onDocument: { onDocument($0.id) },
            onAgree: onAgree,
            onDecline: onBack
        )
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack {
                CheinBackButton(action: onBack)
                Spacer()
            }
            .padding(.horizontal, CheinRadius.xs)
        }
        .accessibilityIdentifier("auth.consent")
    }
}

/// Age-gate copy driven by the per-market age policy (`CheinAgeGate`, from Core `AgePolicy`).
/// Phase 1 (teen access off, minimum age 18) renders exactly the shipped strings; the consent row says the same as
/// the gate and as LegalCopy §10. The phase-2 strings are drafts pending legal review
/// (handoff/AGE-POLICY-PHASE2-LEGAL-DRAFT.md) and never show while teen access is off.
enum L01AgeCopy {
    static func question(_ gate: CheinAgeGate) -> CheinCopy {
        CheinCopy(zh: "你已年满 \(gate.minimumAge) 周岁吗？", en: "Are you \(gate.minimumAge) or older?")
    }

    static func confirm(_ gate: CheinAgeGate) -> CheinCopy {
        CheinCopy(zh: "已满 \(gate.minimumAge) 周岁", en: "I'm \(gate.minimumAge) or older")
    }

    static func decline(_ gate: CheinAgeGate) -> CheinCopy {
        CheinCopy(zh: "未满 \(gate.minimumAge) 周岁", en: "I'm under \(gate.minimumAge)")
    }

    static func audience(_ gate: CheinAgeGate) -> CheinCopy {
        CheinCopy(zh: "城瘾目前只面向 \(gate.minimumAge) 周岁及以上的用户。", en: "Chein is currently for people \(gate.minimumAge) and older.")
    }

    /// The line on the closed page. Someone who did not share may well be an adult: the line says what is needed, and after
    /// asking again where to turn it on (Apple: Settings › [your name] › Personal Information › Age Range for Apps).
    static func closed(_ gate: CheinAgeGate, notShared: Bool, askedAgain: Bool) -> CheinCopy {
        guard notShared else { return audience(gate) }
        return askedAgain
            ? CheinCopy(zh: "请在「设置 › 你的姓名 › 个人信息 › App 年龄范围」中开启共享。",
                        en: "Turn on sharing in Settings › your name › Personal Information › Age Range for Apps.")
            : CheinCopy(zh: "需要共享年龄范围", en: "Share your age range to continue")
    }

    /// 开始之前 → 未成年人保护.
    static func consentMinor(_ gate: CheinAgeGate) -> CheinCopy {
        guard gate.teenAccessEnabled else { return audience(gate) }
        if gate.market == "CN" {
            return CheinCopy(zh: "未满 \(gate.minimumAge) 周岁暂不能注册；\(gate.minimumAge)–17 周岁需要监护人授权后报名。",
                             en: "Users under \(gate.minimumAge) can't sign up; ages \(gate.minimumAge)–17 need a guardian's permission to sign up.")
        }
        return CheinCopy(zh: "未满 \(gate.minimumAge) 周岁暂不能注册；\(gate.minimumAge)–17 周岁需要家长同意。",
                         en: "Users under \(gate.minimumAge) can't sign up; ages \(gate.minimumAge)–17 need a parent's permission.")
    }
}
