import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// Sheets of channel-info. Each is a system sheet with its own NavigationStack, a title naming its task and Close in
// the cancellation position. One at a time: the page closes a sheet before it pushes or opens anything else.

// MARK: - 成员

struct U3ChannelInfoMembersSheet: View {
    @ObservedObject var store: U3ChannelInfoStore
    let role: U3ChannelInfoRole
    let onProfile: (String) -> Void
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var query = ""
    @State private var removing: U3ChannelInfoPerson?
    @State private var changed = 0

    private var rows: [U3ChannelInfoPerson] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return store.people }
        return store.people.filter { $0.name.zh.localizedCaseInsensitiveContains(q) || $0.name.en.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        CheinNavigationRoot {
            List {
                ForEach(rows) { person in
                    row(person)
                        .listRowBackground(CheinColor.sheet)
                        .listRowSeparatorTint(CheinColor.separator)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(CheinColor.sheet)
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView {
                        Label(CheinCopy(zh: "没有找到这个人", en: "No one by that name").text(lang), systemImage: "magnifyingglass")
                    }
                }
            }
            .searchable(text: $query,
                        prompt: Text(CheinCopy(zh: "搜索成员", en: "Search members").text(lang)))
            .navigationTitle(CheinCopy(zh: "成员 · \(store.count)", en: "Members · \(store.count)").text(lang))
            .l06TitleMode(large: false)
            .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang), action: onClose)
            .alert(removeTitle.text(lang), isPresented: removingShown) {
                Button(CheinCopy(zh: "移出", en: "Remove").text(lang), role: .destructive) {
                    if let person = removing {
                        withAnimation(CheinMotion.pop) { store.remove(person.id) }
                        changed += 1
                    }
                    removing = nil
                }
                Button(CheinCopy(zh: "取消", en: "Cancel").text(lang), role: .cancel) { removing = nil }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .cheinOwnsNavigation()
        .sensoryFeedback(.impact(weight: .medium), trigger: changed)
    }

    private func canManage(_ person: U3ChannelInfoPerson) -> Bool {
        guard role != .member, person.id != L06People.me, person.id != store.ownerID else { return false }
        // An admin manages members; only the owner manages other admins.
        return role == .owner || !store.admins.contains(person.id)
    }

    @ViewBuilder
    private func row(_ person: U3ChannelInfoPerson) -> some View {
        HStack(spacing: CheinRadius.s) {
            Button { onProfile(person.id) } label: {
                HStack(spacing: CheinRadius.s) {
                    U3ChannelInfoFace(person: person, size: U3ChannelInfoMetric.rowFace)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(person.id == L06People.me ? "\(person.name.text(lang))（\(CheinCopy(zh: "我", en: "me").text(lang))）" : person.name.text(lang))
                            .font(.chein(.body, weight: .medium))
                            .foregroundStyle(CheinColor.textPrimary)
                        if let tag = store.tag(person.id) {
                            Text(tag.text(lang))
                                .font(.chein(.footnote))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if canManage(person) {
                // The visible twin of the long-press menu.
                Menu {
                    manageItems(person)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.chein(.body))
                        .foregroundStyle(CheinColor.textSecondary)
                        .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel(Text(CheinCopy(zh: "管理 \(person.name.zh)", en: "Manage \(person.name.en)").text(lang)))
            }
        }
        .contextMenu {
            if canManage(person) { manageItems(person) }
        }
    }

    @ViewBuilder
    private func manageItems(_ person: U3ChannelInfoPerson) -> some View {
        if store.admins.contains(person.id) {
            Button(CheinCopy(zh: "取消管理员", en: "Remove as admin").text(lang), systemImage: "person.badge.minus") {
                store.setAdmin(person.id, false)
                changed += 1
            }
        } else {
            Button(CheinCopy(zh: "设为管理员", en: "Make admin").text(lang), systemImage: "person.badge.shield.checkmark") {
                store.setAdmin(person.id, true)
                changed += 1
            }
        }
        Button(CheinCopy(zh: "移出", en: "Remove").text(lang), systemImage: "person.fill.xmark", role: .destructive) {
            removing = person
        }
    }

    private var removingShown: Binding<Bool> {
        Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })
    }

    private var removeTitle: CheinCopy {
        let name = removing?.name ?? CheinCopy(zh: "", en: "")
        return CheinCopy(zh: "把 \(name.zh) 移出群？", en: "Remove \(name.en) from the group?")
    }
}

// MARK: - 搜索

struct U3ChannelInfoSearchSheet: View {
    @ObservedObject var store: U3ChannelInfoStore
    let onPick: (String) -> Void
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @State private var query = ""
    @State private var scope: U3ChannelInfoHit.Kind = .all

    private func scopeTitle(_ kind: U3ChannelInfoHit.Kind) -> CheinCopy {
        switch kind {
        case .all: CheinCopy(zh: "全部", en: "All")
        case .image: CheinCopy(zh: "图片", en: "Photos")
        case .location: CheinCopy(zh: "位置", en: "Places")
        case .route: CheinCopy(zh: "路线", en: "Routes")
        }
    }

    private var rows: [U3ChannelInfoHit] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.hits.filter { hit in
            (scope == .all || hit.kind == scope)
                && (q.isEmpty || hit.text.text(lang).localizedCaseInsensitiveContains(q)
                    || (store.person(hit.person)?.name.text(lang).localizedCaseInsensitiveContains(q) ?? false))
        }
    }

    var body: some View {
        CheinNavigationRoot {
            List(rows) { hit in
                Button { onPick(hit.id) } label: {
                    HStack(spacing: CheinRadius.s) {
                        if let picture = hit.picture {
                            CheinPicture(picture)
                                .frame(width: U3ChannelInfoMetric.rowFace + 12, height: U3ChannelInfoMetric.rowFace + 12)
                                .clipShape(RoundedRectangle(cornerRadius: U3ChannelInfoMetric.photoRadius, style: .continuous))
                        } else if let person = store.person(hit.person) {
                            U3ChannelInfoFace(person: person, size: U3ChannelInfoMetric.rowFace)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(store.person(hit.person)?.name.text(lang) ?? "")
                                .font(.chein(.subhead, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                            Text(hit.text.text(lang))
                                .font(.chein(.subhead))
                                .foregroundStyle(CheinColor.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowBackground(CheinColor.sheet)
                .listRowSeparatorTint(CheinColor.separator)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(CheinColor.sheet)
            .overlay {
                if rows.isEmpty {
                    ContentUnavailableView {
                        Label(CheinCopy(zh: "没有找到相关记录", en: "Nothing found").text(lang), systemImage: "magnifyingglass")
                    }
                }
            }
            .searchable(text: $query,
                        prompt: Text(CheinCopy(zh: "搜索聊天记录", en: "Search messages").text(lang)))
            .searchScopes($scope, activation: .onSearchPresentation) {
                ForEach(U3ChannelInfoHit.Kind.allCases, id: \.self) { kind in
                    Text(scopeTitle(kind).text(lang)).tag(kind)
                }
            }
            .navigationTitle(CheinCopy(zh: "搜索", en: "Search").text(lang))
            .l06TitleMode(large: false)
            .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang), action: onClose)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .cheinOwnsNavigation()
    }
}

// MARK: - 照片

struct U3ChannelInfoPhotosSheet: View {
    @ObservedObject var store: U3ChannelInfoStore
    let onPick: (Int) -> Void
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    private var shown: Int { min(store.photoCount, 24) }

    var body: some View {
        CheinNavigationRoot {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: typeSize.isAccessibilitySize ? 2 : 3), spacing: 3) {
                    ForEach(0..<shown, id: \.self) { index in
                        Button { onPick(index) } label: {
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .overlay { CheinPicture(store.photos[index % max(1, store.photos.count)]) }
                                .clipShape(RoundedRectangle(cornerRadius: CheinRadius.xs, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(CheinCopy(zh: "照片 \(index + 1)", en: "Photo \(index + 1)").text(lang)))
                    }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.bottom, CheinSpace.titleToContent)
            }
            .background(CheinColor.sheet)
            .overlay {
                if shown == 0 || store.photos.isEmpty {
                    ContentUnavailableView {
                        Label(CheinCopy(zh: "还没有照片", en: "No photos yet").text(lang), systemImage: "photo.on.rectangle")
                    }
                }
            }
            .navigationTitle(CheinCopy(zh: "照片 · \(store.photoCount)", en: "Photos · \(store.photoCount)").text(lang))
            .l06TitleMode(large: false)
            .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang), action: onClose)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .cheinOwnsNavigation()
    }
}

// MARK: - 公告

struct U3ChannelInfoNoticeSheet: View {
    let notice: CheinCopy
    let onClose: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinNavigationRoot {
            ScrollView {
                Text(notice.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(CheinSpace.side)
                    .textSelection(.enabled)
            }
            .background(CheinColor.sheet)
            .navigationTitle(CheinCopy(zh: "公告", en: "Notice").text(lang))
            .l06TitleMode(large: false)
            .cheinSheetClose(CheinCopy(zh: "关闭", en: "Close").text(lang), action: onClose)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .cheinOwnsNavigation()
    }
}
