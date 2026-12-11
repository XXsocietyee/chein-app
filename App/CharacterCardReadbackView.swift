import SwiftUI

/// Leaves the card retired when the page goes away. A late read cannot refill it.
/// subpackageMember/character/index: branches on `CharacterCardPageModel.phase` (loading / empty / error / unknown / ready).
@available(macOS 14.0, *)
@MainActor struct CharacterCardReadbackView: View {
    @ObservedObject var session: AppSession
    let model: CharacterCardReadback
    @State private var login = false
    @Environment(\.dismiss) private var dismiss
    /// k60-states row 126 (P42): the card's own skeleton, top-aligned, instead of a centred spinner.
    private var loadingSkeleton: some View {
        CYSkeleton(variant: .card, label: "characterCard.loading")
            .padding(.horizontal, CYSpacing.lg)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .accessibilityIdentifier("characterCard.loading")
    }
    var body: some View {
        let _ = session.account?.id
        let card = model.cardIfCurrent()
        let page = model.pageModel
        // Mini-program subpackageMember/character: 我的角色卡 with the run's traits; states are user words, never raw availability codes.
        Group {
            switch page.phase {
            case .loading:
                loadingSkeleton
            case .error:
                // R7-MEM-24-1: MP `failure()` states (user-character.js:121-131): 登录 / 无权查看 / 暂时无法查看该主题 /
                // 链接已失效 / 登录状态已变更 / 请更新 / 角色卡暂时无法读取, each with the MP action or none.
                let failure = CharacterCardFailure(model.issue)
                // pp8: the MP cy-empty states draw as the Liquid empty card (std-refs #10) with the one MP action.
                CYLiquidEmptyState(systemImage: failure.systemImage, title: LocalizedStringKey(failure.titleKey),
                             actionTitle: failure.actionKey.map { LocalizedStringKey($0) },
                             showsOr: false,
                             titleIdentifier: "characterCard.error",
                             actionIdentifier: failure.actionIdentifier,
                             action: failure.hasAction ? {
                                 switch failure {
                                 case .signIn: login = true
                                 case .missingLink: dismiss()
                                 default: Task { await model.load() }
                                 }
                             } : nil)
                .padding(.horizontal, CYSpacing.pageHorizontal)
            case .unknown:
                CYEmptyState(systemImage: "person.text.rectangle", "characterCard.unavailable",
                             detailVerbatim: CharacterCardPageModel.unknownStat, messageIdentifier: "characterCard.unknown",
                             actionTitle: "characterCard.refresh", actionIdentifier: "characterCard.refresh") { Task { await model.load() } }
                    // One stop: without the combine the container label also replaced the Refresh button's own name.
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(Text("characterCard.unavailable"))
                    .accessibilityValue(PageTemplateVoiceOver.spoken(optional: CharacterCardPageModel.unknownStat))
                    .accessibilityHint(Text("characterCard.refresh"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { Task { await model.load() } }
            case .empty:
                // 链接已失效 only when the ready card has no attributes and no RPG block (character/index.wxml:10).
                // A failed refresh keeps the last card. An RPG block stays on screen even with no attributes.
                if model.isCurrent, let card, card.rpgSheet != nil || model.issue != nil {
                    readyCard(card)
                } else {
                    CYLiquidEmptyState(systemImage: "link.badge.plus", title: "characterCard.empty", actionTitle: "characterCard.back",
                                       showsOr: false, titleIdentifier: "characterCard.empty",
                                       actionIdentifier: "characterCard.back") { dismiss() }
                        .padding(.horizontal, CYSpacing.pageHorizontal)
                }
            case .ready:
                if model.isCurrent, let card {
                    readyCard(card)
                } else {
                    loadingSkeleton
                }
            }
        }
        .cyAnimation(CYMotion.smooth, value: page.phase)
        // vf-member (12-11): MP character/index.wxss .character-page background var(--cy-color-bg-page): flat black, no
        // ambient glow. Player domain, dark only.
        .scrollContentBackground(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CYDS.Tone.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
        // MP cy-page-title 我的角色卡: the large left title under the bare cy-nav-bar.
        .cyLargePageTitle("characterCard.title")
        .sheet(isPresented: $login, onDismiss: { Task { await model.load() } }) {
            LoginView(intent: .player).environmentObject(session)
        }
        .task { await model.load() }
        .onDisappear { model.dismiss() }
    }

    /// PLY-24-6: the ready card ends with 刷新角色卡. pp8: as in the MP (character/index.wxml:61) the button is the
    /// last block of the card list (after the RPG card), not a pinned bar: `CharacterSheetDetailView` paints it from
    /// the `.refreshable` action, which calls the existing read. A failure stays on this card, its words pinned below.
    private func readyCard(_ card: CharacterCard) -> some View {
        CharacterSheetDetailView(card: card, rpgSheet: card.rpgSheet, definitionSource: card.definitionSource,
                                 attributeLevels: card.attributeLevels)
            .refreshable { await model.load() }
            .safeAreaInset(edge: .bottom, spacing: CYSpacing.sm) {
                if model.issue != nil {
                    let failure = CharacterCardFailure(model.issue)
                    Text(LocalizedStringKey(failure.titleKey))
                        .cyText(.body)
                        .foregroundStyle(CYColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.horizontal, CYSpacing.pageHorizontal)
                        .padding(.vertical, CYSpacing.sm)
                        .accessibilityIdentifier("characterCard.refresh.failure")
                }
            }
    }

}

/// R7-MEM-24-1: the MP character page failure states (`STATES` in character/index.js).
enum CharacterCardFailure: Equatable {
    case signIn, forbidden, unavailable, missingLink, sessionChanged, upgrade, error
    init(_ issue: PlayExperienceError?) {
        switch issue {
        case .unauthorized?: self = .signIn
        case .staleSession?: self = .sessionChanged
        case .unsupported?: self = .upgrade
        case .rejected(let code, _)?:
            switch code {
            case 401, 2: self = .signIn
            case 403: self = .forbidden
            case 404: self = .unavailable
            case 400: self = .missingLink
            case 426: self = .upgrade
            default: self = .error
            }
        default: self = .error
        }
    }
    var titleKey: String {
        switch self {
        case .signIn: return "characterCard.failure.unauthorized"
        case .forbidden: return "characterCard.failure.forbidden"
        case .unavailable: return "characterCard.failure.topicUnavailable"
        case .missingLink: return "characterCard.empty"
        case .sessionChanged: return "characterCard.failure.sessionChanged"
        case .upgrade: return "characterCard.failure.upgrade"
        case .error: return "characterCard.failure.error"
        }
    }
    var systemImage: String {
        switch self {
        case .signIn, .forbidden, .sessionChanged: return "lock"
        case .unavailable: return "questionmark.folder"
        case .missingLink: return "link.badge.plus"
        case .upgrade: return "arrow.down.app"
        case .error: return "exclamationmark.triangle"
        }
    }
    /// MP: 不可查看 and 请更新 carry no action.
    var hasAction: Bool { self != .unavailable && self != .upgrade }
    var actionKey: String? {
        switch self {
        case .signIn: return "auth.signIn"
        case .missingLink: return "characterCard.back"
        case .unavailable, .upgrade: return nil
        default: return "characterCard.refresh"
        }
    }
    var actionIdentifier: String? {
        switch self {
        case .signIn: return "characterCard.signIn"
        case .missingLink: return "characterCard.back"
        case .unavailable, .upgrade: return nil
        default: return "characterCard.refresh"
        }
    }
}
