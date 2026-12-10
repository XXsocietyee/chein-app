#!/usr/bin/env python3
"""cloud-1209 channels lane: club channel screen, roster, moderation prompts and the Messages rail.

Idempotent. Inserts only missing keys into Resources/Localizable.xcstrings, each next to its
sorted neighbour and in the catalog's own `"key" : value` layout, so the file is not rewritten.
"""
import json
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
CATALOG = ROOT / 'Resources/Localizable.xcstrings'

# key: (en, zh-Hans). An en value that is a dict holds plural cases.
S = {
    # Channel list and header
    'club.channel.empty.title': ('No channels yet', '暂无频道'),
    'club.channel.empty.message': ("Channels show up here once the host creates them.", '主理人创建频道后，这里会显示频道列表。'),
    'club.channel.list': ('Channel list', '频道列表'),
    'club.channel.backToMessages': ('Back to messages', '返回消息列表'),
    'club.channel.online %lld': ({'one': '%lld online', 'other': '%lld online'}, '%lld 在线'),
    'club.channel.readOnly': ('Read only', '公告'),
    'club.channel.muted.a11y': ('Muted', '已开启免打扰'),
    'club.channel.muted': ('Muted', '免打扰'),
    'club.channel.more': ('More', '更多'),
    'club.channel.moreActions': ('More actions', '更多操作'),
    'club.channel.search': ('Search messages', '搜索消息'),
    'club.channel.search.short': ('Search', '搜索消息'),
    'club.channel.pins': ('Pinned messages', '置顶消息'),
    'club.channel.pins.short': ('Pinned', '置顶消息'),
    'club.channel.progress': ('Progress board', '进度榜'),
    'club.channel.progress.short': ('Progress', '进度榜'),
    'club.channel.members': ('Members', '成员名册'),
    'club.channel.mentions %lld': ({'one': '%lld mention', 'other': '%lld mentions'}, '%lld 条@提及'),
    'club.channel.unread %lld': ({'one': '%lld unread', 'other': '%lld unread'}, '%lld 条未读'),
    'club.channel.title %@': ('%@ · Channels', '%@ · 频道'),
    'club.channel.load.failed': ("Couldn't load channels", '频道加载失败'),
    'club.channel.load.failedRetry': ("Couldn't load the club's channels. Tap Retry.", '无法加载俱乐部频道列表，请点击重试。'),
    'club.channel.joinRequired': ('Join the club to read its channels.', '加入俱乐部后即可访问频道消息。'),
    'club.channel.sessionExpired': ('Your session expired. Please sign in again.', '登录状态已失效，请重新登录后重试。'),
    # Rules gate
    'club.channel.rules.agree': ('Accept', '同意'),
    'club.channel.rules.required': ('Accept the channel rules above before you post.', '请先在上方阅读并同意《俱乐部频道公约》后再发言。'),
    # Conversation
    'club.channel.composer.placeholder': ('Message…', '发消息…'),
    'club.channel.composer.attach': ('Add a photo, location, or route', '添加图片、位置或路线'),
    'club.channel.composer.placeholder.named %@': ('Message #%@…', '发消息至 #%@…'),
    'club.channel.member.fallback %@': ('Member #%@', '成员 #%@'),
    'club.channel.reply.line %@ %@': ('Replying to %1$@: %2$@', '回复 %1$@：%2$@'),
    'club.channel.reply': ('Reply', '回复'),
    'club.channel.reply.cancel': ('Cancel reply', '取消回复'),
    'club.channel.reply.thread': ('Reply in thread', '回复 / 串联讨论'),
    'club.channel.react': ('React', '回应'),
    'club.channel.thread.replies %lld': ({'one': '%lld reply in thread', 'other': '%lld replies in thread'}, '%lld 条串内回复'),
    'club.channel.messages.empty.title': ('No messages yet', '还没有消息'),
    'club.channel.messages.empty.message': ('Say hi and get the chat going.', '发送第一条消息，开启这个频道的讨论。'),
    'club.channel.newMessages.jump %lld': ({'one': '%lld new message · Jump to latest', 'other': '%lld new messages · Jump to latest'}, '%lld 条新消息 · 点击跳转到底部'),
    'club.channel.announcement.notice': ('Announcement channel: only the host and admins can post here.', '当前为公告频道，仅主理人与管理员可发布通知'),
    'club.channel.shareRoute': ('Share route', '分享路线'),
    'club.channel.routeShare.body %@ %@': ('[Route] %1$@ (#%2$@)', '【路线分享】%1$@ (#%2$@)'),
    'club.channel.send': ('Send', '发送'),
    'club.channel.send.unavailable': ("Sending isn't available right now", '发信服务不可用'),
    'club.channel.send.failedRetry': ("Couldn't send. Please try again.", '发送失败，请重试'),
    'club.channel.send.verifying': ('Checking delivery…', '正在校验发送回执…'),
    'club.channel.send.sending': ('Sending…', '发送中…'),
    'club.channel.send.failed': ("Couldn't send", '发送失败'),
    'club.channel.send.retryChecked': ('Retry (after checking delivery)', '重试（先核对回执）'),
    'club.channel.badge.official': ('Official', '官方'),
    'club.channel.badge.owner': ('Host', '主理人'),
    'club.channel.badge.admin': ('Admin', '管理员'),
    'club.channel.badge.member': ('Member', '成员'),
    # Moderation
    'club.channel.report': ('Report', '举报'),
    'club.channel.report.channel': ('Report channel', '举报当前频道'),
    'club.channel.report.channelTitle %@': ('Report channel #%@', '举报频道「#%@」'),
    'club.channel.report.reviewSoon': ("We'll review it as soon as we can.", '平台将尽快处理。'),
    'club.channel.report.detail.spam': ('Channel contains spam or scams', '频道内容涉及垃圾广告或诈骗'),
    'club.channel.report.detail.harassment': ('Channel contains harassment or abuse', '频道内容涉及骚扰或辱骂'),
    'club.channel.report.detail.illegal': ('Channel contains illegal or objectionable content', '频道内容违法或令人反感'),
    'club.channel.report.message': ('Report message', '举报该消息'),
    'club.channel.message.report.spam': ('Spam or scam', '垃圾广告或诈骗'),
    'club.channel.message.report.harassment': ('Harassment or abuse', '骚扰或辱骂'),
    'club.channel.message.report.illegal': ('Illegal or objectionable content', '违法或令人反感的内容'),
    'club.channel.message.report.confirm': ("Report this message? We'll review it as soon as we can.", '确认举报？平台将尽快处理。'),
    'club.channel.message.recall': ('Recall message', '撤回消息'),
    'club.channel.message.adminDelete': ('Delete message (admin)', '管理员删除消息'),
    'club.channel.message.recall.confirm': ('Recall this message?', '撤回这条消息？'),
    'club.channel.message.delete.confirm': ('Delete this message?', '删除这条消息？'),
    'club.channel.message.delete.message': ("It disappears for everyone in the channel. This can't be undone.", '频道里的所有人都将看不到这条消息，此操作无法撤销。'),
    'club.channel.recall': ('Recall', '撤回'),
    'club.channel.delete': ('Delete', '删除'),
    'club.channel.block': ('Block', '拉黑'),
    'club.channel.block.user': ('Block user', '拉黑该用户'),
    'club.channel.block.confirm %@': ('Block %@?', '拉黑 %@？'),
    'club.channel.block.message': ("You won't see their messages anymore.", '你将不再看到 TA 的消息。'),
    'club.channel.blocked': ('Blocked', '已拉黑'),
    'club.channel.unblock': ('Unblock', '取消拉黑'),
    # Roster and governance
    'club.channel.roster.title %@': ('%@ · Members & roles', '%@ · 成员与身份组'),
    'club.channel.role.validUntil %@': ('Role valid until %@', '角色有效期至 %@'),
    'club.channel.remove': ('Remove', '移除'),
    'club.channel.remove.action': ('Remove', '移出'),
    'club.channel.remove.confirm %@': ('Remove %@?', '移出 %@？'),
    'club.channel.remove.message': ('They leave the club and its chats, and can apply to join again later.', '对方会离开俱乐部和群聊，之后可以重新申请加入。'),
    'club.channel.ban': ('Ban', '封禁'),
    'club.channel.ban.action': ('Ban', '确认封禁'),
    'club.channel.ban.confirm %@': ('Ban %@?', '确认封禁 %@'),
    'club.channel.ban.reason': ('Reason for the ban (required)', '填写封禁原因（必填）'),
    'club.channel.ban.message': ('They lose membership and chat access right away. Lifting the ban only lets them apply again; membership is not restored.', '封禁后对方立即失去成员身份与群聊入口；解封只恢复申请资格，成员身份不会自动恢复。'),
    'club.channel.ban.platform': ('Platform ban', '平台封禁'),
    'club.channel.ban.club': ('Club ban', '俱乐部封禁'),
    'club.channel.bans.section': ('Active bans (admins)', '封禁名单（管理员）'),
    'club.channel.unban': ('Unban', '解除封禁'),
    'club.channel.unban.confirm %@': ('Lift the ban on %@?', '解除 %@ 的封禁'),
    'club.channel.unban.note': ('Review note (optional)', '填写复核说明（可选）'),
    # Messages home rail and history
    'messaging.search.clear': ('Clear', '清空'),
    'messaging.rail.messages': ('Direct messages', '私信与消息'),
    'messaging.rail.official': ('Official channels', '官方频道'),
    'messaging.rail.activity': ('Activity alerts', '活动通知'),
    'messaging.rail.community': ('Local chat', '同城闲聊'),
    'messaging.category.clubChannels': ('Club channels', '俱乐部频道'),
    'messaging.category.activityTeams': ('Activities & teams', '活动与组队'),
    'messaging.reply.me': ('Me', '我'),
    'messaging.reply.them': ('Them', '对方'),
    'messaging.reply.poll': ('[Poll]', '[投票]'),
    'messaging.reply.location': ('[Location]', '[位置]'),
    'messaging.reply.message': ('[Message]', '[消息]'),
    'im.routePicker.stops %lld': ({'one': '%lld stop', 'other': '%lld stops'}, '%lld 站'),
    'd7.channelMembers.metIn %@': ('We met in the “%@” channel', '我们在《%@》频道认识'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def entry(en, zh):
    if isinstance(en, dict):
        en_loc = {'variations': {'plural': {case: unit(value) for case, value in en.items()}}}
    else:
        en_loc = unit(en)
    return {'extractionState': 'manual', 'localizations': {'en': en_loc, 'zh-Hans': unit(zh)}}


def block(key, value):
    body = json.dumps(value, ensure_ascii=False, indent=2, separators=(',', ' : '))
    body = body.replace('\n', '\n    ')
    return '    ' + json.dumps(key, ensure_ascii=False) + ' : ' + body


def main():
    text = CATALOG.read_text(encoding='utf-8')
    existing = json.loads(text)['strings']
    order = sorted(existing)
    added = 0
    for key in sorted(S):
        if key in existing:
            continue
        en, zh = S[key]
        # Insert before the first existing key that sorts after this one (keeps the diff local).
        after = next((k for k in order if k > key), None)
        new = block(key, entry(en, zh))
        if after is None:
            marker = '\n  },\n  "version"'
            index = text.rindex(marker)
            text = text[:index] + ',\n' + new + text[index:]
        else:
            quoted = '\n    ' + json.dumps(after, ensure_ascii=False)
            index = text.find(quoted + ' : {')
            if index < 0:
                index = text.index(quoted + ': {')
            text = text[:index] + '\n' + new + ',' + text[index:]
        order.append(key)
        order.sort()
        existing[key] = True
        added += 1
    json.loads(text)
    CATALOG.write_text(text, encoding='utf-8')
    print(f'{added} channel strings added ({len(S)} defined)')


if __name__ == '__main__':
    main()
