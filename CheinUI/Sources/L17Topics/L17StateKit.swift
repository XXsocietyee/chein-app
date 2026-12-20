import CheinDesign
import SwiftUI

// MARK: - R2 page states (proto `pages/ticketing-a/00-r2-1219f.js` R2.empty / R2.error / R2.signedOut / R2.skeleton)

/// `.r2-cuv`: ContentUnavailableView on the 朱印 skin — 44 pt symbol in ink3 (no disc, no frame), 22 pt bold title,
/// one grey line, one tinted capsule (`.r2-btn.tinted`: accent text on 16 % accent). 72 pt above, 40 pt below.
struct L17Cuv: View {
    let symbol: String
    let title: CheinCopy
    var detail: CheinCopy?
    var actionTitle: CheinCopy?
    var tone: Color = CheinColor.textTertiary
    /// Retry: the capsule shows a spinner for a moment before it runs (`ui.error` busy retry).
    var busy: Bool = false
    /// `.r2a-cuv-sm`: the in-section variant (24 pt above, 8 pt below).
    var compact: Bool = false
    var action: (() -> Void)?

    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            Image(systemName: symbol)
                .font(.chein(.largeTitle))
                .foregroundStyle(tone)
                .padding(.bottom, CheinRadius.xs)
                .accessibilityHidden(true)
            Text(title.text(lang))
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                Text(detail.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 280)
            }
            if let actionTitle, let action {
                Group {
                    if busy {
                        L17ProjBusyButton(haptic: .light, action: action) { spinning in
                            L17CuvPill(title: actionTitle, busy: spinning)
                        }
                    } else {
                        Button(action: action) { L17CuvPill(title: actionTitle) }
                            .buttonStyle(L17PressStyle())
                    }
                }
                .padding(.top, CheinRadius.xs - 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.top, compact ? 24 : 72)
        .padding(.bottom, compact ? CheinRadius.xs : 40)
        .accessibilityElement(children: .contain)
    }
}

/// `.r2-btn.tinted`: 44 pt capsule, 15 pt semibold accent label on 16 % accent.
struct L17CuvPill: View {
    let title: CheinCopy
    var busy: Bool = false

    @Environment(\.cheinLang) private var lang

    var body: some View {
        HStack(spacing: CheinRadius.xs) {
            Text(title.text(lang))
                .font(.chein(.subhead, weight: .semibold))
                .foregroundStyle(CheinColor.accent)
            if busy {
                ProgressView()
                    .controlSize(.small)
                    .tint(CheinColor.accent)
            }
        }
        .padding(.horizontal, 20)
        .frame(minHeight: CheinHit.minimum)
        .background(CheinColor.accent.opacity(0.16), in: Capsule())
        .contentShape(Capsule())
    }
}

extension L17Cuv {
    /// `R2.error`: wifi-off symbol, title, 检查网络后重试, 重试.
    static func error(
        _ title: CheinCopy = L17Copy("加载失败", "Couldn’t load"),
        detail: CheinCopy = L17Copy("检查网络后重试", "Check your connection and try again"),
        retry: CheinCopy = L17Copy("重试", "Try again"),
        action: @escaping () -> Void
    ) -> L17Cuv {
        L17Cuv(symbol: "wifi.slash", title: title, detail: detail, actionTitle: retry, busy: true, action: action)
    }

    /// `R2.signedOut`: person symbol, 登录后查看, 登录.
    static func signedOut(_ action: @escaping () -> Void) -> L17Cuv {
        L17Cuv(symbol: "person.fill", title: L17Copy("登录后查看", "Sign in to continue"), actionTitle: L17Copy("登录", "Sign in"), action: action)
    }

    /// `noPerm` (topic-a): lock, the page's title, 请联系管理员开通, 去我的.
    static func noPermission(_ title: CheinCopy, action: @escaping () -> Void) -> L17Cuv {
        L17Cuv(
            symbol: "lock.fill",
            title: title,
            detail: L17Copy("请联系管理员开通", "Ask an admin for access"),
            actionTitle: L17Copy("去我的", "Go to Me"),
            action: action
        )
    }
}

/// `R2.skeleton(kind)`: `list` = five 44 pt thumb rows in one card; `detail` = the 260 pt hero, a title bar, a line and
/// a three-row card; `cards` = two 150 pt cards. Ink at 8 %, breathing (still under Reduce Motion).
struct L17R2Skeleton: View {
    enum Kind { case list, detail, cards }

    var kind: Kind = .list
    var rows: Int = 5
    /// `detail` without the hero (info-detail: `R.skeleton('detail')` minus `.r2-sk.hero`).
    var hero: Bool = true

    @State private var dim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch kind {
            case .list:
                listCard(rows)
            case .detail:
                if hero {
                    bone(radius: 4)
                        .frame(height: 260)
                        .padding(.horizontal, 26)
                        .padding(.bottom, 22)
                }
                bone()
                    .frame(height: 30)
                    .l17Share(0.6)
                    .padding(.horizontal, L17Metric.inset)
                    .padding(.bottom, CheinRadius.s)
                bone()
                    .frame(height: CheinRadius.s)
                    .l17Share(0.4)
                    .padding(.horizontal, L17Metric.inset)
                listCard(3)
            case .cards:
                ForEach(0..<2, id: \.self) { _ in
                    bone(radius: CheinRadius.card)
                        .frame(height: 150)
                        .padding(.horizontal, L17Metric.inset)
                        .padding(.bottom, 14)
                }
            }
        }
        .padding(.top, CheinRadius.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(dim ? 0.45 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { dim = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L17Copy("加载中", "Loading").text(lang)))
    }

    private func listCard(_ count: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { _ in
                HStack(spacing: 14) {
                    bone(radius: 10).frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        bone().frame(height: 14).l17Share(0.62)
                        bone().frame(height: CheinRadius.s).l17Share(0.4)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 14)
                .padding(.horizontal, L17Metric.inset)
            }
        }
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, L17Metric.inset)
    }

    private func bone(radius: CGFloat = CheinRadius.xs) -> some View {
        CheinRadius.continuous(radius).fill(CheinColor.textPrimary.opacity(0.08))
    }
}

private extension View {
    /// A bar as a share of the row it sits in (keeps the R2 percent widths without a GeometryReader).
    func l17Share(_ share: CGFloat) -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .scaleEffect(x: share, y: 1, anchor: .leading)
    }
}
