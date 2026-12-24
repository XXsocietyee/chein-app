#!/usr/bin/env python3
"""TicketViews.swift 改前改后逐行查：按下「开始游戏」之前（launching == false、lifts == false）取值是否和原来相同。
用法：lines.py                      比 origin/dice/app-test 和 origin/dice/app-wire
      lines.py <改前> <改后>        各给一个 .swift 文件，或一个 git 分支名
退出 0：改动都在白名单里，且按下之前一样。1：多出别的改动，或取值变了。2：读不到文件、用法不对。"""
import difflib
import re
import subprocess
import sys
from pathlib import Path

# 白名单。一条是一处改动：上一行没动过的原文、删掉的行、加上的行，都要一字不差（只不看行首缩进）。
# kind: same  把 launching、lifts 都换成 false 以后，新旧两行要逐字相同，由脚本现算
#       state 只是声明，初值 false
#       quiet 按下之前就会跑或会在，但不画东西（理由写在 why，靠人看，脚本证不了）
#       press 只在按下以后才走到，所在函数由 where 指明，脚本查守门的那一句还在前面
WHITELIST = [
    dict(where="L13TicketWalletView", kind="state", why="新的开关，初值 false",
         after="@State private var launching = false", old=[],
         new=["/// 票飞起、底色铺满全屏。有进场的那几局不要：票留在原处，进场从这一屏接着演。",
              "@State private var lifts = false"]),
    dict(where="body", kind="quiet", why="票停住时去问这一局有没有进场；答复丢掉（_ =），不写任何界面状态",
         after=".task(id: launching) { await finishLaunch() }", old=[],
         new=[".task(id: current?.id) { if let current, !current.completed { _ = await CheinGameLaunch.shared.ask(current.play) } }"]),
    dict(where="burst", kind="same", why="底色圆点：缩放 0.01、透明 0",
         after=".frame(width: 32, height: 32)",
         old=[".scaleEffect(launching ? 60 : 0.01)", ".opacity(launching ? 1 : 0)"],
         new=[".scaleEffect(lifts ? 60 : 0.01)", ".opacity(lifts ? 1 : 0)"]),
    dict(where="burst", kind="same", why="盯的值一直是 false，不起动画",
         after="// `.ticketing-b-burst`: grows only after the white fill has swept the button (.45 s delay).",
         old=[".animation(launching ? CheinMotion.push.speed(0.65).delay(0.45) : CheinMotion.push, value: launching)"],
         new=[".animation(lifts ? CheinMotion.push.speed(0.65).delay(0.45) : CheinMotion.push, value: lifts)"]),
    dict(where="deck", kind="same", why="票：缩放 1、不挪、不透明",
         after=".frame(height: typeSize.isAccessibilitySize ? nil : cardH)",
         old=[".scaleEffect(launching ? 1.18 : 1)", ".offset(y: launching ? -20 : 0)", ".opacity(launching ? 0 : 1)"],
         new=[".scaleEffect(lifts ? 1.18 : 1)", ".offset(y: lifts ? -20 : 0)", ".opacity(lifts ? 0 : 1)"]),
    dict(where="deck", kind="same", why="盯的值一直是 false，不起动画",
         after="// `.ticketing-b-wl.go .ticketing-b-deck`: lifts away .3 s into the launch.",
         old=[".animation(launching ? CheinMotion.push.delay(0.3) : CheinMotion.push, value: launching)"],
         new=[".animation(lifts ? CheinMotion.push.delay(0.3) : CheinMotion.push, value: lifts)"]),
    dict(where="deckCard", kind="quiet", why="垫一块透明的空 UIView，只记票在哪；background 不改大小。只在 iOS 有，Mac 的图照不到它",
         after=".frame(width: size.width, height: typeSize.isAccessibilitySize ? nil : size.height)", old=[],
         new=["#if canImport(UIKit)", ".background { CheinGameLaunchCard(isCurrent: isCurrent) }", "#endif"]),
    dict(where="start", kind="press", why="按下时才定要不要飞；没开掷骰是 true，和 launching 同一下变",
         after="guard !launching else { return }", old=[],
         new=["lifts = CheinGameLaunch.shared.known(current.play) == false"]),
    dict(where="finishLaunch", kind="press", why="按下以后：没开掷骰时 lifts 已是 true，中间这段跳过；还不知道时先等答复再飞",
         after="guard launching else { return }", old=[],
         new=["#if canImport(UIKit)", "if !lifts, let current {", "let launch = CheinGameLaunch.shared",
              "if await launch.enters(current.play), launching, launch.hold(for: current.play) {",
              "launch.quietly { session.openPlay(current); launching = false }", "return", "}",
              "guard !Task.isCancelled, launching else { return }", "}", "#endif", "lifts = true"]),
    dict(where="finishLaunch", kind="press", why="换页以后两个开关一起收回",
         after="if let current { session.openPlay(current) }",
         old=["launching = false"], new=["launching = false; lifts = false"]),
]
# 改后这两个开关只许在这几个地方赋值（声明不算）。多一处，「按下之前是 false」就不成立。
SETTERS = {"start", "finishLaunch"}
# 按下以后才走到的函数，和守门的那一句
GUARDS = {"start": "guard !launching else { return }", "finishLaunch": "guard launching else { return }"}

FILE = "CheinUI/Sources/L13Orders/TicketViews.swift"


def load(ref):
    if Path(ref).is_file():
        return Path(ref).read_text(encoding="utf-8").splitlines()
    here = Path(__file__).resolve().parent
    got = subprocess.run(["git", "-C", str(here), "show", f"{ref}:{FILE}"], capture_output=True, text=True, encoding="utf-8")
    if got.returncode:
        sys.exit(print(f"读不到 {ref}：{got.stderr.strip()}") or 2)
    return got.stdout.splitlines()


def owner(lines, i):
    """第 i 行在哪个函数、哪个算出来的属性里；都不在就是所在的类型。"""
    for line in reversed(lines[: i + 1]):
        found = re.match(r"    (?:@\w+ )?(?:private )?(?:func (\w+)|var (\w+)\b[^=]*\{$)", line) or re.match(r"(?:private )?struct (\w+)", line)
        if found:
            return next(name for name in found.groups() if name)
    return "?"


def settle(line):
    """把 launching、lifts 当 false 算掉：条件取冒号后面那一支，剩下的名字换成 false。"""
    while True:
        found = re.search(r"\b(?:launching|lifts) \? ", line)
        if not found:
            return re.sub(r"\b(?:launching|lifts)\b", "false", line)
        depth, colon, i = 0, None, found.end()
        while i < len(line):
            c = line[i]
            if c in "([{":
                depth += 1
            elif c in ")]}":
                if depth == 0:
                    break
                depth -= 1
            elif depth == 0 and c == "," and colon is not None:
                break
            elif depth == 0 and colon is None and line.startswith(" : ", i):
                colon = i
            i += 1
        if colon is None:
            return line
        line = line[: found.start()] + line[colon + 3 : i] + line[i:]


def guarded(lines, i, name):
    """从函数开头到第 i 行之间，有没有守门的那一句。"""
    for line in reversed(lines[:i]):
        if line.strip() == GUARDS[name]:
            return True
        if re.match(rf"    private func {name}\(", line):
            return False
    return False


def main(args):
    if len(args) not in (0, 2):
        print(__doc__)
        return 2
    a, b = map(load, args or ["origin/dice/app-test", "origin/dice/app-wire"])
    rules, bad, seen = list(WHITELIST), 0, 0
    for tag, a0, a1, b0, b1 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag == "equal":
            continue
        old, new = [x.strip() for x in a[a0:a1]], [x.strip() for x in b[b0:b1]]
        where, anchor = owner(b, max(b0 - 1, 0)), b[b0 - 1].strip() if b0 else ""
        rule = next((r for r in rules if (r["where"], r["after"], r["old"], r["new"]) == (where, anchor, old, new)), None)
        seen += 1
        if rule is None:
            verdict, why = "不过", "不在白名单里"
        else:
            rules.remove(rule)
            verdict, why = "过", rule["why"]
            if rule["kind"] == "same" and [settle(x) for x in old] != [settle(x) for x in new]:
                verdict, why = "不过", "把两个开关当 false 算出来不一样"
            if rule["kind"] == "press" and not guarded(b, b0, where):
                verdict, why = "不过", f"{where} 里守门的那一句不在前面了"
        bad += verdict == "不过"
        say = {"same": "按下前相同（算过）", "state": "按下前相同（只是声明）", "quiet": "按下前不画东西（人看的）", "press": "按下前走不到（守门句在）"}
        print(f"\n{verdict}  {where}  {say[rule['kind']] if rule and verdict == '过' else '没证明'}：{why}")
        for n, x in enumerate(old, a0 + 1):
            print(f"  - {n}: {x}")
        for n, x in enumerate(new, b0 + 1):
            print(f"  + {n}: {x}")
        if rule and rule["kind"] == "same":
            print("  = " + "  ".join(settle(x) for x in new))

    print()
    # 光看改动行不够：两个开关别处也不能动
    for i, line in enumerate(b):
        code = line.split("//")[0]
        if not re.search(r"\b_?(?:launching|lifts)\s*=(?!=)|\b(?:launching|lifts)\.toggle|\$(?:launching|lifts)\b", code):
            continue
        if re.search(r"@State private var (?:launching|lifts) = false$", code.rstrip()):
            continue
        name = owner(b, i)
        if name not in SETTERS or not guarded(b, i, name):
            bad += 1
            print(f"不过  {i + 1}: 按下之前也可能改开关（在 {name} 里）：{line.strip()}")
    for rule in rules:
        print(f"注意  白名单里这处没出现：{rule['where']}，{(rule['new'] or rule['old'])[0]}")
    print(f"合计 {seen} 处改动，{bad} 条不过。" + ("" if bad else "按下之前取值和原来相同，没有白名单以外的改动。"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
