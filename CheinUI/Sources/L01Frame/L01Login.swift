import CheinDesign
import Combine
import SwiftUI

struct LoginRoot: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { session.back() }
                    Spacer()
                }
                .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(zh: "登录城瘾", en: "Sign in to Chein"))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(zh: "同步你的票夹、俱乐部和城市印记", en: "Sync your wallet, clubs, and city stamps"))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01Text(CheinCopy(zh: "手机号", en: "Phone number"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    CheinField(CheinCopy(zh: "请输入手机号", en: "Enter a phone number").text(lang), text: $session.loginPhone)
                    L01Text(state == "error"
                        ? CheinCopy(zh: "验证码错误，请重新获取", en: "Wrong verification code. Request a new one")
                        : CheinCopy(zh: "我们会发送 6 位验证码", en: "We'll send a 6-digit code"))
                        .font(.chein(.footnote))
                        .foregroundStyle(state == "error" ? CheinColor.destructive : CheinColor.textSecondary)
                    L01Text(CheinCopy(zh: "验证码", en: "Verification code"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    HStack(alignment: .center, spacing: CheinSpace.cardGap) {
                        CheinField(CheinCopy(zh: "6 位验证码", en: "6 people Verification code").text(lang), text: $session.loginCode)
                        L01InlineButton(title: CheinCopy(zh: "获取验证码", en: "Get verification code")) {
                            session.toast(CheinCopy(zh: "验证码已发送", en: "Verification code sent"))
                        }
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: state == "submitting" ? "" : "登录", en: state == "submitting" ? "" : "Log in")) {
                    if state != "submitting" { session.open("me") }
                }
                .overlay {
                    if state == "submitting" {
                        ProgressView()
                            .tint(CheinColor.primaryText)
                            .accessibilityLabel(Text(CheinCopy(zh: "正在登录", en: "Signing in").text(lang)))
                    }
                }
                .allowsHitTesting(state != "submitting")
                .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: "通过 Apple 登录", en: "Sign in with Apple"), kind: .secondary) {
                    session.open("me")
                }
                .padding(.horizontal, CheinSpace.side)
                Text(legalLine)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                    .tint(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    .padding(.horizontal, CheinSpace.side)
                    .environment(\.openURL, OpenURLAction { _ in
                        session.open("legal")
                        return .handled
                    })
            }
        }
        .onAppear {
            if (state == "error" || state == "submitting") && session.loginPhone.isEmpty {
                session.loginPhone = "138 0000 0000"
            }
        }
    }

    private var legalLine: AttributedString {
        var head = AttributedString(CheinCopy(zh: "登录即表示同意 ", en: "By logging in, you agree to ").text(lang))
        var terms = AttributedString(CheinCopy(zh: "用户协议", en: "User Agreement").text(lang))
        terms.link = URL(string: "chein://legal")
        let mid = AttributedString(lang == .en ? " and " : " 和 ")
        var privacy = AttributedString(CheinCopy(zh: "隐私政策", en: "Privacy policy").text(lang))
        privacy.link = URL(string: "chein://legal")
        head.append(terms)
        head.append(mid)
        head.append(privacy)
        return head
    }
}


struct LoginPage: View {
    let state: String
    @EnvironmentObject private var session: L01Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                HStack {
                    CheinBackButton { session.back() }
                    Spacer()
                    CheinFormConfirm(isComplete: session.loginReady, missing: session.loginMissing.text(lang)) {
                        session.finishLogin()
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(zh: "登录城瘾", en: "Sign in to Chein"))
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                L01Text(CheinCopy(zh: "同步你的票夹、俱乐部和城市印记", en: "Sync your wallet, clubs, and city stamps"))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .padding(.horizontal, CheinSpace.side)
                VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                    L01Text(CheinCopy(zh: "手机号", en: "Phone number"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    CheinField(CheinCopy(zh: "请输入手机号", en: "Enter a phone number").text(lang), text: $session.loginPhone)
                    L01Text(state == "error"
                        ? CheinCopy(zh: "验证码错误，请重新获取", en: "Wrong verification code. Request a new one")
                        : CheinCopy(zh: "我们会发送 6 位验证码", en: "We'll send a 6-digit code"))
                        .font(.chein(.footnote))
                        .foregroundStyle(state == "error" ? CheinColor.destructive : CheinColor.textSecondary)
                    L01Text(CheinCopy(zh: "验证码", en: "Verification code"))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textSecondary)
                    CheinField(CheinCopy(zh: "6 位验证码", en: "6-digit code").text(lang), text: $session.loginCode)
                    L01Button(title: CheinCopy(zh: "获取验证码", en: "Get verification code"), kind: .secondary, haptic: .light) {
                        session.sendCode()
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                if state == "submitting" {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: CheinSpace.cta)
                }
                L01Button(
                    title: CheinCopy(zh: "登录", en: "Log in"),
                    enabled: session.loginReady && state != "submitting",
                    disabledReason: state == "submitting" ? nil : (session.loginReady ? nil : session.loginMissing)
                ) { session.finishLogin() }
                .padding(.horizontal, CheinSpace.side)
                L01Button(title: CheinCopy(zh: "通过 Apple 登录", en: "Sign in with Apple"), kind: .secondary) {
                    session.open(CheinLink.to("me"))
                }
                .padding(.horizontal, CheinSpace.side)
                legal
            }
        }
        .onAppear {
            if (state == "error" || state == "submitting") && session.loginPhone.isEmpty {
                session.loginPhone = "138 0000 0000"
            }
        }
    }

    private var legal: some View {
        VStack(alignment: .leading, spacing: 0) {
            L01Text(CheinCopy(zh: "登录即表示同意", en: "By logging in, you agree to"))
                .font(.chein(.caption))
                .foregroundStyle(CheinColor.textTertiary)
            HStack {
                Button { session.open(CheinLink.to("legal")) } label: {
                    Text(CheinCopy(zh: "用户协议", en: "User Agreement").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01RootMinePressStyle())
                Text(CheinCopy(zh: "和", en: "and").text(lang))
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textTertiary)
                Button { session.open(CheinLink.to("legal")) } label: {
                    Text(CheinCopy(zh: "隐私政策", en: "Privacy policy").text(lang))
                        .font(.chein(.caption, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(L01RootMinePressStyle())
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }
}


