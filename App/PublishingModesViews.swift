import SwiftUI
import UIKit
import MapKit
import Combine

/// Form behaviour shared by the publish forms: system grouped background, keyboard dismissed by scrolling.
private struct PublishFormChrome: ViewModifier {
    func body(content: Content) -> some View {
        content.scrollDismissesKeyboard(.interactively)
    }
}
private extension View { func publishFormChrome() -> some View { modifier(PublishFormChrome()) } }

/// Additive composition surface. Parent supplies professional-editor routing and the current
/// account epoch. No production mutation approval, map provider or token is created here.
@MainActor struct PublishingModesView: View {
    let service: PublishingService?
    let account: PublishingSession?
    /// Kept for callers; quick setup (its only user here) left the menu with MP V3-44.
    var makeAIDraft: (() -> any PublishingAIDraftServing)? = nil
    var makeIdentityRegistration: (() -> PublisherIdentityRegistrationService?)? = nil
    var makeActivityTemplate: (() -> AnyView)? = nil
    var makeActivityCover: (() -> ActivityCoverService?)? = nil
    var placeSearch: (any PublishingPlaceSearching)? = nil
    var draftStore: PublishingDraftStore? = nil
    var openProfessional: (ProjectEditDraft) -> Void
    var openResource: (PublishedResource) -> Void
    /// Mini-program publish menu, second level 专业手动: an empty professional editor for the chosen route type.
    var makeProfessional: ((ProjectEditProduct) -> AnyView)? = nil
    /// Mini-program publish menu card 互动: template intro, naming, then the template editor.
    var makeTemplateAuthoring: (() -> AnyView)? = nil
    /// R7-PC-D1-1 (MP subpackageA/pages/myproject): the session 我的项目 screen; nil keeps the legacy list (fixtures).
    var makeProjects: (() -> AnyView)? = nil
    /// Mini-program: activity publishing is for club leaders; other roles never see the entry.
    private var showsActivity: Bool { account == nil || account?.role == "club" }
    var body: some View {
        // mp-r3-publish: the same three choices, in the same order, as the MP publish sheet (`cy-publish-sheet`) and
        // the 发布 tab "+": 自由探索, 城市定向, 互动. MP V3-44 removed quick setup (快速配置), so a topic type opens the
        // professional editor directly. 发布活动 / 我的项目 / 发布人登记 stay below as the native secondary section
        // (the MP reaches them from 我的项目 and the club pages).
        List {
            // fix/1128c-ai-showcase: AI is the visible first step of creating (owner 11-28); the MP choices follow.
            Section {
                NavigationLink { SessionAICreationHubView() } label: {
                    AICreationRow(title: "aiCreation.title", detail: "aiCreation.entry.detail", symbol: "wand.and.stars")
                }
                .accessibilityIdentifier("publishModes.ai")
            }
            Section {
                if let makeProfessional {
                    NavigationLink { makeProfessional(.freeExplore) } label: { Label("projectEdit.freeExplore", systemImage: "location.magnifyingglass") }
                        .accessibilityIdentifier("publishModes.pro.freeExplore")
                    NavigationLink { makeProfessional(.city) } label: { Label("projectEdit.city", systemImage: "map") }
                        .accessibilityIdentifier("publishModes.pro.city")
                }
                if let makeTemplateAuthoring {
                    NavigationLink { makeTemplateAuthoring() } label: { Label("publishTab.publish.interaction", systemImage: "puzzlepiece.extension") }
                        .accessibilityIdentifier("publishModes.interaction")
                }
            }
            Section {
                if showsActivity {
                    NavigationLink { ActivityPublishingView(service: service, account: account, placeSearch: placeSearch, draftStore: draftStore, makeIdentityRegistration: makeIdentityRegistration, makeActivityTemplate: makeActivityTemplate, makeActivityCover: makeActivityCover, openResource: openResource, makeProjects: makeProjects) } label: {
                        Label("publishModes.activity", systemImage: "calendar.badge.plus")
                    }
                }
                NavigationLink { if let makeProjects { makeProjects() } else { PublishingProjectsView(service: service, account: account, openResource: openResource) } } label: {
                    Label("publishModes.projects", systemImage: "square.stack")
                }
                NavigationLink { PublishingIdentityStatusView(service: service, account: account) } label: {
                    Label("publishModes.identity", systemImage: "person.text.rectangle")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(Text("publishModes.title")).navigationBarTitleDisplayMode(.inline).accessibilityIdentifier("publishModes.home")
    }
}
@MainActor struct QuickPublishingView: View {
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var journey = QuickPublishingJourneyOwner()
    var placeSearch: (any PublishingPlaceSearching)?
    var account: PublishingSession? = nil
    var draftStore: PublishingDraftStore? = nil
    var makeAIDraft: (() -> any PublishingAIDraftServing)? = nil
    var simplePageRead: ((PublishingRead) async throws -> ProjectEditJSON)? = nil
    /// fix/1128c-ai-showcase: "Draft with AI" opens the AI draft sheet as the first step.
    var opensAIOnAppear: Bool = false
    var openProfessional: (ProjectEditDraft) -> Void
    @StateObject private var simplePage = QuickPublishSimplePageOwner()
    @State private var didAutoOpenAI = false
    @State private var promptInput = ""
    @State private var showManualEditor = false

    private static let inspirationPrompts: [String] = [
        "publishModes.quick.idea.oldTown",
        "publishModes.quick.idea.familyWeekend",
        "publishModes.quick.idea.rainyDay"
    ]

    var body: some View {
        let _ = journey.bind(account: account)
        let draft = journey.draftBinding()
        let hasDraft = !draft.wrappedValue.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !draft.wrappedValue.nodes.isEmpty

        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.x5) {
                headerRow
                heroSection(draft: draft, hasDraft: hasDraft)

                if !hasDraft {
                    inspirationSection
                }

                if journey.draftBeforeAI != nil {
                    Button(role: .destructive, action: journey.undoAIAction()) {
                        Label("aiCreation.undoDraft", systemImage: "arrow.uturn.backward")
                            .cyText(.label)
                            .foregroundStyle(CYDS.Tone.danger)
                            .padding(.horizontal, CYDS.Space.x4)
                            .padding(.vertical, CYDS.Space.x2)
                            .background(CYDS.Tone.card, in: Capsule())
                            .overlay(Capsule().strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("aiCreation.undoDraft")
                }

                manualEditorToggle(hasDraft: hasDraft)

                if showManualEditor || hasDraft {
                    manualEditorContent(draft: draft)
                }
            }
            .padding(.horizontal, CYDS.Space.x5)
            .padding(.top, CYDS.Space.x3)
            .padding(.bottom, CYDS.Space.x8)
        }
        .background {
            ZStack {
                CYDS.Tone.bg.ignoresSafeArea()
                LinearGradient(
                    colors: [CYDS.Tone.info.opacity(0.05), CYDS.Tone.info.opacity(0.02), Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomPromptBar
        }
        .publishFormChrome()
        .disabled(!journey.canEdit)
        .cyCreatorAuthoringRoot()
        .navigationTitle(Text(verbatim: ""))
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .onAppear { journey.appear(active: scenePhase == .active) }
        .task(id: account?.epoch) { await simplePage.load(read: simplePageRead, draft: journey.draft) }
        .task { await autoOpenAIIfAsked() }
        .onChange(of: scenePhase) { _, phase in journey.setActive(phase == .active) }
        .background { QuickPublishingJourneyLifetime(owner: journey).frame(width: 0, height: 0) }
        .background {
            if let original = journey.presentation {
                QuickPublishingJourneyPresenter(
                    owner: journey,
                    original: original,
                    placeSearch: placeSearch,
                    initialIdea: promptInput
                )
                .id(original.id)
            }
        }
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: CYDS.Space.x3) {
            Text("publishModes.quick")
                .cyText(.sectionTitle)
                .foregroundStyle(CYDS.Tone.text)
            Spacer(minLength: CYDS.Space.x2)
            HStack(spacing: CYDS.Space.x1) {
                Image(systemName: "clock")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.link)
                    .accessibilityHidden(true)
                Text("publishModes.quick.quotaLeft \(simplePage.quotaText)")
                    .cyText(.caption, monospacedDigit: true)
                    .foregroundStyle(CYDS.Tone.text)
            }
            .padding(.horizontal, CYDS.Space.x3)
            .padding(.vertical, CYDS.Space.x2)
            .background(CYDS.Tone.card, in: Capsule())
            .overlay(Capsule().strokeBorder(CYDS.Tone.info.opacity(0.18), lineWidth: CYDS.Size.hairline))
            .accessibilityIdentifier("publishModes.quick.quota")
        }
    }

    private func heroSection(draft: Binding<QuickPublishDraft>, hasDraft: Bool) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Button {
                draft.wrappedValue.product = draft.wrappedValue.product == .city ? .freeExplore : .city
            } label: {
                (draft.wrappedValue.product == .freeExplore ? Text("publishModes.quick.kicker.free") : Text("publishModes.quick.kicker.city"))
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.link)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("publishModes.quick.modeToggle")

            (hasDraft ? Text("publishModes.quick.heroTitleDraft") : Text("publishModes.quick.heroTitle"))
                .cyText(.display)
                .foregroundStyle(CYDS.Tone.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var inspirationSection: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x3) {
            Text("publishModes.quick.inspirationTitle")
                .cyText(.meta)
                .foregroundStyle(CYDS.Tone.text2)

            QuickPublishChipFlow(spacing: CYDS.Space.x3) {
                ForEach(Self.inspirationPrompts.map { appLocalized(String.LocalizationValue(stringLiteral: $0), locale: locale) }, id: \.self) { idea in
                    Button {
                        promptInput = idea
                    } label: {
                        HStack(spacing: CYDS.Space.x2) {
                            Text(verbatim: idea)
                                .cyText(.bodyCompact)
                                .foregroundStyle(CYDS.Tone.text)
                            Image(systemName: "arrow.right")
                                .cyText(.caption)
                                .foregroundStyle(CYDS.Tone.link)
                                .accessibilityHidden(true)
                        }
                        .padding(.horizontal, CYDS.Space.x4)
                        .padding(.vertical, CYDS.Space.x3)
                        .background(CYDS.Tone.card, in: Capsule())
                        .overlay(Capsule().strokeBorder(CYDS.Tone.info.opacity(0.18), lineWidth: CYDS.Size.hairline))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, CYDS.Space.x2)
    }

    private func manualEditorToggle(hasDraft: Bool) -> some View {
        Button {
            withAnimation(CYMotion.snappy) {
                showManualEditor.toggle()
            }
        } label: {
            HStack(spacing: CYDS.Space.x1) {
                Text("publishModes.quick.manualToggle")
                    .cyText(.meta)
                    .foregroundStyle(CYDS.Tone.text2)
                Image(systemName: (showManualEditor || hasDraft) ? "chevron.down" : "chevron.right")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text3)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, CYDS.Space.x1)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("publishModes.quick.manualToggle")
    }

    @ViewBuilder
    private func manualEditorContent(draft: Binding<QuickPublishDraft>) -> some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x4) {
            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                CYStepProgressHeader(
                    Text("publishModes.quick"),
                    systemImage: "wand.and.stars",
                    done: Self.stepsDone(draft.wrappedValue),
                    total: 3,
                    identifier: "publishModes.quick.steps"
                )
                Divider().overlay(CYDS.Tone.hairline)
                QuickPublishSimplePageStatus(owner: simplePage)
            }
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous).strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))

            VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                Text("publishModes.details")
                    .cyText(.caption)
                    .foregroundStyle(CYDS.Tone.text2)
                Picker("publishModes.product", selection: draft.product) {
                    Text("projectEdit.city").tag(ProjectEditProduct.city)
                    Text("projectEdit.freeExplore").tag(ProjectEditProduct.freeExplore)
                }
                .pickerStyle(.menu)
                Divider().overlay(CYDS.Tone.hairline)
                TextField("publishModes.name", text: draft.title)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .submitLabel(.next)
                    .accessibilityIdentifier("publishModes.quick.name")
                Divider().overlay(CYDS.Tone.hairline)
                TextField("publishModes.description", text: draft.description, axis: .vertical)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(3...8)
            }
            .padding(CYDS.Space.x4)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous).strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))

            ForEach(draft.nodes) { $node in
                let index = (draft.wrappedValue.nodes.firstIndex { $0.id == node.id } ?? 0) + 1
                VStack(alignment: .leading, spacing: CYDS.Space.x3) {
                    HStack {
                        Text("publishModes.stopNumber \(index)")
                            .cyText(.label)
                            .foregroundStyle(CYDS.Tone.text2)
                        Spacer()
                        Button("publishModes.remove", role: .destructive, action: journey.removeNodeAction(node.id))
                            .cyText(.meta)
                            .foregroundStyle(CYDS.Tone.danger)
                            .buttonStyle(.plain)
                    }
                    TextField("publishModes.name", text: $node.name)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .submitLabel(.next)
                    Divider().overlay(CYDS.Tone.hairline)
                    TextField("publishModes.description", text: $node.description, axis: .vertical)
                        .cyText(.body)
                        .foregroundStyle(CYDS.Tone.text)
                        .lineLimit(2...6)
                    Divider().overlay(CYDS.Tone.hairline)
                    Button(action: journey.openPlaceAction(node.id)) {
                        HStack {
                            Label("publishModes.choosePlace", systemImage: node.confirmedPlace == nil ? "mappin.and.ellipse" : "checkmark.circle.fill")
                                .cyText(.bodyCompact)
                                .foregroundStyle(node.confirmedPlace == nil ? CYDS.Tone.link : CYDS.Tone.success)
                            Spacer()
                            Text(verbatim: node.confirmedPlace.map { $0.address.isEmpty ? $0.name : $0.address } ?? "—")
                                .cyText(.meta)
                                .foregroundStyle(CYDS.Tone.text2)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(CYDS.Space.x4)
                .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous).strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
            }

            Button(action: journey.addNodeAction()) {
                Label("publishModes.addNode", systemImage: "plus.circle")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.link)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CYDS.Space.x4)
                    .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: CYDS.Radius.card, style: .continuous).strokeBorder(CYDS.Tone.hairline, lineWidth: CYDS.Size.hairline))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("publishModes.quick.add")

            if journey.problem {
                VStack(alignment: .leading, spacing: CYDS.Space.x1) {
                    Text("publishModes.confirmEveryPlace")
                        .cyText(.label)
                    ForEach(Array(QuickPublishValidation.issues(draft.wrappedValue).enumerated()), id: \.offset) { _, issue in
                        Text(verbatim: issue.message)
                            .cyText(.meta)
                    }
                }
                .foregroundStyle(CYColor.dangerText)
            }

            if account != nil && draftStore != nil {
                HStack(spacing: CYDS.Space.x3) {
                    Button("publishModes.saveLocal", action: journey.saveAction(store: draftStore))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.link)
                        .buttonStyle(.plain)
                    Button("publishModes.restoreLocal", action: journey.restoreAction(store: draftStore))
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.link)
                        .buttonStyle(.plain)
                    if !journey.storageMessage.isEmpty {
                        Text(LocalizedStringKey(journey.storageMessage))
                            .cyText(.caption)
                            .foregroundStyle(CYDS.Tone.text2)
                    }
                }
            }

            Button(action: journey.handoffAction(openProfessional)) {
                Text("publishModes.continueEditor")
            }
            .buttonStyle(.cy(.primary))
            .disabled(!journey.canEdit)
            .accessibilityIdentifier("publishModes.quick.continue")
        }
    }

    private var bottomPromptBar: some View {
        VStack(spacing: CYDS.Space.x3) {
            Capsule()
                .fill(CYDS.Tone.info.opacity(0.22))
                .frame(width: CYDS.Size.grabWidth, height: CYDS.Size.grabHeight)
                .accessibilityHidden(true)

            HStack(alignment: .center, spacing: CYDS.Space.x2) {
                Image(systemName: "star")
                    .cyText(.bodyCompact)
                    .foregroundStyle(CYDS.Tone.link)
                    .accessibilityHidden(true)

                Text(verbatim: "*")
                    .cyText(.label)
                    .foregroundStyle(CYDS.Tone.danger)
                    .accessibilityHidden(true)

                TextField("publishModes.quick.promptPlaceholder", text: $promptInput, axis: .vertical)
                    .cyText(.body)
                    .foregroundStyle(CYDS.Tone.text)
                    .lineLimit(1...3)
                    .submitLabel(.send)
                    .onSubmit {
                        journey.openAIAction(makeClient: makeAIDraft)()
                    }
                    .accessibilityIdentifier("publishModes.quick.promptInput")

                Button(action: journey.openAIAction(makeClient: makeAIDraft)) {
                    Text("生成")
                        .cyText(.label)
                        .foregroundStyle(CYDS.Tone.onAccent)
                        .padding(.horizontal, CYDS.Space.x5)
                        .padding(.vertical, CYDS.Space.x3)
                        .background(CYDS.Tone.link, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!journey.canEdit)
                .accessibilityIdentifier("contextPublish.ai.open")
            }
            .padding(.leading, CYDS.Space.x4)
            .padding(.trailing, CYDS.Space.x2)
            .padding(.vertical, CYDS.Space.x2)
            .background(CYDS.Tone.card, in: RoundedRectangle(cornerRadius: CYDS.Radius.floatingSheet, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: CYDS.Radius.floatingSheet, style: .continuous)
                    .strokeBorder(CYDS.Tone.info.opacity(0.18), lineWidth: CYDS.Size.hairline)
            )
        }
        .padding(.horizontal, CYDS.Space.x4)
        .padding(.top, CYDS.Space.x3)
        .padding(.bottom, CYDS.Space.x3)
        .background(
            UnevenRoundedRectangle(
                topLeadingRadius: CYDS.Radius.sheet,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: CYDS.Radius.sheet,
                style: .continuous
            )
            .fill(CYDS.Tone.card)
            .ignoresSafeArea(edges: .bottom)
        )
    }
}

private struct QuickPublishChipFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, maxX: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y += row + spacing
                row = 0
            }
            x += size.width + spacing
            row = max(row, size.height)
            maxX = max(maxX, x - spacing)
        }
        return CGSize(width: maxX, height: y + row)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += row + spacing
                row = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}
extension QuickPublishingView {
    /// Once per page: after the push settles, open the AI draft sheet (the journey's own fences still apply).
    func autoOpenAIIfAsked() async {
        guard opensAIOnAppear, !didAutoOpenAI else { return }
        try? await Task.sleep(nanoseconds: 400_000_000)
        guard !Task.isCancelled, !didAutoOpenAI else { return }
        didAutoOpenAI = true
        journey.openAIAction(makeClient: makeAIDraft)()
    }
    /// Details done = a name; stops done = at least one stop, every stop named and placed. The editor step is the handoff.
    static func stepsDone(_ draft: QuickPublishDraft) -> Int {
        let issues = QuickPublishValidation.issues(draft)
        let detailsDone = !issues.contains(.titleMissing)
        let stopsDone = !draft.nodes.isEmpty && issues.allSatisfy { $0 == .titleMissing }
        return (detailsDone ? 1 : 0) + (stopsDone ? 1 : 0)
    }
}
@MainActor struct ActivityPublishingView: View {
    @Environment(\.locale) private var locale
    @Environment(\.analyticsEventClient) private var analytics
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    /// a11y-dt r3: the MP 选择时间段 date icon (12 pt) grows with the row text instead of staying 12 pt at AX5.
    @ScaledMetric(relativeTo: .body) private var dateIconSide: CGFloat = 12
    // r11 N-32: the unused `CYDomainPalette(.topicEditor)` accessor is gone; the page uses system tint / semantic colours.
    @StateObject private var localClear = ActivityPublishingLocalClearOwner()
    @StateObject private var timeRange = ActivityPublishingTimeRangeOwner()
    @StateObject private var identityRegistration = PublisherIdentityRegistrationOwner()
    @StateObject private var templateSelection = ActivityTemplateSelectionOwner()
    @StateObject private var cover = ActivityCoverAuthoringOwner()
    @StateObject private var submission = ActivityPublishingSubmissionOwner()
    let service: PublishingService?
    let account: PublishingSession?
    var placeSearch: (any PublishingPlaceSearching)?
    var draftStore: PublishingDraftStore? = nil
    @State private var draftID = UUID()
    var makeIdentityRegistration: (() -> PublisherIdentityRegistrationService?)? = nil
    var makeActivityTemplate: (() -> AnyView)? = nil
    var makeActivityCover: (() -> ActivityCoverService?)? = nil
    var openResource: ((PublishedResource) -> Void)? = nil
    /// R9-PC-D1-1: MP subpackageA/pages/myproject (index.wxml:8-10) — the post-publish 我的项目 link opens the real
    /// my-project page; nil keeps the read-only publishing list.
    var makeProjects: (() -> AnyView)? = nil
    @State private var draft = ActivityPublishDraft()
    @State private var picker: String?
    /// Nicknames of the collaborators picked in this session (the draft keeps member ids only).
    @State private var collaboratorNames: [Int: String] = [:]
    @StateObject private var organizerRead = ActivityPublishOrganizerRead()
    @State private var review: PublishingReview?
    @State private var localReview = false
    @State private var wizardStep = 0
    @State private var wizardBlock: String?
    @State private var abandonConfirm = false
    @State private var draftSaveState: CYPublishSaveState = .unsavedChanges
    @State private var showResultSheet = false
    /// MP activity/index.js onResultSheetClose: closing the result lands on 我的项目 › 活动.
    @State private var openProjectsAfterResult = false
    @State private var toastMessage: String?
    private var busy: Bool { submission.busy }
    @State private var message = ""
    private var acknowledged: Bool { submission.outcome == .acknowledged }
    private var uncertain: Bool { submission.outcome == .unknown || submission.lockUnavailable }
    /// MP cy-inline-error 活动尚未发布 (activity/index.wxml): the submit stopped, so the failure gets a warning haptic.
    private var submitFailed: Bool {
        switch submission.outcome {
        case .some(.notSent), .some(.rejected): return true
        default: return false
        }
    }
    private var coverEditable: Bool { !busy && !acknowledged && !uncertain && !identityRegistration.open && !templateSelection.open && review == nil && !localReview && picker == nil && timeRange.presentation == nil && (service == nil || service?.currentSession == account) }
    private var editable: Bool { !busy && !acknowledged && !uncertain && !identityRegistration.open && !templateSelection.open && !cover.isOpen }
    private var requiresIdentity: Bool {
        account?.region == .china && account?.role == "club" && draft.tickets.contains {
            Decimal(string: $0.price, locale: Locale(identifier: "en_US_POSIX")).map { $0 > 0 } == true
        }
    }
    private var chinese: Bool { locale.language.languageCode?.identifier == "zh" }
    var body: some View {
        let _ = submission.bind(account: account, draftID: draftID, draft: draft, service: service)
        let _ = cover.bind(read: { .init(session: account, target: .newDraft(draftID), draft: ProjectEditPendingMaterials.exactData(draft), reference: draft.coverURL, editable: coverEditable) }, apply: { value in
            guard coverEditable else { return false }; draft.coverURL = value; return true
        }, service: { makeActivityCover?() })
        let _ = templateSelection.bind(session: account, draftID: draftID, draft: draft)
        let templateSelectionAction = templateSelection.actionID
        let templateReadID = templateSelection.readID
        let _ = identityRegistration.bind(account: account, draftID: draftID, draft: draft)
        let _ = localClear.bind(account: account, draftID: draftID, draft: draft, editable: mayClear)
        let _ = timeRange.bind(account: account, draftID: draftID, draft: draft, editable: mayEditTimeRange)
        // The modifier chain is split in two stages for the type checker;
        // the modifiers keep their original order.
        // Mini-program guardPublisherRole: publish_precheck admits the form; 403 shows the server's reason.
        // C-A6: a merchant account checks /api/merchant/access/me as the MP does.
        // Owner 2026-12-01 (player-only v1): merchant precheck is off in Release (`PlayerLaunch.merchantCenterEnabled`).
        ActivityPublishPrecheckGate(merchantHost: PlayerLaunch.merchantCenterEnabled && account?.role == "merchant") { publishingForm(templateSelectionAction: templateSelectionAction, templateReadID: templateReadID) }
        .onChange(of: submission.receipt?.activityID) { _, id in
            guard let id, id > 0, submission.receipt?.committed == true else { return }
            MiniProgramAnalytics.track(analytics, "activity_publish_success", bizType: "activity", bizID: id,
                pagePath: "/pages/publish/activity/index", properties: ["name": .string(draft.name)])
            toastMessage = MerchantCloseCopy.text("活动已发布", "Activity published", locale)
            showResultSheet = true
        }
        // Design pass me (P7): the publish completion is a moment: a success haptic with the result sheet.
        .sensoryFeedback(.success, trigger: showResultSheet, condition: CYHapticTransition.isOn)
        // Next-round item 2 (motion and feedback): a stopped submit warns once, like the MP inline error appearing.
        .cyHaptic(.warning, trigger: submitFailed, where: CYHapticTransition.turnedOn)
        .cySheet(isPresented: $showResultSheet) {
            PlayCloseResultSheet(
                title: MerchantCloseCopy.text("活动已发布", "Activity published", locale),
                message: MerchantCloseCopy.text("发布成功，活动已进入项目列表。", "Published. The activity is now in your project list.", locale),
                detail: nil,
                closeIdentifier: cyAccessibilityID(id: "publishModes.activity.result.close"),
                onClose: {
                    showResultSheet = false
                    if resultProjectsAvailable { openProjectsAfterResult = true }
                }
            )
            .cyCreatorAuthoringRoot()
        }
        .navigationDestination(isPresented: $openProjectsAfterResult) {
            if let makeProjects {
                makeProjects()
            } else if let account, let service, let openResource {
                PublishingProjectsView(service: service, account: account, openResource: { resource in
                    guard service.currentSession == account else { return }; openResource(resource)
                }, readOnly: true, initialType: "activity").id(account.epoch)
            }
        }
        .cyToast(verbatimMessage: $toastMessage)
        // C-A7: one creator domain for the whole activity form and its sheets.
        .cyCreatorAuthoringRoot()
        .background {
            if let original = timeRange.presentation {
                ActivityPublishingTimeRangePresenter(owner: timeRange, original: original) { selected in
                    timeRange.apply(selected, original: original, draft: $draft, account: account, draftID: draftID,
                        timeZoneID: TimeZone.autoupdatingCurrent.identifier, allowed: mayEditTimeRange)
                }.id(original.id)
            }
        }
        .cySheet(isPresented: Binding(get: { picker != nil }, set: { if !$0 { picker = nil } })) {
            pickerSheet
                .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
                .cyCreatorAuthoringRoot()
        }
        .cySheet(isPresented: $localReview) {
            let snapshot = review
            NavigationStack {
                List {
                    Section {
                        LabeledContent("publishParity.activity.title", value: draft.name)
                        LabeledContent("publishModes.addressName", value: draft.addressName.isEmpty ? "—" : draft.addressName)
                        LabeledContent("publishModes.start", value: draft.start.isEmpty ? "—" : draft.start)
                        LabeledContent("publishModes.end", value: draft.end.isEmpty ? "—" : draft.end)
                        LabeledContent("publishModes.ticket", value: String(draft.tickets.count))
                    }
                    if !draft.description.isEmpty {
                        Section("publishParity.activity.description") { Text(draft.description) }
                    }
                }
                .navigationTitle(Text("publishModes.review")).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("publishModes.cancel", role: .cancel) {
                            guard review == snapshot else { return }
                            if let snapshot { service?.cancel(snapshot) }; review = nil; localReview = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button { if let snapshot { Task { await submit(snapshot) } } } label: { Text("publishModes.confirm") }
                            .disabled(snapshot == nil || busy || service?.mutationsConfigured != true)
                    }
                }
            }
            .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
            .cyCreatorAuthoringRoot()
        }
    }
    private var selectedTimeRangeText: String {
        let start = draft.start.trimmingCharacters(in: .whitespacesAndNewlines)
        let end = draft.end.trimmingCharacters(in: .whitespacesAndNewlines)
        switch (start.isEmpty, end.isEmpty) {
        case (false, false): return "\(start) – \(end)"
        case (false, true): return start
        case (true, false): return end
        case (true, true): return "—"
        }
    }
    /// Empty type matches the mini-program placeholder. A chosen type keeps the selected-count line.
    private var activityTypeRowValue: String {
        guard !draft.categoryIDs.isEmpty else {
            return PlayAreaPopupCopy.text("请选择活动类型", "Choose activity type", locale: locale)
        }
        return appLocalized("publishModes.selectedCount \(draft.categoryIDs.count)", locale: locale)
    }
    private func publishingForm(templateSelectionAction: UUID, templateReadID: UUID) -> some View {
        // Mini-program publish/activity: step dots, then per step —
        // basics (title, venue, dates, type), content (description, cover, template),
        // tickets (collaborators, ticket options, add ticket, publisher identity).
        // Input errors sit in red under the field they refer to.
        Form {
            Group {
                // mp-r3-publish: MP publish/activity has one step-dots row (基本信息 · 活动内容 · 票务与合作). The wizard
                // chrome is that row (progress header, tappable visited steps, save state); a second checklist card
                // repeating the same three steps is not shown.
                Section {
                    ActivityPublishingWizardChrome(
                        step: wizardStep,
                        block: wizardBlock,
                        issues: ActivityPublishingStatusHelper.issues(for: draft, locale: locale),
                        saveState: draftSaveState,
                        isSubmittingReview: busy,
                        onSelectStep: { target in
                            wizardStep = ActivityPublishingWizard.clamp(target)
                            wizardBlock = nil
                        },
                        onSubmitReview: { Task { await prepare() } }
                    )
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: CYSpacing.xs, leading: 0, bottom: CYSpacing.xs, trailing: 0))
                if ActivityPublishingWizard.clamp(wizardStep) == 0 {
                    Section {
                        HStack {
                            TextField("publishParity.activity.title", text: $draft.name)
                            clearButton(.name)
                        }
                        fieldError("name")
                        // C-A2 (MP activity index.wxml:43-50): the venue name comes from 选择地点, never typed.
                        LabeledContent("publishModes.addressName", value: draft.addressName.isEmpty ? "—" : draft.addressName)
                        fieldError("addressName")
                        Button { picker = "place" } label: {
                            chooserRow("publishModes.choosePlace", value: draft.place.map { $0.address.isEmpty ? $0.name : $0.address }, icon: "mappin.and.ellipse")
                        }
                    } header: { Text(verbatim: CoreLoopCopy(locale: locale).t("配置基本信息", "Basics & Location")) }
                    .disabled(!editable)
                    Section {
                        Button {
                            localClear.invalidate()
                            timeRange.open(account: account, draftID: draftID, draft: draft, now: Date(), timeZoneID: TimeZone.autoupdatingCurrent.identifier)
                        } label: {
                            LabeledContent {
                                Text(verbatim: selectedTimeRangeText)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            } label: {
                                Label {
                                    Text("publishModes.chooseTimeRange")
                                } icon: {
                                    // MP: pages/publish/activity/index.wxml:62 (icon_date3.png, .picker_group image 24rpx)
                                    MPAsset.FeatureIcon.iconDate3.resizable().scaledToFit().frame(width: dateIconSide, height: dateIconSide)
                                        .accessibilityHidden(true)
                                }
                            }
                        }
                            .disabled(!mayEditTimeRange || !timeRange.canOpen(account: account, draftID: draftID, draft: draft, now: Date()))
                            .accessibilityIdentifier("publishModes.activity.timeRange.open")
                    // C-A2 (MP index.wxml:53-70): start / end come from 选择时间段 only; shown read-only.
                    LabeledContent("publishModes.start", value: draft.start.isEmpty ? "—" : draft.start)
                        .accessibilityIdentifier("publishModes.activity.start")
                    fieldError("startDate")
                    LabeledContent("publishModes.end", value: draft.end.isEmpty ? "—" : draft.end)
                    fieldError("endDate")
                } header: { Text(verbatim: CoreLoopCopy(locale: locale).t("活动时间", "Schedule")) }
                .disabled(!editable)
                Section {
                    Button { picker = "category" } label: {
                        // MP activity/index.wxml: no category yet is 请选择活动类型, never an em dash.
                        chooserRow("publishParity.activity.type", value: activityTypeRowValue, icon: "tag")
                    }
                    fieldError("categoryIds")
                }
                .disabled(!editable)
            }
            if ActivityPublishingWizard.clamp(wizardStep) == 1 {
                Section {
                    HStack(alignment: .top) {
                        TextField("publishParity.activity.description", text: $draft.description, axis: .vertical).lineLimit(3...8)
                        clearButton(.description)
                    }
                    fieldError("description")
                    // Without the cover upload service, an existing cover link is the only way to set one.
                    if makeActivityCover == nil {
                        TextField("publishModes.cover", text: $draft.coverURL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    }
                } header: { Text(verbatim: CoreLoopCopy(locale: locale).t("活动说明", "Description")) }
                .disabled(!editable)
                Section {
                    ActivityCoverAuthoringSection(owner: cover)
                    fieldError("imgUrl")
                } header: { Text("publishModes.coverSection") }
                Section {
                    Button {
                        localClear.invalidate(); timeRange.retire()
                        templateSelection.begin(service: service, expected: templateSelectionAction, allowed: mayEditTimeRange)
                    } label: {
                        chooserRow("publishModes.template", value: draft.playTemplateID == nil ? nil : appLocalized("publishModes.selected", locale: locale), icon: "puzzlepiece")
                    }.accessibilityIdentifier("activityTemplate.open")
                    fieldError("templateId")
                } header: { Text(verbatim: CoreLoopCopy(locale: locale).t("关联玩法模板", "Play Template")) }
                .disabled(!editable)
                if templateSelection.open {
                    ActivityTemplateSelectionSection(owner: templateSelection, apply: { stamp in
                        templateSelection.apply(expected: stamp, draft: $draft, session: account, draftID: draftID,
                            allowed: !busy && !acknowledged && !uncertain && !identityRegistration.open)
                    }, createAvailable: makeActivityTemplate != nil)
                }
            }
            if ActivityPublishingWizard.clamp(wizardStep) == 2 {
                // r8 C-A4 (MP activity wxml:135, js getUserData): 发起人信息未加载 + 重试 above 合作者.
                ActivityPublishOrganizerHost(read: organizerRead)
                // mp-r3-publish K50 (MP activity/index.wxml:136-152): 合作者 lists the organizer (主理人, no remove),
                // then each collaborator with its own remove button, then 添加合作者 (collaborator picker).
                Section {
                    if let owner = organizerRead.owner {
                        ActivityCollaboratorRow(name: owner.nickname, avatar: URL(string: owner.avatar), isOwner: true, onRemove: nil)
                    }
                    ForEach(draft.collaboratorMemberIDs, id: \.self) { memberID in
                        ActivityCollaboratorRow(name: collaboratorNames[memberID], avatar: nil, isOwner: false) {
                            draft.collaboratorMemberIDs.removeAll { $0 == memberID }
                        }
                    }
                    EditorAddRow(title: Text("publishModes.collaborator.add"), accessibilityID: "publishModes.collaborators") { picker = "collaborator" }
                    Text(verbatim: CoreLoopCopy(locale: locale).tr(ActivityPublishingWizard.collaboratorSettlementNotice))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    fieldError("collaborators")
                } header: { Text("publishModes.collaborators") }
                .disabled(!editable)
                .task { await organizerRead.load() }
                ForEach($draft.tickets) { $ticket in
                    let index = draft.tickets.firstIndex { $0.id == ticket.id } ?? 0
                        Section {
                            HStack {
                                TextField("publishParity.ticket.name", text: $ticket.name)
                                clearButton(.ticketName(ticket.id))
                            }
                            fieldError("ticketName\(index)")
                            // CF-48: prices carry 积分, the only currency.
                            HStack(spacing: CYSpacing.s1_5) {
                                TextField("publishParity.ticket.price", text: $ticket.price).keyboardType(.decimalPad)
                                EditorKitText.text(EditorUnit.points.key).foregroundStyle(.secondary)
                            }
                            fieldError("ticketPrice\(index)")
                            HStack {
                                TextField("publishParity.ticket.stock", text: $ticket.stock).keyboardType(.numberPad)
                                clearButton(.ticketStock(ticket.id))
                            }
                            fieldError("ticketStock\(index)")
                            // r10 C-A8b: MP activity/index.wxml:158-186 tickets have no 开始 / 结束 fields; the activity span is sent.
                            fieldError("ticketEnd\(index)")
                        } header: {
                            // CF-33 / CF-58: one "⋯" per ticket (上移, 下移, 删除 last) instead of a red text link.
                            HStack {
                                Text("publishModes.ticketNumber \(index + 1)")
                                Spacer(minLength: CYSpacing.sm)
                                EditorRowActionsMenu(index: index, count: draft.tickets.count, deleteTitle: Text("publishModes.remove"),
                                                     menuID: "publishModes.ticket.menu.\(index)") { action in
                                    switch action {
                                    case .delete:
                                        draft.tickets.removeAll { $0.id == ticket.id }
                                    case .moveUp, .moveDown:
                                        if let destination = EditorReorder.destination(for: action, index: index, count: draft.tickets.count) {
                                            draft.tickets.move(fromOffsets: IndexSet(integer: index), toOffset: destination)
                                        }
                                    case .duplicate:
                                        break
                                    }
                                }
                                .textCase(nil)
                            }
                        }
                        .disabled(!editable)
                }
                // pp6 (MP publish/activity/index.wxml step 2, top to bottom): tickets → 发布前摘要 / 修改摘要 box →
                // 添加票单 → 发布者实名. The summary box carries its own heading, so the section has no second title.
                Section {
                    ActivityPublishingReviewSummaryCard(
                        summary: ActivityPublishingWizard.reviewSummary(draft: draft),
                        merchantHost: PlayerLaunch.merchantCenterEnabled && account?.role == "merchant"
                    )
                }
                // vf 12-11 (MP `.publish-review`): the summary box sits on surface-subtle, not the white field card.
                .listRowBackground(CYDS.Tone.raised)
                Section {
                    EditorAddRow(title: Text("publishModes.addTicket"), accessibilityID: "editorKit.activity.addTicket") { draft.tickets.append(.init()) }
                        .disabled(!editable)
                    if wizardBlock == "ticket" { fieldError("ticket") }
                }
                if requiresIdentity {
                    // r10 C-A9-r7: MP pages/publish/activity/index.wxml:203-221 shows the real-name fields inline in the
                    // form (only when the publisher still needs them), not on a separate pushed page.
                    PublisherIdentityRegistrationSection(owner: identityRegistration, makeService: makeIdentityRegistration, enabled: mayClear)
                }
            }
            // pp6: MP publish/activity has no 草稿保存 block in the form; the app-only on-device draft actions live in
            // the nav-bar ⋯ menu (`pp6DraftMenu`: publishModes.saveLocal / restoreLocal), like the topic editor's 存到本机.
            submissionResult
            if !message.isEmpty {
                Section {
                    Text(LocalizedStringKey(message))
                        .foregroundStyle(message == "publishModes.invalid" || message == "publishModes.storageFailed" ? CYColor.dangerText : Color.secondary)
                        .accessibilityIdentifier("publishModes.message")
                }
            }
            }
            .listRowBackground(CYDS.Tone.card)
        }
        .scrollContentBackground(.hidden)
        .background(CYDS.Tone.bg)
        .publishFormChrome()
        .cyPushedChrome(domain: .topicEditor)
        .navigationTitle(Text("publishModes.activity"))
        // C-A3 (T&C §2): one system inline title; no second principal title drawn over it.
        .navigationBarTitleDisplayMode(.inline)
        .cyTransparentEdgeNav()
        .toolbar {
            if account != nil && draftStore != nil {
                ToolbarItem(placement: .topBarTrailing) { pp6DraftMenu }
            }
        }
        // G11 §6.3: the wizard's actions float over the content.
        .cyPinnedPrimary {
            ActivityPublishingWizardNavigation(step: wizardStep, enabled: editable, onCancel: cancelWizard, onBack: goBack, onNext: goNext, onReview: { Task { await prepare() } })
        }
        .onChange(of: draft) { _, _ in
            timeRange.retire()
            if let review { service?.cancel(review) }
            review = nil; localReview = false
            draftSaveState = .unsavedChanges
        }
        .onChange(of: account) { _, _ in
            cover.accountChanged(); localClear.invalidate(); timeRange.retire(); service?.invalidateReviews()
            draft = .init(); draftID = UUID(); review = nil; localReview = false; message = ""
            wizardStep = 0; wizardBlock = nil; abandonConfirm = false
        }
        // G11: the abandon confirm is the design-system centred modal (MP cy-modal), buttons pinned.
        .cyModalConfirm(
            isPresented: $abandonConfirm,
            title: PlayAreaPopupCopy.text("放弃未发布的活动？", "Give up this unpublished activity?", locale: locale),
            message: PlayAreaPopupCopy.text("已填写的活动内容不会保留。", "What you entered in this activity will not be kept.", locale: locale),
            cancelTitle: PlayAreaPopupCopy.text("继续编辑", "Keep editing", locale: locale),
            confirmTitle: PlayAreaPopupCopy.text("放弃", "Give up", locale: locale),
            isDestructive: true,
            cancelIdentifier: "publishModes.abandon.keepEditing",
            confirmIdentifier: "publishModes.abandon.confirm",
            onCancel: { abandonConfirm = false },
            onConfirm: { abandonConfirm = false; dismiss() }
        )
        .onAppear { submission.setActive(scenePhase == .active); cover.appear(active: scenePhase == .active); localClear.appear(active: scenePhase == .active); timeRange.setActive(scenePhase == .active); identityRegistration.appear(active: scenePhase == .active); templateSelection.setActive(scenePhase == .active) }
        .onChange(of: scenePhase) { _, phase in
            submission.setActive(phase == .active)
            if phase != .active { if let review { service?.cancel(review) }; review = nil; localReview = false }
            cover.setActive(phase == .active); localClear.setActive(phase == .active); timeRange.setActive(phase == .active); identityRegistration.setActive(phase == .active); templateSelection.setActive(phase == .active) }
        .onDisappear { identityRegistration.disappear(); localClear.retire(); if let review { service?.cancel(review) }; review = nil }
        .background { ActivityCoverLifetime(owner: cover).frame(width: 0, height: 0) }
        .background { ActivityPublishingSubmissionLifetime(owner: submission).frame(width: 0, height: 0) }
        .background { RetainedImagePresenterHost(host: cover.pickerHost).frame(width: 0, height: 0) }
        .background { ActivityPublishingTimeRangeLifetimeAnchor(owner: timeRange).frame(width: 0, height: 0) }
        .background { ActivityTemplateSelectionLifetimeAnchor(owner: templateSelection).frame(width: 0, height: 0) }
        .background {
            if let creation = templateSelection.creation, let makeActivityTemplate {
                ActivityTemplateCreationPresenter(owner: templateSelection, original: creation, content: makeActivityTemplate).id(creation.id)
            }
        }
        .task(id: templateReadID) { await templateSelection.read(templateReadID) }
    }
    private var mayClear: Bool { mayEditTimeRange && timeRange.presentation == nil }
    /// pp6: the on-device draft actions (save / restore) the MP form does not show, kept in the nav-bar ⋯ menu.
    private var pp6DraftMenu: some View {
        Menu {
            Button("publishModes.saveLocal") { saveLocalDraft() }
                .disabled(!editable)
            Button("publishModes.restoreLocal") { restoreLocalDraft() }
                .disabled(!editable)
        } label: {
            Image(systemName: "ellipsis.circle")
                .accessibilityLabel(Text("club.channel.moreActions"))
        }
        .accessibilityIdentifier("publishModes.activity.more")
    }
    private func restoreLocalDraft() {
        localClear.invalidate(); timeRange.retire()
        guard let account, let draftStore else { return }
        do {
            if let saved = try draftStore.loadActive(activity: true, session: account), let activity = saved.activity {
                draft = activity; draftID = saved.identity; message = "publishModes.restoredLocal"
                draftSaveState = .savedDraft(updatedAt: Self.draftTimestampNow(locale: locale))
                wizardStep = ActivityPublishingWizard.resume(savedStep: saved.wizardStep, draft: activity)
                wizardBlock = ActivityPublishingWizard.blockingField(wizardStep, activity)
            } else { message = "publishModes.noSavedLocal" }
        } catch {
            message = "publishModes.storageFailed"
            draftSaveState = .saveFailed(reason: appLocalized("publishModes.storageFailed", locale: locale), onRetry: { saveLocalDraft() })
        }
    }
    private func saveLocalDraft() {
        guard let account, let draftStore else { return }
        do {
            try draftStore.saveActive(PublishingLocalDraft(session: account, identity: draftID, activity: draft, wizardStep: wizardStep), session: account)
            message = "publishModes.savedLocal"
            draftSaveState = .savedDraft(updatedAt: Self.draftTimestampNow(locale: locale))
        } catch {
            message = "publishModes.storageFailed"
            draftSaveState = .saveFailed(reason: appLocalized("publishModes.storageFailed", locale: locale), onRetry: { saveLocalDraft() })
        }
    }
    private static func draftTimestampNow(locale: Locale) -> String {
        // Chinese keeps the MP `HH:mm`; English uses the locale clock ("7:30 PM").
        guard !LocaleDisplay.isChinese(locale) else {
            let formatter = DateFormatter()
            formatter.dateFormat = "HH:mm"
            return formatter.string(from: Date())
        }
        return Date().formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(locale))
    }
    private var mayEditTimeRange: Bool {
        editable && review == nil && !localReview && picker == nil &&
            (service == nil || service?.currentSession == account)
    }
    /// Red input error under the field the wizard stopped on.
    @ViewBuilder private func fieldError(_ field: String) -> some View {
        if wizardBlock == field {
            Text(verbatim: ActivityPublishingWizardValidationPresentation(locale: locale).message(for: field))
                .font(.footnote).foregroundStyle(CYColor.dangerText)
                .accessibilityIdentifier("publishModes.activity.wizard.validation")
        }
    }
    private func chooserRow(_ title: LocalizedStringKey, value: String?, icon: String? = nil) -> some View {
        LabeledContent {
            Text(verbatim: value ?? "—")
        } label: {
            if let icon { Label(title, systemImage: icon) } else { Text(title) }
        }
    }
    private func clearButton(_ field: ActivityPublishingLocalClearOwner.Field) -> some View {
        let action = localClear.action(field, draft: $draft, account: account, draftID: draftID, allowed: { mayClear })
        return Button(action: action) {
            Label("publishModes.clear", systemImage: "xmark.circle.fill").labelStyle(.iconOnly).foregroundStyle(.tertiary)
                .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.cy(.text, fullWidth: false))
            .disabled(!mayClear || !localClear.canClear(field, draft: draft, account: account, draftID: draftID))
            .accessibilityIdentifier("publishModes.activity.clear." + field.id)
    }
    @ViewBuilder private var pickerSheet: some View {
        if picker == "place" {
            PublishingPlacePicker(provider: placeSearch) { place in draft.place = place; draft.addressName = place.name; picker = nil }
        } else {
            PublishingOptionsPicker(service: service, account: account, kind: picker ?? "category", selected: picker == "category" ? draft.categoryIDs : picker == "collaborator" ? draft.collaboratorMemberIDs : draft.playTemplateID.map { [$0.rawValue] } ?? []) { values in
                if picker == "category" { draft.categoryIDs = values }
                else if picker == "collaborator" { draft.collaboratorMemberIDs = values }
                else { draft.playTemplateID = values.first.flatMap { AuthoringPlayTemplateID(rawValue: $0) } }; picker = nil
            } onConfirmOptions: { options in
                for option in options { collaboratorNames[option.id] = option.name }
            }
        }
    }
    /// MP `cy-inline-error` above the footer (activity/index.wxml): title 活动尚未发布, the reason, 重试 runs submit again.
    @ViewBuilder private func submitFailure(reason: String) -> some View {
        Text(verbatim: PlayAreaPopupCopy.text("活动尚未发布", "Activity not published yet", locale: locale))
            .font(.headline)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("publishModes.activity.submitError.title")
        CYInlineError(verbatim: reason, retryTitle: "cy.state.offline.retry", onRetry: editable ? { Task { await prepare() } } : nil)
            .accessibilityIdentifier("publishModes.activity.submitError")
    }
    @ViewBuilder private var submissionResult: some View {
        if let outcome = submission.outcome {
            Section {
                switch outcome {
                case .acknowledged:
                    Text("publishModes.acknowledged")
                case .unknown:
                    Text("publishModes.unknown")
                case .notSent:
                    submitFailure(reason: appLocalized("publishModes.notSent", locale: locale))
                case .rejected(let reason):
                    submitFailure(reason: reason.isEmpty ? appLocalized("publishModes.rejected", locale: locale) : reason)
                }
                if submission.canReadReceipt {
                    Button(chinese ? "刷新发布结果" : "Check publish status") { Task { await submission.readReceipt() } }
                        .accessibilityIdentifier("publishModes.activity.result.request")
                }
                if submission.receipt?.terminal == true {
                    Button(chinese ? "再发布一场活动" : "Publish another activity") {
                        guard submission.startAnotherActivity() else { return }
                        draft = ActivityPublishDraft(); draftID = UUID(); wizardStep = 0; wizardBlock = nil
                        review = nil; localReview = false; message = ""
                    }.disabled(submission.busy)
                }
                if submission.receiptReadUnavailable { Text(chinese ? "暂时无法刷新发布结果，请稍后再试。活动不会重复创建。" : "Can't check the publish status right now. Try again later; the activity won't be created twice.") }
                if let receipt = submission.receipt {
                    // MP result sheet (publish/activity/index.js:695): 活动已发布 · 发布成功，活动已进入项目列表。 Internal audit task IDs,
                    // callback flags and raw review codes stay out of the player's view.
                    if let id = receipt.activityID, receipt.committed {
                        Text(chinese ? "活动已发布，已进入我的项目。审核通过后玩家才能看到。" : "Activity published. It's in My projects, and players see it once it passes review.")
                        if let openResource, let resource = try? PublishedResource(kind: .activity, value: id) {
                            Button(chinese ? "查看活动" : "View activity") { openResource(resource) }.disabled(!submission.canReadProjects)
                        }
                    }
                    if let processing = receipt.processing {
                        Text(reviewSummary(processing)).foregroundStyle(.secondary)
                        if submission.canResumeProcessing {
                            Button(chinese ? "继续内容审核" : "Continue content review") { Task { await submission.readReceipt(resume: true) } }
                                .accessibilityIdentifier("publishModes.activity.result.resumeProcessing")
                            Text(chinese ? "上次的内容审核没有完成。继续不会重复创建活动，也不会重复上传图片。" : "The last content review didn't finish. Continuing won't create the activity again or re-upload images.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    } else if receipt.postProcessing != nil {
                        Text(chinese ? "审核进度暂时读不到，活动已保存。" : "Review progress isn't available right now. Your activity is saved.").foregroundStyle(.secondary)
                    }
                }
                if resultProjectsAvailable {
                    NavigationLink {
                        if let makeProjects { makeProjects() }
                        else if let account, let service, let openResource {
                            PublishingProjectsView(service: service, account: account, openResource: { resource in
                                guard service.currentSession == account else { return }; openResource(resource)
                            }, readOnly: true).id(account.epoch)
                        }
                    } label: { Text("publishModes.projects") }
                    .accessibilityIdentifier("publishModes.activity.result.projects")
                }
            }.accessibilityIdentifier("publishModes.activity.result")
        } else if submission.lockUnavailable {
            Text("publishModes.readFailed").accessibilityIdentifier("publishModes.activity.result.lockUnavailable")
        }
    }
    /// The same condition as the result card's 项目 link: a signed-in owner that can read its projects.
    private var resultProjectsAvailable: Bool {
        guard let account, let service, openResource != nil || makeProjects != nil else { return false }
        return submission.canReadProjects && service.currentSession == account
    }
    /// One player-facing line for the content review behind a created activity (no task IDs or raw codes).
    private func reviewSummary(_ processing: ActivityCreateRequestContract.Processing) -> String {
        reviewSummary(media: processing.media, audits: processing.audits, spotCheckState: processing.spotCheckState)
    }
    private func reviewSummary(_ processing: ProjectEditPostProcessingReceipt) -> String {
        reviewSummary(media: processing.media, audits: processing.audits, spotCheckState: processing.spotCheckState)
    }
    private func reviewSummary(media: [ProjectEditPostProcessingReceipt.Media], audits: [ProjectEditPostProcessingReceipt.Audit],
                               spotCheckState: String) -> String {
        let processing = (media: media, audits: audits, spotCheckState: spotCheckState)
        let rejected = processing.media.contains { $0.risky == true } || processing.audits.contains { $0.actions.contains("REJECT") || $0.state == "REJECT" }
        if rejected { return chinese ? "部分内容未通过审核，请在我的项目查看并修改。" : "Some content didn't pass review. Open My projects to check and edit it." }
        let approved = processing.audits.contains { $0.actions.contains("APPROVE") || $0.state == "APPROVE" }
        if approved { return chinese ? "内容审核已通过。" : "Content review passed." }
        if processing.spotCheckState == "NOT_REQUIRED" && processing.audits.isEmpty && processing.media.isEmpty {
            return chinese ? "这次发布无需内容审核。" : "No content review is needed for this activity."
        }
        return chinese ? "内容审核中，结果会显示在我的项目。" : "Content review in progress. The result will appear in My projects."
    }
    private func goNext() {
        if let next = ActivityPublishingWizard.advance(from: wizardStep, draft: draft) {
            wizardStep = next; wizardBlock = nil; message = ""
        } else {
            wizardStep = ActivityPublishingWizard.located(wizardStep, draft: draft)
            wizardBlock = ActivityPublishingWizard.blockingField(wizardStep, draft)
            message = "publishModes.invalid"
        }
    }
    private func goBack() { wizardStep = ActivityPublishingWizard.retreat(from: wizardStep); wizardBlock = nil }
    private func cancelWizard() {
        guard editable else { return }
        if draft == ActivityPublishDraft() { dismiss() } else { abandonConfirm = true }
    }
    private func prepare() async {
        guard ActivityPublishingWizard.acceptsReview(draft) else {
            wizardStep = ActivityPublishingWizard.located(ActivityPublishingWizard.steps.count, draft: draft)
            wizardBlock = ActivityPublishingWizard.blockingField(wizardStep, draft)
            message = "publishModes.invalid"
            return
        }
        guard let operation = submission.begin(allowCovered: false) else { return }
        localClear.invalidate(); timeRange.retire()
        defer { submission.finish(operation) }
        do {
            _ = try draft.wire()
            let value: PublishingReview?
            if let service, let account { value = try await service.prepareActivity(draft, session: account) }
            else { value = nil }
            guard submission.isCurrent(operation) else { if let value { service?.cancel(value) }; return }
            review = value; localReview = true; message = ""
        } catch {
            guard submission.isCurrent(operation), let key = ActivityPublishingSubmissionOwner.preparationMessage(error) else { return }; message = key
        }
    }
    private func submit(_ snapshot: PublishingReview) async {
        guard let review, review == snapshot, let service, review.session == account,
              let operation = submission.begin(allowCovered: true, submitting: true) else { return }
        localReview = false
        let result = await service.submit(review)
        guard submission.receive(result, operation: operation) else { return }
        self.review = nil; message = ""
    }
}
/// A local action lease for the full activity form, never a persistence or dispatch capability.
@MainActor final class ActivityPublishingLocalClearOwner: ObservableObject {
    enum Field {
        case name, description, ticketName(UUID), ticketStock(UUID)
        var id: String {
            switch self {
            case .name: return "name"
            case .description: return "description"
            case .ticketName(let id): return "ticketName." + id.uuidString
            case .ticketStock(let id): return "ticketStock." + id.uuidString
            }
        }
        func applying(to source: ActivityPublishDraft) -> ActivityPublishDraft? {
            var next = source
            switch self {
            case .name: guard !source.name.isEmpty else { return nil }; next.name = ""
            case .description: guard !source.description.isEmpty else { return nil }; next.description = ""
            case .ticketName(let id), .ticketStock(let id):
                guard source.tickets.filter({ $0.id == id }).count == 1,
                      let index = source.tickets.firstIndex(where: { $0.id == id }) else { return nil }
                if case .ticketName = self {
                    guard !source.tickets[index].name.isEmpty else { return nil }; next.tickets[index].name = ""
                } else {
                    guard source.tickets[index].stock != "0" else { return nil }; next.tickets[index].stock = "0"
                }
            }
            return next
        }
    }
    private struct Source: Encodable {
        let account: PublishingSession?
        let draftID: UUID
        let draft: ActivityPublishDraft
        let editable: Bool
    }
    private var source: Data?
    private var generation = UUID()
    private var visible = false
    private var active = false
    @Published private(set) var revision = 0
    private func bytes(account: PublishingSession?, draftID: UUID, draft: ActivityPublishDraft, editable: Bool = true) -> Data? {
        ProjectEditPendingMaterials.exactData(Source(account: account, draftID: draftID, draft: draft, editable: editable))
    }
    func bind(account: PublishingSession?, draftID: UUID, draft: ActivityPublishDraft, editable: Bool = true) {
        let next = bytes(account: account, draftID: draftID, draft: draft, editable: editable)
        if next != source { generation = UUID(); source = next }
    }
    func appear(active: Bool) {
        if !visible { invalidate(); visible = true }
        setActive(active)
    }
    func setActive(_ next: Bool) {
        guard next != active else { return }; invalidate(); active = next
    }
    func invalidate() { generation = UUID(); revision += 1 }
    func retire() { visible = false; invalidate() }
    func canClear(_ field: Field, draft: ActivityPublishDraft, account: PublishingSession?, draftID: UUID) -> Bool {
        visible && active && source != nil && source == bytes(account: account, draftID: draftID, draft: draft) &&
            field.applying(to: draft) != nil
    }
    func action(_ field: Field, draft: Binding<ActivityPublishDraft>, account: PublishingSession?, draftID: UUID,
                allowed: @escaping () -> Bool) -> () -> Void {
        let stamp = generation, expected = source
        return { [weak self] in
            guard let self, self.generation == stamp, self.source == expected, allowed(),
                  self.canClear(field, draft: draft.wrappedValue, account: account, draftID: draftID),
                  let next = field.applying(to: draft.wrappedValue) else { return }
            self.invalidate(); draft.wrappedValue = next
        }
    }
}


/// A local pair draft. Conversion reuses the existing publishing date codec.
struct ActivityPublishingTimeRangeDraft {
    var start: Date
    var end: Date
    private let originalStart: String
    private let originalEnd: String
    init?(source: ActivityPublishDraft, now: Date) {
        let first = ProjectEditDateSelection.date(source.start, ending: false)
        let last = ProjectEditDateSelection.date(source.end, ending: false)
        guard (source.start.isEmpty || first != nil), (source.end.isEmpty || last != nil),
              let fallback = ProjectEditDateSelection.beijingValue(now).flatMap({ ProjectEditDateSelection.date($0, ending: false) }) else { return nil }
        start = first ?? fallback; end = last ?? start.addingTimeInterval(3600)
        originalStart = source.start; originalEnd = source.end
    }
    func applying(to source: ActivityPublishDraft) -> ActivityPublishDraft? {
        guard source.start.utf8.elementsEqual(originalStart.utf8), source.end.utf8.elementsEqual(originalEnd.utf8),
              end > start, let first = ProjectEditDateSelection.beijingValue(start),
              let last = ProjectEditDateSelection.beijingValue(end), last > first else { return nil }
        var next = source
        if ProjectEditDateSelection.date(originalStart, ending: false) != start { next.start = first }
        if ProjectEditDateSelection.date(originalEnd, ending: false) != end { next.end = last }
        return next
    }
}


@MainActor final class ActivityPublishingTimeRangeOwner: ObservableObject {
    struct Presentation: Identifiable {
        let id = UUID()
        let generation: UUID
        let source: Data
        let draft: ActivityPublishingTimeRangeDraft
        let timeZoneID: String
    }
    private struct Source: Encodable {
        let account: PublishingSession?
        let draftID: UUID
        let draft: ActivityPublishDraft
        let editable: Bool
    }
    let objectWillChange = ObservableObjectPublisher()
    private var dismantling = false
    private(set) var presentation: Presentation? { willSet { publishChange() } }
    private func publishChange() { if !dismantling { objectWillChange.send() } }
    private var source: Data?
    private var generation = UUID()
    private var pageVisible = false { willSet { publishChange() } }
    private var sheetID: UUID?
    private var coveredByOwnSheet = false
    private var active = false { willSet { publishChange() } }
    private func bytes(account: PublishingSession?, draftID: UUID, draft: ActivityPublishDraft, editable: Bool = true) -> Data? {
        ProjectEditPendingMaterials.exactData(Source(account: account, draftID: draftID, draft: draft, editable: editable))
    }
    func bind(account: PublishingSession?, draftID: UUID, draft: ActivityPublishDraft, editable: Bool) {
        let next = bytes(account: account, draftID: draftID, draft: draft, editable: editable)
        if source != next { source = next; generation = UUID() }
    }
    func appear(active: Bool) {
        if !pageVisible, sheetID == nil, presentation != nil { retire() }
        pageVisible = true; setActive(active)
    }
    func parentAppeared() { pageVisible = true; coveredByOwnSheet = false }
    func parentDisappeared(departing: Bool, coveredByPresentation: Bool) {
        // UIKit may report coverage before the new sheet's onAppear. The concrete
        // route may survive that order, but Apply still requires its own sheetID.
        guard !departing, coveredByPresentation, active, let presentation,
              generation == presentation.generation, source == presentation.source else { disappear(); return }
        coveredByOwnSheet = true; pageVisible = false
    }
    func disappear() { pageVisible = false; coveredByOwnSheet = false; retire() }
    func dismantle() {
        dismantling = true; disappear(); dismantling = false
        Task { @MainActor [weak self] in self?.objectWillChange.send() }
    }
    func setActive(_ value: Bool) { active = value; if !value { retire() } }
    func retire() { generation = UUID(); presentation = nil; sheetID = nil; coveredByOwnSheet = false }
    func canOpen(account: PublishingSession?, draftID: UUID, draft: ActivityPublishDraft, now: Date) -> Bool {
        pageVisible && active && presentation == nil && source != nil &&
        source == bytes(account: account, draftID: draftID, draft: draft) && ActivityPublishingTimeRangeDraft(source: draft, now: now) != nil
    }
    func open(account: PublishingSession?, draftID: UUID, draft: ActivityPublishDraft, now: Date, timeZoneID: String) {
        guard canOpen(account: account, draftID: draftID, draft: draft, now: now), let source,
              let value = ActivityPublishingTimeRangeDraft(source: draft, now: now), TimeZone(identifier: timeZoneID) != nil else { return }
        presentation = .init(generation: generation, source: source, draft: value, timeZoneID: timeZoneID)
    }
    func current(_ value: Presentation, timeZoneID: String) -> Bool {
        active && (pageVisible || coveredByOwnSheet) && presentation?.id == value.id &&
        generation == value.generation && source == value.source && value.timeZoneID == timeZoneID
    }
    func sheetAppeared(_ value: Presentation, timeZoneID: String) {
        guard current(value, timeZoneID: timeZoneID) else { return }; sheetID = value.id
    }
    func close(_ value: Presentation) {
        guard presentation?.id == value.id else { return }; retire()
    }
    func binding(_ value: Presentation, timeZoneID: @escaping () -> String) -> Binding<Presentation?> {
        .init(get: {
            guard self.current(value, timeZoneID: timeZoneID()) else { return nil }; return value
        }, set: { if $0 == nil { self.close(value) } })
    }
    @discardableResult func apply(_ edited: ActivityPublishingTimeRangeDraft, original: Presentation,
                                  draft: Binding<ActivityPublishDraft>, account: PublishingSession?, draftID: UUID,
                                  timeZoneID: String, allowed: Bool) -> Bool {
        guard allowed, sheetID == original.id, current(original, timeZoneID: timeZoneID),
              source == bytes(account: account, draftID: draftID, draft: draft.wrappedValue),
              let next = edited.applying(to: draft.wrappedValue) else { return false }
        retire()
        if ProjectEditPendingMaterials.exactData(next) != ProjectEditPendingMaterials.exactData(draft.wrappedValue) { draft.wrappedValue = next }
        return true
    }
}

/// One already-open route owns its sheet binding; an initial nil body owns no presenter.
@MainActor struct ActivityPublishingTimeRangePresenter: View {
    @ObservedObject var owner: ActivityPublishingTimeRangeOwner
    let original: ActivityPublishingTimeRangeOwner.Presentation
    let apply: (ActivityPublishingTimeRangeDraft) -> Bool
    var body: some View {
        Color.clear.frame(width: 0, height: 0)
            .cySheet(item: owner.binding(original, timeZoneID: { TimeZone.autoupdatingCurrent.identifier })) { offered in
                Group {
                    ActivityPublishingTimeRangeSheet(owner: owner, original: offered, apply: apply)
                }
                .presentationDetents([.large]).presentationDragIndicator(.visible)
            }
    }
}

/// Keep modal coverage separate from the source controller leaving its hierarchy.
@MainActor struct ActivityPublishingTimeRangeLifetimeAnchor: UIViewControllerRepresentable {
    let owner: ActivityPublishingTimeRangeOwner
    func makeUIViewController(context: Context) -> ActivityPublishingTimeRangeLifetimeController {
        ActivityPublishingTimeRangeLifetimeController(owner: owner)
    }
    func updateUIViewController(_ controller: ActivityPublishingTimeRangeLifetimeController, context: Context) {}
    static func dismantleUIViewController(_ controller: ActivityPublishingTimeRangeLifetimeController, coordinator: ()) {
        controller.owner?.dismantle()
    }
}
@MainActor final class ActivityPublishingTimeRangeLifetimeController: UIViewController {
    weak var owner: ActivityPublishingTimeRangeOwner?
    private var departing = false
    init(owner: ActivityPublishingTimeRangeOwner) { self.owner = owner; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { return nil }
    private var ancestry: [UIViewController] {
        var result: [UIViewController] = [], next: UIViewController? = self
        while let value = next { result.append(value); next = value.parent }
        return result
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated); departing = false; owner?.parentAppeared()
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        departing = ancestry.contains { $0.isMovingFromParent || $0.isBeingDismissed }
    }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated); let source = ancestry
        owner?.parentDisappeared(departing: departing || source.contains { $0.isMovingFromParent || $0.isBeingDismissed },
            coveredByPresentation: source.contains { $0.presentedViewController != nil })
    }
}

@MainActor struct ActivityPublishingTimeRangeSheet: View {
    @ObservedObject var owner: ActivityPublishingTimeRangeOwner
    let original: ActivityPublishingTimeRangeOwner.Presentation
    let apply: (ActivityPublishingTimeRangeDraft) -> Bool
    @Environment(\.locale) private var locale
    @Environment(\.cyPalette) private var palette
    @State private var draft: ActivityPublishingTimeRangeDraft
    @State private var editingEnd = false
    @State private var failure = false
    #if DEBUG
    /// Design fixtures only: treats the synthetic presentation as current so the controls render enabled.
    var designPreview = false
    #endif
    init(owner: ActivityPublishingTimeRangeOwner, original: ActivityPublishingTimeRangeOwner.Presentation,
         apply: @escaping (ActivityPublishingTimeRangeDraft) -> Bool) {
        self.owner = owner; self.original = original; self.apply = apply
        _draft = State(initialValue: original.draft)
    }
    private var current: Bool {
        #if DEBUG
        if designPreview { return true }
        #endif
        return owner.current(original, timeZoneID: TimeZone.autoupdatingCurrent.identifier)
    }
    private func endpointRow(_ key: LocalizedStringKey, value: String, selected: Bool) -> some View {
        LabeledContent {
            Text(verbatim: value).monospacedDigit()
                .foregroundStyle(selected ? CYColor.brand : Color.secondary)
        } label: {
            Text(key).foregroundStyle(.primary).fontWeight(selected ? .semibold : .regular)
        }
        .contentShape(Rectangle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
    var body: some View {
        // Mini-program 设置活动时间 sheet: start / end switch, the picker, then one step action (Next, then Done).
        NavigationStack {
            Form {
                Section {
                    Button { editingEnd = false; failure = false } label: {
                        endpointRow("publishModes.start", value: ProjectEditDateSelection.beijingValue(draft.start) ?? "—", selected: !editingEnd)
                    }
                    endpointRow("publishModes.end", value: editingEnd ? (ProjectEditDateSelection.beijingValue(draft.end) ?? "—") : "—", selected: editingEnd)
                } footer: { Text("publishModes.beijingTime") }
                .listRowBackground(CYDS.Tone.card)
                Section {
                    DatePicker(selection: editingEnd ? $draft.end : $draft.start, displayedComponents: [.date, .hourAndMinute]) {
                        Text(LocalizedStringKey(editingEnd ? "publishModes.end" : "publishModes.start"))
                    }.datePickerStyle(.graphical).labelsHidden()
                        .environment(\.timeZone, TimeZone(identifier: original.timeZoneID) ?? .gmt)
                        .accessibilityIdentifier("publishModes.activity.timeRange.date")
                } footer: {
                    if failure || (editingEnd && draft.end <= draft.start) {
                        Text("publishModes.timeRange.invalid").foregroundStyle(CYColor.dangerText)
                            .accessibilityIdentifier("publishModes.activity.timeRange.invalid")
                    }
                }
                .listRowBackground(CYDS.Tone.card)
            }
            .scrollContentBackground(.hidden)
            .background(CYDS.Tone.bg)
            .disabled(!current)
            .navigationTitle(Text("publishModes.timeRange.title")).navigationBarTitleDisplayMode(.inline)
            .cyTransparentEdgeNav()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("publishModes.cancel") { owner.close(original) }.accessibilityIdentifier("publishModes.activity.timeRange.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    if editingEnd {
                        Button("publishModes.done") {
                            guard current else { return }; failure = !apply(draft)
                        }
                        .disabled(!current || draft.end <= draft.start).accessibilityIdentifier("publishModes.activity.timeRange.apply")
                    } else {
                        Button("publishModes.wizard.next") {
                            guard current else { return }
                            if draft.end <= draft.start { draft.end = draft.start.addingTimeInterval(3600) }
                            editingEnd = true; failure = false
                        }
                        .disabled(!current)
                        .accessibilityIdentifier("publishModes.activity.timeRange.next")
                    }
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onAppear { owner.sheetAppeared(original, timeZoneID: TimeZone.autoupdatingCurrent.identifier) }
            .onDisappear { owner.close(original) }
    }
}

@MainActor struct PublishingOptionsPicker: View {
    let service: PublishingService?
    let account: PublishingSession?
    let kind: String
    @State var selected: [Int]
    var onConfirm: ([Int]) -> Void
    /// The picked rows (names), for callers that list them (activity 合作者).
    var onConfirmOptions: (([PublishingOption]) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var keyword = ""
    @State private var rows: [PublishingOption] = []
    @State private var busy = false
    @State private var failed = false
    @State private var generation = 0
    /// MP `publish/components/collaborator-picker`: 选择合作者, the settlement notice, its own loading / failure / empty words and 关注：N.
    private var isCollaborator: Bool { kind == "collaborator" }
    var body: some View {
        NavigationStack {
            List {
                if isCollaborator {
                    Section { Text("activityPublishing.review.collaboratorNotice").font(.footnote).foregroundStyle(.secondary) }
                }
                if busy {
                    CYSkeleton(variant: .row, label: isCollaborator ? "publishModes.collaborator.loading" : "cy.state.loading")
                        .listRowBackground(Color.clear)
                }
                if failed {
                    ContentUnavailableView {
                        Label(LocalizedStringKey(isCollaborator ? "publishModes.collaborator.failed" : "publishModes.readFailed"), systemImage: "exclamationmark.triangle")
                    } actions: { CYStateActions { Button("publishModes.retry") { Task { await load() } } } }.listRowBackground(Color.clear)
                }
                if !busy && !failed && rows.isEmpty {
                    if isCollaborator {
                        ContentUnavailableView("publishModes.collaborator.empty", systemImage: "person.2").listRowBackground(Color.clear)
                    } else {
                        ContentUnavailableView("publishModes.empty", systemImage: "magnifyingglass").listRowBackground(Color.clear)
                    }
                }
                ForEach(rows) { row in
                    Button {
                        if selected.contains(row.id) { selected.removeAll { $0 == row.id } }
                        else if kind == "template" { selected = [row.id] } else { selected.append(row.id) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.name).foregroundStyle(Color.primary)
                                if !row.detail.isEmpty {
                                    if isCollaborator {
                                        Text("publishModes.collaborator.follows \(row.detail)").font(.footnote).foregroundStyle(.secondary)
                                    } else {
                                        Text(row.detail).font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            Spacer()
                            if selected.contains(row.id) { Image(systemName: "checkmark").foregroundStyle(CYColor.brand) }
                        }
                    }.accessibilityValue(selected.contains(row.id) ? Text("publishModes.selected") : Text("publishModes.notSelected"))
                }
            }.searchable(text: $keyword).onSubmit(of: .search) { Task { await load() } }
            .onChange(of: keyword) { _, value in if value.isEmpty { Task { await load() } } }
            .navigationTitle(Text(LocalizedStringKey(kind == "category" ? "publishParity.activity.type" : kind == "collaborator" ? "publishModes.collaborator.title" : "publishModes.template")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("publishModes.cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("publishModes.done") { onConfirmOptions?(rows.filter { selected.contains($0.id) }); onConfirm(selected) } } }
            .task { await load() }.onDisappear { generation += 1 }
        }
    }
    private func load() async {
        generation += 1; let stamp = generation; busy = true; failed = false
        guard let service, let account else { failed = true; busy = false; return }
        let query: PublishingRead = kind == "category" ? .categories(activity: true) : kind == "collaborator" ? .collaborators(keyword: keyword) : .templates(keyword: keyword, scope: "")
        do { let value = try await service.read(query, session: account); guard stamp == generation else { return }; rows = try PublishingContracts.options(value, kind: query); busy = false }
        catch { guard stamp == generation else { return }; rows = []; busy = false; failed = true }
    }
}
@MainActor struct PublishingPlacePicker: View {
    var provider: (any PublishingPlaceSearching)?
    var onConfirm: (PublishingPlace) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var keyword = ""
    @State private var rows: [PublishingPlace] = []
    @State private var selected: PublishingPlace?
    @State private var busy = false
    @State private var failed = false
    @State private var generation = 0
    var body: some View {
        NavigationStack {
            List {
                if busy { CYLoadingState().listRowBackground(Color.clear) }
                if failed || provider == nil { Text("publishModes.mapUnavailable").foregroundStyle(CYColor.dangerText) }
                if provider != nil && !failed {
                    // fix-1128b-social #26: tap the map to drop a pin; search results move it.
                    PublishingPlaceMapPreview(selected: selected, onDrop: dropPin)
                        .listRowInsets(EdgeInsets())
                }
                ForEach(rows) { place in
                    Button { selected = place } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(place.name).foregroundStyle(Color.primary)
                                Text(place.address).font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if selected?.id == place.id { Image(systemName: "checkmark").foregroundStyle(CYColor.brand).accessibilityHidden(true) }
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(selected?.id == place.id ? .isSelected : [])
                }
                if rows.isEmpty && !busy && !failed && provider != nil { ContentUnavailableView("publishModes.searchPlace", systemImage: "mappin.and.ellipse").listRowBackground(Color.clear) }
            }.searchable(text: $keyword).onSubmit(of: .search) { Task { await search() } }
            .onChange(of: keyword) { _, value in if value.isEmpty { generation += 1; selected = nil; rows = []; busy = false } }
            .navigationTitle(Text("publishModes.choosePlace")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("publishModes.cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("publishModes.confirmPlace") { if let selected { onConfirm(selected) } }.disabled(selected == nil) } }
            .onDisappear { generation += 1 }
        }
    }
    private func dropPin(_ coordinate: CLLocationCoordinate2D) {
        guard let pin = PublishingMapKitAdapter.droppedPin(coordinate) else { return }
        selected = pin
        Task { await nameDroppedPin(pin) }
    }
    private func nameDroppedPin(_ pin: PublishingPlace) async {
        guard let adapter = provider as? PublishingMapKitAdapter, let named = await adapter.named(pin) else { return }
        guard selected?.id == pin.id else { return }
        selected = named
    }
    private func search() async {
        generation += 1; let stamp = generation; selected = nil; rows = []; failed = false
        guard let provider, !keyword.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { busy = false; return }; busy = true
        do { let result = try await provider.search(keyword); guard stamp == generation else { return }; rows = result; busy = false }
        catch { guard stamp == generation else { return }; busy = false; failed = true }
    }
}

/// A view occurrence owns presentation only. The existing service and persistent journal
/// retain write approval, dispatch and uncertain-outcome authority.
@MainActor final class ActivityPublishingSubmissionOwner: ObservableObject {
    struct Context: Equatable {
        let account: PublishingSession?
        let draftID: UUID
        let draft: Data
        let serviceID: ObjectIdentifier?
    }
    struct Operation: Equatable { let visit: UUID; let id: UUID; let context: Context; let submitting: Bool }
    @Published private(set) var busy = false
    @Published private(set) var outcome: PublishingWriteOutcome?
    @Published private(set) var receipt: ActivityCreateRequestContract.Receipt?
    @Published private(set) var receiptReadUnavailable = false
    @Published private(set) var lockUnavailable = false
    private var ignoredCompletedRequest: String?
    private var context: Context?
    /// Shown as the rejection reason; the owner has no view locale, so it follows the in-app language choice.
    private static var originalRequestRejected: String {
        String(localized: LocalizedStringResource("publishModes.activity.requestRejected", defaultValue: "The original publish request was declined", locale: AppLanguageRuntime.active?.locale ?? .current))
    }
    private var service: PublishingService?
    private var visit = UUID()
    private var operation: Operation?
    private var visible = false
    private var covered = false
    private var active = true
    private var current: Bool {
        active && (visible || covered) && context != nil &&
            (service == nil || service?.currentSession == context?.account)
    }
    var canResumeProcessing: Bool { current && visible && !busy && receipt?.committed == true && receipt?.processing?.canResume == true && service?.canResumeActivityProcessing == true }
    var canReadReceipt: Bool { current && visible && !busy && service?.canReadActivityReceipt == true }
    var canReadProjects: Bool { current && visible && !busy && context?.account != nil && outcome != nil }
    func bind(account: PublishingSession?, draftID: UUID, draft: ActivityPublishDraft, service: PublishingService?) {
        guard let bytes = ProjectEditPendingMaterials.exactData(draft) else { retire(); context = nil; return }
        let next = Context(account: account, draftID: draftID, draft: bytes, serviceID: service.map(ObjectIdentifier.init))
        if context != next {
            if context?.account != account { ignoredCompletedRequest = nil }
            let preserveUnknown = context?.account == account && (outcome == .unknown || operation?.submitting == true)
            retire(); context = next; self.service = service
            if preserveUnknown { outcome = .unknown }
            refreshLock()
        }
    }
    func appeared() { visible = true; covered = false; refreshLock() }
    func disappeared(departing: Bool, coveredByPresentation: Bool) {
        visible = false
        if !departing && coveredByPresentation && active { covered = true; return }
        covered = false; invalidateOperation()
    }
    func setActive(_ value: Bool) { active = value; if !value { invalidateOperation() } else { refreshLock() } }
    func retire() { invalidateOperation(); outcome = nil; receipt = nil; receiptReadUnavailable = false; lockUnavailable = false }
    private func invalidateOperation() {
        // An interrupted submission cannot become a fresh editable form just because
        // its presentation callback was retired. Never clear the service journal here.
        if operation?.submitting == true { outcome = .unknown }
        visit = UUID(); operation = nil; busy = false
    }
    private func refreshLock() {
        guard let account = context?.account, let service, service.currentSession == account else { return }
        do {
            let pending = try service.hasUncertainOutcome(targetKey: "publishModes:activity:create", session: account)
            receipt = try service.retainedActivityReceipt(session: account)
            if !pending, receipt?.requestId == ignoredCompletedRequest { receipt = nil; outcome = nil }
            lockUnavailable = false
            if pending { outcome = .unknown }
            else if receipt?.committed == true { outcome = .acknowledged }
            else if receipt?.state == "REJECTED" { outcome = .rejected(Self.originalRequestRejected) }
        } catch { lockUnavailable = true }
    }
    func startAnotherActivity() -> Bool {
        guard current && visible && !busy, receipt?.terminal == true, outcome != .unknown, !lockUnavailable else { return false }
        ignoredCompletedRequest = receipt?.requestId; receipt = nil; outcome = nil
        return true
    }
    func readReceipt(resume: Bool = false) async {
        guard (resume ? canResumeProcessing : canReadReceipt), let account = context?.account, let service, let context else { return }
        let value = Operation(visit: visit, id: UUID(), context: context, submitting: false)
        operation = value; busy = true; receiptReadUnavailable = false
        do {
            let result: ActivityCreateRequestContract.Receipt
            if resume { result = try await service.resumeActivityProcessing(session: account) }
            else { result = try await service.readActivityOutcome(session: account) }
            guard isCurrent(value) else { return }
            receipt = result; outcome = result.committed ? .acknowledged : result.state == "REJECTED" ? .rejected(Self.originalRequestRejected) : .unknown
            operation = nil; busy = false; refreshLock()
        } catch {
            guard isCurrent(value) else { return }; receiptReadUnavailable = true; operation = nil; busy = false
        }
    }
    static func preparationMessage(_ error: Error) -> String? {
        if error is CancellationError { return nil }
        guard let failure = error as? PublishModesError else { return "publishModes.readFailed" }
        switch failure {
        case .invalidDraft: return "publishModes.invalid"
        case .changedSession: return nil
        case .forbidden: return "publishModes.clubOnly"
        case .staleReview, .conflict: return "publishModes.conflict"
        case .storage: return "publishModes.storageFailed"
        case .rejected: return "publishModes.rejected"
        case .invalidContract, .unavailable, .uncertain: return "publishModes.readFailed"
        }
    }
    func begin(allowCovered: Bool, submitting: Bool = false) -> Operation? {
        refreshLock()
        guard current, (visible || allowCovered), !busy, !lockUnavailable,
              outcome != .acknowledged, outcome != .unknown, let context else { return nil }
        let value = Operation(visit: visit, id: UUID(), context: context, submitting: submitting)
        operation = value; busy = true; outcome = nil; return value
    }
    func isCurrent(_ value: Operation) -> Bool {
        current && busy && operation == value && value.visit == visit && value.context == context
    }
    func finish(_ value: Operation) {
        guard isCurrent(value) else { return }; operation = nil; busy = false
    }
    @discardableResult func receive(_ result: PublishingWriteOutcome, operation value: Operation) -> Bool {
        guard isCurrent(value) else { return false }
        operation = nil; busy = false; outcome = result; refreshLock(); return true
    }
}

/// Modal review coverage is distinct from leaving the creator navigation hierarchy.
@MainActor struct ActivityPublishingSubmissionLifetime: UIViewControllerRepresentable {
    let owner: ActivityPublishingSubmissionOwner
    func makeUIViewController(context: Context) -> ActivityPublishingSubmissionLifetimeController { .init(owner: owner) }
    func updateUIViewController(_ controller: ActivityPublishingSubmissionLifetimeController, context: Context) {}
    static func dismantleUIViewController(_ controller: ActivityPublishingSubmissionLifetimeController, coordinator: ()) {
        controller.owner?.disappeared(departing: true, coveredByPresentation: false)
    }
}
@MainActor final class ActivityPublishingSubmissionLifetimeController: UIViewController {
    weak var owner: ActivityPublishingSubmissionOwner?
    private var departing = false
    init(owner: ActivityPublishingSubmissionOwner) { self.owner = owner; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { return nil }
    private var ancestry: [UIViewController] {
        var result: [UIViewController] = [], next: UIViewController? = self
        while let value = next { result.append(value); next = value.parent }; return result
    }
    override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); departing = false; owner?.appeared() }
    override func viewWillDisappear(_ animated: Bool) { super.viewWillDisappear(animated); departing = ancestry.contains { $0.isMovingFromParent || $0.isBeingDismissed } }
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        let source = ancestry
        owner?.disappeared(departing: departing || parent == nil || source.contains { $0.isMovingFromParent || $0.isBeingDismissed },
                           coveredByPresentation: source.contains { $0.presentedViewController != nil })
    }
}

/// mp-r3-publish K50: one MP 合作者 row (activity/index.wxml:139-149): avatar · nickname, then 主理人 for the
/// organizer or a remove button for a collaborator.
@MainActor struct ActivityCollaboratorRow: View {
    let name: String?
    let avatar: URL?
    let isOwner: Bool
    let onRemove: (() -> Void)?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: CYSpacing.sm) {
            CYAvatarView(url: avatar, name: name ?? "", size: .sm)
                .accessibilityHidden(true)
            if let name, !name.isEmpty {
                Text(verbatim: name).lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
            } else {
                Text("publishModes.collaborator.unnamed").foregroundStyle(.secondary)
            }
            Spacer(minLength: CYSpacing.sm)
            if isOwner {
                Text("publishModes.collaborator.owner").font(.footnote).foregroundStyle(.secondary)
            } else if let onRemove {
                Button(action: onRemove) {
                    Label("publishModes.collaborator.remove", systemImage: "xmark.circle.fill")
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("publishModes.collaborator.removeNamed \(name ?? "")"))
            }
        }
    }
}
