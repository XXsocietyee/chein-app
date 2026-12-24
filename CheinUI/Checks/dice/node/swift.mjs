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
