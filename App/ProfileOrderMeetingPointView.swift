import SwiftUI

/// Meeting-point row on a player order.
/// Live block: `chengyinhub-xcx/subpackageMember/components/cy/scene-member-order-detail`
/// (`index.wxml` 集合点 orow, `openMeetingPoint`). A tap opens the system map when both
/// coordinates are usable, and otherwise shows the same info toast. No review sheet.
@MainActor struct ProfileOrderMeetingPointHost<Content: View>: View {
    let order: ProfileOrder
    let requestedID: Int
    let reader: any ProfileReading
    let open: @MainActor (PlatformMapDestination) async -> Bool
    let content: (ProfileOrderMeetingPointEntry) -> Content
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: ProfileOrderMeetingPointModel
    @State private var coordinateToast: String?
    private var context: ProfileOrderMeetingPointContext? {
        .capture(order: order, requestedID: requestedID, reader: reader)
    }
    init(order: ProfileOrder, requestedID: Int, reader: any ProfileReading,
         open: (@MainActor (PlatformMapDestination) async -> Bool)? = nil,
         @ViewBuilder content: @escaping (ProfileOrderMeetingPointEntry) -> Content) {
        self.order = order; self.requestedID = requestedID; self.reader = reader
        self.open = open ?? NativePlatformMapOpener().open
        self.content = content
        _model = State(initialValue: .init(context: .capture(order: order, requestedID: requestedID, reader: reader)))
    }
    var body: some View {
        content(ProfileOrderMeetingPointEntry(order: order, model: model, current: { context },
            open: open, coordinateToast: $coordinateToast))
        .cyToast(verbatimMessage: $coordinateToast, tone: .info, duration: 2)
        .onAppear { model.appear(current: context, sceneActive: scenePhase == .active) }
        .onDisappear { model.disappear() }
        .onChange(of: context) { _, _ in model.retire() }
        .onChange(of: scenePhase) { _, phase in model.sceneChanged(active: phase == .active, current: context) }
    }
}

@MainActor struct ProfileOrderMeetingPointEntry: View {
    let order: ProfileOrder
    let model: ProfileOrderMeetingPointModel
    let current: @MainActor () -> ProfileOrderMeetingPointContext?
    let open: @MainActor (PlatformMapDestination) async -> Bool
    @Binding var coordinateToast: String?
    @Environment(\.locale) private var locale

    var body: some View {
        if let row = ProfileOrderMeetingPointRow.make(order: order, locale: locale) {
            Button { tap(row) } label: {
                HStack(alignment: .top, spacing: CYDS.Space.x3) {
                    Text("集合点")
                        .cyText(.label)
                        .foregroundStyle(CYColor.textSecondary)
                        .fixedSize(horizontal: true, vertical: true)
                    Text(verbatim: row.text)
                        .cyText(.label)
                        .foregroundStyle(row.linked ? CYColor.infoText : CYColor.textPrimary)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, CYDS.Space.x3)
                .contentShape(Rectangle())
            }
            .buttonStyle(ProfileOrderMeetingPointPress())
            .accessibilityIdentifier("profile.orderMap.open")
        }
    }

    private func tap(_ row: ProfileOrderMeetingPointRow) {
        guard row.canOpen else {
            coordinateToast = locale.pick("集合点坐标未配置", "Meeting point coordinates are not set")
            return
        }
        model.prepare(current: current())
        guard let review = model.review else { return }
        Task { await model.confirm(review, current: current, open: open) }
    }
}

/// Live `meetingPointDisplayText` / `meetingPointCoordinateMissing` / `openMeetingPoint`.
/// `purchaseKind == 3` is the explore order. A null kind falls back to entitlement chapter ids
/// in the mini program; this order value does not carry that list, so the row stays the named line.
private struct ProfileOrderMeetingPointRow {
    let text: String
    let linked: Bool
    let canOpen: Bool

    static func make(order: ProfileOrder, locale: Locale) -> Self? {
        let name = order.meetingPoint ?? ""
        let latitude = order.gatherLatitude
        let longitude = order.gatherLongitude
        let finite = latitude?.isFinite == true && longitude?.isFinite == true
        let missing = order.purchaseKind == 3 && !finite
        let display = missing
            ? ((name.isEmpty ? locale.pick("集合点待补充", "Meeting point to be added") : name)
                + " · " + locale.pick("坐标待补充", "Coordinates to be added"))
            : name
        guard !display.isEmpty else { return nil }
        let linked = !missing
        let text = linked ? display + " · " + locale.pick("查看", "View") : display
        let canOpen = Self.usable(latitude) && Self.usable(longitude)
        return .init(text: text, linked: linked, canOpen: canOpen)
    }

    /// `if (!lat || !lng)`: missing, non-finite, and zero all refuse `wx.openLocation`.
    private static func usable(_ value: Double?) -> Bool {
        guard let value, value.isFinite, value != 0 else { return false }
        return true
    }
}

/// Live `.cy-pressed { opacity: .88 }`: fade only, no shift.
private struct ProfileOrderMeetingPointPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.88 : 1)
    }
}

@MainActor extension ProfileOrderMeetingPointModel {
    func presentation(for offered: ProfileOrderMeetingPointReview?,
        current: @escaping @MainActor () -> ProfileOrderMeetingPointContext?) -> Binding<ProfileOrderMeetingPointReview?> {
        Binding(get: {
            guard let offered, self.owns(offered, current: current()) else { return nil }
            return offered
        }, set: { value in
            if value == nil, let offered { self.cancel(id: offered.id) }
        })
    }
}
