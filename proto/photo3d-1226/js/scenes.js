/* Sample scenes: every pixel is drawn here. Each scene paints a colour picture and a
   hand-made depth map (0 = far, 1 = near) in the same order, so both stay registered. */
(function () {
  'use strict';
  const W = 768, H = 1024;
  const FONT = '"Songti SC","STSong","PingFang SC","Hiragino Sans GB","WenQuanYi Zen Hei",serif';

  function canvas(w, h) { const c = document.createElement('canvas'); c.width = w; c.height = h; return c; }
  function rng(seed) { return () => { seed = (seed * 16807) % 2147483647; return (seed - 1) / 2147483646; }; }
  const g = d => { const v = Math.round(Math.max(0, Math.min(1, d)) * 255); return `rgb(${v},${v},${v})`; };
  const mix = (a, b, t) => a.map((v, i) => Math.round(v + (b[i] - v) * t));
  const css = c => `rgb(${c[0]},${c[1]},${c[2]})`;

  function pair() {
    const photo = canvas(W, H), depth = canvas(W, H);
    return { photo, depth, c: photo.getContext('2d'), d: depth.getContext('2d', { willReadFrequently: true }) };
  }
  function linear(ctx, x0, y0, x1, y1, stops) {
    const gr = ctx.createLinearGradient(x0, y0, x1, y1);
    stops.forEach(s => gr.addColorStop(s[0], s[1])); return gr;
  }
  function radial(ctx, x, y, r, stops, fx, fy) {
    const gr = ctx.createRadialGradient(fx === undefined ? x : fx, fy === undefined ? y : fy, 0, x, y, r);
    stops.forEach(s => gr.addColorStop(s[0], s[1])); return gr;
  }
  function shadow(c, dx, dy, blur, a, draw) {
    c.save(); c.shadowColor = `rgba(12,8,6,${a})`; c.shadowBlur = blur; c.shadowOffsetX = dx; c.shadowOffsetY = dy;
    draw(); c.restore();
  }
  function grain(c, rand, amount) {
    const im = c.getImageData(0, 0, W, H), p = im.data;
    for (let i = 0; i < p.length; i += 4) { const n = (rand() - .5) * amount; p[i] += n; p[i + 1] += n; p[i + 2] += n; }
    c.putImageData(im, 0, 0);
  }

  /* ---- 1. 街角立面: brick wall, column, hanging sign, window, door number ---- */
  function facade() {
    const { photo, depth, c, d } = pair(), rand = rng(1926);
    const rect = (x, y, w, h, fill, z) => { c.fillStyle = fill; c.fillRect(x, y, w, h); d.fillStyle = typeof z === 'number' ? g(z) : z; d.fillRect(x, y, w, h); };

    rect(0, 0, W, H, '#6d5a50', .2);
    const bw = 62, bh = 21, bricks = [[150, 84, 62], [138, 74, 56], [163, 96, 72], [126, 70, 56], [148, 92, 74]];
    for (let r = 0; r * bh < H; r++) for (let q = -1; q * bw < W; q++) {
      const x = q * bw + (r % 2 ? bw / 2 : 0), y = r * bh, b = bricks[Math.floor(rand() * bricks.length)];
      const t = .12 + rand() * .2 + y / H * .18;
      rect(x + 1.5, y + 1.5, bw - 3, bh - 3, css(mix(b, [60, 44, 42], t)), .215);
      c.fillStyle = 'rgba(255,220,190,.10)'; c.fillRect(x + 1.5, y + 1.5, bw - 3, 2);
    }
    // stone bands
    [[0, 58], [560, 40]].forEach(([y, h]) => {
      shadow(c, 6, 14, 18, .5, () => { c.fillStyle = '#c3b49c'; c.fillRect(-20, y, W + 40, h); });
      rect(0, y, W, h, linear(c, 0, y, 0, y + h, [[0, '#dccdb3'], [.7, '#b9a98f'], [1, '#8d7f6a']]), .36);
    });

    // window
    const wx = 452, wy = 316, ww = 236, wh = 214;
    shadow(c, 5, 8, 14, .5, () => { c.fillStyle = '#b8a88e'; c.fillRect(wx - 18, wy - 18, ww + 36, wh + 36); });
    rect(wx - 18, wy - 18, ww + 36, wh + 36, linear(c, wx, wy, wx + ww, wy + wh, [[0, '#d8c9ae'], [1, '#a29278']]), .34);
    rect(wx, wy, ww, wh, linear(c, wx, wy, wx + ww, wy + wh, [[0, '#1d2f3c'], [.45, '#4c7286'], [.55, '#9fc0c6'], [.62, '#446879'], [1, '#182730']]), .06);
    c.fillStyle = 'rgba(8,10,14,.45)'; c.fillRect(wx, wy, ww, 22); c.fillRect(wx, wy, 16, wh);
    for (let i = 0; i < 4; i++) rect(wx + i * (ww - 10) / 3, wy, 10, wh, '#27483f', .17);
    for (let i = 0; i < 3; i++) rect(wx, wy + i * (wh - 10) / 2, ww, 10, '#2f554a', .17);
    shadow(c, 4, 12, 14, .55, () => { c.fillStyle = '#cbbb9f'; c.fillRect(wx - 30, wy + wh + 8, ww + 60, 24); });
    rect(wx - 30, wy + wh + 8, ww + 60, 24, linear(c, 0, wy + wh, 0, wy + wh + 32, [[0, '#e6d8bd'], [1, '#9b8b71']]), .5);

    // doorway
    const dx = 440, dy = 664;
    const arch = ctx => { ctx.beginPath(); ctx.moveTo(dx, H); ctx.lineTo(dx, dy + 60); ctx.quadraticCurveTo(dx + 95, dy - 40, dx + 190, dy + 60); ctx.lineTo(dx + 190, H); ctx.closePath(); };
    c.save(); d.save();
    c.lineWidth = d.lineWidth = 44; c.lineJoin = d.lineJoin = 'round';
    c.strokeStyle = linear(c, dx, dy, dx + 190, H, [[0, '#dacab0'], [1, '#9c8c74']]); d.strokeStyle = g(.38);
    shadow(c, 5, 8, 14, .5, () => { arch(c); c.stroke(); }); arch(d); d.stroke();
    arch(c); c.fillStyle = linear(c, dx, 0, dx + 190, 0, [[0, '#150d0b'], [.25, '#4b2018'], [1, '#71301f']]); c.fill();
    arch(d); d.fillStyle = g(.05); d.fill(); c.restore(); d.restore();
    [[466, 780, 62, 100], [546, 780, 62, 100], [466, 900, 62, 124], [546, 900, 62, 124]].forEach(([x, y, w, h]) => {
      rect(x, y, w, h, linear(c, x, y, x + w, y + h, [[0, '#8a3d28'], [1, '#5a2418']]), .085);
      c.strokeStyle = 'rgba(20,6,4,.6)'; c.lineWidth = 3; c.strokeRect(x, y, w, h);
    });

    // door number
    shadow(c, 3, 5, 7, .6, () => { c.fillStyle = '#1f4e8c'; c.fillRect(676, 742, 72, 50); });
    rect(676, 742, 72, 50, linear(c, 676, 742, 748, 792, [[0, '#2d66ad'], [1, '#17407a']]), .31);
    c.strokeStyle = '#eef0ea'; c.lineWidth = 3; c.strokeRect(681, 747, 62, 40);
    c.fillStyle = '#f4f4ec'; c.font = `700 32px "Helvetica Neue",Arial,sans-serif`; c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillText('12', 712, 769);

    // hanging sign
    const sx = 404, sy = 104, sw = 330, sh = 150;
    rect(sx + 46, 76, 9, 40, '#241d1a', .52); rect(sx + sw - 55, 76, 9, 40, '#241d1a', .52);
    shadow(c, 24, 34, 26, .7, () => { c.fillStyle = '#12362d'; c.fillRect(sx, sy, sw, sh); });
    rect(sx, sy, sw, sh, '#a97f39', .66);
    rect(sx + 9, sy + 9, sw - 18, sh - 18, linear(c, sx, sy, sx + sw, sy + sh, [[0, '#1c5446'], [1, '#0e2e27']]), .63);
    c.font = `700 92px ${FONT}`; c.textAlign = 'center'; c.textBaseline = 'middle';
    c.fillStyle = 'rgba(0,0,0,.5)'; c.fillText('永安里', sx + sw / 2 + 3, sy + sh / 2 + 5);
    c.fillStyle = linear(c, 0, sy + 20, 0, sy + sh, [[0, '#f6d991'], [1, '#c08e3c']]); c.fillText('永安里', sx + sw / 2, sy + sh / 2 + 1);

    // column
    const px = 150, pw = 176;
    const round = (ctx, lo, hi) => { const s = []; for (let i = 0; i <= 12; i++) { const t = i / 6 - 1; s.push([i / 12, g(lo + (hi - lo) * Math.sqrt(1 - t * t))]); } return s; };
    c.fillStyle = linear(c, px + pw, 0, px + pw + 96, 0, [[0, 'rgba(15,9,7,.62)'], [1, 'rgba(15,9,7,0)']]); c.fillRect(px + pw, 0, 96, H);
    rect(px, 0, pw, H, linear(c, px, 0, px + pw, 0, [[0, '#8f8370'], [.28, '#efe4cd'], [.6, '#bfb098'], [1, '#5d5346']]), linear(d, px, 0, px + pw, 0, round(d, .7, .9)));
    for (let i = 1; i < 8; i++) { const x = px + pw * (.5 - .5 * Math.cos(Math.PI * i / 8)); c.fillStyle = 'rgba(50,40,30,.28)'; c.fillRect(x, 130, 4, 720); c.fillStyle = 'rgba(255,250,235,.25)'; c.fillRect(x + 4, 130, 2, 720); }
    [[0, 34, 26], [34, 40, 16], [74, 26, 8], [880, 34, 8], [914, 110, 22]].forEach(([y, h, o]) => {
      const x = px - o, w = pw + o * 2;
      rect(x, y, w, h, linear(c, x, 0, x + w, 0, [[0, '#9c907b'], [.28, '#f6ecd6'], [.6, '#c9baa1'], [1, '#665b4d']]), linear(d, x, 0, x + w, 0, round(d, .72, .9 + o / 300)));
      c.fillStyle = 'rgba(40,30,22,.38)'; c.fillRect(x, y + h - 5, w, 5);
    });

    // potted plant
    const pot = ctx => { ctx.beginPath(); ctx.moveTo(18, 896); ctx.lineTo(136, 896); ctx.lineTo(120, H); ctx.lineTo(34, H); ctx.closePath(); };
    pot(c); c.fillStyle = linear(c, 18, 0, 136, 0, [[0, '#a4552f'], [.35, '#d4814f'], [1, '#6e3219']]); c.fill();
    pot(d); d.fillStyle = linear(d, 18, 0, 136, 0, round(d, .74, .88)); d.fill();
    rect(10, 880, 134, 24, linear(c, 10, 0, 144, 0, [[0, '#b4623a'], [.35, '#e39763'], [1, '#7c3b20']]), linear(d, 10, 0, 144, 0, round(d, .76, .9)));
    for (let i = 0; i < 34; i++) {
      const a = -Math.PI / 2 + (rand() - .5) * 2.3, L = 70 + rand() * 95, bx = 77 + (rand() - .5) * 50, by = 884;
      const ex = Math.min(146, Math.max(6, bx + Math.cos(a) * L)), ey = by + Math.sin(a) * L, nx = -(ey - by) * .16, ny = (ex - bx) * .16;
      const leaf = ctx => { ctx.beginPath(); ctx.moveTo(bx, by); ctx.quadraticCurveTo((bx + ex) / 2 + nx, (by + ey) / 2 + ny, ex, ey); ctx.quadraticCurveTo((bx + ex) / 2 - nx, (by + ey) / 2 - ny, bx, by); };
      const s = i / 34;
      leaf(c); c.fillStyle = css(mix([30, 66, 34], [120, 160, 72], s * .8 + rand() * .2)); c.fill(); c.strokeStyle = 'rgba(20,40,16,.35)'; c.lineWidth = 1.5; c.stroke();
      leaf(d); d.fillStyle = g(.64 + s * .16); d.fill();
    }
    // evening light from the upper left
    c.globalCompositeOperation = 'soft-light';
    c.fillStyle = linear(c, 0, 0, W, H, [[0, 'rgba(255,214,150,.75)'], [.55, 'rgba(255,200,150,.1)'], [1, 'rgba(30,40,90,.5)']]); c.fillRect(0, 0, W, H);
    c.globalCompositeOperation = 'source-over';
    grain(c, rand, 13);
    return { photo, depth };
  }

  /* ---- 2. 旧木门: studs at two heights; the taller ones form the clue ---- */
  const DIGIT = ['11111', '00010', '00100', '01000', '01000'];          // 7
  function door() {
    const { photo, depth, c, d } = pair(), rand = rng(88);
    const rect = (x, y, w, h, fill, z) => { c.fillStyle = fill; c.fillRect(x, y, w, h); d.fillStyle = typeof z === 'number' ? g(z) : z; d.fillRect(x, y, w, h); };
    rect(0, 0, W, H, '#7a1f19', .12);
    for (let i = 0; i < 6; i++) {
      const x = 70 + i * 105, t = rand() * .25;
      rect(x, 0, 103, H, linear(c, x, 0, x + 103, 0, [[0, css(mix([158, 42, 32], [90, 20, 18], t))], [.5, css(mix([140, 34, 28], [90, 20, 18], t))], [1, '#6d1a16']]), .14);
      for (let k = 0; k < 26; k++) { const gx = x + rand() * 100, y = rand() * H; c.fillStyle = `rgba(${rand() < .4 ? '225,120,90' : '40,6,6'},${.05 + rand() * .13})`; c.fillRect(gx, y, 1 + rand() * 1.6, 60 + rand() * 260); }
      c.fillStyle = 'rgba(16,2,2,.75)'; c.fillRect(x - 2, 0, 3, H);
    }
    // jambs and lintel
    [[0, 58], [W - 58, 58]].forEach(([x, w], i) => {
      shadow(c, i ? -10 : 14, 0, 26, .7, () => { c.fillStyle = '#5b5a55'; c.fillRect(x, 0, w, H); });
      rect(x, 0, w, H, linear(c, x, 0, x + w, 0, [[0, '#8f8c83'], [.4, '#aeaaa0'], [1, '#6c6a63']]), .8);
    });
    shadow(c, 0, 22, 30, .75, () => { c.fillStyle = '#5b5a55'; c.fillRect(0, 0, W, 128); });
    rect(0, 0, W, 128, linear(c, 0, 0, 0, 128, [[0, '#b9b5aa'], [.75, '#97938a'], [1, '#62605a']]), .86);
    c.strokeStyle = 'rgba(40,38,34,.55)'; c.lineWidth = 4;
    for (let i = 0; i < 9; i++) { const x = 60 + i * 81; c.beginPath(); c.arc(x, 66, 26, Math.PI, 0); c.arc(x + 13, 66, 13, 0, Math.PI); c.stroke(); }

    const dome = (x, y, r, z0, z1, boss) => {
      shadow(c, 9, 13, 13, .75, () => { c.fillStyle = '#3a230c'; c.beginPath(); c.arc(x, y, r, 0, 7); c.fill(); });
      c.fillStyle = radial(c, x, y, r * 1.02, [[0, '#fff0bd'], [.22, '#e0b45c'], [.62, '#a87730'], [.9, '#5f3c14'], [1, '#8d6325']], x - r * .32, y - r * .36);
      c.beginPath(); c.arc(x, y, r, 0, 7); c.fill();
      const s = []; for (let i = 0; i <= 10; i++) { const t = i / 10; s.push([t, g(z0 + (z1 - z0) * (boss ? Math.sqrt(1 - t * t) : 1 - t * t))]); }
      d.fillStyle = radial(d, x, y, r, s); d.beginPath(); d.arc(x, y, r, 0, 7); d.fill();
    };
    for (let r = 0; r < 5; r++) for (let q = 0; q < 5; q++) {
      const on = DIGIT[r][q] === '1';
      dome(148 + q * 118, 214 + r * 106, 34, on ? .6 : .34, on ? .64 : .38, false);
    }
    // knocker
    const kx = 384, ky = 816;
    dome(kx, ky, 84, .2, .5, true);
    for (let i = 0; i < 24; i++) { const a = i / 24 * Math.PI * 2; c.fillStyle = 'rgba(56,32,8,.5)'; c.beginPath(); c.ellipse(kx + Math.cos(a) * 68, ky + Math.sin(a) * 68, 10, 3.5, a, 0, 7); c.fill(); }
    const ring = (ctx, w) => { ctx.lineWidth = w; ctx.beginPath(); ctx.arc(kx, ky + 62, 74, 0, 7); ctx.stroke(); };
    shadow(c, 14, 18, 14, .75, () => { c.strokeStyle = '#6b4517'; ring(c, 24); });
    c.strokeStyle = linear(c, kx - 74, ky, kx + 74, ky + 136, [[0, '#ffe7a4'], [.4, '#bb8636'], [1, '#6b4517']]); ring(c, 21);
    c.strokeStyle = 'rgba(255,246,210,.55)'; ring(c, 4);
    d.strokeStyle = g(.84); ring(d, 24);
    dome(kx, ky - 6, 24, .86, .92, true);
    grain(c, rand, 12);
    return { photo, depth };
  }

  /* Imported picture: no measurement, only a soft centre bulge plus blurred brightness. */
  function fromImage(img) {
    const { photo, depth, c, d } = pair();
    const iw = img.naturalWidth || img.width, ih = img.naturalHeight || img.height, k = Math.max(W / iw, H / ih);
    c.drawImage(img, (W - iw * k) / 2, (H - ih * k) / 2, iw * k, ih * k);
    const s = canvas(24, 32), sc = s.getContext('2d'); sc.drawImage(photo, 0, 0, 24, 32);
    const im = sc.getImageData(0, 0, 24, 32), p = im.data;
    for (let y = 0; y < 32; y++) for (let x = 0; x < 24; x++) {
      const i = (y * 24 + x) * 4, l = (p[i] * .3 + p[i + 1] * .59 + p[i + 2] * .11) / 255;
      const r = Math.hypot((x - 11.5) / 12, (y - 15.5) / 16);
      const v = 255 * Math.min(1, .12 + .5 * Math.max(0, 1 - r * r) + .3 * l);
      p[i] = p[i + 1] = p[i + 2] = v; p[i + 3] = 255;
    }
    sc.putImageData(im, 0, 0); d.imageSmoothingQuality = 'high'; d.drawImage(s, 0, 0, W, H);
    return { photo, depth };
  }

  /* Stone tablet hidden behind the column (scene 1), sharp or smeared. */
  function tablet(text, blurred) {
    const a = canvas(128, 256), c = a.getContext('2d');
    c.fillStyle = linear(c, 0, 0, 128, 256, [[0, '#e9e0cc'], [1, '#b7aa91']]); c.fillRect(0, 0, 128, 256);
    c.strokeStyle = '#6a5d49'; c.lineWidth = 5; c.strokeRect(9, 9, 110, 238);
    c.fillStyle = '#2b231b'; c.font = '700 60px "Helvetica Neue",Arial,sans-serif'; c.textAlign = 'center'; c.textBaseline = 'middle';
    [...text].forEach((ch, i) => c.fillText(ch, 64, 44 + i * 57));
    if (!blurred) return a;
    const s = canvas(5, 9), sc = s.getContext('2d'); sc.imageSmoothingQuality = 'high';
    const m = canvas(20, 36); m.getContext('2d').drawImage(a, 0, 0, 20, 36); sc.drawImage(m, 0, 0, 5, 9);
    const b = canvas(128, 256), bc = b.getContext('2d'); bc.imageSmoothingQuality = 'high'; bc.drawImage(s, 0, 0, 128, 256);
    return b;
  }

  /* Static street picture that stands in for the camera. */
  function street(w, h, box) {
    const a = canvas(w, h), c = a.getContext('2d'), rand = rng(7), hz = h * .6;
    c.fillStyle = linear(c, 0, 0, 0, hz, [[0, '#5d7690'], [.6, '#b7b3a8'], [1, '#e2c9a4']]); c.fillRect(0, 0, w, hz);
    c.fillStyle = linear(c, 0, hz, 0, h, [[0, '#6f675e'], [1, '#37332f']]); c.fillRect(0, hz, w, h - hz);
    const block = (x0, x1, top0, top1, col) => {
      const b0 = hz + (hz - top0) * .22, b1 = hz + (hz - top1) * .22;
      c.fillStyle = linear(c, x0, 0, x1, 0, col.map((v, i) => [i, v]));
      c.beginPath(); c.moveTo(x0, top0); c.lineTo(x1, top1); c.lineTo(x1, b1); c.lineTo(x0, b0); c.fill();
      for (let r = 0; r < 5; r++) for (let q = 0; q < 3; q++) {
        const u = (q + .3) / 3, u2 = (q + .68) / 3, v = (r + .3) / 5.6, v2 = (r + .78) / 5.6;
        const X = t => x0 + (x1 - x0) * t, Y = (t, s) => (top0 + (top1 - top0) * t) * (1 - s) + (b0 + (b1 - b0) * t) * s;
        c.fillStyle = rand() < .3 ? '#e8c27c' : '#39424a';
        c.beginPath(); c.moveTo(X(u), Y(u, v)); c.lineTo(X(u2), Y(u2, v)); c.lineTo(X(u2), Y(u2, v2)); c.lineTo(X(u), Y(u, v2)); c.fill();
      }
    };
    block(w * .32, w * .52, hz * .55, hz * .62, ['#8d8175', '#7d746b']);
    block(w * .5, w * .74, hz * .46, hz * .5, ['#75706b', '#8a7f72']);
    block(-w * .1, w * .34, -h * .02, hz * .42, ['#7c5a48', '#5d473d']);
    block(w * .7, w * 1.12, hz * .36, -h * .04, ['#6d625a', '#91806c']);
    c.strokeStyle = 'rgba(20,18,16,.28)'; c.lineWidth = 1.2;
    for (let i = -12; i <= 24; i++) { c.beginPath(); c.moveTo(w / 2 + (i - 6) * 9, hz); c.lineTo(w / 2 + (i - 6) * 90, h); c.stroke(); }
    for (let i = 1; i < 12; i++) { const y = hz + (h - hz) * i * i / 121; c.beginPath(); c.moveTo(0, y); c.lineTo(w, y); c.stroke(); }
    c.save(); c.translate(box.x, box.y); c.scale(1, .16);
    c.fillStyle = radial(c, 0, 0, box.w * .75, [[0, 'rgba(8,7,6,.85)'], [.6, 'rgba(8,7,6,.5)'], [1, 'rgba(8,7,6,0)']]);
    c.fillRect(-box.w, -box.w, box.w * 2, box.w * 2); c.restore();
    c.fillStyle = linear(c, 0, 0, 0, h, [[0, 'rgba(0,0,0,.45)'], [.2, 'rgba(0,0,0,0)'], [.7, 'rgba(0,0,0,0)'], [1, 'rgba(0,0,0,.6)']]); c.fillRect(0, 0, w, h);
    return a;
  }

  window.Scenes = {
    W, H, fromImage, tablet, street,
    list: { facade: { name: '街角立面', draw: facade }, door: { name: '旧木门', draw: door } }
  };
})();
