// 把纯算的 Swift 函数原样取出来，换成 JS 跑：只认 Logic 里用到的那一小部分写法。它验的是源码里的数和算式，不等于 Swift 编译通过。
const pair = {'(': ')', '[': ']', '{': '}'};
/** 从 i 处的括号配到它的另一半，返回那一半的位置 */
export function close(s, i) { let d = 0; for (let k = i; k < s.length; k++) { if (s[k] === '"') { k = s.indexOf('"', k + 1); continue; } if (pair[s[k]]) d++; else if (')]}'.includes(s[k]) && !--d) return k; } throw Error('括号没配上：' + s.slice(i, i + 60)); }
/** 按最外层的逗号切开 */
export function split(s) { const out = []; let d = 0, a = 0; for (let k = 0; k < s.length; k++) { if (s[k] === '"') { k = s.indexOf('"', k + 1); continue; } if (pair[s[k]]) d++; else if (')]}'.includes(s[k])) d--; else if (s[k] === ',' && !d) { out.push(s.slice(a, k)); a = k + 1; } } out.push(s.slice(a)); return out.map(t => t.trim()).filter(Boolean); }
/** 一个式子：带名字的参数收成最后一个对象，尾随闭包变成最后一个参数 */
export function expr(s) {
  let out = ''; for (let i = 0; i < s.length; i++) {
    const c = s[i];
    if (c === '"') { const j = s.indexOf('"', i + 1); out += s.slice(i, j + 1); i = j; continue; }
    if (c === '(' || c === '[') {
      const j = close(s, i), args = split(s.slice(i + 1, j)), plain = [], named = [];
      args.forEach(a => { const m = a.match(/^([a-zA-Z_]\w*): ([\s\S]*)$/); m ? named.push(m[1] + ': ' + expr(m[2])) : plain.push(expr(a)); });
      const call = c === '(' && /[\w$]$/.test(out);
      if (c === '(' && !call && plain.length > 1) { out += '[' + plain.join(', ') + ']'; i = j; continue; }      // 元组
      if (named.length) plain.push('{' + named.join(', ') + '}');
      let tail = ''; const m = call && s.slice(j + 1).match(/^ \{ (\w+) in /);
      if (m) { const k = j + 2, e = close(s, k); plain.push(`${m[1]} => (${expr(s.slice(k + m[0].length - 1, e).trim())})`); i = e; } else i = j;
      out += c + plain.join(', ') + (c === '(' ? ')' : ']') + tail; continue;
    }
    if (c === '.' && /[a-z]/.test(s[i + 1] || '') && !/[\w)\]?!]$/.test(out)) { out += '$.'; continue; }      // .fade(…)、.gleam
    out += c;
  }
  return out;
}
/** 取出 func name(…) 的函数体 */
export function body(src, name) { const i = src.search(new RegExp(`func ${name}\\(`)); if (i < 0) throw Error('没有 ' + name); const a = src.indexOf('{', close(src, src.indexOf('(', i))); return src.slice(a + 1, close(src, a)); }
/** 几行 let、var、append、+=、return 组成的函数体 */
export function lines(b) {
  const flat = []; let hold = ''; b.replace(/\/\/.*$/gm, '').split('\n').forEach(l => { hold += (hold ? ' ' : '') + l.trim(); let d = 0; for (const c of hold) { if ('([{'.includes(c)) d++; if (')]}'.includes(c)) d--; } if (!d && !hold.endsWith(',') && hold) { flat.push(hold); hold = ''; } });
  return flat.map(l => { let m;
    if ((m = l.match(/^(let|var) (.*)$/))) return 'let ' + split(m[2]).map(p => { const [, k, v] = p.match(/^(\w+)(?:: [^=]+)? = (.*)$/); return `${k} = ${expr(v)}`; }).join(', ') + ';';
    if ((m = l.match(/^if (\w+) \{ (.*) \}$/))) return `if (${m[1]}) { ${lines(m[2])} }`;
    if ((m = l.match(/^out\.append\((.*)\)$/))) return `out.push(${expr(m[1])});`;
    if ((m = l.match(/^out \+= (.*)$/))) return `out = out.concat(${expr(m[1])});`;
    return (l.startsWith('return ') ? '' : 'return ') + expr(l) + ';'; }).join('\n');
}

/* ---- 整个 struct、enum 换成 JS 的类：成员不写 self 也找得到（with），带名字的参数收成最后一个对象 ---- */
const OPEN = '([{', SHUT = ')]}';
const strip = s => s.replace(/^\s*\/\/.*$/gm, '').replace(/ +\/\/ .*$/gm, '');
/** 从 i 起读一句：到这一层的换行为止；没说完的（下一行接着算符、上一行停在逗号）往下续 */
function sentence(s, i) { let d = 0, k = i; for (; k < s.length; k++) { const c = s[k]; if (c === '"') { k = s.indexOf('"', k + 1); continue; } if (OPEN.includes(c)) d++; else if (SHUT.includes(c)) d--; else if (c === ';' && !d) break; else if (c === '\n' && !d) { const past = s.slice(i, k).trimEnd(), next = s.slice(k).trimStart(); if (!/[,&|+\-*/?:=]$/.test(past) && !/^([?:&|+*/.]|- )/.test(next)) break; } } return k; }
const head = (s, i) => { let d = 0; for (let k = i; k < s.length; k++) { const c = s[k]; if (c === '"') { k = s.indexOf('"', k + 1); continue; } if (c === '{' && !d) return k; if (OPEN.includes(c)) d++; if (SHUT.includes(c)) d--; } throw Error('没有花括号'); };
/** 式子：先把 Swift 的几样写法换掉 */
export function ex(s) {
  s = s.trim().replace(/\bnil\b/g, 'null').replace(/&random\b/g, 'random').replace(/(^|[^\w)\]}])\.pi\b/g, '$1PI').replace(/\bDouble\.pi\b/g, 'PI').replace(/\bSelf\b/g, 'this.constructor').replace(/\bself\./g, 'this.').replace(/\(0\.\.<1\)|0\.\.<1\b/g, 'UNIT');
  // 尾随闭包 name { x in … } → name(x => (…))
  for (let m; (m = s.match(/(\)|\w) \{ (\w+) in /));) { const a = m.index + m[1].length + 1, e = close(s, a), inner = s.slice(m.index + m[0].length, e).trim(), fn = `${m[2]} => (${inner})`; s = (m[1] === ')' ? s.slice(0, m.index) + ', ' + fn + ')' : s.slice(0, m.index + 1) + '(' + fn + ')') + s.slice(e + 1); }
  return expr(s).replace(/=> \(\(/g, '=> ((').replace(/(\w+): /g, '$1: ');
}
const conds = s => { const pre = [], c = split(s).map(p => { const m = p.match(/^(?:let|var) (\w+)(?: = ([\s\S]*))?$/); if (m) { if (m[2]) pre.push(`let ${m[1]} = ${ex(m[2])};`); return `${m[1]} != null`; } return `(${ex(p)})`; }); return [pre.join(' '), c.join(' && ')]; };
const seq = r => { const m = r.match(/^(.*?)\.\.(<|\.)(.*)$/); return m ? `range(${ex(m[1])}, ${ex(m[3])}${m[2] === '.' ? ' + 1' : ''})` : ex(r); };
export function block(s, wantsValue) {
  s = strip(s); const out = []; let i = 0, n = 0;
  while (true) {
    while (i < s.length && /[\s;]/.test(s[i])) i++; if (i >= s.length) break; n++;
    const rest = s.slice(i); let m;
    if ((m = rest.match(/^guard /))) { const b = head(s, i), e = close(s, b), [pre, c] = conds(s.slice(i + 6, b).trim().replace(/\s*else$/, '')); out.push(`${pre} if (!(${c})) { ${block(s.slice(b + 1, e))} }`); i = e + 1; continue; }
    if ((m = rest.match(/^(if|while) /))) { const b = head(s, i), e = close(s, b), [pre, c] = conds(s.slice(i + m[0].length, b)); let t = `${pre} ${m[1]} (${c}) { ${block(s.slice(b + 1, e))} }`; i = e + 1; let q; while ((q = s.slice(i).match(/^\s*else (if )?/))) { const b2 = head(s, i), e2 = close(s, b2); t += q[1] ? ` else if (${conds(s.slice(i + q[0].length, b2))[1]}) { ${block(s.slice(b2 + 1, e2))} }` : ` else { ${block(s.slice(b2 + 1, e2))} }`; i = e2 + 1; } out.push(t); continue; }
    if ((m = rest.match(/^for (\([^)]*\)|\w+) in /))) { const b = head(s, i), e = close(s, b), [over, where] = s.slice(i + m[0].length, b).trim().split(' where '); const v = m[1].startsWith('(') ? '[' + m[1].slice(1, -1) + ']' : m[1]; out.push(`for (const ${v} of ${seq(over)}) { ${where ? `if (!(${ex(where)})) continue;` : ''} ${block(s.slice(b + 1, e))} }`); i = e + 1; continue; }
    if ((m = rest.match(/^switch /))) { const b = head(s, i), e = close(s, b), arms = strip(s.slice(b + 1, e)).split(/^\s*case /m).slice(1).map(a => { const k = a.indexOf(':'); return a.slice(0, k).split(',').map(v => `case ${ex(v)}:`).join(' ') + ` { ${block(a.slice(k + 1), wantsValue)} }`; }); out.push(`switch (${ex(s.slice(i + 7, b))}) { ${arms.join('\n')} }`); i = e + 1; continue; }
    const e = sentence(s, i), t = s.slice(i, e).trim(); i = e + 1;
    if ((m = t.match(/^(?:let|var) ([\s\S]*)$/))) out.push('let ' + split(m[1]).map(p => { const q = p.match(/^(\w+)(?:: ([^=]+?))?(?: = ([\s\S]*))?$/); return q[1] + (q[3] ? ' = ' + ex(q[3]) : ''); }).join(', ') + ';');
    else if (/^return\b/.test(t)) out.push('return ' + ex(t.slice(6)) + ';');
    else if (/^(continue|break)$/.test(t)) out.push(t + ';');
    else if ((m = t.match(/^(\w+)\?\.(\w+) = ([\s\S]*)$/))) out.push(`if (${m[1]} != null) ${m[1]}.${m[2]} = ${ex(m[3])};`);
    else { const q = t.match(/^([\w.[\]()]+(?: \+ 1)?) ([-+*/]?=) ([\s\S]*)$/); out.push(q ? `${ex(q[1])} ${q[2]} ${ex(q[3])};` : (wantsValue && n === 1 && !s.slice(i).trim() ? 'return ' : '') + ex(t) + ';'); }
  }
  return out.join('\n');
}
function params(s) { const plain = [], named = []; split(s).forEach(p => { const m = p.match(/^(\w+)(?: (\w+))?: ([^=]+?)(?: = ([\s\S]*))?$/), inner = m[2] || m[1], dflt = m[4] ? ' = ' + ex(m[4]) : ''; m[1] === '_' ? plain.push(inner + dflt) : named.push((m[2] ? `${m[1]}: ${inner}` : inner) + dflt); }); return plain.concat(named.length ? [`{${named.join(', ')}} = {}`] : []).join(', '); }
/** name 这个 struct 或 enum 换成一个工厂：叫它就是 init。env 是里面用到的别的东西 */
export function load(src, name, env) {
  const a = src.search(new RegExp(`(struct|enum) ${name}\\b`)), b = head(src, a), s = strip(src.slice(b + 1, close(src, b))), C = class {}, fields = []; let i = 0, init = null; const scope = env, keys = () => Object.keys(scope);
  const fn = (p, code) => new Function('$env', `with ($env) { return function (...$a) { with (this) { return (function (${p}) { ${code} }).apply(this, $a); } } }`)(scope);
  while (true) {
    while (i < s.length && /[\s;]/.test(s[i])) i++; if (i >= s.length) break; const rest = s.slice(i); let m;
    if ((m = rest.match(/^(?:private |mutating )*(static )?(?:private |mutating )*func (\w+)\(/)) || (m = rest.match(/^(init)()\(/))) { const p = i + m[0].length - 1, q = close(s, p), k = head(s, q + 1), e = close(s, k), f = fn(params(s.slice(p + 1, q)), block(s.slice(k + 1, e), true)); if (m[1] === 'init') init = f; else (m[1] ? C : C.prototype)[m[2]] = f; i = e + 1; continue; }
    if ((m = rest.match(/^(?:private )?struct (\w+)/))) { const k = head(s, i), e = close(s, k); C[m[1]] = scope[m[1]] = load(s.slice(i, e + 1), m[1], scope); i = e + 1; continue; }
    if ((m = rest.match(/^(?:private )?(static )?var (\w+): [^={\n]+ \{/))) { const k = i + m[0].length - 1, e = close(s, k); Object.defineProperty(m[1] ? C : C.prototype, m[2], {get: fn('', block(s.slice(k + 1, e), true)), configurable: true}); i = e + 1; continue; }
    const e = sentence(s, i), t = s.slice(i, e).trim(); i = e + 1; m = t.match(/^(?:private(?:\(set\))? )?(static )?(?:let|var) ([\s\S]*)$/); if (!m) throw Error('不认得：' + t);
    split(m[2]).forEach(p => { const q = p.match(/^(\w+)(?:: ([^=]+?))?(?: = ([\s\S]*))?$/); if (m[1]) C[q[1]] = fn('', 'return ' + ex(q[3])).call(C); else fields.push([q[1], q[3] ? fn('', 'return ' + ex(q[3])) : /\?$/.test(q[2]) ? () => null : () => undefined]); });
  }
  const make = (...args) => { const o = new C(); for (const [k, f] of fields) o[k] = f.call({}); if (init) init.apply(o, args); else Object.assign(o, args[0]); return o; };
  Object.setPrototypeOf(make, C); Object.assign(make, {of: C}); C.prototype.toString = function () { return name; }; return make;
}
/** 只取 names 这几个函数，挂到 self 上（导演的扩展里不带闭包的那些） */
export function graft(src, names, env, self) { for (const n of names) { const i = src.search(new RegExp(`func ${n}\\(`)), p = src.indexOf('(', i), q = close(src, p), k = head(src, q + 1); self[n] = new Function('$env', `with ($env) { return function (...$a) { with (this) { return (function (${params(src.slice(p + 1, q))}) { ${block(src.slice(k + 1, close(src, k)).replace(/clock\.after\((.*?)\) \{ \[weak self\] in[\s\S]*?\n        \}/, 'clock.soon($1)'), true)} }).apply(this, $a); } } }`)(env); } return self; }
/** Swift 自带的那几样 */
export function lend() {
  const add = (P, o) => { for (const k in o) if (!(k in P)) Object.defineProperty(P, k, {value: o[k], configurable: true, writable: true}); }, get = (P, k, f) => Object.defineProperty(P, k, {get: f, configurable: true});
  add(Number.prototype, {rounded(way) { return way === 'down' ? Math.floor(this) : Math.sign(this) * Math.floor(Math.abs(this) + 0.5); }, squareRoot() { return Math.sqrt(this); }, truncatingRemainder(o) { return this % o.dividingBy; }});
  add(Array.prototype, {contains(f) { return this.some(typeof f === 'function' ? f : v => v === f); }, allSatisfy(f) { return this.every(f); }, append(v) { this.push(v); }, removeAll(f) { const keep = f ? this.filter(v => !f(v)) : []; this.length = 0; this.push(...keep); }, enumerated() { return this.map((v, i) => [i, v]); }});
  get(Array.prototype, 'isEmpty', function () { return !this.length; }); get(Array.prototype, 'indices', function () { return this.map((_, i) => i); }); get(Array.prototype, 'count', function () { return this.length; });
  const {sin, cos, exp, pow, abs, min, max, PI} = Math; return {sin, cos, exp, pow, abs, min, max, PI, Int: Math.trunc, UNIT: 'unit', range: (a, b) => Array.from({length: Math.max(0, b - a)}, (_, i) => a + i)};
}
