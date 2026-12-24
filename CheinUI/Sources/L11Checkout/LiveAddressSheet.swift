import SwiftUI
import CheinDesign
import CheinRoute

/// The meeting-point sheet of the live event page and the live sign-up, with the shared map rows of #1030
/// (`CheinMapApp`: 苹果地图, 高德地图 and 腾讯地图 when installed, 复制地址), as `L02MCAddressSheet` does.
/// Without a usable address the sheet shows the place and no map rows. Only the place goes out, never the player's position.
public struct L11LiveAddressSheet: View {
    @Environment(\.cheinLang) private var lang
    private let name: String
    private let address: String
    /// The event's own point (`summary.hasValidCoordinates`), so the map opens the place itself; nil searches the text.
    private let point: CheinMapPoint?
    private let onClose: () -> Void
    /// Asked once when the sheet appears (never while drawing); the pictures show all three rows.
    @State private var apps: [CheinMapApp] = [.apple]
    /// The one outcome line: 地址已复制, or 无法打开… when the system refused to open the app.
    @State private var outcome: String?
    @State private var taps = 0

    public init(name: String, address: String, point: CheinMapPoint? = nil, onClose: @escaping () -> Void) {
        self.name = name
        self.address = address
        self.point = point
        self.onClose = onClose
    }

    /// The text the rows use; nil hides every map row (ui-3: no usable address, no map rows).
    var usableAddress: String? { Self.usable(address: address) }

    static func usable(address: String) -> String? { CheinMapApp.usable(address) }

    public var body: some View {
        CheinSheetRoot {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "mappin")
                        .accessibilityHidden(true)
                    Text(usableAddress ?? CheinCopy(zh: "暂无地址", en: "No address yet").text(lang))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.chein(.footnote))
                .foregroundStyle(CheinPaper.ink2)
                .padding(.horizontal, CheinPaperMetric.side + 4)
                .padding(.bottom, 12)
                if let text = usableAddress {
                    CheinPaperList {
                        ForEach(Array(apps.enumerated()), id: \.element) { index, app in
                            CheinPaperRow(app.title.text(lang), separator: index == 0 ? nil : 70, minHeight: 56,
                                          titleWeight: .semibold, action: { open(app) }) {
                                CheinPaperLeadIcon(Self.symbol(app))
                            }
                        }
                        CheinPaperRow(CheinCopy(zh: "复制地址", en: "Copy address").text(lang), chevron: false,
                                      separator: 70, minHeight: 56, titleWeight: .semibold, action: { copy(text) }) {
                            CheinPaperLeadIcon("doc.on.doc")
                        }
                    }
                }
                if let outcome {
                    Text(outcome)
                        .font(.chein(.footnote))
                        .foregroundStyle(CheinPaper.ink3)
                        .padding(.horizontal, CheinPaperMetric.side + 4)
                        .padding(.top, 8)
                        .accessibilityAddTraits(.updatesFrequently)
                }
            }
            .padding(.bottom, CheinSpace.side)
            .cheinSheetBody()
            // ui-3: the title is 集合点 and the line is the address, so the address is not said twice. The map apps
            // still get the place as `name`.
            .cheinSheetBar(CheinCopy(zh: "集合点", en: "Meeting point").text(lang), close: onClose)
        }
        .cheinHaptic(.light, trigger: taps)
        .onAppear { apps = CheinData.samplesAllowed ? CheinMapApp.allCases : CheinMapApp.installed() }
    }

    private static func symbol(_ app: CheinMapApp) -> String {
        switch app {
        case .apple: return "map"
        case .amap: return "point.topleft.down.to.point.bottomright.curvepath"
        case .tencent: return "safari"
        }
    }

    private func open(_ app: CheinMapApp) {
        Task { @MainActor in
            guard await !app.open(name: name, address: address, point: point) else { return }
            outcome = app.failure.text(lang)
        }
    }

    private func copy(_ text: String) {
        // The address shown above, written before the line says it was copied.
        CheinShareTargets.copy(text)
        taps += 1
        outcome = CheinCopy(zh: "地址已复制", en: "Address copied").text(lang)
    }
}
