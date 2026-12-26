import CheinDesign
import CheinRoute
import SwiftUI

// The tools of a real play (proto/pages/gameplay/play-session.js, sheet `tools`): one round button in the top bar of
// L19LivePlay opens a sheet with the tools the adapter returns for this run (`L19GamesData.l19Tools`). A row pushes the
// tool's own page (`l19ToolPage`) in the sheet's stack. No tools, no button; this file knows no tool's content.

/// The stable name of a tool. The adapter decides which exist for a run and in which order they stand.
public enum L19LiveToolID: String, Hashable, Sendable, CaseIterable {
    /// 暂停这一局 / 继续这一局.
    case run
    /// 旅程手记: the run's stops and their stories.
    case journal
    /// 入场码 of the registration the play was opened from; the sheet draws it only while the link named one.
    case entryCode
    case team
    case lead
    case trail
    /// 树册 of a Christmas hunt.
    case treeBook
    /// 人物表 of a play with a cast.
    case cast
    case clues
    /// 伏笔: the hidden threads of the story this run has laid so far.
    case thoughts
    /// 案件册, only for a run whose casebook holds something.
    case casebook
    /// 各站奖励: what each stop of this run gave the player.
    case journeyRewards
    case backpack
    /// The run's tasks, their rewards and choices: the backpack page at its 任务 tab.
    case storyTasks
    case teamBackpack
    /// 物资交换 with another team.
    case trade
    /// 共同方案 of the teams in one world.
    case plans
    /// 我的角色卡: the attributes this route gives the player.
    case character
    /// 新生活总结: the player's saved tags of this route. `L19FinishRecordView` draws its row in place.
    case lifeTags
    case record
    /// 本局计分 of a scored orienteering run.
    case score
    case leaderboard
    /// 联系主办 / 联系商家.
    case contact
    /// 圣诞卡 of a finished Christmas hunt: `L19FinishRecordView` draws its page in place.
    case xmasCard
    /// 到点提醒: a switch in the list, no page.
    case reminder

    /// The design's first group holds the run itself, the second one what the run gave the player.
    var leads: Bool { [.run, .journal, .entryCode].contains(self) }
}

/// One row of the tools sheet.
public struct L19LiveTool: Identifiable, Hashable, Sendable {
    public let id: L19LiveToolID
    public let title: CheinCopy
    /// The second line; nil draws none.
    public let subtitle: CheinCopy?
    /// SF Symbol.
    public let symbol: String
    /// Set for a switch (`L19GamesData.l19SetTool`); nil for a row that pushes its page.
    public let isOn: Bool?

    public init(id: L19LiveToolID, title: CheinCopy, subtitle: CheinCopy? = nil, symbol: String, isOn: Bool? = nil) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.isOn = isOn
    }
}

private struct L19OpenStopKey: EnvironmentKey {
    static let defaultValue: ((Int) -> Void)? = nil
}

extension EnvironmentValues {
    /// Set on a tool's page: closes the tools sheet, then opens that stop on the live page. Nil outside the sheet.
    public var l19OpenStop: ((Int) -> Void)? {
        get { self[L19OpenStopKey.self] }
        set { self[L19OpenStopKey.self] = newValue }
    }
}

enum L19LiveToolsCopy {
    static let title = CheinCopy(zh: "游玩工具", en: "Tools")
    static let none = CheinCopy(zh: "暂时没有可用的工具", en: "No tools available right now")
}

@MainActor
enum L19LiveTools {
    /// The run's tools now. Read inside a view's body, so a tool that appears or goes while the page is up redraws it.
    /// 入场码 is the code of one registration, so it goes when the play was opened without one.
    static func tools(_ scope: L19PlayScope?, registration: Int?) -> [L19LiveTool] {
        guard let scope else { return [] }
        return CheinData.resolve(L19GamesData.self)?.l19Tools(scope: scope).filter { $0.id != .entryCode || registration != nil } ?? []
    }

    static func page(_ scope: L19PlayScope, _ tool: L19LiveToolID) -> AnyView? {
        CheinData.resolve(L19GamesData.self)?.l19ToolPage(scope: scope, tool: tool)
    }

    static func set(_ scope: L19PlayScope, _ tool: L19LiveToolID, on: Bool) {
        CheinData.resolve(L19GamesData.self)?.l19SetTool(scope: scope, tool: tool, on: on)
    }
}

extension L19Session {
    /// The play this page holds open. It stays through a recovery card or a read that keeps the page, and goes when the
    /// run is over, the read fails or the account changes: from then on no tool could stop what the run keeps going.
    var heldRun: L19PlayScope? {
        guard pageID == "play-session", let read = livePlay, read.availability == .active,
              L19PlayScope.from(params: routeParams) == read.scope else { return nil }
        return read.scope
    }
}

/// Behind the whole play page, not on the run's list or in the tools sheet: what the adapter keeps going for the open
/// run (`L19GamesData.l19RunHost`) lives exactly as long as this page holds that run.
struct L19LiveRunHost: View {
    @EnvironmentObject private var model: L19Session

    var body: some View {
        if let scope = model.heldRun, let host = CheinData.resolve(L19GamesData.self)?.l19RunHost(scope: scope) {
            host
                .id(scope)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// play-session.js `data-sheet="tools"`: the round ⋯ button. In the system bar the bar draws the circle.
struct L19LiveToolsButton: View {
    var inBar = false
    let open: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: open) {
            Label(L19LiveToolsCopy.title.text(lang), systemImage: "ellipsis")
                .labelStyle(.iconOnly)
                .font(.chein(.body, weight: .semibold))
                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .tint(CheinColor.textPrimary)
        .background { if !inBar { Circle().fill(.ultraThinMaterial) } }
        .accessibilityIdentifier("play.live.tools")
    }
}

/// The tools sheet on the page that owns the button. Closing it (✕, a swipe, or a tool that
/// opens a stop) calls `closed` once it is gone, with that stop: two sheets are never up at the same time.
struct L19LiveToolsPresentation: ViewModifier {
    @Binding var isPresented: Bool
    let scope: L19PlayScope
    let title: String
    let closed: (_ stop: Int?) -> Void
    @EnvironmentObject private var model: L19Session
    @State private var nextStop: Int?

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented, onDismiss: gone) {
            L19LiveToolsSheet(scope: scope, title: title) { isPresented = false }
                .environmentObject(model)
                .environment(\.l19OpenStop, { stop in
                    nextStop = stop
                    isPresented = false
                })
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationBackground { CheinPresentationSurface() }
        }
        .modifier(L19TeamNotices(covered: isPresented))
    }

    private func gone() {
        let stop = nextStop
        nextStop = nil
        closed(stop)
    }
}

/// The list, in its own stack: a row pushes its page, the system back returns here, ✕ leads (NATIVE-RULES R3).
struct L19LiveToolsSheet: View {
    let scope: L19PlayScope
    /// The play's name (the design's sheet title).
    let title: String
    let close: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.l19PlayRegistration) private var registration

    var body: some View {
        let tools = L19LiveTools.tools(scope, registration: registration)
        CheinNavigationRoot {
            List {
                group(tools.filter { $0.id.leads })
                group(tools.filter { !$0.id.leads && $0.isOn == nil })
                // The design's last group: the switches.
                group(tools.filter { $0.isOn != nil })
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .overlay {
                if tools.isEmpty {
                    ContentUnavailableView(L19LiveToolsCopy.none.text(lang), systemImage: "ellipsis.circle")
                }
            }
            .navigationTitle(title.isEmpty ? L19LiveToolsCopy.title.text(lang) : title)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { closeButton }
            }
            .navigationDestination(for: L19LiveToolID.self) { tool in
                L19LiveToolPage(scope: scope, tool: tool, title: tools.first { $0.id == tool }?.title)
                    .environment(\.cheinPushedPage, true)
            }
            .accessibilityIdentifier("play.live.tools.sheet")
        }
        .cheinOwnsNavigation()
    }

    @ViewBuilder
    private func group(_ tools: [L19LiveTool]) -> some View {
        if !tools.isEmpty {
            Section {
                ForEach(tools) { tool in
                    Group {
                        if let isOn = tool.isOn {
                            Toggle(isOn: Binding(get: { isOn }, set: { L19LiveTools.set(scope, tool.id, on: $0) })) {
                                L19LiveToolRow(tool: tool)
                            }
                            .toggleStyle(.chein)
                        } else {
                            NavigationLink(value: tool.id) { L19LiveToolRow(tool: tool) }
                        }
                    }
                    .accessibilityIdentifier("play.live.tool.\(tool.id.rawValue)")
                }
            }
            .listRowBackground(CheinColor.raised)
        }
    }

    @ViewBuilder private var closeButton: some View {
        Group {
            if #available(iOS 26.0, macOS 26.0, *) {
                Button(role: .close, action: close)
            } else {
                Button(L19LiveCopy.close.text(lang), action: close)
            }
        }
        .tint(CheinColor.textPrimary)
    }
}

/// `ui.group` cell: icon, title and one quiet line; the chevron is the system's.
struct L19LiveToolRow: View {
    let tool: L19LiveTool
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                L19Text(text: tool.title.text(lang), style: .body, weight: .semibold)
                if let subtitle = tool.subtitle?.text(lang), !subtitle.isEmpty {
                    L19Text(text: subtitle, style: .footnote, color: CheinColor.textSecondary)
                }
            }
        } icon: {
            Image(systemName: tool.symbol)
                .foregroundStyle(CheinColor.textPrimary)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// One tool's page. The adapter has no page while the run itself cannot be opened: 加载失败, and 重新加载 reads the play again.
struct L19LiveToolPage: View {
    let scope: L19PlayScope
    let tool: L19LiveToolID
    /// The row's title, over the failure only: a tool's own page names itself.
    let title: CheinCopy?
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang
    @State private var tries = 0
    @State private var reading = false

    var body: some View {
        Group {
            if let page = L19LiveTools.page(scope, tool) {
                page
            } else {
                ContentUnavailableView {
                    Label(L19LiveCopy.errorTitle.text(lang), systemImage: "exclamationmark.triangle")
                } actions: {
                    CheinButton(L19Copy.reload.text(lang), kind: .secondary, enabled: !reading, haptic: .light, identifier: "play.live.tool.reload") { reload() }
                }
                .navigationTitle(title?.text(lang) ?? "")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
            }
        }
        .id(tries)
    }

    private func reload() {
        guard !reading else { return }
        reading = true
        Task {
            await model.loadLivePlay(keepsPage: true)
            reading = false
            tries += 1
        }
    }
}
