#if canImport(UIKit)
import CheinDesign
import CheinRoute
import SwiftUI
import UIKit

// studio2-games · 给章节加一个游戏. A tall sheet over the story editor: search, the black stage (the game on it can be
// played at once), then six groups of icons. 加入 pushes the write page. The finished game goes back through `onFinish`.
// Spec: handoff/ui2-1222/r2-phones.html #gp (phone 1 pick, phone 2 write); HTML: proto/pages/studio2/zz-studio2-games.js.

func s2g(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

public struct Studio2GamesScreen: View {
    @StateObject private var model: Studio2GamesModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinLocalBack) private var localBack
    private let onFinish: (Studio2GamesPick) -> Void
    @State private var confirmClose = false

    /// `state`: a review state (normal, group, search, none, write, dup, nook, few, try, solved, loading, error).
    public init(state: String = "normal", onFinish: @escaping (Studio2GamesPick) -> Void = { _ in }) {
        _model = StateObject(wrappedValue: Studio2GamesModel(state: state))
        self.onFinish = onFinish
    }

    public var body: some View {
        CheinNavigationRoot {
            Studio2GamesPickPage(close: requestClose)
                .navigationDestination(item: $model.writing) { route in
                    Studio2GamesWritePage(gameID: route.id, done: finish)
                }
        }
        .cheinOwnsNavigation()
        .environmentObject(model)
        // Typed content is never dropped silently: no swipe-down while there is some, and Close asks first.
        .interactiveDismissDisabled(model.hasChanges)
        .confirmationDialog(
            s2g("放弃写的内容？", "Discard what you wrote?").text(lang),
            isPresented: $confirmClose,
            titleVisibility: .visible
        ) {
            Button(s2g("放弃", "Discard").text(lang), role: .destructive) { close() }
            Button(s2g("继续写", "Keep writing").text(lang), role: .cancel) {}
        }
        .task {
            model.lang = lang
            await model.load()
        }
        // Author pages are light: grey ground, white cards, black primary.
        .tint(.primary)
        .environment(\.colorScheme, .light)
        .cheinPageColorScheme(.light)
        .cheinRoleBoundary(fixed: .light)
        .preferredColorScheme(.light)
    }

    private func requestClose() {
        if model.hasChanges { confirmClose = true } else { close() }
    }

    private func close() {
        if let localBack { localBack() } else { dismiss() }
    }

    private func finish(_ pick: Studio2GamesPick) {
        onFinish(pick)
        close()
    }
}

struct Studio2GamesPickPage: View {
    @EnvironmentObject private var model: Studio2GamesModel
    @Environment(\.cheinLang) private var lang
    var close: () -> Void
    @ScaledMetric(relativeTo: .title2) private var tile: CGFloat = 60
    @ScaledMetric(relativeTo: .body) private var stageHeight: CGFloat = 196

    var body: some View {
        Group {
            switch model.phase {
            case .loading: skeleton
            case .failed: failed
            case .ready: list
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle(s2g("加一个游戏", "Add a game").text(lang))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(
            text: $model.query,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: Text(s2g("搜游戏，比如「排」", "Search games").text(lang))
        )
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if #available(iOS 26.0, *) {
                    Button(role: .close) { close() }
                } else {
                    Button(s2g("关闭", "Close").text(lang)) { close() }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: model.selected)
    }

    // MARK: ready

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    stage
                    let groups = model.visibleGroups
                    if groups.isEmpty {
                        ContentUnavailableView(s2g("没有这个游戏", "No such game").text(lang), systemImage: "magnifyingglass")
                            .padding(.top, 40)
                    } else {
                        ForEach(groups) { group in
                            Text(group.title.text(lang))
                                .font(.chein(.subhead, weight: .bold))
                                .accessibilityAddTraits(.isHeader)
                                .padding(.horizontal, 4)
                                .padding(.top, 20)
                                .padding(.bottom, 9)
                                .id(group.id)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: tile + 14), spacing: 8, alignment: .top)], spacing: 12) {
                                ForEach(group.games) { game in tileButton(game) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.immediately)
            .onAppear {
                guard let target = model.scrollTarget else { return }
                model.scrollTarget = nil
                DispatchQueue.main.async { proxy.scrollTo(target, anchor: .top) }
            }
        }
    }

    private var stage: some View {
        let game = model.stageGame
        return VStack(spacing: 0) {
            Studio2GamesStage(game: game)
                .id(game.id) // a fresh game each time the icon changes
                .frame(maxWidth: .infinity)
                .frame(height: stageHeight)
            HStack(alignment: .center, spacing: 12) {
                Text(game.name.text(lang))
                    .font(.chein(.title2, weight: .bold))
                    .foregroundStyle(.white)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button(s2g("加入", "Add").text(lang)) { model.add() }
                    .font(.chein(.subhead, weight: .semibold))
                    .buttonStyle(.borderedProminent) // default-ok: white on the dark stage
                    .buttonBorderShape(.capsule)
                    .tint(.white)
                    .foregroundStyle(.black)
                    .controlSize(.large)
            }
            .padding(.leading, 18)
            .padding(.trailing, 12)
            .padding(.bottom, 12)
        }
        .background(Color.black, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .environment(\.colorScheme, .dark)
        .padding(.top, 12)
        .accessibilityElement(children: .contain)
    }

    private func tileButton(_ game: Studio2GamesGame) -> some View {
        let on = game.id == model.selected
        return Button { model.pick(game.id) } label: {
            VStack(spacing: 6) {
                Image(systemName: game.symbol)
                    .font(.chein(.title2))
                    .frame(width: tile, height: tile)
                    .foregroundStyle(on ? Color(uiColor: .systemBackground) : Color.primary)
                    .background(on ? Color.primary : Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                Text(game.name.text(lang))
                    .font(.chein(.caption, weight: on ? .bold : .regular))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(game.name.text(lang))
        .accessibilityHint(game.hint.text(lang))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: loading · error

    private var skeleton: some View {
        VStack(alignment: .leading, spacing: 20) {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color(uiColor: .tertiarySystemFill))
                .frame(height: stageHeight + 62)
            Text("随机与计时").font(.chein(.subhead, weight: .bold))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: tile + 14), spacing: 8)], spacing: 12) {
                ForEach(0..<12, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(uiColor: .secondarySystemGroupedBackground))
                        .frame(width: tile, height: tile)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .redacted(reason: .placeholder)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(s2g("加载中", "Loading").text(lang))
    }

    private var failed: some View {
        ContentUnavailableView {
            Label(s2g("游戏列表打不开", "Can’t open the games").text(lang), systemImage: "exclamationmark.triangle")
        } description: {
            Text(s2g("章节没有改动", "The chapter is unchanged").text(lang))
        } actions: {
            Button(s2g("重试", "Try again").text(lang)) { Task { await model.retry() } }
                .buttonStyle(.cheinPrimary)
        }
    }
}
#endif
