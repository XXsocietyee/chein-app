import SwiftUI
import CheinDesign

// MARK: - meetup-album · share link (host) and the photographer's hidden photo with its appeal
//
// Both are kit C sheets: title names the task, Close at `.cancellationAction`. The appeal is step 2 inside the sheet's
// own NavigationStack (system back), with 提交 as the one primary capsule under the field. Nothing reports success before
// the server did. Every meetup-album sheet (these two and the remove sheet) shares `MeetupAlbumSheetLook` (HTML `.ma-shx`:
// #1c1c1e card fill, sheet corner) and `MeetupAlbumSheetLead` (`.ma-ths`: 64 pt photo beside the 14.5 px lines).

/// 分享相册 (host only): make a link that opens only for people who took part, send it, or withdraw it.
struct MeetupAlbumShareSheet: View {
    let link: MeetupAlbumShareLink?
    let create: @MainActor () async -> MeetupAlbumShareLink?
    let revoke: @MainActor (String) async -> MeetupAlbumWrite
    let changed: @MainActor (MeetupAlbumShareLink?) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var current: MeetupAlbumShareLink?
    @State private var busy = false
    @State private var failed = false
    @State private var didSeed = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                if let current {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(current.url?.absoluteString ?? CheinCopy(zh: "链接已生成", en: "Link ready").text(lang))
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinPaper.ink)
                            .textSelection(.enabled)
                        Text(expiry(current))
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinPaper.ink2)
                    }
                    .padding(CheinSpace.side)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // `.ma-link`: #2c2c2e on the #1c1c1e sheet, 18 px corner.
                    .background(CheinPaper.raised, in: CheinRadius.continuous(CheinRadius.card))
                    .accessibilityElement(children: .combine)
                    if let url = current.url {
                        ShareLink(item: url) {
                            Text(CheinCopy(zh: "发送", en: "Send").text(lang)).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    }
                    Button(role: .destructive) { Task { await withdraw(current) } } label: {
                        HStack(spacing: 8) {
                            if busy { ProgressView() }
                            Text(CheinCopy(zh: "收回链接", en: "Withdraw link").text(lang))
                        }
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(CheinButtonStyle(.text))
                    .disabled(busy)
                } else {
                    Text(CheinCopy(zh: "只有参加的人能打开。", en: "Only people who came can open it.").text(lang))
                        .font(.chein(.subhead))
                        .foregroundStyle(CheinPaper.ink2)
                    Button { Task { await make() } } label: {
                        HStack(spacing: 8) {
                            if busy { ProgressView() }
                            Text(CheinCopy(zh: "生成链接", en: "Create link").text(lang))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    .disabled(busy)
                }
                if failed {
                    Label(CheinCopy(zh: "未成功，请重试", en: "Didn't go through. Try again.").text(lang), systemImage: "exclamationmark.triangle")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                }
                Spacer(minLength: 0)
            }
            .padding(CheinSpace.side)
            .navigationTitle(CheinCopy(zh: "分享相册", en: "Share album").text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { L08MeetClose(lang: lang) { dismiss() } }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .modifier(MeetupAlbumSheetLook())
        .sensoryFeedback(trigger: failed) { _, new in new ? .error : nil }
        .onAppear {
            guard !didSeed else { return }
            didSeed = true
            current = link
        }
    }

    private func expiry(_ link: MeetupAlbumShareLink) -> String {
        let only = CheinCopy(zh: "只有参加的人能打开", en: "Only people who came can open it").text(lang)
        guard let end = link.expiresAt else { return only }
        let hours = max(1, Int((end.timeIntervalSinceNow / 3600).rounded(.up)))
        return only + " · " + CheinCopy(zh: "\(hours) 小时后失效", en: "Expires in \(hours) h").text(lang)
    }

    private func make() async {
        busy = true
        failed = false
        let made = await create()
        busy = false
        if let made {
            current = made
            changed(made)
        } else {
            failed = true
        }
    }

    private func withdraw(_ link: MeetupAlbumShareLink) async {
        busy = true
        failed = false
        let result = await revoke(link.shareID)
        busy = false
        if result == .done {
            current = nil
            changed(nil)
            dismiss()
        } else {
            failed = true
        }
    }
}

/// One of the photographer's hidden photos: what happened, the appeal (once), and its review.
struct MeetupAlbumHiddenSheet: View {
    let item: MeetupAlbumHidden
    let appeal: @MainActor (String) async -> MeetupAlbumWrite

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var shown: MeetupAlbumHidden?
    @State private var writing = false

    private var current: MeetupAlbumHidden { shown ?? item }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: CheinSpace.side) {
                MeetupAlbumSheetLead(picture: current.photo.preview, lines: lines)
                if current.canAppeal, current.review == nil {
                    Button(CheinCopy(zh: "申诉", en: "Appeal").text(lang)) { writing = true }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                    Button(CheinCopy(zh: "知道了", en: "OK").text(lang)) { dismiss() }
                        .buttonStyle(CheinButtonStyle(.text))
                        .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                } else {
                    Button(CheinCopy(zh: "知道了", en: "OK").text(lang)) { dismiss() }
                        .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                }
                Spacer(minLength: 0)
            }
            .padding(CheinSpace.side)
            .navigationTitle(title.text(lang))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { L08MeetClose(lang: lang) { dismiss() } }
            .navigationDestination(isPresented: $writing) {
                MeetupAlbumAppealForm(photo: current.photo) { text in
                    let result = await appeal(text)
                    if result == .done {
                        shown = current.appealed(text)
                        writing = false
                    }
                    return result
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .modifier(MeetupAlbumSheetLook())
    }

    private var title: CheinCopy {
        switch current.review {
        case .pending: CheinCopy(zh: "申诉正在看", en: "Appeal under review")
        case .keptHidden: CheinCopy(zh: "不恢复", en: "Stays hidden")
        case .restored: CheinCopy(zh: "已恢复", en: "Restored")
        case nil: CheinCopy(zh: "一张照片已隐藏", en: "A photo was hidden")
        }
    }

    private var lines: [String] {
        switch current.review {
        case .pending:
            return [CheinCopy(zh: "有结论会通知你。", en: "You'll be told when it's decided.").text(lang),
                    CheinCopy(zh: "在那之前，它会一直隐藏。", en: "Until then it stays hidden.").text(lang)]
        case .keptHidden(let reason):
            return [reason.isEmpty ? CheinCopy(zh: "客服看过，不恢复。", en: "Support reviewed it. It stays hidden.").text(lang) : reason]
        case .restored:
            return [CheinCopy(zh: "大家又能看到它了。", en: "Everyone can see it again.").text(lang)]
        case nil:
            return [CheinCopy(zh: "有人请求撤下，大家已经看不到它。", en: "Someone asked to take it down. It's hidden from everyone.").text(lang),
                    CheinCopy(zh: "申诉有结论前，它会一直隐藏。", en: "It stays hidden until an appeal is decided.").text(lang)]
        }
    }
}

/// Step 2: the appeal text, 1 to 500 characters, sent once.
struct MeetupAlbumAppealForm: View {
    let photo: MeetupAlbumPhoto
    let send: @MainActor (String) async -> MeetupAlbumWrite

    @Environment(\.cheinLang) private var lang
    @FocusState private var focused: Bool
    @State private var text = ""
    @State private var busy = false
    @State private var failure: MeetupAlbumWrite?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CheinFormMetrics.fieldGap) {
                MeetupAlbumSheetLead(picture: photo.preview, lines: lines)
                field
                if let failure {
                    Label(failure == .notOpen ? CheinCopy(zh: "这个功能还没开放", en: "This isn't open yet").text(lang)
                                              : CheinCopy(zh: "没提交上，再试一次", en: "Not sent. Try again").text(lang),
                          systemImage: "exclamationmark.triangle")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinPaper.ink)
                }
                Button { Task { await submit() } } label: {
                    HStack(spacing: 8) {
                        if busy { ProgressView() }
                        Text(CheinCopy(zh: "提交", en: "Send").text(lang))
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(CheinButtonStyle(.primary, fullWidth: true))
                .disabled(busy || !MeetupAlbumAppeal.isValid(text))
            }
            .padding(CheinSpace.side)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CheinPaper.card.ignoresSafeArea())
        .navigationTitle(CheinCopy(zh: "申诉", en: "Appeal").text(lang))
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .interactiveDismissDisabled(busy)
        .sensoryFeedback(trigger: failure) { _, new in new == nil ? nil : .error }
        .onAppear { focused = true }
    }

    /// `.ma-ths`: why it should come back, and (until a send fails) that it can be sent once.
    private var lines: [String] {
        var out = [CheinCopy(zh: "说说为什么应该恢复", en: "Why should it come back?").text(lang)]
        if failure == nil { out.append(CheinCopy(zh: "只能提交一次", en: "You can send this once").text(lang)) }
        return out
    }

    /// `.ma-ta`: #2c2c2e area, 18 px corner, 15 px text, the n / 500 counter at its bottom trailing corner.
    private var field: some View {
        TextField(CheinCopy(zh: "写点什么", en: "Write something").text(lang), text: $text,
                  prompt: Text(CheinCopy(zh: "写点什么", en: "Write something").text(lang)).foregroundStyle(CheinPaper.ink3),
                  axis: .vertical)
            .lineLimit(4...10)
            .font(.chein(.subhead))
            .foregroundStyle(CheinPaper.ink)
            .tint(CheinPaper.ink)
            .focused($focused)
            .onChange(of: text) { _, new in
                if new.count > MeetupAlbumAppeal.limit { text = String(new.prefix(MeetupAlbumAppeal.limit)) }
            }
            .accessibilityLabel(Text(CheinCopy(zh: "申诉理由", en: "Reason").text(lang)))
            .padding(.horizontal, CheinFormMetrics.splitInset)
            .padding(.top, CheinFormMetrics.fieldGap)
            .padding(.bottom, CheinSpace.titleToContent)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottomTrailing) {
                Text("\(text.count) / \(MeetupAlbumAppeal.limit)")
                    .font(.chein(.caption))
                    .monospacedDigit()
                    .foregroundStyle(CheinPaper.ink3)
                    .padding(.trailing, CheinFormMetrics.splitInset)
                    .padding(.bottom, CheinRadius.xs)
            }
            .background(CheinPaper.raised, in: CheinRadius.continuous(CheinRadius.card))
    }

    private func submit() async {
        guard MeetupAlbumAppeal.isValid(text) else { return }
        busy = true
        failure = nil
        let result = await send(MeetupAlbumAppeal.trimmed(text))
        busy = false
        if result != .done { failure = result }
    }
}

// MARK: - shared sheet parts

/// `.ma-shx`: every meetup-album sheet sits on the #1c1c1e card fill with the kit sheet corner.
struct MeetupAlbumSheetLook: ViewModifier {
    func body(content: Content) -> some View {
        content
            .presentationCornerRadius(CheinRadius.sheet)
            .presentationBackground(CheinPaper.card)
    }
}

/// `.ma-ths`: the 64 pt photo (14 px corner) beside one to two 14.5 px secondary lines.
struct MeetupAlbumSheetLead: View {
    let picture: MeetupAlbumPicture?
    let lines: [String]
    @ScaledMetric(relativeTo: .subheadline) private var side: CGFloat = 64

    var body: some View {
        HStack(alignment: .center, spacing: CheinFormMetrics.fieldGap) {
            MeetupAlbumImage(picture: picture, points: 64)
                .frame(width: side, height: side)
                .clipShape(CheinRadius.continuous(CheinRadius.s))
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in Text(line) }
            }
            .font(.chein(.subhead))
            .foregroundStyle(CheinPaper.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
        }
    }
}
