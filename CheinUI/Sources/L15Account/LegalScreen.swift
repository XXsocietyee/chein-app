import CheinRoute
import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct LegalScreen: View {
    @EnvironmentObject private var hub: AccountHub
    @Environment(\.openURL) private var systemOpenURL
    let state: String
    let params: [String: String]
    @State private var closed: Set<Int> = []
    /// nil = no live data registered (prototype document); otherwise the live read.
    @State private var live: CheinLoad<LegalDocument>?
    // A 15 pt subheadline already contributes 3 pt of leading toward v36’s 26 pt line height.
    @ScaledMetric(relativeTo: .subheadline) private var paragraphSpacing = AccountMetrics.docLeading - 3

    private var kind: L15SettingsLegalKind {
        if state == "deregister" || params["type"] == "deregister" { return .deregister }
        if params["type"] == "privacy" { return .privacy }
        return .service
    }

    private var document: LegalDocument {
        var doc: LegalDocument
        if case .loaded(let value)? = live {
            doc = value
        } else if kind == .deregister {
            doc = LegalLibrary.deregister
        } else {
            doc = LegalLibrary.service
        }
        // QA-117: 隐私保护指引 never wears the 用户服务协议 title (the bundled fallback is the service text, and a source
        // document without a privacy title is still the privacy page).
        if kind == .privacy, !doc.title.zh.contains("隐私") {
            doc = LegalDocument(title: C("隐私保护指引", "Privacy Guidelines"), intro: doc.intro, version: doc.version,
                                updated: doc.updated, sections: doc.sections, liveMeta: doc.liveMeta)
        }
        return doc
    }

    /// Only the prototype document (previews, review host) keeps the sample share sheet.
    private var sharesDocument: Bool { L15SettingsSource.data == nil && CheinData.samplesAllowed }

    private var phase: String {
        switch live {
        // Live: loading from the first frame, never the bundled service text under another title.
        case nil: return L15SettingsSource.data == nil ? state : "loading"
        case .loading?: return "loading"
        case .loaded?: return "normal"
        case .empty?: return "missing"
        case .failed?: return "error"
        }
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            // A document has no public link of its own, so the live page offers no 分享 (the app link is not the document).
            AccountNav(trailing: sharesDocument ? AnyView(AccountIconButton(systemImage: "square.and.arrow.up", label: C("分享", "Share")) { hub.share() }) : nil)
                .padding(.vertical, (CheinHit.minimum - CheinSpace.rowHeight) / 2)
            if phase == "loading" {
                legalSkeleton
            } else if phase == "missing" {
                AccountStatus(
                    systemImage: "doc.text",
                    title: C("协议文本暂未提供", "This document isn’t available yet"),
                    actionTitle: C("重试", "Retry")
                ) {
                    Task { @MainActor in await loadLive() }
                }
            } else if phase == "error" {
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("协议内容加载失败", "Couldn’t load the agreement text"),
                    detail: C("网络异常，请稍后重试", "Network error. Please try again later."),
                    actionTitle: C("重试", "Retry")
                ) {
                    Task { @MainActor in await loadLive() }
                }
            } else if phase == "normal" || phase == "deregister" {
                ScrollView {
                    AccountLargeTitle(title: document.title, style: .title1)
                        .padding(.bottom, -2)
                    // proto .member-doc .intro: 15 pt --ink2 at 1.75 line height, 18 pt above the first section.
                    Text(hub.text(document.intro))
                        .font(.chein(.subhead))
                        .lineSpacing(paragraphSpacing)
                        .foregroundStyle(CheinPaper.ink2)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.bottom, CheinRadius.s + AccountMetrics.stackGap)
                    ForEach(document.sections.indices, id: \.self) { index in
                        section(document.sections[index], index: index)
                            .accountRise(index)
                    }
                    Text(hub.text(document.meta))
                        .font(.chein(.caption))
                        .foregroundStyle(CheinColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                        // proto .meta: 24 pt above; the doc ends 40 pt lower.
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinSpace.titleToContent)
                        .padding(.bottom, CheinSpace.sectionTop + CheinRadius.s - 2)
                }
            }
        }
        .task { await loadLive() }
    }

    private func loadLive() async {
        guard let data = L15SettingsSource.data else { return }
        live = .loading
        let result: CheinLoad<L15SettingsLegalDocument> = await data.settingsLegal(kind)
        switch result {
        case .loading: live = .loading
        case .empty: live = .empty
        case .failed(let message): live = .failed(message: message)
        case .loaded(let doc): live = .loaded(LegalDocument(live: doc))
        }
    }

    private func section(_ section: LegalSection, index: Int) -> some View {
        let open = !closed.contains(index)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(CheinMotion.sheet) {
                    if open { closed.insert(index) } else { closed.remove(index) }
                }
                hub.pulse(.selection)
            } label: {
                HStack(alignment: .center, spacing: AccountMetrics.tight) {
                    Text(hub.text(section.heading))
                        .font(.chein(.body, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    // proto h5 svg: 16 pt chevron at 50 %, turning -90° on the spring when closed.
                    Image(systemName: "chevron.down")
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.5))
                        .rotationEffect(.degrees(open ? 0 : -90))
                        .animation(CheinMotion.pop, value: open)
                        .frame(width: CheinSpace.side, height: CheinHit.minimum)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(AccountPressStyle())
            .accessibilityLabel(Text(hub.text(section.heading)))
            .accessibilityValue(Text(hub.text(open ? C("已展开", "Expanded") : C("已收起", "Collapsed"))))
            if open {
                bodyText(section.body)
                    .padding(.top, 5)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .clipped()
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
            .lineSpacing(paragraphSpacing)
            .foregroundStyle(CheinPaper.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .padding(.bottom, AccountMetrics.hair)
            .environment(\.openURL, OpenURLAction { url in
                guard url.host == "phone.chein" else { return .systemAction }
                hub.choose(nil, [
                    AccountAction(title: C("呼叫 15229020419", "Call 15229020419")) {
                        if let tel = URL(string: "tel:\(phone)") { systemOpenURL(tel) }
                    },
                    AccountAction(title: C("复制号码", "Copy number")) {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = phone
                        #endif
                        hub.say(C("已复制", "Copied"))
                    }
                ])
                return .handled
            })
    }

    /// proto settings.js legal@loading: a 40 pt bar at 60 % width over four 90 pt blocks.
    private var legalSkeleton: some View {
        VStack(alignment: .leading, spacing: AccountMetrics.tight) {
            RoundedRectangle(cornerRadius: CheinRadius.s, style: .continuous)
                .fill(AccountSkeleton.block)
                .frame(width: AccountMetrics.skeletonCover - CheinRadius.confirmCard, height: CheinRadius.confirmCard)
            AccountSkeleton(kind: .blocks(4, CheinSpace.sectionTop * 3))
                .padding(.horizontal, -CheinSpace.side)
        }
        .padding(CheinSpace.side)
    }
}
