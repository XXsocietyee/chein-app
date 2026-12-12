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
                AccountSkeleton(rows: 4)
            } else {
                ScrollView {
                    Text(hub.text(document.title))
                        .font(.chein(.title1, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinSpace.titleToContent)
                    Text(hub.text(document.intro))
                        .font(.chein(.body))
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
                        .font(.chein(.title3, weight: .bold))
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
        if let range = raw.range(of: phone) {
            return AnyView(phoneParagraph(raw, phone: phone, range: range))
        }
        return AnyView(
            Text(raw)
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        )
    }

    private func phoneParagraph(_ raw: String, phone: String, range: Range<String.Index>) -> some View {
        VStack(alignment: .leading, spacing: AccountMetrics.tight) {
            Text(String(raw[..<range.lowerBound]))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                hub.choose(nil, [
                    AccountAction(title: C("呼叫 \(phone)", "Call \(phone)")) { hub.say(C("正在呼叫…", "Calling…"), haptic: .light) },
                    AccountAction(title: C("复制号码", "Copy number")) { hub.say(C("已复制", "Copied")) }
                ])
            } label: {
                Text(phone)
                    .font(.chein(.body, weight: .semibold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(minHeight: CheinHit.minimum, alignment: .leading)
            }
            .buttonStyle(.plain)
            Text(String(raw[range.upperBound...]))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
