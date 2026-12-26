import CheinRoute
import SwiftUI

/// Only shown inside the native entry sheet, whose toolbar × is the one close control.
@MainActor struct NativeRouteErrorView: View {
    let failure: NativeRouteFailure
    let goHome: () -> Void
    /// QA-554: a code with only a shop's own number: 搜索 is the way on, 首页 stays below it.
    var searchShop: (() -> Void)? = nil
    @Environment(\.locale) private var locale
    var body: some View {
        ContentUnavailableView {
            Label("nativeNav.error.title", systemImage: "questionmark.folder")
        } description: {
            if failure == .legacyTeamLink {
                Text("team.page.legacyLink").font(.headline)
                Text("team.page.legacyLink.detail")
            } else if searchShop != nil {
                Text(MemberPopupCopy.text("无法识别此店铺，请按店名搜索。", "This code doesn’t identify the shop. Search by name instead.", locale: locale))
            } else {
                Text(failure == .cannotOpen ? "nativeNav.error.cannotOpen" : "nativeNav.error.detail")
            }
        } actions: {
            if let searchShop {
                Button(MemberPopupCopy.text("搜索店铺", "Search shops", locale: locale), action: searchShop)
                    .buttonStyle(.cy(.primary, fullWidth: false)).controlSize(.large)
                    .accessibilityIdentifier("nativeNav.error.search")
            }
            Button("homeFeed.title", action: goHome)
                .buttonStyle(.cy(searchShop == nil ? .primary : .secondary, fullWidth: false)).controlSize(.large)
                .accessibilityIdentifier("nativeNav.error.home")
        }.navigationTitle("nativeNav.error.title").navigationBarTitleDisplayMode(.inline)
            .accessibilityElement(children: .contain).accessibilityIdentifier("nativeNav.error")
    }
}

/// QA-554: a code or link with only a shop's own number. 1.0 has neither a shop page nor a read that names its member, so
/// the search by name is the way on.
@MainActor struct ShopNumberCodeView: View {
    let session: AppSession
    var body: some View {
        NativeRouteErrorView(failure: .cannotOpen, goHome: { open("home") }, searchShop: { open("search") })
    }
    /// Closes the entry sheet when there is one; the shell then opens the page, as for a scanned door.
    private func open(_ page: String) {
        session.dismissNativeEntry()
        QuestAppIntentInbox.shared.post(CheinOpenRequest(page: page))
    }
}

@MainActor struct TeamInvitationEntryView: View {
    let makeCoordinator: () -> TeamCoordinator
    var onLogin: (() -> Void)? = nil
    var onOpen: ((TeamInvitationRoute) -> Void)? = nil
    @State private var code = ""
    @State private var route: TeamInvitationPresentation?
    @State private var invalid = false
    /// MP PG-014 `_backToCodeEntry`: a code the server cannot resolve comes back to this field with the reason.
    @State private var lookupReason: LocalizedStringKey?
    @State private var looking = false
    /// Counts rejected codes (format or lookup) so each rejection plays one warning haptic.
    @State private var rejectTicks = 0
    @Environment(\.locale) private var locale
    private static let maxCodeLength = 40
    /// The preset values let design fixtures open the page on a typed code with its MP error showing;
    /// every app caller leaves them at their defaults (empty field, no error).
    init(makeCoordinator: @escaping () -> TeamCoordinator, onLogin: (() -> Void)? = nil,
         onOpen: ((TeamInvitationRoute) -> Void)? = nil, presetCode: String = "", presetInvalid: Bool = false,
         presetReason: LocalizedStringKey? = nil) {
        self.makeCoordinator = makeCoordinator
        self.onLogin = onLogin
        self.onOpen = onOpen
        _code = State(initialValue: presetCode)
        _invalid = State(initialValue: presetInvalid)
        _lookupReason = State(initialValue: presetReason)
    }
    private func clearCode() {
        code = ""
        invalid = false
        lookupReason = nil
    }
    private func open() {
        guard !looking else { return }
        // MP submitCode: normalizeJoinCode (team-invite-qr.js). Any other shape stays on the field.
        guard let normalized = TeamInviteQRView.normalizeJoinCode(code),
              let value = try? TeamInvitationRoute(code: normalized) else {
            invalid = true; lookupReason = nil; rejectTicks += 1; return
        }
        invalid = false; lookupReason = nil
        Task { await lookUp(value) }
    }
    private func lookUp(_ value: TeamInvitationRoute) async {
        let coordinator = makeCoordinator()
        // Signed out or unconfigured: the invitation page owns those states (sign-in action, unconfigured copy).
        guard coordinator.authenticated, coordinator.configured else { proceed(value); return }
        looking = true
        await coordinator.loadDetail(.invitation(value.code))
        looking = false
        guard TeamInviteQRView.normalizeJoinCode(code) == value.code else { return }
        if coordinator.detail != nil || coordinator.messageKey == "team.signIn" { proceed(value); return }
        lookupReason = Self.reason(coordinator)
        rejectTicks += 1
    }
    private func proceed(_ value: TeamInvitationRoute) {
        if let onOpen { onOpen(value) } else { route = TeamInvitationPresentation(route: value) }
    }
    /// MP `_backToCodeEntry` reasons, in the same precedence (network, 401/403, refused, other).
    private static func reason(_ coordinator: TeamCoordinator) -> LocalizedStringKey {
        if coordinator.readFailure == .network { return "mpr3.team.joinCodeNetwork" }
        if coordinator.readFailure == .forbidden { return "mpr3.team.joinCodeForbidden" }
        if coordinator.readRefused { return "team.invite.unavailable" }
        return "team.page.inviteUnavailable"
    }
    var body: some View {
        Group {
            if looking {
                // MP load with no team yet: the detail skeleton, 正在读取队伍邀请 (wxml skeleton, not the code field).
                CYSkeleton(variant: .detail, label: "team.page.readingInvite")
                    .accessibilityIdentifier("team.loading")
                    .padding(.horizontal, CYDS.Space.pageX)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            } else {
                Form {
                    // MP team/join `?entry=code`: 加入码 (≤ 40) with the error under it,
                    // then 下一步, the page's one primary, which looks the code up.
                    Section {
                        LabeledContent {
                            HStack(spacing: CYDS.Space.x2) {
                                TextField("nativeNav.team.codePlaceholder", text: $code)
                                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .onChange(of: code) { _, value in
                                        if value.count > Self.maxCodeLength { code = String(value.prefix(Self.maxCodeLength)) }
                                        invalid = false; lookupReason = nil
                                    }
                                    .submitLabel(.next).onSubmit(open)
                                    .accessibilityIdentifier("nativeNav.team.code")
                                if !code.isEmpty {
                                    // cy-field clearable: aria-label 清空 + the field label.
                                    Button(action: clearCode) {
                                        Image(systemName: "xmark.circle.fill")
                                            .foregroundStyle(CYDS.Tone.text3)
                                            .frame(minWidth: CYDS.Size.touch, minHeight: CYDS.Size.touch)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text(verbatim: locale.pick("清空加入码", "Clear join code")))
                                    .accessibilityIdentifier("nativeNav.team.codeClear")
                                }
                            }
                        } label: { Text("nativeNav.team.code") }
                    } footer: {
                        if invalid {
                            Label("mpr3.team.joinCodeInvalid", systemImage: "exclamationmark.circle")
                                .foregroundStyle(CYColor.dangerText)
                                .accessibilityIdentifier("nativeNav.team.codeError")
                        } else if let lookupReason {
                            Label(lookupReason, systemImage: "exclamationmark.circle")
                                .foregroundStyle(CYColor.dangerText)
                                .accessibilityIdentifier("nativeNav.team.codeLookupError")
                        }
                    }
                }
                // Liquid Dark: black canvas + ambient glow; 下一步 rides the keyboard as the page's one primary.
                .scrollContentBackground(.hidden)
                .cyBottomCTA {
                    Button(action: open) {
                        Text("nativeNav.team.next").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.cy(.primary))
                    .disabled(code.isEmpty)
                    .accessibilityLabel(G1TJ.text("g1tj.team.findByCode"))
                    .accessibilityIdentifier("nativeNav.team.next")
                }
                .cyLiquidCanvas()
            }
        }
        .cyPageTitle("team.invitation")
        .navigationDestination(item: $route) { item in
            TeamInvitationDestination(route: item.route, makeCoordinator: makeCoordinator, onLogin: onLogin)
        }
        .privacySensitive()
        .cyHaptic(.warning, trigger: rejectTicks)
        .cyDomainScreen(.player)
    }
}
private struct TeamInvitationPresentation: Hashable {
    let id = UUID(); let route: TeamInvitationRoute
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
@MainActor private struct TeamInvitationDestination: View {
    let route: TeamInvitationRoute
    let makeCoordinator: () -> TeamCoordinator
    var onLogin: (() -> Void)?
    var body: some View {
        TeamDetailView(lookup: .invitation(route.code), coordinator: makeCoordinator(), makeCoordinator: makeCoordinator)
            .toolbar { if let onLogin { Button("team.signIn", action: onLogin) } }
    }
}

/// Normal wall entry for a source /badge query link. HTTPS links still go through the
/// separate approved-origin router; this form accepts only the documented relative path.
@MainActor struct BadgeRouteEntryView: View {
    let reader: any ProfileReading
    var media: (any ObjectCardImageLoading)? = nil
    @State private var text = ""
    @State private var route: BadgeRoutePresentation?
    @State private var invalid = false
    @State private var scope = UUID()
    var body: some View {
        Form {
            TextField("nativeNav.badge.path", text: $text, axis: .vertical)
                .textInputAutocapitalization(.never).autocorrectionDisabled().accessibilityIdentifier("nativeNav.badge.path")
            Text("nativeNav.badge.notice").font(.subheadline).foregroundStyle(.secondary)
            if invalid { Text("nativeNav.invalid").foregroundStyle(CYColor.dangerText) }
        }
        // Liquid Dark: black canvas + glow; 打开 is the bottom white primary riding the keyboard.
        .scrollContentBackground(.hidden)
        .cyBottomCTA {
            Button {
                guard case .badge(let parameters) = NativeNavigationContract.parseInternal(text) else { invalid = true; return }
                invalid = false; route = BadgeRoutePresentation(parameters: parameters, scope: scope)
            } label: {
                Text("nativeNav.open").frame(maxWidth: .infinity)
            }
            .buttonStyle(.cy(.primary))
            .disabled(text.isEmpty)
        }
        .cyLiquidCanvas()
        .navigationTitle("nativeNav.badge.open").navigationBarTitleDisplayMode(.inline)
            .cySheet(item: $route) { target in Group {
                NavigationStack {
                    ObjectBadgeRoutePreview(parameters: target.parameters, expectedScope: target.scope, currentScope: { scope }, media: media)
                        .toolbar { Button("nativeNav.close") { route = nil } }
                }
                }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
            .onChange(of: reader.identity) { _, _ in scope = UUID(); route = nil; text = "" }
            .onDisappear { scope = UUID(); route = nil }
    }
}
private struct BadgeRoutePresentation: Identifiable {
    let id = UUID(); let parameters: ObjectBadgeDetailParameters; let scope: UUID
}
