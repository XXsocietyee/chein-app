/* Relief renderer: photo + depth map -> displaced grid mesh. Plain WebGL 1, no library. */
(function () {
  'use strict';
  const NX = 216, NY = 288;            // grid cells
  const HX = .75, HY = 1;              // half size of the plate in model units
  const JUMP = .09;                    // depth step that counts as an edge
  const CAM = 4.6;                     // eye distance
  const DEG = Math.PI / 180;
  const ROW = NX + 1, COUNT = ROW * (NY + 1);

  /* ---------- geometry ---------- */
  function build(src) {
    const W = src.photo.width, H = src.photo.height;
    const px = src.depth.getContext('2d').getImageData(0, 0, W, H).data;
    const raw = new Float32Array(COUNT), z = new Float32Array(COUNT);
    for (let j = 0; j <= NY; j++) for (let i = 0; i <= NX; i++) {
      const x = Math.min(W - 1, Math.round(i / NX * W)), y = Math.min(H - 1, Math.round(j / NY * H));
      raw[j * ROW + i] = px[(y * W + x) * 4] / 255;
    }
    // vertices that fall on a soft edge move to the nearer side
    for (let j = 0; j <= NY; j++) for (let i = 0; i <= NX; i++) {
      let lo = 9, hi = -9; const k = j * ROW + i, v = raw[k];
      for (let b = -1; b <= 1; b++) for (let a = -1; a <= 1; a++) {
        const jj = j + b, ii = i + a; if (jj < 0 || ii < 0 || jj > NY || ii > NX) continue;
        const q = raw[jj * ROW + ii]; if (q < lo) lo = q; if (q > hi) hi = q;
      }
      z[k] = hi - lo > JUMP ? (v - lo < hi - v ? lo : hi) : v;
    }

    // the 8-bit map has steps; average them out without crossing an edge
    for (let pass = 0; pass < 2; pass++) {
      const old = z.slice();
      for (let j = 0; j <= NY; j++) for (let i = 0; i <= NX; i++) {
        const k = j * ROW + i; let n = 0, t = 0;
        for (let b = -2; b <= 2; b++) for (let a = -2; a <= 2; a++) {
          const jj = j + b, ii = i + a; if (jj < 0 || ii < 0 || jj > NY || ii > NX) continue;
          const q = old[jj * ROW + ii]; if (Math.abs(q - old[k]) < .035) { n++; t += q; }
        }
        z[k] = t / n;
      }
    }

    const vert = [], idx = [], loose = [], contour = [];
    const slope = (i, j) => {
      const at = (a, b) => z[Math.max(0, Math.min(NY, b)) * ROW + Math.max(0, Math.min(NX, a))], c = at(i, j);
      const s = (p, q, h) => { const l = Math.abs(c - p) > JUMP ? c : p, r = Math.abs(c - q) > JUMP ? c : q; return (r - l) / h; };
      return [s(at(i - 1, j), at(i + 1, j), 2 * 2 * HX / NX), s(at(i, j + 1), at(i, j - 1), 2 * 2 * HY / NY)];
    };
    for (let j = 0; j <= NY; j++) for (let i = 0; i <= NX; i++) { const s = slope(i, j); vert.push(i / NX, j / NY, z[j * ROW + i], s[0], s[1], 0, 0); }
    // smooth cells are indexed; a cell across a jump is split into a near and a far half,
    // trimmed per pixel by the depth map, so no triangle spans the jump
    for (let j = 0; j < NY; j++) for (let i = 0; i < NX; i++) {
      const a = j * ROW + i, q = [a, a + 1, a + ROW, a + ROW + 1], v = q.map(k => z[k]);
      const lo = Math.min(...v), hi = Math.max(...v);
      if (hi - lo <= JUMP) { idx.push(a, a + ROW, a + 1, a + 1, a + ROW, a + ROW + 1); continue; }
      const mid = (lo + hi) / 2;
      [1, -1].forEach(side => [0, 2, 1, 1, 2, 3].forEach(n => {
        const own = side > 0 ? v[n] > mid : v[n] <= mid;
        const alt = side > 0 ? Math.min(...v.filter(x => x > mid)) : Math.max(...v.filter(x => x <= mid));
        loose.push((i + n % 2) / NX, (j + (n >> 1)) / NY, own ? v[n] : alt, 0, 0, side, mid);
      }));
      const u0 = i / NX, u1 = (i + 1) / NX, w0 = j / NY, w1 = (j + 1) / NY, um = (u0 + u1) / 2, wm = (w0 + w1) / 2;
      const e = [];
      if ((v[0] > mid) !== (v[1] > mid)) e.push([um, w0]);
      if ((v[2] > mid) !== (v[3] > mid)) e.push([um, w1]);
      if ((v[0] > mid) !== (v[2] > mid)) e.push([u0, wm]);
      if ((v[1] > mid) !== (v[3] > mid)) e.push([u1, wm]);
      for (let n = 0; n + 1 < e.length; n += 2) contour.push(e[n][0], e[n][1], hi, 0, e[n + 1][0], e[n + 1][1], hi, 0);
    }

    // surface behind near edges: farthest neighbour depth, colour carried in from the far side
    const R = 26, low = new Float32Array(COUNT), tmp = new Float32Array(COUNT);
    for (let j = 0; j <= NY; j++) for (let i = 0; i <= NX; i++) { let m = 9; for (let a = Math.max(0, i - R); a <= Math.min(NX, i + R); a++) m = Math.min(m, z[j * ROW + a]); tmp[j * ROW + i] = m; }
    const R2 = 10;
    for (let j = 0; j <= NY; j++) for (let i = 0; i <= NX; i++) { let m = 9; for (let b = Math.max(0, j - R2); b <= Math.min(NY, j + R2); b++) m = Math.min(m, tmp[b * ROW + i]); low[j * ROW + i] = m; }
    const small = document.createElement('canvas'); small.width = ROW; small.height = NY + 1;
    const sc = small.getContext('2d'); sc.drawImage(src.photo, 0, 0, ROW, NY + 1);
    const im = sc.getImageData(0, 0, ROW, NY + 1), p = im.data;
    const fz = new Float32Array(COUNT), known = new Uint8Array(COUNT); let open = [];
    for (let k = 0; k < COUNT; k++) if (z[k] - low[k] > JUMP) open.push(k); else { known[k] = 1; fz[k] = z[k]; }
    // far pixels touching an edge carry some of the near colour: repaint them too
    const rimmed = new Uint8Array(COUNT);
    for (let j = 2; j <= NY - 2; j++) for (let i = 2; i <= NX - 2; i++) {
      const k = j * ROW + i; if (!known[k]) continue;
      for (let b = -2; b <= 2 && !rimmed[k]; b++) for (let a = -2; a <= 2; a++) if (z[k + b * ROW + a] - z[k] > JUMP) { rimmed[k] = 1; break; }
    }
    for (let k = 0; k < COUNT; k++) if (rimmed[k]) { known[k] = 0; open.push(k); }
    for (let pass = 0; pass < 90 && open.length; pass++) {
      const done = [], rest = [];
      for (const k of open) {
        const i = k % ROW, j = (k / ROW) | 0; let n = 0, r = 0, gg = 0, b = 0, d = 0;
        for (let y = -1; y <= 1; y++) for (let x = -1; x <= 1; x++) {
          const ii = i + x, jj = j + y; if (ii < 0 || jj < 0 || ii > NX || jj > NY) continue;
          const q = jj * ROW + ii; if (!known[q] || fz[q] > z[k] + JUMP * (rimmed[k] ? .5 : -.7)) continue;
          n++; r += p[q * 4]; gg += p[q * 4 + 1]; b += p[q * 4 + 2]; d += fz[q];
        }
        if (n) done.push([k, r / n, gg / n, b / n, d / n]); else rest.push(k);
      }
      if (!done.length) break;
      done.forEach(([k, r, gg, b, d]) => { p[k * 4] = r; p[k * 4 + 1] = gg; p[k * 4 + 2] = b; fz[k] = d; known[k] = 2; });
      open = rest;
    }
    sc.putImageData(im, 0, 0);
    const back = [];
    for (let j = 0; j < NY; j++) for (let i = 0; i < NX; i++) {
      const a = j * ROW + i, q = [a, a + ROW, a + 1, a + 1, a + ROW, a + ROW + 1];
      if (!q.some(k => known[k] === 2) || q.some(k => !known[k])) continue;
      const v = q.map(k => fz[k]); if (Math.max(...v) - Math.min(...v) > JUMP * 2) continue;
      q.forEach((k, n) => back.push((k % ROW) / NX, ((k / ROW) | 0) / NY, v[n] - .012, 0, 0, 0, 0));
    }

    // rim
    const skirt = [], ring = [];
    for (let i = 0; i <= NX; i++) ring.push(i); for (let j = 1; j <= NY; j++) ring.push(j * ROW + NX);
    for (let i = NX - 1; i >= 0; i--) ring.push(NY * ROW + i); for (let j = NY - 1; j >= 0; j--) ring.push(j * ROW);
    for (let n = 0; n + 1 < ring.length; n++) {
      const a = ring[n], b = ring[n + 1], A = [(a % ROW) / NX, ((a / ROW) | 0) / NY], B = [(b % ROW) / NX, ((b / ROW) | 0) / NY];
      const za = z[a], zb = Math.abs(z[b] - z[a]) > JUMP ? z[a] : z[b];
      skirt.push(...A, za, 0, ...A, 0, -.07, ...B, zb, 0, ...B, zb, 0, ...A, 0, -.07, ...B, 0, -.07);
    }

    // wireframe
    const wire = [], S = 8;
    const seg = (a, b) => { if (Math.abs(z[a] - z[b]) <= JUMP) [a, b].forEach(k => wire.push((k % ROW) / NX, ((k / ROW) | 0) / NY, z[k], 0)); };
    for (let j = 0; j <= NY; j += S) for (let i = 0; i < NX; i += 2) seg(j * ROW + i, j * ROW + i + 2);
    for (let i = 0; i <= NX; i += S) for (let j = 0; j < NY; j += 2) seg(j * ROW + i, (j + 2) * ROW + i);
    [[0, 0, 1, 0], [1, 0, 1, 1], [1, 1, 0, 1], [0, 1, 0, 0]].forEach(([a, b, c, d]) => contour.push(a, b, 0, 0, c, d, 0, 0));

    return {
      photo: src.photo, depth: src.depth, fill: small, z,
      vert: new Float32Array(vert), idx: new Uint16Array(idx), loose: new Float32Array(loose), back: new Float32Array(back),
      skirt: new Float32Array(skirt), wire: new Float32Array(wire), contour: new Float32Array(contour)
    };
  }

  /* ---------- pose maths: screen pixels, orthogonal rotation, one eye point ---------- */
  function rot(pose) {                                       // Rx(pitch) * Ry(yaw), row major
    const a = pose.yaw * DEG, b = pose.pitch * DEG, ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b);
    return [ca, 0, sa, sb * sa, cb, -sb * ca, -cb * sa, sb, cb * ca];
  }
  const pivot = pose => .42 * pose.s;
  function project(pose, u, v, d) {
    const r = rot(pose), x = (u - .5) * 2 * HX, y = (.5 - v) * 2 * HY, z = d * pose.s - pivot(pose);
    const X = r[0] * x + r[1] * y + r[2] * z, Y = r[3] * x + r[4] * y + r[5] * z, Z = r[6] * x + r[7] * y + r[8] * z;
    const w = (CAM - Z) / CAM; return { x: pose.cx + pose.k * X / w, y: pose.cy - pose.k * Y / w };
  }
  function heightAt(mesh, u, v) {
    if (u < 0 || v < 0 || u > 1 || v > 1) return -1;
    return mesh.z[Math.round(v * NY) * ROW + Math.round(u * NX)];
  }
  function pick(mesh, pose, sx, sy) {                        // first hit of the view ray with the height field
    const r = rot(pose), inv = (x, y, z) => [r[0] * x + r[3] * y + r[6] * z, r[1] * x + r[4] * y + r[7] * z, r[2] * x + r[5] * y + r[8] * z];
    const e = inv(0, 0, CAM), t = inv((sx - pose.cx) / pose.k, (pose.cy - sy) / pose.k, 0);
    const D = [t[0] - e[0], t[1] - e[1], t[2] - e[2]], pz = pivot(pose), s = Math.max(pose.s, 1e-4);
    const N = 260, t0 = (pose.s + .01 - pz - e[2]) / D[2], t1 = (-.01 - pz - e[2]) / D[2];
    for (let n = 0; n <= N; n++) {
      const q = t0 + (t1 - t0) * n / N, x = e[0] + D[0] * q, y = e[1] + D[1] * q, z = (e[2] + D[2] * q + pz) / s;
      const u = x / (2 * HX) + .5, v = .5 - y / (2 * HY), h = heightAt(mesh, u, v);
      if (h >= 0 && z <= h) return { u, v, d: h };
    }
    return null;
  }
  function visible(mesh, pose, p) {
    const q = project(pose, p.u, p.v, p.d), h = pick(mesh, pose, q.x, q.y);
    return !h || h.d <= p.d + .05;
  }

  /* ---------- drawing ---------- */
  const VS_POSE = `uniform mat3 R;uniform vec4 P;uniform vec2 V;uniform float S;uniform float K;
  vec4 place(vec3 p){vec3 q=R*(p-vec3(0.,0.,${(.42).toFixed(2)}*S));float w=(${CAM.toFixed(2)}-q.z)/${CAM.toFixed(2)};
  return vec4((P.x/V.x*2.-1.)*w+2.*K*q.x/V.x,(1.-P.y/V.y*2.)*w+2.*K*q.y/V.y,-.5*q.z,w);}`;
  const VS = `attribute vec3 a;attribute vec2 g;attribute vec2 c;varying vec2 uv;varying float d;varying vec2 cut;varying vec3 n;${VS_POSE}
  void main(){uv=a.xy;d=a.z;cut=c;n=R*normalize(vec3(-g*S,1.));gl_Position=place(vec3((a.x-.5)*${2 * HX}.0*1.,(.5-a.y)*2.,a.z*S));}`.replace(`${2 * HX}.0`, (2 * HX).toFixed(1));
  const FS = `precision highp float;varying vec2 uv;varying float d;varying vec2 cut;varying vec3 n;
  uniform sampler2D tPhoto,tDepth;uniform float dark,sliceOn,slice,band;
  void main(){
    if(cut.x!=0.){float q=texture2D(tDepth,uv).r;if(cut.x>0.?q<=cut.y:q>cut.y)discard;}
    vec3 col=texture2D(tPhoto,uv).rgb*dark;
    float l=dot(normalize(n),normalize(vec3(-.35,.45,.82)));col*=.62+.46*l;
    float off=abs(d-slice),lum=dot(col,vec3(.3,.59,.11));
    vec3 grey=vec3(lum*.42+.035);
    vec3 cut2=mix(col*1.12,grey,smoothstep(band,band*1.35,off));
    col=mix(col,cut2,sliceOn);
    gl_FragColor=vec4(col,1.);}`;
  const VF = `attribute vec4 a;varying vec2 uv;uniform vec4 box;${VS_POSE}
  void main(){uv=(a.xy-box.xy)/box.zw;gl_Position=place(vec3((a.x-.5)*${(2 * HX).toFixed(1)},(.5-a.y)*2.,a.z*S+a.w));}`;
  const FF = `precision highp float;varying vec2 uv;uniform vec4 col;uniform float tex,blend;uniform sampler2D t0,t1;
  void main(){vec4 c=col;if(tex>.5)c=vec4(mix(texture2D(t0,uv).rgb,texture2D(t1,uv).rgb,blend)*col.rgb,col.a);gl_FragColor=vec4(c.rgb*c.a,c.a);}`;

  function Renderer(canvas) {
    const gl = canvas.getContext('webgl', { alpha: true, antialias: true, premultipliedAlpha: true, preserveDrawingBuffer: false });
    if (!gl) return null;
    let mainP, flatP, dyn, gpu = new Map(), texs = new Map();
    function program(vs, fs) {
      const p = gl.createProgram();
      [[gl.VERTEX_SHADER, vs], [gl.FRAGMENT_SHADER, fs]].forEach(([t, s]) => {
        const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o);
        if (!gl.getShaderParameter(o, gl.COMPILE_STATUS) && !gl.isContextLost()) throw new Error(gl.getShaderInfoLog(o));
        gl.attachShader(p, o);
      });
      gl.linkProgram(p);
      const u = {}, a = {};
      for (let i = 0; i < gl.getProgramParameter(p, gl.ACTIVE_UNIFORMS); i++) { const n = gl.getActiveUniform(p, i).name; u[n] = gl.getUniformLocation(p, n); }
      for (let i = 0; i < gl.getProgramParameter(p, gl.ACTIVE_ATTRIBUTES); i++) { const n = gl.getActiveAttrib(p, i).name; a[n] = gl.getAttribLocation(p, n); }
      return { p, u, a };
    }
    function setup() {
      mainP = program(VS, FS); flatP = program(VF, FF); dyn = gl.createBuffer(); gpu = new Map(); texs = new Map();
      gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA); gl.depthFunc(gl.LEQUAL);
    }
    setup();
    canvas.addEventListener('webglcontextlost', e => e.preventDefault());
    canvas.addEventListener('webglcontextrestored', setup);

    const buffer = (data, target) => { const b = gl.createBuffer(); gl.bindBuffer(target || gl.ARRAY_BUFFER, b); gl.bufferData(target || gl.ARRAY_BUFFER, data, gl.STATIC_DRAW); return b; };
    function texture(src) {
      if (texs.has(src)) return texs.get(src);
      const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t);
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, src);
      [[gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE], [gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR]].forEach(q => gl.texParameteri(gl.TEXTURE_2D, q[0], q[1]));
      texs.set(src, t); return t;
    }
    function upload(m) {
      if (gpu.has(m)) return gpu.get(m);
      const b = { idx: buffer(m.idx, gl.ELEMENT_ARRAY_BUFFER) };
      ['vert', 'loose', 'back', 'skirt', 'wire', 'contour'].forEach(k => { b[k] = buffer(m[k]); });
      gpu.set(m, b); return b;
    }
    const bind = (unit, t) => { gl.activeTexture(gl.TEXTURE0 + unit); gl.bindTexture(gl.TEXTURE_2D, t); };
    let vw = 1, vh = 1;
    function posed(prog, pose, dx) {
      gl.useProgram(prog.p); const r = rot(pose), u = prog.u;
      gl.uniformMatrix3fv(u.R, false, [r[0], r[3], r[6], r[1], r[4], r[7], r[2], r[5], r[8]]);
      gl.uniform4f(u.P, pose.cx + (dx || 0), pose.cy, 0, 0); gl.uniform2f(u.V, vw, vh); gl.uniform1f(u.S, pose.s); gl.uniform1f(u.K, pose.k);
    }
    function mainAttribs(b) {
      gl.bindBuffer(gl.ARRAY_BUFFER, b);
      [['a', 3, 0], ['g', 2, 12], ['c', 2, 20]].forEach(([n, s, o]) => { gl.enableVertexAttribArray(mainP.a[n]); gl.vertexAttribPointer(mainP.a[n], s, gl.FLOAT, false, 28, o); });
    }
    function flat(pose, buf, count, mode, col, o) {
      o = o || {}; posed(flatP, pose, o.dx); const u = flatP.u;
      gl.uniform4fv(u.col, col); gl.uniform1f(u.tex, o.t0 ? 1 : 0); gl.uniform1f(u.blend, o.blend || 0); gl.uniform4fv(u.box, o.box || [0, 0, 1, 1]);
      if (o.t0) { bind(0, texture(o.t0)); bind(1, texture(o.t1)); gl.uniform1i(u.t0, 0); gl.uniform1i(u.t1, 1); }
      for (let i = 1; i < 3; i++) gl.disableVertexAttribArray(i);
      gl.bindBuffer(gl.ARRAY_BUFFER, buf); gl.enableVertexAttribArray(flatP.a.a); gl.vertexAttribPointer(flatP.a.a, 4, gl.FLOAT, false, 16, 0);
      gl.drawArrays(mode, 0, count);
    }
    function quick(pose, arr, mode, col, o) {
      gl.bindBuffer(gl.ARRAY_BUFFER, dyn); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(arr), gl.DYNAMIC_DRAW); flat(pose, dyn, arr.length / 4, mode, col, o);
    }

    return {
      size(w, h, dpr) { vw = w; vh = h; const W = Math.round(w * dpr), H = Math.round(h * dpr); if (canvas.width !== W || canvas.height !== H) { canvas.width = W; canvas.height = H; } },
      begin() { gl.viewport(0, 0, canvas.width, canvas.height); gl.clearColor(0, 0, 0, 0); gl.depthMask(true); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT); },
      relief(m, pose, o) {
        o = o || {}; const b = upload(m); gl.enable(gl.DEPTH_TEST);
        flat(pose, b.skirt, m.skirt.length / 4, gl.TRIANGLES, o.rim || [.12, .12, .12, 1]);
        posed(mainP, pose); const u = mainP.u;
        gl.uniform1i(u.tPhoto, 0); gl.uniform1i(u.tDepth, 1); bind(1, texture(m.depth));
        gl.uniform1f(u.sliceOn, o.slice === undefined ? 0 : 1); gl.uniform1f(u.slice, o.slice || 0); gl.uniform1f(u.band, o.band || .05);
        bind(0, texture(m.fill)); gl.uniform1f(u.dark, .5); mainAttribs(b.back); gl.drawArrays(gl.TRIANGLES, 0, m.back.length / 7);
        bind(0, texture(m.photo)); gl.uniform1f(u.dark, 1);
        mainAttribs(b.vert); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, b.idx); gl.drawElements(gl.TRIANGLES, m.idx.length, gl.UNSIGNED_SHORT, 0);
        mainAttribs(b.loose); gl.drawArrays(gl.TRIANGLES, 0, m.loose.length / 7);
      },
      card(pose, r, t0, t1, blend, shade) {                  // textured plate at depth r.d
        const q = [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]].flatMap(([a, c]) => [r.u + a * r.w, r.v + c * r.h, r.d, 0]);
        gl.enable(gl.DEPTH_TEST); quick(pose, q, gl.TRIANGLES, [shade, shade, shade, 1], { t0, t1, blend, box: [r.u, r.v, r.w, r.h] });
      },
      plane(pose, d) {
        const e = .05, f = e * .75, c = [[-e, -f], [-e, 1 + f], [1 + e, 1 + f], [1 + e, -f]], at = i => [...c[i], d, 0];
        gl.enable(gl.DEPTH_TEST); gl.depthMask(false);
        quick(pose, [0, 1, 2, 0, 2, 3].flatMap(at), gl.TRIANGLES, [1, 1, 1, .15]);
        [-.5, 0, .5].forEach(dx => quick(pose, [0, 1, 2, 3].flatMap(at), gl.LINE_LOOP, [1, 1, 1, .7], { dx }));
        gl.depthMask(true);
      },
      ghost(m, pose, lit) {
        const b = upload(m); gl.disable(gl.DEPTH_TEST);
        flat(pose, b.wire, m.wire.length / 4, gl.LINES, [1, 1, 1, lit ? .5 : .3]);
        [-.45, 0, .45].forEach(dx => flat(pose, b.contour, m.contour.length / 4, gl.LINES, [1, 1, 1, lit ? .95 : .7], { dx }));
      },
      drop(m) {
        const b = gpu.get(m); if (b) Object.keys(b).forEach(k => gl.deleteBuffer(b[k])); gpu.delete(m);
        [m.photo, m.depth, m.fill].forEach(s => { if (texs.has(s)) { gl.deleteTexture(texs.get(s)); texs.delete(s); } });
      }
    };
  }

  window.Relief = { build, Renderer, project, pick, visible, HX, HY };
})();
