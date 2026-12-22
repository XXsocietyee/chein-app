import CheinDesign
import CheinRoute
import SwiftUI

/// studio2-versions · 审核意见 (spec `#vr` phone 2), pushed from the version list.
///
/// The reviewed text, lighter, with the marked passage white on black and the note right under it. When the text at the
/// note's position no longer equals its quote, the quote is shown above the chapter text and nothing is marked. Chapters without notes
/// sit in one short row. A note without a position (the server today keeps one text per version) goes above the chapters,
/// and no sentence is marked. The primary button opens that sentence in the editor; 我不同意 opens the appeal.
struct Studio2VersionsNoteView: View {
    @ObservedObject var store: Studio2VersionsStore
    let versionID: String
    var opensAppeal = false

    var body: some View {
        Studio2VersionsNotePage(store: store, versionID: versionID, opensAppeal: opensAppeal)
            .studio2AuthorSide()
    }
}

/// The review note itself, inside the light author side so every colour reads the light palette.
/// HTML `.nt`: a white page (palette surface), grey note bubbles on it.
private struct Studio2VersionsNotePage: View {
    @ObservedObject var store: Studio2VersionsStore
    let versionID: String
    var opensAppeal = false
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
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
                ScrollView {
                    L18Cuv(icon: "text.badge.checkmark", title: CheinCopy(zh: "无意见", en: "No notes"))
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .background(palette.surface.ignoresSafeArea())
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
            VStack(alignment: .leading, spacing: CheinSpace.cardGap) {
                Text(subtitle(version))
                    .font(.chein(.footnote))
                    .foregroundStyle(palette.textSecondary)
                    .monospacedDigit()
                ForEach(Array(layout.loose.enumerated()), id: \.offset) { _, text in
                    bubble(text, by: t("审核员", "Reviewer"))
                }
                if !layout.loose.isEmpty { reply(version) }
                ForEach(layout.shown, id: \.self) { index in
                    if chapters.indices.contains(index) {
                        chapter(chapters[index], note: layout.notes[index], mark: layout.marks[index], version: version)
                    }
                }
                if !layout.quiet.isEmpty { quietRow(layout.quiet) }
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.bottom, CheinSpace.titleToContent)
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
        // Accepted: the version goes back to review; it is not approved.
        case .accepted: return t("已接受，重新审核中", "Accepted, back in review")
        default: return t("\(count) 处待修改", "\(count) to revise")
        }
    }

    private func subtitle(_ version: Studio2VersionsVersion) -> String {
        var parts = [t("第 \(version.number) 版", "Version \(version.number)")]
        let day = Studio2VersionsText.day(version.date, en: en)
        if !day.isEmpty { parts.append(t("\(day)审核", "reviewed \(day)")) }
        switch version.appeal?.state {
        case .sent: parts.append(t("申诉中", "appeal sent"))
        case .withdrawn: parts.append(t("申诉已撤回", "appeal withdrawn"))
        case .accepted: parts.append(t("重新审核中", "back in review"))
        default: break
        }
        return parts.joined(separator: " · ")
    }

    private func chapter(_ chapter: Studio2VersionsChapterText, note: Studio2VersionsNote?, mark: Range<String.Index>?,
                         version: Studio2VersionsVersion) -> some View {
        VStack(alignment: .leading, spacing: CheinRadius.xs) {
            Text(chapter.title)
                .font(.chein(.title2, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let note, mark == nil, let quote = note.quote, Studio2VersionsLogic.hasText(quote) {
                // The text changed since review: quote what was reviewed, mark nothing.
                quoteBlock(quote)
                    .accessibilityLabel(t("审核时的原文：", "Reviewed text: ") + quote)
            }
            Text(marked(chapter.text, mark: mark))
                .font(.chein(.body))
                .lineSpacing(CheinFormMetrics.helperGap)
                .accessibilityLabel(markedLabel(chapter.text, mark: mark))
            if let note {
                bubble(note.text, by: t("审核员", "Reviewer"))
                reply(version)
            }
        }
    }

    /// HTML `.apq`: the reviewed text in the serif face, grey, a 2 pt black bar 12 pt to its left.
    private func quoteBlock(_ quote: String) -> some View {
        Text(quote)
            .font(.chein(.body))
            .fontDesign(.serif)
            .foregroundStyle(palette.textSecondary)
            .padding(.leading, CheinFormMetrics.fieldGap)
            .overlay(alignment: .leading) {
                Rectangle().fill(palette.textPrimary).frame(width: 2)
            }
    }

    /// The chapter text, lighter (HTML `.pp` #8f8f8f), with the marked passage white on black (`mark`).
    private func marked(_ text: String, mark: Range<String.Index>?) -> AttributedString {
        var out = AttributedString(text)
        out.foregroundColor = palette.textTertiary
        guard let mark, let range = Range(mark, in: out) else { return out }
        out[range].font = Font.chein(.body, weight: .semibold)
        out[range].foregroundColor = palette.primaryText
        out[range].backgroundColor = palette.primaryFill
        return out
    }

    private func markedLabel(_ text: String, mark: Range<String.Index>?) -> String {
        guard let mark else { return text }
        return text + t("。要改的地方：", ". To change: ") + String(text[mark])
    }

    /// HTML `.bub`: grey (ground) bubble on the white page, 16 pt semibold note, 12.5 pt grey name, 14 / 16 pt padding.
    private func bubble(_ text: String, by who: String) -> some View {
        VStack(alignment: .leading, spacing: CheinFormMetrics.helperGap) {
            Text(text)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
            Text(who)
                .font(.chein(.caption))
                .foregroundStyle(palette.textTertiary)
        }
        .padding(.horizontal, CheinSpace.side)
        .padding(.vertical, CheinSpace.bannerInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.ground, in: CheinRadius.continuous(CheinRadius.card))
        .accessibilityElement(children: .combine)
    }

    /// The second reviewer's answer, under the note.
    @ViewBuilder private func reply(_ version: Studio2VersionsVersion) -> some View {
        switch version.appeal?.state {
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
        let label = t("第 \(names) 章无意见", "No notes on chapters \(names)")
        return Group {
            if typeSize.isAccessibilitySize {
                Text(label)
                    .font(.chein(.footnote))
                    .foregroundStyle(palette.textTertiary)
            } else {
                HStack(spacing: CheinRadius.xs) {
                    ForEach(quiet, id: \.self) { index in
                        Text(verbatim: "\(index + 1)")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                            .frame(minWidth: dot, minHeight: dot)
                            .overlay(Circle().strokeBorder(palette.textTertiary.opacity(0.4), lineWidth: 1.5))
                    }
                    Text(t("无意见", "No notes"))
                        .font(.chein(.footnote))
                        .foregroundStyle(palette.textTertiary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
            }
        }
    }

    @ViewBuilder
    private func buttons(_ version: Studio2VersionsVersion, layout: Studio2VersionsLogic.NoteLayout) -> some View {
        let appeal = version.appeal?.state
        // Accepted: back in review, nothing to do here. Refused or withdrawn: only 去改这一句.
        if appeal != .accepted {
            // HTML `.nt .btm`: the black capsule, then the grey text button, 2 pt apart, over a fade to white.
            Studio2VersionsDock(onSurface: true) {
                VStack(spacing: 2) {
                    Button(layout.notes.isEmpty ? t("去改", "Edit") : t("去改这一句", "Edit this sentence")) {
                        openEditor(layout: layout, version: version)
                    }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    if appeal == .sent {
                        Studio2VersionsTextButton(title: t("申诉已提交", "Appeal sent")) { appealShown = true }
                    } else if Studio2VersionsLogic.canAppeal(version, in: store.list) {
                        Studio2VersionsTextButton(title: t("我不同意", "I disagree")) { appealShown = true }
                    }
                }
            }
        }
    }

    /// Opens the editor at the note's chapter (with its position and quote), or at the draft when no note has a chapter.
    private func openEditor(layout: Studio2VersionsLogic.NoteLayout, version: Studio2VersionsVersion) {
        var params = ["draftID": store.draftID]
        let chapters = version.chapters ?? []
        if let index = Studio2VersionsLogic.editTarget(layout), chapters.indices.contains(index), let note = layout.notes[index] {
            params["chapterID"] = chapters[index].id
            // start and length count Unicode code points (unicodeScalars), not UTF-16 units.
            if let start = note.start { params["start"] = String(start) }
            if let length = note.length { params["length"] = String(length) }
            if let quote = note.quote { params["quote"] = quote }
        }
        route = L18Route("studio2-editor", params: params)
    }
}

/// 请另一位审核员看: quotes the passage, takes a reason of 1–1000 code points, then shows 已提交 with 撤回申诉.
/// Withdrawing asks first, because it uses up the version's one appeal. Another reviewer decides; no time is promised.
struct Studio2VersionsAppealSheet: View {
    @ObservedObject var store: Studio2VersionsStore
    let versionID: String
    @Environment(\.cheinLang) private var lang
    @Environment(\.cheinPalette) private var palette
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var sentTick = 0
    @State private var confirmWithdraw = false
    @ScaledMetric(relativeTo: .largeTitle) private var doneMark: CGFloat = 66

    private var en: Bool { lang == .en }
    private func t(_ zh: String, _ en: String) -> String { self.en ? en : zh }
    private var version: Studio2VersionsVersion? { store.version(versionID) }
    private var sent: Bool { version?.appeal?.state == .sent }
    private var quote: String? {
        guard let version else { return nil }
        let layout = Studio2VersionsLogic.noteLayout(version)
        return layout.shown.compactMap { layout.notes[$0]?.quote }.first { Studio2VersionsLogic.hasText($0) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if sent { done } else { form }
            }
            .background(palette.surface.ignoresSafeArea())
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                Studio2VersionsCloseItem(en: en) { dismiss() }
            }
        }
        .presentationDetents([.large])
        .onAppear { store.clearAppealError() }
        .interactiveDismissDisabled(store.appealBusy)
        .sensoryFeedback(.success, trigger: sentTick)
        .alert(t("撤回申诉？", "Withdraw appeal?"), isPresented: $confirmWithdraw) {
            Button(t("撤回", "Withdraw"), role: .destructive) { withdraw() }
            Button(t("取消", "Cancel"), role: .cancel) {}
        } message: {
            Text(t("撤回后，这一版不能再申诉。", "After withdrawing, this version can't be appealed again."))
        }
        .studio2Sheet()
        .cheinMerchantSide()
    }

    /// HTML `.shx` appeal: sheet header, the quoted passage (`.apq`), the reason area, one black capsule.
    private var form: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                Studio2SheetHeader(t("请另一位审核员看", "Ask another reviewer"))
                if let quote {
                    Text(quote)
                        .font(.chein(.body))
                        .fontDesign(.serif)
                        .foregroundStyle(palette.textSecondary)
                        .padding(.leading, CheinFormMetrics.fieldGap)
                        .overlay(alignment: .leading) {
                            Rectangle().fill(palette.textPrimary).frame(width: 2)
                        }
                        .accessibilityLabel(t("要改的地方：", "To change: ") + quote)
                }
                CheinTextField(
                    t("为什么不用改", "Why it can stay"),
                    text: $store.appealText,
                    error: store.appealFailed ? t("未成功，请重试", "Failed. Try again") : nil,
                    multiline: true,
                    focus: $focused
                )
                counter
                Button {
                    send()
                } label: {
                    HStack(spacing: CheinRadius.xs) {
                        if store.appealBusy { ProgressView() }
                        Text(t("提交", "Send"))
                    }
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(store.appealBusy || !Studio2VersionsLogic.appealIsValid(store.appealText))
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinSpace.titleToContent)
            .padding(.bottom, CheinSpace.side)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onAppear { focused = true }
    }

    /// HTML `.cnt`: the code-point count from 900, red over 1000 (the failure note takes its place).
    @ViewBuilder private var counter: some View {
        let count = Studio2VersionsLogic.appealLength(store.appealText)
        if !store.appealFailed {
            if count > Studio2VersionsLogic.appealLimit.upperBound {
                Text(verbatim: "\(count)/1000")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(palette.destructive)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityLabel(t("超出字数，\(count)/1000", "Over the limit, \(count) of 1000"))
            } else if count >= 900 {
                Text(verbatim: "\(count)/1000")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    /// HTML `.done`: 66 pt check, 20 pt bold 已提交, the grey text button.
    private var done: some View {
        ScrollView {
            VStack(spacing: CheinFormMetrics.fieldGap) {
                Image(systemName: "checkmark.circle")
                    .resizable()
                    .scaledToFit()
                    .fontWeight(.light)
                    .frame(width: doneMark, height: doneMark)
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityHidden(true)
                Text(t("已提交", "Sent"))
                    .font(.chein(.title3, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if store.appealFailed {
                    Text(t("未成功，请重试", "Failed. Try again"))
                        .font(.chein(.footnote))
                        .foregroundStyle(palette.textSecondary)
                }
                Studio2VersionsTextButton(title: t("撤回申诉", "Withdraw appeal")) { confirmWithdraw = true }
                    .disabled(store.appealBusy)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.vertical, CheinSpace.titleToContent)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func withdraw() {
        Task {
            if await store.withdrawAppeal(versionID) {
                dismiss()
                AccessibilityNotification.Announcement(t("申诉已撤回", "Appeal withdrawn")).post()
            }
        }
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

/// HTML `.tb`: the grey 14.5 pt text button under a capsule, full width, 44 pt tall.
struct Studio2VersionsTextButton: View {
    var title: String
    var action: () -> Void
    @Environment(\.cheinPalette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.chein(.subhead))
                .foregroundStyle(isEnabled ? palette.textSecondary : palette.textTertiary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
