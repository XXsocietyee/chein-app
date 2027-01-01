// 多选在各种屏上放不放得下：竹简走小程序真的排字（type.js）加 App 自己的上下沿和收紧的办法，圆走 ChoiceDot/layout.mjs（照抄的 ChoiceDotLayout.swift）。
//   node fit.mjs --chengyin <dice/q-next 的检出目录>
import path from 'node:path'; import { createRequire } from 'node:module'; import { Layout } from '../ChoiceDot/layout.mjs';
const need = createRequire(import.meta.url), i = process.argv.indexOf('--chengyin'), { layout } = need(path.resolve(process.argv[i + 1], 'chengyinhub-xcx/pages/playrun/components/q-choice/engine/type.js'));
const m = (t, s) => [...t].reduce((a, c) => a + (c.charCodeAt(0) < 128 ? .55 : 1) * s, 0), line = '这一句写得很长很长，长到要在很窄的手机上折成好几行，也一个字都不能被切掉，更不能压到旁边去', title = '这道题的题目写到了允许的最长'.repeat(6).slice(0, 80);
const lists = { 短: ['守门人', '送信的孩子', '住在楼上的画家'], 两项: ['左', '右'], 最长: Array.from({ length: 6 }, (_, k) => (k + 1) + line.slice(0, 41)) }, screens = [[375, 667, 20, 0], [375, 812, 50, 34], [393, 852, 59, 34], [402, 874, 62, 34], [440, 956, 62, 34]]; let n = 0, bad = 0;
const say = (name, why, more) => { n++; if (why.length) bad++; console.log(`${why.length ? '错  ' : '过  '}${name} · ${more}${why.length ? ' · ' + [...new Set(why)].join('、') : ''}`); };
for (const [w, h, st, sb] of screens) for (const key of Object.keys(lists)) {
  const list = lists[key], long = key === '最长', body = h - Math.max(20, sb + 10), y0 = st + 75 + (long ? Math.min(h * .2, Math.ceil(80 / Math.floor((w - 56) / 20)) * 32.4) : 32.4);
  for (const words of [0, 21.75, 43.5, 65.25, 108.75]) { // 竹简。ChoiceBambooLayout.swift 里 isMulti 的那几句
    const top = y0 + (w < 390 ? 57 : 44), end = body - 52 - 12, room = end - top - 32, plan = layout(list, room, w, m, false), rows = plan.rows.map(q => ({ ...q, need: Math.max(q.need, 44) })); let sum = rows.reduce((a, q) => a + q.need, 0);
    if (sum > room) { const pad = Math.max(3, (room - rows.reduce((a, q) => a + q.h, 0)) / rows.length); rows.forEach(q => { q.need = q.h + pad; }); sum = rows.reduce((a, q) => a + q.need, 0); }
    const sq = Math.min(1, room / sum), extra = Math.max(0, Math.min(room - sum, sum * .42)), ext = rows.map(q => q.need * sq + extra * q.need / sum), start = top + 16 + (room - sum * sq - extra) * .55, last = start + ext.reduce((a, v) => a + v, 0), why = [];
    if (start - 16 < top - .01) why.push('上沿高了'); if (last + 16 > end + .01) why.push('压着按钮'); rows.forEach((q, j) => { if (q.h > ext[j] + .01) why.push(`第 ${j + 1} 句比那格高 ${(q.h - ext[j]).toFixed(1)}`); if (ext[j] < 43.9) why.push(`点按只有 ${ext[j].toFixed(1)}`); if (48 + q.w + 30 > w) why.push('抽出来字出屏'); if (q.lines.map(l => l.t).join('') !== list[j]) why.push('字少了'); });
    // QZChoiceBambooMultiYield.target：那句话有几行就往下让几行，放不下再缩
    const a = start - 16, b = last + 16, need2 = y0 + 10 + words + 6, moved = words > 0 && need2 > a + .5, yk = moved ? Math.max(.3, Math.min(1, (body - 52 - 6 - need2) / (b - a))) : 1; if (words && (moved ? need2 : a) < y0 + 10 + words) why.push('压着话'); if (moved && need2 + (b - a) * yk > body - 52) why.push('让到按钮上了');
    say(`竹简 ${w}×${h} ${key}，话 ${Math.round(words / 21.75)} 行`, why, `字 ${plan.z}，缩到 ${yk.toFixed(2)}，最矮 ${Math.min(...ext).toFixed(0)}，离按钮 ${(body - 52 - last - 16).toFixed(0)}`); }
  for (const note of ['', '有一样不是她的。', line]) { // 圆
    const L = Layout(long ? title : '哪些是她落下的？', list, w, st + 75, body + 4, true), { g, h: head } = L.arrange(list.map((_, k) => k), note), why = [], foot = Math.max(...g.at.map(p => p[1] + g.r)), up = Math.min(...g.at.map(p => p[1] - g.r)), low = head.m ? head.m.y + head.m.h : head.q.y + head.q.h;
    if (foot > body - 52 - 6) why.push('圆压着按钮'); if (low > up + .5 && low > g.head + .5) why.push('字压着圆'); if (g.r < 22) why.push('圆太小'); g.at.forEach((p, a) => { /* 两三个圆时原来就各出屏几点，字不出 */ if (p[0] - g.r < -10 * w / 390 || p[0] + g.r > w + 10 * w / 390) why.push('圆出屏'); g.at.slice(a + 1).forEach(q => { if (Math.hypot(p[0] - q[0], p[1] - q[1]) < 2 * g.r - 3) why.push('圆叠着'); }); });
    g.L.forEach((l, j) => { if (l.L.join('').replace(/\s/g, '') !== list[j]) why.push('字少了'); l.ws.forEach((v, q) => { const y = Math.max(Math.abs(q - l.L.length / 2), Math.abs(q + 1 - l.L.length / 2)) * l.z * 1.26; if (Math.hypot(v / 2, y) > g.r * 1.01) why.push('字出圆'); }); }); if (head.q.z < 12) why.push(`题面只有 ${head.q.z}`);
    say(`圆 ${w}×${h} ${key}${note ? `，回应 ${note.length} 字` : ''}`, why, `圆 ${g.r.toFixed(0)}，圆里字 ${Math.min(...g.L.map(l => l.z)).toFixed(1)}，题面 ${head.q.z}${head.m ? `，回应 ${head.m.z}` : ''}`); }
}
console.log(`\n${n - bad}/${n} 过`); process.exit(bad ? 1 : 0);
