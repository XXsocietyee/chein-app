import SwiftUI

/// 给故事那一页用：progress 0 立着、1 倒平。外面这样叫：
/// `withAnimation(.linear(duration: SRGroundFold.fallDuration)) { progress = 1 }`；立起来用 riseDuration 回到 0。
/// 快慢已经写在四种倒法里了，外面一定用匀速。减弱动态时不倒，过半直接换。
public struct SRGroundFoldModifier: ViewModifier, Animatable {
    public var progress: Double
    private let look: DGLook, camera: DGCamera, insets: EdgeInsets?
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.accessibilityReduceTransparency) private var reducedTransparency

    /// insets：页面自己守着安全区时，把刘海和横条多高传进来。这时不碰它的大小，它才拿得到安全区；
    /// 不传就把页面定成整屏，外面自己往上挪一个刘海。
    public init(progress: Double, look: DGLook, camera: DGCamera, insets: EdgeInsets? = nil) { self.progress = progress; self.look = look; self.camera = camera; self.insets = insets }
    public var animatableData: Double { get { progress } set { progress = newValue } }

    public func body(content: Content) -> some View {
        let p = reducedMotion ? (progress < 0.5 ? 0 : 1) : min(1, max(0, progress)), pose = SRGroundFold().pose(at: p, look: look)
        content
            .frame(width: insets == nil ? camera.width : nil, height: insets == nil ? camera.height : nil)
            .blur(radius: look == .stardust && !reducedTransparency && p > 0.02 && p < 0.99 ? pose.dissolve * 5 : 0)
            .mask { SRGroundTear(look: look, dissolve: p <= 0.02 || p >= 1 ? 0 : pose.dissolve).padding(.top, -(insets?.top ?? 0)).padding(.bottom, -(insets?.bottom ?? 0)) }
            .opacity(pose.textOpacity)
            .modifier(SRGroundTilt(angle: reducedMotion ? 0 : pose.angle, camera: camera, top: insets?.top ?? 0))
            .allowsHitTesting(p < 0.001)
            .accessibilityHidden(p > 0.5)
    }
}

public extension View {
    func groundFold(_ progress: Double, look: DGLook, camera: DGCamera, insets: EdgeInsets? = nil) -> some View {
        modifier(SRGroundFoldModifier(progress: progress, look: look, camera: camera, insets: insets))
    }
}

private struct SRGroundTilt: GeometryEffect {
    /// top：这一页从屏幕往下多少开始，镜头按整屏算。
    var angle: Double, camera: DGCamera, top: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        guard angle > 0.01 else { return ProjectionTransform() }
        let m = SRGroundFold.matrix(angle: angle, camera: camera)
        var t = ProjectionTransform()
        t.m11 = m[0]; t.m12 = m[1]; t.m13 = m[2]
        t.m21 = m[3]; t.m22 = m[4]; t.m23 = m[5]
        t.m31 = m[6]; t.m32 = m[7]; t.m33 = m[8]
        guard top != 0 else { return t }
        return ProjectionTransform(CGAffineTransform(translationX: 0, y: top)).concatenating(t).concatenating(ProjectionTransform(CGAffineTransform(translationX: 0, y: -top)))
    }
}

/// 字还剩哪些：末世是水从上往下冲掉，城市是十一片卷帘收起来，别的整页都在。
private struct SRGroundTear: Shape {
    var look: DGLook, dissolve: Double
    func path(in rect: CGRect) -> Path {
        guard dissolve > 0 else { return Path(rect) }
        var path = Path()
        switch look {
        case .stardust, .paper: return Path(rect)
        case .survival:
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            for i in 0...40 {
                let line = SRGroundFold.washLine(column: i, dissolve: dissolve)
                path.addLine(to: CGPoint(x: rect.minX + rect.width * CGFloat(i) / 40, y: rect.minY + rect.height * CGFloat(line)))
            }
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY)); path.closeSubpath()
        case .cyber:
            let slatHeight = rect.height / 11
            for i in 0..<11 {
                let left = CGFloat(SRGroundFold.slat(i, dissolve: dissolve))
                path.addRect(CGRect(x: rect.minX, y: rect.minY + slatHeight * CGFloat(i), width: rect.width, height: slatHeight * left))
            }
        }
        return path
    }
}
