#if canImport(UIKit)
import Foundation

/// 护照的着色器。书照 book.js 的 VS、LIB、FS，桌面照 book-bg.js 四套逐句转过来。写成字符串，运行时编译，不加 .metal 文件。
/// 常量一律四个一组：
///  0–2 镜头三列，w 是整本挪开多少 ｜ 3 半屏宽高、眼睛多远、放大 ｜ 4 中心 x y、纸往哪边偏、软封皮外沿多转多少 ｜ 5 半页宽、页高、壳边、圆角
///  6 上片的 1 cos sin（下片 1 1 0）、是不是下页 ｜ 7 离该在的地方多远 x、离中缝、离纸，朝哪面 ｜ 8 翻过去的纸：角度、弯多少、是不是它
///  9 10 两张照片的中心和半宽高 ｜ 11 它们的 cos sin ｜ 12 它们离纸多高、在不在 ｜ 13 上片的 cos sin、翻开多少、影子落不落在下页
/// 14 高光在哪、多亮、虹彩、扫过去的光走到哪 ｜ 15 画布像素、正对灯有多亮、压暗 ｜ 16 空中的纸的影子：多远、多软、多深，桌面暗多少
/// 17 墨多湿、这页多亮、哪面朝人、法线翻不翻 ｜ 18 颜色、透明 ｜ 19 小东西的反光、边上的灯、哪一套 ｜ 20 印的中心、墨洇到哪、印的半径
/// 21 落下几秒、合上几秒、钟、背景动不动 ｜ 22 屏宽、屏高、标题在哪一行、箔多亮 ｜ 23 半空的书 x y、转了多少、多高
/// 24 小东西的中心 x、离中缝、歪多少、放大 ｜ 25 影子的颜色 ｜ 26 章：多高、影子多实、多大、多深 ｜ 27 小东西的宽、高、在下页还是上页（±1）、翘不翘
enum SRPassportShader {
    static let slots = 28
    static let source = """
    #include <metal_stdlib>
    using namespace metal;
    #define uTr float3(K_[0].w, K_[1].w, K_[2].w)
    #define uV K_[3]
    #define uC K_[4]
    #define uB K_[5]
    #define uF K_[6]
    #define uD K_[7]
    #define uLf K_[8]
    #define uO K_[13]
    #define uW K_[14]
    #define uK K_[15]
    #define uLs K_[16]
    #define uWt K_[17]
    #define uTint K_[18]
    #define uGo K_[19]
    #define uSeal K_[20]
    #define uBg K_[21]
    #define uBr K_[22]
    #define uFa K_[23]
    #define uAt K_[24]
    #define uDim K_[25]
    #define uTool K_[26]
    #define uSize K_[27]
    #define CTX_ constant float4 *K_, float2 P_, texture2d<float> T_
    #define PASS_ K_, P_, T_

    constant float3 L = float3(-0.460, -0.620, 0.636);
    constexpr sampler smp(filter::linear, mip_filter::linear, address::clamp_to_edge);
    static float4 at(texture2d<float> t, float2 u) { return t.sample(smp, u); }
    // 两头可以倒着给，系统自带的那个不保证
    static float sm(float a, float b, float x) { float u = clamp((x - a) / (b - a), 0.0, 1.0); return u * u * (3.0 - 2.0 * u); }
    static float wrap(float x, float y) { return x - y * floor(x / y); }
    static float erf_(float x) { float s = x < 0.0 ? -1.0 : 1.0; x = abs(x); float d = 1.0 + x * (0.278393 + x * (0.230389 + x * (0.000972 + x * 0.078108))); d *= d; return s * (1.0 - 1.0 / (d * d)); }
    static float span(float x, float h, float s) { return 0.5 * (erf_((x + h) / s) - erf_((x - h) / s)); }
    static float rr(float2 p, float2 h, float r) { float2 q = abs(p) - h + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
    static float cover(float d) { float w = max(length(float2(dfdx(d), dfdy(d))), 1e-4); return clamp(0.5 - d / w, 0.0, 1.0); }
    static float3 rain(float s) { return 0.5 + 0.5 * cos(6.2832 * (s * 1.05 + float3(0.0, 0.33, 0.67))); }

    struct Out { float4 position [[position]]; float3 p; float3 n; float2 u; float2 l; };

    // 上片绕中缝转 uF；软封皮从中缝往外一路弯过去，外沿多转 uC.w
    static float3 fold(constant float4 *K_, float3 p, float along) {
        if (uF.x > 0.0) return p;
        if (abs(uC.w) > 1e-3) {
            float a = atan2(uF.z, uF.y), k = uC.w / uB.y, t = a + k * along;
            return float3(p.x, -(sin(t) - sin(a)) / k + p.z * sin(t), -(cos(t) - cos(a)) / k + p.z * cos(t));
        }
        return float3(p.x, -p.y * uF.y + p.z * uF.z, p.y * uF.z + p.z * uF.y);
    }
    static Out place(constant float4 *K_, float3 a, float3 n, float2 u) {
        Out o; float3x3 M = float3x3(K_[0].xyz, K_[1].xyz, K_[2].xyz);
        if (uLf.z > 0.5) {   // 翻过去的那一张：从中缝长出来的一段圆弧
            float k = uLf.y * (1.0 + uC.z * a.x), t = uLf.x, A = t + k * a.y, s = sin(A), c = cos(A);
            float2 q = abs(k) < 1e-5 ? float2(cos(t), sin(t)) * a.y : float2(s - sin(t), cos(t) - c) / k;
            o.p = float3(a.x, q.x - a.z * s, q.y + a.z * c); o.n = M * float3(n.x, n.y * c - n.z * s, n.y * s + n.z * c);
        } else {
            o.p = fold(K_, a, a.y);
            float t = atan2(uF.z, uF.y) + uC.w * a.y / uB.y;
            o.n = M * (uF.x > 0.0 ? n : float3(n.x, -n.y * cos(t) + n.z * sin(t), n.y * sin(t) + n.z * cos(t)));
        }
        o.u = u; o.l = float2(a.x, a.y * uF.x);
        float3 p = (M * o.p - uTr) * uV.w; float w = 1.0 - p.z / uV.z;
        o.position = float4((p.x + uC.x * w) / uV.x, -(p.y + uC.y * w) / uV.y, 0.0, w);
        return o;
    }
    vertex Out srPassMesh(uint id [[vertex_id]], constant float4 *K_ [[buffer(0)]], const device float *m [[buffer(1)]]) {
        const device float *q = m + id * 8;
        return place(K_, float3(q[0], q[1], q[2]), float3(q[3], q[4], q[5]), float2(q[6], q[7]));
    }
    // 照片、贴纸、东西、章：一张 6 × 10 的格子，摆到 uAt（中心 x、离中缝多远、歪多少、放大），照片下边自己翘开一点
    vertex Out srPassCard(uint id [[vertex_id]], constant float4 *K_ [[buffer(0)]]) {
        uint cell = id / 6, k = id % 6; float2 c = float2(k == 2 || k == 3 || k == 5 ? 1.0 : 0.0, k == 1 || k == 4 || k == 5 ? 1.0 : 0.0);
        float2 u = (float2(float(cell % 6), float(cell / 6)) + c) / float2(6.0, 10.0), q = (u - 0.5) * uSize.xy * uAt.w; float C = cos(uAt.z), S = sin(uAt.z), low = uSize.z;
        float2 p = float2(q.x * C - q.y * S, q.x * S + q.y * C); float e = uSize.w, z = e > 0.0 ? 1.5 + e * (5.0 * u.y * u.y + 10.0 * (u.x - 0.5) * (u.x - 0.5) * u.y) : 1.2;
        float3 n = normalize(float3(-e * 20.0 * (u.x - 0.5) * u.y / uSize.x, -low * e * 10.0 * u.y / uSize.y, 1.0));
        return place(K_, float3(uAt.x + p.x, uAt.y + low * p.y, z) + uD.xyz, n, u);
    }

    // 一片宽而软的高光斜着压过两页；角度变，它就走
    static float band(float2 l, float3 n, constant float4 *K_) { return (l.x * 0.62 + l.y * 0.78) / (uB.x * 2.0) + n.y * 1.7 - n.x * 0.5 + uW.x; }
    static float flash(float2 l, constant float4 *K_) { return (l.x * 0.70 + l.y * 0.72) / (uB.x * 2.0) + uW.w; }
    static float under(float y, constant float4 *K_) { return 1.0 - uLs.z * sm(uLs.x + uLs.y, uLs.x - uLs.y, abs(y)); }
    // 照片的影子：掉得远，边很软，一直落到中缝上
    static float cards(float2 p, constant float4 *K_) {
        float W = uB.x * 2.0, k = 0.0;
        for (int i = 0; i < 2; i++) {
            float4 a = K_[9 + i]; float2 q = i == 0 ? K_[11].xy : K_[11].zw, h = i == 0 ? K_[12].xy : K_[12].zw;
            if (a.z <= 0.0 || h.y <= 0.0) continue;
            float s = 0.0, up = h.x;
            for (int j = 0; j < 3; j++) {
                float2 o = j == 0 ? float2(0.042, 0.096) : j == 1 ? float2(0.030, 0.042) : float2(0.005, 0.007);
                float r = j == 0 ? 0.088 : j == 1 ? 0.046 : 0.011, m = j == 0 ? 0.60 : j == 1 ? 0.42 : 0.24;
                o = o * (1.0 + up * 1.5) + float2(0.12, 0.16) * up; r += up * 0.10; m *= h.y * (1.0 - 0.55 * up) * (j == 2 ? 1.0 - min(1.0, up * 6.0) : 1.0);
                float2 l = p - a.xy - o * W; l = float2(l.x * q.x + l.y * q.y, -l.x * q.y + l.y * q.x);
                s = 1.0 - (1.0 - s) * (1.0 - m * span(l.x, a.z, r * W) * span(l.y, a.w, r * W));
            }
            k = 1.0 - (1.0 - k) * (1.0 - s);
        }
        return k * uO.z;
    }
    // 上片整块的影子落在离它 d 的平面上
    static float slab(float2 p, float d, float s0, constant float4 *K_) {
        float e = -uO.x + 0.97 * uO.y; e = abs(e) < 0.03 ? (e < 0.0 ? -0.03 : 0.03) : e;
        float h = uB.y + uB.z, y = (p.y - 0.97 * d) / e, z = clamp(y, 0.0, h) * uO.y + d, s = s0 + z * 0.075;
        return span(p.x - 0.40 * z, uB.x + uB.z, s) * span(y - h * 0.5, h * 0.5, s / abs(e));
    }

    // ---- 桌面：book-bg.js ----
    static float bh(float2 p){p=fract(p*float2(.1031,.1030));p+=dot(p,p.yx+33.33);return fract((p.x+p.y)*p.x*7.13+p.y);}
    static float bn(float2 p){float2 i=floor(p),f=fract(p);f=f*f*f*(f*(f*6.-15.)+10.);return mix(mix(bh(i),bh(i+float2(1.,0.)),f.x),mix(bh(i+float2(0.,1.)),bh(i+1.),f.x),f.y);}
    static float3 away(CTX_, float2 p){float r=uB.w+uB.z;float2 b=float2(uB.x+uB.z,(uB.y+uB.z)*.5)-r,c=p-float2(0.,(uB.y+uB.z)*.5),o=c-clamp(c,-b,b);float l=length(o);return float3(l-r,o/max(l,1e-3));}
    static float bgk(CTX_, float2 p,float k){if(uFa.w<=0.)return k;float z=uFa.w,h=uB.y+uB.z,c=cos(uFa.z),s=sin(uFa.z);float2 q=p-uFa.xy-float2(.723,.975)*z-float2(0.,h*.5);q=float2(c*q.x+s*q.y,-s*q.x+c*q.y);float r=9.+z*.13,m=.88/(1.+z*.0016)*span(q.x,uB.x+uB.z,r)*span(q.y,h*.5,r);return mix(m,max(k,m),sm(12.,0.,z));}
    static float specks(CTX_, float2 p,float t,float n,float reach,float up,float sz){float s=0.;float2 c=p-float2(0.,(uB.y+uB.z)*.5),b=float2(uB.x+uB.z,(uB.y+uB.z)*.5);for(int j=0;j<6;j++){float J=float(j),v=.45+.13*J,air=min(t,1.5*up*v),z=max(0.,150.*up*v*air-100.*air*air);float2 q=c+float2(0.,z*.42);float R=length(q),far=reach*v*(1.-exp(-t*3.4));float2 u=abs(q)/max(R,1e-3);if(R-min(b.x/max(u.x,1e-3),b.y/max(u.y,1e-3))>far+10.)continue;float a=atan2(q.y,q.x)/6.28318*n+J*.37;for(int i=-1;i<2;i++){float id=floor(a)+float(i),w=wrap(id,n),h=bh(float2(w,J*7.+3.)),g=bh(float2(w+31.,J*5.+1.)),th=(id+.2+.6*h-J*.37)/n*6.28318;float2 d=float2(cos(th),sin(th));float e=min(b.x/max(abs(d.x),1e-3),b.y/max(abs(d.y),1e-3)),D=e-3.+reach*(.18+.82*g*g)*v*(1.-exp(-t*3.4)),r=sz*(.55+.9*h*h);float l=length(q-d*D);s+=sm(r+.55,r-.35,l)*(.35+.65*g)*step(.18,h);}}return s*sm(0.,.05,t);}
    static float3 wave(float d,float t,float sp,float amp,float dec){if(t<=0.||t>2.6)return float3(0.);float r=t*sp*(1.-.12*t),w=20.+r*.20,x=(d-r+w*.6)/w,e=exp(-x*x)*exp(-t*dec)*sm(-6.,10.,d+t*60.),a=(d-r)*.125;return float3(sin(a)*e*amp,cos(a)*e,e);}
    namespace stardust {
    static float3 bg(CTX_, float2 q){float2 R=uBr.xy,x=q*R;float T=uBg.z;float2 fl=float2(bn(x*.0085+float2(T*.13,3.)),bn(x*.0085+float2(7.,-T*.11)))-.5+.4*(float2(bn(x*.021+float2(9.,T*.17)),bn(x*.021+float2(-T*.15,2.)))-.5);float3 a=away(PASS_, P_),w=wave(a.x,uBg.x,430.,10.,1.15)+wave(a.x,uBg.x-.24,400.,6.,1.3)+wave(a.x,uBg.y,330.,8.,1.5);float2 of=(fl*26.+a.yz*w.x)*uBg.w;
    float3 c=at(T_,q+of/R).rgb;float l=dot(c,float3(.3,.5,.2)),ln=sm(.17,.36,l),ph=bn(x*.0062+float2(0.,T*.03))*11.+(x.x*.4+x.y)*.006-T*1.05,g=pow(.5+.5*sin(ph),5.);
    c+=float3(.62,.72,.98)*ln*(g*.42+w.z*1.9)*uBg.w;c*=1.+w.y*dot(a.yz,normalize(L.xy))*.72*uBg.w;c+=float3(.46,.53,.72)*pow(max(w.y,0.),4.)*.15*uBg.w;return c;}
    static float3 bgd(CTX_, float3 c){float t=uBg.y;if(t<=0.||t>2.2||uBg.w<=0.)return c;float3 a=away(PASS_, P_);if(a.x<-3.||a.x>270.)return c;float s=specks(PASS_, P_,t,120.,250.,1.,.95),f=1.-sm(.95,2.1,t);float r=150.*(1.-exp(-t*3.)),p=exp(-pow((a.x-r*.7)/(16.+r*.55),2.))*step(0.,a.x)*exp(-t*3.2)*sm(0.,.06,t)*(.35+.9*bn(P_*.03+float2(0.,-t*2.)));return c+float3(.80,.86,1.)*(s*f*.95+p*.30);}
    }
    namespace paper {
    static float fold(CTX_, float2 p){float3 a=away(PASS_, p);float2 c=p-float2(0.,(uB.y+uB.z)*.5),u=normalize(c*float2(.62,1.)+1e-3)*2.6;float tw=a.x*.0016;u=float2(u.x-u.y*tw,u.y+u.x*tw);float n=bn(u*1.5+4.)*.7+bn(u*3.1+11.)*.3,r=1.-sm(.0,.62,abs(n*2.-1.));return r*exp(-max(a.x,0.)/78.)*sm(-8.,30.,a.x)*24.;}
    static float3 bg(CTX_, float2 q){float2 R=uBr.xy,x=q*R;float T=uBg.z,t=uBg.x,A=t>0.&&t<2.6?sm(0.,.08,t)*1.45*exp(-t*1.55)*(1.-sm(2.,2.6,t)):0.;float3 a=away(PASS_, P_);float2 G=float2(0.);if(A>.002&&a.x>-4.){float h=fold(PASS_, P_);G=float2(fold(PASS_, P_+float2(2.,0.))-h,fold(PASS_, P_+float2(0.,2.))-h)*.5*A;}
    float3 w=wave(a.x,t,330.,6.,1.5)+wave(a.x,uBg.y,260.,5.,1.9);float3 c=at(T_,q+(G*7.+a.yz*w.x)*uBg.w/R).rgb;float s=clamp(dot(G,-L.xy)*1.5,-.42,.34)+w.y*dot(a.yz,L.xy)*.13;c*=1.+s*uBg.w;c*=1.-.34*exp(-max(a.x,0.)/20.)*A*uBg.w;
    float f=bn(x*float2(.9,.16))*.5+bn(x*float2(.23,1.1)+7.)*.5,b=dot(q,float2(.82,.40))-(.55+.62*sin(T*.70-1.9));c*=1.+uBg.w*(exp(-b*b/.045)*(.22+.20*f)-.05);
    float o=uBg.y;if(o>0.&&o<2.4&&a.x>-2.&&uBg.w>0.){float r=175.*(1.-exp(-o*3.4)),z=sm(r+4.,r-22.,a.x)*exp(-max(o-.18,0.)*1.7)*(1.-sm(1.8,2.4,o));float2 d=float2(-a.z,a.y);float n=bn(float2(dot(P_,d)*1.15,a.x*.10))*.6+bn(float2(dot(P_,d)*2.4,a.x*.22)+5.)*.4;c*=1.+z*(-dot(a.yz,L.xy)*.38+(n-.5)*.42);c*=1.-.16*exp(-pow((a.x-r)/13.,2.))*exp(-o*2.6);}return c;}
    static float3 bgd(CTX_, float3 c){float t=uBg.y;float3 a=away(PASS_, P_);if(t<=0.||t>1.9||uBg.w<=0.||a.x<-3.||a.x>190.)return c;return mix(c,float3(1.,.70,.58),min(1.,specks(PASS_, P_,t,64.,170.,1.2,.85)*(1.-sm(.7,1.8,t))*.42));}
    }
    namespace survival {
    static float3 run(float2 p,float T,float s,float k){p/=s;float i=floor(p.x),h=bh(float2(i,k)),v=T*(.22+.34*h);v+=.16*sin(v*7.+h*20.);float y=p.y/3.6-v+h*9.,j=floor(y),n=bh(float2(i,j)+k*3.);if(n<.52)return float3(0.);float x=fract(p.x)-.5-(n-.76)*1.3-.05*sin(p.y*2.1+n*30.)-.03*sin(p.y*5.3),dy=(fract(y)-.72)*3.6,r=.075+.060*fract(n*17.);float2 d=float2(x,dy*(dy<0.?.62:.95))/r;float m=sm(1.,.72,length(d)),tr=sm(.75,.25,abs(x)/r*1.7)*step(dy,0.)*sm(-2.3,-.1,dy)*.55;return m>.02?float3(d,m):float3(x/r*1.6,0.,tr);}
    static float3 bead(float2 p,float s,float k){p/=s;float2 i=floor(p),o=float2(bh(i+k),bh(i+k+19.))*.5+.25;float n=bh(i+k+47.),r=.10+.16*n*n;float2 d=(p-i-o)/r;return float3(d,sm(1.,.7,length(d))*step(.74,n));}
    static float3 wet(CTX_, float3 c,float2 q,float3 d,float g){if(d.z<=0.)return c;float3 b=at(T_,q-d.xy*3.2/uBr.xy).rgb;float hi=sm(.34,.12,length(d.xy-float2(-.36,-.42))),lo=sm(.45,1.,dot(d.xy,float2(.6,.72)))*.5,ed=sm(.55,1.,length(d.xy));float3 w=b*(1.16-.52*ed)+float3(.10,.115,.13)*lo+float3(.62,.69,.74)*hi*.42;return mix(c,w,d.z*g);}
    static float3 leaf(CTX_, float3 c,float2 x){float a=uBg.x,b=uBg.y,e=a>0.?1.-exp(-a*3.6):0.,f=b>0.?1.-exp(-b*3.2):0.,z=(a>0.&&a<.8?26.*sin(a/.8*3.1416)*(1.-.4*a):0.)+(b>0.&&b<.9?34.*sin(b/.9*3.1416)*(1.-.4*b):0.),an=.55+.42*e+.62*f+.010*z*sin(a>0.&&a<1.?a*13.:b*12.);float2 o=float2(uBr.x*.775+11.*e+20.*f,uBr.y*.688+7.*e+17.*f);float S=25.*(1.+z*.006),A=cos(an),B=sin(an);
    for(int i=0;i<2;i++){float2 p=x-o-(i==0?float2(.72,.97)*(z+2.2):float2(0.,-z*.45));p=float2(A*p.x+B*p.y,-B*p.x+A*p.y)/S;float sf=i==0?.10+z*.012:.045,u=p.x,w=.43*(1.-u*u)*(1.-.32*u)*(1.+.10*sin(u*31.+sign(p.y)*1.3))*step(abs(u),1.)+.0,k=p.y-.07*sin(u*2.6);float m=sm(sf,-sf*.3,abs(k)-w)*step(abs(u),1.02);float st=sm(.040,.015,abs(k+.02))*step(-1.42,u)*step(u,-.8);m=max(m,st);
    if(i==0)c*=1.-.62*m/(1.+z*.03);else{float v=sm(.05,.0,abs(k))+.5*sm(.10,.02,abs(fract((u-abs(k)*.9)*4.6)-.5)*.7)*sm(.0,.1,abs(k));float3 l=mix(float3(.30,.165,.070),float3(.47,.29,.12),bn(p*5.+3.))*(k<0.?1.18:.80)*(.86+.3*bn(p*float2(3.,9.)+8.));l+=float3(.12,.08,.035)*v*.7;l*=1.-.35*sm(.16,.0,w-abs(k));c=mix(c,l,m);}}return c;}
    static float3 bg(CTX_, float2 q){float2 x=q*uBr.xy;float3 c=at(T_,q).rgb;if(uBg.w<=0.)return c;float T=uBg.z;float3 a=away(PASS_, P_),w=wave(a.x,uBg.x,520.,1.,1.4)+wave(a.x,uBg.y,420.,1.,1.7);float2 y=x+float2(0.,w.z*14.*abs(sin(a.x*.12-uBg.x*30.)));
    float3 r=run(y,T,74.,3.),s=run(y+float2(23.,90.),T*1.25,49.,8.),b=bead(y,19.,2.),e=bead(y+7.,37.,5.);b.z*=1.-min(1.,r.z*2.);float tt=sm(17.,34.,abs(x.y-uBr.w));r.z*=tt;s.z*=tt;b.z*=tt;e.z*=tt;c=wet(PASS_, c,q,b,.5);c=wet(PASS_, c,q,e,.85);c=wet(PASS_, c,q,s,.8);c=wet(PASS_, c,q,r,1.);c*=1.+w.y*dot(a.yz,normalize(L.xy))*.42;return leaf(PASS_, c,x);}
    static float3 bgd(CTX_, float3 c){if(uBg.w<=0.)return c;float t=uBg.x,o=uBg.y;float3 a=away(PASS_, P_);if(a.x<-3.||a.x>300.)return c;
    if(t>0.&&t<1.3){float s=specks(PASS_, P_,t*1.25,54.,120.,1.7,1.35),p=specks(PASS_, P_+3.,t,110.,190.,.8,.9);c=mix(c,float3(.44,.225,.115),min(1.,p*(1.-sm(.5,1.3,t))*.75));c+=float3(.66,.72,.77)*s*(1.-sm(.35,.8,t))*.72;}
    if(o>0.&&o<2.3){float r=170.*(1.-exp(-o*2.5)),n=bn(P_*.021+a.yz*-o*1.1)*.6+bn(P_*.055+a.yz*-o*2.+7.)*.4,z=sm(r+56.,r*.12,a.x+(bn(float2x2(float2(.8,.6),float2(-.6,.8))*P_*.026+a.yz*-o*.9+3.)*.5+bn(float2x2(float2(.6,-.8),float2(.8,.6))*P_*.061+a.yz*-o*1.6)*.32+bn(P_*.14+9.)*.18-.5)*120.)*exp(-o*2.1)*sm(0.,.06,o)*(.35+1.1*n)*(.6+.4*bn(P_*.6));c=mix(c,float3(.40,.38,.345),min(.6,z*.72));c=mix(c,float3(.60,.55,.46),min(1.,specks(PASS_, P_,o,128.,230.,1.,.85)*(1.-sm(.9,2.1,o))*.5));}return c;}
    }
    namespace cyber {
    static float sat(float3 c){return max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));}
    static float3 bg(CTX_, float2 q){float2 R=uBr.xy,x=q*R;float3 c=at(T_,q).rgb;if(uBg.w<=0.)return c;float T=uBg.z;float3 a=away(PASS_, P_),w=wave(a.x,uBg.x,400.,1.5,1.05)+wave(a.x,uBg.y,340.,1.3,1.5);
    float n=bn(float2(x.y*.030-T*.85,2.))-.5,m=bn(float2(x.y*.085-T*1.7,7.))-.5;float2 o=float2(n*15.+m*3.+w.x*15.,w.y*4.);float3 d=at(T_,q+o/R).rgb;float k=sm(.035,.16,max(sat(c),sat(d)));float3 e=mix(c,d,k);float l=bn(float2(x.x*.018,x.y*.013-T*.42))*.75+bn(float2(x.x*.05+9.,x.y*.045-T*1.1))*.45;e*=mix(1.,.52+.95*l,k);
    float2 h=float2(2.6,0.)/R;float g=dot(c,float3(.33)),v=.25*dot(at(T_,q+h.xy).rgb+at(T_,q-h.xy).rgb+at(T_,q+float2(0.,2.6/R.y)).rgb+at(T_,q-float2(0.,2.6/R.y)).rgb,float3(.33)),j=sm(.006,.030,v-g),p=pow(bn(float2(x.x*.011+x.y*.004,x.y*.014-T*.50)),2.5)*2.2;float3 nc=mix(float3(.78,.86,.16),float3(.10,.82,.90),sm(.18,.55,q.x));e+=nc*j*(p*.70+w.z*1.3);
    e+=nc*max(w.y,0.)*w.z*.075;e*=1.+w.y*.16;
    float b=uBg.y;if(b>0.&&b<1.4)e*=1.-.84*sm(.02,.07,b)*(1.-sm(.13,.24,b))+.55*sm(.16,.26,b)*exp(-max(b-.26,0.)*5.);return e;}
    static float3 bgd(CTX_, float3 c){float t=uBg.y;float3 a=away(PASS_, P_);if(t<=0.||t>1.6||uBg.w<=0.||a.x<-3.||a.x>210.)return c;return c+float3(.45,.90,.95)*specks(PASS_, P_,t,70.,190.,1.3,.8)*(1.-sm(.6,1.5,t))*.5;}
    }
    fragment float4 srPassDesk(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]], texture2d<float> T_ [[texture(0)]]) {
        float2 q = i.position.xy / uK.xy, P_ = i.p.xy; int look = int(uGo.z + 0.5);
        float3 c = look == 0 ? stardust::bg(PASS_, q) : look == 1 ? paper::bg(PASS_, q) : look == 2 ? survival::bg(PASS_, q) : cyber::bg(PASS_, q);
        if (look == 0) {   // 书底下那盏灯：比书亮、比书灰，书才浮得出来
            float l = mix(0.13, dot(c, float3(0.3, 0.5, 0.2)), 0.62); float2 o = (q - 0.42) * float2(1.5, 1.05); float pool = exp(-dot(o, o) * 2.6);
            c = mix(float3(l), mix(float3(0.13), c, 0.62), 0.40) * (0.66 + 1.75 * pool) + float3(0.055, 0.061, 0.078) * pool;
        }
        float W = uB.x * 2.0, h = uB.y + uB.z, d = 0.072 * W, s0 = look == 1 ? 0.026 : 0.030; float2 p = P_;
        float a = span(p.x - 0.022 * W, uB.x + uB.z, s0 * W) * span(p.y - h * 0.5 - d, h * 0.5, s0 * W), b = slab(p, d, s0 * W, K_), t = span(p.x - 0.006 * W, uB.x + uB.z, 0.012 * W) * span(p.y - h * 0.5 - 0.014 * W, h * 0.5, 0.012 * W);
        float k = look == 1 ? 1.0 - (1.0 - 0.50 * a) * (1.0 - 0.50 * b * (1.0 - a)) * (1.0 - 0.35 * t) : 1.0 - (1.0 - 0.62 * a) * (1.0 - 0.62 * b * (1.0 - a)) * (1.0 - 0.45 * t);
        k = bgk(PASS_, p, k); c *= mix(float3(1.0), uDim.rgb, k);
        c = look == 0 ? stardust::bgd(PASS_, c) : look == 1 ? paper::bgd(PASS_, c) : look == 2 ? survival::bgd(PASS_, c) : cyber::bgd(PASS_, c);
        if (look == 3) {   // 侧面漏出来的光洒在湿地上；还在半空时光没洒到
            float top = min(0.0, -h * uO.x), r = rr(p - float2(0.0, (top + h) * 0.5 + 4.0), float2(uB.x + uB.z, (h - top) * 0.5), uB.w);
            float g = exp(-max(r, 0.0) / (0.055 * W)) * 0.17 + exp(-max(r, 0.0) / (0.17 * W)) * 0.085;
            c += float3(0.20, 0.90, 0.97) * g * (uFa.w > 0.0 ? sm(90.0, 0.0, uFa.w) : 1.0) * (0.35 * uGo.y + 1.3 * max(uGo.y - 1.0, 0.0)) * (0.30 + 2.6 * dot(c, float3(0.33))) * sm(-6.0, 2.0, r);
        }
        return float4(mix(c, float3(0.02), uLs.w), 1.0);
    }

    // ---- 书 ----
    fragment float4 srPassPlate(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]]) {
        float2 l = i.l; float d = rr(l, uB.xy + uB.z, uB.w + uB.z), a = cover(d);
        float e = sm(-2.4, -0.4, d), q = dot(normalize(l - clamp(l, -uB.xy + uB.w, uB.xy - uB.w) + 1e-4), normalize(L.xy));
        float3 c = uTint.rgb * 0.78 + (uTint.rgb * 0.5 + 0.22) * e * max(q, 0.0);
        if (uGo.z > 2.5) c += float3(0.66, 0.95, 0.98) * 0.4 * exp(min(d, 0.0)) * uGo.y;
        c *= 1.0 - 0.55 * cards(l, K_);
        return float4(c * a, a);
    }
    fragment float4 srPassSide(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]]) {
        float3 n = normalize(i.n); float l = 0.50 + 0.62 * max(dot(n, L), 0.0) + 0.22 * max(n.z, 0.0); float3 c = uTint.rgb * l;
        if (uTint.w > 0.5) c *= 0.88 + 0.12 * step(0.5, fract(i.u.y * 5.0)); else c += (uTint.rgb + 0.12) * sm(0.72, 1.0, 1.0 - i.u.y);
        if (uGo.z > 2.5) c += float3(0.43, 0.92, 0.97) * (0.5 * exp(-i.u.y / 0.30) + 0.08) * uGo.y * l;
        return float4(c, 1.0);
    }
    fragment float4 srPassUnder(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]]) {
        float a = cover(rr(i.l, uB.xy - 0.6, uB.w)); return float4(uTint.rgb * 0.82 * a, a);
    }
    fragment float4 srPassFront(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]], texture2d<float> T_ [[texture(0)]]) {
        float2 l = i.l; float d = rr(l, uB.xy + uB.z, uB.w + uB.z), a = cover(d); float3 c = at(T_, i.u).rgb;
        float s = band(float2(l.x, abs(l.y) - uB.y * 0.5), -i.n, K_), g = exp(-s * s / 0.028), lit = clamp(dot(normalize(-i.n), L) / 0.62, 0.45, 1.15);
        if (uGo.z > 1.5 && uGo.z < 2.5) return float4(c * lit * a, a);   // 帆布不反光
        float b = max(c.r, max(c.g, c.b)); c *= 1.0 + b * (0.35 + 2.1 * g); c += mix(uTint.rgb * 2.2, rain(s * 1.6) * 0.42, 0.5) * g * (0.20 + b * 0.7);
        c *= lit; c += (uTint.rgb * 1.4 + 0.14) * sm(-2.0, -0.5, d) * 0.5 * (uGo.z > 2.5 ? uGo.y : 1.0);
        return float4(c * a, a);
    }
    // 一页。贴图：0 平时的，1 盖过章的，2 自己发光的，3 光扫过才亮的
    fragment float4 srPassPage(Out i [[stage_in]], bool isFront [[front_facing]], constant float4 *K_ [[buffer(0)]], texture2d<float> ink [[texture(0)]], texture2d<float> stamped [[texture(1)]], texture2d<float> glow [[texture(2)]], texture2d<float> shine [[texture(3)]]) {
        if (uWt.z * (isFront ? 1.0 : -1.0) < 0.0) discard_fragment();
        float2 l = i.l; float W = uB.x * 2.0, d = rr(l, uB.xy, uB.w), a = cover(d), y = abs(l.y) / W;
        float2 u = float2(l.x / W + 0.5, l.y < 0.0 ? 1.0 + l.y / uB.y : l.y / uB.y); float3 n = normalize(i.n); if (uWt.w > 0.5) n = -n;
        float3 c = at(ink, u).rgb; float2 o = l - uSeal.xy; float far = length(o), mark = 0.0;
        if (uSeal.z > 0.0) {   // 墨从章底下往外洇，边上不齐
            float4 s = at(stamped, u); float3 full = c * (1.0 - s.a) + s.rgb; float in_ = 1.0 - sm(uSeal.z - 5.0, uSeal.z, far + (bn(l * 0.32) - 0.5) * 5.0);
            mark = sm(0.08, 0.35, length(full - c)) * in_; c = mix(c, full, in_);
        }
        float lam = clamp(dot(n, L), 0.0, 1.0) / uK.z; c *= mix(1.0, min(lam, 1.25), 0.62); c *= 1.0 - 0.30 * exp(-y / 0.007) - 0.10 * exp(-y / 0.034);
        float s = band(l, n, K_), g = exp(-s * s / 0.050); c *= mix(float3(1.0), 0.86 + 0.28 * rain(s), uW.z); c *= 0.975;
        float pa = sm(0.42, 0.84, dot(c, float3(0.3, 0.5, 0.2))); c += (float3(1.03, 1.02, 1.0) - c) * g * uW.y * (0.05 + 0.11 * uW.z + 1.05 * pa);   // 纸是亮的，墨是哑的
        float f = flash(l, K_), w = exp(-f * f / 0.045);
        if (uGo.z != 1.0) w = max(w, g * uW.y);   // 别的三套没有那道斜光，跟着灯走
        c *= 1.0 - 0.13 * uK.w * (1.0 - w); c += (1.05 - c) * exp(-f * f / 0.016) * 0.72 * pa;
        float4 line = at(shine, u) * clamp(1.25 * w, 0.0, 0.9); c = c * (1.0 - line.a) + line.rgb;
        c += at(glow, u).rgb * (uGo.z > 2.5 ? 0.35 + 0.65 * min(uGo.y, 1.6) : 1.0);
        if (uWt.x > 0.0 && mark > 0.0) {   // 湿墨：中间一片反光慢慢退
            float bl = bn(l * 0.11 + 3.0), wt = uWt.x * mark * (1.0 - 0.8 * sm(uWt.x - 0.25, uWt.x + 0.12, bl * 0.7 + 0.15)), q = (l.x * 0.6 + l.y * 0.8) / W - 0.62;
            c *= 1.0 - 0.34 * wt; c += float3(0.80, 0.86, 1.0) * wt * exp(-q * q * 26.0) * (0.10 + 0.62 * sm(0.35, 0.8, bl));
        }
        float k = cards(l, K_); if (uF.w > 0.5) k = 1.0 - (1.0 - k) * (1.0 - 0.56 * slab(i.p.xy, 0.0, 1.5, K_) * uO.w);
        c *= mix(float3(1.0), uGo.z == 1.0 ? float3(0.34, 0.31, 0.52) : float3(0.20, 0.18, 0.26), k * 0.86);
        if (uF.w > 0.5) {   // 碰到纸那一下光从印边上漏出来；章的影子越高越大越淡，越往右下
            float r = far / uSeal.w; c += float3(0.46, 0.58, 1.0) * uBr.w * (exp(-pow((r - 1.02) / 0.13, 2.0)) * 0.75 + exp(-r * r * 0.8) * 0.16) + mark * uBr.w * 0.75;
            float h = uTool.x, R = uSeal.w * uTool.z; c *= 1.0 - uTool.y * uTool.w / (1.0 + h * 0.8) * sm(1.10 + h * 0.5, 0.94 - h * 0.5, length(o - R * h * float2(0.55, 0.75)) / R);
        }
        c *= 1.0 - 0.06 * sm(-1.6, 0.0, d); c += 0.05 * sm(-1.8, -0.4, d) * step(l.x + l.y, 0.0); c *= uWt.y;
        c *= mix(float3(0.62, 0.56, 0.72), float3(1.0), under(l.y, K_) * 1.6 - 0.6);
        return float4(c * a, a);
    }
    fragment float4 srPassThing(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]], texture2d<float> T_ [[texture(0)]]) {
        float4 t = at(T_, i.u); float3 n = normalize(i.n); if (uD.w < 0.0) n = -n;
        t.rgb *= under(i.l.y, K_); float s = band(i.l, n, K_), g = exp(-s * s / 0.050), lam = clamp(dot(n, L), 0.0, 1.0) / uK.z, f = flash(i.l, K_);
        t.rgb *= mix(1.0, min(lam, 1.2), 0.45); t.rgb += (t.a - t.rgb) * g * uGo.x; t.rgb += (t.a - t.rgb) * exp(-f * f / 0.016) * 0.34;
        return t * uTint.w;
    }
    // 印模：一片深色的圆钢，底下是印的图样（book-stardust.js 的 die）
    fragment float4 srPassTool(Out i [[stage_in]], constant float4 *K_ [[buffer(0)]], texture2d<float> T_ [[texture(0)]]) {
        float2 p = (i.u - 0.5) * 2.1; float r = length(p), w = max(fwidth(r), 1e-4), a = clamp(0.5 - (r - 1.03) / w, 0.0, 1.0), an = atan2(p.y, p.x), br = 0.5 + 0.5 * cos(an * 2.0 + 1.1), t = at(T_, (i.u - 0.5) * 1.05 + 0.5).a;
        float3 c = mix(float3(0.075, 0.085, 0.17), float3(0.19, 0.22, 0.36), br * br) * (0.92 + 0.08 * sin(r * 210.0));
        c += float3(0.62, 0.70, 0.92) * sm(0.985, 1.02, r) * (0.35 + 0.65 * max(dot(p / max(r, 1e-3), normalize(L.xy)), 0.0)); c = mix(c, float3(0.93, 0.95, 1.0) * 0.8, t);
        return float4(c, 1.0) * a * uTint.w;
    }
    """
}
#endif
