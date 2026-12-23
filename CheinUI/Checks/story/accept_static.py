#!/usr/bin/env python3
"""故事页组的静态检查。只扫本组的界面（Story/、Card/）和规则（StoryRunLogic/Sources/SRStory/），只读，不改任何文件。

规矩：
- 有违反 → 没过；没有违反但还没有可查的代码 → 未验（绝不算过）；查过且没有违反 → 过。
- 每条检查都带故意写错的小样例（accept_samples.py）；样例没被抓住，这一条直接判没过。
- 确有理由的一行可以在行尾写「// 验收放行 S05：理由」，只放行这一行、这一条，且每次都会打印出来给人看。
用法：accept_static.py [--root 仓库根] [--base 比较的分支]，退出码 0 没有「没过」，1 有。
"""
import argparse, os, re, subprocess, sys

LOGIC = 'StoryRunLogic/Sources/SRStory/'
SHARED = (LOGIC + 'StoryContracts.swift', 'Story/StorySkin.swift')          # 组长的共用文件：照扫，但不算「组件代码到了」
PARTS = ('Story/Page', 'Story/Bar', 'Story/Text', 'Story/Echo', 'Story/Ending', 'Story/Cue', 'Story/Front', 'Story/Stop', 'Story/Photo', 'Story/Tools', 'Card')
SRC = 'CheinUI/Sources/L22StoryRun/'
ALLOWED = (SRC + 'Story/', SRC + 'Card/', SRC + LOGIC, SRC + 'StoryRunLogic/Tests/SRStoryTests/', 'CheinUI/Checks/story/')              # 本组能动的全部地方
PETS = ('阿蓬', '豆芽', '咕嘟', '麻薯', '绵绵')

# ---------- 读 Swift ----------
def strip(text, keep_strings):
    """去掉注释（和字符串内容），长度与换行不变，行号对得上。插值 \\( ) 里的代码保留。"""
    out, i, n = list(text), 0, len(text)
    def blank(a, b):
        for k in range(a, min(b, n)):
            if out[k] != '\n': out[k] = ' '
    def string(i):
        h = 0
        while text[i] == '#': h += 1; i += 1
        q = '"""' if text.startswith('"""', i) else '"'
        i += len(q); end, esc = q + '#' * h, '\\' + '#' * h
        while i < n:
            if text.startswith(end, i): return i + len(end)
            if q == '"' and text[i] == '\n': return i
            if text.startswith(esc, i):
                j = i + len(esc)
                if j < n and text[j] == '(':
                    if not keep_strings: blank(i, j)
                    i = code(j + 1, True); continue
                if not keep_strings: blank(i, j + 1)
                i = j + 1; continue
            if not keep_strings: blank(i, i + 1)
            i += 1
        return n
    def code(i, inner=False):
        depth = 1
        while i < n:
            if text.startswith('//', i):
                j = text.find('\n', i); j = n if j < 0 else j; blank(i, j); i = j
            elif text.startswith('/*', i):
                d, j = 1, i + 2
                while j < n and d:
                    if text.startswith('/*', j): d += 1; j += 2
                    elif text.startswith('*/', j): d -= 1; j += 2
                    else: j += 1
                blank(i, j); i = j
            elif text[i] == '"' or re.match(r'#+"', text[i:i + 4]): i = string(i)
            else:
                if inner:
                    if text[i] == '(': depth += 1
                    elif text[i] == ')':
                        depth -= 1
                        if not depth: return i + 1
                i += 1
        return n
    code(0); return ''.join(out)

def close(s, i):
    """s[i] 是开括号，返回配对的右括号之后的位置。"""
    pair, st = {'(': ')', '{': '}', '[': ']'}, []
    while i < len(s):
        if s[i] in pair: st.append(pair[s[i]])
        elif s[i] in ')}]':
            if not st or st.pop() != s[i]: return i + 1
            if not st: return i + 1
        i += 1
    return len(s)

class File:
    def __init__(self, rel, raw):
        self.rel, self.raw = rel, raw
        self.text = strip(raw, True)       # 去注释
        self.code = strip(raw, False)      # 去注释和字符串内容
        self.lines = raw.split('\n')
        self.logic = rel.startswith(LOGIC)
        self.sample = bool(re.search(r'(Preview|Sample)\w*\.swift$', rel))
        self.previews = [(m.start(), close(self.code, self.code.index('{', m.end()))) for m in re.finditer(r'#Preview\b', self.code) if '{' in self.code[m.end():]]
        self.previews += [(m.start(), m.end()) for m in re.finditer(r'(?ms)^#if DEBUG\b.*?^#endif', self.code)]
    def line(self, pos): return self.raw.count('\n', 0, pos) + 1
    def preview(self, pos): return self.sample or any(a <= pos < b for a, b in self.previews)

class Tree:
    def __init__(self, files, design='', changed=None):
        self.files = [File(k, v) for k, v in sorted(files.items())]
        self.design, self.changed = design, changed
        self.waived = []
    def own(self): return [f for f in self.files if f.rel not in SHARED]
    def ui(self): return [f for f in self.files if not f.logic]

class Skip(Exception):
    """没有可查的东西：未验。"""

def hits(t, cid, files, pattern, why, use='code', skip_preview=False, ok=None):
    out = []
    for f in files:
        for m in re.finditer(pattern, getattr(f, use)):
            if skip_preview and f.preview(m.start()) or ok and ok(f, m): continue
            add(t, cid, out, f, m.start(), why)
    return out

def add(t, cid, out, f, pos, why):
    n = f.line(pos); w = re.search(r'//\s*验收放行\s*' + cid + r'\s*[：:]\s*(\S.*)', f.lines[n - 1])
    item = f'{f.rel}:{n} {why}'
    if w: t.waived.append((cid, f'{f.rel}:{n} {w.group(1).strip()}'))
    elif item not in out: out.append(item)

def need_ui(t):
    if not [f for f in t.own() if not f.logic]: raise Skip('还没有组件界面代码')

# ---------- 逐条 ----------
def s01(t):
    fs = [f for f in t.files if f.logic]
    bad = hits(t, 'S01', fs, r'(?m)^[ \t]*(?:@\w+(?:\([^)]*\))?[ \t]+)*(?:(?:public|internal|private|package)[ \t]+)?import[ \t]+(?!(?:Foundation|SRCore|SRSkins|CoreGraphics)[ \t]*$)[^\n]+', '规则层只能 import Foundation、CoreGraphics、SRCore、SRSkins')
    if not bad and not [f for f in fs if f.rel not in SHARED]: raise Skip('还没有组件的规则文件')
    return bad, f'扫了 {len(fs)} 个规则文件'

def s02(t):
    allow = 'SwiftUI|UIKit|Foundation|CoreText|CoreGraphics|CoreMotion|Observation|Combine|Accessibility|ImageIO|UniformTypeIdentifiers|QuartzCore|CoreTransferable|CheinDesign|CheinRoute|CheinAssets|SRCore|SRSkins|SRStory|SRSamples'
    bad = hits(t, 'S02', t.files, r'(?m)^[ \t]*(?:@\w+[ \t]+)*(?:public[ \t]+)?import[ \t]+(?:(?:struct|class|enum|func)[ \t]+)?(?!(?:' + allow + r')\b)\w+', '不在允许名单里的模块')
    if not bad: need_ui(t)
    return bad, '只依赖系统库、CheinDesign、CheinRoute、CheinAssets'

def s03(t):
    N = r'(?:8[0-9]|9[0-9]|10[0-9]|11[0-9]|120)(?:\.0)?(?![\d.])'
    p = [(r'(?i)menuButton(?:Rect|Bounding)|getMenuButton', '取微信胶囊的位置'),
         (r'(?i)\bcapsule\w*(?:width|gap|inset|right|space|reserve|padding|margin)\b|\b\w*(?:avoid|reserve|for|clear)capsule\w*', '给胶囊留空的命名'),
         (r'\.padding\(\s*\.trailing\s*,\s*' + N, '右侧固定留白 80～120'),
         (r'\btrailing\s*:\s*' + N, '右侧固定留白 80～120'),
         (r'(?i)\b(?:trailing|right)\w*\s*(?::\s*\w+\s*)?=\s*' + N, '右侧固定留白 80～120'),
         (r'(?:Spacer\([^)]*\)|Color\.clear)\s*\.frame\(\s*(?:min)?[wW]idth:\s*' + N, '用空块占出 80～120 的宽度')]
    bad = [x for a, w in p for x in hits(t, 'S03', t.files, a, w)]
    if not bad: need_ui(t)
    return bad, '没有胶囊宽度、没有右侧 80～120 的固定留白'

COLORS = 'red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown|white|gray|black|primary|secondary'
def s04(t):
    fs = [f for f in t.files if f.rel not in SHARED]    # StorySkin 是颜色的来源，本身要写颜色
    p = [(r'\bColor\(\s*(?:\.\w+\s*,\s*)?(?:red|white|hue|hex|uiColor|cgColor)\s*:|\bColor\(\s*(?:0x|#colorLiteral|\.(?:sRGB|displayP3))', '自己拼颜色'),
         (r'\bColor\.(?:' + COLORS + r')\b', '写死系统颜色'),
         (r'\.(?:foregroundStyle|foregroundColor|fill|stroke|strokeBorder|background|tint|shadow|border|colorMultiply|overlay|glassEffect)\(\s*(?:color:\s*)?\.(?:' + COLORS + r')\b', '写死系统颜色'),
         (r'\bUIColor\s*[.(]|\bCGColor\(|#colorLiteral', '自己拼颜色'), (r'\bcolors:\s*\[[^\]]*\.(?:' + COLORS + r')\b', '渐变里写死颜色')]
    plain = lambda f, m: bool(re.search(r'\.shadow\(\s*(?:color:\s*)?$|\.shadow\($', f.code[:m.start()])) or '.shadow(' in m.group(0) and '.black' in m.group(0) or bool(re.search(r'\.mask\([^\n]*$', f.code[:m.start()])) or f.code.rfind('.mask {', 0, m.start()) > f.code.rfind('\n    }', 0, m.start())
    bad = [x for a, w in p for x in hits(t, 'S04', fs, a, w, skip_preview=True, ok=plain)]
    bad += [x for x in hits(t, 'S04', fs, r'"#?(?:0x)?[0-9A-Fa-f]{6}(?:[0-9A-Fa-f]{2})?"', '写死十六进制颜色', use='text') if x not in bad]
    if not bad: need_ui(t)
    return bad, '颜色都从 storySkin 取'

def s05(t):
    bad = hits(t, 'S05', t.files, '示例文字', '「示例文字」进了产品', use='raw')
    if not bad and not t.own(): raise Skip('还没有组件代码')
    return bad, f'扫了 {len(t.files)} 个文件（含注释）'

def s06(t):
    p = [(r'(?i)\b(?:https?|wss?|ftp)://[^\s"\\)]+', '网址'), (r'(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?![\d.])', 'IP 地址'),
         (r'(?i)"(?:[a-z0-9-]+\.)+(?:com|cn|net|org|io|app|dev|xyz|top)(?:[:/][^"]*)?"', '域名'), (r'(?<!\d)1[3-9]\d[ -]?\d{4}[ -]?\d{4}(?!\d)', '手机号形状'),
         (r'\b(?:sk|pk|rk)[-_](?:live|test|ant|proj)?[-_]?[A-Za-z0-9_-]{16,}|\bAKIA[0-9A-Z]{16}\b|\bgh[pousr]_[A-Za-z0-9]{20,}|\bAIza[\w-]{30,}|\beyJ[\w-]{10,}\.[\w-]{10,}|-----BEGIN [A-Z ]*PRIVATE KEY', '密钥形状'),
         (r'(?i)\b(?:api_?key|secret|password|passwd|access_?token)\w*\s*(?::\s*String\s*)?[=:]\s*"[^"]{6,}"', '密钥形状'),
         (r'"[A-Za-z0-9+/_=-]{32,}"', '长串随机字符'), (r'[\w.+-]+@[\w-]+\.[A-Za-z]{2,}', '邮箱')]
    bad = [x for a, w in p for x in hits(t, 'S06', t.files, a, w, use='raw', skip_preview=w == '网址', ok=lambda f, m: re.fullmatch(r'"[01]+"', m.group(0)))]
    if not bad and not t.own(): raise Skip('还没有组件代码')
    return bad, f'扫了 {len(t.files)} 个文件（含注释）'

def s07(t):
    p = [(r'\.random(?:Element)?\s*\(|\barc4random\w*|\bdrand48\b|\bSystemRandomNumberGenerator\b|\bGK\w*Random\w*|\bRandomNumberGenerator\b|\.shuffled?\s*\(', '界面里用了随机数'),
         (r'\b1\s*\.\.\.\s*20\b|\b1\s*\.\.<\s*21\b|%\s*20\s*\+\s*1\b', '自己算 20 面'),
         (r'(?i)\b\w*(?:shown|total|rolled|points?)\b\s*(?:\+\s*[\w.]+\s*)?>=?\s*[\w.]*need\b|\b[\w.]*need\s*<=?\s*[\w.]*(?:shown|total|rolled)\b', '自己判输赢'),
         (r'\bperfect\s*[:=]\s*[^=\n,)]*(?:>=|<=|\bshown\b|\bneed\b)', '自己定结局')]
    bad = [x for a, w in p for x in hits(t, 'S07', t.files, a, w)]
    if not bad and not t.own(): raise Skip('还没有组件代码')
    return bad, '没有随机数、没有自己比门槛'

def s08(t):
    bad = hits(t, 'S08', t.files, r'\bURLSession\w*|\bURLRequest\b|\bNW(?:Connection|PathMonitor)\b|\bCFNetwork\b|\bWKWebView\b|\b(?:Data|String)\(\s*contentsOf\s*:', '直接发请求')
    if not bad and not t.own(): raise Skip('还没有组件代码')
    n = len(hits(Tree({}), 'S08', t.files, r'\bAsyncImage\b', ''))
    return bad, '没有直接发请求' + (f'；AsyncImage {n} 处，由系统取图，请人看一眼' if n else '')

ANIM = r'\bwithAnimation\b|\.animation\s*\(|\bTimelineView\b|\.(?:phaseAnimator|keyframeAnimator|symbolEffect|contentTransition|scrollTransition|transition|repeatForever)\b|\bCADisplayLink\b|\b(?:Phase|Keyframe)Animator\b'
def s09(t):
    seen, bad = 0, []
    for f in t.ui():
        m = re.search(ANIM, f.code)
        if not m: continue
        seen += 1; e = re.search(r'@Environment\(\s*\\\.accessibilityReduceMotion\s*\)\s*(?:(?:private|fileprivate|internal)\s+)?var\s+(\w+)', f.code)
        if not e: add(t, 'S09', bad, f, m.start(), '有动画，没读 accessibilityReduceMotion')
        elif len(re.findall(r'\b' + e.group(1) + r'\b', f.code)) < 2: add(t, 'S09', bad, f, e.start(), '读了减弱动态，但没有用')
    if not bad and not seen: raise Skip('还没有用到动画的文件')
    return bad, f'{seen} 个有动画的文件都读了并用了减弱动态（写法对不对看预览）'

def s10(t):
    def scaled(f, m):
        if re.match(r'\s*(?:min\()?\s*(?:layout\.|unit\b)', f.code[m.end():]): return True
        a = re.match(r'[\w.]+', f.code[m.end():].lstrip()); return bool(a and re.search(r'@ScaledMetric(?:\([^)]*\))?\s*(?:(?:private|fileprivate)\s+)?var\s+' + re.escape(a.group(0).split('.')[0]) + r'\b', f.code))
    bad = hits(t, 'S10', t.ui(), r'\.system\(\s*size\s*:', '写死字号，不跟系统字号', skip_preview=True, ok=scaled)
    bad += hits(t, 'S10', t.ui(), r'\bfixedSize\s*:', '自定义字体写死字号', skip_preview=True)
    bad += hits(t, 'S10', t.ui(), r'\bUIFont\s*(?:\.\w*[sS]ystemFont\(\s*ofSize|\(\s*name)', 'UIFont 写死字号', skip_preview=True, ok=lambda f, m: 'UIFontMetrics' in f.code)
    bad += hits(t, 'S10', t.ui(), r'\.dynamicTypeSize\s*\(', '限制了系统字号', skip_preview=True)
    if not bad:
        need_ui(t)
        if not re.search(r'\bText\(|\.font\(', ' '.join(f.code for f in t.own() if not f.logic)): raise Skip('还没有画字的界面')
    return bad, '字号都跟系统走'

def chain(code, i):
    """从一个调用开始，吃掉它的参数、闭包和后面挂的修饰符，返回结尾。"""
    n = len(code)
    while True:
        j = i
        while j < n and code[j].isspace(): j += 1
        if j < n and code[j] in '({': i = close(code, j); continue
        m = re.match(r'(?:label|content|icon|message|actions)\s*:\s*(?=\{)|\.\s*\w+', code[j:])
        if not m: return i
        i = j + m.end()

TAPS = r'(?<![.\w])(?:Button|NavigationLink|Menu|ShareLink|Toggle)\s*(?=[({])|\.(?:onTapGesture|cheinTapButton|onLongPressGesture)\b|\bTapGesture\s*\('
def taps(f): return [m for m in re.finditer(TAPS, f.code) if not f.preview(m.start())]
def big(t, seg):
    if re.search(r'\bCheinHit\.minimum\b', seg): return True
    alltext = '\n'.join(f.code for f in t.files)
    def val(e):
        if re.fullmatch(r'[\d.]+', e): return float(e)
        v = re.search(r'\blet\s+(?:[^\n]*,\s*)?' + re.escape(e.split('.')[-1]) + r'\s*(?::\s*\w+\s*)?=\s*([\d.]+)', alltext); return float(v.group(1)) if v else 0
    dim = lambda k: re.findall(r'\b(?:' + k + r')\s*:\s*(?:[^,\n]*?\?\s*)?(?:CGFloat\()?\s*([\w.]+)', seg)
    hs, ws = dim('minHeight|height'), dim('minWidth|width|maxWidth')
    return any(val(x) >= 44 for x in hs) and any(x.endswith('infinity') or val(x) >= 44 for x in ws)

def inner(f, seg):
    """点按区常写在别处：自己的按钮样式、放标签的小函数。把它们的内容也算进来，只找一层。"""
    out = seg
    for n in set(re.findall(r'\b([A-Za-z]\w+)\b', seg)):
        m = re.search(r'\bstruct\s+' + n + r'\s*:\s*ButtonStyle\b[^{]*|\b(?:var|func)\s+' + n + r'\b[^{\n=]*(?=\{)', f.code)
        if m and 'Button' not in m.group(0).split(':')[0].replace('ButtonStyle', ''): out += '\n' + f.code[m.start():close(f.code, f.code.index('{', m.end() - 1))]
    return out

def s11(t):
    seen, bad = 0, []
    for f in t.ui():
        for m in taps(f):
            seen += 1
            if m.group(0)[0] == '.' or 'TapGesture' in m.group(0):      # 修饰符：看它挂着的整段（所在的花括号）
                d, a = 0, m.start()
                while a > 0:
                    a -= 1
                    if f.code[a] in ')}]': d += 1
                    elif f.code[a] in '({[':
                        if not d: break
                        d -= 1
                seg = f.code[a + 1:chain(f.code, m.end())]
            else: seg = f.code[m.start():chain(f.code, m.end())]
            if 'role:' in seg[:120] or re.search(r'simultaneousGesture\(\s*$', f.code[:m.start()]): continue      # 系统弹窗自己管大小；叠在整段上的点一下不是按钮
            if not big(t, inner(f, seg)): add(t, 'S11', bad, f, m.start(), '看不到宽高都 ≥ 44 的点按区')
    if not bad and not seen: raise Skip('还没有可点的元素')
    return bad, f'{seen} 处可点的都写了 ≥ 44'

def design_api(src):
    """CheinDesign / CheinRoute / CheinAssets 里别的模块看得见的名字：{类型: {成员}}，以及 View 扩展上的方法。"""
    code, types, free = strip(src, False), {}, set()
    for m in re.finditer(r'\b(public\s+)?(?:(?:final|indirect)\s+)?(struct|enum|class|actor|protocol|extension|typealias)\s+([\w.]+)', code):
        pub, kind, name = bool(m.group(1)), m.group(2), m.group(3).split('.')[-1]
        if kind == 'typealias':
            if pub: types.setdefault(name, set())
            continue
        j = code.find('{', m.end())
        if j < 0: continue
        body = code[j:close(code, j)]
        ext = kind == 'extension'
        if not pub and not ext: continue
        mem = {x for x in re.findall(r'\bpublic\s+(?:(?:static|class|final|mutating|nonisolated|private\(set\)|fileprivate\(set\)|internal\(set\))\s+)*(?:let|var|func|struct|enum|class|typealias)\s+`?(\w+)', body)}
        if pub and ext or kind == 'protocol': mem |= set(re.findall(r'(?m)^\s*(?:@\w+(?:\([^)]*\))?\s*)*(?:static\s+)?(?:let|var|func)\s+`?(\w+)', body))
        if kind == 'enum':
            for c in re.findall(r'(?m)(?:^|[{;])\s*(?:indirect\s+)?case\s+([^\n;}]+)', body): mem |= set(re.findall(r'(?:^|,)\s*`?(\w+)', re.sub(r'\([^)]*\)', '', c)))
            mem |= {'allCases', 'init', 'rawValue'}
        types.setdefault(name, set()).update(mem); free |= mem if ext else set()
    return types, free

def s12(t):
    types, free = design_api(t.design); mine = set(re.findall(r'\b(?:struct|enum|class|func|protocol|typealias)\s+(Chein\w+)', ' '.join(f.code for f in t.files)))
    if not types: raise Skip('读不到 CheinDesign 源码')
    seen, bad = set(), []
    for f in t.files:
        for m in re.finditer(r'(?<![\w.])(Chein[A-Z]\w*)(?:\s*\.\s*(\w+))?', f.code):
            a, b = m.group(1), m.group(2)
            if a in ('CheinDesign', 'CheinRoute', 'CheinAssets') or a in mine: continue
            seen.add(a)
            if a not in types: add(t, 'S12', bad, f, m.start(), f'{a} 不存在或不是 public')
            elif b and b not in types[a] and b not in ('self', 'init', 'Type'): add(t, 'S12', bad, f, m.start(), f'{a}.{b} 不存在或不是 public')
        for m in re.finditer(r'\.(chein\w*)\s*[({]', f.code):
            seen.add(m.group(1))
            if m.group(1) not in free and not re.search(r'\bfunc\s+' + m.group(1) + r'\b', ' '.join(x.code for x in t.files)): add(t, 'S12', bad, f, m.start(), f'.{m.group(1)} 不存在或不是 public')
    if not bad and not seen: raise Skip('还没有用到 CheinDesign')
    return bad, f'{len(seen)} 个名字都找得到（参数对不对要等 Mac 编译）'

SIGS = {
    'StoryPageView': 'chapter:StoryChapter,snapshot:StoryRunSnapshot,onEvent:(StoryEvent)->Void',
    'StoryBarView': 'title:String,snapshot:StoryRunSnapshot,dragging:Bool,onEvent:(StoryEvent)->Void',
    'StoryTextView': 'text:String,revealed:Bool',
    'StoryImageView': 'url:URL?,alt:String,aspect:Double,revealKey:String',
    'StoryStopMark': 'stop:StoryStop', 'StorySideRow': 'side:StorySide,onOpen:()->Void',
    'StoryEndingView': 'ending:StoryEnding,said:StorySaid?,roll:DieResult?,onEvent:(StoryEvent)->Void',
    'StoryInkView': 'said:StorySaid,maxSize:Double,cut:Bool,live:Bool',
    'StoryCardView': 'title:String,ending:StoryEnding,said:StorySaid?,sideSaid:StorySaid?,rolls:[DieResult]'}
def params(s):
    out, d, cur = [], 0, ''
    for i, c in enumerate(s):
        if c in '([{<': d += 1
        elif c in ')]}' or c == '>' and s[i - 1] != '-': d -= 1
        if c == ',' and not d: out.append(cur); cur = ''
        else: cur += c
    return [x for x in out + [cur] if x.strip()]
def s13(t):
    found, bad, miss = 0, [], []
    for name, want in SIGS.items():
        w = params(want); hit = None
        for f in t.files:
            m = re.search(r'(\bpublic\s+)?(?:final\s+)?\bstruct\s+' + name + r'\b[^{]*', f.code)
            if m: hit = (f, m); break
        if not hit: miss.append(name); continue
        found += 1; f, m = hit; body = f.code[m.end():close(f.code, m.end())]
        if not m.group(1): add(t, 'S13', bad, f, m.start(), f'{name} 不是 public'); continue
        ok = False; inits = list(re.finditer(r'\bpublic\s+(?:nonisolated\s+)?init\s*\(', body))
        for i in inits:
            ps = params(body[i.end():close(body, i.end() - 1) - 1]); got, extra_ok = [], True
            for p in ps:
                head, _, default = p.partition('=') if not re.search(r'->', p.split('=')[0]) or '=' in p else (p, '', '')
                k = re.sub(r'\s+', '', re.sub(r'@\w+(?:\([^)]*\))?', '', head))
                if k in w: got.append(k)
                elif not default.strip(): extra_ok = False
            ok |= got == w and extra_ok
        if not ok: add(t, 'S13', bad, f, m.start(), f'{name} ' + ('和约定的签名不一致' if inits else '没有 public init（自动生成的别的模块用不了）'))
    if not bad and not found: raise Skip('九个约定的视图一个都还没有')
    if not bad and miss: raise Skip(f'到了 {found} 个且一致，还没有：' + '、'.join(miss))
    return bad, '九个视图签名与约定一致（多出来的参数都带默认值）'

def s14(t):
    if t.changed is None: raise Skip('没有取到 origin/dice/app-integ，先 git fetch origin dice/app-integ')
    if not t.changed: raise Skip('和基准比没有任何改动')
    return [f'{x} 不在本组目录里' for x in t.changed if not x.startswith(ALLOWED)], f'{len(t.changed)} 个改动都在允许名单里：' + '、'.join(ALLOWED)

def s15(t):
    fs = [f for f in t.files if f.rel != SHARED[0]]
    bad = hits(t, 'S15', fs, '|'.join(PETS), '写死宠物名字，用 snapshot.pet.name', use='text', skip_preview=True)
    bad += hits(t, 'S15', fs, r'"(?:[^"\n]*[^A-Za-z"\n])?(?:peng|douya|gudu|mashu|mian)(?:[^A-Za-z"\n][^"\n]*)?"', '写死宠物图名，用 snapshot.pet', use='text', skip_preview=True)
    bad += hits(t, 'S15', fs, r'\bPet\.(?:peng|douya|gudu|mashu|mian)\b|\bpet\s*:\s*\.(?:peng|douya|gudu|mashu|mian)\b', '写死某一只宠物', skip_preview=True, ok=lambda f, m: re.search(r'Pet\s*=\s*$', f.code[:m.start()]))
    if not bad and not t.own(): raise Skip('还没有组件代码')
    return bad, '没有写死宠物（默认参数 = .peng、预览除外）'

def s16(t):
    seen, bad = 0, []
    for f in t.ui():
        ts = [m for m in taps(f) if not re.search(r'simultaneousGesture\(\s*$', f.code[:m.start()])]
        if not ts or '/Bar/' in f.rel: continue
        seen += 1
        if not re.search(r'\bcued\b|\bStoryCue\w*|\bisCurrent\b', f.code): add(t, 'S16', bad, f, ts[0].start(), '有可点的元素，没有「当前该做」的状态（cued / StoryCue）')
    if not bad and not seen: raise Skip('还没有含可点元素的界面')
    return bad, f'{seen} 个含可点元素的文件都接了 cued（顶栏的返回和菜单从来不是当前要做的事，不查）'

def s17(t):
    bad = hits(t, 'S17', t.ui(), r'(?<![\w.])(?:Text|Label|Button)\(\s*(?:verbatim:\s*)?"[^"\n]*[\u4e00-\u9fff]|\.accessibility(?:Label|Hint|Value)\(\s*(?:Text\(\s*)?"[^"\n]*[\u4e00-\u9fff]', '只有中文的文案，要用 CheinCopy 中英双份', use='text', skip_preview=True)
    bad += hits(t, 'S17', t.files, r'\bCheinCopy\(\s*zh:\s*"[^"\n]*"\s*,\s*en:\s*""', '英文那份是空的', use='text')
    if not bad: need_ui(t)
    return bad, '界面里没有只写中文的文案'

def s18(t):
    bad = hits(t, 'S18', t.files, r'\bAudioServices\w*|\bAVAudio\w*|\bAVPlayer\b|\bUI\w*FeedbackGenerator\b|\bCHHaptic\w*|\.sensoryFeedback\b|\bCheinHaptic\b|\bCheinResultHaptic\b|\.cheinHaptic\b|\.cheinResultHaptic\b', '震动只发 StoryEvent.feel，不用音效')
    if not bad: need_ui(t)
    return bad, '没有音效，没有自己震'

def s19(t):
    bad, seen = [], 0
    for f in t.ui():
        for m in re.finditer(r'\bpublic\s+struct\s+(\w+)\s*(?:<[^>]*>)?\s*:\s*[^{]*\bView\b', f.code):
            seen += 1; n = m.group(1)
            if not any(re.search(r'\b' + n + r'\b', g.code[a:b]) for g in t.files for a, b in ([(0, len(g.code))] if g.sample else g.previews)): add(t, 'S19', bad, f, m.start(), f'{n} 没有 #Preview')
    if not bad and not seen: raise Skip('还没有 public 视图')
    return bad, f'{seen} 个 public 视图都有预览'

CHECKS = [('S01', '规则层不碰界面', s01), ('S02', '只依赖允许的模块', s02), ('S03', '没有给胶囊留空', s03), ('S04', '没有硬编码颜色', s04),
          ('S05', '没有「示例文字」', s05), ('S06', '没有网址、手机号、密钥、邮箱', s06), ('S07', '点数输赢不自己算', s07), ('S08', '不直接发请求', s08),
          ('S09', '动画都处理了减弱动态', s09), ('S10', '字号跟系统走', s10), ('S11', '可点的都有 44', s11), ('S12', 'CheinDesign 名字真的存在', s12),
          ('S13', 'public 视图签名和约定一致', s13), ('S14', '没有动本组目录之外的文件', s14), ('S15', '没有写死宠物', s15), ('S16', '可点的界面有「当前该做」', s16),
          ('S17', '文案中英双份', s17), ('S18', '不用音效，不自己震', s18), ('S19', '每个 public 视图有预览', s19)]

def judge(cid, fn, tree):
    try: bad, note = fn(tree)
    except Skip as e: return '未验', str(e)
    return ('没过', '；'.join(bad[:6]) + (f'；另有 {len(bad) - 6} 处' if len(bad) > 6 else '')) if bad else ('过', note)

def self_test():
    """每条检查：写错的样例都要判没过，写对的都要判过，空目录要判未验。返回 {编号: 错在哪}。"""
    from accept_samples import SAMPLES, DESIGN
    wrong, count = {}, {}
    for cid, _, fn in CHECKS:
        s = SAMPLES.get(cid); errs = []
        if not s or not s['bad']: wrong[cid] = '没有反例'; continue
        def tree(x): return Tree(x.get('files', {}), DESIGN, x.get('changed')) if 'files' in x or 'changed' in x else Tree(x, DESIGN)
        for i, x in enumerate(s['bad']):
            if judge(cid, fn, tree(x))[0] != '没过': errs.append(f'反例 {i + 1} 没抓住')
        for i, x in enumerate(s['good']):
            r = judge(cid, fn, tree(x))
            if r[0] != '过': errs.append(f'正例 {i + 1} 判成{r[0]}：{r[1]}')
        r = judge(cid, fn, Tree({}, DESIGN))
        if r[0] != '未验': errs.append('空目录没有判未验')
        if errs: wrong[cid] = '；'.join(errs)
        count[cid] = (len(s['bad']), len(s['good']))
    return wrong, count

def git(root, *a): return subprocess.run(['git', '-C', root, *a], capture_output=True, text=True)
def changes(root, base):
    b = git(root, 'merge-base', base, 'HEAD')
    if b.returncode: return None
    one = git(root, '-c', 'core.quotepath=off', 'diff', '--name-only', '--no-renames', b.stdout.strip()).stdout.splitlines()
    new = git(root, '-c', 'core.quotepath=off', 'ls-files', '--others', '--exclude-standard').stdout.splitlines()
    return sorted(set(one + new))
def read(root, *dirs):
    out = {}
    for d in dirs:
        for p, _, fs in os.walk(os.path.join(root, d)):
            for f in fs:
                if f.endswith('.swift'):
                    q = os.path.join(p, f); out[os.path.relpath(q, os.path.join(root, SRC))] = open(q, encoding='utf-8').read()
    return out

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('--root', default=os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))); ap.add_argument('--base', default='origin/dice/app-integ'); a = ap.parse_args()
    wrong, count = self_test()
    files = read(a.root, SRC + 'Story', SRC + 'Card', SRC + LOGIC)
    design = '\n'.join(read(a.root, *['CheinUI/Sources/' + m for m in ('CheinDesign', 'CheinRoute', 'CheinAssets')]).values())
    t = Tree(files, design, changes(a.root, a.base)); fail = 0
    have = [p for p in PARTS if any(k.startswith(p + '/') for k in files)]; lack = [p for p in PARTS if p not in have]
    print(f'S00 · 各目录的代码到齐 · {"未验" if lack else "过"} · ' + (('已到：' + '、'.join(have) + '；') if have else '') + ('还没有：' + '、'.join(lack) if lack else '都到了'))
    for cid, name, fn in CHECKS:
        r, why = judge(cid, fn, t)
        if cid in wrong: r, why = '没过', '检查自己坏了：' + wrong[cid]
        elif r == '过' and lack and cid not in ('S13', 'S14'): why += f'；只覆盖已到的 {len(have)} 个目录'
        fail += r == '没过'
        n = count.get(cid, (0, 0)); print(f'{cid} · {name} · {r} · {why}（反例 {n[0]} 个都抓住，正例 {n[1]} 个都放过）' if cid not in wrong else f'{cid} · {name} · {r} · {why}')
    for cid, w in sorted(set(t.waived)): print(f'　　放行 {cid} · {w}')
    return 1 if fail else 0
if __name__ == '__main__': sys.exit(main())
