import CheinDesign
import SwiftUI

// MARK: - 添加小组件 (widget-howto) · u3b 12-22
//
// Hand-off: handoff/u3b/widget-howto.md + .html (branch proto/u3-spec-1222); prototype:
// proto/pages/zzzzzz-u3/widget-howto.js. The sheet shows no phone previews, only how to add the real widget; the
// previews of the widgets that ship are on 小组件 (`widgets-gallery`), whose capsule opens this sheet.
//
// A system sheet presented from 设置 and from the 添加小组件 capsule of 小组件 (U3WidgetsGallery.swift).
// ✕ at the leading edge (.cancellationAction) · 添加小组件 · three steps, each one line and one small picture · 完成.
// The first detent is as tall as the bar, the three steps and the pinned 完成 (measured, so 完成 never covers step 3 on
// any iPhone, SE included); large on drag. At large text sizes the steps scroll while 完成 stays pinned.
// Motion: the small icons of step 1 jiggle; under Reduce Motion they stand still. No sound.
//
// It lives in CheinRoute (u3 12-22, was L15Account) because two lanes present it: 设置 (L15Account) and the widget
// gallery 小组件 (`widgets-gallery`, L01Frame), and neither lane can import the other. Nothing here reads data: the
// sheet is the same for every account and state.

extension View {
    /// Presents 添加小组件 as a system sheet. 设置 owns the row and the flag.
    public func u3WidgetHowtoSheet(isPresented: Binding<Bool>) -> some View {
        sheet(isPresented: isPresented) {
            U3WidgetHowtoSheet()
                .cheinOwnsNavigation()
        }
    }
}

/// The sheet's content (also usable inside any other system presentation).
public struct U3WidgetHowtoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cheinLang) private var lang
    /// Measured parts of the first detent: the bar (the scroll view's top inset), the steps and the pinned 完成.
    @State private var bar: CGFloat = 0
    @State private var steps: CGFloat = 0
    @State private var dock: CGFloat = 0
    @State private var detent: PresentationDetent = .medium

    public init() {}

    /// Bar, steps and 完成, without the bottom safe area (as the kit's fitting sheet counts it); nil until measured.
    private var fitted: CGFloat? {
        guard steps > 0, dock > 0 else { return nil }
        return bar + steps + dock
    }

    private var detents: Set<PresentationDetent> {
        guard let fitted else { return [.medium, .large] }
        return [.height(fitted), .large]
    }

    /// Opens on the fitted height once it is known; a sheet the person pulled to large stays large.
    private func fit() {
        guard let fitted, detent != .large else { return }
        detent = .height(fitted)
    }

    public var body: some View {
        CheinNavigationRoot {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(U3WidgetHowtoStep.allCases) { step in
                        U3WidgetHowtoRow(step: step)
                    }
                }
                .padding(.top, 10)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { steps = $0; fit() }
            }
            .scrollBounceBehavior(.basedOnSize)
            .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { bar = $0; fit() }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                CheinCapsuleButton(U3WidgetHowtoCopy.done.text(lang), haptic: .light) { dismiss() }
                    .padding(.horizontal, CheinSpace.side)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    // K3: the kit fade on the sheet's surface; measured with the bar, so the detent keeps 完成 clear.
                    .cheinBottomFade(overlapping: 12, ground: CheinColor.surface)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { dock = $0; fit() }
            }
            .navigationTitle(U3WidgetHowtoCopy.title.text(lang))
            .u3WidgetHowtoInlineTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Label(U3WidgetHowtoCopy.close.text(lang), systemImage: "xmark")
                            .labelStyle(.iconOnly)
                    }
                }
            }
            .background { CheinColor.surface.ignoresSafeArea() }
        }
        .presentationDetents(detents, selection: $detent)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(CheinRadius.sheet)
        .presentationBackground(CheinColor.surface)
    }
}

enum U3WidgetHowtoCopy {
    static let title = CheinCopy(zh: "添加小组件", en: "Add a widget")
    static let close = CheinCopy(zh: "关闭", en: "Close")
    static let done = CheinCopy(zh: "完成", en: "Done")
}

/// The three steps, in the drawing's order and words.
enum U3WidgetHowtoStep: Int, CaseIterable, Identifiable {
    case hold
    case edit
    case search

    var id: Int { rawValue }

    var title: CheinCopy {
        switch self {
        case .hold: CheinCopy(zh: "长按主屏幕", en: "Touch and hold the Home Screen")
        case .edit: CheinCopy(zh: "编辑 › 添加小组件", en: "Edit › Add Widget")
        case .search: CheinCopy(zh: "搜索「城瘾」", en: "Search for Chein")
        }
    }
}

/// `.u3-hw`: text on the leading side, the small picture on the trailing side. At accessibility sizes the picture
/// moves under the text so the words keep the full width.
struct U3WidgetHowtoRow: View {
    let step: U3WidgetHowtoStep
    @Environment(\.cheinLang) private var lang
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        layout {
            Text(step.title.text(lang))
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            U3WidgetHowtoArt(step: step)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
    }
}

/// `.u3-hw .il`: a 104 × 84 picture. It is decoration (the line says everything), so VoiceOver skips it and its
/// words keep the drawing's size at every text size.
struct U3WidgetHowtoArt: View {
    let step: U3WidgetHowtoStep

    var body: some View {
        ZStack(alignment: .topLeading) {
            switch step {
            case .hold: U3WidgetHowtoJiggle()
            case .edit: U3WidgetHowtoEditArt()
            case .search: U3WidgetHowtoSearchArt()
            }
        }
        .frame(width: 104, height: 84, alignment: .topLeading)
        .background(CheinColor.raised)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
    }
}

/// Step 1: six icons that jiggle like the Home Screen in edit mode; still under Reduce Motion.
struct U3WidgetHowtoJiggle: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var tilt = false

    var body: some View {
        Grid(horizontalSpacing: 9, verticalSpacing: 9) {
            ForEach(0..<2, id: \.self) { row in
                GridRow {
                    ForEach(0..<3, id: \.self) { column in
                        icon(row * 3 + column)
                    }
                }
            }
        }
        .padding(12)
        .onAppear { if !reduce { start() } }
        .onChange(of: reduce) { _, reduced in
            if reduced {
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) { tilt = false }
            } else {
                start()
            }
        }
    }

    private func icon(_ index: Int) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(Color.white.opacity(0.3))
            .aspectRatio(1, contentMode: .fit)
            .rotationEffect(.degrees(reduce ? 0 : (tilt != index.isMultiple(of: 2) ? 2.5 : -2.5)))
    }

    private func start() {
        withAnimation(.easeInOut(duration: 0.28).repeatForever(autoreverses: true)) { tilt = true }
    }
}

/// Step 2: 编辑 in the top-left corner, then the 添加小组件 panel.
struct U3WidgetHowtoEditArt: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        ZStack(alignment: .topLeading) {
            Text(CheinCopy(zh: "编辑", en: "Edit").text(lang))
                .font(.chein(.caption, weight: .semibold))
                .foregroundStyle(Color.black)
                .padding(.horizontal, 12)
                .frame(minHeight: 26)
                .background(Color.white, in: Capsule())
                .offset(x: 12, y: 14)
            UnevenRoundedRectangle(topLeadingRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.2))
                .frame(width: 92, height: 50)
                .overlay(alignment: .topLeading) {
                    Text(CheinCopy(zh: "添加小组件", en: "Add Widget").text(lang))
                        .font(.caption2)
                        .lineLimit(1)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 10)
                        .padding(.top, 7)
                }
                .offset(x: 12, y: 46)
        }
    }
}

/// Step 3: the widget search with 城瘾 typed in, and one small widget (cut off by the picture's edge, as drawn).
struct U3WidgetHowtoSearchArt: View {
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass").font(.caption2)
                Text(CheinCopy(zh: "城瘾", en: "Chein").text(lang)).font(.chein(.caption))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 8)
            .frame(minHeight: 26)
            .background(Color.white.opacity(0.2), in: Capsule())
            VStack(alignment: .leading, spacing: 0) {
                Text(CheinCopy(zh: "上海", en: "Shanghai").text(lang))
                    .font(.caption2)
                    .foregroundStyle(Color.white.opacity(0.68))
                Text(verbatim: "17.4%")
                    .font(.chein(.subhead, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
            }
            // The 52 pt drawing leaves 38 pt inside: the figure and the city get smaller to stand whole (it showed `17…`).
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(7)
            .frame(width: 52, height: 52, alignment: .topLeading)
            .background(Color.black, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.horizontal, 8)
        .padding(.top, 10)
    }
}

private extension View {
    func u3WidgetHowtoInlineTitle() -> some View {
        #if os(iOS)
        return navigationBarTitleDisplayMode(.inline)
        #else
        return self
        #endif
    }
}

// MARK: - Previews

private struct U3WidgetHowtoPreviewHost: View {
    @State private var shown = true
    var body: some View {
        Color.black
            .ignoresSafeArea()
            .u3WidgetHowtoSheet(isPresented: $shown)
    }
}

#Preview("添加小组件 · normal") { U3WidgetHowtoPreviewHost() }
#Preview("添加小组件 · en") {
    U3WidgetHowtoPreviewHost()
        .environment(\.cheinLang, .en)
}
#Preview("添加小组件 · AX5") {
    U3WidgetHowtoSheet()
        .dynamicTypeSize(.accessibility5)
        .environment(\.colorScheme, .dark)
}
