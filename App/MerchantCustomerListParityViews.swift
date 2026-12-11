import SwiftUI

/// Source pages/merchant/customer/index.wxml row: name, tier badge (pending in warning), "备注" badge,
/// "lastAction · relative time" and the latest note. Phone/contact stays in the existing contact entry.
struct MerchantCustomerRowLabel: View {
    let row: MerchantCustomerListParity.Row
    let identifier: String
    /// MC7-14-11 (customer/index.wxml:71): 44 pt avatar, MP default-avatar fallback.
    var avatarURL: URL? = nil
    var body: some View {
        // vf 12-11 (customer/index.wxss `.cu-row`): 88 rpx avatar, 24 rpx gap, 24 rpx above and below, 186 rpx tall;
        // name 30 rpx 700, the status badge and the grey 备注 tag beside it (16 rpx apart); the action line label size
        // in the secondary colour 8 rpx below; the latest note label size in the body colour.
        HStack(alignment: .top, spacing: VFM2CL.rpx(24)) {
        // Round 2 MP asset: no avatar → /images/d_profile.png (customer/index.wxml:71).
        MerchantMPAvatar(url: avatarURL, size: VFM2CL.rpx(88))
        VStack(alignment: .leading, spacing: VFM2CL.rpx(8)) {
            HStack(alignment: .firstTextBaseline, spacing: VFM2CL.rpx(16)) {
                Text(verbatim: row.name ?? MerchantOpsCopy.text("merchantOps.customer.unnamed"))
                    .cyText(.bodyCompact, weight: .bold)
                    .foregroundStyle(CYColor.textPrimary)
                if let tier = row.tierKey {
                    CYStatusChip(verbatim: MerchantOpsCopy.text(tier), tone: row.tierUrgent ? .warning : .neutral)
                }
                if row.latestNote != nil {
                    // MP `.cu-tier`: 2/12 rpx padding, radius-sm, `--cy-bg-card-2`, micro text in the secondary colour.
                    Text(verbatim: MerchantOpsCopy.text("merchantOps.customer.noteBadge"))
                        .cyText(.micro)
                        .foregroundStyle(CYColor.textTertiary)
                        .padding(.vertical, VFM2CL.rpx(2))
                        .padding(.horizontal, VFM2CL.rpx(12))
                        .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous))
                }
            }
            let action = [row.lastAction, row.relative.map(Self.relative)].compactMap { $0 }.joined(separator: " · ")
            if !action.isEmpty { Text(verbatim: action).cyText(.caption).foregroundStyle(CYColor.textTertiary) }
            if let note = row.latestNote { Text(verbatim: note).cyText(.caption).foregroundStyle(CYColor.textSecondary).lineLimit(2) }
        }
        }
        .padding(.vertical, VFM2CL.rpx(24) - CYSpacing.sm)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
    static func relative(_ value: MerchantCustomerListParity.Relative) -> String {
        switch value {
        case .today: return MerchantOpsCopy.text("merchantOps.customer.relative.today")
        case .yesterday: return MerchantOpsCopy.text("merchantOps.customer.relative.yesterday")
        case .days(let n): return MerchantOpsCopy.text("merchantOps.customer.relative.days %lld", n)
        case .months(let n): return MerchantOpsCopy.text("merchantOps.customer.relative.months %lld", n)
        case .years(let n): return MerchantOpsCopy.text("merchantOps.customer.relative.years %lld", n)
        }
    }
}

/// Source customer hero subtitle and list footer.
struct MerchantCustomerListHero: View {
    let summary: MerchantCustomerListParity.Summary?
    var body: some View {
        Group {
            switch summary {
            case .totalWithMonthly(let total, let monthly): Text(verbatim: MerchantOpsCopy.text("merchantOps.customer.summary.monthly %lld %lld", total, monthly))
            case .total(let total): Text(verbatim: MerchantOpsCopy.text("merchantOps.customer.summary.total %lld", total))
            case nil: Text(verbatim: MerchantOpsCopy.text("merchantOps.customer.summary.unavailable"))
            }
        }.cyText(.caption).monospacedDigit().foregroundStyle(CYColor.textTertiary).accessibilityIdentifier("merchantOps.customer.summary") // vf 12-11: `.cu-hero-sub` 24 rpx secondary
    }
}
struct MerchantCustomerListFooter: View {
    let total: Int
    var body: some View {
        Text(verbatim: MerchantOpsCopy.text("merchantOps.customer.footer %lld", total))
            .cyText(.caption) // vf 12-11: `.cu-foot-txt` caption, secondary colour
            .monospacedDigit()
            .foregroundStyle(CYColor.textTertiary)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("merchantOps.customer.footer")
    }
}

#Preview("MerchantCustomerListFooter · light") {
    MerchantCustomerListFooter(total: 128).padding().preferredColorScheme(.light)
}
#Preview("MerchantCustomerListFooter · dark sanity") {
    MerchantCustomerListFooter(total: 128).padding().preferredColorScheme(.dark)
}

/// Source customer/detail identity line: "最近互动 M月D日" or "尚无互动记录".
struct MerchantCustomerIdentityLine: View {
    let lastInteraction: Date?
    var body: some View {
        Group {
            if let day = MerchantCustomerListParity.identityDay(lastInteraction) {
                Text(verbatim: MerchantOpsCopy.text("merchantOps.customer.identity.recent %lld %lld", day.month, day.day))
            } else { Text(verbatim: MerchantOpsCopy.text("merchantOps.customer.identity.none")) }
        }.cyText(.meta).foregroundStyle(CYColor.textTertiary).accessibilityIdentifier("merchantOps.customer.identity") // vf 12-11: `.cd-identity-line` 26 rpx secondary
    }
}

struct MerchantCustomerNoteEditorAccessory: View {
    let text: String
    var onClear: () -> Void = {}
    var body: some View {
        HStack {
            Text("merchant.customer.noteVisibility")
                .cyText(.meta)
                .foregroundStyle(CYColor.textSecondary)
            Spacer()
            Text(verbatim: MerchantCustomerListParity.noteCounterText(text))
                .cyText(.meta, monospacedDigit: true)
                .foregroundStyle(CYColor.textSecondary)
                .accessibilityIdentifier("merchantOps.customer.noteCounter")
            if !text.isEmpty {
                Button(action: onClear) {
                    Text(verbatim: "×")
                }
                .accessibilityIdentifier("merchantOps.customer.noteClear")
            }
        }
    }
}

/// vf 12-11: mini-program literals for the customer list rows (customer/index.wxss), rpx at a 390 pt width.
private enum VFM2CL {
    static func rpx(_ value: CGFloat) -> CGFloat { value * 390 / 750 }
}
