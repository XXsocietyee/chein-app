/* sc-find + sc-item, drawn again (ui2-1222, spec handoff/ui2-1222/r4-phones.html #fd, phones F1–F3).
   1 In the shop: the camera, first the hint to find a table, then the object stands there; drag to turn it.
     One tick 记下在哪找到的 (off at every start, never remembered as on; without it the object can still be taken).
     收下 asks the server; only after its yes the camera goes dark and the same object stands alone on the stand with the big
     number behind it (collectorNo from the answer), its name, 你是第 N 个找到它的人 and the story.
   2 sc-item for something found is this second form. ⋯ holds 在哪找到的 (only if ticked), 导航过去, 删除找到记录 (asks first), 举报.
   3 Position unclear: the six characters on the counter; the dark object gets lighter with every character.
   4 Not in the shop: the outline, the shop, the address and one button 去这家店. Not at this time: the outline, the hint and the
     hours. Ended: the same with 12月15日结束了. Already found: the second form.
   The object is the spec's kettle(): a small WebGL fragment shader (no library) that draws only when something changes.
   Without WebGL the existing flat picture (P.SC.sticker) stands in. Nothing is for sale and nothing is drawn by chance.
   Names, numbers and the code AB3C9D are prototype samples; the app gets them from the server. */
(function (P) {
  'use strict';
  const SC = P.SC; if (!SC) return;
  const esc = P.esc;
  const I = P.icon;
  const at = P.ui.attrs;
  const RM = () => !!(SC.reduce ? SC.reduce() : matchMedia('(prefers-reduced-motion: reduce)').matches);

  /* ---------- the sample answers the server would give (prototype only) ---------- */
  const CODE_OK = 'AB3C9D';
  const ABC = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // counter codes: A–Z and 2–9 without I and O
  // the same rule as the native page: capitals, spaces and dashes ignored, only the code alphabet, six at most
  const normCode = (s) => String(s || '').toUpperCase().split('').filter((c) => ABC.includes(c)).join('').slice(0, 6);
  // the end date comes from the item's window (the server's window.endsAt); without one the line says 已结束.
  // A hidden object gets only its hint from the server, never its hours.
  const endedLine = (it) => { const m = String(it.win || '').match(/–\s*(\S+)\s*$/); return m ? '已于' + m[1] + '结束' : '已结束'; };
  const NO_LOCATION = '无法确认位置';
  // what the person did in this visit; the tick itself is never kept between visits
  const MINE = { rec: {}, gone: {}, no: {} };

  /* ---------- the object: the spec's copper kettle, drawn from distances in a fragment shader ---------- */
  const FS = `precision highp float;uniform vec2 R;uniform float Y,P,L,S;
float cp(vec3 p,vec3 a,vec3 b,float ra,float rb){vec3 q=p-a,d=b-a;float h=clamp(dot(q,d)/dot(d,d),0.,1.);return length(q-d*h)-mix(ra,rb,h);}
float ct(vec3 p,float ax,float ay,float ra,float an,float rb){vec2 q=vec2(abs(p.x*ay-p.y*ax),p.x*ax+p.y*ay),s=vec2(sin(an),cos(an));float k=s.y*q.x>s.x*q.y?dot(q,s):length(q);return sqrt(max(dot(q,q)+p.z*p.z+ra*ra-2.*ra*k,0.))-rb;}
float sm(float a,float b,float k){float h=max(k-abs(a-b),0.)/k;return min(a,b)-h*h*k*.25;}
float cn(vec3 p,float h,float a,float b){vec2 q=vec2(length(p.xz),p.y),k1=vec2(b,h),k2=vec2(b-a,2.*h),c=vec2(q.x-min(q.x,q.y<0.?a:b),abs(q.y)-h),e=q-k1+k2*clamp(dot(k1-q,k2)/dot(k2,k2),0.,1.);float s=(e.x<0.&&c.y<0.)?-1.:1.;return s*sqrt(min(dot(c,c),dot(e,e)));}
vec2 map(vec3 p){float c=cos(Y),s=sin(Y);p.xz=mat2(c,-s,s,c)*p.xz;
 float b=cn(p-vec3(0,-.34,0),.42,.78,.52)-.05;
 float t=sm(ct(p-vec3(.72,-.20,0),.7071,-.7071,.38,.80,.082),cp(p,vec3(1.10,-.22,0),vec3(1.09,.12,0),.080,.058),.03);
 t=sm(t,ct(p-vec3(1.36,.12,0),-.7660,.6428,.27,.70,.056),.03);t=sm(t,cp(p,vec3(1.31,.385,0),vec3(1.53,.43,0),.055,.043),.03);
 b=sm(b,t,.10);
 float l=min(cn(p-vec3(0,.185,0),.020,.535,.520)-.018,cn(p-vec3(0,.262,0),.030,.44,.20)-.035);l=min(l,cp(p,vec3(0,.30,0),vec3(0,.42,0),.045,.035));
 float m=min(b,l);
 float k=length(p-vec3(0,.485,0))-.088;
 float h=ct(p-vec3(-.64,-.17,0),-.8290,.5592,.45,1.78,.062);k=min(k,h);
 return m<k?vec2(m,0.):vec2(k,1.);}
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
 if(id>.5){float df=max(dot(nv,normalize(vec3(-.6,.7,.6))),0.);k=vec3(.018)+vec3(.075)*df*ao+vec3(1.)*env(r)*(.035+.5*f);}
 k=k/(1.+k*.22);k=pow(k,vec3(1./2.2));
 float rim=pow(1.-max(dot(nv,-dv),0.),2.6);vec3 sil=mix(vec3(.085),vec3(.80),L)+rim*mix(.34,-.10,L);
 k=mix(k,sil,S);gl_FragColor=vec4(k*a,a);}`;
  // a page can be rendered many times; give back the GPU context of canvases that left the page
  const LIVE = [];
  const release = () => { for (let i = LIVE.length - 1; i >= 0; i--) { const x = LIVE[i]; if (!x.cv.isConnected) { const l = x.gl.getExtension('WEBGL_lose_context'); if (l) l.loseContext(); LIVE.splice(i, 1); } } };
  let GL_OK = null;
  const hasGL = () => { if (GL_OK === null) { try { const c = document.createElement('canvas'); GL_OK = !!(c.getContext('webgl')); const l = GL_OK && c.getContext('webgl').getExtension('WEBGL_lose_context'); if (l) l.loseContext(); } catch (_) { GL_OK = false; } } return GL_OK; };
  function kettle(cv, o) {
    o = Object.assign({ yaw: -0.5, pitch: 0.20, light: 0, sil: 0 }, o);
    release();
    const gl = cv.getContext('webgl', { alpha: true, premultipliedAlpha: true, antialias: false, preserveDrawingBuffer: true });
    const none = { o, draw() {}, to() {}, spin() {}, ok: false };
    if (!gl) return none;
    LIVE.push({ cv, gl });
    const sh = (t, s) => { const x = gl.createShader(t); gl.shaderSource(x, s); gl.compileShader(x); if (!gl.getShaderParameter(x, gl.COMPILE_STATUS)) console.error(gl.getShaderInfoLog(x)); return x; };
    const p = gl.createProgram();
    gl.attachShader(p, sh(gl.VERTEX_SHADER, 'attribute vec2 v;void main(){gl_Position=vec4(v,0,1);}'));
    gl.attachShader(p, sh(gl.FRAGMENT_SHADER, FS));
    gl.bindAttribLocation(p, 0, 'v'); gl.linkProgram(p); gl.useProgram(p);
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
    gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
    const U = (n) => gl.getUniformLocation(p, n); const u = { R: U('R'), Y: U('Y'), P: U('P'), L: U('L'), S: U('S') };
    const D = 2; cv.width = (cv.clientWidth || 300) * D; cv.height = (cv.clientHeight || 230) * D;
    let q = 0, raf = 0;
    const draw = () => { q = 0; if (gl.isContextLost()) return; gl.viewport(0, 0, cv.width, cv.height); gl.uniform2f(u.R, cv.width, cv.height); gl.uniform1f(u.Y, o.yaw); gl.uniform1f(u.P, o.pitch); gl.uniform1f(u.L, o.light); gl.uniform1f(u.S, o.sil); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); gl.drawArrays(gl.TRIANGLES, 0, 3); };
    const K = {
      o, ok: true,
      draw() { if (!q) q = requestAnimationFrame(draw); },
      to(v, ms) {
        cancelAnimationFrame(raf); const a = {}; for (const k in v) a[k] = o[k]; const t0 = performance.now();
        if (RM() || !ms) { Object.assign(o, v); return K.draw(); }
        const f = (t) => { const k = Math.min(1, (t - t0) / ms), e = 1 - Math.pow(1 - k, 3); for (const n in v) o[n] = a[n] + (v[n] - a[n]) * e; draw(); if (k < 1 && cv.isConnected) raf = requestAnimationFrame(f); };
        raf = requestAnimationFrame(f);
      },
      /* drag sideways to turn it; let go and it runs out (not with Reduce Motion); arrow keys and VoiceOver turn it too */
      spin(el) {
        let x0 = null, y0 = 0, v = 0, l = 0;
        el.addEventListener('pointerdown', (e) => { if (e.target.closest('button')) return; cancelAnimationFrame(raf); x0 = e.clientX; y0 = o.yaw; l = x0; v = 0; try { el.setPointerCapture(e.pointerId); } catch (_) {} });
        el.addEventListener('pointermove', (e) => { if (x0 === null) return; v = (e.clientX - l) * 0.011; l = e.clientX; o.yaw = y0 + (e.clientX - x0) * 0.011; K.draw(); });
        const up = () => { if (x0 === null) return; x0 = null; if (RM()) return; const f = () => { v *= 0.94; o.yaw += v; draw(); if (Math.abs(v) > 0.002 && cv.isConnected) raf = requestAnimationFrame(f); }; raf = requestAnimationFrame(f); };
        ['pointerup', 'pointercancel'].forEach((n) => el.addEventListener(n, up));
        el.addEventListener('keydown', (e) => { const s = { ArrowLeft: -0.2, ArrowRight: 0.2 }[e.key]; if (s) { e.preventDefault(); o.yaw += s; K.draw(); } });
      },
    };
    draw();
    return K;
  }

  /* ---------- the object on the page: shader for the kettle, the flat picture for everything else or without WebGL ---------- */
  const isKettle = (it) => it.art === 'kettle' || it.art === 'kettleGold';
  // look: 'lit' in the shop / on the stand, 'sil' outline only, 'dark' the code page before any character
  const objHtml = (it, look, label) => {
    const gl = isKettle(it) && hasGL();
    const sil = look !== 'lit';
    const pic = gl ? '<canvas aria-hidden="true"></canvas>' : `<span class="scf-flat${sil ? ' sil' : ''}" aria-hidden="true">${SC.sticker(it.art, 170, { sil })}</span>`;
    return `<div class="scf-obj" role="img" tabindex="0" aria-label="${esc(label)}"${gl ? ' data-gl' : ''}>${pic}</div>`;
  };
  function mountObj(root, look, extra) {
    const box = root.querySelector('.scf-obj'); if (!box) return null;
    const cv = box.querySelector('canvas');
    if (!cv) { // flat picture: turn it with a CSS rotation so dragging still works
      const f = box.querySelector('.scf-flat'); let a = 0, x0 = null, a0 = 0;
      box.addEventListener('pointerdown', (e) => { x0 = e.clientX; a0 = a; try { box.setPointerCapture(e.pointerId); } catch (_) {} });
      box.addEventListener('pointermove', (e) => { if (x0 === null) return; a = Math.max(-70, Math.min(70, a0 + (e.clientX - x0) * 0.6)); f.style.transform = `perspective(500px) rotateY(${a}deg)`; });
      ['pointerup', 'pointercancel'].forEach((n) => box.addEventListener(n, () => { x0 = null; }));
      box.addEventListener('keydown', (e) => { const s = { ArrowLeft: -12, ArrowRight: 12 }[e.key]; if (s) { e.preventDefault(); a = Math.max(-70, Math.min(70, a + s)); f.style.transform = `perspective(500px) rotateY(${a}deg)`; } });
      return null;
    }
    const K = kettle(cv, Object.assign({ yaw: -0.45, sil: look === 'lit' ? 0 : 1 }, extra || {}));
    if (!K.ok) { box.innerHTML = `<span class="scf-flat${look === 'lit' ? '' : ' sil'}" aria-hidden="true">${SC.sticker('kettle', 170, { sil: look !== 'lit' })}</span>`; return null; }
    if (look !== 'sil') K.spin(box);
    return K;
  }

  /* ---------- look (black, white and grey; the object keeps its own colours) ---------- */
  if (!document.getElementById('scf-css')) {
    const st = document.createElement('style'); st.id = 'scf-css';
    st.textContent = `
.scf{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-user-select:none;user-select:none}
.scf button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.scf button:active{transform:scale(.97)}
.scf :focus-visible{outline:2px solid #fff;outline-offset:2px}
.scf-top{position:absolute;left:16px;right:16px;top:58px;z-index:7;display:flex;justify-content:space-between}
.scf-xb{width:44px;height:44px;border-radius:50%;background:rgba(30,30,32,.62);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0}
.scf-xb svg{width:20px;height:20px}
.scf .scf-wb{height:60px;border-radius:30px;background:#fff;color:#000;font-weight:600;font-size:18.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
.scf .scf-wb.off,.scf .scf-wb:disabled{background:#2c2c2e;color:#a1a1a6;cursor:default}
.scf .scf-wb.g{background:rgba(60,60,64,.72);color:#fff}
.scf-wb.busy{color:transparent;position:relative;pointer-events:none}
.scf-wb.busy:after{content:"";position:absolute;left:50%;top:50%;width:20px;height:20px;margin:-10px;border-radius:50%;border:2.4px solid rgba(0,0,0,.2);border-top-color:#000;animation:scfspin .8s linear infinite}
@keyframes scfspin{to{transform:rotate(360deg)}}
.scf .scf-tb{height:44px;border:0;background:none;color:#a1a1a6;font-size:16.5px;width:100%;cursor:pointer;margin-top:4px}
.scf .scf-bh{font-size:33px;font-weight:750;letter-spacing:-.015em;line-height:1.16}
.scf .scf-bs{color:#a1a1a6;font-size:17px;margin-top:6px;line-height:1.5;font-variant-numeric:tabular-nums}
.scf-obj{position:absolute;left:0;right:0;touch-action:pan-y;cursor:grab;z-index:3;display:flex;align-items:center;justify-content:center}
.scf-obj:active{cursor:grabbing}
.scf-obj canvas{display:block;width:100%;height:100%}
.scf-flat{display:block;transition:transform .3s cubic-bezier(.2,.8,.2,1)}
.scf-flat.sil{opacity:.55}
/* camera and stand */
.scf.fnd .scf-obj{top:300px;height:288px;transition:top .8s cubic-bezier(.2,.9,.25,1),opacity .5s}
.scf-vw{position:absolute;inset:0;background:url(assets/city-camera.jpg) 50% 60%/cover;filter:grayscale(.2) saturate(.75) brightness(.72);transition:opacity .8s}
.scf-vwf{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.45),rgba(0,0,0,0) 22%,rgba(0,0,0,0) 56%,rgba(0,0,0,.9) 84%,#000);transition:opacity .8s}
.scf.dim .scf-vw{filter:grayscale(.4) brightness(.26)}
.scf-shd{position:absolute;left:50%;top:512px;width:276px;height:46px;margin-left:-160px;border-radius:50%;background:radial-gradient(closest-side,rgba(0,0,0,.88) 30%,rgba(0,0,0,0));z-index:2;transition:opacity .5s}
.scf-pln{position:absolute;left:50%;top:436px;width:300px;height:180px;margin-left:-150px;opacity:0;z-index:2;transform:perspective(400px) rotateX(58deg);border:3px solid #fff;border-radius:18px;background:radial-gradient(circle,#fff 2.1px,transparent 2.6px) 0 0/24px 24px;-webkit-mask:radial-gradient(closest-side,#000 68%,rgba(0,0,0,.75) 100%);mask:radial-gradient(closest-side,#000 68%,rgba(0,0,0,.75) 100%);transition:opacity .4s}
.scf.seek .scf-pln{opacity:1;animation:scfsk 1.5s ease-in-out infinite alternate}
@keyframes scfsk{from{margin-left:-162px}to{margin-left:-138px}}
.scf.seek .scf-obj,.scf.seek .scf-shd,.scf.lost .scf-obj,.scf.lost .scf-shd{opacity:0;pointer-events:none}
.scf-no{position:absolute;left:0;right:0;top:92px;text-align:center;font:800 264px/1 "DIN Condensed","Avenir Next Condensed",-apple-system,sans-serif;letter-spacing:-.03em;color:#1f1f21;z-index:1;opacity:0;transform:translateY(26px);transition:opacity .7s .25s,transform .9s .25s cubic-bezier(.2,.9,.25,1);font-variant-numeric:tabular-nums}
.scf-ped{position:absolute;left:50%;top:472px;width:298px;height:64px;margin-left:-154px;border-radius:50%;background:radial-gradient(ellipse at 50% 28%,#5c5c60,#2b2b2d 62%,#1b1b1d);box-shadow:0 17px 0 #121213,0 18px 0 #2c2c2e,0 54px 72px rgba(0,0,0,.8);opacity:0;transition:opacity .6s .2s;z-index:2}
.scf-ped:after{content:"";position:absolute;left:48px;right:48px;top:11px;height:30px;border-radius:50%;background:radial-gradient(closest-side,rgba(0,0,0,.72),rgba(0,0,0,0))}
.scf-stx{position:absolute;left:22px;right:22px;top:584px;text-align:center;opacity:0;transition:opacity .5s .5s;z-index:4}
.scf-rule{position:absolute;left:22px;right:22px;bottom:34px;margin:0;text-align:center;color:#a1a1a6;font-size:13px;z-index:4}
.scf-stx p{font-size:17.5px;line-height:1.55;color:#d6d6da;margin:10px 0 0}
.scf-bt{position:absolute;left:22px;right:22px;bottom:34px;z-index:5}
.scf-tip{font-size:29px;font-weight:750;letter-spacing:-.01em;text-align:center;min-height:30px}
.scf .scf-rec{display:flex;align-items:center;justify-content:center;gap:10px;width:100%;height:48px;margin:6px 0 10px;border:0;background:none;color:#d6d6da;font-size:16.5px;cursor:pointer}
.scf-rec i{width:25px;height:25px;border-radius:7px;border:1.8px solid #b9b9be;display:flex;align-items:center;justify-content:center;color:transparent}
.scf-rec i svg{width:15px;height:15px}
.scf-rec[aria-checked=true] i{background:#fff;border-color:#fff;color:#000}
.scf.got .scf-vw,.scf.got .scf-vwf,.scf.got .scf-shd,.scf.stand .scf-vw,.scf.stand .scf-vwf,.scf.stand .scf-shd{opacity:0}
.scf.got .scf-no{opacity:1;transform:none}
.scf.got .scf-ped,.scf.got .scf-stx,.scf.stand .scf-ped,.scf.stand .scf-stx{opacity:1}
.scf.got .scf-obj,.scf.stand .scf-obj{top:260px}
.scf.got .scf-tip,.scf.got .scf-rec{display:none}
.scf.stand .scf-stx{top:586px}
/* six characters */
.scf.cod .scf-obj{top:88px;height:196px;left:64px;right:64px}
.scf-tx{position:absolute;left:22px;right:22px;top:292px}
.scf.cod .scf-bh{font-size:29px;text-align:center}
.scf-six{position:relative;display:grid;grid-template-columns:repeat(6,1fr);gap:8px;margin-top:18px}
.scf-six span{height:60px;border-radius:15px;background:#1c1c1e;display:flex;align-items:center;justify-content:center;font:700 28px "SF Mono",Menlo,monospace}
.scf-six .f{background:#fff;color:#000}.scf-six .c{box-shadow:inset 0 0 0 2px #fff}
.scf-six.bad .f{background:#3a3a3c;color:#fff}
.scf-six input{position:absolute;inset:0;width:100%;height:100%;opacity:0;border:0;padding:0;font-size:16px;color:transparent;background:transparent;caret-color:transparent;cursor:text}
.scf-msg{text-align:center;color:#d6d6da;font-size:15px;margin-top:14px;min-height:22px}
.scf.cod .scf-go{position:absolute;left:22px;right:22px;bottom:282px}
.scf-kbd{position:absolute;left:0;right:0;bottom:0;background:#161618;padding:10px 4px 34px;display:flex;flex-direction:column;gap:10px}
.scf-kbd div{display:flex;gap:6px;justify-content:center}
.scf-kbd button{height:46px;flex:0 0 40px;border:0;border-radius:8px;background:#4a4a4d;color:#fff;font:500 21px -apple-system,sans-serif;padding:0;cursor:pointer}
.scf-kbd button:active{background:#8a8a8e}
.scf-kbd .w{flex:0 0 58px;background:#2f2f32;display:flex;align-items:center;justify-content:center}
.scf-kbd .w svg{width:22px;height:22px}
/* outline only: not in the shop, not at this time, ended, no camera, loading, offline, not open */
.scf.out .scf-obj{top:132px;height:288px;cursor:default}
.scf-otx{position:absolute;left:24px;right:24px;top:440px;text-align:center}
.scf-otx .scf-bs{font-size:17px}
.scf-ob{position:absolute;left:22px;right:22px;bottom:34px;z-index:5}
.scf-spin{width:28px;height:28px;margin:0 auto 14px;border-radius:50%;border:2.6px solid #3a3a3c;border-top-color:#fff;animation:scfspin .9s linear infinite}
.scf.nogo .scf-otx{top:360px}
/* the found-place sheet */
.scf-sh{padding:0 18px 8px}
.scf-sh .row{display:flex;gap:12px;align-items:center;padding:12px 14px;border-radius:16px;background:#2c2c2e;color:#fff}
.scf-sh .row b{display:block;font-size:16px;font-weight:600}.scf-sh .row small{display:block;color:#a1a1a6;font-size:13.5px;margin-top:2px}
.scf-sh .ic{width:34px;height:34px;border-radius:50%;background:#3a3a3c;display:flex;align-items:center;justify-content:center;flex:none}
@media (prefers-reduced-motion:reduce){.scf *,.scf *:before,.scf *:after{animation:none!important;transition-duration:.01ms!important;transition-delay:0s!important}}
@media (prefers-reduced-transparency:reduce){.scf-xb{background:#2c2c2e;backdrop-filter:none;-webkit-backdrop-filter:none}}`;
    document.head.appendChild(st);
  }

  /* ---------- pieces ---------- */
  const DEL = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 5H9l-6 7 6 7h12a1 1 0 0 0 1-1V6a1 1 0 0 0-1-1z"/><path d="m17 9-6 6m0-6 6 6"/></svg>';
  const xb = (kind) => kind === 'back'
    ? `<button class="scf-xb" aria-label="返回"${at({ back: '' })}>${I('back', 20)}</button>`
    : `<button class="scf-xb" aria-label="关闭"${at({ back: '' })}>${I('xmark', 20)}</button>`;
  const more = (on) => `<button class="scf-xb" aria-label="更多" data-sc="${on}">${I('ellipsis', 20)}</button>`;
  const top = (left, right) => `<div class="scf-top">${xb(left)}${right || '<span></span>'}</div>`;
  const tick = (on) => `<button class="scf-rec" role="checkbox" aria-checked="${on ? 'true' : 'false'}" data-scf-rec><i>${I('check', 15)}</i>记录地点</button>`;
  const storyLines = (s) => esc(s).replace(/，/, '，<br>');
  // the answer: number, name, line, story — only ever drawn from a find (the server's yes)
  const gotText = (it, find) => `<div class="scf-stx" aria-live="polite"><div class="scf-bh">${esc(it.name)}</div><div class="scf-bs">第 ${find.no} 位收藏者</div><p>${storyLines(it.story || '')}</p></div>`;
  const findOf = (it) => (MINE.no[it.id] ? { no: MINE.no[it.id] } : (it.n ? { no: it.n } : (it.id === 'c9' ? { no: 4 } : null)));

  /* ---------- sc-find ---------- */
  const OLD = ['coaching', 'low-light', 'placed', 'object', 'consent', 'collected', 'hidden', 'already', 'not-here', 'ended'];
  const NEW = ['code', 'wrong-code', 'no-location', 'too-dark', 'no-camera', 'no-ar', 'offline', 'no-answer', 'not-open', 'loading'];
  const pick = (state, params) => SC.item(state === 'hidden' ? 'c9' : state === 'ended' ? 'c2' : (params.id || 'c1'));

  function shop(state, it, p) {
    // camera (coaching, low-light, too-dark, placed, consent, offline) or the stand before collecting (object, no-ar)
    const stand = state === 'object' || state === 'no-ar';
    const seek = state === 'coaching' || state === 'low-light';
    const cls = ['scf', 'fnd', seek ? 'seek' : '', state === 'too-dark' ? 'lost dim' : '', state === 'low-light' ? 'dim' : '', stand ? 'stand' : '', state === 'offline' || state === 'no-answer' ? 'dim' : ''].filter(Boolean).join(' ');
    // while seeking the plane coaching says what to do: no line of our own (as in the native page)
    const tip = { coaching: '', 'low-light': '光线不足', 'too-dark': '光线不足', offline: '网络异常', 'no-answer': '未确认' }[state] ?? esc(it.name);
    const tipEl = stand ? '' : `<div class="scf-tip" aria-live="polite">${tip}</div>`;
    let acts;
    if (state === 'too-dark') acts = `${tipEl}<div style="height:14px"></div><button class="scf-wb" data-sc="scf-code">输入店铺码</button><button class="scf-tb"${at({ state: 'coaching' })}>重试</button>`;
    else if (state === 'offline' || state === 'no-answer') acts = `${tipEl}<div style="height:14px"></div><button class="scf-wb" data-sc="scf-retry">重试</button>`;
    else acts = `${tipEl}${tick(state === 'consent' || !!p.rec)}<button class="scf-wb${seek ? ' off' : ''}"${seek ? ' disabled' : ''} data-sc="scf-take">收藏</button>${state === 'no-ar' ? '<button class="scf-tb" data-sc="scf-code">输入店铺码</button>' : state === 'object' ? `<button class="scf-tb"${at({ state: 'placed' })}>返回相机</button>` : ''}`;
    const standTx = stand ? `<div class="scf-stx"><div class="scf-bh">${esc(it.name)}</div><div class="scf-bs">${esc(it.shop)}</div></div>` : '';
    return `<div class="${cls}" data-scf-page="find" data-id="${esc(it.id)}">
      <div class="scf-vw"></div><div class="scf-vwf"></div>
      ${top('x', more('scf-more-shop'))}
      <div class="scf-no" aria-hidden="true"></div><div class="scf-pln" aria-hidden="true"></div><div class="scf-shd"></div><div class="scf-ped"></div>
      ${objHtml(it, 'lit', it.name + '，左右拖可以转')}
      ${standTx}
      <div class="scf-bt">${acts}</div></div>`;
  }
  // the second form: dark, the same object on the stand, the number behind it
  function got(it, find, opt) {
    return `<div class="scf fnd got" data-scf-page="got" data-id="${esc(it.id)}">
      <div class="scf-vw"></div><div class="scf-vwf"></div>
      ${top(opt.back ? 'back' : 'x', more('scf-more-got'))}
      <div class="scf-no" aria-hidden="true">${find.no}</div><div class="scf-pln" aria-hidden="true"></div><div class="scf-shd"></div><div class="scf-ped"></div>
      ${objHtml(it, 'lit', it.name + '，左右拖可以转')}
      ${gotText(it, find)}
      ${opt.button ? `<div class="scf-bt"><button class="scf-wb"${at({ push: 'sc-collection' })}>我的收藏</button></div>` : '<p class="scf-rule">收藏品不能买卖或转让</p>'}</div>`;
  }
  function code(it, bad, why) {
    return `<div class="scf cod" data-scf-page="code" data-id="${esc(it.id)}">
      ${top('back')}
      ${objHtml(it, 'dark', it.name)}
      <div class="scf-tx"><div class="scf-bh">店铺码</div>
        <div class="scf-six${bad ? ' bad' : ''}"><span></span><span></span><span></span><span></span><span></span><span></span>
          <input type="text" inputmode="text" autocapitalize="characters" autocomplete="off" autocorrect="off" spellcheck="false" aria-label="店铺码" value="${bad ? 'AB3C9E' : ''}"></div>
        <div class="scf-msg" aria-live="polite" data-why="${why ? esc(why) : ''}">${bad ? '店铺码不正确' : (why ? esc(why) : '')}</div></div>
      <div class="scf-go"><button class="scf-wb off" disabled data-sc="scf-take-code">收藏</button></div>
      <div class="scf-kbd" aria-hidden="true"></div></div>`;
  }
  // outline only, with up to two lines and one button
  function outline(it, o) {
    return `<div class="scf out${o.nogo ? ' nogo' : ''}" data-scf-page="out" data-id="${esc(it.id)}">
      ${top(o.back ? 'back' : 'x', o.more ? more(o.more) : '')}
      ${o.noObj ? '' : objHtml(it, 'sil', '收藏品')}
      <div class="scf-otx">${o.spin ? '<div class="scf-spin" aria-hidden="true"></div>' : ''}<div class="scf-bh">${o.h}</div>${o.s ? `<div class="scf-bs">${o.s}</div>` : ''}</div>
      ${o.btn ? `<div class="scf-ob">${o.btn}</div>` : ''}</div>`;
  }
  const goShop = (it) => `<button class="scf-wb"${at({ asheet: SC.mapsSheet(it.shop) })}>前往店铺</button>`;

  function findPage(state, params) {
    const it = pick(state, params);
    switch (state) {
      case 'collected': case 'already': return got(it, findOf(it) || { no: it.n }, { button: true });
      case 'code': case 'wrong-code': return code(it, state === 'wrong-code');
      case 'no-location': return code(it, false, NO_LOCATION);
      case 'not-here': return outline(it, { h: esc(it.shop), s: esc(it.addr), btn: goShop(it) });
      case 'hidden': return outline(it, { h: esc(it.hint || it.shop) });
      case 'ended': return outline(it, { h: esc(it.name), s: esc(endedLine(it)) });
      case 'no-camera': return outline(it, { h: '无相机权限', btn: `<button class="scf-wb" data-sc="scf-code">输入店铺码</button><button class="scf-tb"${at({ toast: '正在打开设置' })}>设置</button>` });
      case 'loading': return outline(it, { h: '', spin: true, nogo: true, noObj: true });
      case 'not-open': return outline(it, { h: '暂未开放', nogo: true, noObj: true, btn: `<button class="scf-wb"${at({ back: '' })}>返回</button>` });
      default: return shop(state, it, params);
    }
  }

  // the keys below only stand in for the system keyboard; typing and paste go into the one real field
  function bindCode(root, K, bad) {
    const six = root.querySelector('.scf-six'); const inp = six.querySelector('input'); const cells = [...six.querySelectorAll('span')];
    const go = root.querySelector('.scf-go .scf-wb'); const msg = root.querySelector('.scf-msg'); const kb = root.querySelector('.scf-kbd');
    kb.innerHTML = ['23456789', 'QWERTYUP', 'ASDFGHJK', 'ZXCVBNM'].map((r, i) => `<div>${[...r].map((k) => `<button tabindex="-1" data-k="${k}">${k}</button>`).join('')}${i === 3 ? `<button class="w" tabindex="-1" data-k="<" aria-label="删除">${DEL}</button>` : ''}</div>`).join('');
    let wrong = !!bad; let last = normCode(inp.value);
    const draw = () => {
      const v = normCode(inp.value); if (inp.value !== v) inp.value = v;
      if (v !== last) { wrong = false; last = v; }
      cells.forEach((c, i) => { c.textContent = v[i] || ''; c.className = v[i] ? 'f' : (i === v.length ? 'c' : ''); });
      six.classList.toggle('bad', wrong);
      if (!wrong) msg.textContent = msg.dataset.why || '';
      const ok = v.length === 6 && !wrong; go.disabled = !ok; go.classList.toggle('off', !ok);
      if (K) K.to({ sil: 1 - v.length / 6 * 0.72 }, 260);
      else { const f = root.querySelector('.scf-flat'); if (f) f.style.opacity = String(0.55 + v.length / 6 * 0.45); }
      root.dataset.code = v;
    };
    inp.addEventListener('input', draw);
    kb.addEventListener('pointerdown', (e) => e.preventDefault());
    kb.addEventListener('click', (e) => { const b = e.target.closest('[data-k]'); if (!b) return; const k = b.dataset.k; inp.value = k === '<' ? normCode(inp.value).slice(0, -1) : normCode(inp.value + k); draw(); P.haptic && P.haptic('selection'); });
    draw();
    if (!bad) setTimeout(() => { try { inp.focus({ preventScroll: true }); } catch (_) {} }, 60);
  }

  function bindFind(root, ctx) {
    const el = root.querySelector('.scf'); if (!el) return;
    const st = ctx.state;
    const kind = el.dataset.scfPage;
    const look = kind === 'code' ? 'dark' : kind === 'out' ? 'sil' : 'lit';
    const K = mountObj(el, look, kind === 'code' ? { sil: 1 } : null);
    root._K = K;
    if (kind === 'code') { bindCode(el, K, st === 'wrong-code'); return; }
    if (kind === 'got' && K && !RM()) { K.o.yaw = -2.2; K.to({ yaw: -0.45 }, 1100); }
    const rec = el.querySelector('[data-scf-rec]');
    if (rec) rec.addEventListener('click', () => { const on = rec.getAttribute('aria-checked') !== 'true'; rec.setAttribute('aria-checked', String(on)); P.haptic && P.haptic('selection'); });
    // the table is found by the system's own coaching; the prototype stands in with a short wait
    if (st === 'coaching') root._t = setTimeout(() => { if (root.isConnected) P.nav.setState('placed'); }, RM() ? 600 : 1500);
    if (st === 'loading') root._t = setTimeout(() => { if (root.isConnected) P.nav.setState('coaching'); }, 900);
    if (st === 'placed' && K && !RM()) { K.o.yaw = -2.2; K.to({ yaw: -0.45 }, 1100); }
  }

  P.page({
    id: 'sc-find', title: '找到收藏品', area: '收藏品 · 玩家', route: null,
    states: OLD.concat(NEW), nav: false, large: false, dockHide: true,
    render: ({ state, params }) => findPage(state, params || {}),
    bind: (root, ctx) => bindFind(root, ctx),
  });

  /* ---------- sc-item ---------- */
  const ITEM_STATES = { normal: 'c1', hidden: 'c9', limited: 'c2', locked: 'c8', 'locked-hidden': 'c9', loading: 'c1', offline: 'c1', 'no-answer': 'c1', 'not-open': 'c1' };
  P.page({
    id: 'sc-item', title: '收藏品', area: '收藏品 · 玩家', route: null,
    states: Object.keys(ITEM_STATES), nav: false, large: false, dockHide: true,
    render: ({ state, params }) => {
      params = params || {};
      const it = SC.item(params.id || ITEM_STATES[state]);
      if (state === 'loading') return outline(it, { h: '', spin: true, nogo: true, noObj: true, back: true });
      if (state === 'offline' || state === 'no-answer') return outline(it, { h: state === 'offline' ? '网络异常' : '未确认', nogo: true, noObj: true, back: true, btn: '<button class="scf-wb" data-sc="scf-retry">重试</button>' });
      if (state === 'not-open') return outline(it, { h: '暂未开放', nogo: true, noObj: true, back: true, btn: `<button class="scf-wb"${at({ back: '' })}>返回</button>` });
      const found = !(state === 'locked' || state === 'locked-hidden') && !MINE.gone[it.id] && (it.found || it.id === 'c9' || MINE.no[it.id]);
      if (!found) {
        if (state === 'locked-hidden' || it.rar === 'hidden') return outline(it, { h: esc(it.hint || it.shop), back: true });
        return outline(it, { h: esc(it.shop), s: esc(it.addr), btn: goShop(it), back: true });
      }
      return got(it, findOf(it) || { no: it.n }, { back: true, button: false });
    },
    bind: (root, ctx) => {
      const el = root.querySelector('.scf'); if (!el) return;
      mountObj(el, el.dataset.scfPage === 'out' ? 'sil' : 'lit');
      if (ctx.state === 'loading') root._t = setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 900);
    },
  });

  /* ---------- actions ---------- */
  const curId = (b) => { const s = b && b.closest('[data-id]'); if (s) return s.dataset.id; const top = document.querySelector('.screen:last-of-type [data-scf-page]'); return top ? top.dataset.id : 'c1'; };
  const recorded = (id) => !!MINE.rec[id] || (id === 'c2' && !MINE.gone.c2);
  P.sheets['scf-where'] = () => { const it = SC.item(P.SC._where || 'c1'); return `<h4>收藏地点</h4><div class="scf-sh">
    <div class="row"><span class="ic">${I('pin', 18)}</span><span><b>${esc(it.shop)}</b><small>${esc(it.addr)}</small></span></div>
    <button class="btn primary" style="margin-top:14px" data-close>完成</button></div>`; };
  Object.assign(SC.on, {
    'scf-take': (b) => {
      // 收下: ask the server; the stand and the number appear only after its yes
      const page = b.closest('.scf'); const id = curId(b);
      const rec = page.querySelector('[data-scf-rec]');
      const keep = !!(rec && rec.getAttribute('aria-checked') === 'true');
      b.classList.add('busy'); b.setAttribute('aria-label', '收藏中'); b.disabled = true;
      setTimeout(() => {
        if (!page.isConnected) return;
        const it = SC.item(id); MINE.no[id] = it.n || 4; MINE.rec[id] = keep; MINE.gone[id] = false;
        P.haptic && P.haptic('success');
        const scr = page.closest('.screen'); const K = scr && scr._K;
        page.classList.remove('stand'); page.classList.add('got'); page.dataset.scfPage = 'got';
        page.querySelector('.scf-no').textContent = MINE.no[id];
        const stx = page.querySelector('.scf-stx'); if (stx) stx.remove();
        page.insertAdjacentHTML('beforeend', gotText(it, { no: MINE.no[id] }));
        const bt = page.querySelector('.scf-bt'); bt.innerHTML = `<button class="scf-wb"${at({ push: 'sc-collection' })}>我的收藏</button>`;
        const mb = page.querySelector('[data-sc="scf-more-shop"]'); if (mb) mb.dataset.sc = 'scf-more-got';
        if (K) K.to({ yaw: K.o.yaw + 6.283 }, 1300);
        const top0 = P.nav.stack(); if (top0.length) top0[top0.length - 1].state = 'collected';
      }, 900);
    },
    'scf-take-code': (b) => {
      const page = b.closest('.scf'); const id = curId(b); const v = page.dataset.code || '';
      b.classList.add('busy'); b.disabled = true;
      setTimeout(() => {
        if (!page.isConnected) return;
        b.classList.remove('busy');
        if (normCode(v) !== CODE_OK) {
          const six = page.querySelector('.scf-six'); six.classList.add('bad'); page.querySelector('.scf-msg').textContent = '店铺码不正确';
          b.classList.add('off'); P.haptic && P.haptic('error');
          return;
        }
        const it = SC.item(id); MINE.no[id] = it.n || 4; MINE.rec[id] = false; MINE.gone[id] = false;
        P.haptic && P.haptic('success'); P.nav.setState('collected');
      }, 900);
    },
    'scf-code': () => P.nav.setState('code'),
    'scf-retry': () => P.nav.setState('loading'),
    'scf-more-shop': () => P.openActionSheet({ items: [{ t: '输入店铺码', state: 'code' }, { t: '举报', push: 'report' }] }),
    'scf-more-got': (b) => {
      const id = curId(b); P.SC._where = id; const it = SC.item(id);
      const items = [];
      if (recorded(id)) items.push({ t: '收藏地点', sheet: 'scf-where' });
      items.push({ t: '导航', asheet: SC.mapsSheet(it.shop) });
      items.push({ t: '删除记录', destructive: true, sc: 'scf-delete-ask' });
      items.push({ t: '举报', push: 'report' });
      P.openActionSheet({ items });
    },
    'scf-delete-ask': (b) => {
      P.closeOverlays();
      setTimeout(() => P.openDialog({ title: '删除收藏记录？', msg: '这条记录和记下的地点都会删掉', ok: '删除', danger: true, alert: true, then: { sc: 'scf-delete' } }), 320);
    },
    'scf-delete': () => {
      const id = P.SC._where || 'c1'; P.closeOverlays();
      setTimeout(() => {
        MINE.gone[id] = true; MINE.rec[id] = false; delete MINE.no[id];
        P.toast('已删除记录');
        const s = P.nav.stack(); const t = s[s.length - 1];
        if (t && t.id === 'sc-item') P.nav.setState(SC.item(id).rar === 'hidden' ? 'locked-hidden' : 'locked'); else P.nav.setState('placed');
      }, 600);
    },
  });

})(window.Proto);
