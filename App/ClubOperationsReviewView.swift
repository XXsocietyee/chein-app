import SwiftUI

struct ClubOperationsReviewView: View {
    let review: ClubOperationsReview
    let canSubmit: Bool
    let isExample: Bool
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @State private var submitted = false
    var body: some View {
        // Liquid Dark (std-refs 12-10): grouped cards without dividers on the canvas instead of a system Form.
        ScrollView {
            VStack(alignment: .leading, spacing: CYDS.Space.section) {
                CYGroupedCard {
                    if let club = review.snapshot.profile?.club {
                        LabeledContent("club.ops.club") { ClubName(value: club.name) }
                            .modifier(ReviewRowPadding())
                            .accessibilityIdentifier("club.ops.reviewSheet")
                    } else {
                        Text("club.ops.newClub")
                            .cyText(.sectionTitle)
                            .foregroundStyle(CYDS.Tone.text)
                            .modifier(ReviewRowPadding())
                            .accessibilityIdentifier("club.ops.reviewSheet")
                    }
                }
                details
                // CLB-r10-nat-create-06: the confirm is the toolbar `.confirmationAction`; this card keeps only the notes.
                if !canSubmit {
                    CYGroupedCard {
                        Text("club.ops.writeGated")
                            .foregroundStyle(CYDS.Tone.text2)
                            .modifier(ReviewRowPadding())
                    }
                } else if isExample {
                    Text("club.ops.fixtureOnly")
                        .cyText(.meta)
                        .foregroundStyle(CYDS.Tone.text2)
                        .padding(.horizontal, CYDS.Space.x4)
                }
            }
            .padding(.horizontal, CYDS.Space.pageX)
            .padding(.vertical, CYDS.Space.x4)
        }
        .socialLiquidCanvas()
        .navigationTitle(Text("club.ops.review"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("club.ops.cancel", action: onCancel)
                    .disabled(submitted)
                    .accessibilityIdentifier("club.ops.cancelReview")
            }
            ToolbarItem(placement: .confirmationAction) {
                if canSubmit {
                    Button {
                        submitted = true
                        onConfirm()
                    } label: {
                        Text(LocalizedStringKey(isExample ? "club.ops.confirmFixture" : "club.ops.confirmLive"))
                    }
                    .disabled(submitted)
                    .accessibilityIdentifier("club.ops.confirm")
                    .cyHaptic(.impactMedium, trigger: submitted, where: CYHapticTransition.turnedOn)
                }
            }
        }
        // CLB-r10-nat-shared-01: the Liquid canvas draws the ground; only the player domain tokens remain.
        .themeDomain(.player)
    }
    @ViewBuilder private var details: some View {
        switch review.command {
        case .create(let draft): profile(draft, original: nil)
        case .update(let draft, _): profile(draft, original: review.snapshot.profile)
        case .openSetting(let setting, let enabled, let previous):
            ReviewSection(LocalizedStringKey("club.ops." + setting.rawValue)) {
                LabeledContent("club.ops.current") { Text(previous ? "club.ops.enabled" : "club.ops.disabled") }
                    .modifier(ReviewRowPadding())
                LabeledContent("club.ops.requested") { Text(enabled ? "club.ops.enabled" : "club.ops.disabled") }
                    .modifier(ReviewRowPadding())
                Text(LocalizedStringKey("club.ops.settingConsequences." + setting.rawValue))
                    .font(.footnote)
                    .foregroundStyle(CYDS.Tone.text2)
                    .modifier(ReviewRowPadding())
            }
        case .memberRole(let id, let admin, _):
            ReviewSection("club.ops.memberRoles") {
                let name = review.snapshot.members.first { $0.id == id }?.trimmedNickname ?? "—"
                LabeledContent("club.ops.member") {
                    Text(verbatim: name.isEmpty ? "—" : name)
                        .accessibilityLabel(PageTemplateVoiceOver.spoken(optional: name.isEmpty ? nil : name))
                }
                .modifier(ReviewRowPadding())
                Text(admin ? "club.ops.makeAdmin" : "club.ops.removeAdmin")
                    .modifier(ReviewRowPadding())
                Text("club.ops.roleConsequences")
                    .font(.footnote)
                    .foregroundStyle(CYDS.Tone.text2)
                    .modifier(ReviewRowPadding())
            }
        }
    }
    private func profile(_ draft: ClubOperationsDraft, original: ClubOperationsProfile?) -> some View {
        ReviewSection("club.ops.profile") {
            row("name", draft.name); row("city", draft.city)
            LabeledContent("club.ops.clubType") { canonical(draft.clubType) }
                .modifier(ReviewRowPadding())
            row("description", draft.description); row("keywords", draft.keywords); row("style", draft.style)
            LabeledContent("club.ops.directions") {
                if draft.activityPrefs.isEmpty {
                    Text(verbatim: "—").foregroundStyle(CYDS.Tone.text2).accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil))
                } else {
                    VStack(alignment: .trailing) { ForEach(draft.activityPrefs, id: \.self) { canonical($0) } }
                }
            }
            .modifier(ReviewRowPadding())
            if let original, original.club.isOwner {
                LabeledContent("club.ops.prioritySignup") { Text(draft.prioritySignupEnabled ? "club.ops.enabled" : "club.ops.disabled") }
                    .modifier(ReviewRowPadding())
                    .accessibilityIdentifier("club.ops.reviewSheet.prioritySignup")
                // An empty draft quota is submitted as 0, so the review shows that 0.
                row("quota", draft.memberReservedQuota.isEmpty ? "0" : draft.memberReservedQuota, numeric: true)
                    .accessibilityIdentifier("club.ops.reviewSheet.quota")
                if original.club.joinPolicySupported {
                    LabeledContent("club.ops.joinPolicy") { Text(draft.joinPolicy == 1 ? "club.ops.joinReview" : "club.ops.joinDirect") }
                        .modifier(ReviewRowPadding())
                        .accessibilityIdentifier("club.ops.reviewSheet.joinPolicy")
                }
            }
        }
    }
    @ViewBuilder private func canonical(_ value: String) -> some View {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { Text(verbatim: "—").foregroundStyle(CYDS.Tone.text2).accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil)) }
        else if ClubOperationsCatalog.types.contains(trimmed) || ClubOperationsCatalog.directions.contains(trimmed) { Text(LocalizedStringKey("club.ops.value." + trimmed)) }
        else { Text(verbatim: trimmed) }
    }
    /// Blank draft text is unknown. A typed 0 stays 0.
    private func row(_ key: String, _ value: String, numeric: Bool = false) -> some View {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return LabeledContent(LocalizedStringKey("club.ops." + key)) {
            Text(verbatim: trimmed.isEmpty ? "—" : trimmed)
                .font(numeric ? Font.body.monospacedDigit() : .body)
                .textSelection(.enabled)
                .accessibilityLabel(PageTemplateVoiceOver.spoken(optional: trimmed.isEmpty ? nil : trimmed))
        }
        .modifier(ReviewRowPadding())
    }
}

/// A titled review card (Liquid Dark grouped card, no dividers; the header sits above the card).
private struct ReviewSection<Content: View>: View {
    let title: LocalizedStringKey
    let content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: CYDS.Space.x2) {
            Text(title)
                .cyText(.label)
                .foregroundStyle(CYDS.Tone.text2)
                .padding(.horizontal, CYDS.Space.x4)
                .accessibilityAddTraits(.isHeader)
            CYGroupedCard { content }
        }
    }
}

/// Row insets inside a review card: rows are separated by spacing, never by dividers.
private struct ReviewRowPadding: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(CYDS.Tone.text)
            .padding(.horizontal, CYDS.Space.x4)
            .padding(.vertical, CYDS.Space.x3)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
