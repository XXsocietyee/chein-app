#if canImport(UIKit)
/// 入口：每一块形状一个，按哪一套叫哪一套自己的那一段。一套都不落到别套。城市的页是透明的，底下直接就是壳，没有纸芯那一层（srPassUnder），画的时候也跳过。
extension SRPassportShader {
    static let parts = """
    #define LOOK_ int(uGo.z + 0.5)
    fragment float4 srPassPlate(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]]) {
        int look = LOOK_; return look == 0 ? stardust::plate(i, K_) : look == 1 ? paper::plate(i, K_) : look == 2 ? survival::plate(i, K_) : cyber::plate(i, K_);
    }
    fragment float4 srPassSide(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]]) {
        int look = LOOK_; return look == 0 ? stardust::side(i, K_) : look == 1 ? paper::side(i, K_) : look == 2 ? survival::side(i, K_) : cyber::side(i, K_);
    }
    fragment float4 srPassUnder(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]]) {
        int look = LOOK_; return look == 0 ? stardust::lining(i, K_) : look == 1 ? paper::lining(i, K_) : look == 2 ? survival::lining(i, K_) : float4(0.0);
    }
    fragment float4 srPassFront(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]], texture2d<float> T_ [[texture(0)]]) {
        int look = LOOK_; return look == 0 ? stardust::front(i, K_, T_) : look == 1 ? paper::front(i, K_, T_) : look == 2 ? survival::front(i, K_, T_) : cyber::front(i, K_, T_);
    }
    fragment float4 srPassPage(Out i [[stage_in]], bool isFront [[front_facing]], constant float4 *K_ [[buffer(0)]], texture2d<float> ink [[texture(0)]], texture2d<float> stamped [[texture(1)]], texture2d<float> glow [[texture(2)]], texture2d<float> shine [[texture(3)]], texture2d<float> desk [[texture(4)]]) {
        if (uWt.z * (isFront ? 1.0 : -1.0) < 0.0) discard_fragment();
        int look = LOOK_; return look == 0 ? stardust::page(i, K_, ink, stamped) : look == 1 ? paper::page(i, K_, ink, stamped, shine) : look == 2 ? survival::page(i, K_, ink, stamped) : cyber::page(i, K_, ink, stamped, glow, shine, desk);
    }
    fragment float4 srPassThing(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]], texture2d<float> T_ [[texture(0)]]) {
        int look = LOOK_; return look == 0 ? stardust::thing(i, K_, T_) : look == 1 ? paper::thing(i, K_, T_) : look == 2 ? survival::thing(i, K_, T_) : cyber::thing(i, K_, T_);
    }
    fragment float4 srPassTool(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]], texture2d<float> T_ [[texture(0)]]) {
        int look = LOOK_; return look == 0 ? stardust::tool(i, K_) : look == 3 ? cyber::tool(i, K_, T_) : carved(i, K_, T_);
    }
    """
}
#endif
