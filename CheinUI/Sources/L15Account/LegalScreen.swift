import CheinDesign
import SwiftUI

struct LegalScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    let params: [String: String]
    @State private var closed: Set<Int> = []

    private var document: LegalDocument {
        if state == "deregister" || params["type"] == "deregister" {
            return LegalLibrary.deregister
        }
        return LegalLibrary.service
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav(trailing: AnyView(AccountIconButton(systemImage: "square.and.arrow.up", label: C("分享", "Share")) { hub.share() }))
            if state == "loading" {
                legalSkeleton
            } else if state == "normal" || state == "deregister" {
                ScrollView {
                    Text(hub.text(document.title))
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.titleToContent)
                    Text(hub.text(document.intro))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                    ForEach(document.sections.indices, id: \.self) { index in
                        section(document.sections[index], index: index)
                    }
                    Text(hub.text(document.meta))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        .padding(CheinSpace.side)
                        .padding(.bottom, CheinSpace.sectionTop)
                }
            }
        }
    }

    private func section(_ section: LegalSection, index: Int) -> some View {
        let open = !closed.contains(index)
        return VStack(alignment: .leading, spacing: AccountMetrics.tight) {
            Button {
                if open { closed.insert(index) } else { closed.remove(index) }
                hub.pulse(.selection)
            } label: {
                HStack(alignment: .center, spacing: AccountMetrics.tight) {
                    Text(hub.text(section.heading))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.chein(.body, weight: .semibold))
                        .foregroundStyle(CheinColor.textTertiary)
                        .rotationEffect(.degrees(open ? 0 : -90))
                        .animation(CheinMotion.glass, value: open)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(hub.text(section.heading)))
            if open {
                bodyText(section.body)
            }
        }
        .padding(.horizontal, CheinSpace.side)
    }

    private func bodyText(_ copy: CheinCopy) -> some View {
        let raw = hub.text(copy)
        let phone = "15229020419"
        var attr = AttributedString(raw)
        if let range = attr.range(of: phone) {
            attr[range].font = .chein(.subhead, weight: .semibold)
            attr[range].foregroundColor = CheinColor.textPrimary
            attr[range].link = URL(string: "https://phone.chein/\(phone)")
        }
        return Text(attr)
            .font(.chein(.subhead))
            .foregroundStyle(CheinColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .environment(\.openURL, OpenURLAction { url in
                guard url.host == "phone.chein" else { return .systemAction }
                let number = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
                hub.choose(nil, [
                    AccountAction(title: C("呼叫 \(number)", "Call \(number)")) { hub.say(C("正在呼叫…", "Calling…"), haptic: .light) },
                    AccountAction(title: C("复制号码", "Copy number")) { hub.say(C("已复制", "Copied")) }
                ])
                return .handled
            })
    }

    private var legalSkeleton: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.tight) {
            RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                .fill(CheinColor.surface)
                .frame(width: AccountMetrics.hero / 2, height: CheinSpace.titleToContent + CheinSpace.side)
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: CheinRadius.m, style: .continuous)
                    .fill(CheinColor.surface)
                    .frame(height: CheinSpace.sectionTop * 3)
            }
        }
        .padding(CheinSpace.side)
    }
}
