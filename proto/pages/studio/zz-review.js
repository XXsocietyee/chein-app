/* studio · H2 lane (wave-1224): review-panel entries for the five editor pages (pending the owner's review). */
(function (P) {
  'use strict';
  P.review = P.review || {};
  const add = (id, note) => { P.review[id] = Object.assign(P.review[id] || {}, { kind: 'new', status: 'pending', date: '12-22', bet: 'studio', note }); };
  add('studio-story', '主题工作室 · 故事编辑：主题名称、风格、场景列表（第 N 场 · 玩法 · 路线）、添加 / 调整顺序 / 删除、检查结果、导入 / 导出 chein.studio 文件');
  add('studio-scene', '主题工作室 · 场景编辑：玩法类型、路线（共同 / 路线一 / 路线二）、剧情、选项、完成后的回应、提示、选择回应；逐项校验、冲突重新载入');
  add('studio-kit', '主题工作室 · 玩法编辑：42 种玩法分 6 组，按玩法编辑参数，实时预览卡片，应用玩法设置 / 重新检查并应用');
  add('studio-branch', '主题工作室 · 剧情路线图：节点图（缩放 / 拖动），分叉 / 汇合，添加 / 连接（改线）/ 删除，撤回改线，全图诊断，路径明细');
  add('studio-site-puzzle', '主题工作室 · 实地谜题：公共地标、档案证据、答案写法（不显示给玩家），实地 / 查档两种试玩');
  P.stateNames = P.stateNames || {};
  const names = {
    issues: '有问题', reorder: '调整顺序', 'file-invalid': '文件无法读取', exported: '已导出', dirty: '未保存', saved: '已保存',
    conflict: '设置冲突', fork: '分支选择', echo: '带选择回应', readonly: '只读', missing: '场景已删除', applied: '已应用',
    unreadable: '原设置无法读取', ordered: '排序类', outcomes: '剧情后果类', pairs: '配对类', timer: '计时类', visual: '图像类',
    word: '拼字类', mixer: '声音混合', window: '限时窗口', field: '探索类', selected: '已选中', connect: '连接中',
    'undo-conflict': '撤回冲突', indoor: '只能查档', pass: '试答正确', fail: '试答错误', archive: '查档路线',
  };
  Object.keys(names).forEach((k) => { if (!P.stateNames[k]) P.stateNames[k] = names[k]; });
})(window.Proto);
