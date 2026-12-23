import SwiftUI

/// 给故事那一页用：progress 0 立着、1 倒平。外面这样叫：
/// `withAnimation(.linear(duration: SRGroundFold.fallDuration)) { progress = 1 }`；立起来用 riseDuration 回到 0。
/// 快慢已经写在四种倒法里了，外面一定用匀速。减弱动态时不倒，过半直接换。
public struct SRGroundFoldModifier: ViewModifier, Animatable {
    public var progress: Double
    private let look: DGLook, camera: DGCamera
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.accessibilityReduceTransparency) private var reducedTransparency

    public init(progress: Double, look: DGLook, camera: DGCamera) { self.progress = progress; self.look = look; self.camera = camera }
    public var animatableData: Double { get { progress } set { progress = newValue } }

    public func body(content: Content) -> some View {
        let p = reducedMotion ? (progress < 0.5 ? 0 : 1) : min(1, max(0, progress)), pose = SRGroundFold().pose(at: p, look: look)
        content
            .frame(width: camera.width, height: camera.height)
            .blur(radius: look == .stardust && !reducedTransparency && p > 0.02 && p < 0.99 ? pose.dissolve * 5 : 0)
            .mask { SRGroundTear(look: look, dissolve: p <= 0.02 || p >= 1 ? 0 : pose.dissolve) }
            .opacity(pose.textOpacity)
            .modifier(SRGroundTilt(angle: reducedMotion ? 0 : pose.angle, camera: camera))
            .allowsHitTesting(p < 0.001)
            .accessibilityHidden(p > 0.5)
    }
}

public extension View {
    func groundFold(_ progress: Double, look: DGLook, camera: DGCamera) -> some View {
        modifier(SRGroundFoldModifier(progress: progress, look: look, camera: camera))
    }
}

private struct SRGroundTilt: GeometryEffect {
    var angle: Double, camera: DGCamera
    func effectValue(size: CGSize) -> ProjectionTransform {
        guard angle > 0.01 else { return ProjectionTransform() }
        let m = SRGroundFold.matrix(angle: angle, camera: camera)
        var t = ProjectionTransform()
        t.m11 = m[0]; t.m12 = m[1]; t.m13 = m[2]
        t.m21 = m[3]; t.m22 = m[4]; t.m23 = m[5]
        t.m31 = m[6]; t.m32 = m[7]; t.m33 = m[8]
        return t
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
