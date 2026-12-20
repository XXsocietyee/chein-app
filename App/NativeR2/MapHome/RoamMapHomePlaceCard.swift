import SwiftUI
import MapKit
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// The Maps place card, pushed in the sheet when a marker or a 附近 row is tapped: header, action button
/// row, photo, then `LabeledContent` details. It reads nothing itself: it shows the facts the pin's read
/// already returned. The state-driven primary button opens the same page the old roam root opened
/// (`RoamItemDetailView` / activity / topic / team), so every POI rule (`RoamPOIActionModel`) stays there.
@MainActor struct RoamMapHomePlaceCard: View {
    let pin: RoamMapHomePin
    @Bindable var model: RoamMapHomeModel
    let dependencies: RoamMapHomeDependencies
    @State private var externalMaps: PlatformExternalMaps?
    @State private var confirmingDirections = false
    /// MP roam-place-card rating cell: `/api/city/nodes/{id}` averageRating / ratingCount; a failed read shows 「—」.
    @State private var rating: String?
    @State private var ratingFailed = false
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    private struct CardAction {
        let titleKey: LocalizedStringKey
        let systemImage: String
        var disabled = false
        let identifier: String
        let run: () -> Void
    }

    /// a11y-dt r3: a failed rating read shows "—"; VoiceOver says "Rating Unknown" / "评分 未知", not "dash".
    private var ratingSpoken: Text {
        let unknown = String(localized: LocalizedStringResource("growth.unknownValue", locale: locale))
        let value: String = rating ?? unknown
        return Text("nativeR2.mapHome.card.rating \(value)")
    }

    var body: some View {
        List {
            // MP roam-place-card (`rpc__hero`) + P45: the photo hero comes first, then the name, kind, address and fact line.
            if case .activity(let card) = pin.payload {
                // MP entry-sheet activity summary: the cover, or the shared route illustration when it has none.
                Section {
                    RoamEntryCover(source: card.activity.coverURL)
                        .frame(height: 160)
                        .listRowInsets(EdgeInsets())
                }
            } else if let url = pin.imageURL {
                Section {
                    CYAsyncImage(url: url) { phase in
                        if let image = phase.image {
                            image.resizable().scaledToFill()
                        } else if phase.error != nil {
                            Image(systemName: "photo").font(.largeTitle).foregroundStyle(.secondary)
                        } else {
                            CYColor.skeletonBase
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    .clipped()
                    .listRowInsets(EdgeInsets())
                    .accessibilityLabel(Text("nativeR2.mapHome.card.photo"))
                }
            }
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: pin.title)
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    // P45: the kind reads as a chip under the name.
                    Text(pin.kindKey)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.fill.tertiary, in: .capsule)
                        .accessibilityIdentifier("roam.mapHome.card.kind")
                    // MP `pc-demo`: a seeded example point says so before anything else, so nobody walks to it.
                    if pin.isDemo {
                        Label("nativeR2.mapHome.demo.card", systemImage: "eye")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CYColor.warningText)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("roam.mapHome.card.demo")
                    }
                    // MP `rpc__addr`: the address sits under the name, before the rating / distance row.
                    if let address = pin.address, !address.isEmpty {
                        Text(verbatim: address)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    // a11y-dt r3: at accessibility sizes the facts go one per line (same order), without the dots.
                    let factsLayout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                        : AnyLayout(HStackLayout(spacing: 4))
                    factsLayout {
                        // MP rpc__row: rating first, then distance.
                        if rating != nil || ratingFailed {
                            Label {
                                Text(verbatim: rating ?? "—").accessibilityLabel(PageTemplateVoiceOver.spoken(optional: rating)).monospacedDigit()
                            } icon: {
                                Image(systemName: "star.fill").foregroundStyle(CYColor.ratingStar)
                            }
                            .labelStyle(.titleAndIcon)
                            .accessibilityLabel(ratingSpoken)
                            .accessibilityIdentifier("roam.mapHome.card.rating")
                            if !typeSize.isAccessibilitySize && pin.distanceMeters != nil { Text(verbatim: "·").accessibilityHidden(true) }
                        }
                        if let meters = pin.distanceMeters {
                            Text(Measurement(value: meters, unit: UnitLength.meters), format: .measurement(width: .abbreviated, usage: .road))
                            // P45 fact line: walking minutes next to the distance (same rule as the 附近 rows).
                            if let minutes = RoamMapHomePinRow.walkMinutes(meters) {
                                if !typeSize.isAccessibilitySize { Text(verbatim: "·").accessibilityHidden(true) }
                                Text("nativeR2.mapHome.walkMinutes \(minutes)")
                            }
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }
            Section {
                actionRow
            } footer: {
                directionsFooter
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            kindSections
            Section("nativeR2.mapHome.card.section.details") {
                if let address = pin.address {
                    LabeledContent("nativeR2.mapHome.card.address") { Text(verbatim: address).multilineTextAlignment(.trailing) }
                }
                LabeledContent("nativeR2.mapHome.card.type") { Text(pin.kindKey) }
                if let meters = pin.distanceMeters {
                    LabeledContent("nativeR2.mapHome.card.distance") {
                        Text(Measurement(value: meters, unit: UnitLength.meters), format: .measurement(width: .abbreviated, usage: .road))
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let url = shareURL {
                // MP roam-place-card 分享 (open-type share, `shareKind` poi): only server POIs carry a public link.
                // P45: share is an icon, so the action row keeps one prominent action.
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: url) { Label("mp.common.share", systemImage: "square.and.arrow.up") }
                        .accessibilityIdentifier("roam.mapHome.card.share")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                // v3 §7: a text Close in the sheet's nav bar, no ✕.
                Button("action.close") { model.path.removeAll() }
                    .accessibilityIdentifier("roam.mapHome.card.close")
            }
        }
        .confirmationDialog("nativeR2.mapHome.card.navigate.confirm", isPresented: $confirmingDirections, titleVisibility: .visible) {
            directionsActions
        }
        .accessibilityIdentifier("roam.detail")
        .task(id: pin.id) { await loadRating() }
    }

    /// P1-21 (MP `wx.openLocation` app choice): Apple Maps, then AMap / Baidu Maps when installed, then copy address.
    @ViewBuilder private var directionsActions: some View {
        let apps: [PlatformMapApp] = externalMaps?.apps ?? [.apple]
        if apps.count > 1 {
            ForEach(apps, id: \.self) { app in
                Button(app.titleKey) { openDirections(in: app) }
            }
        } else {
            Button("nativeR2.mapHome.card.navigate.open") { openDirections(in: .apple) }
        }
        Button("nativeR2.mapHome.card.copyAddress") { externalMaps?.copySelectedAddress() }
    }

    private func openDirections(in app: PlatformMapApp) {
        let destination = mapDestination
        Task { await externalMaps?.openReviewedDestination(destination, in: app) }
    }

    /// MP `_loadRating`: only server POIs (shareKind poi) are read; the card stays usable whatever happens.
    private func loadRating() async {
        rating = nil
        ratingFailed = false
        guard !pin.isDemo, case .place(let place) = pin.payload, place.type == 1, place.id > 0 else { return }
        do {
            let detail = try await dependencies.roamReader.roamNodeDetail(id: place.id)
            guard !Task.isCancelled else { return }
            rating = detail.ratingText
        } catch {
            guard !Task.isCancelled else { return }
            ratingFailed = true
        }
    }

    // MARK: Action row (Maps: one prominent action, then bordered ones)

    private var primaryAction: CardAction? {
        // MP `zc-demo-state` 仅浏览: a demo point offers no check-in, challenge or detail.
        if pin.isDemo {
            return CardAction(titleKey: "nativeR2.mapHome.demo.browseOnly", systemImage: "eye", disabled: true,
                              identifier: "roam.mapHome.card.browseOnly", run: {})
        }
        switch pin.payload {
        case .place(let place):
            let detail = { model.push(.placeDetail(pin.id)) }
            guard dependencies.placeDetailDestination != nil else { return nil }
            if place.readStatus.pendingRedemption == .yes {
                return CardAction(titleKey: "nativeR2.mapHome.card.redeem", systemImage: "qrcode", identifier: "roam.mapHome.card.redeem", run: detail)
            }
            if place.readStatus.discovered == .yes {
                return CardAction(titleKey: "nativeR2.mapHome.card.done", systemImage: "checkmark.circle.fill", disabled: true,
                                  identifier: "roam.mapHome.card.done", run: {})
            }
            if place.type == 1 {
                return CardAction(titleKey: "nativeR2.mapHome.card.challenge", systemImage: "flag.checkered", identifier: "roam.mapHome.card.challenge", run: detail)
            }
            return CardAction(titleKey: "roam.w208.entry.viewDetail", systemImage: "info.circle", identifier: "roam.mapHome.card.detail", run: detail)
        case .routeStop(let node):
            if let topic = node.topicId, topic > 0, dependencies.eventDestination != nil {
                return CardAction(titleKey: "nativeR2.mapHome.card.viewTopic", systemImage: "map", identifier: "roam.mapHome.card.topic") {
                    model.push(.event(.topic(topic)))
                }
            }
            guard dependencies.placeDetailDestination != nil else { return nil }
            return CardAction(titleKey: "roam.w208.entry.viewDetail", systemImage: "info.circle", identifier: "roam.mapHome.card.detail") {
                model.push(.placeDetail(pin.id))
            }
        case .activity(let card):
            // MP entry sheet: no primary while registered and open; 发起组队 follows the teams instead.
            guard let target = card.destination, let key = card.primaryKey, dependencies.eventDestination != nil else { return nil }
            return CardAction(titleKey: LocalizedStringKey(key),
                              systemImage: key == "roam.w208.entry.register" ? "ticket" : "info.circle",
                              identifier: "roam.mapHome.card.event") {
                model.push(.event(target))
            }
        case .team(let team):
            guard dependencies.nearbyTeamDestination != nil else { return nil }
            return CardAction(titleKey: "nativeR2.mapHome.card.openTeam", systemImage: "person.2", identifier: "roam.mapHome.card.team") {
                model.push(.team(team.teamID))
            }
        case .officialStop, .searchNode:
            return nil
        case .searchActivity(let activity):
            guard dependencies.eventDestination != nil else { return nil }
            return CardAction(titleKey: "roam.w208.entry.viewDetail", systemImage: "info.circle", identifier: "roam.mapHome.card.event") {
                model.push(.event(.activity(activity.id)))
            }
        }
    }

    /// 查看详情 next to a state button (Maps' "More"), only when the primary is not already the detail.
    private var showsDetailButton: Bool {
        guard !pin.isDemo, case .place(let place) = pin.payload, dependencies.placeDetailDestination != nil else { return false }
        return place.readStatus.pendingRedemption == .yes || place.readStatus.discovered == .yes || place.type == 1
    }

    private var shareURL: URL? {
        guard !pin.isDemo, case .place(let place) = pin.payload, place.type == 1, place.id > 0 else { return nil }
        return PublicContentShareLink.poi(id: place.id)
    }

    private var canNavigate: Bool {
        // MP `pc-action--nav` is hidden for a demo point (`!paceCard.demo`).
        !pin.isDemo && dependencies.makeExternalMaps != nil && mapDestination.hasCoordinates
    }

    private var mapDestination: PlatformMapDestination {
        PlatformMapDestination(name: pin.title, address: pin.address, latitude: pin.latitude, longitude: pin.longitude)
    }

    private var actionRow: some View {
        // en-layout r3: four English captions do not fit side by side at accessibility sizes; stack them (same order).
        (typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))) {
            if let primary = primaryAction {
                Button(action: primary.run) { actionLabel(primary.titleKey, systemImage: primary.systemImage) }
                    .buttonStyle(.cy(.primary, .l, fullWidth: false))
                    .disabled(primary.disabled)
                    .accessibilityIdentifier(primary.identifier)
            }
            if canNavigate {
                Button {
                    if externalMaps == nil { externalMaps = dependencies.makeExternalMaps?() }
                    externalMaps?.select(mapDestination)
                    externalMaps?.refreshApps()
                    confirmingDirections = true
                } label: {
                    actionLabel("nativeR2.mapHome.card.navigate", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                }
                .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                .accessibilityIdentifier("roam.mapHome.card.navigate")
            }
            if showsDetailButton {
                Button { model.push(.placeDetail(pin.id)) } label: {
                    actionLabel("roam.w208.entry.viewDetail", systemImage: "info.circle")
                }
                .buttonStyle(.cy(.secondary, .l, fullWidth: false))
                .accessibilityIdentifier("roam.mapHome.card.detail")
            }
        }
    }

    private func actionLabel(_ key: LocalizedStringKey, systemImage: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: systemImage).accessibilityHidden(true)
            Text(key).font(.caption).lineLimit(2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var directionsFooter: some View {
        switch externalMaps?.state {
        case .launchFailed?: Label("nativeR2.mapHome.card.navigate.failed", systemImage: "exclamationmark.triangle")
        case .noCoordinates?: Label("nativeR2.mapHome.card.navigate.failed", systemImage: "exclamationmark.triangle")
        case .copied?: Label("nativeR2.mapHome.card.copied", systemImage: "doc.on.doc")
        case .copyFailed?: Label("nativeR2.mapHome.card.copyFailed", systemImage: "exclamationmark.triangle")
        default: EmptyView()
        }
    }

    // MARK: Kind sections

    @ViewBuilder private var kindSections: some View {
        switch pin.payload {
        case .place(let place):
            let about = (place.merchantDescriptionText ?? place.description)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let tags = RoamPlaceNote.visibleTags(place.tags)
            let note = RoamPlaceNote.lookup(tags: place.tags)
            if !about.isEmpty || !tags.isEmpty || note != nil {
                // MP entry place sheet order (pages/roam/index.wxml:53-63): body → 推荐理由 quote → tags → 资料来源.
                Section("nativeR2.mapHome.card.section.about") {
                    if !about.isEmpty { Text(verbatim: about) }
                    if let note { RoamPlaceNoteRows(note: note) }
                    if !tags.isEmpty {
                        Text(verbatim: tags.joined(separator: " · ")).foregroundStyle(.secondary)
                    }
                }
            }
        case .routeStop:
            EmptyView()
        case .activity(let card):
            Section("nativeR2.mapHome.card.section.time") {
                if let start = card.activity.startDate, !start.isEmpty {
                    LabeledContent("nativeR2.mapHome.card.start") { Text(verbatim: LocaleDisplay.civil(start, locale: locale)) }
                }
                if let end = card.activity.endDate, !end.isEmpty {
                    LabeledContent("nativeR2.mapHome.card.end") { Text(verbatim: LocaleDisplay.civil(end, locale: locale)) }
                }
            }
            // MP entry-sheet order after the primary: N 人参加 → 一起参加 · N 队正在招募 → 发起组队 → 现场动态.
            if card.participantCount > 0 {
                Section {
                    Label { Text("roam.w208.entry.participants \(card.participantCount)") } icon: { Image(systemName: "person.3") }
                        .accessibilityIdentifier("roam.mapHome.card.participants")
                }
            }
            if !card.teams.isEmpty {
                Section {
                    ForEach(card.teams) { team in activityTeamRow(team, card: card) }
                } header: {
                    Text("roam.w208.entry.teams \(card.teams.count)")
                }
            }
            if card.registered && !card.ended, let target = card.destination, dependencies.eventDestination != nil {
                Section {
                    Button { model.push(.event(target)) } label: {
                        Label("roam.w208.entry.createTeam", systemImage: "person.badge.plus")
                    }
                    .accessibilityIdentifier("roam.mapHome.card.createTeam")
                }
            }
            activityMoments(card)
        case .team(let team):
            Section("nativeR2.mapHome.card.section.team") {
                if !team.activityName.isEmpty {
                    LabeledContent("nativeR2.mapHome.card.teamActivity") { Text(verbatim: team.activityName) }
                }
                if !team.leaderName.isEmpty {
                    LabeledContent("nativeR2.mapHome.card.leader") { Text(verbatim: team.leaderName) }
                }
                if let joined = team.reportedJoinedCount, let maximum = team.reportedMaxMembers {
                    LabeledContent("nativeR2.mapHome.card.members") {
                        Text(verbatim: String(joined) + "/" + String(maximum)).monospacedDigit()
                            .accessibilityLabel(Text("a11y.value.ofTotal \(Int(joined)) \(Int(maximum))"))
                    }
                }
            }
        case .officialStop(let node):
            if node.stayMinutes > 0 {
                Section {
                    LabeledContent("nativeR2.mapHome.card.stay") {
                        Text(Measurement(value: Double(node.stayMinutes), unit: UnitDuration.minutes), format: .measurement(width: .abbreviated))
                    }
                }
            }
        case .searchNode(let node):
            let about = node.description?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let tags = node.tags?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !about.isEmpty || !tags.isEmpty || node.templateTitle != nil {
                Section("nativeR2.mapHome.card.section.about") {
                    if !about.isEmpty { Text(verbatim: about) }
                    if let template = node.templateTitle, !template.isEmpty {
                        LabeledContent("nativeR2.mapHome.card.template") { Text(verbatim: template) }
                    }
                    if !tags.isEmpty { Text(verbatim: tags).foregroundStyle(.secondary) }
                }
            }
        case .searchActivity(let activity):
            Section("nativeR2.mapHome.card.section.time") {
                if let start = activity.startDate, !start.isEmpty {
                    LabeledContent("nativeR2.mapHome.card.start") { Text(verbatim: LocaleDisplay.civil(start, locale: locale)) }
                }
                if let end = activity.endDate, !end.isEmpty {
                    LabeledContent("nativeR2.mapHome.card.end") { Text(verbatim: LocaleDisplay.civil(end, locale: locale)) }
                }
            }
        }
    }

    /// MP entry-team row: title, members · 队长审核, then 申请加入 (registered) or 报名后申请. A team the viewer
    /// may apply to opens the team page; otherwise the row goes to the activity (MP 去报名).
    @ViewBuilder private func activityTeamRow(_ team: RoamEntryActivityCard.Team, card: RoamEntryActivityCard) -> some View {
        let label = VStack(alignment: .leading, spacing: 4) {
            if team.title.isEmpty { Text("roam.w208.entry.teamUntitled").font(.headline) } else { Text(verbatim: team.title).font(.headline) }
            Text("roam.w208.entry.teamMembers \(team.joinedCount) \(team.maxMembers)").font(.subheadline).foregroundStyle(.secondary)
            Text(LocalizedStringKey(card.registered ? "roam.w208.entry.apply" : "roam.w208.entry.applyAfterRegister"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(card.registered ? CYColor.brand : Color.secondary)
        }
        if team.canApply, dependencies.nearbyTeamDestination != nil {
            Button { model.push(.team(team.teamID)) } label: { label }
                .buttonStyle(.plain)
                .accessibilityIdentifier("roam.mapHome.card.team.\(team.teamID.rawValue)")
        } else if let target = card.destination, dependencies.eventDestination != nil {
            Button { model.push(.event(target)) } label: { label }
                .buttonStyle(.plain)
                .accessibilityIdentifier("roam.mapHome.card.team.\(team.teamID.rawValue)")
        } else {
            label.accessibilityElement(children: .combine)
                .accessibilityIdentifier("roam.mapHome.card.team.\(team.teamID.rawValue)")
        }
    }

    /// MP 现场动态: up to three post photos with the count in the header, else 还没有现场动态.
    @ViewBuilder private func activityMoments(_ card: RoamEntryActivityCard) -> some View {
        let urls = Array(card.liveMomentFeedState.momentURLs.prefix(3)).compactMap { URL(string: $0) }
        Section {
            if urls.isEmpty {
                Text("roam.w208.entry.noMoments")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("roam.mapHome.card.moments.empty")
            } else {
                HStack(spacing: 8) {
                    ForEach(urls, id: \.self) { url in
                        CYAsyncImage(url: url) { phase in
                            if let image = phase.image {
                                image.resizable().scaledToFill()
                            } else {
                                Rectangle().fill(.quaternary)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .aspectRatio(1, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: CYRadius.inner))
                        .accessibilityHidden(true)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("roam.w208.entry.moments \(urls.count)"))
            }
        } header: {
            if urls.isEmpty { Text("roam.w208.entry.momentsTitle") } else { Text("roam.w208.entry.moments \(urls.count)") }
        }
    }
}
