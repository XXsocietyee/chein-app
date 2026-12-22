import Foundation
import SwiftUI
import CheinDesign
import CheinRoute

// 地点卡 · C3 谁来过 (ui-1 play-modules, design/ui1-1222 section C).
// `POST /api/roam/shop/visitors` (sourceType 1 = roam point) through `Core/RoamPlayerExtrasService.visitors(for:)`,
// the same read the mini-program's roam card makes. At most 5 pictures plus the total. 0 people or an error: no
// module, and the rest of the card is unaffected. Only for a place that has a roam source id (`roam` param).

extension PlaceCardPlace.Key {
    /// Roam point id (`_roamId`, visitors `sourceType` 1). Only then 谁来过 can show.
    public static let roam = "roam"
}

/// What the module draws: http(s) faces (at most five) and the server's total.
public struct PlaceCardVisitors: Equatable, Sendable {
    public static let faceMax = 5
    public let faces: [URL]
    public let total: Int

    /// Nil for 0 people (or a negative total): no module.
    public init?(faces: [URL], total: Int) {
        guard total > 0 else { return nil }
        self.faces = Array(faces.filter { $0.scheme == "https" || $0.scheme == "http" }.prefix(Self.faceMax))
        self.total = total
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
    let roamID: Int?
    /// Previews / CheinHost only; a live sheet passes nil and reads through `PlaceCardVisitorsData`.
    var fixture: PlaceCardVisitors? = nil
    @State private var loaded: PlaceCardVisitors?
    @ScaledMetric(relativeTo: .subheadline) private var face: CGFloat = 32
    @Environment(\.cheinLang) private var lang

    private var shown: PlaceCardVisitors? { fixture ?? loaded }

    var body: some View {
        Group {
            if let shown {
                HStack(spacing: CheinSpace.side + 2) {
                    if !shown.faces.isEmpty {
                        HStack(spacing: -8) {
                            ForEach(Array(shown.faces.enumerated()), id: \.offset) { _, url in
                                AsyncImage(url: url) { image in
                                    image.resizable().aspectRatio(contentMode: .fill)
                                } placeholder: {
                                    PlaceCardInk.fill
                                }
                                .frame(width: face, height: face)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(PlaceCardInk.sheet, lineWidth: 2))
                            }
                        }
                        .accessibilityHidden(true)
                    }
                    Text(shown.label.text(lang))
                        .font(.chein(.subhead))
                        .monospacedDigit()
                        .foregroundStyle(PlaceCardInk.label)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, PlaceCardMetric.side)
                .padding(.top, PlaceCardMetric.factsTop - 2)
                .accessibilityElement(children: .combine)
            }
        }
        .task(id: roamID) { await load() }
    }

    private func load() async {
        loaded = nil
        guard fixture == nil, let roamID, roamID > 0,
              let data = CheinData.resolve(PlaceCardVisitorsData.self) else { return }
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
/// Preview / CheinHost sample only (never in a release build): four faces of twelve, as on the phone.
enum PlaceCardVisitorsSamples {
    static let twelve = PlaceCardVisitors(
        faces: (1...4).compactMap { URL(string: "https://example.invalid/face/\($0).jpg") }, total: 12
    )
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
