/* sc-collection, drawn again (ui2-1222, spec handoff/ui2-1222/r5-phones.html #co, phones C1–C3).
   1 A dark cabinet. One object stands under the lamp on the same stand as on the 找到了 page; drag turns it. Under it the
     name (opens sc-item), then shop · 第 N 个 · day. Below one shelf per district with found / total on the right.
     Tap one on a shelf: the old object lifts out, the new one turns in, a white line marks its place on the shelf.
     The page opens with the newest found object.
   2 Not found yet: the lamp goes down, only the outline stands there, 还没找到 and 在<shop> (opens the shop).
     Hidden: a covered object (grey cloth), 盖着的一件 and the server's hint, nothing else: never a shop, a time or a name.
   3 Nothing found yet: the lamp shines on an empty stand, 还没有收藏, one button 去附近的店里找.
   4 The city name opens the cities with found / total. The i opens the existing about sheet (scp-about). The district
     chips are gone: the shelves replace them. The old state `district` opens the page scrolled to that shelf.
   Only what is certain has colour: not found is a black and white outline, and the words say it too.
   The objects are the spec's renderer: one small WebGL fragment shader and ONE context for all of them (no library).
   Every shelf object is drawn once; the big one only when something changes. Without WebGL the flat pictures stand in.
   Names, numbers and dates are prototype samples; the app takes the list, the districts and the cities from the server. */
(function (P) {
  'use strict';
  const SC = P.SC; if (!SC) return;
  const esc = P.esc;
  const I = P.icon;
  const at = P.ui.attrs;
  const RM = () => !!(SC.reduce ? SC.reduce() : matchMedia('(prefers-reduced-motion: reduce)').matches);

  /* ---------- the renderer (verbatim from the drawing): kinds 0 kettle 1 lantern 2 teapot 3 vinyl 4 steamer 5 umbrella 6 mould 8 cloth ---------- */
const FS=`precision highp float;uniform vec2 R;uniform float Y,P,L,S,K;
float cp(vec3 p,vec3 a,vec3 b,float ra,float rb){vec3 q=p-a,d=b-a;float h=clamp(dot(q,d)/dot(d,d),0.,1.);return length(q-d*h)-mix(ra,rb,h);}
/* a piece of a ring: axis (ax,ay), radius ra, half angle an, thickness rb */
float ct(vec3 p,float ax,float ay,float ra,float an,float rb){vec2 q=vec2(abs(p.x*ay-p.y*ax),p.x*ax+p.y*ay),s=vec2(sin(an),cos(an));float k=s.y*q.x>s.x*q.y?dot(q,s):length(q);return sqrt(max(dot(q,q)+p.z*p.z+ra*ra-2.*ra*k,0.))-rb;}
float sm(float a,float b,float k){float h=max(k-abs(a-b),0.)/k;return min(a,b)-h*h*k*.25;}
float cn(vec3 p,float h,float a,float b){vec2 q=vec2(length(p.xz),p.y),k1=vec2(b,h),k2=vec2(b-a,2.*h),c=vec2(q.x-min(q.x,q.y<0.?a:b),abs(q.y)-h),e=q-k1+k2*clamp(dot(k1-q,k2)/dot(k2,k2),0.,1.);float s=(e.x<0.&&c.y<0.)?-1.:1.;return s*sqrt(min(dot(c,c),dot(e,e)));}
float el(vec3 p,vec3 r){float a=length(p/r),b=length(p/(r*r));return a*(a-1.)/max(b,1e-4);}
float bx(vec3 p,vec3 b,float r){vec3 q=abs(p)-b;return length(max(q,0.))+min(max(q.x,max(q.y,q.z)),0.)-r;}
vec2 mn(vec2 a,vec2 b){return a.x<b.x?a:b;}
vec2 kett(vec3 p){
 float b=cn(p-vec3(0,-.34,0),.42,.78,.52)-.05;
 float t=sm(ct(p-vec3(.72,-.20,0),.7071,-.7071,.38,.80,.082),cp(p,vec3(1.10,-.22,0),vec3(1.09,.12,0),.080,.058),.03);
 t=sm(t,ct(p-vec3(1.36,.12,0),-.7660,.6428,.27,.70,.056),.03);t=sm(t,cp(p,vec3(1.31,.385,0),vec3(1.53,.43,0),.055,.043),.03);
 b=sm(b,t,.10);
 float l=min(cn(p-vec3(0,.185,0),.020,.535,.520)-.018,cn(p-vec3(0,.262,0),.030,.44,.20)-.035);l=min(l,cp(p,vec3(0,.30,0),vec3(0,.42,0),.045,.035));
 float m=min(b,l);
 float k=length(p-vec3(0,.485,0))-.088;
 float h=ct(p-vec3(-.64,-.17,0),-.8290,.5592,.45,1.78,.062);k=min(k,h);
 return m<k?vec2(m,0.):vec2(k,1.);}
vec2 lant(vec3 p){p.y+=.17;float a=atan(p.z,p.x),b=max(el(p,vec3(.80,.66,.80))+.013*cos(a*18.),abs(p.y)-.53);
 float c=min(cn(p-vec3(0,.57,0),.055,.40,.34)-.02,cn(p+vec3(0,.57,0),.045,.34,.40)-.02);c=min(c,cp(p,vec3(0,.60,0),vec3(0,.86,0),.018,.018));c=min(c,length(p-vec3(0,.88,0))-.045);
 return mn(vec2(b,2.),vec2(c,3.));}
vec2 teap(vec3 p){float b=min(el(p-vec3(0,-.27,0),vec3(.72,.55,.72)),cn(p-vec3(0,-.76,0),.035,.36,.34)-.02);
 b=sm(b,cp(p,vec3(.52,-.36,0),vec3(.93,-.02,0),.15,.085),.10);b=sm(b,cp(p,vec3(.93,-.02,0),vec3(1.14,.16,0),.085,.055),.05);
 b=min(b,ct(p-vec3(-.68,-.22,0),-.97,.24,.32,1.75,.062));
 b=min(b,el(p-vec3(0,.22,0),vec3(.37,.12,.37)));b=min(b,length(p-vec3(0,.38,0))-.085);return vec2(b,4.);}
vec2 viny(vec3 p){p.y-=.06;vec2 q=vec2(length(p.xy)-.85,abs(p.z)-.012);return vec2(length(max(q,0.))+min(max(q.x,q.y),0.)-.010,7.);}
vec2 steam(vec3 p){float b=min(cn(p-vec3(0,-.63,0),.155,.80,.80)-.02,cn(p-vec3(0,-.27,0),.155,.80,.80)-.02);
 float l=min(cn(p-vec3(0,.03,0),.10,.83,.83)-.02,el(p-vec3(0,.12,0),vec3(.80,.16,.80)));l=min(l,ct(p-vec3(0,.24,0),0.,1.,.13,1.6,.030));return vec2(min(b,l),5.);}
vec2 umbr(vec3 p){p.y-=.02;float a=atan(p.z,p.x);vec3 q=p-vec3(0,-.02,0);float o=el(q,vec3(.96,.62,.96))+.012*cos(a*16.);float s=max(abs(o)-.012,-(q.y-.12));
 float h=cp(p,vec3(0,.70,0),vec3(0,-.83,0),.026,.026);h=min(h,length(p-vec3(0,.64,0))-.06);return mn(vec2(s*.8,9.),vec2(h,1.));}
vec2 mould(vec3 p){p.z=-p.z;float a=atan(p.y+.28,p.x);float b=bx(p-vec3(0,-.28,0),vec3(.40,.40,.05),.10);b=sm(b,bx(p-vec3(0,.42,0),vec3(.085,.34,.02),.055),.10);
 float r=length(p.xy-vec2(0,-.28));float h=max(r-.36-.022*cos(a*12.),abs(p.z-.17)-.10);b=max(b,-h);b=min(b,max(max(abs(abs(r-.20)-.045)-.014,abs(p.z-.07)-.022),r-.33));return vec2(b,6.);}
vec2 cloth(vec3 p){float a=atan(p.z,p.x),k=smoothstep(.35,-.75,p.y);float b=sm(length(p-vec3(.0,.16,0))-.38,cn(p-vec3(0,-.42,0),.40,.70,.42)-.03,.30);
 b+=k*(.050*sin(a*7.+1.)+.026*sin(a*13.+p.y*2.));b=max(b,-(p.y+.815));return vec2(b*.72,8.);}
vec2 map(vec3 p){float c=cos(Y),s=sin(Y);p.x-=K>.5?.17:.09;p.xz=mat2(c,-s,s,c)*p.xz;
 if(K<.5)return kett(p);if(K<1.5)return lant(p);if(K<2.5)return teap(p);if(K<3.5)return viny(p);if(K<4.5)return steam(p);if(K<5.5)return umbr(p);if(K<6.5)return mould(p);return cloth(p);}
float bd(float a,float b,float e,float x){return smoothstep(a-e,a+e,x)*(1.-smoothstep(b-e,b+e,x));}
float env(vec3 d){float b=mix(.030,.34,L)+mix(.09,.34,L)*smoothstep(-.5,1.,d.y);
 b+=mix(1.35,1.05,L)*bd(-.92,-.52,.06,d.x)*bd(-.42,.80,.14,d.y);b+=mix(.95,.8,L)*bd(.70,.80,.035,d.x)*bd(-.60,.85,.10,d.y);b+=.95*smoothstep(.74,.97,d.y);b+=.22*bd(-.12,.16,.10,d.x)*bd(-.1,.5,.2,d.y);
 return b*mix(mix(.30,.55,L),1.,smoothstep(-.75,-.05,d.y));}
void main(){vec2 u=(gl_FragCoord.xy*2.-R)/R.x;vec3 o=vec3(.17,-.10,5.2),d=normalize(vec3(u*1.62,-5.2));float c=cos(P),s=sin(P);
 mat2 m=mat2(c,s,-s,c);o.yz=m*o.yz;d.yz=m*d.yz;float t=3.2,mn=1e3,tm=3.2;vec2 h;bool hit=false;
 for(int i=0;i<84;i++){h=map(o+d*t);float r=h.x/t;if(r<mn){mn=r;tm=t;}if(h.x<.0012){hit=true;break;}t+=h.x*.9;if(t>7.4)break;}
 float px=3.24/R.x/5.2,a=hit?1.:1.-smoothstep(0.,px*1.2,mn);if(a<=0.){gl_FragColor=vec4(0);return;}
 vec3 p=o+d*(hit?t:tm);vec2 e=vec2(.0014,-.0014);vec3 n=normalize(e.xyy*map(p+e.xyy).x+e.yyx*map(p+e.yyx).x+e.yxy*map(p+e.yxy).x+e.xxx*map(p+e.xxx).x);float id=map(p).y;
 vec3 nv=n,dv=d;mat2 q=mat2(c,-s,s,c);nv.yz=q*nv.yz;dv.yz=q*dv.yz;vec3 r=reflect(dv,nv);float f=pow(1.-max(dot(nv,-dv),0.),5.);
 float ao=clamp(map(p+n*.10).x/.10,0.,1.)*.55+.45;
 vec3 cu=mix(vec3(.955,.560,.400),vec3(1.),f);vec3 k=cu*(env(r)*.86+env(nv)*.24)*ao;
 if(id>.5&&id<1.5){float df=max(dot(nv,normalize(vec3(-.6,.7,.6))),0.);k=vec3(.018)+vec3(.075)*df*ao+vec3(1.)*env(r)*(.035+.5*f);}
 if(id>1.5){vec3 l=normalize(vec3(-.55,.75,.62));float df=max(dot(nv,l),0.)*.95+max(dot(nv,normalize(vec3(.8,.2,.3))),0.)*.20+.10,sp=env(r);vec3 w=p-vec3(.17,0,0);float cy=cos(Y),sy=sin(Y);w.xz=mat2(cy,-sy,sy,cy)*w.xz;float a=atan(w.z,w.x),fc=max(dot(nv,-dv),0.);
  if(id<2.5){float rb=.5+.5*cos(a*18.);vec3 b=vec3(.74,.055,.025);k=b*df*(.72+.28*rb)+vec3(1.,.30,.06)*pow(fc,2.2)*.42*smoothstep(.62,.0,abs(w.y+.17))+vec3(.05)*sp;}
  else if(id<3.5){k=vec3(.95,.70,.32)*(env(r)*.80+env(nv)*.2)*ao;}
  else if(id<4.5){float y=w.y;float v=abs(y+.27-.075*sin(a*6.))-.020;float u=min(abs(y+.27-.075*sin(a*6.+3.14))-.012,v);u=min(u,min(abs(y+.47)-.016,abs(y+.08)-.016));u=min(u,abs(y-.20)-.012);float dt=length(vec2(fract(a*6./6.2832+.25)-.5,(y+.27)*1.5))-.055;u=min(u,dt);
   float m=smoothstep(.012,-.006,u);k=mix(vec3(.80,.83,.86),vec3(.035,.085,.36),m)*df*1.08*ao+vec3(1.)*env(r)*(.05+.75*f);}
  else if(id<5.5){float y=w.y;float sl=.86+.14*smoothstep(-.2,.6,sin(a*46.));float bn=smoothstep(.030,.018,abs(y+.63))+smoothstep(.030,.018,abs(y+.27))+smoothstep(.024,.014,abs(y-.03));float tp=smoothstep(.12,.17,y);float wv=.80+.20*step(0.,sin(w.x*46.)*sin(w.z*46.));vec3 b=mix(vec3(.62,.38,.15)*sl,vec3(.70,.47,.21)*wv,tp);b=mix(b,vec3(.34,.18,.06),clamp(bn,0.,1.)*(1.-tp));k=b*df*1.15*ao+vec3(1.)*sp*.025;}
  else if(id<6.5){float g=.86+.14*sin(w.x*30.+sin(w.y*5.)*2.4);k=vec3(.42,.20,.085)*g*df*1.25*ao+vec3(1.)*sp*.05;}
  else if(id<7.5){float rr=length(w.xy-vec2(0,.06)),an=atan(w.y-.06,w.x);float gr=.5+.5*sin(rr*190.);float fan=pow(abs(cos(an-2.1-Y*.8)),26.)+.5*pow(abs(cos(an-.6-Y*.8)),40.);k=vec3(.012)+vec3(.9)*fan*(.10+.16*gr)*step(.33,rr)+vec3(1.)*sp*.030;if(rr<.30)k=vec3(.82,.33,.10)*(df*.8+.25);if(abs(rr-.21)<.006)k*=.55;if(rr<.035)k=vec3(.01);}
  else if(id<8.5){k=vec3(.34,.34,.355)*(df*1.05+.03)*(ao*.8+.2)+vec3(.05)*pow(1.-fc,2.);}
  else{float rb=smoothstep(.93,1.,cos(a*16.));k=mix(vec3(.66,.36,.10),vec3(.20,.10,.03),rb)*(df*.95+.10)*ao;}}
 k=k/(1.+k*.22);k=pow(k,vec3(1./2.2));
 float rim=pow(1.-max(dot(nv,-dv),0.),2.6);vec3 sil=mix(vec3(.085),vec3(.80),L)+rim*mix(.34,-.10,L);
 k=mix(k,sil,S);gl_FragColor=vec4(k*a,a);}`;
  let GLX;
  const glx = () => {
    if (GLX !== undefined) return GLX;
    GLX = null;
    try {
      const c = document.createElement('canvas'); c.width = c.height = 8;
      const gl = c.getContext('webgl', { alpha: true, premultipliedAlpha: true, antialias: false, preserveDrawingBuffer: true });
      if (!gl) return GLX;
      const sh = (t, s) => { const x = gl.createShader(t); gl.shaderSource(x, s); gl.compileShader(x); return gl.getShaderParameter(x, gl.COMPILE_STATUS) ? x : null; };
      const vs = sh(gl.VERTEX_SHADER, 'attribute vec2 v;void main(){gl_Position=vec4(v,0,1);}'), fs = sh(gl.FRAGMENT_SHADER, FS);
      if (!vs || !fs) return GLX;
      const p = gl.createProgram(); gl.attachShader(p, vs); gl.attachShader(p, fs); gl.bindAttribLocation(p, 0, 'v'); gl.linkProgram(p);
      if (!gl.getProgramParameter(p, gl.LINK_STATUS)) return GLX;
      gl.useProgram(p);
      gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
      gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
      const u = {}; ['R', 'Y', 'P', 'L', 'S', 'K'].forEach((n) => { u[n] = gl.getUniformLocation(p, n); });
      GLX = (cv, o) => {
        if (gl.isContextLost()) return false;
        const w = cv.width, h = cv.height; if (c.width !== w || c.height !== h) { c.width = w; c.height = h; }
        gl.viewport(0, 0, w, h); gl.uniform2f(u.R, w, h); gl.uniform1f(u.Y, o.yaw); gl.uniform1f(u.P, o.pitch); gl.uniform1f(u.L, o.light); gl.uniform1f(u.S, o.sil); gl.uniform1f(u.K, o.k);
        gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); gl.drawArrays(gl.TRIANGLES, 0, 3);
        const x = cv.getContext('2d'); x.clearRect(0, 0, w, h); x.drawImage(c, 0, 0); return true;
      };
    } catch (e) { GLX = null; }
    return GLX;
  };
  // without WebGL: the existing flat pictures; the cloth is a plain grey shape
  const CLOTH = '<svg viewBox="0 0 100 100" aria-hidden="true"><path d="M50 14c-13 0-20 10-20 22 0 9-5 16-11 28-5 10-9 18-9 24h80c0-6-4-14-9-24-6-12-11-19-11-28 0-12-7-22-20-22z" fill="#8a8a8f"/><path d="M36 60c2 10 1 20-2 28M52 52c1 12 1 24 0 36M66 60c-1 10 0 20 3 28" stroke="#6e6e73" stroke-width="2.5" fill="none"/></svg>';
  const flat = (x, size) => x.k === 8 ? `<span class="scc2-flat" style="--s:${size}px">${CLOTH}</span>` : `<span class="scc2-flat" style="--s:${size}px">${SC.sticker(x.art, { size, sil: !x.f })}</span>`;

  // one object on one canvas; draw() is queued, so it runs at most once a frame and only when asked
  function thing(cv, o) {
    o = Object.assign({ k: 0, yaw: -0.45, pitch: 0.2, light: 0, sil: 0 }, o);
    const D = Math.min(2, window.devicePixelRatio || 1) >= 1.5 ? 2 : 1.5;
    cv.width = Math.round((cv.clientWidth || 320) * D); cv.height = Math.round((cv.clientHeight || 214) * D);
    let q = 0, raf = 0;
    const draw = () => { q = 0; const g = glx(); if (g) g(cv, o); };
    const K = {
      o,
      draw() { if (!q) q = requestAnimationFrame(draw); },
      stop() { cancelAnimationFrame(raf); cancelAnimationFrame(q); q = 0; },
      to(v, ms) {
        cancelAnimationFrame(raf); const a = {}; for (const k in v) a[k] = o[k]; const t0 = performance.now();
        if (RM() || !ms) { Object.assign(o, v); return K.draw(); }
        const f = (t) => { if (!cv.isConnected) return; const k = Math.min(1, (t - t0) / ms), e = 1 - Math.pow(1 - k, 3); for (const n in v) o[n] = a[n] + (v[n] - a[n]) * e; draw(); if (k < 1) raf = requestAnimationFrame(f); };
        raf = requestAnimationFrame(f);
      },
      // drag sideways to turn it; let go and it runs out (not with Reduce Motion). Arrow keys turn it too.
      spin(el, cb) {
        let x0 = null, y0 = 0, v = 0, l = 0;
        el.addEventListener('pointerdown', (e) => { if (e.target.closest('button') || !K.on) return; cancelAnimationFrame(raf); x0 = e.clientX; y0 = o.yaw; l = x0; v = 0; try { el.setPointerCapture(e.pointerId); } catch (_) { /* synthetic */ } });
        el.addEventListener('pointermove', (e) => { if (x0 === null) return; v = (e.clientX - l) * 0.011; l = e.clientX; o.yaw = y0 + (e.clientX - x0) * 0.011; K.draw(); cb && cb(o.yaw); });
        const up = () => { if (x0 === null) return; x0 = null; if (RM()) return; const f = () => { if (!cv.isConnected) return; v *= 0.94; o.yaw += v; draw(); cb && cb(o.yaw); if (Math.abs(v) > 0.002) raf = requestAnimationFrame(f); }; raf = requestAnimationFrame(f); };
        ['pointerup', 'pointercancel'].forEach((n) => el.addEventListener(n, up));
        el.addEventListener('keydown', (e) => { const s = { ArrowLeft: -0.2, ArrowRight: 0.2 }[e.key]; if (s && K.on) { e.preventDefault(); o.yaw += s; K.draw(); cb && cb(o.yaw); } });
      },
      on: true,
    };
    draw();
    return K;
  }

  /* ---------- the sample answer (prototype only; the server sends the list, the districts and the cities) ---------- */
  // kinds for the shader; a hidden item not found yet is always the cloth and nothing else
  const KIND = { kettle: 0, kettleGold: 0, lantern: 1, teapot: 2, vinyl: 3, steamer: 4, umbrella: 5, mooncake: 6 };
  // the list as the server orders it: found first (newest first), then the rest
  const ORDER = ['c1', 'c2', 'c3', 'c5', 'c6', 'c7', 'c9', 'c8', 'x1', 'x2', 'x3', 'c12', 'c10'];
  // three more not-found objects of 黄浦 (this page's samples only), so a shelf with more than five can be seen
  const EXTRA = {
    x1: { id: 'x1', art: 'teapot', name: '紫砂小壶', shop: '老城隍庙茶庄', d: '黄浦', rar: 'common' },
    x2: { id: 'x2', art: 'steamer', name: '蟹粉小笼', shop: '南翔馒头店', d: '黄浦', rar: 'common' },
    x3: { id: 'x3', art: 'lantern', name: '荷花灯', shop: '城隍庙灯笼铺', d: '黄浦', rar: 'common' },
  };
  // districts with total and found exactly as sent; the page never counts them itself
  const DISTRICTS = [{ name: '静安', total: 2, found: 1 }, { name: '黄浦', total: 8, found: 4 }, { name: '徐汇', total: 2, found: 1 }, { name: '虹口', total: 1, found: 0 }];
  const CITIES = [{ id: 'sh', name: '上海', total: 13, found: 6 }, { id: 'hz', name: '杭州', total: 0, found: 0 }];
  const day = (s) => String(s || '').split(' ')[0];
  const list = (none) => ORDER.map((id) => {
    const it = EXTRA[id] || SC.item(id);
    const hidden = it.rar === 'hidden';
    const f = !none && !!it.found;
    // what the page may know: a hidden item not found has only its hint
    if (hidden && !f) return { id, d: it.d, hidden: true, hint: it.hint, f: false, k: 8 };
    return { id, d: it.d, hidden, f, k: KIND[it.art] || 0, art: it.art, name: f ? it.name : '', shop: it.shop, no: f ? it.n : 0, day: f ? day(it.found) : '' };
  });
  const label = (x) => x.f ? x.name : x.hidden ? '盖着的一件' : `还没找到，在${x.shop}`;
  const yaw0 = (x) => x.k === 3 ? 0.5 : -0.45;

  /* ---------- look ---------- */
  if (!document.getElementById('scc2-css')) {
    const st = document.createElement('style'); st.id = 'scc2-css';
    st.textContent = `
.scc2{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-user-select:none;user-select:none}
.scc2 button{font-family:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.scc2 button:active{transform:scale(.97)}
.scc2 :focus-visible{outline:2px solid #fff;outline-offset:2px}
.scc2-top{position:absolute;left:16px;right:16px;top:58px;z-index:7;display:flex;justify-content:space-between}
.scc2-xb{width:44px;height:44px;border-radius:50%;background:rgba(30,30,32,.62);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0}
.scc2-xb svg{width:21px;height:21px}
.scc2-lamp{position:absolute;left:0;right:0;top:0;height:410px;transition:opacity .5s;filter:blur(11px);-webkit-mask:linear-gradient(180deg,transparent 56px,#000 148px);mask:linear-gradient(180deg,transparent 56px,#000 148px);background:radial-gradient(46% 34% at 50% 66%,rgba(255,255,255,.17),rgba(255,255,255,0));pointer-events:none}
.scc2-lamp:before{content:"";position:absolute;left:42px;right:42px;top:-32px;height:410px;clip-path:polygon(41% 0,59% 0,100% 100%,0 100%);background:linear-gradient(180deg,rgba(255,255,255,.20),rgba(255,255,255,.05) 62%,rgba(255,255,255,0) 94%)}
.scc2-cty{position:absolute;left:76px;right:76px;top:58px;height:44px;z-index:7;border:0;background:none;color:#fff;font-size:20px;font-weight:650;display:flex;align-items:center;justify-content:center;gap:8px;cursor:pointer;font-variant-numeric:tabular-nums;padding:0}
.scc2-cty em{font-style:normal;color:#a1a1a6;font-weight:500}.scc2-cty svg{width:16px;height:16px;color:#a1a1a6}
.scc2-stg{position:absolute;left:0;right:0;top:110px;height:268px;z-index:3;touch-action:pan-y;cursor:grab;transition:opacity .16s,transform .16s;display:flex;align-items:center;justify-content:center}
.scc2-stg:active{cursor:grabbing}.scc2-stg canvas{display:block;width:100%;height:100%}
.scc2.em .scc2-stg{visibility:hidden}
.scc2.sw1 .scc2-stg{opacity:0;transform:translateY(-18px)}.scc2.sw2 .scc2-stg{opacity:0;transform:translateY(20px);transition:none}
.scc2-ped{position:absolute;left:50%;top:313px;width:284px;height:58px;margin-left:-142px;border-radius:50%;background:radial-gradient(ellipse at 50% 28%,#626266,#2d2d2f 62%,#1c1c1e);box-shadow:0 14px 0 #121213,0 15px 0 #303033,0 50px 62px rgba(0,0,0,.8);z-index:2;transition:filter .5s}
.scc2-ped:after{content:"";position:absolute;left:55px;right:55px;top:10px;height:28px;border-radius:50%;background:radial-gradient(closest-side,rgba(0,0,0,.7),rgba(0,0,0,0));transition:opacity .4s}
.scc2.lk .scc2-lamp{opacity:.22}.scc2.lk .scc2-ped{filter:brightness(.5)}.scc2.em .scc2-ped:after{opacity:0}
.scc2-tx{position:absolute;left:20px;right:20px;top:402px;z-index:4;text-align:center}
.scc2-tx button{display:inline-flex;align-items:center;justify-content:center;gap:5px;border:0;background:none;color:#fff;cursor:pointer;min-height:44px;max-width:100%;padding:0 8px}
.scc2-tx .n{font-size:31px;font-weight:750;letter-spacing:-.015em;line-height:44px;min-height:44px}.scc2-tx .n svg{width:19px;height:19px;color:#8e8e93;margin-top:3px}
.scc2-tx .s{font-size:18px;color:#a1a1a6;line-height:1.4;font-variant-numeric:tabular-nums}.scc2-tx .s svg{width:16px;height:16px}
.scc2-tx button.s{color:#fff;font-weight:600;margin-top:-6px}
.scc2-spin{width:28px;height:28px;margin:8px auto 0;border-radius:50%;border:2.6px solid #3a3a3c;border-top-color:#fff;animation:scc2spin .9s linear infinite}
@keyframes scc2spin{to{transform:rotate(360deg)}}
.scc2-shs{position:absolute;left:0;right:0;top:506px;bottom:0;overflow-y:auto;scrollbar-width:none;z-index:4;padding:0 17px 50px;-webkit-mask:linear-gradient(180deg,transparent,#000 17px,#000 88%,transparent);mask:linear-gradient(180deg,transparent,#000 17px,#000 88%,transparent)}
.scc2-shs::-webkit-scrollbar{display:none}
.scc2-shf{padding-top:15px}.scc2-shf h4{display:flex;justify-content:space-between;font-size:17.5px;font-weight:600;color:#d6d6da;margin:0 5px;font-variant-numeric:tabular-nums}.scc2-shf h4 em{font-style:normal;font-weight:500;color:#8e8e93}
.scc2-rwx{display:grid;grid-template-columns:repeat(5,1fr);position:relative;margin-bottom:11px}
.scc2-rwx:after{content:"";position:absolute;left:0;right:0;bottom:0;height:9px;border-radius:2px;background:linear-gradient(180deg,#8d8d92,#3b3b3e 18%,#1a1a1c 60%,#0c0c0d);box-shadow:0 12px 20px rgba(0,0,0,.9);pointer-events:none}
.scc2-shf button{border:0;background:none;padding:0 0 5px;height:88px;min-width:44px;position:relative;cursor:pointer;display:flex;align-items:flex-end;justify-content:center;color:#fff}
.scc2-shf button canvas{width:115px;height:115px;margin:0 -20px -27px;flex:0 0 auto;display:block;pointer-events:none;transition:transform .3s cubic-bezier(.2,.9,.25,1.2)}
.scc2-shf button .scc2-flat{margin-bottom:6px}
.scc2-shf button.f:before{content:"";position:absolute;left:2px;right:2px;bottom:2px;height:58px;background:radial-gradient(50% 70% at 50% 100%,rgba(255,255,255,.15),rgba(255,255,255,0));pointer-events:none}
.scc2-shf button[aria-pressed=true]:after{content:"";position:absolute;left:15px;right:15px;bottom:5px;height:4px;border-radius:2px;background:#fff;z-index:2;box-shadow:0 0 15px 1px rgba(255,255,255,.75)}
.scc2-shf button[aria-pressed=true] canvas,.scc2-shf button[aria-pressed=true] .scc2-flat{transform:translateY(-6px)}
.scc2-shf.scc2-sk .scc2-rwx span{height:88px;display:flex;align-items:flex-end;justify-content:center;padding-bottom:12px}
.scc2-shf.scc2-sk .scc2-rwx span i{width:44px;height:52px;border-radius:12px 12px 4px 4px;background:#1c1c1e}
.scc2-shf.scc2-sk h4 i{display:block;width:44px;height:16px;border-radius:6px;background:#1c1c1e}
.scc2-flat{display:inline-grid;place-items:center;width:var(--s);height:var(--s);transition:transform .3s cubic-bezier(.2,.9,.25,1.2)}
.scc2-flat svg{width:100%;height:100%;display:block}
.scc2-flat .sc-stk{--s:100%!important;width:100%;height:100%;filter:drop-shadow(0 6px 10px rgba(0,0,0,.45))}
.scc2-flat .sc-stk.sil{filter:grayscale(1) brightness(.35) drop-shadow(0 0 1px #9a9a9f)}
.scc2-bot{position:absolute;left:0;right:0;bottom:0;padding:54px 22px 34px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 46%);z-index:6}
.scc2-wb{height:60px;border-radius:30px;background:#fff;color:#000;font-weight:600;font-size:18.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
.scc2-wb.busy{color:transparent;position:relative;pointer-events:none}
.scc2-wb.busy:after{content:"";position:absolute;left:50%;top:50%;width:20px;height:20px;margin:-10px;border-radius:50%;border:2.4px solid rgba(0,0,0,.2);border-top-color:#000;animation:scc2spin .8s linear infinite}
@media (prefers-reduced-motion:reduce){.scc2 *,.scc2 *:before,.scc2 *:after{animation:none!important;transition-duration:.01ms!important;transition-delay:0s!important}}
@media (prefers-reduced-transparency:reduce){.scc2-xb{background:#2c2c2e;backdrop-filter:none;-webkit-backdrop-filter:none}}`;
    document.head.appendChild(st);
  }

  /* ---------- pieces ---------- */
  const top = () => `<div class="scc2-top"><button class="scc2-xb" aria-label="返回"${at({ back: '' })}>${I('back', 21)}</button><button class="scc2-xb" aria-label="收藏品是什么"${at({ sheet: 'scp-about' })}>${I('info', 21)}</button></div>`;
  const cityBtn = (c) => `<button class="scc2-cty" data-sc="scc2-city" aria-label="${esc(c.name)}，找到 ${c.found} 件，一共 ${c.total} 件，换城市">${esc(c.name)}<em>${c.found} / ${c.total}</em>${I('down', 16)}</button>`;
  const shell = (cls, body, o) => `<div class="scc2${cls ? ' ' + cls : ''}" data-scc2 translate="no">${'<div class="scc2-lamp" aria-hidden="true"></div>'}${top()}${o && o.city ? cityBtn(o.city) : ''}<div class="scc2-ped" aria-hidden="true"></div>${body}</div>`;
  const big = (txt) => `<div class="n" role="heading" aria-level="1">${txt}</div>`;
  const words = (x) => {
    if (!x) return `${big('还没有收藏')}<div class="s">找到第一件，它就站在这里</div>`;
    if (x.f) return `<button class="n"${at({ push: 'sc-item', params: { id: x.id } })}>${esc(x.name)}${I('chev', 19)}</button><div class="s">${esc(x.shop)} · 第 ${x.no} 个 · ${esc(x.day)}</div>`;
    if (x.hidden) return `${big('盖着的一件')}<div class="s">${esc(x.hint || '')}</div>`;
    return `${big('还没找到')}<button class="s"${at({ push: 'poi-detail', params: { name: x.shop } })}>在${esc(x.shop)}${I('chev', 16)}</button>`;
  };
  // five on a row; every row stands on its own board
  const rows = (g) => { const out = []; for (let i = 0; i < g.length; i += 5) out.push(g.slice(i, i + 5)); return out; };
  const shelves = (L) => DISTRICTS.map((d) => {
    const g = L.map((x, i) => [x, i]).filter(([x]) => x.d === d.name);
    return `<div class="scc2-shf" data-d="${esc(d.name)}"><h4 aria-label="${esc(d.name)}，找到 ${d.found} 件，一共 ${d.total} 件">${esc(d.name)}<em>${d.found} / ${d.total}</em></h4>${rows(g).map((row) => `<div class="scc2-rwx">${row.map(([x, i]) => `<button data-i="${i}" class="${x.f ? 'f' : ''}" aria-pressed="false" aria-label="${esc(label(x))}"><canvas aria-hidden="true"></canvas></button>`).join('')}</div>`).join('')}</div>`;
  }).join('');
  const skeleton = () => [5, 3].map((n) => `<div class="scc2-shf scc2-sk" aria-hidden="true"><h4><i></i><i></i></h4><div class="scc2-rwx">${'<span><i></i></span>'.repeat(n)}</div></div>`).join('');
  const SH = CITIES[0];

  /* ---------- render ---------- */
  const SEL = { normal: null, district: null, silhouette: 'c8', covered: 'c9' };
  function render(state, params) {
    if (state === 'loading') return shell('em', `<div class="scc2-tx" aria-live="polite"><div class="scc2-spin" role="progressbar" aria-label="正在加载"></div></div><div class="scc2-shs">${skeleton()}</div>`);
    if (state === 'error') return shell('em lk', `<div class="scc2-tx">${big('没有加载出来')}</div><div class="scc2-bot"><button class="scc2-wb" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`);
    // only when the phone is offline does the page say so; every other failure is 没有加载出来 and 重试
    if (state === 'offline') return shell('em lk', `<div class="scc2-tx">${big('没有加载出来')}<div class="s">检查网络后再试</div></div><div class="scc2-bot"><button class="scc2-wb" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`);
    if (state === 'signed-out') return shell('em', `<div class="scc2-tx">${big('登录后看收藏')}<div class="s">在店里收下的东西都站在这里</div></div><div class="scc2-bot"><button class="scc2-wb"${at({ push: 'login' })}>登录</button></div>`);
    if (state === 'not-open') return shell('em lk', `<div class="scc2-tx">${big('还没开放')}<div class="s">收藏品还没上线</div></div><div class="scc2-bot"><button class="scc2-wb"${at({ back: '' })}>返回</button></div>`);
    if (state === 'no-shops') { const c = CITIES[1]; return shell('em', `<div class="scc2-tx">${big('这里还没有收藏品')}<div class="s">${esc(c.name)}还没有店参加</div></div><div class="scc2-bot"><button class="scc2-wb" data-sc="scc2-city">换城市</button></div>`, { city: c }); }
    const none = state === 'empty';
    const L = list(none);
    const city = none ? Object.assign({}, SH, { found: 0 }) : SH;
    if (none) return shell('em', `<div class="scc2-stg" role="img" aria-label="空的台子"><canvas aria-hidden="true"></canvas></div><div class="scc2-tx" aria-live="polite">${words(null)}</div><div class="scc2-shs" style="padding-bottom:140px">${shelvesNone(L)}</div><div class="scc2-bot"><button class="scc2-wb"${at({ push: 'search-map' })}>去附近的店里找</button></div>`, { city });
    return shell('', `<div class="scc2-stg" role="img" tabindex="0"><canvas aria-hidden="true"></canvas></div><div class="scc2-tx" aria-live="polite" translate="no"></div><div class="scc2-shs">${shelves(L)}</div>`, { city });
  }
  // nothing found: the server still sends every district, all of them 0 / total
  const shelvesNone = (L) => shelves(L).replace(/<em>\d+ \/ (\d+)<\/em>/g, '<em>0 / $1</em>').replace(/找到 \d+ 件/g, '找到 0 件');

  /* ---------- behaviour ---------- */
  function bind(root, ctx) {
    const el = root.querySelector('[data-scc2]'); if (!el) return;
    const state = ctx.state, params = ctx.params || {};
    if (state === 'loading') { root._t = setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 900); return; }
    const sh = el.querySelector('.scc2-shs'); const stg = el.querySelector('.scc2-stg'); if (!sh || !stg) return;
    const none = state === 'empty';
    const L = list(none);
    const gl = !!glx();
    // the shelf: every object drawn once
    sh.querySelectorAll('button[data-i]').forEach((b) => {
      const x = L[+b.dataset.i], cv = b.querySelector('canvas');
      if (gl) thing(cv, { k: x.k, yaw: x.k === 3 ? 0.35 : -0.45, pitch: 0.16, sil: x.f || x.k === 8 ? 0 : 1, light: 0 });
      else cv.outerHTML = flat(x, 62);
    });
    const tx = el.querySelector('.scc2-tx');
    let K = null;
    if (gl) { K = thing(stg.querySelector('canvas'), { k: 0 }); K.spin(stg); }
    if (none) { if (K) K.on = false; }
    const put = (x) => {
      el.classList.toggle('lk', !x.f);
      stg.setAttribute('aria-label', x.f ? `${x.name}，左右拖可以转` : x.hidden ? '盖着布的一件' : '还没找到，只有轮廓');
      tx.innerHTML = words(x);
      if (K) { K.o.k = x.k; K.o.sil = x.f || x.k === 8 ? 0 : 1; }
      else stg.innerHTML = flat(x, 200);
    };
    const show = (i, go) => {
      const x = L[i];
      sh.querySelectorAll('button[data-i]').forEach((b) => b.setAttribute('aria-pressed', String(+b.dataset.i === i)));
      const run = () => {
        put(x);
        if (!K) { el.classList.remove('sw1'); return; }
        if (go && !RM()) { el.classList.remove('sw1'); el.classList.add('sw2'); void el.offsetWidth; el.classList.remove('sw2'); K.o.yaw = x.k === 3 ? -1.9 : -2.0; K.to({ yaw: yaw0(x) }, 950); }
        else { K.o.yaw = yaw0(x); K.draw(); }
      };
      if (go && !RM()) { el.classList.add('sw1'); clearTimeout(root._sw); root._sw = setTimeout(() => { if (root.isConnected) run(); }, 170); } else run();
    };
    sh.addEventListener('click', (e) => {
      const b = e.target.closest('button[data-i]'); if (!b) return;
      if (none) { el.classList.remove('em'); if (K) K.on = true; const bot = el.querySelector('.scc2-bot'); if (bot) bot.remove(); sh.style.paddingBottom = ''; }
      P.haptic && P.haptic('selection');
      show(+b.dataset.i, true);
    });
    if (none) return;
    // the page opens with the newest found object (the server sends found first, newest first)
    const want = SEL[state] || params.id;
    let i0 = want ? L.findIndex((x) => x.id === want) : -1;
    if (i0 < 0) i0 = Math.max(0, L.findIndex((x) => x.f));
    show(i0, false);
    // the old district state: the page opens scrolled to that shelf
    if (state === 'district' || params.d) {
      const d = params.d || '徐汇';
      const s = [...sh.querySelectorAll('.scc2-shf')].find((x) => x.dataset.d === d);
      if (s) requestAnimationFrame(() => { sh.scrollTop = s.offsetTop - 4; });
    }
  }

  P.page({
    id: 'sc-collection', title: '我的城市收藏', area: '收藏品 · 玩家', route: null,
    states: ['normal', 'district', 'empty', 'loading', 'error', 'offline', 'signed-out', 'not-open', 'silhouette', 'covered', 'no-shops'],
    nav: false, large: false, dockHide: true,
    render: ({ state, params }) => render(state, params || {}),
    bind: (root, ctx) => bind(root, ctx),
  });
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { district: P.stateNames.district || '某一区', 'not-open': P.stateNames['not-open'] || '还没开放', silhouette: P.stateNames.silhouette || '还没找到', covered: P.stateNames.covered || '盖着布', 'no-shops': P.stateNames['no-shops'] || '这座城市没有店' });

  /* ---------- the cities: a system menu, each with found / total ---------- */
  Object.assign(SC.on, {
    'scc2-city': () => P.openActionSheet({ title: '换城市', items: CITIES.map((c) => ({ t: `${c.name}  ${c.found} / ${c.total}`, state: c.total ? 'normal' : 'no-shops' })) }),
  });
})(window.Proto);
