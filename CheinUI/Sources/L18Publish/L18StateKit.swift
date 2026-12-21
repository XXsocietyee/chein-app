import CheinDesign
import SwiftUI

// Lane-private state views for the R2 kit the L18 prototype pages share (proto `ticketing-a/00-r2-1219f.js`):
// `R2.empty` / `R2.error` / `R2.signedOut` / `R2.noPerm` (`.r2-cuv`, a ContentUnavailableView on our skin) and
// `R2.skeleton` (`.r2-skel`, a redacted placeholder shaped like the page). The fixture state string and the live
// load results (CheinLoad .loading / .empty / .failed, signed-out, no access) both land on these views.

/// `.r2-cuv`: 44 pt icon box (ink3), 22 pt bold title, 15 pt secondary line (max 280 pt), one tinted 44 pt capsule.
struct L18Cuv: View {
    var icon: String
    var title: CheinCopy
    var detail: CheinCopy? = nil
    var button: CheinCopy? = nil
    var busy = false
    /// `.r2-cuv` padding: 72 top, 32 sides, 40 bottom; inside a card (`.tb-mcard .r2-cuv`) 28 / 24 / 24.
    var insets = EdgeInsets(top: 72, leading: 32, bottom: 40, trailing: 32)
    var action: () -> Void = {}

    @Environment(\.cheinLang) private var lang
    /// Merchant pages (`.cheinMerchantSide()`) draw these in the light ink (OWNER-DECISIONS #12).
    @Environment(\.cheinPalette) private var palette
    // The prototype draws its 44 pt icons with inner padding; SF Symbols fill the box, so 36 pt matches the glyph.
    @ScaledMetric(relativeTo: .largeTitle) private var iconSide: CGFloat = 36

    var body: some View {
        VStack(spacing: CheinRadius.xs) {
            Image(systemName: icon)
                .resizable()
                .scaledToFit()
                .frame(width: iconSide, height: iconSide)
                .foregroundStyle(palette.textTertiary)
                .padding(.bottom, CheinRadius.xs)
                .accessibilityHidden(true)
            L18Label(copy: title, style: .title2, weight: .bold, color: palette.textPrimary, align: .center)
                .accessibilityAddTraits(.isHeader)
            if let detail {
                L18Label(copy: detail, style: .subhead, color: palette.textSecondary, align: .center)
                    .frame(maxWidth: 280)
            }
            if let button {
                Button(action: action) {
                    HStack(spacing: 6) {
                        if busy {
                            ProgressView()
                                .controlSize(.small)
                                .tint(palette.accent)
                        }
                        Text(button.text(lang))
                            .font(.chein(.subhead, weight: .semibold))
                    }
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, 20)
                    .frame(minHeight: CheinHit.minimum)
                    .background(palette.accent.opacity(0.16), in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(L18PressStyle())
                .disabled(busy)
                .padding(.top, 14)
                .accessibilityLabel(Text(button.text(lang)))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(insets)
        .accessibilityElement(children: .contain)
    }
}

extension L18Cuv {
    /// `R2.error`: wifi-off, 加载失败 / 检查网络后重试, 重试 (pages pass their own title and action).
    static func error(
        _ title: CheinCopy = CheinCopy(zh: "加载失败", en: "Couldn’t load"),
        icon: String = "wifi.slash",
        detail: CheinCopy? = CheinCopy(zh: "检查网络后重试", en: "Check your connection and try again"),
        button: CheinCopy = CheinCopy(zh: "重试", en: "Try again"),
        busy: Bool = false,
        action: @escaping () -> Void
    ) -> L18Cuv {
        L18Cuv(icon: icon, title: title, detail: detail, button: button, busy: busy, action: action)
    }

    /// `R2.signedOut`: person, 登录后查看, 登录.
    static func signedOut(action: @escaping () -> Void) -> L18Cuv {
        L18Cuv(
            icon: "person.fill",
            title: CheinCopy(zh: "登录后查看", en: "Sign in to continue"),
            button: CheinCopy(zh: "登录", en: "Sign in"),
            action: action
        )
    }

    /// `R2.noPerm`: lock, the page's title, 请联系管理员开通, no action.
    static func noPermission(_ title: CheinCopy = CheinCopy(zh: "没有权限", en: "No access")) -> L18Cuv {
        L18Cuv(icon: "lock.fill", title: title, detail: CheinCopy(zh: "请联系管理员开通", en: "Ask an admin for access"))
    }
}

/// `R2.skeleton(kind)`: `.detail` = 260 pt hero, title bar, short line, three icon rows in an inset list;
/// `.list` = five icon rows in an inset list; `.cards` = two 150 pt cards.
struct L18R2Skeleton: View {
    enum Kind { case detail, list, cards }

    var kind: Kind = .list

    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinPalette) private var palette
    @State private var pulse = false

    private var fill: Color { palette.textPrimary.opacity(0.08) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch kind {
            case .detail:
                block(height: 260, radius: 4)
                    .padding(.horizontal, 26)
                    .padding(.bottom, 22)
                // 60 % and 40 % of the 402 pt reference width; they shrink on narrower screens.
                VStack(alignment: .leading, spacing: 12) {
                    block(height: 30).frame(maxWidth: 241)
                    block(height: 12).frame(maxWidth: 160)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                rows(3)
            case .list:
                rows(5)
            case .cards:
                VStack(spacing: 14) {
                    block(height: 150, radius: 22)
                    block(height: 150, radius: 22)
                }
                .padding(.horizontal, 20)
            }
        }
        .padding(.top, CheinRadius.xs)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .opacity(pulse ? 0.45 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(CheinCopy(zh: "正在加载", en: "Loading").text(lang)))
    }

    /// `.r2-list` of `.r2-sk-row`: 44 pt rounded square, a 62 % and a 40 % line, 14 / 16 pt padding.
    private func rows(_ count: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { _ in
                HStack(spacing: 14) {
                    block(height: 44, radius: 10).frame(width: 44)
                    // 62 % and 40 % of the reference row's text column (280 pt).
                    VStack(alignment: .leading, spacing: CheinRadius.xs) {
                        block(height: 14).frame(maxWidth: 174)
                        block(height: 12).frame(maxWidth: 112)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 14)
                .padding(.horizontal, CheinSpace.side)
            }
        }
        .background(palette.surface, in: CheinRadius.continuous(CheinRadius.card))
        .padding(.horizontal, CheinSpace.side)
    }

    private func block(height: CGFloat, radius: CGFloat = 8) -> some View {
        CheinRadius.continuous(radius)
            .fill(fill)
            .frame(maxWidth: .infinity)
            .frame(height: height)
    }
}
