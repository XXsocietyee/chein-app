import SwiftUI

@MainActor struct ClubMemberWelcomeHost: View {
    let club: ClubRecord
    let identity: ClubReadIdentity
    let namespace: String?
    let role: String?
    let active: Bool
    let goEvents: () -> Void
    @StateObject private var flow = ClubWelcomePresentation()
    @Environment(\.scenePhase) private var scenePhase
    private var current: Bool { active && scenePhase == .active && identity.isSignedIn && club.isJoined && !club.isOwner && !club.viewerIdentityUnavailable }
    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .onAppear { consider() }
            .onChange(of: club) { _, _ in consider() }
            .onChange(of: identity) { _, _ in flow.clear(); consider() }
            .onChange(of: namespace) { _, _ in flow.clear(); consider() }
            .onChange(of: role) { _, _ in consider() }
            .onChange(of: current) { _, _ in consider() }
            .onDisappear { flow.clear() }
            .cySheet(item: Binding(get: { current ? flow.presentation : nil }, set: { value in if value == nil { flow.clear() } })) { original in Group {
                ClubMemberWelcomeLiveSheet(flow: flow, originalID: original.id, close: { flow.dismiss(original.id) }, goEvents: {
                    guard current, flow.presentation?.id == original.id, original.identity == identity,
                          original.club.id == club.id, original.namespace == namespace else { return }
                    flow.dismiss(original.id); goEvents()
                })
            }.cySheet()
            }
    }
    private func consider() { flow.consider(club: club, identity: identity, namespace: namespace, role: role, active: current) }
}
@MainActor private struct ClubMemberWelcomeLiveSheet: View {
    @ObservedObject var flow: ClubWelcomePresentation
    let originalID: UUID
    let close: () -> Void
    let goEvents: () -> Void
    var body: some View {
        if let current = flow.presentation, current.id == originalID {
            ClubMemberWelcomeSheet(value: current, close: close, goEvents: goEvents)
        }
    }
}
/// Join moment (`ClubJoinCelebrationMark`): the club symbol lands with a spring, one bounce and a short lantern burst, success haptic, then the three first
/// steps as one quiet card and a single primary action (events). "Got it" is the quiet secondary.
@MainActor struct ClubMemberWelcomeSheet: View {
    let value: ClubMemberWelcome
    let close: () -> Void
    let goEvents: () -> Void
    @Environment(\.locale) private var locale
    /// cloud-1205 reward-moments: joining a club can light a badge; one re-read when the welcome shows.
    @Environment(\.rewardBadgeCheck) private var rewardBadgeCheck
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 12) {
                        // design-r2-social P7 (MP `maybeWelcome`, the first entry after joining) + OWNER RULE 3
                        // "club joined" celebration: symbol spring + bounce, one lantern burst, one success haptic.
                        ClubJoinCelebrationMark(logo: value.club.logo)
                        // CLB-detail-29 (parity r2): MP 欢迎加入「name」 as one title.
                        Group {
                            if value.club.name.isEmpty { Text("welcome.title", tableName: "ClubMemberWelcome") }
                            else { Text("welcome.titleNamed \(value.club.name)", tableName: "ClubMemberWelcome") }
                        }
                        .font(.title2.weight(.bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                if let note = value.club.welcomeNote, !note.isEmpty {
                    Section {
                        Text(verbatim: note).textSelection(.enabled)
                    } header: {
                        Text("welcome.note", tableName: "ClubMemberWelcome")
                    }
                }
                Section {
                    step("text.bubble", Text(LocalizedStringKey(value.postingKey), tableName: "ClubMemberWelcome"))
                    eventsStep
                    step("person.3", Text("welcome.overview", tableName: "ClubMemberWelcome"))
                }
            }
            // std-refs Liquid Dark: the page primary rides 16 pt above the safe area / keyboard (cyBottomCTA).
            .cyBottomCTA {
                VStack(spacing: 8) {
                    Button(action: goEvents) {
                        Text("welcome.events", tableName: "ClubMemberWelcome")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary))
                    .accessibilityIdentifier("club.welcome.events")
                    Button(action: close) {
                        Text("welcome.gotIt", tableName: "ClubMemberWelcome")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.text, fullWidth: false))
                    .accessibilityIdentifier("club.welcome.close")
                }
                // G11 §6.3: the page primary floats; no bar or background behind it.
            }
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { rewardBadgeCheck?.run() }
            // CLB-detail-29: two exits are enough (去看活动 / 知道了, plus the drag); no toolbar 关闭.
        }
    }
    /// Server text wins (as `ClubMemberWelcome.memberPricePerk` does); otherwise `MoneyDisplay.yuan` (¥12.50).
    private var memberPriceText: String? {
        guard value.memberPricePerk != nil, let price = value.club.memberDiscountPrice else { return nil }
        if let text = value.club.memberDiscountPriceText?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            return text
        }
        return LocaleDisplay.money(Decimal(price), locale: locale)
    }

    /// MP `buildWelcomeItems` (club/detail js:2604-2611): the member price is the events item's sub-line, never its own
    /// row, and a merchant viewer gets no perks. The old extra Section printed Core's 「成员价 …」 verbatim, so English
    /// showed Chinese and the perk appeared twice.
    /// G8-pages club (MP js:2807-2822): the title is 报名俱乐部的局 (merchant: 看看俱乐部的局); the sub-line is the merchant
    /// rule 商家身份不能报名, or the real perks joined with 、 — 成员优先报名、成员价 ¥X.
    private var eventsTitleKey: String {
        value.eventsKey == "welcome.events.priority" ? "welcome.events.normal" : value.eventsKey
    }
    private var eventsSub: Text? {
        if value.role == "merchant" { return Text("club.welcome.merchantNoSignup") }
        var parts: [Text] = []
        if value.club.prioritySignupEnabled == true { parts.append(Text("club.welcome.perk.priority")) }
        if let memberPriceText { parts.append(Text("club.welcome.memberPrice \(memberPriceText)")) }
        guard var line = parts.first else { return nil }
        for part in parts.dropFirst() { line = line + Text("club.welcome.perkSeparator") + part }
        return line
    }
    private var eventsStep: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(eventsTitleKey), tableName: "ClubMemberWelcome")
                    .fixedSize(horizontal: false, vertical: true)
                if let eventsSub {
                    eventsSub
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("club.welcome.memberPrice")
                }
            }
        } icon: {
            Image(systemName: "calendar").accessibilityHidden(true)
        }
    }

    private func step(_ symbol: String, _ text: Text) -> some View {
        Label {
            text.fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).accessibilityHidden(true)
        }
    }
}
