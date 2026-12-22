import CheinDesign
import CheinRoute
import SwiftUI

// studio2-editor · the 玩法 block. A story never edits a gameplay template (owner, 22 Dec): a chapter picks one of
// the author's own or saved templates, and 创建玩法 opens the games section's own editor.

private func s2c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

/// Set by the 玩法 sheet; `TemplateEditorScreen` calls it only with a template id from the server.
private struct L18TemplateCreatedKey: EnvironmentKey {
    static var defaultValue: ((Studio2GameRef) -> Void)? { nil }
}

extension EnvironmentValues {
    var l18TemplateCreated: ((Studio2GameRef) -> Void)? {
        get { self[L18TemplateCreatedKey.self] }
        set { self[L18TemplateCreatedKey.self] = newValue }
    }
}

enum Studio2EditorGames {
    /// More rows than this and the list gets a search field.
    static let searchThreshold = 8

    /// `2–4 人 · 20 分钟`, each part only when known.
    static func detail(_ game: Studio2GameRef, en: Bool) -> String {
        var parts: [String] = []
        if let players = game.players?.trimmingCharacters(in: .whitespaces), !players.isEmpty {
            parts.append(en ? "\(players) players" : "\(players) 人")
        }
        if let minutes = game.minutes, minutes > 0 {
            parts.append(en ? "\(minutes) min" : "\(minutes) 分钟")
        }
        return parts.joined(separator: " · ")
    }

    /// 草稿 / 审核中 for a template that is not approved yet; nil when it is.
    static func statusWord(_ status: Studio2GameRef.Status, en: Bool) -> String? {
        switch status {
        case .ready: return nil
        case .draft: return en ? "Draft" : "草稿"
        case .review: return en ? "In review" : "审核中"
        }
    }

    /// What the template editor hands back: only a template the server created (a positive id).
    static func created(serverID: Int?, title: String) -> Studio2GameRef? {
        guard let serverID, serverID > 0 else { return nil }
        return Studio2GameRef(templateID: serverID, title: title, status: .review)
    }

    static func filter(_ rows: [Studio2GameRef], query: String) -> [Studio2GameRef] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return rows }
        return rows.filter { $0.title.localizedCaseInsensitiveContains(q) }
    }

    /// 确定 is on only when a template other than the one the block already has is chosen.
    static func canConfirm(chosen: Studio2GameRef?, current: Studio2GameRef?) -> Bool {
        guard let chosen else { return false }
        return chosen.templateID != current?.templateID
    }
}

/// The two lists for the sheet, per account. An account change drops both lists and any running request.
@MainActor
final class Studio2EditorGameList: ObservableObject {
    @Published private(set) var mine: CheinLoad<[Studio2GameRef]> = .loading
    @Published private(set) var saved: CheinLoad<[Studio2GameRef]> = .loading
    @Published private(set) var signedOut = false
    private(set) var account: String?
    private var task: Task<Void, Never>?

    /// `source` nil = the failed state (never sample rows); `sample` is for previews and CheinHost only.
    func load(account: String?, source: Studio2TemplatesData?, sample: [Studio2GameRef]? = nil) {
        if account != self.account {
            task?.cancel()
            task = nil
            mine = .loading
            saved = .loading
            self.account = account
        }
        guard let account else {
            signedOut = true
            return
        }
        signedOut = false
        task?.cancel()
        guard let source else {
            if let sample {
                mine = .loaded(sample)
                saved = .empty
            } else {
                mine = .failed(message: "")
                saved = .failed(message: "")
            }
            return
        }
        mine = .loading
        saved = .loading
        task = Task { [weak self] in
            let mine = await source.studio2Templates(.mine)
            guard !Task.isCancelled, let self, self.account == account else { return }
            self.mine = mine
            let saved = await source.studio2Templates(.saved)
            guard !Task.isCancelled, self.account == account else { return }
            self.saved = saved
        }
    }

    var failed: Bool {
        if case .failed = mine { return true }
        if case .failed = saved { return true }
        return false
    }

    var loading: Bool {
        if case .loading = mine { return true }
        if case .loading = saved { return true }
        return false
    }

    static func rows(_ load: CheinLoad<[Studio2GameRef]>) -> [Studio2GameRef] {
        if case .loaded(let rows) = load { return rows }
        return []
    }
}

/// The sheet the 玩法 block opens: which template, and with which block (nil = a new block at `caret`).
struct Studio2EditorGamePick: Identifiable, Equatable {
    let id = UUID()
    var replacing: Int?
    var current: Studio2GameRef?
    var caret: Studio2EditorCaret?
}

#if canImport(UIKit)
import UIKit

/// The card in the chapter: picture, name, 人数 · 时长 and the status word. Tap = the sheet again.
struct Studio2EditorGameCard: View {
    var game: Studio2GameRef
    var action: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Button(action: action) {
            Studio2EditorGameRow(game: game, chosen: false)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
        .padding(.bottom, 14)
        .accessibilityHint(s2c("轻点更换玩法", "Tap to change the gameplay").text(lang))
    }
}

struct Studio2EditorGameRow: View {
    var game: Studio2GameRef
    var chosen: Bool
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 64

    var body: some View {
        HStack(spacing: 12) {
            AsyncImage(url: game.cover.flatMap(URL.init(string:))) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Image(systemName: "gamecontroller").font(.chein(.title3)).foregroundStyle(.secondary)
            }
            .frame(width: side, height: side)
            .background(Color(uiColor: .tertiarySystemFill))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(game.title).font(.chein(.body, weight: .semibold)).foregroundStyle(.primary)
                let detail = Studio2EditorGames.detail(game, en: lang == .en)
                if !detail.isEmpty {
                    Text(detail).font(.chein(.footnote)).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            if let word = Studio2EditorGames.statusWord(game.status, en: lang == .en) {
                Text(word).font(.chein(.footnote, weight: .semibold)).foregroundStyle(.secondary)
            }
            if chosen {
                Image(systemName: "checkmark").font(.chein(.body, weight: .semibold)).foregroundStyle(.primary)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// 玩法模板: 我的模板 (with 创建玩法 first) and 收藏. 取消 leading, 确定 trailing and off until a new choice.
struct Studio2EditorGamePicker: View {
    var pick: Studio2EditorGamePick
    @ObservedObject var list: Studio2EditorGameList
    var onRetry: () -> Void
    var onSignIn: () -> Void
    var onDone: (Studio2GameRef) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var chosen: Studio2GameRef?
    @State private var query = ""
    @State private var pushed: L18Route?

    var body: some View {
        CheinNavigationRoot {
            content
                .navigationTitle(s2c("玩法模板", "Gameplay templates").text(lang))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(s2c("取消", "Cancel").text(lang), role: .cancel) { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(s2c("确定", "Done").text(lang)) {
                            if let chosen { onDone(chosen) }
                            dismiss()
                        }
                        .disabled(!Studio2EditorGames.canConfirm(chosen: chosen, current: pick.current))
                    }
                }
                .l18Push($pushed)
                .cheinPageColorScheme(.light)
        }
        .cheinOwnsNavigation()
        // 创建玩法: the games section's editor hands back a template the server created.
        .environment(\.l18TemplateCreated, { created in
            pushed = nil
            onDone(created)
            dismiss()
        })
        .presentationDetents([.large])
        .tint(.primary)
        .environment(\.colorScheme, .light)
        .preferredColorScheme(.light)
        .onAppear { chosen = pick.current }
    }

    @ViewBuilder private var content: some View {
        if list.signedOut {
            ContentUnavailableView {
                Label(s2c("未登录", "Not signed in").text(lang), systemImage: "person.crop.circle")
            } actions: {
                Button(s2c("登录", "Sign in").text(lang), action: onSignIn).buttonStyle(.cheinPrimary)
            }
        } else if list.failed {
            ContentUnavailableView {
                Label(s2c("模板加载失败", "Couldn’t load templates").text(lang), systemImage: "exclamationmark.triangle")
            } actions: {
                Button(s2c("重试", "Try again").text(lang), action: onRetry).buttonStyle(.cheinPrimary)
            }
        } else {
            let mine = Studio2EditorGameList.rows(list.mine)
            let saved = Studio2EditorGameList.rows(list.saved)
            let searching = mine.count + saved.count > Studio2EditorGames.searchThreshold
            let lists = List {
                Section(s2c("我的模板", "My templates").text(lang)) {
                    Button { pushed = L18Route("template-editor") } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "plus")
                            Text(s2c("创建玩法", "Create gameplay").text(lang))
                            Spacer()
                            Image(systemName: "chevron.forward").font(.chein(.footnote, weight: .semibold)).foregroundStyle(.tertiary)
                                .accessibilityHidden(true)
                        }
                        .font(.chein(.body, weight: .semibold))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    rows(list.mine, Studio2EditorGames.filter(mine, query: query))
                }
                Section(s2c("收藏", "Saved").text(lang)) {
                    rows(list.saved, Studio2EditorGames.filter(saved, query: query))
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color(uiColor: .systemGroupedBackground))
            if searching {
                lists.searchable(text: $query, prompt: s2c("搜索模板", "Search templates").text(lang))
            } else {
                lists
            }
        }
    }

    @ViewBuilder private func rows(_ load: CheinLoad<[Studio2GameRef]>, _ shown: [Studio2GameRef]) -> some View {
        if case .loading = load {
            ForEach(0..<3, id: \.self) { _ in
                Studio2EditorGameRow(game: Studio2GameRef(templateID: 0, title: "模板名称占位", players: "2–4", minutes: 20), chosen: false)
                    .redacted(reason: .placeholder)
                    .accessibilityHidden(true)
            }
        } else {
            ForEach(shown, id: \.templateID) { game in
                Button { chosen = game } label: {
                    Studio2EditorGameRow(game: game, chosen: chosen?.templateID == game.templateID)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#if DEBUG
/// Previews and CheinHost only, never shown with a live source.
enum Studio2EditorGameSample {
    static let rows: [Studio2GameRef] = [
        Studio2GameRef(templateID: 101, title: "钟声几下", players: "1–4", minutes: 10),
        Studio2GameRef(templateID: 102, title: "窗边的票根", players: "2–4", minutes: 20, status: .review),
        Studio2GameRef(templateID: 103, title: "数桥灯", minutes: 15, status: .draft),
    ]
}
#endif
#endif
