import CheinRoute
import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct LegalScreen: View {
    @EnvironmentObject private var hub: AccountHub
    let state: String
    let params: [String: String]
    @State private var closed: Set<Int> = []
    @State private var phoneOptions = false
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
        if case .loaded(let value)? = live { return value }
        if kind == .deregister {
            return LegalLibrary.deregister
        }
        return LegalLibrary.service
    }

    private var phase: String {
        switch live {
        case nil: return state
        case .loading?: return "loading"
        case .loaded?: return "normal"
        case .empty?: return "missing"
        case .failed?: return "error"
        }
    }

    var body: some View {
        AccountScreen(ground: .settings) {
            AccountNav(trailing: AnyView(AccountIconButton(systemImage: "square.and.arrow.up", label: C("分享", "Share")) { hub.share() }))
                .padding(.vertical, (CheinHit.minimum - CheinSpace.rowHeight) / 2)
            if phase == "loading" {
                legalSkeleton
            } else if phase == "missing" {
                AccountStatus(
                    systemImage: "doc.text",
                    title: C("协议文本暂未提供", "This document isn’t available yet")
                )
            } else if phase == "error" {
                AccountStatus(
                    systemImage: "exclamationmark.triangle",
                    title: C("协议内容加载失败", "Couldn’t load the agreement text"),
                    detail: C("网络开小差了，请稍后重试", "Connection hiccup. Try again in a moment."),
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
                        .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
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
        .confirmationDialog(hub.text(C("客服电话 \(CheinSupportLine.display)", "Support \(CheinSupportLine.display)")), isPresented: $phoneOptions, titleVisibility: .visible) {
            Button(hub.text(C("呼叫 \(CheinSupportLine.display)", "Call \(CheinSupportLine.display)"))) {
                CheinSupportLine.call { hub.say(C("这台设备无法拨号，请用手机拨打 \(CheinSupportLine.display)", "This device can't place calls. Dial \(CheinSupportLine.display) from a phone."), haptic: .warning) }
            }
            Button(hub.text(C("复制号码", "Copy number"))) { copyPhone() }
            Button(hub.text(C("取消", "Cancel")), role: .cancel) {}
        }
    }

    private func copyPhone() {
        #if canImport(UIKit)
        UIPasteboard.general.string = CheinSupportLine.digits
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(CheinSupportLine.digits, forType: .string)
        #endif
        hub.say(C("已复制", "Copied"))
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
        let phone = CheinSupportLine.digits
        var attr = AttributedString(raw)
        if let range = attr.range(of: phone) {
            attr[range].font = .chein(.subhead, weight: .semibold)
            attr[range].foregroundColor = CheinColor.textPrimary
            attr[range].link = URL(string: "https://phone.chein/\(phone)")
        }
        return Text(attr)
            .font(.chein(.subhead))
            .lineSpacing(paragraphSpacing)
            .foregroundStyle(CheinColor.textPrimary.opacity(0.85))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
            .padding(.bottom, AccountMetrics.hair)
            .environment(\.openURL, OpenURLAction { url in
                guard url.host == "phone.chein" else { return .systemAction }
                phoneOptions = true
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
