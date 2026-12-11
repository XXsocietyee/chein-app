import SwiftUI

// pp5 structure parity for `pages/merchant/decor/perks/index` (merchant light palette).
// MP order: per-perk card (name + type badge, wrapped facts, visible 删除), bottom 添加权益 CTA with the
// save/delete receipt above it, and a form with top labels (required *), paired fields and a bottom 保存权益.

/// One standing-perk card: name + type/expired badge, facts that wrap one by one, and a visible delete link.
struct PP5PerkCard: View {
    let row: MerchantPerkTemplateRow
    let typeKey: LocalizedStringKey
    let writesEnabled: Bool
    let deleteDisabled: Bool
    let onDelete: () -> Void

    // vf-merchant2 12-11: MP `.dp-card` — white, 38.5rpx radius, 20rpx × 24rpx padding, centred row; the name is
    // 27rpx semibold, the facts 23rpx tertiary (`--cy-text-secondary` maps to tertiary on merchant pages).
    var body: some View {
        HStack(alignment: .center, spacing: VFM2BDecor.rpx(16)) {
            VStack(alignment: .leading, spacing: VFM2BDecor.rpx(8)) {
                HStack(alignment: .firstTextBaseline, spacing: VFM2BDecor.rpx(12)) {
                    Text(verbatim: row.name).font(.subheadline.weight(.semibold)).foregroundStyle(CYColor.textPrimary)
                    if row.usable {
                        CYStatusChip(typeKey, tone: row.typeIndex == 1 ? .success : .neutral)
                    } else {
                        CYStatusChip("merchant.perks.expired", tone: .warning)
                    }
                }
                // CU-M-172: one fact per chunk, wrapping as a whole (never splits 「有效期至 2100-01-01」).
                PP5PerkFactFlow(spacing: VFM2BDecor.rpx(20), lineSpacing: VFM2BDecor.rpx(12)) {
                    if let retail = row.retailValue { fact("merchant.perks.retail", MerchantPerkTemplatesView.yuan(retail)) }
                    if let cost = row.unitCost { fact("merchant.perks.cost", MerchantPerkTemplatesView.yuan(cost)) }
                    if let quota = row.quota, quota >= 0 { Text("merchant.perks.meta.quota \(quota)") }
                    if let end = row.validEnd { fact("merchant.perks.validUntil", end) }
                }
                .font(.caption).monospacedDigit().foregroundStyle(CYColor.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if writesEnabled {
                Button(role: .destructive, action: onDelete) {
                    Text("merchant.perks.delete").font(.caption).foregroundStyle(CYColor.dangerText)
                }
                .buttonStyle(.cy(.text, fullWidth: false))
                .frame(minWidth: CYSpacing.minTouchTarget, minHeight: CYSpacing.minTouchTarget)
                .disabled(deleteDisabled)
                .accessibilityIdentifier("merchant.perks.row.delete")
            }
        }
        .padding(.vertical, VFM2BDecor.rpx(20))
        .padding(.horizontal, VFM2BDecor.rpx(24))
        .vfm2bDecorCard()
    }

    private func fact(_ key: LocalizedStringKey, _ value: String) -> some View {
        HStack(spacing: CYSpacing.xs) { Text(key); Text(verbatim: value) }
    }
}

/// MP `dp-cta`: the save/delete receipt line above one full-width primary 添加权益.
struct PP5PerkBottomBar: View {
    let receipt: LocalizedStringKey?
    let disabled: Bool
    let onAdd: () -> Void

    var body: some View {
        // vf-merchant2 12-11: MP `.dp-cta` — white bar with a 2rpx top border, 23rpx × 38.5rpx padding; the receipt
        // line is 44pt tall, centred, caption success ink.
        VStack(spacing: 0) {
            if let receipt {
                Text(receipt).font(.caption).foregroundStyle(CYColor.successText)
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget)
                    .accessibilityIdentifier("merchant.perks.receipt")
            }
            CYPillButton("merchant.perks.add", style: .primary, action: onAdd)
                .disabled(disabled)
                .accessibilityIdentifier("merchant.perks.add")
        }
        .padding(.horizontal, VFM2BDecor.pageX)
        .padding(.vertical, VFM2BDecor.rpx(23))
        .background { CYColor.bgSurface.ignoresSafeArea(edges: .bottom) }
        .overlay(alignment: .top) { Rectangle().fill(CYColor.borderSubtle).frame(height: 1).accessibilityHidden(true) }
    }
}

/// MP `dp-field`: top label (with the red * on required fields) above its input.
struct PP5PerkFormField<Content: View>: View {
    let label: LocalizedStringKey
    var required = false
    @ViewBuilder let content: Content

    var body: some View {
        // vf-merchant2 12-11: MP `.dp-field-label` — 23rpx regular tertiary, red * 4rpx after it, 8rpx above the box.
        VStack(alignment: .leading, spacing: VFM2BDecor.rpx(8)) {
            HStack(spacing: VFM2BDecor.rpx(4)) {
                Text(label).font(.caption).foregroundStyle(CYColor.textTertiary)
                if required {
                    Text(verbatim: "*").font(.caption).foregroundStyle(CYColor.dangerText).accessibilityHidden(true)
                }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension View {
    /// MP `.dp-input`: 81rpx tall subtle box, 23rpx side padding and radius, 25rpx type.
    func pp5PerkInput() -> some View {
        font(.footnote)
            .foregroundStyle(CYColor.textPrimary)
            .padding(.horizontal, VFM2BDecor.rpx(23))
            .frame(maxWidth: .infinity, minHeight: VFM2BDecor.rpx(81), alignment: .leading)
            .background(CYColor.bgSurfaceSubtle, in: RoundedRectangle(cornerRadius: VFM2BDecor.rpx(23), style: .continuous))
    }
}

/// Wraps whole facts onto the next line instead of splitting them (MP `.dp-meta` flex-wrap).
private struct PP5PerkFactFlow: Layout {
    var spacing: CGFloat
    var lineSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, lineHeight: CGFloat = 0, widest: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
            if x > 0 && x + size.width > maxWidth {
                y += lineHeight + lineSpacing
                x = 0
                lineHeight = 0
            }
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, lineHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += lineHeight + lineSpacing
                x = bounds.minX
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: min(size.width, bounds.width), height: size.height))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
