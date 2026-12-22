import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// studio2-versions · 审核意见 (spec `#vr` phone 2), pushed from the version list.
///
/// The reviewed text, lighter, with the rejected sentence white on black and the note right under it. Chapters without notes
/// sit in one short row. A note without a position (the server today keeps one text per version) goes above the chapters,
/// and no sentence is marked. The primary button opens that sentence in the editor; 我不同意 opens the appeal.
struct Studio2VersionsNoteView: View {
    @ObservedObject var store: Studio2VersionsStore
    let versionID: String
    var opensAppeal = false
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var route: L18Route?
    @State private var appealShown = false
    @State private var opened = false
    @ScaledMetric(relativeTo: .caption) private var dot: CGFloat = 24

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }

    var body: some View {
        Group {
            if let version = store.version(versionID) {
                page(version)
            } else {
                ContentUnavailableView(t("没有审核意见", "No review"), systemImage: "text.badge.checkmark")
            }
        }
        .background(.background)
        .environment(\.colorScheme, .light)
        .l18Push($route)
        .onAppear {
            guard opensAppeal, !opened else { return }
            opened = true
            appealShown = true
        }
    }

    private func page(_ version: Studio2VersionsVersion) -> some View {
        let layout = Studio2VersionsLogic.noteLayout(version)
        let chapters = version.chapters ?? []
        return ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(subtitle(version))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                ForEach(Array(layout.loose.enumerated()), id: \.offset) { _, text in
                    bubble(text, by: t("审核员", "Reviewer"))
                }
                if !layout.loose.isEmpty { reply(version) }
                ForEach(layout.shown, id: \.self) { index in
                    if chapters.indices.contains(index) {
                        chapter(chapters[index], notes: layout.placed[index] ?? [], version: version)
                    }
                }
                if !layout.quiet.isEmpty { quietRow(layout.quiet) }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(heading(version))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.large)
        #endif
        .safeAreaInset(edge: .bottom) { buttons(version, layout: layout) }
        .sheet(isPresented: $appealShown) {
            Studio2VersionsAppealSheet(store: store, versionID: versionID)
        }
    }

    private func heading(_ version: Studio2VersionsVersion) -> String {
        let count = max(1, Studio2VersionsLogic.noteCount(version))
        switch version.appeal?.state {
        case .accepted: return t("这一处不用改了", "No change needed")
        case .refused: return t("还是要改 \(count) 处", "Still \(count) to change")
        default: return t("有 \(count) 处要改", "\(count) to change")
        }
    }

    private func subtitle(_ version: Studio2VersionsVersion) -> String {
        var parts = [t("第 \(version.number) 版", "Version \(version.number)")]
        let day = Studio2VersionsText.day(version.date, en: en)
        if !day.isEmpty { parts.append(t("\(day)审核", "reviewed \(day)")) }
        if version.appeal?.state == .sent { parts.append(t("申诉中", "appeal sent")) }
        return parts.joined(separator: " · ")
    }

    private func chapter(_ chapter: Studio2VersionsChapterText, notes: [Studio2VersionsNote], version: Studio2VersionsVersion) -> some View {
        let accepted = version.appeal?.state == .accepted
        let sentence = notes.first?.sentence
        return VStack(alignment: .leading, spacing: 10) {
            Text(chapter.title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
            Text(marked(chapter.text, sentence: sentence, accepted: accepted))
                .font(.body)
                .lineSpacing(6)
                .accessibilityLabel(markedLabel(chapter.text, sentence: sentence))
            ForEach(Array(notes.enumerated()), id: \.offset) { _, note in
                bubble(note.text, by: t("审核员", "Reviewer"))
            }
            if !notes.isEmpty { reply(version) }
        }
    }

    /// The chapter text, lighter, with the reviewed sentence white on black (underlined once an appeal is accepted).
    private func marked(_ text: String, sentence: String?, accepted: Bool) -> AttributedString {
        var out = AttributedString(text)
        out.foregroundColor = Color.secondary
        guard Studio2VersionsLogic.markRange(in: text, sentence: sentence) != nil, let sentence,
              let mark = out.range(of: sentence) else { return out }
        out[mark].font = Font.body.weight(.semibold)
        if accepted {
            out[mark].foregroundColor = Color.primary
            out[mark].underlineStyle = Text.LineStyle.single
        } else {
            out[mark].foregroundColor = Studio2VersionsInk.inverse
            out[mark].backgroundColor = Color.primary
        }
        return out
    }

    private func markedLabel(_ text: String, sentence: String?) -> String {
        guard Studio2VersionsLogic.markRange(in: text, sentence: sentence) != nil, let sentence else { return text }
        return text + t("。要改的句子：", ". Sentence to change: ") + sentence
    }

    private func bubble(_ text: String, by who: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text)
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
            Text(who)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: .rect(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    /// The second reviewer's answer, under the note.
    @ViewBuilder private func reply(_ version: Studio2VersionsVersion) -> some View {
        switch version.appeal?.state {
        case .accepted:
            bubble(t("这一句可以留着。", "This sentence can stay."), by: t("另一位审核员", "Second reviewer"))
        case .refused:
            if let text = version.appeal?.reply, Studio2VersionsLogic.hasText(text) {
                bubble(text, by: t("另一位审核员", "Second reviewer"))
            }
        default:
            EmptyView()
        }
    }

    private func quietRow(_ quiet: [Int]) -> some View {
        let names = quiet.map { String($0 + 1) }.joined(separator: t("、", ", "))
        let label = t("第 \(names) 章没有意见", "No notes on chapters \(names)")
        return Group {
            if typeSize.isAccessibilitySize {
                Text(label)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                HStack(spacing: 8) {
                    ForEach(quiet, id: \.self) { index in
                        Text(verbatim: "\(index + 1)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.primary)
                            .frame(minWidth: dot, minHeight: dot)
                            .overlay(Circle().stroke(.tertiary, lineWidth: 1.5))
                    }
                    Text(t("没有意见", "No notes"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
            }
        }
    }

    @ViewBuilder
    private func buttons(_ version: Studio2VersionsVersion, layout: Studio2VersionsLogic.NoteLayout) -> some View {
        let appeal = version.appeal?.state
        if appeal != .accepted {
            VStack(spacing: 4) {
                Button {
                    openEditor(layout: layout, version: version)
                } label: {
                    Text(layout.placed.isEmpty ? t("去改", "Edit") : t("去改这一句", "Edit this sentence"))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(Color.primary)
                if appeal == .sent {
                    secondary(t("申诉已提交", "Appeal sent")) { appealShown = true }
                } else if Studio2VersionsLogic.canAppeal(version, in: store.list) {
                    secondary(t("我不同意", "I disagree")) { appealShown = true }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 4)
        }
    }

    private func secondary(_ title: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Text(title)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
    }

    /// Opens the editor at the marked sentence's chapter, or at the draft when the note has no position.
    private func openEditor(layout: Studio2VersionsLogic.NoteLayout, version: Studio2VersionsVersion) {
        var params = ["draftID": store.draftID]
        let chapters = version.chapters ?? []
        if let index = layout.shown.first(where: { layout.placed[$0] != nil }), chapters.indices.contains(index) {
            params["chapterID"] = chapters[index].id
            if let sentence = layout.placed[index]?.first?.sentence { params["sentence"] = sentence }
        }
        route = L18Route("studio2-editor", params: params)
    }
}

/// 请另一位审核员看: quotes the sentence, takes a reason that must not be empty, then shows 已提交 with 撤回申诉.
/// Another reviewer decides; no time is promised.
struct Studio2VersionsAppealSheet: View {
    @ObservedObject var store: Studio2VersionsStore
    let versionID: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var sentTick = 0

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }
    private var version: Studio2VersionsVersion? { store.version(versionID) }
    private var sent: Bool { version?.appeal?.state == .sent }
    private var quote: String? {
        guard let version else { return nil }
        let layout = Studio2VersionsLogic.noteLayout(version)
        return layout.shown.compactMap { layout.placed[$0]?.first?.sentence }.first
    }

    var body: some View {
        NavigationStack {
            Group {
                if sent { done } else { form }
            }
            .navigationTitle(sent ? "" : t("请另一位审核员看", "Ask another reviewer"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                Studio2VersionsCloseItem(en: en) { dismiss() }
                if !sent {
                    ToolbarItem(placement: .confirmationAction) {
                        if store.appealBusy {
                            ProgressView()
                        } else {
                            Button(t("提交", "Send")) { send() }
                                .disabled(!Studio2VersionsLogic.appealIsValid(store.appealText))
                        }
                    }
                }
            }
        }
        .presentationDetents([.large])
        .interactiveDismissDisabled(store.appealBusy)
        .sensoryFeedback(.success, trigger: sentTick)
        .environment(\.colorScheme, .light)
    }

    private var form: some View {
        Form {
            if let quote {
                Section {
                    Text(quote)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 12)
                        .overlay(alignment: .leading) {
                            Rectangle().fill(Color.primary).frame(width: 2)
                        }
                        .accessibilityLabel(t("要改的句子：", "Sentence: ") + quote)
                }
            }
            Section {
                TextField(t("为什么不用改", "Why it can stay"), text: $store.appealText, axis: .vertical)
                    .lineLimit(4...12)
                    .focused($focused)
            } footer: {
                if store.appealFailed {
                    Text(t("没能提交，再试一次", "Couldn't send. Try again."))
                }
            }
        }
        .onAppear { focused = true }
    }

    private var done: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle")
                .font(.largeTitle)
                .imageScale(.large)
                .foregroundStyle(.primary)
                .accessibilityHidden(true)
            Text(t("已提交", "Sent"))
                .font(.title3.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            Text(t("结果会发到你的消息里。", "The decision will arrive in your messages."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if store.appealFailed {
                Text(t("没能撤回，再试一次", "Couldn't withdraw. Try again."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Button {
                Task { _ = await store.withdrawAppeal(versionID) }
            } label: {
                Text(t("撤回申诉", "Withdraw appeal"))
                    .frame(minHeight: 44)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .disabled(store.appealBusy)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func send() {
        Task {
            if await store.sendAppeal(versionID) {
                sentTick += 1
                AccessibilityNotification.Announcement(t("已提交", "Sent")).post()
            }
        }
    }
}

/// The text colour on the black mark: the page background (white in the forced light scheme).
enum Studio2VersionsInk {
    #if canImport(UIKit)
    static let inverse = Color(uiColor: .systemBackground)
    #elseif canImport(AppKit)
    static let inverse = Color(nsColor: .textBackgroundColor)
    #endif
}
