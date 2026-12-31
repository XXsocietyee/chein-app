import fs from 'node:fs'; import path from 'node:path'; import { fileURLToPath } from 'node:url';
export const here = path.dirname(fileURLToPath(import.meta.url)), ui = path.resolve(here, '../../../../Sources/L22StoryRun'), logic = path.join(ui, 'StoryRunLogic/Sources/SRQuestions');
export const read = f => fs.existsSync(f) ? fs.readFileSync(f, 'utf8') : null;
export const short = f => path.relative(ui, f);
/// 在 f 里找 needle，返回「文件:行」；找不到也说清楚，不编行号。
export function loc(f, needle) { const s = read(f), i = s == null ? -1 : typeof needle === 'string' ? s.indexOf(needle) : s.search(needle); return `${short(f)}:${i < 0 ? '（没找到这一行）' : s.slice(0, i).split('\n').length}`; }
export const files = dir => fs.existsSync(dir) ? fs.readdirSync(dir, { withFileTypes: true }).flatMap(e => e.isDirectory() ? files(path.join(dir, e.name)) : /\.swift$/.test(e.name) ? [path.join(dir, e.name)] : []) : [];
/// 去掉注释再查，免得注释里写了就算有。
export const code = s => s.replace(/^\s*\/\/.*$/gm, '').replace(/\s\/\/ .*$/gm, '');
export const tally = { 过: 0, 不过: 0, 未到: 0 };
export function line(state, name, note = '') { tally[state]++; console.log(`${state}  ${name}${note ? ' · ' + note : ''}`); }
