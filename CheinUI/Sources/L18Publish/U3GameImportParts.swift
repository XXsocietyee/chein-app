import CheinAssets
import CheinDesign
import CheinRoute
import SwiftUI
#if canImport(PhotosUI)
import PhotosUI
#endif

// u3 · 导入游戏 — the pieces of U3GameImportScreen: hero, source rows, scan tile, step rows, check rows, sheets.

// MARK: - 1 · hero: two covers drift towards the 城瘾 tile along a dashed arrow

/// Places the drawing's pieces at their fractions of a 402 × 276 box (handoff/u3 `.u3-fly`), so the hero keeps its
/// proportions at every width without GeometryReader.
struct U3GameImportFlyLayout: Layout {
    /// x, y, width as fractions of the box width / height; nil = the whole box (the arrow).
    static let frames: [(x: CGFloat, y: CGFloat, w: CGFloat)?] = [nil, nil, (0.082, 0.23, 0.27), (0.194, 0.54, 0.234), (0.601, 0.35, 0.304)]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 402
        return CGSize(width: w, height: w * 276 / 402)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, subview) in subviews.enumerated() {
            guard index < Self.frames.count, let f = Self.frames[index] else {
                subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
                continue
            }
            let side = bounds.width * f.w
            subview.place(at: CGPoint(x: bounds.minX + bounds.width * f.x, y: bounds.minY + bounds.height * f.y),
                          proposal: ProposedViewSize(width: side, height: side))
        }
    }
}

/// The drawing's arrow (viewBox 320 × 236): `M126 88C146 60 172 66 182 106`.
struct U3GameImportArrow: Shape {
    var head = false

    func path(in rect: CGRect) -> Path {
        let p = { (x: CGFloat, y: CGFloat) in CGPoint(x: rect.minX + x / 320 * rect.width, y: rect.minY + y / 236 * rect.height) }
        var path = Path()
        if head {
            path.move(to: p(173, 101))
            path.addLine(to: p(182.5, 108))
            path.addLine(to: p(188, 97.5))
        } else {
            path.move(to: p(126, 88))
            path.addCurve(to: p(182, 106), control1: p(146, 60), control2: p(172, 66))
        }
        return path
    }
}

struct U3GameImportFly: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        U3GameImportFlyLayout {
            U3GameImportArrow().stroke(CheinColor.textSecondary, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [5, 7]))
            U3GameImportArrow(head: true).stroke(CheinColor.textSecondary, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            tile(U3GameImportStart.tiles[0])
                .rotationEffect(.degrees(-9))
                .offset(y: drift ? -6 : 0)
            tile(U3GameImportStart.tiles[1])
                .rotationEffect(.degrees(7))
                .offset(y: drift ? 0 : -6)
            Text(U3GameImportCopy.app.text(lang))
                .font(.chein(.largeTitle, weight: .heavy))
                .minimumScaleFactor(0.5)
                .foregroundStyle(CheinColor.primaryText)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CheinColor.primaryFill, in: CheinRadius.continuous(32))
        }
        .accessibilityHidden(true)
        .onAppear {
            // Tiles drift ±6 pt (spec); Reduce Motion keeps them still.
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 3).repeatForever(autoreverses: true)) { drift = true }
        }
    }

    private func tile(_ path: String?) -> some View {
        U3GameImportCoverOrGrey(path: path)
            .clipShape(CheinRadius.continuous(27))
            .shadow(color: CheinColor.ground.opacity(0.6), radius: 17, y: 16)
    }
}

/// A 粘贴链接 / 扫二维码 / 选择文件 row.
struct U3GameImportSourceRow: View {
    @Environment(\.cheinLang) private var lang
    var icon: String
    var title: CheinCopy
    var action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            HStack(spacing: CheinRadius.m) {
                Image(systemName: icon)
                    .font(.chein(.title3, weight: .medium))
                    .frame(minWidth: 28)
                    .accessibilityHidden(true)
                Text(title.text(lang))
                    .font(.chein(.title3, weight: .semibold))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: CheinRadius.xs)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(CheinColor.textPrimary)
            .padding(.horizontal, CheinSpace.side + 4)
            .padding(.vertical, CheinRadius.s)
            .frame(maxWidth: .infinity, minHeight: 80, alignment: .leading)
            .background(CheinColor.surface, in: CheinRadius.continuous(27))
            .contentShape(CheinRadius.continuous(27))
        }
        .buttonStyle(L18PressStyle(scale: 0.97))
        .cheinHaptic(.selection, trigger: taps)
    }
}

// MARK: - 2 · scan tile and steps

/// Grey tile until a cover is found; a light passes over it (2.8 s per pass) and the dark part clears behind it. The
/// pass stops as soon as reading ends; Reduce Motion replaces the moving light with a fade.
struct U3GameImportScan: View {
    var cover: String?
    var ended: Bool
    var halted: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cheinLang) private var lang
    @State private var start = Date()
    @State private var height: CGFloat = 344

    var body: some View {
        Color.clear
            .aspectRatio(3 / 4, contentMode: .fit)
            .frame(maxWidth: 258)
            .background {
                ZStack {
                    CheinColor.raised
                    if let cover {
                        U3GameImportPicture(path: cover).transition(.opacity)
                    }
                }
            }
            .overlay(alignment: .top) {
                if !ended && !halted {
                    TimelineView(.animation) { context in sweep(context.date) }
                        .transition(.opacity)
                }
            }
            .clipShape(CheinRadius.continuous(36))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .animation(.easeOut(duration: 0.35), value: ended)
            .animation(.easeOut(duration: 0.6), value: cover)
            .accessibilityElement()
            .accessibilityLabel(U3GameImportCopy.cover.text(lang))
    }

    @ViewBuilder private func sweep(_ date: Date) -> some View {
        let t = date.timeIntervalSince(start).truncatingRemainder(dividingBy: 2.8) / 2.8
        if reduceMotion {
            CheinColor.ground.opacity(0.5 * (0.65 + 0.35 * cos(t * 2 * .pi)))
        } else {
            let linear = min(1, t / 0.7)
            let p = linear * linear * (3 - 2 * linear)
            let band = height * 0.32
            ZStack(alignment: .top) {
                CheinColor.ground.opacity(0.5)
                    .scaleEffect(x: 1, y: max(0.001, 1 - p), anchor: .bottom)
                LinearGradient(colors: [CheinColor.textPrimary.opacity(0), CheinColor.textPrimary.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                    .frame(height: band)
                    .overlay(alignment: .bottom) { CheinColor.textPrimary.frame(height: 2) }
                    .offset(y: -band + p * (height + band + 20))
            }
        }
    }
}

/// A step: check that draws itself / spinner / waiting ring / failed mark, the words, and a percentage for a file.
struct U3GameImportStepRow: View {
    @Environment(\.cheinLang) private var lang
    var state: U3GameImportStepState
    var title: CheinCopy
    var percent: Int? = nil

    var body: some View {
        HStack(spacing: 13) {
            Group {
                switch state {
                case .done: U3GameImportTick()
                case .running: ProgressView().controlSize(.small).tint(CheinColor.textPrimary)
                case .waiting: Circle().strokeBorder(CheinColor.secondaryFill, lineWidth: 2)
                case .failed: Image(systemName: "exclamationmark.circle").font(.chein(.title3))
                }
            }
            .frame(width: 24, height: 24)
            Text(title.text(lang))
                .font(.chein(.title3))
                .foregroundStyle(state == .waiting ? CheinColor.textTertiary : CheinColor.textPrimary)
            Spacer(minLength: CheinRadius.xs)
            if let percent {
                Text(verbatim: "\(percent)%")
                    .font(.chein(.title3).monospacedDigit())
                    .foregroundStyle(CheinColor.textSecondary)
                    .contentTransition(.numericText())
            }
        }
        .frame(minHeight: 28)
        .animation(.easeOut(duration: 0.25), value: state)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title.text(lang) + "，" + word.text(lang) + (percent.map { " \($0)%" } ?? ""))
    }

    private var word: CheinCopy {
        switch state {
        case .done: U3GameImportCopy.doneStep
        case .running: U3GameImportCopy.runningStep
        case .waiting: CheinCopy(zh: "等待", en: "waiting")
        case .failed: U3GameImportCopy.failedStep
        }
    }
}

struct U3GameImportCheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + rect.width * 0.21, y: rect.minY + rect.height * 0.52))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.40, y: rect.minY + rect.height * 0.71))
        p.addLine(to: CGPoint(x: rect.minX + rect.width * 0.79, y: rect.minY + rect.height * 0.31))
        return p
    }
}

/// Each tick draws itself; Reduce Motion: it fades in.
struct U3GameImportTick: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn = false

    var body: some View {
        U3GameImportCheckShape()
            .trim(from: 0, to: reduceMotion || drawn ? 1 : 0)
            .stroke(CheinColor.textPrimary, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .opacity(reduceMotion && !drawn ? 0 : 1)
            .onAppear {
                withAnimation(reduceMotion ? .easeOut(duration: 0.25) : .spring(response: 0.38, dampingFraction: 1)) { drawn = true }
            }
    }
}

// MARK: - 3 · check rows

/// 类型 / 截图: label, value + chevron, or 添加 when nothing could be read.
struct U3GameImportValueRow: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var value: String?

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            Text(title.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
            Spacer(minLength: CheinRadius.xs)
            if let value {
                Text(value).font(.chein(.body)).foregroundStyle(CheinColor.textSecondary)
                Image(systemName: "chevron.right")
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.textTertiary)
                    .accessibilityHidden(true)
            } else {
                Text(U3GameImportCopy.add.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
            }
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// 简介: label over the text, or 添加.
struct U3GameImportTextRow: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CheinRadius.s) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title.text(lang)).font(.chein(.body)).foregroundStyle(CheinColor.textPrimary)
                if !text.isEmpty {
                    Text(text).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary).multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: CheinRadius.xs)
            if text.isEmpty {
                Text(U3GameImportCopy.add.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(CheinColor.textPrimary)
            }
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct U3GameImportDoneRow: View {
    @Environment(\.cheinLang) private var lang
    var icon: String
    var title: CheinCopy
    var detail: CheinCopy
    var dim: Bool

    var body: some View {
        HStack(spacing: CheinRadius.s) {
            Image(systemName: icon)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(dim ? CheinColor.textTertiary : CheinColor.textPrimary)
                .frame(minWidth: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title.text(lang)).font(.chein(.body, weight: .semibold)).foregroundStyle(dim ? CheinColor.textSecondary : CheinColor.textPrimary)
                Text(detail.text(lang)).font(.chein(.subhead)).foregroundStyle(CheinColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, CheinSpace.side + 2)
        .padding(.vertical, CheinRadius.s)
        .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Grey text action (取消 / 完成) under the primary button.
struct U3GameImportTextButton: View {
    @Environment(\.cheinLang) private var lang
    var title: CheinCopy
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title.text(lang))
                .font(.chein(.body))
                .foregroundStyle(CheinColor.textSecondary)
                .frame(maxWidth: .infinity, minHeight: CheinHit.minimum)
                .contentShape(Rectangle())
        }
        .buttonStyle(L18PressStyle())
    }
}

/// 试玩 · 导入 side by side, 1 : 1.6 as drawn (one child = full width).
struct U3GameImportSplit: Layout {
    var ratio: CGFloat = 1.6
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 360
        let unit = subviews.count == 2 ? (w - spacing) / (1 + ratio) : w
        let h = subviews.map { $0.sizeThatFits(ProposedViewSize(width: unit, height: nil)).height }.max() ?? 0
        return CGSize(width: w, height: h)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else {
            subviews.forEach { $0.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size)) }
            return
        }
        let unit = (bounds.width - spacing) / (1 + ratio)
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(width: unit, height: bounds.height))
        subviews[1].place(at: CGPoint(x: bounds.minX + unit + spacing, y: bounds.minY), proposal: ProposedViewSize(width: unit * ratio, height: bounds.height))
    }
}

/// A picture, or the grey tile when there is none (Release never substitutes a sample picture).
struct U3GameImportCoverOrGrey: View {
    var path: String?

    var body: some View {
        if let path {
            U3GameImportPicture(path: path)
        } else {
            CheinColor.raised
        }
    }
}

/// An app asset path, or a URL the import store / uploader handed back.
struct U3GameImportPicture: View {
    var path: String

    var body: some View {
        if path.hasPrefix("http") || path.hasPrefix("file:"), let url = URL(string: path) {
            Color.clear
                .overlay {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else {
                            CheinColor.raised
                        }
                    }
                }
                .clipped()
                .accessibilityHidden(true)
        } else {
            CheinPicture(path)
        }
    }
}

// MARK: - Sheets

/// Close (✕, iOS 26 system) for a sheet that edits nothing; 取消 for one that does.
struct U3GameImportClose: View {
    @Environment(\.cheinLang) private var lang
    var edits = false
    var action: () -> Void

    var body: some View {
        if edits {
            Button(role: .cancel, action: action) { Text(L18Copy.cancel.text(lang)) }
        } else if #available(iOS 26.0, macOS 26.0, *) {
            Button(role: .close, action: action)
        } else {
            Button(L18Copy.cancel.text(lang), action: action)
        }
    }
}

/// 粘贴链接: a small sheet with the link field and the system PasteButton (no paste prompt).
struct U3GameImportLinkSheet: View {
    var onRead: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var text = ""
    @FocusState private var focused: Bool

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var valid: Bool { U3GameImportRules.looksLikeLink(trimmed) }

    var body: some View {
        CheinNavigationRoot {
            VStack(spacing: CheinRadius.m) {
                CheinTextField(
                    U3GameImportCopy.linkField.text(lang),
                    text: $text,
                    error: !trimmed.isEmpty && !valid ? U3GameImportCopy.notLink.text(lang) : nil,
                    keyboard: .url,
                    submitLabel: .go,
                    focus: $focused,
                    onSubmit: { if valid { onRead(trimmed) } }
                ) {
                    #if os(iOS)
                    PasteButton(payloadType: String.self) { strings in
                        Task { @MainActor in
                            if let first = strings.first?.trimmingCharacters(in: .whitespacesAndNewlines), !first.isEmpty { text = first }
                        }
                    }
                    .labelStyle(.titleOnly)
                    .buttonBorderShape(.capsule)
                    // The system draws the label white: a dark fill keeps it readable.
                    .tint(CheinColor.strong)
                    #endif
                }
                CheinCapsuleButton(U3GameImportCopy.read.text(lang)) { onRead(trimmed) }
                    .disabled(!valid)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .navigationTitle(U3GameImportCopy.pasteLink.text(lang))
            .l18TitleMode(large: false)
            .toolbar { ToolbarItem(placement: .cancellationAction) { U3GameImportClose { dismiss() } } }
        }
        .cheinOwnsNavigation()
        .presentationDetents([.medium])
        .presentationBackground(CheinColor.sheet)
        .onAppear { focused = true }
    }
}

/// 名字 / 简介: one field, 取消 leading, 完成 trailing.
struct U3GameImportTextSheet: View {
    var title: CheinCopy
    var prompt: CheinCopy
    var limit: Int
    var multiline: Bool
    var onDone: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var text: String
    @FocusState private var focused: Bool

    init(title: CheinCopy, prompt: CheinCopy, initial: String, limit: Int, multiline: Bool, onDone: @escaping (String) -> Void) {
        self.title = title
        self.prompt = prompt
        self.limit = limit
        self.multiline = multiline
        self.onDone = onDone
        _text = State(initialValue: initial)
    }

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canFinish: Bool { multiline || !trimmed.isEmpty }

    var body: some View {
        CheinNavigationRoot {
            VStack(spacing: 0) {
                CheinTextField(prompt.text(lang), text: $text, limit: limit, multiline: multiline,
                               submitLabel: multiline ? .return : .done, focus: $focused,
                               onSubmit: { if !multiline && canFinish { onDone(trimmed) } }) { EmptyView() }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, CheinSpace.side)
            .padding(.top, CheinRadius.xs)
            .navigationTitle(title.text(lang))
            .l18TitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { U3GameImportClose(edits: true) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L18Copy.done.text(lang)) { onDone(trimmed) }.disabled(!canFinish)
                }
            }
        }
        .cheinOwnsNavigation()
        .presentationDetents([.medium, .large])
        .presentationBackground(CheinColor.sheet)
        .onAppear { focused = true }
        .onChange(of: text) { _, value in if value.count > limit { text = String(value.prefix(limit)) } }
    }
}

/// 类型: the 12-17 category list (groups as tags, items as rows), 取消 / 完成.
struct U3GameImportTypeSheet: View {
    var onDone: (Int, Int) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var tab: Int
    @State private var pick: GameImportCategory?

    init(group: Int?, item: Int?, onDone: @escaping (Int, Int) -> Void) {
        self.onDone = onDone
        _tab = State(initialValue: group ?? 0)
        _pick = State(initialValue: group.flatMap { g in item.map { GameImportCategory(group: g, item: $0) } })
    }

    var body: some View {
        CheinNavigationRoot {
            ScrollView {
                VStack(spacing: 0) {
                    GameImportTags(tabs: GameImportFixture.categories.map { ($0.title, $0.icon) }, selection: $tab)
                    GameImportOptionList(
                        options: GameImportFixture.categories[tab].items,
                        isOn: { pick == GameImportCategory(group: tab, item: $0) },
                        onPick: { index in
                            withAnimation(reduceMotion ? nil : CheinMotion.glass) { pick = GameImportCategory(group: tab, item: index) }
                        }
                    )
                    .id(tab)
                }
                .padding(.top, CheinRadius.xs)
            }
            .navigationTitle(U3GameImportCopy.type.text(lang))
            .l18TitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { U3GameImportClose(edits: true) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L18Copy.done.text(lang)) { if let pick { onDone(pick.group, pick.item) } }.disabled(pick == nil)
                }
            }
        }
        .cheinOwnsNavigation()
        .presentationDetents([.medium, .large])
        .presentationBackground(CheinColor.sheet)
    }
}

/// 截图: remove or add (max 6); added pictures go through the uploader in the live app.
struct U3GameImportShotsSheet: View {
    var upload: ((Data) async -> String?)?
    var onDone: ([String]) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shots: [String]
    @State private var uploadFailed = false
    #if canImport(PhotosUI)
    @State private var picked: [PhotosPickerItem] = []
    #endif

    init(shots: [String], upload: ((Data) async -> String?)?, onDone: @escaping ([String]) -> Void) {
        self.upload = upload
        self.onDone = onDone
        _shots = State(initialValue: shots)
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: CheinRadius.xs), count: 3)

    var body: some View {
        CheinNavigationRoot {
            ScrollView {
                LazyVGrid(columns: columns, spacing: CheinRadius.xs) {
                    ForEach(Array(shots.enumerated()), id: \.offset) { index, path in
                        Button {
                            _ = withAnimation(reduceMotion ? nil : CheinMotion.glass) { shots.remove(at: index) }
                        } label: {
                            Color.clear
                                .aspectRatio(1, contentMode: .fit)
                                .overlay { U3GameImportPicture(path: path) }
                                .clipShape(CheinRadius.continuous(14))
                                .overlay(alignment: .topTrailing) {
                                    Image(systemName: "minus")
                                        .font(.chein(.caption, weight: .bold))
                                        .foregroundStyle(CheinColor.textPrimary)
                                        .padding(CheinRadius.xs)
                                        .background(CheinColor.ground.opacity(0.6), in: Circle())
                                        .padding(6)
                                }
                        }
                        .buttonStyle(L18PressStyle())
                        .accessibilityLabel("\(U3GameImportCopy.removeShot.text(lang)) \(index + 1)")
                    }
                    if shots.count < U3GameImportRules.shotLimit { addTile }
                }
                .padding(.horizontal, CheinSpace.side)
                .padding(.top, CheinRadius.xs)
                if uploadFailed {
                    Text(U3GameImportCopy.shotUploadFailed.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textSecondary)
                        .padding(.top, CheinRadius.s)
                }
            }
            .navigationTitle(U3GameImportCopy.shots.text(lang))
            .l18TitleMode(large: false)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { U3GameImportClose(edits: true) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(L18Copy.done.text(lang)) { onDone(shots) } }
            }
        }
        .cheinOwnsNavigation()
        .presentationDetents([.medium, .large])
        .presentationBackground(CheinColor.sheet)
        #if canImport(PhotosUI)
        .onChange(of: picked) { _, items in add(items) }
        #endif
    }

    private var addLabel: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                VStack(spacing: 4) {
                    Image(systemName: "plus").font(.chein(.title2))
                    Text(U3GameImportCopy.add.text(lang)).font(.chein(.subhead))
                }
                .foregroundStyle(CheinColor.textSecondary)
            }
            .background(CheinColor.raised, in: CheinRadius.continuous(14))
    }

    @ViewBuilder private var addTile: some View {
        #if canImport(PhotosUI)
        if upload != nil {
            PhotosPicker(selection: $picked, maxSelectionCount: U3GameImportRules.shotLimit - shots.count, matching: .images) { addLabel }
                .buttonStyle(L18PressStyle())
        } else {
            sampleAdd
        }
        #else
        sampleAdd
        #endif
    }

    /// DEBUG samples only; Release without an uploader shows no add tile.
    @ViewBuilder private var sampleAdd: some View {
        #if DEBUG
        Button {
            let pool = U3GameImportSample.shots + U3GameImportSample.more
            withAnimation(reduceMotion ? nil : CheinMotion.glass) { shots.append(pool[shots.count % pool.count]) }
        } label: { addLabel }
        .buttonStyle(L18PressStyle())
        .accessibilityLabel(U3GameImportCopy.add.text(lang))
        #endif
    }

    #if canImport(PhotosUI)
    private func add(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty, let upload else { return }
        picked = []
        uploadFailed = false
        Task { @MainActor in
            for item in items where shots.count < U3GameImportRules.shotLimit {
                if let bytes = try? await item.loadTransferable(type: Data.self), let url = await upload(bytes) {
                    shots.append(url)
                } else {
                    uploadFailed = true
                }
            }
        }
    }
    #endif
}

/// A live build whose provider has no scanner / runner here: the honest unavailable state in a sheet, with Close.
struct U3GameImportUnavailableSheet: View {
    var onClose: () -> Void

    var body: some View {
        CheinNavigationRoot {
            CheinUnavailable()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(CheinColor.ground)
                .toolbar { ToolbarItem(placement: .cancellationAction) { U3GameImportClose(action: onClose) } }
        }
        .cheinOwnsNavigation()
    }
}

// MARK: - Samples (DEBUG only, while `CheinData.samplesAllowed`; Release has no sample path, see `available`)

#if DEBUG

/// Stand-in for the app's code scanner in previews.
struct U3GameImportSampleScanSheet: View {
    var onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    @State private var seen = false

    var body: some View {
        CheinNavigationRoot {
            VStack(spacing: CheinRadius.l) {
                CheinRadius.continuous(30)
                    .strokeBorder(CheinColor.textPrimary, lineWidth: 4)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 250)
                    .overlay {
                        Image(systemName: "qrcode")
                            .font(.chein(.largeTitle))
                            .foregroundStyle(CheinColor.textPrimary)
                            .opacity(seen ? 1 : 0.2)
                    }
                Text((seen ? U3GameImportCopy.found : U3GameImportCopy.aimCode).text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textPrimary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CheinColor.ground)
            .toolbar { ToolbarItem(placement: .cancellationAction) { U3GameImportClose { dismiss() } } }
        }
        .cheinOwnsNavigation()
        .task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) { seen = true }
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled else { return }
            onCode(U3GameImportSample.link)
        }
    }
}

/// Stand-in for the sandboxed runner in previews: shows the cover only, runs nothing.
struct U3GameImportSampleTrial: View {
    var cover: String?
    var onClose: () -> Void
    @Environment(\.cheinLang) private var lang

    var body: some View {
        CheinNavigationRoot {
            U3GameImportCoverOrGrey(path: cover)
                .ignoresSafeArea()
                .overlay(alignment: .top) {
                    Text(U3GameImportCopy.trialOnlyYou.text(lang))
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinColor.textPrimary)
                        .padding(.horizontal, CheinRadius.s)
                        .padding(.vertical, 6)
                        .background(CheinColor.ground.opacity(0.6), in: Capsule())
                        .padding(.top, CheinRadius.xs)
                }
                .toolbar { ToolbarItem(placement: .cancellationAction) { U3GameImportClose(action: onClose) } }
        }
        .cheinOwnsNavigation()
    }
}

/// Timed stand-in for `U3GameImportData.u3Read`: same steps and outcomes (a link or file named "broken" fails, a
/// file stops at 63 %, "partial" leaves the type and screenshots empty).
enum U3GameImportSampleReader {
    @MainActor
    static func read(_ source: U3GameImportSource, from done: Set<U3GameImportStep>, reduceMotion: Bool, lang: CheinLang = .zh,
                     progress: @escaping @MainActor (U3GameImportProgress) -> Void) async -> U3GameImportReadResult {
        func nap(_ seconds: Double) async -> Bool {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            return !Task.isCancelled
        }
        let text: String
        var isFile = false
        switch source {
        case .link(let v), .code(let v): text = v
        case .file(let url):
            text = url.lastPathComponent
            isFile = true
        }
        if isFile && !done.contains(.open) {
            var fraction = 0.0
            while fraction < 1 {
                guard await nap(0.11) else { return .unreadable }
                fraction = min(1, fraction + 0.07)
                if text.contains("broken") && fraction >= 0.63 { return .uploadStopped(percent: 63) }
                progress(.uploading(fraction))
            }
        }
        if !done.contains(.open) {
            guard await nap(isFile ? 0.2 : 1.0) else { return .unreadable }
            if text.contains("broken") { return .unreadable }
            progress(.finished(.open))
        }
        if !done.contains(.cover) {
            guard await nap(1.0) else { return .unreadable }
            progress(.finished(.cover))
        }
        guard await nap(1.1) else { return .unreadable }
        progress(.finished(.playable))
        var found = U3GameImportSample.found(lang)
        if text.contains("partial") {
            found.category = nil
            found.shots = []
        }
        return .found(found)
    }
}
#endif
