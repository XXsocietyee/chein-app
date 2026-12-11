import SwiftUI

enum CYStatusTone { case neutral, success, warning, danger, info, rare }

/// Status word as the mini-program tag capsule (owner 12-11). Colour is never the only signal: pass text.
struct CYStatusChip: View {
    private let text: LocalizedStringKey
    private let verbatim: String?
    private let tableName: String?
    private let tone: CYStatusTone
    private let systemImage: String?
    private let isSelected: Bool
    private var forcesSingleLine = false

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.cyPalette) private var palette

    init(_ text: LocalizedStringKey, tone: CYStatusTone = .neutral, systemImage: String? = nil, isSelected: Bool = false, tableName: String? = nil) {
        self.text = text
        self.verbatim = nil
        self.tableName = tableName
        self.tone = tone
        self.systemImage = systemImage
        self.isSelected = isSelected
    }

    /// Server status text. Blank text renders as an em dash.
    init(verbatim text: String, tone: CYStatusTone = .neutral, systemImage: String? = nil, isSelected: Bool = false) {
        let shown = text.trimmingCharacters(in: .whitespacesAndNewlines)
        self.text = ""
        self.verbatim = shown.isEmpty ? "—" : shown
        self.tableName = nil
        self.tone = tone
        self.systemImage = systemImage
        self.isSelected = isSelected
    }

    /// One short status word (Locked / Unlocked): never wraps or hyphenates and keeps its full Dynamic Type size (it
    /// takes its own width; the row's title wraps instead). No shrinking: one type system.
    func singleLine() -> CYStatusChip { var copy = self; copy.forcesSingleLine = true; return copy }

    /// Mini-program `cy-tag` (owner 12-11, v3 §12): a capsule `--cy-comp-tag-h` 40 rpx high, `--cy-comp-tag-pad-x`
    /// 18 rpx, `--cy-type-caption` at 600, the status colour on its soft fill (`.tag--green/blue/red/warning/rare`,
    /// neutral = `.tag--mono`). Selected adds the 1 pt `--cy-color-border-strong` ring. Colour is never the only
    /// signal: the text carries the meaning.
    var body: some View {
        let colors = Self.tokens(for: tone, isSelected: isSelected, in: palette)
        return Group {
            if let systemImage {
                Label {
                    textView
                } icon: {
                    Image(systemName: systemImage)
                }
                .labelStyle(CYTagLabelStyle())
            } else {
                textView
            }
        }
        .cyText(.caption, weight: .semibold)
        .foregroundStyle(isSelected ? palette.textPrimary : colors.foreground)
        .lineLimit(forcesSingleLine ? 1 : (typeSize.isAccessibilitySize ? 3 : 1))
        .fixedSize(horizontal: forcesSingleLine, vertical: true)
        .padding(.horizontal, CYMP.Length.compTagPadX)
        .frame(minHeight: CYMP.Length.compTagH)
        .background(colors.background, in: Capsule())
        .overlay {
            if let ring = colors.selectedBorder {
                Capsule().strokeBorder(ring, lineWidth: CYMP.rpx(2))
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var textView: some View {
        if let verbatim { Text(verbatim: verbatim) } else { Text(text, tableName: tableName) }
    }

    /// The colour a tone renders in: the design-system status tokens (one status palette, matching the MP
    /// `--cy-color-success` … tokens), never raw system hues.
    static func systemStyle(for tone: CYStatusTone) -> AnyShapeStyle {
        switch tone {
        case .neutral: return AnyShapeStyle(.secondary)
        case .success: return AnyShapeStyle(CYColor.successText)
        case .warning: return AnyShapeStyle(CYColor.warningText)
        case .danger: return AnyShapeStyle(CYColor.dangerText)
        case .info: return AnyShapeStyle(CYColor.infoText)
        case .rare: return AnyShapeStyle(CYColor.rareFg)
        }
    }

    /// Token readback for the token tests; `systemStyle(for:)` renders the same status tokens.
    static func tokens(
        for tone: CYStatusTone,
        isSelected: Bool = false,
        in palette: CYDomainPalette
    ) -> (foreground: Color, background: Color, selectedBorder: Color?) {
        let fg: Color
        let bg: Color
        switch tone {
        case .neutral: fg = palette.textTertiary; bg = palette.bgSurfaceSubtle
        case .success: fg = palette.success; bg = palette.successSoft
        case .warning: fg = palette.warning; bg = palette.warningSoft
        case .danger: fg = palette.danger; bg = palette.dangerSoft
        case .info: fg = palette.info; bg = palette.infoSoft
        case .rare: fg = palette.rare; bg = palette.rareSoft
        }
        return (fg, bg, isSelected ? palette.borderStrong : nil)
    }
}

/// 16pt tabular numeric count badge (unread/pending items; omits 0 unless `showsZero` is true).
struct CYCountBadge: View {
    let count: Int?
    var showsZero: Bool = false

    var body: some View {
        if let label {
            // Native r2: the system badge look (white caption digits on system red).
            Text(verbatim: label)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .frame(minWidth: 16, minHeight: 16)
                .background(Color.red, in: Capsule())
                .accessibilityLabel(Text(verbatim: label))
        }
    }

    private var label: String? {
        Self.formattedLabel(count: count, showsZero: showsZero)
    }

    static func formattedLabel(count: Int?, showsZero: Bool = false) -> String? {
        guard let count else { return "—" }
        if count == 0 && !showsZero { return nil }
        return count > 99 ? "99+" : "\(count)"
    }
}

private struct CYStatusChipPreviewBody: View {
    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            CYStatusChip("Pending")
            CYStatusChip("Paid", tone: .success, systemImage: "checkmark")
            CYStatusChip("Refunded", tone: .danger)
            CYCountBadge(count: 12)
        }
        .padding()
    }
}
#Preview("Chip") { CYStatusChipPreviewBody() }

/// Icon and title 8 rpx apart (`.tag` gap).
private struct CYTagLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: CYMP.rpx(8)) {
            configuration.icon
            configuration.title
        }
    }
}
