#!/usr/bin/env python3
"""r17 L34 teammate signal strings. Mirrors the mini-program copy in pages/playkit/utils/team-signal.js.
Inserts missing keys as text so the rest of the catalog keeps its formatting. Idempotent."""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# key: (en, zh-Hans)
S = {
    'teamSignal.title': ('Teammates', '队友'),
    'teamSignal.open': ('Reach a teammate', '找队友'),
    'teamSignal.teammate': ('teammate', '队友'),
    'teamSignal.done': ('Done', '完成'),
    'teamSignal.sent': ('Sent', '已发送'),
    'teamSignal.failed': ("That didn't go through. Try again.", '没有成功，请重试'),
    'teamSignal.phrases': ('Send to team chat', '发到本队群聊'),
    'teamSignal.act.help %@': ('Ask %@ for help', '向%@求助'),
    'teamSignal.act.hint %@': ('Ask %@ for a hint', '请%@提示'),
    'teamSignal.act.ready %@': ("Tell %@ you're ready", '告诉%@准备好了'),
    'teamSignal.act.thanks %@': ('Send %@ a thanks star', '送%@感谢星'),
    'teamSignal.in.help %@': ('%@ asks you for help', '%@ 向你求助'),
    'teamSignal.in.hint %@': ('%@ asks you for a hint', '%@ 请你提示'),
    'teamSignal.in.ready %@': ('%@ is ready', '%@ 准备好了'),
    'teamSignal.in.thanks %@': ('%@ sent you a thanks star', '%@ 送你感谢星'),
    'teamSignal.out.help %@': ('You asked %@ for help', '你向 %@ 求助'),
    'teamSignal.out.hint %@': ('You asked %@ for a hint', '你请 %@ 提示'),
    'teamSignal.out.ready %@': ("You told %@ you're ready", '你告诉 %@ 准备好了'),
    'teamSignal.out.thanks %@': ('You sent %@ a thanks star', '你送 %@ 感谢星'),
    'teamSignal.mute %@': ('Stop signals from %@', '不再接收%@的互动'),
    'teamSignal.unmute %@': ('Allow signals from %@', '恢复接收%@的互动'),
    'teamSignal.report': ('Report', '举报'),
    'teamSignal.reported': ('Reported', '已举报'),
    'teamSignal.report.harassment %@': ('Report %@: harassment', '举报%@骚扰'),
    'teamSignal.report.spam %@': ('Report %@: spam', '举报%@刷屏'),
    'teamSignal.report.inappropriate %@': ('Report %@: inappropriate', '举报%@内容不当'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    known = json.loads(text)['strings']
    rows = {k: {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
            for k, (en, zh) in S.items() if k not in known}
    if rows:
        head, tail = text.rsplit('\n  },\n  "version"', 1)
        block = json.dumps(rows, ensure_ascii=False, indent=2)[2:-2].replace('\n', '\n  ')
        text = head + ',\n  ' + block + '\n  },\n  "version"' + tail
        assert all(k in json.loads(text)['strings'] for k in S)
        path.write_text(text, encoding='utf-8')
    print(f'{len(rows)} of {len(S)} r17 L34 team signal strings added')


if __name__ == '__main__':
    main()
