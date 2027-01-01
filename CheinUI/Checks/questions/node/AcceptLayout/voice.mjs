// 旁白和减弱动态：照清单查源码里有没有对应的写法。只能说明「写了」，不能说明真机念得对。
//   node voice.mjs
import path from 'node:path'; import { ui, logic, read, loc, files, code, line, tally, short } from './lib.mjs';
const Q = path.join(ui, 'Questions'), S = logic, V = {
  bamboo: ['选择·竹简', 'Choice/Bamboo/QZChoiceBambooView.swift', ['Choice/Bamboo'], ['Choice/Bamboo']], dot: ['选择·句号', 'Choice/Dot/QZChoiceDotView.swift', ['Choice/Dot'], ['Choice/Dot']], image: ['选图', 'Image/QZImageView.swift', ['Image'], ['Image']], spell: ['选字', 'Spell/QZSpellView.swift', ['Spell'], ['Spell']],
  table: ['选择·证据表', 'Table/QZTableView.swift', ['Table'], ['Table']],
  order: ['排序', 'Order/QZOrderView.swift', ['Order'], ['Order']], match: ['连线', 'Match/QZMatchView.swift', ['Match'], ['Match']], sorting: ['分类', 'Sorting/QZSortingView.swift', ['Sorting'], ['Sorting']], story: ['剧情选择', 'Story/QZStoryView.swift', ['Story'], ['Story']],
};
// 每条：[清单里的事, 在哪找（view 只看那个界面文件，all 看这种题全部源码）, 要有的写法]
const VOICE = {
  table: [['每一行、每条规则有名字', 'view', /accessibilityLabel\(voice\.label\)/], ['有状态', 'view', /accessibilityValue\(voice\.value\)/], ['双击就选', 'view', /accessibilityAction \{ press\(voice\) \}/], ['能划掉、恢复', 'view', /Button\(name\) \{ send\(model\.act \{ \$0\.strike/], ['全部恢复、确认是按钮', 'view', /Text\("全部恢复"\)[\s\S]*\$0\.submit\(phase: phase\)/], ['选错过的念「不能再选」', 'all', /不对，不能再选/], ['没送到念得出', 'all', /已选，没送到/]],
  bamboo: [['每一句有名字', 'view', /accessibilityLabel\(voice\.label\)/], ['每一句有状态（选了、等结果、没送到、不对）', 'view', /accessibilityValue\(voice\.value\)/], ['双击就选', 'view', /accessibilityAction \{ model\.choose\(voice\.index\) \}/], ['选了会交', 'all', /send\(\.submit\(\.pick/], ['坏掉的念「不能再选」', 'all', /不对，不能再选/], ['没送到念得出', 'all', /没送到/]],
  dot: [['题面是标题', 'view', /return \.isHeader/], ['每个圆有名字', 'view', /accessibilityLabel\(voice\.label\)/], ['有状态', 'view', /accessibilityValue\(voice\.value\)/], ['双击就选', 'view', /accessibilityAction \{ if let i = voice\.option, voice\.canChoose/], ['选过的还念得到', 'all', /选过了，不对/], ['没送到念得出', 'all', /选了，没送到/]],
  image: [['每张图有名字', 'view', /accessibilityLabel\(voice\.label\)/], ['有状态（圈着、圈错、圈过）', 'view', /accessibilityValue\(state\(voice\)\)/], ['双击就圈', 'view', /accessibilityAction \{ send\(model\.choose\(voice\.id\)\) \}/], ['没下来能重新下载', 'view', /Button\("重新下载"\)/], ['没送到念得出', 'all', /圈着，没送到/]],
  spell: [['匾、格子、字块有名字', 'view', /accessibilityLabel\(voice\.label\)/], ['有状态（缺几个、填了哪个）', 'view', /accessibilityValue\(voice\.value\)/], ['字块双击放进第一个缺口', 'view', /case let \.tile\(k\): send\(model\.choose\(tile: k, cell: nil/], ['能选放进第几个', 'view', /Button\("放进\\\(target\.name\)"\)/], ['填错能拿回来', 'view', /case let \.cell\(i\): send\(model\.take\(cell: i/], ['摸一遍就交', 'view', /Button\("摸一遍"\)/], ['没送到念得出', 'all', /没送到/]],
  order: [['每条念文字', 'view', /accessibilityLabel\(model\.items\[strip\.index\]\.text\)/], ['每条念在第几', 'view', /accessibilityValue\(QZOrderVoice\.place/], ['上移、下移', 'view', /Button\("上移"\)[\s\S]*Button\("下移"\)/], ['放到第几条', 'view', /Button\("放到第 \\\(slot \+ 1\) 条"\)/], ['从头捋到尾就是交', 'view', /accessibilityAction \{ model\.wipeAll\(\) \}/], ['搬完念放到第几', 'all', /QZOrderVoice\.moved\(/], ['没送到念得出', 'all', /没送到，摆好的还在/]],
  match: [['每行、每条有名字', 'view', /accessibilityLabel\(voice\.label\)/], ['有状态（空着、接上、等结果、没接上）', 'view', /accessibilityValue\(voice\.value\)/], ['双击拿起，再双击一行放下', 'view', /model\.choose\(strip: i[\s\S]*model\.choose\(row: voice\.place/], ['能直接推到哪一行', 'view', /Button\("推到“\\\(target\.name\)”"\)/], ['没送到念得出', 'view', /没送到/]],
  sorting: [['每句念文字', 'view', /accessibilityLabel\(row\.lines\.joined\(\)\)/], ['每句念归哪边', 'view', /accessibilityValue\(value\(row\.side/], ['双击换边', 'view', /accessibilityAction \{ model\.toggle\(i\) \}/], ['归到这一类、归到别的', 'view', /Button\("归到 \\\(bins[\s\S]*Button\("归到 \\\(QZSortingVoice\.others/], ['分开就是交', 'view', /accessibilityAction \{ model\.pullApart\(\) \}/], ['第几次、共几次', 'view', /QZSortingVoice\.progress\(/], ['没送到念得出', 'all', /没送到，线还在/]],
  story: [['正文和每一句有名字', 'view', /accessibilityLabel\(voice\.label\)/], ['有状态', 'view', /accessibilityValue\(voice\.value\)/], ['双击就写完并交', 'view', /accessibilityAction \{ if voice\.isButton, let i = voice\.option \{ send\(model\.write/], ['没送到念得出', 'all', /没送到/]],
};
// 减弱动态「一步不少」：进场、示范、等回执、错、对和收尾，每一步都要看得到 reduced 的分支。
const CALM = {
  table: [['进场直接摆好', /shown = isReduced \? 1/], ['示范是静的', /if isReduced \{\s*let isFresh/], ['等回执不闪', /board\.isReduced \? 0 : sin/], ['错', /t > \(isReduced \? 0\.1 : Self\.wrongTime\)/], ['对和收尾', /t > \(isReduced \? 0\.05 : Self\.winTime\)/]],
  bamboo: [['进场直接摆好', /stage = reduced \? \.free : \.intro/], ['示范是静的', /if bench\.reduced[\s\S]{0,90}guide\(/], ['等回执不闪', /reduced \? 0\.5 : 0\.5 - 0\.5 \* cos/], ['错', /t > \(reduced \? 0\.1 : 0\.62\)/], ['对和收尾', /let end = reduced \? 0\.02/]],
  dot: [['进场直接摆好', /: reduced \? \.play : \.enter/], ['示范是静的', /if isReduced, ring\.stage == \.play/], ['等回执不抖', /reduced \? 0\.6 : o \*/], ['错', /t > \(reduced \? 0\.6 : 1\.2\)/], ['对和收尾', /t > \(reduced \? 0\.05 : 1\.4\)/]],
  image: [['进场直接摆好', /if reduced \{ shown = 1 \}/], ['示范是静的', /if reduced \{ if stroke\.isEmpty/], ['等回执不闪', /context\.reduced \? 0\.72/], ['错', /broken = reduced \? 0\.9/], ['对和收尾', /won = reduced \? 3/]],
  spell: [['进场直接摆好', /: reduced \? \.play : \.show/], ['示范是静的', /if reduced, isUntouched \{ guide/], ['等回执不闪', /if reduced \{ return isUnsent \? 0\.35 : 0\.8 \}/], ['错', /if reduced \{ return 1 \}/], ['对和收尾', /t > \(reduced \? 0\.05 : 2\.1\)/]],
  order: [['示范是静的', /if context\.reduced, model\.board\.stage == \.play[\s\S]{0,60}guide/], ['等回执不闪', /context\.reduced \? 1 : isUnsent \? 0\.25/], ['进场直接摆好', /: reduced \? \.play : \.enter/], ['错：缝直接裂开', /at\.map \{ reduced \? 1/], ['对和收尾', /fused = reduced \? 1/], ['工具直接到位', /toolY = context\.reduced \|\| \(board\.isDragging && held == nil\) \? goal : toolY/]],
  match: [['进场直接摆好', /alpha = reduced \? 1/], ['示范是静的', /hintStrip: Int\? \{\s*guard board\.reduced/], ['等回执不抖', /reduced \? 0 : sin\(time \* 43\)/], ['错', /if !reduced \{/], ['对和收尾', /t > \(reduced \? 0\.1 :/]],
  sorting: [['进场直接摆好', /intro = reduced \? 1/], ['示范是静的', /if context\.reduced \{ guide \}/], ['等回执不绷', /board\.isWaiting && !isUnsent && !context\.reduced/], ['错', /wait > \(reduced \? 0\.1 : 0\.5\)/], ['对和收尾', /finish \+ dt \/ \(reduced \? 0\.1 : 1\.35\)/]],
  story: [['进场直接摆好', /if reduced \{ for k in runs\.indices/], ['示范是静的', /let sample = reduced && board\.stage == \.write/], ['等回执不闪', /pending != nil && !isUnsent && !reduced/], ['旁白一步写完', /go = reduced \? r\.length/], ['翻段、收尾', /stageTime \* \(reduced \? 6 : 1\)/]],
};
const sources = {}; for (const k in V) sources[k] = { view: read(path.join(Q, V[k][1])), all: [...V[k][2].flatMap(d => files(path.join(Q, d))), ...V[k][3].flatMap(d => files(path.join(S, d)))].filter(f => !/Previews/.test(f)).map(read).join('\n') };
const missing = (list, s) => list.filter(([, where, re]) => !re.test(code(where === 'view' ? s.view || '' : s.all)));
for (const k in VOICE) { if (!sources[k].view) { line('未到', `旁白 ${V[k][0]}`, `没有 Questions/${V[k][1]}`); continue; } const m = missing(VOICE[k], sources[k]); line(m.length ? '不过' : '过', `旁白 ${V[k][0]} ${VOICE[k].length} 条`, m.length ? '缺：' + m.map(x => x[0]).join('、') : ''); }
for (const k in CALM) { const m = CALM[k].filter(([, re]) => !re.test(code(sources[k].all))); if (!sources[k].view) line('未到', `减弱动态 ${V[k][0]}（只有逻辑，${CALM[k].length - m.length}/${CALM[k].length} 条）`); else line(m.length ? '不过' : '过', `减弱动态 ${V[k][0]} ${CALM[k].length} 步`, m.length ? '缺：' + m.map(x => x[0]).join('、') : ''); }

// ---- 外壳：交、等、对、错、没送到、提示、冷却都由它念；题的画面不该再念一遍
{ const core = path.join(S, 'Shell/ShellCore.swift'), s = read(core) || '', want = ['交上去了', '再交一次', '没送到。点一下再交一次', '这次没有交上，可以再交', '不对。', '这一步对了。', '对了。', '还要等'], m = want.filter(t => !s.includes(t)); line(m.length ? '不过' : '过', '外壳把交、对、错、没送到、冷却都念出来', m.join('、')); }
const twice = [['order', 'Order/QZOrderModel.swift', ['QZOrderVoice.unsent', 'QZOrderVoice.sending', 'QZOrderVoice.wrong', 'QZOrderVoice.right']], ['sorting', 'Sorting/QZSortingModel.swift', ['QZSortingVoice.unsent', 'QZSortingVoice.waiting', 'QZSortingVoice.wrong', 'QZSortingVoice.right']]];
for (const [k, f, what] of twice) { const file = path.join(Q, f), hit = what.filter(w => (read(file) || '').includes(`say(${w}`)); line(hit.length ? '不过' : '过', `${V[k][0]} 不和外壳抢着念`, hit.map(w => loc(file, `say(${w}`)).join('，') + (hit.length ? ' · 同一件事外壳已经念了，后念的会打断先念的，服务器的回应也跟着断；状态交给外壳念，这里只留外壳不知道的（第几条接不上、拽住哪句），等外壳念完再说' : '')); }

// ---- 看得见的重复
{ const f = path.join(Q, 'Shell/QZQuestionScreen.swift'), s = code(read(f) || ''), fb = s.slice(s.indexOf('private var feedback'), s.indexOf('private var hintButton'));
  // Native editor and the original stage draw different parts of the page. Check the active path.
  if (s.includes('QZEditor(')) {
    const editor = code(read(path.join(Q, 'Shell/QZEditor.swift')) || '');
    const single = (text, pattern) => (text.match(pattern) || []).length === 1;
    const unique = (stage, board) => ({
      '题面只画一次': single(stage, /Text\(verbatim: q\.title\)/g) && !/q\.title\b|question\.title\b/.test(board),
      '答错回应只写一处': single(stage, /Text\(verbatim: feedback\)/g) && stage.includes('return shell.message?.text')
        && !/\.reply\b|\.message\b|\.feedback\b|Announcement\(/.test(board),
      '外壳只挂载一套编辑器': single(stage, /QZEditor\(/g) && !/QZChoice(?:Bamboo|Dot)View\(/.test(stage + board)
        && board.includes('struct QZEditor: View') && board.includes('case let .choice(items)'),
      '只有底部确认可以提交': single(stage, /model\.confirm\(\)/g) && single(stage, /play\.question\.confirm/g)
        && !/\.submit\(|\.confirm\(|\.resend\(|DragGesture\(/.test(board) && !stage.includes('DragGesture('),
      '减弱动态时关闭过渡动画': stage.includes('systemReduced || reducedMotion == true ? nil')
        && stage.includes('reduced ? nil : .easeOut') && !/\.animation\(|withAnimation\(/.test(board),
      '操作有旁白和选中状态': board.includes('.accessibilityLabel("上移 ') && board.includes('.accessibilityLabel("下移 ')
        && board.includes('.accessibilityValue(value.isEmpty') && board.includes('.isSelected') && board.includes('marker(item.id)'),
    });
    const tests = unique(s, editor);
    for (const [name, ok] of Object.entries(tests)) line(ok ? '过' : '不过', '原生题页 ' + name);
    const broken = unique(s + s, editor + ' q.title shell.message model.confirm() withAnimation()');
    const noLabels = unique(s, editor.replaceAll('accessibilityLabel', 'missing'));
    const caught = Object.keys(tests).every(k => !broken[k] || !noLabels[k]);
    line(caught ? '过' : '不过', '原生题页能检出重复显示、误提交、动画和旁白反例');
  } else {
  const shell = f => code(read(path.join(S, 'Shell', f)) || ''), mute = /case \.choice where message\?\.tone == \.wrong && !session\.question\.isMulti: ""/.test(shell('ShellCore.swift')) && /shell\.feedback\(model\.now\)/.test(fb);
  line(mute ? '过' : '不过', '竹简答错的回应只写一处', mute ? '' : `${loc(f, 'private var feedback')} · 坏掉的那句里已经写了（${loc(path.join(Q, V.bamboo[1]), 'Text(slat.reply)')}），外壳又在题面底下写一遍；网页那里是空的（kinds/choice/kind.js:135 的 x.wrong(' ', 1.1)）`);
  const own = /if !isCovered \{ title \}/.test(s) && /isCovered\([^)]*\) -> Bool \{ question\.body\.kind == \.choice && question\.table == nil && look\.choiceStyle == \.dot \}/.test(shell('ShellCover.swift')); line(own ? '过' : '不过', '句号那版外壳不再画题面', own ? '' : loc(f, 'private var title: some View')); }
}
{ const f = path.join(S, 'Image/ImageBoard.swift'), s = code(read(f) || ''), gone = /if t > 1\.6 \{ stopDemo\(\) \}/.test(s) && /idle > 5, !fading, !reduced/.test(s); line(gone ? '不过' : '过', '选图减弱动态时示范一直看得到', gone ? `${loc(f, 'if t > 1.6 { stopDemo() }')} · 大半圈摆 1.6 秒就没了，以后也不再出来（${loc(f, 'idle > 5')}）；别的题是一直摆到动手。网页也是 1.6 秒，但任务书要静态示范、五秒再示范：reduced 时别停，手一碰再收` : ''); }

// ---- 点按层挡不挡旁白：看不见的手势层要对旁白藏起来
for (const k of ['image', 'spell', 'match', 'dot', 'table']) { const s = sources[k].view; if (s) { const i = s.indexOf('DragGesture('), t = s.slice(i, i + 1500); line(/accessibilityHidden\(true\)/.test(t) ? '过' : '不过', `${V[k][0]} 的手势层对旁白藏着`); } }

// ---- 查得出坏样本吗：把动作、状态、reduced 从源码里抹掉，每种题都要报缺
{ const dull = []; for (const k in VOICE) if (sources[k].view) { const cut = { view: sources[k].view.replace(/accessibility(Action|Actions|Value|Label)/g, 'gone').replace(/Button\(/g, 'gone('), all: sources[k].all }; if (missing(VOICE[k], cut).length < 3) dull.push(V[k][0]); if (CALM[k].every(([, re]) => re.test(code(sources[k].all).replace(/[rR]educed/g, 'gone')))) dull.push(V[k][0] + ' 减弱动态'); } line(dull.length ? '不过' : '过', '抹掉以后都查得出来', dull.join('、')); }
console.log(`\n旁白和减弱动态：过 ${tally.过}，不过 ${tally.不过}，未到 ${tally.未到}`); process.exitCode = tally.不过 ? 1 : 0;
