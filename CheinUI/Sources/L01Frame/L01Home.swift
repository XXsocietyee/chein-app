import CheinDesign
import Combine
import SwiftUI

struct HomePage: View {
    let state: String
    @EnvironmentObject private var session: L01Session

    var body: some View {
        L01Scroll {
            VStack(alignment: .leading, spacing: 0) {
                header
                Text("CHEIN")
                    .font(.chein(.largeTitle, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinSpace.side)
                    .accessibilityAddTraits(.isHeader)
                bodyContent
                feedWrap
            }
        }
        .onPreferenceChange(L01FeedKey.self) { session.noteFeed($0) }
    }

    private var header: some View {
        HStack(spacing: CheinSpace.side) {
            Image(systemName: "hexagon.fill")
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
            Button { session.open("city-picker") } label: {
                HStack(spacing: CheinSpace.cardGap) {
                    Image(systemName: "mappin")
                    Text(L01Fixtures.city.text(sessionLang))
                        .font(.chein(.footnote, weight: .semibold))
                    Image(systemName: "chevron.down")
                }
                .font(.chein(.footnote, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .padding(.horizontal, CheinSpace.side)
                .frame(minHeight: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(L01PressStyle())
            .accessibilityLabel(Text(CheinCopy(zh: "切换城市", en: "Switch city").text(sessionLang)))
            Spacer(minLength: CheinSpace.side)
            L01IconButton(system: "person.crop.circle.fill", label: CheinCopy(zh: "我的", en: "Profile")) {
                session.open(state == "signed-out" ? "login" : "me")
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, CheinSpace.side)
    }

    @Environment(\.cheinLang) private var sessionLang

    @ViewBuilder
    private var bodyContent: some View {
        if state == "loading" {
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                ForEach(0..<5, id: \.self) { _ in
                    CheinRadius.continuous(CheinRadius.s)
                        .fill(CheinColor.surface)
                        .frame(height: CheinRadius.l)
                        .padding(.trailing, CheinSpace.rowHeight * 2)
                }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
            .accessibilityHidden(true)
        } else {
            if state == "error" {
                L01Banner(
                    text: CheinCopy(zh: "首页内容加载失败", en: "Couldn't load home content"),
                    actionTitle: CheinCopy(zh: "重试", en: "Retry")
                ) {
                    session.setState("home", "normal")
                }
            }
            ForEach(L01Fixtures.homeMenu.indices, id: \.self) { i in
                let item = L01Fixtures.homeMenu[i]
                menuRow(item.title, item.eyebrow, big: false) { session.open(item.page) }
            }
            if state != "error" {
                menuRow(CheinCopy(zh: "开始探索", en: "Start exploring"), "START EXPLORING", big: true) {
                    session.open("roam")
                }
                if state == "signed-out" {
                    menuRow(CheinCopy(zh: "登录城瘾", en: "Sign in to Chein"), "SIGN IN", big: true) {
                        session.open("login")
                    }
                } else {
                    menuRow(CheinCopy(zh: "我的票夹", en: "My tickets"), "MY TICKETS", big: true) {
                        session.open("ticket-wallet")
                    }
                }
            }
        }
    }

    private var feedWrap: some View {
        Color.clear
            .frame(minHeight: state == "loading" || state == "error" ? CheinSpace.rowHeight : CheinSpace.rowHeight * 8)
            .background {
                GeometryReader { geo in
                    Color.clear.preference(key: L01FeedKey.self, value: geo.frame(in: .named("l01scroll")).minY)
                }
            }
            .accessibilityHidden(true)
    }

    private func menuRow(_ title: CheinCopy, _ eyebrow: String, big: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: big ? 0 : CheinSpace.cardGap) {
                L01Text(title)
                    .font(.chein(big ? .title1 : .title2, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                Text(eyebrow)
                    .font(.chein(.subhead, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, minHeight: big ? CheinSpace.rowHeight : CheinHit.minimum, alignment: .leading)
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, big ? CheinSpace.sectionTop : 0)
        }
        .buttonStyle(L01PressStyle())
    }
}


