#!/usr/bin/env python3
"""G1-team-journey parity lane: writes Resources/ParityG1TeamJourney.xcstrings.

Chinese copy is verbatim from the mini-program (chengyinhub-xcx) pages in scope: pages/team/{detail,join},
subpackageJourney/pages/{landing,seats,settle,report,promo} and rank-board, pages/play/{circle,merchant,poi-challenge}.
A separate table keeps this lane's keys out of the shared Localizable.xcstrings. Idempotent; rewrites the table."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TABLE = ROOT / 'Resources' / 'ParityG1TeamJourney.xcstrings'

# key: (en, zh-Hans)
S = {
    # pages/team/utils/team-applicant-rows.js applicantRows `sub`: 持本场票 · <ago> · <left>后失效
    'g1tj.applicant.ticket': ('Holds a ticket for this session', '持本场票'),
    'g1tj.applicant.justNow': ('Applied just now', '刚刚申请'),
    'g1tj.applicant.minutesAgo %lld': ('Applied %lld min ago', '%lld 分钟前申请'),
    'g1tj.applicant.hoursAgo %lld': ('Applied %lld h ago', '%lld 小时前申请'),
    'g1tj.applicant.daysAgo %lld': ('Applied %lld d ago', '%lld 天前申请'),
    'g1tj.applicant.expiresMinutes %lld': ('Expires in %lld min', '%lld 分钟后失效'),
    'g1tj.applicant.expiresHours %lld': ('Expires in %lld h', '%lld 小时后失效'),
    # subpackageJourney/components/rank-board/index.js load(): per-board failure copy
    'g1tj.rank.teamsFailed': ("The team board didn't load", '队伍榜暂未加载'),
    'g1tj.rank.teamFailed': ("The in-team board didn't load", '队内榜暂未加载'),
    'g1tj.rank.teamMembersOnly': ('Only members of this team can see the in-team board', '队内榜仅本队成员可看'),
    # journey-view.js teamRankView: a member row without a name
    'g1tj.rank.teammate': ('Teammate', '队员'),
    # pages/play/circle/index (wxml + loadOnce)
    'g1tj.circle.loading': ('Preparing free explore', '正在准备自由探索'),
    'g1tj.circle.supplyClosed': ('Fewer than 3 merchants are open, so this city run is not open yet', '当前有效商家不足3家，城市实例暂不开放'),
    'g1tj.circle.readOnlySupply': ('Fewer than 3 merchants are open, so you can\'t add records for now. Your existing records are kept.', '当前有效商家不足3家，本次记录暂不可继续；已有记录仍会保留。'),
    'g1tj.circle.disclaimer': ('This card only records your own choices', '本卡仅记录玩家自己的选择'),
    # subpackageJourney/pages/landing/index.js claim refusals; seats wxml aria-labels
    'g1tj.landing.claimFailed': ("Couldn't claim", '领取失败'),
    'g1tj.seats.playAsEdit %@': ('Playing as %@, edit', '以 %@ 身份游玩，编辑'),
    'g1tj.seats.cancelSeat %lld': ('Withdraw the seat %lld invitation', '撤回第%lld席邀请'),
    'g1tj.report.shareRun': ('Share this run', '分享本局'),
    # pages/team/detail 队伍二维码 sheet (wxml tm-qr, js copyJoinCode)
    'g1tj.team.copy': ('Copy', '复制'),
    'g1tj.team.copyCode %@': ('Copy join code %@', '复制加入码 %@'),
    'g1tj.team.codeCopied': ('Join code copied', '加入码已复制'),
    'g1tj.team.qrImage': ('Team mini-program code', '队伍小程序码'),
    # pages/play/merchant perk-only store (FIXA 2026-11-25)
    'g1tj.merchant.code': ('Redemption code', '核销码'),
    'g1tj.merchant.arriveOpenCode': ("I'm here, open the redemption code", '我已到店，打开核销码'),
    # pages/team/join aria-labels
    'g1tj.team.findByCode': ('Find the team with this join code', '用加入码查找队伍'),
    'g1tj.team.openJoined': ('View the team you joined', '查看已加入的队伍'),
    # pages/play/utils/circle-theme.js interactions (title, prompt) and circle/index.js decorateCard
    'g1tj.circle.stage.PRE_CHOICE.title': ('Before you go', '出发前'),
    'g1tj.circle.stage.PRE_CHOICE.prompt': ('Which one do you most want to keep up long term?', '今天最想长期坚持哪一项？'),
    'g1tj.circle.stage.POST_CHOICE.title': ('After', '完成后'),
    'g1tj.circle.stage.POST_CHOICE.prompt': ('Which one do you most want to keep up now?', '现在最想长期坚持哪一项？'),
    'g1tj.circle.stage.SELF_MOMENT.title': ('One-line memory', '一句话记忆'),
    'g1tj.circle.stage.SELF_MOMENT.prompt': ('Which moment today felt most like me?', '今天哪一刻最像我自己？'),
    'g1tj.circle.stage.QUESTION_CARD.title': ('Date question card', '约会问题卡'),
    'g1tj.circle.stage.QUESTION_CARD.prompt': ('Pick one together and take your time talking.', '一起选一张，慢慢聊。'),
    'g1tj.circle.stage.PRE_WISH.title': ('Before you go', '出发前'),
    'g1tj.circle.stage.PRE_WISH.prompt': ('What do you most want to do today?', '今天最想做哪件事？'),
    'g1tj.circle.stage.NEXT_PICK.title': ('Afterwards', '结束后'),
    'g1tj.circle.stage.NEXT_PICK.prompt': ('Vote together for one place to come back to.', '共同投一个“下次还会来”。'),
    'g1tj.circle.stage.CITY_KEYWORDS.title': ('Our Shanghai', '我们的上海'),
    'g1tj.circle.stage.CITY_KEYWORDS.prompt': ('Pick a city keyword for each finished merchant.', '为完成的商家选城市关键词。'),
    'g1tj.circle.memoryStage.PRE_CHOICE': ('Before', '出发前'),
    'g1tj.circle.memoryStage.POST_CHOICE': ('After', '完成后'),
    'g1tj.circle.memoryStage.SELF_MOMENT': ('Most like me', '像自己的时刻'),
    'g1tj.circle.memoryStage.QUESTION_CARD': ('Our question', '一起选的问题'),
    'g1tj.circle.memoryStage.PRE_WISH': ('Most wanted today', '今天最想做'),
    'g1tj.circle.memoryStage.NEXT_PICK': ('Coming back for', '下次还会来'),
    'g1tj.circle.memoryLine %@ %@': ('%1$@: %2$@', '%1$@：%2$@'),
    'g1tj.circle.memoryTitle %@': ('%@ shared memory card', '%@共同记忆卡'),
    # pages/play/circle/index.js loadOnce state shell
    'g1tj.circle.openFailed': ("Couldn't start this exploration", '无法开始本次探索'),
    'g1tj.circle.offersFailed': ('Merchant information is unavailable for now', '商家信息暂时不可用'),
    'g1tj.circle.cardFailed': ('The exploration card is unavailable for now', '探索卡暂时不可用'),
    'g1tj.circle.retryLater': ('Try again later', '请稍后重试'),
    'g1tj.circle.reloadLater': ('Reload later', '请稍后重新加载'),
    'g1tj.circle.reload': ('Reload', '重新加载'),
    # pages/play/circle/index.js write feedback and SHANGHAI keywords
    'g1tj.circle.recorded': ('Added to your private record card', '已加入私人记录卡'),
    'g1tj.circle.answerSaved': ('Saved', '轻互动已保存'),
    'g1tj.circle.fillFirst': ('Write or choose something first', '请先填写或选择'),
    'g1tj.circle.recordFirst': ('Record a merchant yourself first', '请先自助记录一家商家'),
    'g1tj.circle.keywordEach': ('Choose one word for each recorded merchant', '请为每家已记录商家选一个词'),
    'g1tj.circle.stillUnknown': ("Still not confirmed. Tap here to try again when you're back online, and don't submit it again meanwhile.", '还是没确认上，网络恢复后点这里再试 · 期间请勿重复提交'),
    'g1tj.circle.landed': ('That one was recorded', '刚才那一笔已经记下了'),
    'g1tj.circle.keyword.味道': ('Flavour', '味道'),
    'g1tj.circle.keyword.穿搭': ('Style', '穿搭'),
    'g1tj.circle.keyword.声音': ('Sound', '声音'),
    'g1tj.circle.keyword.夜色': ('Night', '夜色'),
    'g1tj.circle.keyword.人情': ('Warmth', '人情'),
    'g1tj.circle.keywordFor %@ %@': ('Choose %2$@ for %1$@', '为%1$@选择关键词%2$@'),
    # pages/play/merchant/index.js feedback
    'g1tj.merchant.scanFailed': ('Scan failed. Point at the store QR code and try again.', '扫码失败，请对准门店二维码重试'),
    'g1tj.merchant.supplyAdjusting': ("The store is being adjusted, so the redemption code can't be shown yet", '门店调整中，暂不能出示核销码'),
    'g1tj.merchant.moreWays': ('More ways to check in', '更多到店方式'),
    # pages/team/detail error states
    'g1tj.team.denied': ("You can't view this team", '当前队伍无法查看'),
    'g1tj.team.boardLogin': ('Sign in again to see the orienteering progress', '请重新登录后查看定向进度'),
    # pages/team/detail member rows and kick
    'g1tj.team.thisMember': ('This teammate', '这名队员'),
    'g1tj.team.unnamedPlayer': ('Chengyin player', '城瘾玩家'),
    'g1tj.team.removeMember %@': ('Remove teammate %@', '移出队员 %@'),
    'g1tj.team.removeUnnamed': ('Remove teammate Chengyin player', '移出队员 城瘾玩家'),
    'g1tj.team.inviteTitle': ('Come team up and head out with me', '来和我一起组队出发'),
    'g1tj.team.inviteMeta': ('Invitation · Come team up and head out with me', '邀请 · 来和我一起组队出发'),
    # pages/play/poi-challenge
    'g1tj.poi.photoSavedNext': ('Photo saved. Next, answer one question.', '照片已保存，接下来答一道题'),
    'g1tj.landing.signInGift': ('Sign in to claim the gift', '登录后领取礼物'),
    'g1tj.landing.signInSeat': ('Sign in to claim the seat', '登录后领取席位'),
    'g1tj.report.shareWin': ('I cleared it. Come and play', '我通关了，一起来玩'),
    'g1tj.report.sharePlay': ('Come and play', '一起来玩'),
    'g1tj.team.ownerIncomplete': ('The team is missing its session link. Reload.', '队伍关联信息不完整，请重新加载'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


def main():
    strings = {}
    for key in sorted(S):
        en, zh = S[key]
        strings[key] = {'extractionState': 'manual', 'localizations': {'en': unit(en), 'zh-Hans': unit(zh)}}
    data = {'sourceLanguage': 'en', 'strings': strings, 'version': '1.0'}
    TABLE.write_text(json.dumps(data, ensure_ascii=False, indent=2, separators=(',', ': ')) + '\n', encoding='utf-8')
    print(f'{TABLE.relative_to(ROOT)}: {len(strings)} keys')


if __name__ == '__main__':
    main()
