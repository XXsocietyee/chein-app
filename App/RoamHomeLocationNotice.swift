import SwiftUI

/// Mini-program roam home `intro-permission` (B03): 需要定位才能开始漫游 / 定位没打开，漫游看不到你在哪 / 去设置,
/// above the 开始漫游 cards. It reads the static OS status only (no prompt, no manager, no GPS) and appears only when
/// location is denied, restricted or switched off. An undecided or unread status shows nothing.
@MainActor struct RoamHomeLocationNotice: View {
    @StateObject private var model: RoamLocationSettingsModel
    @Environment(\.scenePhase) private var scenePhase
    init(provider: any RoamLocationSettingsProviding) {
        _model = StateObject(wrappedValue: RoamLocationSettingsModel(provider: provider))
    }
    static func blocksRoaming(_ snapshot: RoamLocationSettingsSnapshot) -> Bool {
        !snapshot.servicesEnabled || snapshot.authorization == .denied || snapshot.authorization == .restricted
    }
    private var blocked: Bool {
        if case .loaded(let snapshot) = model.state.phase { return Self.blocksRoaming(snapshot) }
        return false
    }
    var body: some View {
        ZStack {
            Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
            if blocked {
                CYEmptyState(systemImage: "lock", "u10.roam.permission.title",
                             detail: "u10.roam.permission.sub",
                             messageIdentifier: "roam.home.permission",
                             actionTitle: "u10.roam.permission.settings",
                             actionIdentifier: "roam.home.permission.settings",
                             actionStyle: .primary,
                             kind: .location) {
                    guard !model.state.isOpeningSettings else { return }
                    model.openSettings()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear { if scenePhase == .active { model.activate() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.activate() } else { model.suspend() }
        }
        .onDisappear { model.suspend() }
    }
}

/// cloud-1205 onboarding: the Apple-Maps-style pill on the roam map. When location is denied, restricted or switched
/// off, the map says so in one small capsule that opens the app's Settings page. Same static status read as the
/// notice above (no prompt, no manager, no GPS); an undecided or unread status shows nothing.
@MainActor struct RoamMapLocationOffPill: View {
    @StateObject private var model: RoamLocationSettingsModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.locale) private var locale
    init(provider: any RoamLocationSettingsProviding) {
        _model = StateObject(wrappedValue: RoamLocationSettingsModel(provider: provider))
    }
    private var blocked: Bool {
        if case .loaded(let snapshot) = model.state.phase { return RoamHomeLocationNotice.blocksRoaming(snapshot) }
        return false
    }
    var body: some View {
        ZStack(alignment: .leading) {
            Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
            if blocked {
                Button {
                    guard !model.state.isOpeningSettings else { return }
                    model.openSettings()
                } label: {
                    // "Location is off" / 定位已关闭: the denied primer's own title (`CYPermissionPrimerContent`).
                    Label {
                        Text(verbatim: CYPermissionPrimerContent.locationDenied(locale: locale).title)
                    } icon: {
                        Image(systemName: "location.slash")
                    }
                        .cyText(.label, weight: .semibold)
                        .foregroundStyle(CYDS.Tone.text)
                        .padding(.horizontal, CYDS.Space.x3)
                        .frame(minHeight: CYSpacing.minTouchTarget)
                        .background(CYDS.Tone.card, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityHint(Text("nativeR2.mapHome.location.openSettings"))
                .accessibilityIdentifier("roam.mapHome.location.pill")
            }
        }
        .onAppear { if scenePhase == .active { model.activate() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.activate() } else { model.suspend() }
        }
        .onDisappear { model.suspend() }
    }
}
