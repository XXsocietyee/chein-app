import Foundation
import SwiftUI
import CheinDesign
import CheinRoute
import CheinAssets

// 地点卡 · C3 谁来过 (ui-1 play-modules, design/ui1-1222 section C).
// `POST /api/roam/shop/visitors` (sourceType 1 = roam point) through `Core/RoamPlayerExtrasService.visitors(for:)`,
// the same read the mini-program's roam card makes. At most 5 pictures plus the total. 0 people or an error: no
// module, and the rest of the card is unaffected. Only for a place that has a roam source id (`roam` param).

extension PlaceCardPlace.Key {
    /// Roam point id (`_roamId`, visitors `sourceType` 1). Only then 谁来过 can show.
    public static let roam = "roam"
}

/// What the module draws: https faces (at most five; iOS blocks plain http) and the server's total.
/// A disc without a picture shows the first letter of the visitor's name (proto `zz-visitors.js` `.plc-fcs i`),
/// when a name is known; the live read sends pictures only.
public struct PlaceCardVisitors: Equatable, Sendable {
    public static let faceMax = 5
    public let faces: [URL]
    /// Visitors' names, in the same order as the discs; empty when the server sent none.
    public let names: [String]
    public let total: Int

    /// Nil for 0 people (or a negative total): no module.
    public init?(faces: [URL], total: Int, names: [String] = []) {
        guard total > 0 else { return nil }
        self.faces = Array(faces.filter { $0.scheme == "https" }.prefix(Self.faceMax))
        self.names = Array(names.compactMap { PlaceCardPlace.clean($0) }.prefix(Self.faceMax))
        self.total = total
    }

    /// One disc: its picture, else the first letter of the name; neither → a plain disc.
    struct Disc: Equatable {
        let picture: URL?
        let letter: String?
    }

    /// The discs to draw, at most five.
    var discs: [Disc] {
        let count = min(Self.faceMax, max(faces.count, names.count))
        return (0..<count).map { i in
            Disc(
                picture: i < faces.count ? faces[i] : nil,
                letter: i < names.count ? names[i].first.map { String($0).uppercased() } : nil
            )
        }
    }

    var label: CheinCopy { CheinCopy(zh: "\(total) 人来过", en: total == 1 ? "1 person was here" : "\(total) people were here") }
}

/// The app registers the live read it already has with `CheinData.register(PlaceCardVisitorsData.self, …)`.
/// Without it (or signed out) the module is left out.
@MainActor
public protocol PlaceCardVisitorsData: AnyObject {
    /// Nil on 0 people, a failed read or no session; never throws into the card.
    func visitors(roamID: Int) async -> PlaceCardVisitors?
}

@MainActor
public final class PlaceCardVisitorsLive: PlaceCardVisitorsData {
    private let load: @MainActor (Int) async -> PlaceCardVisitors?

    public init(load: @escaping @MainActor (Int) async -> PlaceCardVisitors?) {
        self.load = load
    }

    public func visitors(roamID: Int) async -> PlaceCardVisitors? { await load(roamID) }
}

/// `.fcs`: overlapping 32 pt faces with a 2 pt ring in the sheet colour, then 「12 人来过」.
struct PlaceCardVisitorsRow: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let roamID: Int?
    /// Previews / CheinHost only; a live sheet passes nil and reads through `PlaceCardVisitorsData`.
    var fixture: PlaceCardVisitors? = nil
    @State private var loaded: PlaceCardVisitors?
    @ScaledMetric(relativeTo: .subheadline) private var face: CGFloat = 32
    @Environment(\.cheinLang) private var lang

    private var shown: PlaceCardVisitors? { fixture ?? loaded }

    var body: some View {
        // The loader sits on a view that is always there: a `.task` on a Group that is still empty never runs,
        // so 谁来过 stayed empty for ever (std-roam-1223, review of batch 25).
        VStack(spacing: 0) {
            Color.clear
                .frame(height: 0)
                .accessibilityHidden(true)
                .task(id: roamID) { await load() }
            if let shown {
                // At the accessibility sizes the count stands under the faces, not one character per line beside them.
                (typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: CheinRadius.xs))
                    : AnyLayout(HStackLayout(spacing: CheinSpace.side + 2))) {
                    if !shown.discs.isEmpty {
                        HStack(spacing: -8) {
                            ForEach(Array(shown.discs.enumerated()), id: \.offset) { _, disc in
                                discView(disc)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    Text(shown.label.text(lang))
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(PlaceCardInk.label)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, PlaceCardMetric.side)
                .padding(.top, PlaceCardMetric.factsTop - 2)
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// The letter sits under the picture, so it shows while the picture loads and when it fails.
    private func discView(_ disc: PlaceCardVisitors.Disc) -> some View {
        ZStack {
            PlaceCardInk.fill
            if let letter = disc.letter {
                Text(letter)
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(PlaceCardInk.ink)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            if let url = disc.picture {
                // The shared remote picture (retries a cancelled load); its stand-in is clear, so the letter shows.
                CheinRemotePicture(url: url) { _ in Color.clear }
            }
        }
        .frame(width: face, height: face)
        .clipShape(Circle())
        .overlay(Circle().stroke(PlaceCardInk.sheet, lineWidth: 2))
    }

    private func load() async {
        loaded = nil
        guard fixture == nil, let roamID, roamID > 0,
              let data = l03Live(PlaceCardVisitorsData.self) else { return }
        let result = await data.visitors(roamID: roamID)
        if Task.isCancelled { return }
        loaded = result
    }
}

extension PlaceCardPlace {
    /// `roam` page param → roam point id; nil without one (no module).
    static func roamID(_ params: [String: String]) -> Int? {
        params[Key.roam].flatMap(Int.init).flatMap { $0 > 0 ? $0 : nil }
    }
}

#if DEBUG
/// Preview / CheinHost sample only (never in a release build): four letter discs of twelve, as the HTML draws them
/// (proto `zz-visitors.js` SAMPLE: no pictures of real people).
enum PlaceCardVisitorsSamples {
    static let twelve = PlaceCardVisitors(faces: [], total: 12, names: ["柚", "周", "南", "陈"])
}

#Preview("谁来过") {
    VStack {
        PlaceCardVisitorsRow(roamID: 3, fixture: PlaceCardVisitorsSamples.twelve)
        PlaceCardVisitorsRow(roamID: 3, fixture: PlaceCardVisitors(faces: [], total: 1))
    }
    .padding(.vertical)
    .background(PlaceCardInk.sheet)
    .environment(\.colorScheme, .dark)
}
#endif
