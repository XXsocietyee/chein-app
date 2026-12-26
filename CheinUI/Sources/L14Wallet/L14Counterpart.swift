import SwiftUI
import CheinDesign

/// Who settles this player's earnings offline (OD #5 / #23 / #35 / #41): the organiser or merchant they earned
/// from, shown with their WeChat contact. Never the platform's support account. No money moves in the app.
struct L14Counterpart: Equatable, Sendable {
    enum Role: Sendable { case organiser, merchant }
    let name: String
    let role: Role
    /// Club or shop the counterpart acts for (one line under the name).
    let org: String?
    let weChatID: String

    var roleCopy: CheinCopy {
        switch role {
        case .organiser: CheinCopy(zh: "主理人", en: "Host")
        case .merchant: CheinCopy(zh: "商家", en: "Merchant")
        }
    }
}

extension L14Fixture {
    #if DEBUG
    static let counterpart: L14Counterpart? = L14Counterpart(name: "阿柚", role: .organiser, org: "城瘾Hub", weChatID: "chein_ayou")
    #else
    /// Release names no sample contact: without a live provider there is nobody to contact.
    static let counterpart: L14Counterpart? = nil
    #endif
}

enum L14CounterpartCopy {
    static let section = CheinCopy(zh: "提现联系人", en: "Withdrawal contact")
    static let weChat = CheinCopy(zh: "微信号", en: "WeChat ID")
    static let copy = CheinCopy(zh: "复制", en: "Copy")
    static let copied = CheinCopy(zh: "已复制微信号", en: "WeChat ID copied")
    static let back = CheinCopy(zh: "返回", en: "Back")
    static func noteWho(_ role: CheinCopy) -> CheinCopy { role }
    static func cta(_ role: CheinCopy) -> CheinCopy {
        CheinCopy(zh: "联系\(role.zh)提现", en: "Contact the \(role.en.lowercased()) to withdraw")
    }
    static func alertTitle(_ role: CheinCopy) -> CheinCopy {
        CheinCopy(zh: "\(role.zh)微信号", en: "\(role.en) WeChat ID")
    }
    static func alertBody(_ id: String, _ role: CheinCopy) -> CheinCopy {
        CheinCopy(zh: "\(id)\n在微信里添加\(role.zh)，说明要提现。", en: "\(id)\nAdd the \(role.en.lowercased()) on WeChat and ask to withdraw.")
    }
    static func stepOpen(_ role: CheinCopy) -> CheinCopy { CheinCopy(zh: "添加\(role.zh)微信", en: "Add the \(role.en.lowercased()) on WeChat") }
    static let stepOpenDetail = CheinCopy(zh: "复制下方微信号，在微信里说明要提现", en: "Copy the WeChat ID and ask to withdraw")
    static func stepAmount(_ role: CheinCopy) -> CheinCopy { CheinCopy(zh: "和\(role.zh)确认金额", en: "Confirm the amount with the \(role.en.lowercased())") }
    static func stepAmountDetail(_ role: CheinCopy) -> CheinCopy {
        CheinCopy(zh: "\(role.zh)会核对可提现收益与实名信息", en: "They'll check your withdrawable earnings and identity")
    }
    static func stepOffline(_ role: CheinCopy) -> CheinCopy { CheinCopy(zh: "\(role.zh)线下处理", en: "Paid offline by the \(role.en.lowercased())") }
    static let stepCheck = CheinCopy(zh: "核对金额与实名", en: "Confirm amount and name")
    static func stepPay(_ role: CheinCopy) -> CheinCopy {
        CheinCopy(zh: "\(role.zh)转账到你的微信", en: "The \(role.en.lowercased()) pays you on WeChat")
    }
    static let noMoneyMoves = CheinCopy(zh: "App 内不发生转账", en: "No money moves in the app")
    static let noneTitle = CheinCopy(zh: "暂无提现联系人", en: "No withdrawal contact")
    static let noneDetail = CheinCopy(
        zh: "仅显示为你结算收益的主理人或商家。",
        en: "Only hosts and merchants who settle your earnings appear here.")
}

/// Prototype `.ob-bal` family: a surface card with a 44 pt initial avatar, name (600 17), role · org (13, ink2),
/// then a 微信号 row with the ID (monospaced digits) and a 复制 capsule.
struct L14CounterpartCard: View {
    let counterpart: L14Counterpart
    @ObservedObject var session: L14Session

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: CheinRadius.s) {
                Text(String(counterpart.name.prefix(1)))
                    .font(.chein(.body, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                    .background(CheinColor.secondaryFill, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(counterpart.name)
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .l14CPWrap()
                    Text([session.t(counterpart.roleCopy), counterpart.org].compactMap { $0 }.joined(separator: " · "))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .l14CPWrap()
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            Rectangle()
                .fill(CheinColor.textPrimary.opacity(0.08))
                .frame(height: 0.5)
                .padding(.vertical, CheinRadius.s)
                .accessibilityHidden(true)
            HStack(alignment: .center, spacing: CheinRadius.s) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.t(L14CounterpartCopy.weChat))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textSecondary)
                    Text(counterpart.weChatID)
                        .font(.chein(.body, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(CheinColor.textPrimary)
                        .textSelection(.enabled)
                        .l14CPWrap()
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: CheinRadius.s)
                Button {
                    session.copyText(counterpart.weChatID, outcome: L14CounterpartCopy.copied)
                } label: {
                    Text(session.t(L14CounterpartCopy.copy))
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.primaryText)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minHeight: 32)
                        .background(CheinColor.primaryFill, in: Capsule())
                        .frame(minHeight: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.cheinPill)
                .accessibilityLabel(Text(session.t(L14CounterpartCopy.copy) + " " + session.t(L14CounterpartCopy.weChat)))
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
        .padding(.horizontal, CheinSpace.side)
    }
}

extension View {
    /// The 联系…提现 alert: the counterpart's WeChat ID with 复制 / 返回 (system alert, R10/R13).
    func l14CounterpartContact(session: L14Session, isPresented: Binding<Bool>) -> some View {
        modifier(L14CounterpartContact(session: session, isPresented: isPresented))
    }
}

private struct L14CounterpartContact: ViewModifier {
    @ObservedObject var session: L14Session
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        let who = session.counterpart
        let role = who?.roleCopy ?? CheinCopy(zh: "主理人", en: "Host")
        return content.alert(session.t(L14CounterpartCopy.alertTitle(role)), isPresented: $isPresented) {
            Button(session.t(L14CounterpartCopy.back), role: .cancel) {}
            if let who {
                Button(session.t(L14CounterpartCopy.copy)) {
                    session.copyText(who.weChatID, outcome: L14CounterpartCopy.copied)
                }
            }
        } message: {
            Text(verbatim: who.map { session.t(L14CounterpartCopy.alertBody($0.weChatID, role)) } ?? session.t(L14CounterpartCopy.noneDetail))
        }
    }
}

private extension View {
    func l14CPWrap() -> some View {
        multilineTextAlignment(.leading)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
    }
}
