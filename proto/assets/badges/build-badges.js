#!/usr/bin/env node
/* Renders the seasonal-stamp badges for passport-sets / stamp-set / stamp-earn / set-reward with the owner's
   mini-program enamel-pin renderer (chengyinhub-xcx subpackageP3/pages/badge-wall/index/enamel-pin.js + glyphs.js,
   copied unchanged into ./src). Each stamp = an enamel pin: a shaped plate, raised metal lines on every colour
   edge, a thick rim, domed hard-enamel gloss (the same look as 开始在场 / 完成一程 on the badge wall).
   Stamps have no dedicated glyph in glyphs.js, so each one gets the place's first character in a ring
   (the badge wall's own fallback for badges without a glyph is a name-initial badge).
     base (free)        silver finish, winter palette plate
     merchant colour    gold finish, the merchant's two colours
     hidden, found      幻彩 (rainbow) finish
     locked / not yet   the renderer's own locked mode: thin line art only, no colour
   Usage (needs Playwright + Chromium):  node proto/assets/badges/build-badges.js   → proto/assets/badges/*.webp */
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const DIR = __dirname;
const SIZE = 360;
const src = (f) => fs.readFileSync(path.join(DIR, 'src', f), 'utf8');
const font = fs.readFileSync(path.join(DIR, 'src', 'noto-serif-sc-900-subset.woff2')).toString('base64');

const SHAPES = ['circle', 'scallop', 'hex', 'octagon', 'flower', 'roundsq', 'hexup', 'scallop', 'octagon', 'circle', 'flower', 'hex'];
const WINTER = [['#7A1426', '#E9B9A8'], ['#1F3A8A', '#B9C2DE'], ['#0B4A47', '#9ED9CF'], ['#3A2414', '#E2C08D']];
// 冬季·老城 (same order as P.bp.set.stamps); m = merchant colour version [plate, accent]
const STAMPS = [
  ['园', ['#1F6E5A', '#C9A227']], ['庙', ['#8E3B2F', '#E2B34A']], ['门'], ['文', ['#33415C', '#D9B26F']], ['渡'], ['铺', ['#3D2B1F', '#C8955A']],
  ['浜'], ['南'], ['阁', ['#2E4A3A', '#B7C77A']], ['香'], ['乔', ['#7A2E3B', '#E7C07A']], ['书'],
];
const SETS = [
  ['winter-old', '园', 'circle', '#7A1426', '#E9B9A8', 'silver'],
  ['xmas-bund', '颂', 'flower', '#0E6B43', '#B9F5D8', 'silver'],
  ['bund-arch', '滩', 'octagon', '#3A2414', '#E2C08D', 'gold'],
  ['suzhou-creek', '河', 'scallop', '#1F3A8A', '#B9C2DE', 'silver'],
  ['wukang', '武', 'hex', '#3A2A5C', '#CDBDF0', 'silver'],
  ['autumn-plane', '梧', 'roundsq', '#5A3A14', '#E9C79A', 'bronze'],
];

const jobs = [];
STAMPS.forEach(([ch, m], i) => {
  const [base, ring] = WINTER[i % WINTER.length];
  jobs.push({ out: `stamp-${i + 1}`, ch, shape: SHAPES[i], base, ring, finish: 'silver' });
  jobs.push({ out: `stamp-${i + 1}-l`, ch, shape: SHAPES[i], base, ring, locked: true });
  if (m) jobs.push({ out: `stamp-${i + 1}-m`, ch, shape: SHAPES[i], base: m[0], ring: m[1], finish: 'gold', dots: true });
});
jobs.push({ out: 'hidden', ch: '雪', shape: 'flower', base: '#14284A', ring: '#BFE3FF', finish: 'rainbow', dots: true });
jobs.push({ out: 'hidden-l', ch: '?', shape: 'flower', base: '#14284A', ring: '#BFE3FF', locked: true });
SETS.forEach(([id, ch, shape, base, ring, finish]) => {
  jobs.push({ out: `set-${id}`, ch, shape, base, ring, finish });
  jobs.push({ out: `set-${id}-l`, ch, shape, base, ring, locked: true });
});
jobs.push({ out: 'reward-white', ch: '园', shape: 'scallop', base: '#F2EEE3', ring: '#7A1426', ink: '#7A1426', finish: 'silver', dots: true });
jobs.push({ out: 'reward-gold', ch: '园', shape: 'scallop', base: '#7A1426', ring: '#F2D27A', finish: 'gold', dots: true });

(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  await p.setContent('<html><body></body></html>');
  await p.addScriptTag({ content: `window.__mods={};(function(){var module={exports:{}};${src('glyphs.js')};window.__mods.glyphs=module.exports;})();(function(){var module={exports:{}};var require=function(){return window.__mods.glyphs;};${src('enamel-pin.js')};window.__mods.enamel=module.exports;})();` });
  await p.evaluate(async (font) => {
    const ff = new FontFace('NSC', `url(data:font/woff2;base64,${font})`, { weight: '900' });
    await ff.load(); document.fonts.add(ff);
  }, font);
  for (const j of jobs) {
    const url = await p.evaluate(({ j, SIZE }) => {
      const E = window.__mods.enamel, G = window.__mods.glyphs;
      const key = 'cy_' + j.out;
      E.PLATE[key] = { shape: j.shape, base: j.base };
      const draw0 = G.__draw0 || (G.__draw0 = G.draw);
      G.draw = function (x, k) {
        if (k !== key) return draw0(x, k);
        x.lineJoin = 'round';
        // ring + 4 rivet dots (merchant / hidden / reward), then the character
        x.strokeStyle = j.ring; x.lineWidth = 7; x.beginPath(); x.arc(0, 0, 66, 0, Math.PI * 2); x.stroke();
        if (j.dots) { x.fillStyle = j.ring; [0, 1, 2, 3].forEach((q) => { const a = q * Math.PI / 2 - Math.PI / 4; x.beginPath(); x.arc(Math.cos(a) * 66, Math.sin(a) * 66, 9, 0, Math.PI * 2); x.fill(); }); }
        x.fillStyle = j.ink || '#F4F1EA';
        x.font = `900 ${j.ch === '?' ? 104 : 96}px NSC, serif`; x.textAlign = 'center'; x.textBaseline = 'middle';
        x.fillText(j.ch, 0, j.ch === '?' ? 4 : 6);
      };
      const c = document.createElement('canvas'); c.width = c.height = SIZE;
      const ctx = c.getContext('2d', { willReadFrequently: true });
      E.render(ctx, SIZE, key, !!j.locked, { finish: j.finish || 'silver', enamel: 'hard' });
      return c.toDataURL('image/webp', 0.9);
    }, { j, SIZE });
    fs.writeFileSync(path.join(DIR, j.out + '.webp'), Buffer.from(url.split(',')[1], 'base64'));
  }
  await b.close();
  console.log(jobs.length, 'badges written to', DIR);
})();
