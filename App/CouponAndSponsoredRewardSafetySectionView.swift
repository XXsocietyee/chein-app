import SwiftUI
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// Self-contained row for each of the 4 coupon & sponsored reward safety pillars:
/// `w2-05` coupon runtime journey, `G-W07` pool disclosure, frozen voucher readback protection,
/// and fail-closed `SponsoredRewardCapabilities`.
public struct CouponSponsoredSafetyRow: Identifiable, Equatable, Sendable {
    public enum PillarKind: String, CaseIterable, Equatable, Sendable {
        case w205CouponRuntimeJourney = "w2-05"
        case gW07PoolDisclosure = "G-W07-POOL"
        case frozenVoucherReadbackProtection = "FROZEN-VOUCHER"
        case sponsoredRewardCapabilitiesGate = "SPONSORED-CAPABILITIES"
    }

    public let id: String
    public let kind: PillarKind
    public let title: String
    public let summary: String
    public let evidenceText: String
    public let isCompliant: Bool

    public init(
        id: String? = nil,
        kind: PillarKind,
        title: String,
        summary: String,
        evidenceText: String,
        isCompliant: Bool
    ) {
        self.id = id ?? kind.rawValue
        self.kind = kind
        self.title = title
        self.summary = summary
        self.evidenceText = evidenceText
        self.isCompliant = isCompliant
    }
}

/// Self-contained snapshot for `w2-05` coupon runtime journey, `G-W07` pool disclosure,
/// frozen voucher readback protection, and fail-closed `SponsoredRewardCapabilities`.
public struct CouponAndSponsoredRewardSafetySnapshot: Equatable, Sendable {
    public let couponRuntimeReadOnlyJourneyVerified: Bool
    public let sponsoredPoolDisclosureComplete: Bool
    public let frozenVoucherReadbackProtected: Bool
    public let sponsoredRewardCapabilitiesFailClosed: Bool
    public let rows: [CouponSponsoredSafetyRow]

    public init(
        couponRuntimeReadOnlyJourneyVerified: Bool,
        sponsoredPoolDisclosureComplete: Bool,
        frozenVoucherReadbackProtected: Bool,
        sponsoredRewardCapabilitiesFailClosed: Bool,
        rows: [CouponSponsoredSafetyRow]
    ) {
        self.couponRuntimeReadOnlyJourneyVerified = couponRuntimeReadOnlyJourneyVerified
        self.sponsoredPoolDisclosureComplete = sponsoredPoolDisclosureComplete
        self.frozenVoucherReadbackProtected = frozenVoucherReadbackProtected
        self.sponsoredRewardCapabilitiesFailClosed = sponsoredRewardCapabilitiesFailClosed
        self.rows = rows
    }

    public var compliantRowCount: Int {
        rows.filter(\.isCompliant).count
    }

    public var isAllCompliant: Bool {
        couponRuntimeReadOnlyJourneyVerified &&
            sponsoredPoolDisclosureComplete &&
            frozenVoucherReadbackProtected &&
            sponsoredRewardCapabilitiesFailClosed &&
            Set(rows.map(\.kind)) == Set(CouponSponsoredSafetyRow.PillarKind.allCases) &&
            rows.allSatisfy(\.isCompliant)
    }

    public static let compliantSample = CouponAndSponsoredRewardSafetySnapshot(
        couponRuntimeReadOnlyJourneyVerified: true,
        sponsoredPoolDisclosureComplete: true,
        frozenVoucherReadbackProtected: true,
        sponsoredRewardCapabilitiesFailClosed: true,
        rows: [
            CouponSponsoredSafetyRow(
                kind: .w205CouponRuntimeJourney,
                title: couponSafetyCopy("coupon.safety.row.journey.title", "w2-05 coupon runtime read-only check"),
                summary: couponSafetyCopy("coupon.safety.row.journey.summary", "Coupon lists, details, redeem codes and status readback follow the server exactly; no local redemption is ever faked"),
                evidenceText: couponSafetyCopy("coupon.safety.row.journey.evidence", "couponRuntime.readOnlyConfirm mounted · no locally made redemption receipts"),
                isCompliant: true
            ),
            CouponSponsoredSafetyRow(
                kind: .gW07PoolDisclosure,
                title: couponSafetyCopy("coupon.safety.row.pool.title", "G-W07 sponsored pool disclosure"),
                summary: couponSafetyCopy("coupon.safety.row.pool.summary", "Shows the sponsor, pool balance, usage threshold, validity and the non-cash notice in full"),
                evidenceText: couponSafetyCopy("coupon.safety.row.pool.evidence", "Sponsor and validity present · non-cash notice always shown"),
                isCompliant: true
            ),
            CouponSponsoredSafetyRow(
                kind: .frozenVoucherReadbackProtection,
                title: couponSafetyCopy("coupon.safety.row.frozen.title", "Frozen and unknown-result coupon protection"),
                summary: couponSafetyCopy("coupon.safety.row.frozen.summary", "Coupons that are FROZEN or have an unknown network result lock their actions at once; only a read-only server refresh is allowed"),
                evidenceText: couponSafetyCopy("coupon.safety.row.frozen.evidence", "No resubmits while FROZEN · readback only"),
                isCompliant: true
            ),
            CouponSponsoredSafetyRow(
                kind: .sponsoredRewardCapabilitiesGate,
                title: couponSafetyCopy("coupon.safety.row.capabilities.title", "SponsoredRewardCapabilities off by default"),
                summary: couponSafetyCopy("coupon.safety.row.capabilities.summary", "Unreviewed sponsored pool claim and redeem writes stay off by default and never send a network write"),
                evidenceText: "SponsoredRewardCapabilities.disabled = true",
                isCompliant: true
            )
        ]
    )
}

/// Copy for the String-typed safety texts; follows the in-app language choice, falling back to the system.
fileprivate func couponSafetyCopy(_ key: StaticString, _ english: String.LocalizationValue) -> String {
    String(localized: LocalizedStringResource(key, defaultValue: english, locale: AppLanguageRuntime.active?.locale ?? .current))
}

@MainActor
public struct CouponAndSponsoredRewardSafetySectionView: View {
    public let snapshot: CouponAndSponsoredRewardSafetySnapshot

    public init(snapshot: CouponAndSponsoredRewardSafetySnapshot = .compliantSample) {
        self.snapshot = snapshot
    }

    public var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("coupon.safety.title")
                    .cyText(.cardTitle)
                    .accessibilityIdentifier("couponSponsoredSafety.title")

                Text(verbatim: Self.overallStatusText(for: snapshot))
                    .cyText(.bodyCompact)
                    .foregroundStyle(snapshot.isAllCompliant ? CYColor.successText : CYColor.dangerText)
                    .accessibilityIdentifier("couponSponsoredSafety.overallStatus")

                Text(verbatim: Self.couponJourneyStatusText(for: snapshot))
                    .cyText(.bodyCompact)
                    .accessibilityIdentifier("couponSponsoredSafety.couponJourneyStatus")

                Text(verbatim: Self.poolDisclosureStatusText(for: snapshot))
                    .cyText(.bodyCompact)
                    .accessibilityIdentifier("couponSponsoredSafety.poolDisclosureStatus")

                Text(verbatim: Self.frozenVoucherStatusText(for: snapshot))
                    .cyText(.bodyCompact)
                    .accessibilityIdentifier("couponSponsoredSafety.frozenVoucherStatus")

                Text(verbatim: Self.capabilitiesGateStatusText(for: snapshot))
                    .cyText(.bodyCompact)
                    .accessibilityIdentifier("couponSponsoredSafety.capabilitiesGateStatus")
            }
            .padding(.vertical, 4)

            if snapshot.rows.isEmpty {
                Text("coupon.safety.empty")
                    .cyText(.bodyCompact)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("couponSponsoredSafety.empty")
            } else {
                ForEach(snapshot.rows) { row in
                    CouponSponsoredSafetyRowView(row: row)
                }
            }
        }
        .accessibilityIdentifier("couponSponsoredSafety.section")
    }

    public static func overallStatusText(for snapshot: CouponAndSponsoredRewardSafetySnapshot) -> String {
        snapshot.isAllCompliant
            ? couponSafetyCopy("coupon.safety.overall.ok", "Overall: all four coupon and sponsored pool safeguards are on (\(snapshot.compliantRowCount)/\(snapshot.rows.count))")
            : couponSafetyCopy("coupon.safety.overall.fail", "Overall: some coupon or sponsored pool safeguards are not on (\(snapshot.compliantRowCount)/\(snapshot.rows.count))")
    }

    public static func couponJourneyStatusText(for snapshot: CouponAndSponsoredRewardSafetySnapshot) -> String {
        snapshot.couponRuntimeReadOnlyJourneyVerified
            ? couponSafetyCopy("coupon.safety.journey.ok", "w2-05 coupon runtime: read-only readback and redeem status check ready")
            : couponSafetyCopy("coupon.safety.journey.fail", "w2-05 coupon runtime: read-only readback or redeem status check not ready")
    }

    public static func poolDisclosureStatusText(for snapshot: CouponAndSponsoredRewardSafetySnapshot) -> String {
        snapshot.sponsoredPoolDisclosureComplete
            ? couponSafetyCopy("coupon.safety.pool.ok", "G-W07 pool disclosure: sponsor, validity and non-cash notice all present")
            : couponSafetyCopy("coupon.safety.pool.fail", "G-W07 pool disclosure: sponsor or non-cash notice missing")
    }

    public static func frozenVoucherStatusText(for snapshot: CouponAndSponsoredRewardSafetySnapshot) -> String {
        snapshot.frozenVoucherReadbackProtected
            ? couponSafetyCopy("coupon.safety.frozen.ok", "Frozen coupon protection: FROZEN lock and replay-safe readback on")
            : couponSafetyCopy("coupon.safety.frozen.fail", "Frozen coupon protection: FROZEN lock or replay-safe readback off")
    }

    public static func capabilitiesGateStatusText(for snapshot: CouponAndSponsoredRewardSafetySnapshot) -> String {
        snapshot.sponsoredRewardCapabilitiesFailClosed
            ? couponSafetyCopy("coupon.safety.capabilities.ok", "SponsoredRewardCapabilities: off by default (fail-closed) verified")
            : couponSafetyCopy("coupon.safety.capabilities.fail", "SponsoredRewardCapabilities: something is on without approval")
    }
}

@MainActor
private struct CouponSponsoredSafetyRowView: View {
    let row: CouponSponsoredSafetyRow

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(verbatim: row.title)
                    .cyText(.bodyMedium)
                Spacer()
                if row.isCompliant {
                    CYStatusChip("coupon.safety.row.active", tone: .success)
                } else {
                    CYStatusChip("coupon.safety.row.needsFix", tone: .danger)
                }
            }

            Text(verbatim: row.summary)
                .cyText(.meta)
                .foregroundStyle(.secondary)

            Text("coupon.safety.row.evidence \(row.evidenceText)")
                .cyText(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("couponSponsoredSafety.row")
    }
}
