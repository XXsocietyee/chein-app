import CheinDesign
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

struct L19Text: View {
    let text: String
    var style: CheinTextStyle = .body
    var weight: Font.Weight? = nil
    var color: Color = CheinColor.textPrimary
    var align: TextAlignment = .leading
    var lines: Int? = nil

    var body: some View {
        Text(text)
            .font(.chein(style, weight: weight))
            .foregroundStyle(color)
            .multilineTextAlignment(align)
            .lineLimit(lines)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: align == .center ? .center : (align == .trailing ? .trailing : .leading))
    }
}

struct L19SectionTitle: View {
    let text: String

    var body: some View {
        L19Text(text: text, style: .footnote, weight: .semibold, color: CheinColor.textSecondary)
            .padding(.top, CheinSpace.sectionTop)
    }
}

struct L19Card<Content: View>: View {
    var ink: Color = CheinColor.textPrimary
    var fill: Color = CheinColor.surface
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            content()
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(ink)
        .background(fill, in: CheinRadius.continuous(CheinRadius.card))
    }
}

struct L19Banner: View {
    let text: String
    var tone: Color = CheinColor.textPrimary
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: CheinSpace.side) {
            L19Text(text: text, style: .footnote, weight: .semibold, color: tone)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minHeight: CheinHit.minimum)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, minHeight: CheinSpace.rowHeight, alignment: .leading)
        .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
    }
}

struct L19Empty: View {
    let title: String
    let detail: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: title, style: .title3, weight: .semibold)
            L19Text(text: detail, style: .body, color: CheinColor.textSecondary)
            if let actionTitle, let action {
                CheinButton(actionTitle, kind: .secondary, action: action)
            }
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

struct L19BlockSkeleton: View {
    var height: CGFloat = CheinSpace.rowHeight

    var body: some View {
        CheinRadius.continuous(CheinRadius.card)
            .fill(CheinColor.surface)
            .frame(height: height)
    }
}

struct L19TopBar: View {
    let title: String
    var trailing: String?
    var trailingAction: (() -> Void)?
    var back: () -> Void

    var body: some View {
        ZStack {
            L19Text(text: title, style: .body, weight: .semibold, align: .center)
                .padding(.horizontal, CheinSpace.rowHeight)
            HStack(spacing: CheinSpace.side) {
                CheinBackButton(action: back)
                Spacer(minLength: CheinSpace.side)
                if let trailing, let trailingAction {
                    Button(action: trailingAction) {
                        Text(trailing)
                            .font(.chein(.body, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                            .frame(minHeight: CheinHit.minimum)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(minHeight: CheinSpace.rowHeight)
    }
}

struct L19Stat: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            L19Text(text: value, style: .title3, weight: .bold)
            L19Text(text: label, style: .caption, color: CheinColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct L19IconButton: View {
    let system: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.chein(.body, weight: .semibold))
                .foregroundStyle(CheinColor.textPrimary)
                .frame(width: CheinHit.minimum, height: CheinHit.minimum)
                .background(.ultraThinMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

struct L19OutcomeBanner: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let outcome = model.outcome {
            L19Text(text: outcome.text(lang), style: .footnote, weight: .semibold)
                .padding(CheinSpace.side)
                .background(CheinColor.surface, in: CheinRadius.continuous(CheinRadius.m))
                .padding(CheinSpace.side)
                .task(id: model.outcomeTick) {
                    try? await Task.sleep(nanoseconds: UInt64(CheinUndo.window * 1_000_000_000))
                    model.outcome = nil
                }
        }
    }
}

struct L19DialogCard: View {
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        if let dialog = model.dialog {
            ZStack {
                CheinColor.settingsGround.opacity(0.55)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                L19Card {
                    L19Text(text: dialog.title.text(lang), style: .title3, weight: .semibold)
                    L19Text(text: dialog.message.text(lang), style: .body, color: CheinColor.textSecondary)
                    CheinButton(dialog.confirm.text(lang), haptic: .success) {
                        model.confirmDialog()
                    }
                    if !dialog.cancel.zh.isEmpty || !dialog.cancel.en.isEmpty {
                        CheinButton(dialog.cancel.text(lang), kind: .secondary) {
                            model.cancelDialog()
                        }
                    }
                }
                .padding(CheinSpace.side)
            }
        }
    }
}

struct L19Mask: View {
    let message: String
    var primary: String?
    var primaryAction: (() -> Void)?
    var secondary: String?
    var secondaryAction: (() -> Void)?
    var back: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            CheinColor.settingsGround.ignoresSafeArea()
            L19Card {
                L19Text(text: message, style: .body, align: .center)
                if let primary, let primaryAction {
                    CheinButton(primary, action: primaryAction)
                }
                if let secondary, let secondaryAction {
                    CheinButton(secondary, kind: .secondary, action: secondaryAction)
                }
            }
            .padding(CheinSpace.side)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            CheinBackButton(action: back)
                .padding(CheinSpace.side)
        }
    }
}

struct L19Handoff: View {
    let pageID: String
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            L19TopBar(title: L19Games.title(for: pageID), back: { model.back() })
            L19Card {
                L19Text(text: L19Copy.handoffNote.text(lang))
                L19Text(text: CheinLink.to(pageID), style: .footnote, color: CheinColor.textSecondary)
            }
            .padding(CheinSpace.side)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .cheinGround(.content)
    }
}

struct L19HUD: View {
    let title: String
    var confirmBack: Bool = true
    @EnvironmentObject private var model: L19Session
    @Environment(\.cheinLang) private var lang

    var body: some View {
        VStack(alignment: .leading, spacing: CheinSpace.side) {
            HStack(spacing: CheinSpace.side) {
                CheinBackButton {
                    if confirmBack {
                        model.ask(.leaveStory, title: L19Copy.leaveTitle, message: L19Copy.leaveMessage, confirm: L19Copy.backToThemes, cancel: L19Copy.stay)
                    } else {
                        model.back()
                    }
                }
                L19Text(text: title, style: .footnote, weight: .semibold)
                    .layoutPriority(1)
                L19IconButton(system: "music.note", label: L19Copy.music.text(lang)) {
                    model.sheet = .music
                    model.pulse()
                }
            }
            HStack(spacing: CheinSpace.side) {
                Spacer(minLength: 0)
                Button {
                    model.sheet = .record
                    model.pulse()
                } label: {
                    Text("\(model.doneStops.count)/\(model.theme.orderedStops.count)")
                        .font(.chein(.footnote, weight: .semibold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
                L19IconButton(system: "bag", label: L19Copy.bag.text(lang)) {
                    model.sheet = .bag
                    model.pulse()
                }
                Button {
                    model.sheet = .guide
                    model.pulse()
                } label: {
                    Text(L19Copy.catMark.text(lang))
                        .font(.chein(.footnote, weight: .bold))
                        .foregroundStyle(CheinColor.textPrimary)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, CheinSpace.side)
                        .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(L19Copy.hearCat.text(lang)))
                L19IconButton(system: "ellipsis", label: L19Copy.tools.text(lang)) {
                    model.sheet = .tools
                    model.pulse()
                }
            }
        }
        .padding(CheinSpace.side)
        .background(
            LinearGradient(
                colors: [CheinColor.ground.opacity(0.92), CheinColor.ground.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}

enum L19Media {
    static let stills = ["ch-9914611", "ch-9914612", "ch-9914613"]
    static let map = "map-9914601-dark"

    static func still(_ index: Int) -> String {
        stills[abs(index) % stills.count]
    }

    static func file(_ name: String) -> URL? {
        locate("proto/assets/gameplay/\(name).jpg")
    }

    static func locate(_ relative: String) -> URL? {
        let starts = [
            URL(fileURLWithPath: #filePath).deletingLastPathComponent(),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath),
        ]
        for start in starts {
            var directory = start
            for _ in 0..<8 {
                let candidate = directory.appendingPathComponent(relative)
                if FileManager.default.fileExists(atPath: candidate.path) { return candidate }
                directory.deleteLastPathComponent()
            }
        }
        return nil
    }
}

struct L19Photo: View {
    let name: String

    var body: some View {
        ZStack {
            CheinColor.surface
            shot
        }
        .clipped()
    }

    @ViewBuilder
    private var shot: some View {
        #if canImport(UIKit)
        if let url = L19Media.file(name), let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image).resizable().scaledToFill()
        }
        #elseif canImport(AppKit)
        if let url = L19Media.file(name), let image = NSImage(contentsOf: url) {
            Image(nsImage: image).resizable().scaledToFill()
        }
        #endif
    }
}

struct L19BottomFade: View {
    var body: some View {
        LinearGradient(
            colors: [CheinColor.settingsGround.opacity(0), CheinColor.settingsGround],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

extension L19Look {
    var previewFill: Color {
        switch background {
        case "plain": return CheinColor.settingsGround
        case "map": return CheinColor.secondaryFill
        case "cover": return CheinColor.surface
        default:
            return family == "paper" ? CheinColor.primaryFill : CheinColor.ground
        }
    }

    var previewInk: Color {
        family == "paper" && background == "auto" ? CheinColor.primaryText : CheinColor.textPrimary
    }
}
