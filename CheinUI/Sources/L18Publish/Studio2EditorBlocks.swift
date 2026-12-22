#if canImport(UIKit)
import CheinDesign
import CheinRoute
import PhotosUI
import SwiftUI
import UIKit

// studio2-editor · blocks between text runs, edited in place (SwiftUI fields, no forms).

private func s2c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

/// Pictures of image blocks, next to the draft file. `Studio2DraftStore` has no media API yet (see the PR's
/// "Needs from the draft"), so this keeps the same account folder and adds `<draftID>-media/`.
struct Studio2EditorMedia {
    let folder: URL

    init?(accountID: String, draftID: String) {
        let plain: (String) -> Bool = { id in
            !id.isEmpty && id.unicodeScalars.allSatisfy { $0.isASCII && (CharacterSet.alphanumerics.contains($0) || $0 == "-" || $0 == "_") }
        }
        guard plain(accountID), plain(draftID),
              let base = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        else { return nil }
        folder = base.appendingPathComponent("Studio2Drafts", isDirectory: true)
            .appendingPathComponent(accountID, isDirectory: true)
            .appendingPathComponent(draftID + "-media", isDirectory: true)
    }

    func url(_ file: String) -> URL { folder.appendingPathComponent((file as NSString).lastPathComponent) }

    /// Saves a picked picture as JPEG (long side ≤ 2048 px) and returns its file name.
    func write(_ data: Data) throws -> String {
        guard let image = UIImage(data: data) else { throw CocoaError(.fileReadCorruptFile) }
        let longest = max(image.size.width, image.size.height)
        let scale = longest > 2048 ? 2048 / longest : 1
        let size = CGSize(width: floor(image.size.width * scale), height: floor(image.size.height * scale))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpeg = resized.jpegData(compressionQuality: 0.85) else { throw CocoaError(.fileWriteUnknown) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = UUID().uuidString + ".jpg"
        try jpeg.write(to: url(name), options: .atomic)
        return name
    }
}

/// A single-line field that wraps: Return moves on instead of adding a line.
private func studio2Line(_ get: @escaping () -> String, _ set: @escaping (String) -> Void, onReturn: @escaping () -> Void) -> Binding<String> {
    Binding(get: get, set: { value in
        if value.contains("\n") {
            set(value.replacingOccurrences(of: "\n", with: ""))
            onReturn()
        } else {
            set(value)
        }
    })
}

private struct Studio2EditorBlockCard<Content: View>: View {
    var icon: String
    var title: CheinCopy
    var detail: String?
    @ViewBuilder var content: Content
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label(title.text(lang), systemImage: icon)
                    .font(.chein(.caption, weight: .semibold))
                    .labelStyle(.titleAndIcon)
                Spacer(minLength: 8)
                if let detail {
                    Text(detail).font(.chein(.caption)).foregroundStyle(.secondary)
                }
            }
            content
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.top, 4)
        .padding(.bottom, 14)
    }
}

/// One block in place; long-press (or the VoiceOver action) removes it.
struct Studio2EditorBlockView: View {
    @EnvironmentObject private var store: Studio2EditorStore
    @Environment(\.cheinLang) private var lang
    var index: Int
    var block: Studio2Block
    var focus: FocusState<Studio2EditorFocus?>.Binding
    var media: Studio2EditorMedia?
    var onPlace: () -> Void

    var body: some View {
        content
            .contextMenu {
                Button(role: .destructive) { store.removeBlock(index) } label: {
                    Label(s2c("删除", "Delete").text(lang), systemImage: "trash")
                }
            }
            .accessibilityAction(named: Text(s2c("删除", "Delete").text(lang))) { store.removeBlock(index) }
    }

    @ViewBuilder private var content: some View {
        switch block {
        case .game(let game):
            Studio2EditorGameCard(game: game) { store.editGame(at: index) }
        case .puzzle:
            // Older drafts: opened as a paragraph with the question (`Studio2EditorDocument.upgraded`).
            EmptyView()
        case .fork(let choices):
            Studio2EditorForkBlock(index: index, choices: choices, focus: focus) { store.updateBlock(index, .fork($0)) }
        case .dialogue(let speaker, let line):
            Studio2EditorDialogueBlock(index: index, speaker: speaker, line: line, focus: focus) {
                store.updateBlock(index, .dialogue(speaker: $0, line: $1))
            }
        case .clue(let title, let body):
            Studio2EditorClueBlock(index: index, title: title, text: body, focus: focus) {
                store.updateBlock(index, .clue(title: $0, body: $1))
            }
        case .image(let file, let caption):
            Studio2EditorImageBlock(index: index, file: file, caption: caption, focus: focus, media: media) {
                store.updateBlock(index, .image(file: $0, caption: $1))
            }
        case .placeGate:
            Button(action: onPlace) {
                Label(arrivalText, systemImage: "mappin.and.ellipse")
                    .font(.chein(.subhead, weight: .semibold))
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .padding(.horizontal, 14)
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.bottom, 14)
        case .text:
            EmptyView()
        }
    }

    private var arrivalText: String {
        let name = store.chapter.place?.name ?? s2c("这一章的地点", "this chapter’s place").text(lang)
        return lang == .en ? "Go to \(name)" : "去\(name)"
    }
}

// MARK: choice

private struct Studio2EditorForkBlock: View {
    @EnvironmentObject private var store: Studio2EditorStore
    var index: Int
    var choices: [Studio2Choice]
    var focus: FocusState<Studio2EditorFocus?>.Binding
    var update: ([Studio2Choice]) -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Studio2EditorBlockCard(icon: "arrow.triangle.branch", title: s2c("选择分支", "Choice")) {
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
            layout {
                ForEach(choices.indices, id: \.self) { n in
                    cell(n)
                }
            }
            .padding(.top, 3)
        }
    }

    private func cell(_ n: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            TextField(n == 0 ? s2c("选项一", "Option 1").text(lang) : s2c("选项二", "Option 2").text(lang),
                      text: studio2Line({ choices[n].label }, { var c = choices; c[n].label = $0; update(c) },
                                        onReturn: { focus.wrappedValue = n + 1 < choices.count ? .field(block: index, field: n + 1) : nil }),
                      axis: .vertical)
                .font(.chein(.subhead, weight: .semibold))
                .focused(focus, equals: .field(block: index, field: n))
            Menu {
                Picker(s2c("去向", "Goes to").text(lang), selection: Binding<String?>(
                    get: { choices[n].chapterID },
                    set: { var c = choices; c[n].chapterID = $0; store.updateBlock(index, typing: false, .fork(c)) }
                )) {
                    ForEach(Array(store.draft.chapters.enumerated()), id: \.element.id) { number, chapter in
                        if chapter.id != store.chapter.id {
                            Text(chapterName(number + 1, chapter.title)).tag(Optional(chapter.id))
                        }
                    }
                    Text(Studio2EditorFlow.targetLabel(nil, en: lang == .en)).tag(String?.none)
                }
            } label: {
                Text(Studio2EditorFlow.targetLabel(targetNumber(choices[n].chapterID), en: lang == .en))
                    .font(.chein(.caption))
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .accessibilityLabel(s2c("去向", "Goes to").text(lang) + "，" + Studio2EditorFlow.targetLabel(targetNumber(choices[n].chapterID), en: lang == .en))
        }
        .padding(.horizontal, 11)
        .padding(.top, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func targetNumber(_ id: String?) -> Int? {
        guard let id else { return nil }
        return store.draft.chapters.firstIndex(where: { $0.id == id }).map { $0 + 1 }
    }

    private func chapterName(_ number: Int, _ title: String) -> String {
        let head = lang == .en ? "Chapter \(number)" : "第 \(number) 章"
        return title.isEmpty ? head : head + " · " + title
    }
}

// MARK: dialogue

private struct Studio2EditorDialogueBlock: View {
    var index: Int
    var speaker: String
    var line: String
    var focus: FocusState<Studio2EditorFocus?>.Binding
    var update: (String, String) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var naming = false
    @State private var name = ""
    @ScaledMetric(relativeTo: .body) private var avatar: CGFloat = 30

    var body: some View {
        HStack(alignment: .bottom, spacing: 9) {
            Button {
                name = speaker
                naming = true
            } label: {
                Text(speaker.isEmpty ? "?" : String(speaker.prefix(1)))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(Color(uiColor: .systemBackground))
                    .frame(width: avatar, height: avatar)
                    .background(Circle().fill(.primary))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(s2c("说话人", "Speaker").text(lang) + "，" + (speaker.isEmpty ? s2c("未设置", "not set").text(lang) : speaker))
            TextField(s2c("对白", "Line").text(lang),
                      text: studio2Line({ line }, { update(speaker, $0) }, onReturn: { focus.wrappedValue = nil }),
                      axis: .vertical)
                .font(.chein(.body))
                .focused(focus, equals: .field(block: index, field: 0))
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(.background.secondary, in: UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 5, bottomTrailingRadius: 18, topTrailingRadius: 18, style: .continuous))
        }
        .padding(.top, 4)
        .padding(.bottom, 14)
        .alert(s2c("说话人", "Speaker").text(lang), isPresented: $naming) {
            TextField(s2c("名字", "Name").text(lang), text: $name)
            Button(s2c("确定", "OK").text(lang)) { update(name.trimmingCharacters(in: .whitespaces), line) }
            Button(s2c("取消", "Cancel").text(lang), role: .cancel) {}
        }
    }
}

// MARK: clue card

private struct Studio2EditorClueBlock: View {
    var index: Int
    var title: String
    var text: String
    var focus: FocusState<Studio2EditorFocus?>.Binding
    var update: (String, String) -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        Studio2EditorBlockCard(icon: "doc.text", title: s2c("线索卡", "Clue card")) {
            TextField(s2c("线索标题", "Clue title").text(lang),
                      text: studio2Line({ title }, { update($0, text) }, onReturn: { focus.wrappedValue = .field(block: index, field: 1) }),
                      axis: .vertical)
                .font(.chein(.body, weight: .semibold))
                .focused(focus, equals: .field(block: index, field: 0))
            TextField(s2c("线索内容", "Clue text").text(lang), text: Binding(get: { text }, set: { update(title, $0) }), axis: .vertical)
                .font(.chein(.subhead))
                .foregroundStyle(.secondary)
                .focused(focus, equals: .field(block: index, field: 1))
        }
    }
}

// MARK: image

private struct Studio2EditorImageBlock: View {
    var index: Int
    var file: String
    var caption: String
    var focus: FocusState<Studio2EditorFocus?>.Binding
    var media: Studio2EditorMedia?
    var update: (String, String) -> Void
    @Environment(\.cheinLang) private var lang
    @State private var photo: PhotosPickerItem?
    @State private var failed = false
    /// Decoded once per file, not on every keystroke in the caption.
    @State private var picture: UIImage?
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = 150

    var body: some View {
        VStack(spacing: 6) {
            PhotosPicker(selection: $photo, matching: .images) {
                Group {
                    if let picture {
                        Image(uiImage: picture).resizable().scaledToFill()
                    } else {
                        Image(systemName: "photo").font(.chein(.title2)).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(.background.secondary)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(caption.isEmpty ? s2c("图片", "Image").text(lang) : caption)
            .accessibilityHint(s2c("轻点换一张", "Tap to replace").text(lang))
            TextField(s2c("图片说明", "Caption").text(lang),
                      text: studio2Line({ caption }, { update(file, $0) }, onReturn: { focus.wrappedValue = nil }),
                      axis: .vertical)
                .font(.chein(.footnote))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .focused(focus, equals: .field(block: index, field: 0))
            if failed {
                Label(s2c("图片保存失败", "Couldn’t save the picture").text(lang), systemImage: "exclamationmark.triangle")
                    .font(.chein(.footnote))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 14)
        .task(id: file) {
            guard let media else { return }
            let path = media.url(file).path
            picture = await Task.detached(priority: .userInitiated) { UIImage(contentsOfFile: path)?.preparingForDisplay() }.value
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            photo = nil
            Task { @MainActor in
                guard let media, let data = try? await item.loadTransferable(type: Data.self), let name = try? media.write(data) else {
                    failed = true
                    return
                }
                failed = false
                update(name, caption)
            }
        }
    }
}
#endif
