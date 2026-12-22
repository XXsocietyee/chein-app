import CheinDesign
import CheinRoute
import SwiftUI

// studio2-editor · the 玩法 block. A story never edits a gameplay template (owner, 22 Dec): a chapter picks one of
// the author's own templates (我的模板), and 创建玩法 opens the games section's own editor.

private func s2c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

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

    /// What `template-editor` hands back (`L18CreatedTemplate`, shared with the template-editor and publish-topic
    /// branches) as the chapter's reference: a draft (草稿), players and minutes unknown until the list is read again.
    /// Nil without a server id.
    static func reference(_ created: L18CreatedTemplate) -> Studio2GameRef? {
        guard created.id > 0 else { return nil }
        return Studio2GameRef(templateID: created.id, title: created.title, cover: created.cover, status: .draft)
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

/// 我的模板 for the sheet, per account. An account change drops the list and any running request.
@MainActor
final class Studio2EditorGameList: ObservableObject {
    @Published private(set) var mine: CheinLoad<[Studio2GameRef]> = .loading
    @Published private(set) var signedOut = false
    private(set) var account: String?
    private var task: Task<Void, Never>?

    /// `source` nil = the failed state (never sample rows); `sample` is for previews and CheinHost only.
    func load(account: String?, source: Studio2TemplatesData?, sample: [Studio2GameRef]? = nil) {
        if account != self.account {
            task?.cancel()
            task = nil
            mine = .loading
            self.account = account
        }
        guard let account else {
            signedOut = true
            return
        }
        signedOut = false
        task?.cancel()
        guard let source else {
            mine = sample.map { CheinLoad.loaded($0) } ?? .failed(message: "")
            return
        }
        mine = .loading
        task = Task { [weak self] in
            let mine = await source.studio2Templates()
            guard !Task.isCancelled, let self, self.account == account else { return }
            self.mine = mine
        }
    }

    var failed: Bool {
        if case .failed = mine { return true }
        return false
    }

    var loading: Bool {
        if case .loading = mine { return true }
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
    @Environment(\.cheinPalette) private var palette

    var body: some View {
        Button(action: action) {
            // proto `.bk`: the grey block on the white paper, 12 / 14 pt inside, 4 / 14 pt margin.
            Studio2EditorGameRow(game: game, chosen: false)
                .padding(.horizontal, CheinSpace.bannerInset)
                .padding(.vertical, CheinFormMetrics.fieldGap)
                .background(palette.ground, in: CheinRadius.continuous(CheinRadius.m))
                .contentShape(CheinRadius.continuous(CheinRadius.m))
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
        .padding(.bottom, CheinSpace.bannerInset)
        .accessibilityHint(s2c("轻点更换玩法", "Tap to change the gameplay").text(lang))
    }
}

struct Studio2EditorGameRow: View {
    var game: Studio2GameRef
    var chosen: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 64

    var body: some View {
        HStack(spacing: CheinFormMetrics.fieldGap) {
            AsyncImage(url: game.cover.flatMap(URL.init(string:))) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Image(systemName: "gamecontroller").font(.chein(.title3)).foregroundStyle(palette.textSecondary)
            }
            .frame(width: side, height: side)
            .background(palette.systemFill)
            .clipShape(CheinRadius.continuous(CheinRadius.s))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(game.title).font(.chein(.body, weight: .semibold)).foregroundStyle(palette.textPrimary)
                let detail = Studio2EditorGames.detail(game, en: lang == .en)
                if !detail.isEmpty {
                    Text(detail).font(.chein(.footnote)).foregroundStyle(palette.textSecondary)
                }
            }
            Spacer(minLength: CheinRadius.xs)
            if let word = Studio2EditorGames.statusWord(game.status, en: lang == .en) {
                Text(word).font(.chein(.footnote, weight: .semibold)).foregroundStyle(palette.textSecondary)
            }
            if chosen {
                Image(systemName: "checkmark").font(.chein(.body, weight: .semibold)).foregroundStyle(palette.textPrimary)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }
}

/// 玩法模板: one list, 我的模板, with 创建玩法 first. 取消 leading, 确定 trailing and off until a new choice.
struct Studio2EditorGamePicker: View {
    var pick: Studio2EditorGamePick
    @ObservedObject var list: Studio2EditorGameList
    var onRetry: () -> Void
    var onSignIn: () -> Void
    var onDone: (Studio2GameRef) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @State private var chosen: Studio2GameRef?
    @State private var query = ""
    @State private var pushed: L18Route?

    var body: some View {
        CheinNavigationRoot {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(palette.ground.ignoresSafeArea())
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
            // The new template goes into the chapter checked (草稿), and the sheet closes.
            guard let game = Studio2EditorGames.reference(created) else { return }
            pushed = nil
            onDone(game)
            dismiss()
        })
        .presentationDetents([.large])
        .studio2Sheet()
        .cheinMerchantSide()
        .onAppear { chosen = pick.current }
    }

    @ViewBuilder private var content: some View {
        if list.signedOut {
            L18Cuv(
                icon: "person.crop.circle",
                title: s2c("未登录", "Not signed in"),
                button: s2c("登录", "Sign in"),
                action: onSignIn
            )
        } else if list.failed {
            L18Cuv(
                icon: "exclamationmark.triangle",
                title: s2c("模板加载失败", "Couldn’t load templates"),
                button: s2c("重试", "Try again"),
                action: onRetry
            )
        } else {
            let mine = Studio2EditorGameList.rows(list.mine)
            let searching = mine.count > Studio2EditorGames.searchThreshold
            let lists = ScrollView {
                VStack(alignment: .leading, spacing: CheinRadius.xs) {
                    CheinFormGroupTitle(s2c("我的模板", "My templates").text(lang))
                    Studio2Card {
                        Button { pushed = L18Route("template-editor", params: ["from": "story"]) } label: {
                            HStack(spacing: CheinFormMetrics.fieldGap) {
                                Image(systemName: "plus")
                                Text(s2c("创建玩法", "Create gameplay").text(lang))
                                Spacer()
                                Image(systemName: "chevron.forward").font(.chein(.footnote, weight: .semibold))
                                    .foregroundStyle(palette.textTertiary)
                                    .accessibilityHidden(true)
                            }
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .padding(.horizontal, CheinSpace.side)
                            .frame(minHeight: CheinFormMetrics.rowHeight)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(Studio2RowPress())
                        rows(list.mine, Studio2EditorGames.filter(mine, query: query))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinSpace.titleToContent)
                .padding(.bottom, CheinSpace.sectionTop)
            }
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
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.vertical, CheinFormMetrics.fieldGap)
                    .overlay(alignment: .top) { Studio2Hairline() }
                    .redacted(reason: .placeholder)
                    .accessibilityHidden(true)
            }
        } else {
            ForEach(shown, id: \.templateID) { game in
                Button { chosen = game } label: {
                    Studio2EditorGameRow(game: game, chosen: chosen?.templateID == game.templateID)
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.vertical, CheinFormMetrics.fieldGap)
                        .contentShape(Rectangle())
                }
                .buttonStyle(Studio2RowPress())
                .overlay(alignment: .top) { Studio2Hairline() }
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
