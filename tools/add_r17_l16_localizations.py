#!/usr/bin/env python3
"""Adds the r17-L16 strings to Resources/Localizable.xcstrings: 城市日课 (daily city question, weekly streak,
festival calendar), the author node funnel, and the play-screen additions (遇到问题, offline banner, heads-up
safety layer, festival narration strip, progress clocks). zh copy follows the mini-program contract. Idempotent."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
S = {
    # 城市日课
    'cityLesson.title': ('City Daily', '城市日课'),
    'cityLesson.question.header %lld': ('No. %lld', '第 %lld 期'),
    'cityLesson.question.unavailable': ("Today's question isn't available", '今天的题暂时打不开'),
    'cityLesson.submit': ('Answer', '作答'),
    'cityLesson.signIn': ('Sign in to answer', '登录后作答'),
    'cityLesson.answer.failed': ("Couldn't send", '没有提交成功'),
    'cityLesson.result.correct': ('Correct', '答对了'),
    'cityLesson.result.wrong': ('Not this time', '没答对'),
    'cityLesson.result.answer': ('Answer', '正确答案'),
    'cityLesson.tease': ('Go to the route', '去这条路线'),
    'cityLesson.share': ('Share', '分享'),
    'cityLesson.copy': ('Copy', '复制'),
    'cityLesson.copied': ('Copied', '已复制'),
    'cityLesson.streak': ('Weekly streak', '每周连签'),
    'cityLesson.streak.current': ('Current', '当前连签'),
    'cityLesson.streak.best': ('Best', '最长连签'),
    'cityLesson.streak.weeks %lld': ('%lld weeks', '%lld 周'),
    'cityLesson.streak.freezes': ('Freezes', '冻结卡'),
    'cityLesson.streak.row %lld': ('%lld of the last 8 weeks kept', '近 8 周保持 %lld 周'),
    'cityLesson.streak.thisWeek.done': ('Done this week', '本周已完成'),
    'cityLesson.streak.thisWeek.open': ('Not yet this week', '本周还未完成'),
    'cityLesson.streak.unavailable': ("Streak isn't available", '连签暂时打不开'),
    'cityLesson.calendar': ('City festivals', '城市节日'),
    'cityLesson.calendar.now': ('Now', '进行中'),
    'cityLesson.calendar.daysLeft %lld': ('%lld days left', '还剩 %lld 天'),
    'cityLesson.calendar.empty': ('No festivals', '暂无节日'),
    'cityLesson.calendar.unavailable': ("Calendar isn't available", '节日日历暂时打不开'),
    # Author node funnel
    'authorFunnel.title': ('Stop funnel', '节点漏斗'),
    'authorFunnel.runs': ('Runs', '开局'),
    'authorFunnel.finished': ('Finished', '通关'),
    'authorFunnel.nodes': ('Stops', '节点'),
    'authorFunnel.node %lld': ('Stop %lld', '第 %lld 站'),
    'authorFunnel.reached': ('Reached', '到达'),
    'authorFunnel.passed': ('Passed', '通过'),
    'authorFunnel.hintUsed': ('Hints', '用提示'),
    'authorFunnel.dropAfter': ('Left after', '之后流失'),
    'authorFunnel.largestDrop': ('Most runs stop here', '流失最多'),
    'authorFunnel.empty': ('No runs yet', '还没有人玩过'),
    'authorFunnel.unavailable': ("Funnel isn't available", '漏斗暂时打不开'),
    # Play screen
    'play.issue.entry': ('Report a problem', '遇到问题'),
    'play.issue.title': ('Report a problem', '遇到问题'),
    'play.issue.received': ('Sent. Support will follow up.', '已提交，客服会尽快跟进'),
    'play.issue.failed': ("Couldn't send", '没有提交成功'),
    'play.offline.banner': ('Offline. View only.', '离线中，仅可查看'),
    'play.headsUp.walking': ('Look up. Stop before you tap.', '抬头看路，停下再点'),
    'play.headsUp.passenger.title': ('Are you a passenger?', '你是乘客吗？'),
    'play.headsUp.passenger.yes': ("I'm a passenger", '我是乘客'),
    'play.headsUp.passenger.no': ('No', '不是'),
    'play.headsUp.paused': ('Moving fast. Arrival paused.', '速度过快，到站已暂停'),
    'play.festival.strip %@': ('Festival note: %@', '节日旁白：%@'),
    'play.clock.value %lld %lld': ('%lld of %lld', '%lld/%lld'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    # Inserted as text after the "strings" opener so the rest of the catalog keeps its formatting.
    path = ROOT / 'Resources/Localizable.xcstrings'
    text = path.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    chunks = []
    for key, (en, zh) in S.items():
        if key in existing:
            continue
        entry = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
        lines = json.dumps({key: entry}, ensure_ascii=False, indent=2).split('\n')[1:-1]
        chunks.append('\n'.join('  ' + line for line in lines))
    if chunks:
        marker = '  "strings": {\n'
        at = text.index(marker) + len(marker)
        text = text[:at] + ',\n'.join(chunks) + ',\n' + text[at:]
        path.write_text(text, encoding='utf-8')
    print(f'added {len(chunks)} keys')


if __name__ == '__main__':
    main()
