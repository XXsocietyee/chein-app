#if canImport(UIKit)
import CheinDesign
import CheinRoute
import PhotosUI
import SwiftUI
import UIKit

// studio2-editor · the functional layer: the floating toolbar, the slash menu and the format panel.

private func s2c(_ zh: String, _ en: String) -> CheinCopy { CheinCopy(zh: zh, en: en) }

/// A 44 pt icon button for the toolbar and the format panel.
private struct Studio2EditorIconLabel: View {
    var systemImage: String
    var text: String?
    @ScaledMetric(relativeTo: .body) private var side: CGFloat = 44

    var body: some View {
        Group {
            if let text {
                Text(text).font(.chein(.body, weight: .semibold))
            } else {
                Image(systemName: systemImage).font(.chein(.body, weight: .medium))
            }
        }
        .frame(minWidth: side, minHeight: side)
        .contentShape(Rectangle())
    }
}

/// The floating capsule: Aa, insert, place, puzzle, image, keyboard. It sits above the keyboard and drops to
/// the bottom edge when the keyboard is down (it lives in the page's bottom safe-area inset).
struct Studio2EditorToolbar: View {
    @EnvironmentObject private var store: Studio2EditorStore
    @Environment(\.cheinLang) private var lang
    var keyboardUp: Bool
    var onShowKeyboard: () -> Void
    var onPhoto: (PhotosPickerItem) -> Void
    @State private var photo: PhotosPickerItem?

    var body: some View {
        HStack(spacing: 0) {
            Button { toggleFormat() } label: { Studio2EditorIconLabel(systemImage: "textformat", text: "Aa") }
                .accessibilityLabel(s2c("格式", "Format").text(lang))
                .accessibilityAddTraits(store.formatting ? .isSelected : [])
            Spacer(minLength: 0)
            Button { openMenu() } label: { Studio2EditorIconLabel(systemImage: "plus") }
                .foregroundStyle(store.slash?.fromButton == true ? Color(uiColor: .systemBackground) : .primary)
                .background(store.slash?.fromButton == true ? Capsule().fill(.primary) : nil)
                .accessibilityLabel(s2c("插入", "Insert").text(lang))
                .accessibilityAddTraits(store.slash != nil ? .isSelected : [])
            Spacer(minLength: 0)
            Button { store.insert(.place) } label: { Studio2EditorIconLabel(systemImage: Studio2EditorInsert.place.systemImage) }
                .accessibilityLabel(s2c("插入地点", "Insert place").text(lang))
            Spacer(minLength: 0)
            Button { store.insert(.puzzle) } label: { Studio2EditorIconLabel(systemImage: Studio2EditorInsert.puzzle.systemImage) }
                .accessibilityLabel(s2c("插入谜题", "Insert puzzle").text(lang))
            Spacer(minLength: 0)
            PhotosPicker(selection: $photo, matching: .images) { Studio2EditorIconLabel(systemImage: "photo") }
                .accessibilityLabel(s2c("插入图片", "Insert image").text(lang))
            Spacer(minLength: 0)
            Button { toggleKeyboard() } label: {
                Studio2EditorIconLabel(systemImage: keyboardUp ? "keyboard.chevron.compact.down" : "keyboard")
            }
            .accessibilityLabel(keyboardUp ? s2c("收起键盘", "Hide keyboard").text(lang) : s2c("打开键盘", "Show keyboard").text(lang))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .background { Studio2EditorGlass(shape: Capsule()) }
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
        .onChange(of: photo) { _, item in
            guard let item else { return }
            photo = nil
            onPhoto(item)
        }
    }

    private func toggleFormat() {
        if store.formatting {
            store.formatting = false
            return
        }
        store.slash = nil
        if !keyboardUp || store.selection == nil { onShowKeyboard() }
        store.formatting = true
    }

    private func openMenu() {
        if !keyboardUp { onShowKeyboard() }
        let segment = store.selection.flatMap { caret in
            store.segments.first(where: { $0.kind == .text && $0.range.contains(caret.start.block) })?.range.lowerBound
        } ?? store.segments.last(where: { $0.kind == .text })?.range.lowerBound ?? 0
        store.openInsertMenu(segment: segment)
    }

    private func toggleKeyboard() {
        store.slash = nil
        if keyboardUp {
            store.formatting = false
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        } else {
            onShowKeyboard()
        }
    }
}

/// Glass on the floating controls only (functional layer); a material before iOS 26 and with Reduce Transparency.
struct Studio2EditorGlass<S: Shape>: View {
    var shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if reduceTransparency {
            shape.fill(Color(uiColor: .systemBackground)).overlay(shape.stroke(Color(uiColor: .separator)))
        } else if #available(iOS 26.0, *) {
            Color.clear.glassEffect(.regular, in: shape)
        } else {
            shape.fill(.regularMaterial).shadow(color: .black.opacity(0.12), radius: 13, y: 8)
        }
    }
}

/// The menu above the caret: icon, name and the grey detail; the selected row is the one Return inserts.
struct Studio2EditorSlashMenu: View {
    @EnvironmentObject private var store: Studio2EditorStore
    @Environment(\.cheinLang) private var lang
    @ScaledMetric(relativeTo: .body) private var width: CGFloat = 236
    @ScaledMetric(relativeTo: .body) private var maxHeight: CGFloat = 230

    var body: some View {
        let slash = store.slash
        let items = slash?.items ?? []
        ScrollView {
            VStack(spacing: 0) {
                if items.isEmpty {
                    Text(s2c("没有这个块", "No such block").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                }
                ForEach(Array(items.enumerated()), id: \.element) { index, item in
                    Button { commit(item) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: item.systemImage).frame(width: 22)
                            Text(lang == .en ? item.name.en : item.name.zh).font(.chein(.body))
                            Spacer(minLength: 8)
                            let detail = lang == .en ? item.detail.en : item.detail.zh
                            if !detail.isEmpty {
                                Text(detail).font(.chein(.caption)).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(index == slash?.selected ? RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.07)) : nil)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(index == slash?.selected ? .isSelected : [])
                }
            }
            .padding(6)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: width)
        .frame(maxHeight: maxHeight)
        .fixedSize(horizontal: false, vertical: true)
        .background { Studio2EditorGlass(shape: RoundedRectangle(cornerRadius: 22, style: .continuous)) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(s2c("插入", "Insert").text(lang))
    }

    private func commit(_ item: Studio2EditorInsert) {
        if store.slash?.fromButton == true {
            store.insert(item)
        } else {
            store.pendingSlashCommit = item
        }
    }
}

/// Aa: replaces the keyboard (the text view's inputView), so the selection stays visible above it.
struct Studio2EditorFormatPanel: View {
    @EnvironmentObject private var store: Studio2EditorStore
    @Environment(\.cheinLang) private var lang

    private let styles: [(Studio2Paragraph.Style, CheinCopy)] = [
        (.heading, s2c("标题", "Title")), (.subheading, s2c("小标题", "Heading")), (.body, s2c("正文", "Body")),
        (.narration, s2c("旁白", "Narration")), (.letter, s2c("信件", "Letter")),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(s2c("格式", "Format").text(lang)).font(.chein(.body, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button { store.formatting = false } label: { Studio2EditorIconLabel(systemImage: "keyboard") }
                    .buttonStyle(.plain)
                    .accessibilityLabel(s2c("回到键盘", "Back to keyboard").text(lang))
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) { styleButtons }
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 4) { styleButtons } }
            }
            HStack(spacing: 0) {
                markButton("B", s2c("加粗", "Bold"), \.bold, font: .chein(.body, weight: .heavy))
                markButton("I", s2c("斜体", "Italic"), \.italic, font: .chein(.body).italic())
                markButton("U", s2c("下划线", "Underline"), \.underline, font: .chein(.body), underline: true)
                markButton("S", s2c("删除线", "Strikethrough"), \.strikethrough, font: .chein(.body), strike: true)
            }
            .background(Capsule().fill(Color(uiColor: .tertiarySystemFill)))
            HStack(spacing: 0) {
                groupButton("list.bullet", s2c("列表", "List")) { store.toggleLeading(Studio2EditorDocument.listMark) }
                groupButton("increase.indent", s2c("缩进", "Indent")) { store.toggleLeading(Studio2EditorDocument.indentMark) }
                groupButton("minus", s2c("分隔线", "Divider")) { store.insertDivider() }
            }
            .background(Capsule().fill(Color(uiColor: .tertiarySystemFill)))
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var styleButtons: some View {
        ForEach(styles, id: \.0) { style, label in
            let on = store.selectedStyle == style
            Button { store.setStyle(style) } label: {
                Text(label.text(lang))
                    .font(font(style))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 44)
                    .foregroundStyle(on ? Color(uiColor: .systemBackground) : .primary)
                    .background(on ? Capsule().fill(.primary) : nil)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }

    private func font(_ style: Studio2Paragraph.Style) -> Font {
        switch style {
        case .heading: return .chein(.title3, weight: .heavy)
        case .subheading: return .chein(.body, weight: .bold)
        case .letter: return .chein(.body).italic().weight(.regular)
        default: return .chein(.body)
        }
    }

    private func markButton(_ glyph: String, _ label: CheinCopy, _ mark: WritableKeyPath<Studio2Run, Bool>, font: Font,
                            underline: Bool = false, strike: Bool = false) -> some View {
        let on = store.isMarked(mark)
        return Button { store.toggle(mark) } label: {
            Text(glyph)
                .font(font)
                .underline(underline)
                .strikethrough(strike)
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(on ? Color(uiColor: .systemBackground) : .primary)
                .background(on ? Capsule().fill(.primary) : nil)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        // Marks apply to selected text; with nothing selected the buttons are off (no hidden typing state).
        .disabled(store.selection?.isEmpty ?? true)
        .accessibilityLabel(label.text(lang))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func groupButton(_ systemImage: String, _ label: CheinCopy, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.chein(.body))
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label.text(lang))
    }
}
#endif
