#!/usr/bin/env python3
"""Adds the cloud-1209 strings-play designsystem strings to Resources/Localizable.xcstrings. Idempotent."""
import json
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from cloud1209_catalog_merge import CATALOG, merge

S = {
    # App/DesignSystem/CYDSControls.swift
    'cy.ds.scrollDown': ('Scroll down', '向下滚动'),
    'cy.ds.invite.search': ('Search participants', '搜索参与者'),
    'cy.ds.invite.placeholder': ('Name or role', '输入姓名或角色'),
    'cy.ds.invite.send': ('Send invites', '发送邀请'),
    'cy.ds.invite.confirm': ('Confirm choice', '确认选择'),
    'cy.ds.invite.count %lld': ('%lld people', '%lld 人'),
    'cy.ds.previous': ('Previous', '上一个'),
    'cy.ds.next': ('Next', '下一个'),
    'cy.ds.confirm': ('Confirm', '确认'),
    'cy.ds.presence.online': ('Online', '在线'),
    'cy.ds.presence.exploring': ('Exploring', '探索中'),
    'cy.ds.presence.busy': ('Do not disturb', '勿扰'),
    'cy.ds.presence.invisible': ('Invisible', '隐身'),
    'cy.ds.tabBar.profile': ('Me', '我的'),
    'cy.ds.tabBar.avatarInitial': ('Me', '我'),
    'cy.ds.tabBar.channels': ('Channels', '频道'),
    'cy.ds.tabBar.publish': ('Publish', '发布'),
    'cy.ds.tabBar.switchStatus': ('Change status', '切换状态'),
    'cy.ds.status.approved': ('Approved', '已通过'),
    'cy.ds.status.completed': ('Completed', '已完成'),
    'cy.ds.status.pending': ('Not approved', '未通过'),
    'cy.ds.status.canceled': ('Canceled', '已取消'),
    'cy.ds.status.neutral': ('Ended', '已结束'),
    # App/DesignSystem/CYDSPhotoCard.swift
    'cy.ds.badgeStamp.viewDetails': ('See full details', '查看完整详情'),
    'cy.ds.badgeStamp.notePlaceholder': ('Add a note…', '添加笔记...'),
    'cy.ds.badgeStamp.unlocked': ('Unlocked', '已点亮'),
    'cy.ds.badgeStamp.locked': ('Locked', '未解锁'),
    'cy.ds.badgeStamp.progress': ('Unlock progress', '解锁进度'),
    # App/DesignSystem/CYDSDialogSheet.swift
    'cy.ds.offline.headline': ('No connection', '暂无网络连接'),
    'cy.ds.offline.message': ('Check your network settings and try again.', '请检查网络设置后重试'),
    # App/DesignSystem/CYDSPopups.swift
    'cy.ds.gotIt': ('Got it', '知道了'),
    # App/PublishingManagementViews.swift
    'myProject.type.topic': ('Pro topic', '专业主题'),
    'myProject.type.activity': ('Activity', '活动'),
    'myProject.type.template': ('Template', '模板'),
    'myProject.state.draft': ('Draft', '草稿'),
    'myProject.state.pending': ('Under review', '审核中'),
    'myProject.state.running': ('In progress', '进行中'),
    'myProject.state.notStarted': ('Not started', '未开始'),
    'myProject.state.offline': ('Unlisted', '已下架'),
    'myProject.state.rejected': ('Rejected', '已驳回'),
    'myProject.state.completed': ('Completed', '已完成'),
    'myProject.schedule.allDay %@': ('%@ · All day', '%@ 全天'),
    # App/PublishingModesViews.swift
    'publishModes.quick.idea.oldTown': ('Old-town architecture and coffee', '老城建筑与咖啡'),
    'publishModes.quick.idea.familyWeekend': ('A weekend family adventure', '周末亲子探险'),
    'publishModes.quick.idea.rainyDay': ('A rainy-day indoor roam', '雨天室内漫游'),
    'publishModes.quick.quotaLeft %@': ('Drafts left: %@', '还可生成 %@ 次'),
    'publishModes.quick.heroTitleDraft': ('This route is taking shape.', '这条路线，已经有了轮廓。'),
    'publishModes.quick.inspirationTitle': ('Start from one of these ideas', '可以从这些灵感开始'),
    'publishModes.quick.manualToggle': ('Fill it in yourself or open the pro editor', '手动填写或进入专业编辑器'),
    'publishModes.quick.promptPlaceholder': ('Describe the route you have in mind', '描述你想做的路线'),
    'publishModes.activity.requestRejected': ('The original publish request was declined', '原创建请求已拒绝'),
}

PLURALS = {
    'cy.ds.invite.count %lld': ('%lld person', '%lld people'),
}


def unit(value):
    return {'stringUnit': {'state': 'translated', 'value': value}}


if __name__ == '__main__':
    merge(S, 'cloud-1209 strings-play designsystem')
    catalog = json.loads(CATALOG.read_text(encoding='utf-8'))
    for key, (one, other) in PLURALS.items():
        catalog['strings'][key]['localizations']['en'] = {'variations': {'plural': {'one': unit(one), 'other': unit(other)}}}
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2, separators=(',', ' : ')) + '\n', encoding='utf-8')
