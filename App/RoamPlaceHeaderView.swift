import SwiftUI

/// Place / checkpoint header on the roam item sheet.
/// Live `scene-roam-poi-detail` poi-section (de13d8e3): the address, then 官方据点 · 免费地点挑战
/// when the pin is not a merchant. Offline reads 节点已下线，保留历史记录; a finished challenge reads 挑战已完成.
/// The capsule row is the sheet's own actions. 收藏 and 导航 stay on the rows under this header.
enum RoamPlaceLiveStatus: Equatable {
    case unpublished, completed, open

    var symbol: String {
        switch self {
        case .unpublished: return "eye.slash"
        case .completed: return "checkmark.seal.fill"
        case .open: return "flag.checkered"
        }
    }
    var tint: Color {
        switch self {
        case .unpublished: return CYColor.warningText
        case .completed: return CYColor.successText
        case .open: return CYColor.brand
        }
    }
}

struct RoamPlaceHeaderView<Actions: View>: View {
    let name: String
    /// Kept so the sheet can keep passing the map item's filter label. The live header does not print it.
    let kind: LocalizedStringKey
    /// Map pin symbol from the sheet. A storefront is a merchant and does not wear the official-spot line.
    let symbol: String
    let area: String?
    let status: RoamPlaceLiveStatus
    let actions: Actions

    init(name: String, kind: LocalizedStringKey, symbol: String, area: String?, status: RoamPlaceLiveStatus,
         @ViewBuilder actions: () -> Actions) {
        self.name = name; self.kind = kind; self.symbol = symbol; self.area = area; self.status = status
        self.actions = actions()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            VStack(alignment: .leading, spacing: CYSpacing.xs) {
                Text(verbatim: displayName).cyText(.sheetTitle).foregroundStyle(CYColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if let address {
                    Text(verbatim: address).cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if symbol != "storefront" {
                    G8JS.text("g8js.poi.role").cyText(.bodyCompact).foregroundStyle(CYColor.textSecondary)
                }
                if status != .open {
                    statusLine.accessibilityIdentifier("roam.place.status")
                }
            }
            .accessibilityElement(children: .combine)
            // P12: English labels are longer; the row scrolls instead of squeezing or wrapping capsules.
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: CYSpacing.sm) { actions }
                    .padding(.vertical, 2)
            }
            .accessibilityIdentifier("roam.place.actions")
        }
        .padding(.vertical, CYSpacing.xs)
    }

    /// Live node title fallback `templateTitle || name || '—'`.
    private var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "—" : trimmed
    }

    /// `poi-section` address (`node.merchantAddress` for a live node). Hidden when the place has none.
    private var address: String? {
        guard let area else { return nil }
        let trimmed = area.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// An open node has no extra status chip on the live card. Offline and finished nodes use the live sentence.
    @ViewBuilder private var statusLine: some View {
        switch status {
        case .completed:
            Label { G8JS.text("g8js.poi.primary.completed") } icon: { Image(systemName: status.symbol) }
                .cyText(.bodyMedium).foregroundStyle(status.tint)
        case .unpublished:
            Label { G8JS.text("g8js.poi.offline") } icon: { Image(systemName: status.symbol) }
                .cyText(.bodyMedium).foregroundStyle(status.tint)
        case .open:
            EmptyView()
        }
    }
}
