import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// u3 · 12-22 send-to-chat (发给朋友), the sheet (handoff/u3b/send-to-chat.html phone 1).
// Tall sheet: Close in `.cancellationAction`, title 发给朋友, search through `.searchable` (iOS 26: the toolbar's search
// button). Content: the item card, the last eight chats (four in a row, tap to pick / let go, at most nine), the system
// share targets that really work on this phone (`CheinShareTargets`), then the pinned line + send button.
// States: normal, picked one, picked several, searching, no result, sending, part failed, signed out, no chats, offline
// (+ loading and a load error with retry).

enum U3SendToChatCopy {
    static let title = CheinCopy(zh: "发给朋友", en: "Send to friends")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let searchPrompt = CheinCopy(zh: "搜索朋友和群聊", en: "Search friends and groups")
    /// Without a server search only the loaded chats are looked through.
    static let searchRecent = CheinCopy(zh: "搜索最近的聊天", en: "Search recent chats")
    static let findFriends = CheinCopy(zh: "搜索朋友", en: "Find friends")
    static let noChats = CheinCopy(zh: "还没有聊天", en: "No chats yet")
    static let notePrompt = CheinCopy(zh: "加一句话", en: "Add a message")
    static let choose = CheinCopy(zh: "选一个聊天", en: "Pick a chat")
    static let sending = CheinCopy(zh: "正在发送", en: "Sending")
    static let sent = CheinCopy(zh: "已发送", en: "Sent")
    static let retry = CheinCopy(zh: "重试", en: "Retry")
    static let offline = CheinCopy(zh: "网络未连接", en: "You're offline")
    static let loadFailed = CheinCopy(zh: "最近的聊天加载失败", en: "Couldn't load recent chats")
    static let searchFailed = CheinCopy(zh: "没有搜到，稍后再试", en: "Search didn't work. Try again later")
    static let group = CheinCopy(zh: "群聊", en: "Group")
    static let picked = CheinCopy(zh: "已选", en: "Selected")
    static let recent = CheinCopy(zh: "最近的聊天", en: "Recent chats")

    static func sendTo(_ name: String, _ lang: CheinLang) -> String {
        lang == .en ? "Send to \(name)" : "发给\(name)"
    }

    static func sendToMany(_ count: Int, _ lang: CheinLang) -> String {
        lang == .en ? "Send to \(count) chats" : "发给 \(count) 个聊天"
    }

    static func notSent(_ names: [String], _ lang: CheinLang) -> String {
        lang == .en ? "Not sent to \(list(names, lang))" : "没有发给\(list(names, lang))"
    }

    static func unconfirmed(_ names: [String], _ lang: CheinLang) -> String {
        lang == .en ? "Not sure it reached \(list(names, lang))" : "不确定是否发给了\(list(names, lang))"
    }

    private static func list(_ names: [String], _ lang: CheinLang) -> String {
        if names.count > 2 {
            let head = names.prefix(2).joined(separator: lang == .en ? ", " : "、")
            return lang == .en ? "\(head) and \(names.count - 2) more" : "\(head) 等 \(names.count) 个聊天"
        }
        return names.joined(separator: lang == .en ? " and " : "、")
    }
}

enum U3SendToChatMetric {
    /// Drawing: 62 pt pictures, four in a row.
    static let avatar: CGFloat = 62
    static let pickedScale: CGFloat = 0.88
    static let ring: CGFloat = 2
    static let gridGap: CGFloat = 4
    static let gridRowGap: CGFloat = 16
    static let cardRadius: CGFloat = CheinRadius.fieldArea
    static let noteSide: CGFloat = 14
    static let noteHeight: CGFloat = 42
    /// A shared photo at accessibility sizes: it has no text, so it does not grow with it.
    static let photoLargest: CGFloat = 160
}

struct U3SendToChatSheet: View {
    @StateObject private var model: U3SendToChatModel
    @State private var searchShown: Bool
    @FocusState private var noteFocused: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title3) private var cardHeight: CGFloat = 200

    private let onSent: @MainActor () -> Void
    private let onCopied: @MainActor () -> Void

    init(model: @autoclosure @escaping () -> U3SendToChatModel, searchShown: Bool = false,
         onSent: @escaping @MainActor () -> Void, onCopied: @escaping @MainActor () -> Void) {
        _model = StateObject(wrappedValue: model())
        _searchShown = State(initialValue: searchShown)
        self.onSent = onSent
        self.onCopied = onCopied
    }

    var body: some View {
        CheinNavigationRoot {
            content
                .navigationTitle(U3SendToChatCopy.title.text(lang))
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        if #available(iOS 26.0, macOS 26.0, *) {
                            Button(role: .close) { dismiss() }
                        } else {
                            Button { dismiss() } label: {
                                Image(systemName: "xmark")
                                    .font(.chein(.body, weight: .semibold))
                                    .foregroundStyle(CheinColor.textPrimary)
                            }
                            .accessibilityLabel(Text(U3SendToChatCopy.close.text(lang)))
                        }
                    }
                }
                .modifier(U3SendToChatSearchField(enabled: model.peopleShown, query: $model.query, shown: $searchShown,
                                                  prompt: (model.searchesServer ? U3SendToChatCopy.searchPrompt : U3SendToChatCopy.searchRecent).text(lang)))
        }
        .cheinOwnsNavigation()
        .task { await model.start() }
        .task(id: model.query) {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            await model.search()
        }
        .onChange(of: model.finished) { _, done in
            guard done else { return }
            onSent()
            dismiss()
        }
        .cheinHaptic(.selection, trigger: model.pickTicks)
        .cheinHaptic(.warning, trigger: model.problemTicks)
    }

    // MARK: Content

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !searchShown {
                    itemCard
                        .padding(.horizontal, CheinSpace.side)
                        .padding(.top, CheinRadius.s)
                }
                people
                if model.peopleShown, typeSize.isAccessibilitySize {
                    // QA-570: at accessibility sizes the note and a problem line scroll with the page; only the button stays.
                    VStack(alignment: .leading, spacing: 10) {
                        status
                        note
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinSpace.side)
                    .padding(.bottom, CheinRadius.s)
                }
                if !searchShown {
                    CheinShareTargets(title: model.item.title, text: shareText, link: model.item.link) {
                        onCopied()
                        dismiss()
                    }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, CheinRadius.xs)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if model.peopleShown {
                footer
            }
        }
    }

    private var shareText: String {
        model.item.line.isEmpty ? model.item.title : "\(model.item.title) · \(model.item.line)"
    }

    /// QA-570: at accessibility sizes a low card without the tall picture area, so the chats show under it.
    @ViewBuilder private var itemCard: some View {
        if typeSize.isAccessibilitySize, model.item.kind != .photo {
            U3SendToChatCard(item: model.item, minHeight: 0)
        } else {
            U3SendToChatCard(item: model.item, minHeight: typeSize.isAccessibilitySize ? U3SendToChatMetric.photoLargest : cardHeight)
        }
    }

    /// Four in a row; at accessibility sizes one full-width row per chat, so whole names fit.
    private var columns: [GridItem] {
        let count = typeSize.isAccessibilitySize ? 1 : 4
        return Array(repeating: GridItem(.flexible(), spacing: U3SendToChatMetric.gridGap, alignment: .top), count: count)
    }

    @ViewBuilder private var people: some View {
        switch model.phase {
        case .signedOut:
            EmptyView()
        case .loading:
            grid(U3SendToChatPlaceholder.chats, label: U3SendToChatCopy.recent)
                .redacted(reason: .placeholder)
                .allowsHitTesting(false)
        case .failed:
            HStack(spacing: CheinRadius.xs) {
                Text(U3SendToChatCopy.loadFailed.text(lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(U3SendToChatCopy.retry.text(lang)) { Task { await model.retryLoad() } }
                    .buttonStyle(CheinButtonStyle(.text))
                    .frame(minHeight: CheinSpace.hit)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.side)
        case .ready, .noChats:
            if searchShown {
                searchResults
            } else if model.phase == .noChats {
                VStack(spacing: CheinRadius.s) {
                    if !model.gridChats.isEmpty {
                        grid(model.gridChats, label: U3SendToChatCopy.picked)
                    }
                    if model.searchesServer {
                        Button {
                            searchShown = true
                        } label: {
                            Label(U3SendToChatCopy.findFriends.text(lang), systemImage: "magnifyingglass")
                                .font(.chein(.subhead, weight: .semibold))
                        }
                        .buttonStyle(CheinButtonStyle(.secondary, fullWidth: true))
                        .padding(.horizontal, CheinSpace.side)
                    } else {
                        Text(U3SendToChatCopy.noChats.text(lang))
                            .font(.chein(.subhead))
                            .foregroundStyle(CheinColor.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, CheinSpace.side)
            } else {
                grid(model.gridChats, label: U3SendToChatCopy.recent)
            }
        }
    }

    @ViewBuilder private var searchResults: some View {
        if model.searchFailed {
            Text(U3SendToChatCopy.searchFailed.text(lang))
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(CheinSpace.side)
        } else if model.noResult {
            ContentUnavailableView.search(text: model.query.trimmingCharacters(in: .whitespacesAndNewlines))
                .padding(.top, CheinSpace.side)
        } else {
            grid(model.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? model.gridChats : model.results,
                 label: U3SendToChatCopy.recent)
        }
    }

    private func grid(_ chats: [U3SendToChatChat], label: CheinCopy) -> some View {
        LazyVGrid(columns: columns, spacing: U3SendToChatMetric.gridRowGap) {
            ForEach(chats) { chat in
                U3SendToChatPerson(chat: chat, picked: model.picks.contains(chat.id), reduceMotion: reduceMotion, lang: lang) {
                    model.toggle(chat)
                }
                .disabled(model.isSending)
            }
        }
        .padding(.horizontal, CheinRadius.s)
        .padding(.top, CheinSpace.side + 2)
        .padding(.bottom, CheinRadius.xs)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(label.text(lang)))
    }

    // MARK: Footer

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !typeSize.isAccessibilitySize {
                status
                note
            }
            CheinCapsuleButton(sendTitle, isLoading: model.isSending, haptic: .light) { send() }
                .disabled(!model.canSend)
                .accessibilityLabel(Text(model.isSending ? U3SendToChatCopy.sending.text(lang) : sendTitle))
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 10)
        .padding(.bottom, CheinRadius.xs)
        .background(alignment: .top) {
            CheinColor.surface
                .overlay(alignment: .top) { Divider() }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private var note: some View {
        TextField(U3SendToChatCopy.notePrompt.text(lang), text: Binding(get: { model.note }, set: { model.setNote($0) }))
            .font(.chein(.body))
            .foregroundStyle(CheinColor.textPrimary)
            .textFieldStyle(.plain)
            .submitLabel(.send)
            .focused($noteFocused)
            .onSubmit { send() }
            .padding(.horizontal, U3SendToChatMetric.noteSide)
            .frame(minHeight: U3SendToChatMetric.noteHeight)
            .l06FieldTap($noteFocused)
            .cheinFieldBackground(Capsule())
            .disabled(model.isSending)
            .accessibilityLabel(Text(U3SendToChatCopy.notePrompt.text(lang)))
    }

    @ViewBuilder private var status: some View {
        if model.offline {
            Label(U3SendToChatCopy.offline.text(lang), systemImage: "wifi.slash")
                .font(.chein(.subhead))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(minHeight: CheinSpace.hit)
        } else if !model.isSending, !model.problems.isEmpty {
            let names = model.problems.map(\.name)
            HStack(spacing: CheinRadius.xs) {
                Image(systemName: "exclamationmark.circle")
                    .foregroundStyle(CheinColor.textSecondary)
                    .accessibilityHidden(true)
                Text(model.problemsUnconfirmed ? U3SendToChatCopy.unconfirmed(names, lang) : U3SendToChatCopy.notSent(names, lang))
                    .font(.chein(.subhead))
                    .foregroundStyle(CheinColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(U3SendToChatCopy.retry.text(lang)) { Task { await model.retry() } }
                    .buttonStyle(CheinButtonStyle(.text))
                    .frame(minHeight: CheinSpace.hit)
            }
            .accessibilityElement(children: .contain)
        }
    }

    private var sendTitle: String {
        switch model.sendLabel {
        case .choose: return U3SendToChatCopy.choose.text(lang)
        case .one(let name): return U3SendToChatCopy.sendTo(name, lang)
        case .many(let count): return U3SendToChatCopy.sendToMany(count, lang)
        }
    }

    private func send() {
        guard model.canSend else { return }
        Task { await model.send() }
    }
}

// MARK: - Search

/// `.searchable` only for a signed-in player; on iOS 26 it collapses into the toolbar's search button (drawing: the
/// round search button top right).
private struct U3SendToChatSearchField: ViewModifier {
    let enabled: Bool
    @Binding var query: String
    @Binding var shown: Bool
    let prompt: String

    func body(content: Content) -> some View {
        if enabled {
            #if os(iOS)
            if #available(iOS 26.0, *) {
                content
                    .searchable(text: $query, isPresented: $shown, prompt: Text(prompt))
                    .searchToolbarBehavior(.minimize)
            } else {
                content.searchable(text: $query, isPresented: $shown, prompt: Text(prompt))
            }
            #else
            content.searchable(text: $query, isPresented: $shown, prompt: Text(prompt))
            #endif
        } else {
            content
        }
    }
}

// MARK: - Parts

/// The item as a picture card: picture, a dark fade, title and one line (none on a photo).
struct U3SendToChatCard: View {
    let item: U3SendToChatItem
    let minHeight: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Spacer(minLength: 0)
            if item.kind != .photo {
                Text(item.title)
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(Color.white)
                    .fixedSize(horizontal: false, vertical: true)
                if !item.line.isEmpty {
                    Text(item.line)
                        .font(.chein(.footnote))
                        .foregroundStyle(Color.white.opacity(0.82))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.top, 13)
        .padding(.bottom, 13)
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .bottomLeading)
        .background {
            U3SendToChatPictureView(picture: item.picture)
                .overlay {
                    if item.kind != .photo {
                        LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.9)],
                                       startPoint: UnitPoint(x: 0.5, y: 0.25), endPoint: .bottom)
                    }
                }
        }
        .clipShape(CheinRadius.continuous(U3SendToChatMetric.cardRadius))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(item.line.isEmpty ? item.title : "\(item.title), \(item.line)"))
        .accessibilityAddTraits(.isImage)
    }
}

/// One chat in the grid: picture (shrinks a little with a ring and a tick when picked) and name.
struct U3SendToChatPerson: View {
    let chat: U3SendToChatChat
    let picked: Bool
    let reduceMotion: Bool
    let lang: CheinLang
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Picture above the name; at accessibility sizes (QA-570) a row: picture, then the whole name.
    private var layout: AnyLayout {
        typeSize.isAccessibilitySize ? AnyLayout(HStackLayout(spacing: CheinRadius.s)) : AnyLayout(VStackLayout(spacing: 6))
    }

    var body: some View {
        Button(action: action) {
            layout {
                U3SendToChatAvatar(chat: chat, size: U3SendToChatMetric.avatar)
                    .scaleEffect(picked ? U3SendToChatMetric.pickedScale : 1)
                    .overlay {
                        if picked {
                            Circle()
                                .strokeBorder(CheinColor.textPrimary, lineWidth: U3SendToChatMetric.ring)
                                .transition(.opacity)
                        }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if picked {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.chein(.title3))
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(CheinColor.primaryText, CheinColor.primaryFill)
                                .offset(x: 4, y: 2)
                                .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                        }
                    }
                    .animation(reduceMotion ? .easeOut(duration: 0.2) : CheinMotion.pop, value: picked)
                Text(chat.name)
                    .font(.chein(.caption))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .center)
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil, alignment: .leading)
            }
            .frame(maxWidth: .infinity, minHeight: CheinSpace.hit)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(chat.isGroup ? "\(chat.name), \(U3SendToChatCopy.group.text(lang))" : chat.name))
        .accessibilityAddTraits(picked ? .isSelected : [])
    }
}

struct U3SendToChatAvatar: View {
    let chat: U3SendToChatChat
    let size: CGFloat

    var body: some View {
        U3SendToChatPictureView(picture: chat.picture, initial: chat.initial)
            .frame(width: size, height: size)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

/// A bundled or remote picture; a grey fill with a white letter when there is none.
struct U3SendToChatPictureView: View {
    let picture: U3SendToChatPicture?
    var initial: String? = nil

    var body: some View {
        switch picture {
        case .asset(let path):
            CheinPicture(path)
        case .remote(let url):
            CheinAsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                fallback
            }
        case .none:
            fallback
        }
    }

    private var fallback: some View {
        CheinColor.raised
            .overlay {
                if let initial {
                    Text(initial)
                        .font(.chein(.title2, weight: .semibold))
                        // The circle keeps its size, so its letter stops growing before the edge.
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .foregroundStyle(CheinColor.textPrimary)
                }
            }
    }
}

/// Grey circles while the last chats load.
enum U3SendToChatPlaceholder {
    static let chats: [U3SendToChatChat] = (0..<8).map { U3SendToChatChat(id: "placeholder-\($0)", name: "城瘾") }
}
