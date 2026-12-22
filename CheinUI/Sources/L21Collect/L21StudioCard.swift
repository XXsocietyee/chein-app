import CheinDesign
import CoreGraphics
import CoreTransferable
import Foundation
import SwiftUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif

// MARK: - sc-make (L21Studio): the black card on the counter
//
// One view, drawn on the page and rendered once more with `ImageRenderer` at paper size for 打印这张卡 (system print
// panel) and for the system share sheet (PDF). The six characters exist only after the review said yes; in review the
// same card carries 审核中 and no code.

/// The neutral greys of the drawing (black, white and grey only). The merchant palette of the kit is paper-toned, so
/// the page keeps its own ground and cards here; see `## Needs from the kit` in the PR.
enum L21StudioInk {
    static let ground = Color(white: 0.953)
    static let card = Color.white
    static let ink = Color(white: 0.067)
    static let soft = Color(white: 0.42)
    static let track = Color(white: 0.84)
    static let mark = Color(white: 0.86)
    static let cardTop = Color(white: 0.115)
    static let cardBottom = Color(white: 0.043)
    static let cardSoft = Color(white: 0.63)
}

struct L21StudioCard: View {
    enum Face: Equatable {
        /// In review: no code, 审核中.
        case review
        /// On the counter: the six characters.
        case code(String)
        /// Paused or retired: grey, no code.
        case off
    }

    let name: String
    let picture: CGImage?
    let face: Face
    var printing = false

    @Environment(\.cheinLang) private var lang
    private func t(_ zh: String, _ en: String) -> String { lang == .en ? en : zh }

    var body: some View {
        VStack(spacing: 4) {
            Group {
                if let picture {
                    Image(decorative: picture, scale: 1)
                        .resizable()
                        .scaledToFit()
                } else {
                    Image(systemName: "cube")
                        .font(.chein(.largeTitle))
                        .foregroundStyle(L21StudioInk.cardSoft)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 150)
            .padding(.top, 10)
            Text(name)
                .font(.chein(.title3, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(t("打开城瘾，在店里找到它", "Open Chein and find it in the shop"))
                .font(.chein(.footnote))
                .foregroundStyle(L21StudioInk.cardSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            switch face {
            case .code(let code):
                HStack(spacing: 5) {
                    ForEach(Array(code.enumerated()), id: \.offset) { _, letter in
                        Text(String(letter))
                            .font(.chein(.title2, weight: .bold).monospaced())
                            .foregroundStyle(.black)
                            .frame(minWidth: 31, minHeight: 41)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                }
                .padding(.top, 16)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(t("柜台码 ", "Counter code ") + code.map(String.init).joined(separator: " ")))
            case .review:
                Text(t("审核中", "In review"))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .overlay(Capsule().strokeBorder(Color(white: 0.23)))
                    .padding(.top, 16)
            case .off:
                EmptyView()
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 22)
        .frame(width: 238)
        .background(
            LinearGradient(colors: [L21StudioInk.cardTop, L21StudioInk.cardBottom], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 26, style: .continuous)
        )
        .grayscale(face == .off ? 1 : 0)
        .opacity(face == .off && !printing ? 0.45 : 1)
        .accessibilityElement(children: .combine)
    }
}

/// The printed card: one A6 page (105 × 148 mm), the card centred and scaled up, rendered once with `ImageRenderer`.
enum L21StudioPrint {
    static let paper = CGSize(width: 105 * 72 / 25.4, height: 148 * 72 / 25.4)

    /// What the printed and shared card depends on.
    static func key(face: L21StudioCard.Face, hasPicture: Bool, lang: CheinLang) -> String {
        let code: String
        switch face {
        case .code(let value): code = value
        case .review: code = "review"
        case .off: code = "off"
        }
        return [code, hasPicture ? "picture" : "-", lang.rawValue].joined(separator: "|")
    }

    @MainActor static func page(name: String, picture: CGImage?, code: String, lang: CheinLang) -> some View {
        L21StudioCard(name: name, picture: picture, face: .code(code), printing: true)
            .environment(\.cheinLang, lang)
            .scaleEffect(1.12)
            .frame(width: paper.width, height: paper.height)
            .background(Color.white)
            .environment(\.dynamicTypeSize, .large)
            .environment(\.colorScheme, .light)
    }

    /// A one-page PDF at paper size (vector text, the picture as it is).
    @MainActor static func pdf(name: String, picture: CGImage?, code: String, lang: CheinLang) -> Data? {
        let renderer = ImageRenderer(content: page(name: name, picture: picture, code: code, lang: lang))
        renderer.proposedSize = ProposedViewSize(width: paper.width, height: paper.height)
        let out = NSMutableData()
        var made = false
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let consumer = CGDataConsumer(data: out as CFMutableData),
                  let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
            made = true
        }
        return made ? out as Data : nil
    }

    /// Opens the system print panel. False where printing does not exist (macOS build, simulator without printers).
    @MainActor @discardableResult
    static func present(_ pdf: Data, jobName: String) -> Bool {
        #if canImport(UIKit) && os(iOS)
        guard UIPrintInteractionController.isPrintingAvailable else { return false }
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .general
        info.jobName = jobName
        let controller = UIPrintInteractionController.shared
        controller.printInfo = info
        controller.printingItem = pdf
        controller.present(animated: true, completionHandler: nil)
        return true
        #else
        return false
        #endif
    }
}

/// The same page as a PDF for the system share sheet (存成 PDF, AirDrop, 打印 from there too).
struct L21StudioCardFile: Transferable, Sendable {
    let pdf: Data
    let name: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { file in file.pdf }
            .suggestedFileName("柜台卡.pdf")
    }
}
