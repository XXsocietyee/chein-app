import SwiftUI

/// Mount hook for `ProfileEditView` (`AP-G03`):
/// Bind/rebind phone row.
public struct ProfileEditGapPhoneBindRow: View {
    public let maskedPhone: String?
    public let onTapBindOrRebind: () -> Void

    public init(maskedPhone: String?, onTapBindOrRebind: @escaping () -> Void) {
        self.maskedPhone = maskedPhone
        self.onTapBindOrRebind = onTapBindOrRebind
    }

    public var body: some View {
        Button(action: onTapBindOrRebind) {
            LabeledContent(
                "手机号",
                value: (maskedPhone?.isEmpty == false)
                    ? (maskedPhone ?? "")
                    : AccountPublishRemainingCopy.bindPhoneTitle
            )
        }
        .foregroundStyle(.primary)
    }
}

/// Mount hook for `MiniCropView` (`AP-G06` / `A7-01/03/05`):
/// Dimmed outer frame + circular logo cropper / rule-of-thirds grid,
/// aligned to the exact computed `cropSize` from `MiniCropGeometry.frame(ratio:)`.
/// 还原 lives in the crop bar, not on this mask.
public struct MiniCropGapOverlay: View {
    public let shape: CropGapShape
    public let cropSize: CGSize

    public init(shape: CropGapShape, cropSize: CGSize) {
        self.shape = shape
        self.cropSize = cropSize
    }

    public var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ZStack {
                Color.black.opacity(0.45)
                    .mask(
                        Rectangle()
                            .overlay(
                                Group {
                                    if shape == .circle {
                                        Circle().frame(width: cropSize.width, height: cropSize.height)
                                    } else {
                                        Rectangle().frame(width: cropSize.width, height: cropSize.height)
                                    }
                                }
                                .blendMode(.destinationOut)
                            )
                    )
                    .compositingGroup()
                    .allowsHitTesting(false)

                if shape == .circle {
                    Circle()
                        .stroke(Color.white.opacity(0.9), lineWidth: 1.5)
                        .frame(width: cropSize.width, height: cropSize.height)
                } else {
                    Rectangle()
                        .stroke(Color.white.opacity(0.9), lineWidth: 1.5)
                        .frame(width: cropSize.width, height: cropSize.height)
                        .overlay(
                            Path { path in
                                let thirdW = cropSize.width / 3
                                let thirdH = cropSize.height / 3
                                path.move(to: CGPoint(x: thirdW, y: 0))
                                path.addLine(to: CGPoint(x: thirdW, y: cropSize.height))
                                path.move(to: CGPoint(x: thirdW * 2, y: 0))
                                path.addLine(to: CGPoint(x: thirdW * 2, y: cropSize.height))
                                path.move(to: CGPoint(x: 0, y: thirdH))
                                path.addLine(to: CGPoint(x: cropSize.width, y: thirdH))
                                path.move(to: CGPoint(x: 0, y: thirdH * 2))
                                path.addLine(to: CGPoint(x: cropSize.width, y: thirdH * 2))
                            }
                            .stroke(Color.white.opacity(0.4), lineWidth: 0.75)
                        )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

