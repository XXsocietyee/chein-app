/* owner-1219g · every form rebuilt on the P.fk kit (handoff/FORMS-REVOLUT-1219.md §3 / §5, our A 朱印 style).
   Each form gets the five kit states f-empty · f-focused · f-filled · f-error · f-loading; where the page already had
   matching states they now draw the kit (map), e.g. normal → f-empty, submitting → f-loading, invalid → f-error.
   Copy is the page's own (mini-program / earlier lanes); only the layout and behaviour are new. */
(function (P) {
  'use strict';
  const FK = P.fk;
  if (!FK) return;
  const F = FK.field; const A = FK.area; const K = FK.pick; const SP = FK.split; const T = FK.toggle; const G = FK.gt;
  const legal = '继续即表示你同意 <a data-push="legal">用户协议</a> 和 <a data-push="privacy">隐私政策</a>';
  const CITIES = [['上海', '沪'], ['北京', '京'], ['杭州', '浙'], ['苏州', '苏'], ['成都', '川'], ['广州', '粤'], ['深圳', '粤'], ['南京', '苏'], ['武汉', '鄂'], ['西安', '陕'], ['重庆', '渝'], ['厦门', '闽']];
  const COUNTRY = [['中国大陆', '+86'], ['中国香港', '+852'], ['中国澳门', '+853'], ['中国台湾', '+886'], ['新加坡', '+65'], ['日本', '+81'], ['美国', '+1'], ['英国', '+44']];
  const W = (id, spec, o) => FK.wrap(id, spec, o);
  const boot = () => {

    /* ---------- 1 · login: phone → confirm card → one-time code; consent page ---------- */
    const loginPhone = {
      title: '登录城瘾', sub: '同步票夹、俱乐部和印章', glow: true,
      help: { title: '为什么要手机号', body: '手机号只用于登录和活动当天的联系，不会展示给其他玩家。' },
      body: (st) => [
        K({ k: 'cc', label: '国家或地区', value: '中国大陆', code: '+86', items: COUNTRY, sheetTitle: '国家或地区' }),
        F({ k: 'phone', label: '手机号', pre: '+86', re: 'phone', req: 1, value: st.error ? '138 0000 00' : st.v('138 0000 0000', '138 0000'), focus: st.focus, error: st.error ? '请输入 11 位手机号' : '', help: '仅用于登录和活动通知' }),
      ],
      pri: { t: '获取验证码', then: { state: 'code' }, confirm: { title: '把验证码发到这个号码？', from: 'phone', fmt: 'phone', flag: 'CN', legal: '我们会发送一条短信验证码，可能产生运营商短信费用。', ok: '确认', cancel: '返回' } },
      sec: { t: '通过 Apple 登录', on: { toast: '已用 Apple 登录' } },
      legal,
    };
    const loginCode = {
      title: '输入验证码', sub: '已发送到 +86 138 0000 0000', glow: true,
      help: { title: '收不到验证码？', body: '检查短信是否被拦截；60 秒后可以重新发送，也可以改用 Apple 登录。' },
      body: (st) => [FK.otp({ k: 'code', value: st.filled ? '482913' : st.focus ? '48' : '', focus: st.focus || st.empty, error: st.error ? '验证码不对，请重新输入' : '', hint: '没收到？', wait: st.empty || st.focus ? 57 : 0 })],
      pri: { t: '登录', then: { toast: '已登录', back: true } },
      sec: { t: '更换手机号', on: { state: 'f-filled' } },
    };
    const consentHtml = () => `<div class="fk"><div class="lt">开始之前</div><p class="fk-sub">城瘾需要你的同意才能使用这些信息</p><div class="fk-body">
      <div class="fk-cs">
        <div class="it"><span class="li" style="--t:#B8281F">${P.icon('fk-pin', 18)}</span><div><b>位置</b><span>到站核验和附近活动。只在游戏中使用，可随时关闭。</span></div></div>
        <div class="it"><span class="li" style="--t:#1F6E5A">${P.icon('fk-phone', 18)}</span><div><b>手机号</b><span>登录和活动当天联系。不会展示给其他玩家。</span></div></div>
        <div class="it"><span class="li" style="--t:#7A5E0E">${P.icon('fk-shield', 18)}</span><div><b>未成年人保护</b><span>不满 18 周岁需要监护人授权后报名。</span></div></div>
      </div>
      ${G('文件')}
      <div class="fk-cs">
        <div class="doc" data-push="legal"><span class="tx">用户服务协议</span>${P.icon('chev', 13)}</div>
        <div class="doc" data-push="privacy"><span class="tx">隐私政策</span>${P.icon('chev', 13)}</div>
        <div class="doc" data-push="minor-mode"><span class="tx">儿童个人信息保护规则</span>${P.icon('chev', 13)}</div>
      </div></div>
      ${FK.dock({ pri: { t: '同意并继续', then: { state: 'f-empty' } }, sec: { t: '暂不同意', on: { back: '' } }, legal: '点「同意并继续」即表示你已阅读并同意以上文件' })}</div>`;
    W('login', loginPhone, { map: { normal: 'f-empty', submitting: 'f-loading', error: 'f-error' },
      extra: { code: { spec: loginCode, as: 'f-focused' }, 'code-filled': { spec: loginCode, as: 'f-filled' }, 'code-error': { spec: loginCode, as: 'f-error' }, 'code-loading': { spec: loginCode, as: 'f-loading' }, consent: { html: consentHtml, spec: { glow: true } } } });

    /* ---------- 2 · age gate: split 年 / 月 / 日 ---------- */
    W('age-gate', {
      title: '你的生日', sub: '决定报名是否需要监护人授权',
      help: { title: '为什么要生日', body: '只用于计算年龄，不对外展示。不满 18 周岁报名时需要监护人授权。' },
      body: (st) => [
        SP([
          { k: 'y', label: '年', re: 'digits', req: 1, min: 4, value: st.v('2010', '20'), focus: st.focus, kb: 'num' },
          { k: 'm', label: '月', re: 'digits', req: 1, value: st.v(st.error ? '02' : '06'), kb: 'num' },
          { k: 'd', label: '日', re: 'digits', req: 1, value: st.v(st.error ? '31' : '15'), error: st.error ? ' ' : '', kb: 'num' },
        ], { help: st.filled && !st.error ? '16 周岁 · 未满 18 周岁，报名需要监护人授权' : '仅用于计算年龄，不对外展示', error: st.error ? '2 月没有 31 日，请检查日期' : '' }),
      ],
      pri: { t: '确认', then: { state: 'minor' } },
      sec: { t: '暂不填写', on: { back: '' } },
    }, { map: { normal: 'f-empty', submitting: 'f-loading', error: 'f-error' } });

    /* ---------- 3 · guardian: guardian form + child one-time code ---------- */
    const childCode = {
      title: '输入邀请码', sub: '监护人发给你的 6 位码',
      help: { title: '邀请码不对？', body: '请让监护人在「监护授权」里重新生成；每个码 24 小时内有效，只能用一次。' },
      body: (st) => [FK.otp({ k: 'code', value: st.filled ? '305118' : st.focus ? '305' : '', focus: st.focus || st.empty, error: st.error ? '邀请码不对或已过期' : '', hint: '24 小时内有效', resend: false })],
      pri: { t: '下一步', then: { state: 'child-confirm' } },
      sec: { t: '邀请码不对', on: { 'fk-info': JSON.stringify({ title: '邀请码不对？', body: '请让监护人在「监护授权」里重新生成；每个码 24 小时内有效，只能用一次。' }) } },
    };
    W('guardian-auth', {
      title: '为孩子授权', sub: '孩子输入并确认后生效',
      help: { title: '监护授权', body: '授权后孩子可以报名需要监护人同意的活动；你可以随时在「未成年模式」里撤销。' },
      body: (st) => [
        F({ k: 'nick', label: '孩子的称呼', req: 1, max: 10, value: st.v('小柚', '小'), focus: st.focus, error: st.error ? '称呼不能只有空格' : '', help: '只有你和孩子能看到' }),
        G('孩子的出生日期'),
        SP([{ k: 'y', label: '年', re: 'digits', req: 1, value: st.v('2014'), kb: 'num' }, { k: 'm', label: '月', re: 'digits', req: 1, value: st.v('03'), kb: 'num' }, { k: 'd', label: '日', re: 'digits', req: 1, value: st.v('08'), kb: 'num' }]),
        K({ k: 'rel', label: '你与孩子的关系', value: st.v('父母'), items: [['父母', ''], ['祖父母', ''], ['其他法定监护人', '']], req: 1 }),
      ],
      pri: { t: '生成邀请码', then: { state: 'guardian-code' } },
    }, { map: { guardian: 'f-filled' }, extra: { 'child-enter': { spec: childCode, as: 'f-focused' }, 'code-invalid': { spec: childCode, as: 'f-error' } } });

    /* ---------- 4 · participant info (mini-program addressinfo) ---------- */
    W('address-edit', {
      title: '参与人信息', sub: '报名时选用，仅主办方可见',
      help: { title: '参与人信息', body: '姓名和手机号只用于活动当天联系和核验，主办方在活动结束 30 天后看不到。' },
      body: (st) => [
        F({ k: 'name', label: '姓名', req: 1, min: 2, max: 20, value: st.v('林野', '林'), focus: st.focus }),
        F({ k: 'phone', label: '手机号', pre: '+86', re: 'phone', req: 1, value: st.v(st.error ? '138 0000 80' : '138 0000 8001'), error: st.error ? '请输入 11 位手机号' : '', help: '仅用于活动当天联系', act: st.filled ? null : { t: '本机号码', fk: 'local' } }),
        K({ k: 'rel', label: '与我的关系', value: st.v('本人'), items: [['本人', ''], ['家人', ''], ['朋友', ''], ['同事', '']] }),
        T({ k: 'def', label: '设为默认参与人', sub: '报名时自动选中', on: st.filled }),
      ],
      pri: { t: '保存参与人信息', then: { toast: '已保存', back: true } },
    }, { map: { normal: 'f-empty', edit: 'f-filled', invalid: 'f-error', submitting: 'f-loading' } });

    /* ---------- 5 · invoice title (抬头): segmented 单位 / 个人 ---------- */
    W('invoice-title-edit', {
      title: '发票抬头', sub: '开票时选用，可设一个默认',
      help: { title: '抬头怎么填', body: '单位抬头需要名称和税号（统一社会信用代码），与营业执照一致；个人抬头只填姓名。' },
      body: (st) => [
        FK.seg(['单位', '个人'], 0, 'type'),
        F({ k: 'name', label: '名称', req: 1, min: 2, max: 50, value: st.v('上海城瘾文化科技有限公司', '上海城瘾'), focus: st.focus, help: '与营业执照一致' }),
        `<div class="fk-grp" data-fk-only="0">${F({ k: 'tax', label: '税号', re: 'taxid', req: 1, value: st.v(st.error ? '9131000' : '91310000MA1K2X3X0Q'), error: st.error ? '税号为 15–20 位数字或大写字母' : '', help: '统一社会信用代码' })}</div>`,
        F({ k: 'mail', label: '接收邮箱（选填）', value: st.v('finance@chein.cn'), help: '电子发票会发到这里' }),
        T({ k: 'def', label: '设为默认', on: st.filled }),
      ],
      pri: { t: '保存', then: { toast: '已保存', back: true } },
      bind: (root) => {
        const tax = root.querySelector('[data-fk-only="0"]'); const seg = root.querySelector('[data-fk-seg="type"]');
        if (seg && tax) seg.addEventListener('fk-seg', (e) => { const on = e.detail === 0; tax.style.display = on ? '' : 'none'; const f = tax.querySelector('.fk-f'); if (f) f.dataset.fkv = on ? JSON.stringify({ re: 'taxid', req: 1 }) : '{}'; const nm = root.querySelector('[data-fk="name"] .fk-l'); if (nm) nm.textContent = P.t(on ? '名称' : '姓名'); f.dispatchEvent(new Event('fk-change', { bubbles: true })); });
      },
    }, { map: { normal: 'f-empty', edit: 'f-filled', submitting: 'f-loading' } });

    /* ---------- 6 · appeal reason (play-arrive 申诉) ---------- */
    W('play-arrive', {
      title: '填写申诉', sub: '老码头 · 第 3 站 · 距离 41 m · 精度 ±11 m',
      help: { title: '申诉怎么处理', body: '主办方会对照你的定位轨迹和照片，24 小时内给出结果；通过后这一站记为已到达。' },
      body: (st) => [
        K({ k: 'why', label: '申诉理由', req: 1, value: st.v('定位漂移'), items: [['定位漂移', ''], ['站点位置不准', ''], ['现场施工，需要绕行', ''], ['其他', '']], sheetTitle: '申诉理由' }),
        A({ k: 'note', label: '说明', req: 1, min: 6, max: 200, value: st.v(st.error ? '到了' : '我就站在老码头门口，定位一直跳到江对面。', '我就站在'), focus: st.focus, error: st.error ? '至少 6 个字，说清楚当时的情况' : '' }),
        G('照片（选填）'),
        FK.media([{ t: '现场照片', img: st.filled ? 'assets/fe-night.jpg' : '' }, { t: '定位截图' }]),
      ],
      pri: { t: '提交申诉', then: { state: 'appeal-sent' } },
      sec: { t: '先不申诉', on: { state: 'too-far' } },
    }, { entries: [['appeal', '填写申诉', 'f-empty']] });

    /* ---------- 7 · team create ---------- */
    W('team-create', {
      title: '发起组队', sub: '和队友一起出发 · 不影响订单与退款',
      help: { title: '组队规则', body: '一支队伍 2–4 人，游戏结束自动解散；队员各自持票，退款互不影响。' },
      body: (st) => [
        K({ k: 'sess', label: '场次', value: '外滩夜行 · 霓虹拾光', code: '12月13日 19:30', items: [['外滩夜行 · 霓虹拾光', '12月13日 19:30'], ['外滩夜行 · 霓虹拾光', '12月20日 19:30'], ['老城厢 · 灯谜夜', '12月14日 18:00']], sheetTitle: '选择场次', req: 1 }),
        F({ k: 'name', label: '队名', req: 1, min: 2, max: 12, value: st.v(st.error ? '老' : '老码头夜行队', '老码头'), focus: st.focus, error: st.error ? '至少 2 个字' : '' }),
        G('队伍人数'),
        FK.seg(['2 人', '3 人', '4 人'], 2, 'size'),
        T({ k: 'invite', label: '仅邀请可加入', sub: '关闭后，附近持票玩家可申请' }),
      ],
      pri: { t: '创建队伍', then: { state: 'success' } },
    }, { map: { normal: 'f-empty', submitting: 'f-loading', error: 'f-error' } });

    /* ---------- 8 · club create (step 3 资料) + club edit ---------- */
    W('club-create', {
      title: '完善俱乐部资料', sub: '3 / 4 · 之后可以在「编辑资料」里修改',
      body: (st) => [
        FK.media([{ t: '封面 · 16:9', img: st.filled ? 'assets/fe-night.jpg' : '' }, { t: 'Logo · 1:1', img: st.filled ? 'assets/club_apply_hero.jpg' : '' }], { ar: 1.45 }),
        F({ k: 'name', label: '俱乐部名称', req: 1, min: 2, max: 20, value: st.v('外滩夜行俱乐部', '外滩夜行'), focus: st.focus, error: st.error ? '这个名字已被使用，换一个试试' : '' }),
        A({ k: 'intro', label: '一句话介绍（选填）', max: 200, value: st.v('每周五晚，从外滩走到老码头') }),
        K({ k: 'city', label: '城市', req: 1, value: st.v('上海'), items: CITIES, sheetTitle: '选择城市' }),
      ],
      pri: { t: '下一步', then: { state: 'step4' } },
    }, { map: { step3: 'f-empty', 'name-taken': 'f-error' } });
    W('club-edit', {
      title: '编辑资料', sub: '外滩夜行俱乐部',
      body: (st) => [
        FK.media([{ t: '头像', img: st.empty ? '' : 'assets/club_apply_hero.jpg' }, { t: '封面', img: st.empty ? '' : 'assets/fe-night.jpg' }], { ar: 1.45 }),
        G('基础信息'),
        F({ k: 'name', label: '名称', req: 1, min: 2, max: 20, value: st.empty ? '' : st.error ? '外' : '外滩夜行俱乐部', focus: st.focus, error: st.error ? '至少 2 个字' : '' }),
        K({ k: 'city', label: '城市', req: 1, value: st.empty ? '' : '上海', items: CITIES, sheetTitle: '选择城市' }),
        SP([{ k: 'kw', label: '关键词', value: st.empty ? '' : '城市探索' }, { k: 'style', label: '风格', value: st.empty ? '' : '轻松' }], { help: '选填 · 用于俱乐部搜索' }),
        A({ k: 'intro', label: '俱乐部介绍', max: 200, value: st.empty ? '' : '每周五晚在外滩、北外滩和老码头之间走一条夜行路线：解谜、拍照、在江边吃一碗面。' }),
        G('定位'),
        K({ k: 'type', label: '俱乐部类型', value: '兴趣社群', items: [['校园社团', ''], ['旅行组织', ''], ['兴趣社群', ''], ['商业活动组织方', ''], ['内容创作团队', ''], ['其他', '']] }),
        K({ k: 'dir', label: '活动倾向', value: '城市定向、解谜路线', items: [['城市定向', ''], ['解谜路线', ''], ['沉浸式剧情', ''], ['美食体验', ''], ['运动路线', '']] }),
        G('会员经营配置'),
        T({ k: 'prio', label: '成员优先报名', on: true }),
        T({ k: 'appr', label: '入会需要审批', on: false }),
        `<button type="button" class="fk-btn alt" style="color:var(--fk-err);margin-top:12px" data-dialog='${P.esc(JSON.stringify({ title: '解散俱乐部？', msg: '成员将失去俱乐部与群聊入口，已报名不会自动退款。', ok: '解散', danger: true, then: { state: 'dissolve' } }))}'><span>解散俱乐部</span></button>`,
      ],
      pri: { t: '保存修改', then: { toast: '已保存', back: true } },
    }, { map: { normal: 'f-filled', draft: 'f-focused' } });

    /* ---------- 9 · publish post ---------- */
    W('post-compose', {
      title: '新建帖文', sub: '发到俱乐部、话题或你的主页',
      body: (st) => [
        K({ k: 'to', label: '发布到', value: '我的主页', items: [['我的主页', ''], ['外滩夜行俱乐部', '俱乐部'], ['#城市夜行', '话题'], ['#老城厢', '话题']], sheetTitle: '发布到' }),
        A({ k: 'body', label: '有什么新鲜事？', req: 1, max: 500, rows: 5, value: st.v(st.error ? '' : '今晚老码头的灯谜终于解开了，第 3 站的提示藏在路灯编号里。', '今晚老码头'), focus: st.focus, error: st.error ? '写点什么再发布' : '' }),
        FK.media([{ t: '照片', img: st.filled && !st.error ? 'assets/fe-night.jpg' : '' }, { t: '照片' }, { t: 'GIF' }]),
        K({ k: 'reply', label: '谁可以回复', value: '所有人', items: [['所有人', ''], ['我关注的人', ''], ['仅提及的人', '']] }),
      ],
      pri: { t: '发布', then: { state: 'success' } },
      sec: { t: '存草稿', on: { toast: '已存草稿' } },
    }, { map: { draft: 'f-filled', submitting: 'f-loading' } });

    /* ---------- 10 · editor fields: publish-topic basics + template-editor basics ---------- */
    W('publish-topic', {
      title: '主题信息', sub: '玩家在主题页看到的内容',
      help: { title: '发布须知', body: '主题提交后 24 小时内审核；票价为 0 时玩家可以直接报名。' },
      body: (st) => [
        F({ k: 'title', label: '主题名称', req: 1, min: 2, max: 30, value: st.v('外滩夜行 · 霓虹拾光', '外滩夜行'), focus: st.focus }),
        A({ k: 'intro', label: '一句话介绍', req: 1, max: 120, value: st.v('从外滩源走到苏河湾，8 站夜行解谜') }),
        K({ k: 'city', label: '城市', req: 1, value: st.v('上海'), items: CITIES, sheetTitle: '选择城市' }),
        G('时长'),
        SP([{ k: 'h', label: '小时', re: 'digits', value: st.v('2'), kb: 'num' }, { k: 'min', label: '分钟', re: 'digits', value: st.v('30'), kb: 'num' }]),
        F({ k: 'price', label: '票价', pre: '¥', amount: true, re: 'amount', req: 1, value: st.v(st.error ? '12.345' : '68'), error: st.error ? '最多两位小数' : '', help: '填 0 为免费' }),
      ],
      pri: { t: '下一步', then: { state: 'step2' } },
      sec: { t: '存草稿', on: { toast: '已存草稿' } },
    });
    W('template-editor', {
      title: '玩法信息', sub: '第 3 站 · 外滩信号塔',
      body: (st) => [
        F({ k: 'name', label: '玩法名称', req: 1, min: 2, max: 20, value: st.v('信号塔灯谜', '信号塔'), focus: st.focus }),
        K({ k: 'kind', label: '玩法类型', req: 1, value: st.v('解谜'), items: [['解谜', ''], ['拍照', ''], ['AR 显形', ''], ['问答', ''], ['D20 检定', '']], sheetTitle: '玩法类型' }),
        A({ k: 'rule', label: '规则说明', req: 1, min: 10, max: 300, value: st.v(st.error ? '找灯' : '找到塔下第三盏灯，把灯上的编号倒过来读，就是下一站的密码。'), error: st.error ? '至少 10 个字，玩家要能看懂怎么玩' : '' }),
        F({ k: 'ans', label: '答案', req: 1, max: 20, value: st.v('8031'), help: '玩家输入后自动核对，不区分大小写' }),
        SP([{ k: 'pts', label: '奖励分', re: 'digits', value: st.v('20'), kb: 'num' }, { k: 'hint', label: '提示次数', re: 'digits', value: st.v('2'), kb: 'num' }]),
      ],
      pri: { t: '保存', then: { toast: '已保存', state: 'normal' } },
    }, { map: { draft: 'f-filled', submitting: 'f-loading' } });

    /* ---------- 11 · game import ---------- */
    W('game-import', {
      title: '导入游戏', sub: '只能导入你有权发布的游戏',
      help: { title: '支持哪些游戏', body: '网页小游戏的链接、电脑上导出页的二维码，或「文件」里的压缩包（最大 50 MB）。' },
      body: (st) => [
        F({ k: 'url', label: '游戏链接', re: 'url', req: 1, value: st.v(st.error ? 'neon-walk' : 'https://game.example.cn/neon-walk', 'https://game'), focus: st.focus, error: st.error ? '链接格式不对' : '', help: '也可以扫码或从「文件」选择', act: st.filled ? null : { t: '粘贴', fk: 'paste' } }),
        FK.media([{ t: '封面', img: st.filled ? 'assets/fe-night.jpg' : '' }, { t: '截图' }], { ar: 1.45 }),
        F({ k: 'name', label: '名称', req: 1, max: 20, value: st.v('霓虹夜行') }),
        K({ k: 'cat', label: '分类', req: 1, value: st.v('解谜'), items: [['解谜', ''], ['定向', ''], ['剧情', ''], ['休闲', ''], ['其他', '']], sheetTitle: '分类' }),
        A({ k: 'intro', label: '简介', req: 1, max: 200, value: st.v('怎么玩：沿外滩找 8 个霓虹招牌，拍下就算过关。适合 2–4 人，约 40 分钟。') }),
      ],
      pri: { t: '导入游戏', then: { state: 'checking' } },
      sec: { t: '扫描二维码', on: { toast: '打开相机扫码' } },
    }, { map: { normal: 'f-empty', filled: 'f-filled', reading: 'f-loading', failed: 'f-error' } });

    /* ---------- 12 · AR import (station 3D model) + merchant collectible import ---------- */
    W('station-reveal', {
      title: '导入 3D 模型', sub: '第 3 站 · 外滩信号塔',
      help: { title: '模型要求', body: 'GLB 或 USDZ，最大 20 MB；USDZ 会自动转成 GLB。审核通过后玩家扫中这一站就能看到。' },
      body: (st) => [
        K({ k: 'file', label: '模型文件', req: 1, value: st.v(st.error ? 'xinhao-tower-full.usdz' : 'xinhao-lantern.glb'), code: st.filled ? (st.error ? '48 MB' : '6.4 MB') : '', items: [['xinhao-lantern.glb', '6.4 MB'], ['xinhao-lantern.usdz', '9.1 MB'], ['xinhao-tower-full.usdz', '48 MB']], sheetTitle: '从「文件」选择', error: st.error ? '超过 20 MB，请压缩后再导入' : '' }),
        F({ k: 'name', label: '模型名称', req: 1, max: 20, value: st.v('信号塔灯笼', '信号塔'), focus: st.focus }),
        G('出现方式'),
        FK.seg(['放在地上', '认一张图'], 0, 'mode'),
        SP([{ k: 'w', label: '宽度（米）', re: 'amount', value: st.v('1.2'), kb: 'num' }, { k: 'h', label: '高度（米）', re: 'amount', value: st.v('2.4'), kb: 'num' }]),
        T({ k: 'fb', label: '手机跑不动时改成叠图', on: true }),
      ],
      pri: { t: '上传并提交审核', then: { state: 'review' } },
    }, { map: { 'too-big': 'f-error' } });
    W('sc-make', {
      title: '收藏品信息', sub: '玩家在店里找到它时看到',
      body: (st) => [
        K({ k: 'file', label: '模型文件', req: 1, value: st.v('shiguang-sign.usdz'), code: st.filled ? '7.8 MB' : '', items: [['shiguang-sign.usdz', '7.8 MB'], ['shiguang-sign.glb', '5.2 MB']], sheetTitle: '从「文件」选择' }),
        F({ k: 'name', label: '名字', req: 1, min: 2, max: 12, value: st.v(st.error ? '招' : '拾光招牌', '拾光'), focus: st.focus, error: st.error ? '至少 2 个字' : '' }),
        A({ k: 'story', label: '一句故事', max: 60, value: st.v('1998 年开张时手写的第一块招牌') }),
        G('稀有度'),
        FK.seg(['普通', '稀有', '隐藏款'], 1, 'rare'),
        T({ k: 'only', label: '只在本店出现', on: true }),
      ],
      pri: { t: '提交审核', then: { state: 'submitted' } },
    }, { map: { details: 'f-filled' } });

    /* ---------- 13 · merchant invite (club director) ---------- */
    W('club-director', {
      title: '邀请商家', sub: '外滩夜行 · 霓虹拾光 · 8月2日 – 8月16日',
      help: { title: '商家怎么结算', body: '玩家到店核销后，按每人结算价由城瘾月结给商家；App 内不发生转账。' },
      body: (st) => [
        K({ k: 'shop', label: '商家', req: 1, value: st.v('拾光咖啡'), code: st.filled ? '120 m' : '', items: [['拾光咖啡', '120 m'], ['街角酒馆', '80 m'], ['夜泊小馆', '150 m'], ['渡口书店', '220 m']], sheetTitle: '附近商家' }),
        K({ k: 'stop', label: '站点', req: 1, value: st.v('第 3 站 · 老码头'), items: [['第 1 站 · 外滩源', ''], ['第 2 站 · 信号塔', ''], ['第 3 站 · 老码头', ''], ['第 4 站 · 十六铺', '']], sheetTitle: '选择站点' }),
        F({ k: 'price', label: '每人结算价', pre: '¥', amount: true, re: 'amount', req: 1, value: st.v(st.error ? '0.005' : '18'), focus: st.focus, error: st.error ? '金额格式不对' : '', help: '玩家核销一次结算一次' }),
        A({ k: 'msg', label: '留言（选填）', max: 200, value: st.v('周三晚 8 人包团，19:30 前后到店') }),
      ],
      pri: { t: '发送邀请', then: { toast: '邀请已发送', state: 'merchants' }, confirm: { title: '把邀请发给这家商家？', from: 'shop', flag: '店', legal: '商家接受后，这一站会显示「到店可核销」。', ok: '发送', cancel: '返回' } },
    }, { map: { 'merchant-confirm': 'f-filled' } });

    /* ---------- 14 · settings edit: profile ---------- */
    W('profile-edit', {
      title: '编辑资料', sub: '其他玩家在你的主页看到',
      body: (st) => [
        F({ k: 'nick', label: '昵称', req: 1, min: 2, max: 16, value: st.v(st.error ? '城瘾' : '城瘾玩家', '城瘾'), focus: st.focus, error: st.error ? '这个昵称已被使用' : '', help: '30 天内可修改 3 次' }),
        A({ k: 'bio', label: '个人介绍（选填）', max: 60, value: st.v('周末在老城厢走路的人') }),
        K({ k: 'route', label: '路线偏好', value: st.v('城市探索'), items: [['城市探索', ''], ['解谜路线', ''], ['美食体验', ''], ['运动路线', '']] }),
        K({ k: 'city', label: '常驻城市', value: st.v('上海'), items: CITIES, sheetTitle: '常驻城市' }),
      ],
      pri: { t: '保存', then: { toast: '已保存', state: 'normal' } },
    }, { map: { editing: 'f-focused', submitting: 'f-loading', 'nick-error': 'f-error', 'save-taken': 'f-error', 'nick-checking': 'f-loading' } });
  };

  // register after every module loaded (later lanes replace page defs), before the app starts
  const start0 = P.start;
  P.start = function () { try { boot(); } catch (e) { console.error(e); } return start0.apply(this, arguments); };
})(window.Proto);
