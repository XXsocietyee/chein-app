/* 城瘾 player prototype framework. Pages register with Proto.page({...}); every interaction is declarative
   (data-push / data-tab / data-back / data-sheet / data-asheet / data-dialog / data-toast / data-state /
   data-toggle / data-busy) so page modules stay small and every element is clickable. See README.md. */
(function () {
  'use strict';
  const P = (window.Proto = { pages: {}, order: [], data: {}, ui: {} });

  /* ---------------- icons ---------------- */
  const ICONS = {
    house: '<path fill="currentColor" d="M12 3.2 2.8 11a1 1 0 0 0 1.3 1.5l.9-.8V20a1 1 0 0 0 1 1h4.5v-6h3v6H18a1 1 0 0 0 1-1v-8.3l.9.8A1 1 0 0 0 21.2 11z"/>',
    compass: '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path fill="currentColor" d="m15.8 8.2-2.3 5.3-5.3 2.3 2.3-5.3z"/>',
    people: '<circle cx="9" cy="8" r="3.6" fill="currentColor"/><path fill="currentColor" d="M2.5 19c.6-3.4 3.2-5.3 6.5-5.3s5.9 1.9 6.5 5.3z"/><circle cx="17" cy="9" r="2.8" fill="currentColor" opacity=".7"/><path fill="currentColor" opacity=".7" d="M16.7 13.5c2.6.1 4.4 1.7 4.8 4.5h-4.4a7.6 7.6 0 0 0-2-3.9 5 5 0 0 1 1.6-.6"/>',
    bubble: '<path fill="currentColor" d="M12 3.5c5 0 9 3.3 9 7.5s-4 7.5-9 7.5c-.9 0-1.8-.1-2.6-.3L5 20.2l1-3.6C4.2 15.3 3 13.3 3 11c0-4.2 4-7.5 9-7.5"/>',
    'plus-doc': '<path fill="currentColor" d="M6 2.5h8l5 5V20a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 5 20V4a1.5 1.5 0 0 1 1-1.5M11 10v3H8v2h3v3h2v-3h3v-2h-3v-3z"/>',
    person: '<circle cx="12" cy="8" r="4" fill="currentColor"/><path fill="currentColor" d="M4 20.5c.8-4 4-6.2 8-6.2s7.2 2.2 8 6.2z"/>',
    bell: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15zM10 20.5h4"/>',
    gear: '<path fill="none" stroke="currentColor" stroke-width="1.8" d="M12 8.5a3.5 3.5 0 1 1 0 7 3.5 3.5 0 0 1 0-7zM19.4 13.5l1.6 1.2-2 3.4-1.9-.7a7 7 0 0 1-1.8 1l-.3 2H11l-.3-2a7 7 0 0 1-1.8-1l-1.9.7-2-3.4 1.6-1.2a7 7 0 0 1 0-2.1L5 10.2l2-3.4 1.9.7a7 7 0 0 1 1.8-1l.3-2H15l.3 2a7 7 0 0 1 1.8 1l1.9-.7 2 3.4-1.6 1.2a7 7 0 0 1 0 2.1z"/>',
    search: '<circle cx="10.5" cy="10.5" r="6.5" fill="none" stroke="currentColor" stroke-width="2"/><path stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="m15.5 15.5 5 5"/>',
    chev: '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="m9 5 7 7-7 7"/>',
    back: '<path fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" d="M15 4.5 7.5 12l7.5 7.5"/>',
    down: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m5 9 7 7 7-7"/>',
    xmark: '<path stroke="currentColor" stroke-width="2.4" stroke-linecap="round" d="M6 6l12 12M18 6 6 18"/>',
    pin: '<path fill="currentColor" d="M12 2.5a7 7 0 0 1 7 7c0 5-7 12-7 12s-7-7-7-12a7 7 0 0 1 7-7m0 4.5a2.5 2.5 0 1 0 0 5 2.5 2.5 0 0 0 0-5"/>',
    plus: '<path stroke="currentColor" stroke-width="2.4" stroke-linecap="round" d="M12 5v14M5 12h14"/>',
    ticket: '<path fill="currentColor" d="M3 7a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v2a2 2 0 0 0 0 4v2a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-2a2 2 0 0 0 0-4z"/>',
    route: '<circle cx="6" cy="6" r="2.4" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="18" cy="18" r="2.4" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" d="M8.4 6H15a3 3 0 0 1 0 6H9a3 3 0 0 0 0 6h6.6"/>',
    pencil: '<path fill="currentColor" d="m15 4 5 5L9 20H4v-5z"/>',
    sparkle: '<path fill="currentColor" d="M12 2.5 14 9l6.5 2-6.5 2-2 6.5-2-6.5-6.5-2L10 9z"/>',
    flag: '<path fill="currentColor" d="M5 3h2v18H5zM8 4h10l-2 4 2 4H8z"/>',
    ellipsis: '<circle cx="5" cy="12" r="2" fill="currentColor"/><circle cx="12" cy="12" r="2" fill="currentColor"/><circle cx="19" cy="12" r="2" fill="currentColor"/>',
    share: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M12 15V3M7.5 7.5 12 3l4.5 4.5M6 11H5a1 1 0 0 0-1 1v8a1 1 0 0 0 1 1h14a1 1 0 0 0 1-1v-8a1 1 0 0 0-1-1h-1"/>',
    heart: '<path fill="currentColor" d="M12 20.5s-8-4.7-8-11A4.5 4.5 0 0 1 12 6.6 4.5 4.5 0 0 1 20 9.5c0 6.3-8 11-8 11"/>',
    star: '<path fill="currentColor" d="m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"/>',
    calendar: '<rect x="3.5" y="5" width="17" height="15.5" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><path stroke="currentColor" stroke-width="2" d="M3.5 10h17M8 3v4M16 3v4"/>',
    clock: '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M12 7v5l3 2"/>',
    map: '<path fill="currentColor" d="M3 6.5 9 4l6 2.5L21 4v13.5L15 20l-6-2.5L3 20zM9 6.2v9.6l6 2.5V8.7z"/>',
    camera: '<path fill="currentColor" d="M8.5 5 10 3h4l1.5 2H19a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2zM12 8.5a4 4 0 1 0 0 8 4 4 0 0 0 0-8"/>',
    qr: '<path fill="currentColor" d="M3 3h8v8H3zm2 2v4h4V5zm8-2h8v8h-8zm2 2v4h4V5zM3 13h8v8H3zm2 2v4h4v-4zm8-2h3v3h-3zm5 0h3v3h-3zm-5 5h3v3h-3zm5 0h3v3h-3z"/>',
    bag: '<path fill="currentColor" d="M7 8V7a5 5 0 0 1 10 0v1h2.5l1 13h-17l1-13zm2 0h6V7a3 3 0 0 0-6 0z"/>',
    gift: '<path fill="currentColor" d="M3.5 8h17v4h-17zM5 13h6v8H5zm8 0h6v8h-6zM11 8h2v13h-2zM12 7.5C10 3 6.5 3.5 7 6c.3 1.4 2.5 1.8 5 1.5m0 0c2-4.5 5.5-4 5-1.5-.3 1.4-2.5 1.8-5 1.5"/>',
    lock: '<path fill="currentColor" d="M7 10V7.5a5 5 0 0 1 10 0V10h1a1.5 1.5 0 0 1 1.5 1.5v8A1.5 1.5 0 0 1 18 21H6a1.5 1.5 0 0 1-1.5-1.5v-8A1.5 1.5 0 0 1 6 10zm2 0h6V7.5a3 3 0 0 0-6 0z"/>',
    check: '<path fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" d="m5 12.5 4.5 4.5L19 7.5"/>',
    info: '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="M12 11v6M12 7.5v.1"/>',
    warn: '<path fill="currentColor" d="M12 3 22 20H2zm-1 6v6h2V9zm0 7.5v2h2v-2z"/>',
    wifioff: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M3 3l18 18M8.5 15.5a5 5 0 0 1 7 0M5 12a10 10 0 0 1 4-2.4M19 12a10 10 0 0 0-3.5-2.2M2 8.5a15 15 0 0 1 4.5-2.8M22 8.5A15 15 0 0 0 12 4.5"/><circle cx="12" cy="19" r="1.4" fill="currentColor"/>',
    trash: '<path fill="currentColor" d="M9 3h6l1 2h4v2H4V5h4zM6 8.5h12l-1 12.5H7z"/>',
    tray: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M4 13 6.5 5h11L20 13v6H4zM4 13h5l1 2h4l1-2h5"/>',
    play: '<path fill="currentColor" d="M7 4.5v15l12.5-7.5z"/>',
    medal: '<circle cx="12" cy="15" r="5.5" fill="currentColor"/><path fill="currentColor" opacity=".6" d="M7 2h4l2 6h-4zm10 0h-4l-2 6h4z"/>',
    filter: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M4 6h16M7 12h10M10 18h4"/>',
    phone: '<path fill="currentColor" d="M7 2.5h10a1.5 1.5 0 0 1 1.5 1.5v16a1.5 1.5 0 0 1-1.5 1.5H7A1.5 1.5 0 0 1 5.5 20V4A1.5 1.5 0 0 1 7 2.5m3 16h4v1h-4z"/>',
    logo: '<path fill="#fff" d="M12 1.5 21 6.8v10.4L12 22.5 3 17.2V6.8zm0 4.9a5.6 5.6 0 1 0 5.3 7.4h-3.2a2.7 2.7 0 1 1-2.1-4.4z"/>',
  };
  P.icon = (name, size) => `<svg width="${size || 20}" height="${size || 20}" viewBox="0 0 24 24" aria-hidden="true">${ICONS[name] || ICONS.info}</svg>`;
  P.icons = ICONS;

  /* ---------------- registry ---------------- */
  P.page = function (def) {
    def.states = def.states && def.states.length ? def.states : ['normal'];
    P.pages[def.id] = def;
    P.order.push(def.id);
  };
  const ROOTS = { home: 'home', roam: 'roam', clubs: 'clubs', posts: 'post-feed', publish: 'template', me: 'me', channel: 'channel' };
  P.roots = ROOTS;

  /* ---------------- page hierarchy (owner 12-19 round 4, lane N) ----------------
     The one parent table. Every page that is not a tab root names the page that presents it in the app; a page's
     chain is root → … → parent → page. Deep links (#/<id>), the review panel, whats-new and #/flow-map build this real
     stack, so Back always lands on the actual parent and only a tab root has no Back. In-app pushes keep the stack the
     person really walked (a profile opened from a post goes back to that post). '' = review-only page (not in the app),
     opened over 首页. Pages with present:'sheet' | 'cover' open as a pop-up over their parent instead of a page. */
  P.parents = {
    // 首页
    'home-feed': 'home', 'activity-list': 'home', 'activity-detail': 'home', 'topic-list': 'home', 'topic-detail': 'home',
    'merchant-intro': 'home', 'club-apply': 'home', 'city-picker': 'home', search: 'home', 'xmas-intro': 'home',
    'official-detail': 'activity-list', 'official-inbox': 'activity-list', 'official-mine': 'activity-list', 'official-organizer': 'official-mine',
    'participation-detail': 'activity-detail', 'character': 'participation-detail', 'orient-score': 'participation-detail', 'participant-pick': 'checkout',
    'topic-tickets': 'topic-detail', 'topic-merchant-info': 'topic-detail', 'topic-merchant-apply': 'topic-merchant-info', 'checkout': 'topic-detail',
    'checkout-success': 'checkout', 'participation-list': 'checkout', 'coupon-wallet': 'checkout', 'coupon-detail': 'coupon-wallet',
    'pickup-teams': 'topic-detail', 'meetup-checkin': 'topic-detail', 'roam-map': 'topic-detail',
    'search-results': 'search', 'search-map': 'search', 'square': 'search-results',
    'xmas-hunt': 'xmas-intro', 'journey-landing': 'xmas-intro', 'journey-promo': 'xmas-intro', 'journey-xmas': 'xmas-intro', 'journey-xmas-city': 'journey-xmas',
    'journey-seats': 'journey-landing',
    // 漫游
    'passport-sets': 'roam', 'stamp-set': 'passport-sets', 'set-reward': 'stamp-set', 'stamp-earn': 'stamp-set',
    'p3-stamp-album': 'roam', 'p3-stamp-camera': 'p3-stamp-album', 'roam-history': 'roam', 'roam-record': 'roam-history',
    'tools-monthly-recap': 'roam-history', 'tools-anniversary': 'roam-history', 'tools-export': 'roam-history',
    'game-recap': 'tools-monthly-recap', 'crew-diary': 'tools-monthly-recap', 'roam-nearby': 'roam', 'city-stamp': 'roam', 'tools-goals': 'roam',
    'official-routes': 'roam', 'official-route': 'official-routes', 'poi-detail': 'roam-map', 'poi-challenge': 'poi-detail', 'citynode-code': 'roam-map',
    'play-hub': 'roam', 'roam-start': 'play-hub', 'roam-session': 'roam-start', 'p3-badge-wall': 'roam-session', 'p3-badge-3d': 'p3-badge-wall',
    'play-recap': 'play-hub', 'theme-picker': 'play-hub', 'theme-editor': 'theme-picker', 'city-fog': 'theme-picker', monopoly: 'theme-picker',
    orienteering: 'theme-picker', 'orient-world': 'orienteering', 'free-explore': 'theme-picker', 'fe-play': 'free-explore', 'play-circle': 'free-explore',
    'play-kit': 'theme-picker', 'playkit-holder': 'play-kit', 'play-session': 'theme-picker',
    'play-nav': 'play-session', 'play-arrive': 'play-session', 'play-scan': 'play-session', 'play-proof': 'play-session', 'play-lead': 'play-session',
    'play-sensor': 'play-session', 'journey-report': 'play-session', 'journey-settle': 'journey-report',
    // 俱乐部
    'club-detail': 'clubs', 'club-mine': 'clubs', 'club-create': 'clubs', notifications: 'clubs', 'notify-settings': 'notifications',
    'club-members': 'club-detail', 'club-roles': 'club-members', 'club-group-code': 'club-detail', 'club-badges': 'club-detail',
    'club-workbench': 'club-detail', 'club-customers': 'club-detail', 'club-customer-detail': 'club-customers', 'club-settlement': 'club-detail',
    'club-payout': 'club-settlement', 'club-event-ops': 'club-detail', 'club-topic-detail': 'club-detail', 'club-checkin': 'club-topic-detail',
    'club-topic-story': 'club-topic-detail', 'club-event': 'club-detail', 'club-calendar': 'club-detail', 'publish-activity': 'club-detail', report: 'club-detail',
    'club-director': 'club-workbench', 'club-live-board': 'club-director', 'club-edit': 'club-workbench', 'club-notify': 'club-workbench',
    'club-transfer': 'club-workbench', 'club-ai-plan': 'club-workbench', 'club-governance': 'club-workbench', 'club-join-requests': 'club-workbench',
    'club-enroll': 'club-workbench', 'play-merchant': 'club-director',
    // owner example: 俱乐部 → 俱乐部详情 → 队伍 → 队伍详情
    'my-teams': 'club-detail', 'team-detail': 'my-teams', 'team-join': 'my-teams', 'team-create': 'my-teams', 'team-invites': 'my-teams',
    // 帖文
    'post-detail': 'post-feed', 'post-compose': 'post-feed', 'friend-profile': 'post-feed', 'publish-topic': 'post-feed',
    'template-editor': 'publish-topic', 'publish-map': 'publish-topic', 'station-reveal': 'template-editor',
    // 发布 (模板)
    'template-detail': 'template', 'template-shelf': 'template-detail', 'topic-preview': 'template-shelf', 'topic-template-detail': 'topic-preview',
    'my-templates': 'template', 'game-import': 'my-templates', 'publish-template': 'my-templates', publishkit: 'template',
    'sc-merchant-home': 'template', 'sc-make': 'sc-merchant-home',
    // 频道
    'channel-chat': 'channel', 'dc-events': 'channel', 'dc-event': 'dc-events', 'dc-calendar': 'dc-events', 'dc-event-create': 'dc-events',
    'dc-channel-create': 'channel', 'dc-category-create': 'dc-channel-create', 'dc-server-create': 'channel', 'dc-join': 'dc-server-create',
    'dc-search': 'channel', 'im-new': 'channel', 'channel-create': 'im-new', 'scan-entry': 'im-new', 'ar-reveal': 'scan-entry',
    'im-list': 'channel', 'im-chat': 'channel', 'channel-info': 'channel-chat', 'dc-channel-settings': 'channel-chat', 'dc-roles': 'dc-channel-settings',
    'dc-role-edit': 'dc-roles', 'dc-server-profile': 'channel-chat', 'dc-notify': 'channel-chat',
    // 我的
    'profile-edit': 'me', crop: 'profile-edit', 'follow-list': 'me', 'ticket-wallet': 'me', 'ticket-detail': 'ticket-wallet',
    'order-list': 'me', 'order-detail': 'order-list', refund: 'order-detail', 'my-projects': 'me', 'project-detail': 'my-projects',
    'project-edit': 'project-detail', 'topic-pricing': 'project-detail', 'topic-pricing-partner': 'topic-pricing', earnings: 'project-detail',
    'income-detail': 'project-detail', 'earnings-analysis': 'earnings', 'withdraw-history': 'earnings', 'withdraw-apply': 'earnings',
    'published-coupons': 'project-detail', 'video-bounty': 'me', 'points-history': 'me', leaderboard: 'me', 'user-profile': 'leaderboard',
    'collection-book': 'me', 'sc-collection': 'collection-book', 'sc-item': 'sc-collection', 'sc-find': 'sc-item', 'p3-object-cards': 'collection-book',
    'impact-month': 'me', 'impact-memory': 'impact-month', 'roam-passport': 'me', badges: 'me', 'badge-3d': 'badges', growth: 'me', login: 'me',
    settings: 'me', about: 'settings', marketing: 'settings', privacy: 'settings', legal: 'settings', deregister: 'settings', 'report-list': 'settings',
    'report-detail': 'report-list', complaint: 'settings', appeal: 'settings', invite: 'settings', 'minor-mode': 'settings', 'age-gate': 'minor-mode',
    'guardian-auth': 'minor-mode', 'invoice-list': 'settings', 'invoice-detail': 'invoice-list', 'invoice-apply': 'invoice-list',
    'invoice-titles': 'invoice-list', 'invoice-title-edit': 'invoice-titles', 'my-likes': 'settings', 'widgets-gallery': 'settings',
    'address-list': 'settings', 'address-edit': 'address-list', 'social-privacy': 'privacy', 'privacy-nearby': 'privacy', 'blocked-users': 'privacy',
    'safety-share': 'privacy-nearby', 'info-guide': 'settings', 'info-detail': 'info-guide',
    'onb-hero': 'settings', 'onb-location': 'onb-hero', 'onb-stamp': 'onb-location', 'onb-account': 'onb-stamp',
    // retired 通行证 pages, kept for reference
    market: 'me', 'market-pass': 'market', 'market-pass-order': 'market', 'market-membership': 'market', 'market-library': 'market',
    'market-gift': 'market', 'pass-reveal': 'market-membership',
    // review-only pages (not part of the app)
    'whats-new-1218': '', 'popup-rules': '', 'design-direction': '', 'flow-map': '',
  };
  /* Redirect stubs: ids kept for old links whose content lives on another page (the mini-program had no such
     screen). Opening one opens the target in place — no blank page in the stack, and Back never lands on a stub. */
  P.aliases = { 'ticket-detail': 'ticket-wallet', publishkit: 'template' };
  /* How the person gets there, where it is not simply "a row on the parent" (flow map labels). */
  P.entryLabels = {
    notifications: ['俱乐部 · 右上角铃铛', 'Clubs · bell'], settings: ['我的 · 右上角齿轮', 'Me · gear'], 'city-picker': ['首页 · 城市按钮', 'Home · city button'],
    search: ['首页 · 搜索栏', 'Home · search bar'], login: ['任意页 · 未登录时', 'Any page · when signed out'], 'play-hub': ['漫游 · 继续游戏条', 'Roam · resume bar'],
    report: ['⋯ 菜单 · 举报', '⋯ menu · Report'], 'friend-profile': ['点头像', 'Tap an avatar'], 'post-compose': ['帖文 · ＋', 'Posts · +'],
    'poi-detail': ['地图点位', 'Map pin'], 'my-teams': ['俱乐部详情 · 队伍', 'Club detail · Teams'], 'team-detail': ['我的队伍 · 队伍行', 'My teams · team row'],
    'club-workbench': ['俱乐部详情 ⋯ · 管理', 'Club detail ⋯ · Manage'], 'club-director': ['俱乐部管理 · 导演台', 'Manage · Director'],
    'scan-entry': ['新消息 · 扫一扫', 'New message · Scan'], 'im-chat': ['消息 · 会话行 / 通知', 'Messages · thread / notification'],
    'dc-notify': ['频道 ⋯ · 通知', 'Channel ⋯ · Notifications'], 'channel-info': ['频道 · 标题', 'Channel · title'],
    'onb-hero': ['首次打开 / 设置 · 重看引导', 'First launch / Settings · replay'], 'checkout-success': ['支付完成后', 'After payment'],
  };
  P.parentOf = (id) => (Object.prototype.hasOwnProperty.call(P.parents, id) ? P.parents[id] : (P.pages[id] && P.pages[id].parent) || null);
  P.isRoot = (id) => Object.values(ROOTS).includes(id);
  /* root → … → id. A page missing from the table (or review-only) hangs under 首页. Cycles are cut. */
  P.chainOf = (id) => {
    const chain = [id]; let cur = id; const seen = new Set([id]);
    while (!P.isRoot(cur)) {
      const p = P.parentOf(cur);
      if (!p || seen.has(p) || !(P.pages[p] || P.isRoot(p))) { chain.unshift('home'); break; }
      chain.unshift(p); seen.add(p); cur = p;
    }
    return chain;
  };
  P.tabOf = (id) => { const r = P.chainOf(id)[0]; return Object.keys(ROOTS).find((k) => ROOTS[k] === r) || 'home'; };
  P.presentKind = (id) => { const d = P.pages[id]; if (!d) return 'push'; if (d.present) return d.present; if (P.isRoot(id)) return 'tab'; const n = typeof d.nav === 'function' ? null : d.nav; return n === false ? 'full' : 'push'; };

  /* ---------------- helpers for page modules ---------------- */
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  P.esc = esc;
  const attrs = (o) => Object.entries(o || {}).map(([k, v]) => ` data-${k}='${typeof v === 'string' ? esc(v) : esc(JSON.stringify(v))}'`).join('');
  P.ui.attrs = attrs;
  P.ui.skeleton = (kind) => {
    const k = kind || 'list';
    if (k === 'cards') return `<div class="pad gap12">${'<div class="sk" style="height:180px"></div>'.repeat(3)}</div>`;
    if (k === 'detail') return `<div class="sk" style="height:260px;border-radius:0"></div><div class="pad gap12" style="margin-top:16px"><div class="sk" style="height:28px;width:70%"></div><div class="sk" style="height:16px;width:50%"></div><div class="sk" style="height:120px"></div><div class="sk" style="height:120px"></div></div>`;
    if (k === 'profile') return `<div class="pad gap12"><div class="row"><div class="sk" style="width:74px;height:74px;border-radius:50%"></div><div class="gap8" style="flex:1"><div class="sk" style="height:22px;width:60%"></div><div class="sk" style="height:14px;width:40%"></div></div></div><div class="sk" style="height:52px"></div><div class="sk" style="height:140px"></div></div>`;
    return `<div class="gap12">${'<div class="row pad"><div class="sk" style="width:112px;height:70px"></div><div class="gap8" style="flex:1"><div class="sk" style="height:16px;width:80%"></div><div class="sk" style="height:12px;width:55%"></div></div></div>'.repeat(5)}</div>`;
  };
  function stateBox(icon, title, detail, action, extra) {
    return `<div class="state-box"><span class="ico">${P.icon(icon, 26)}</span><b>${esc(title)}</b>${detail ? `<p>${esc(detail)}</p>` : ''}${action ? `<button class="btn ${action.primary === false ? 'secondary' : 'primary'}"${attrs(action.on || { state: 'normal' })}>${esc(action.label)}</button>` : ''}${extra || ''}</div>`;
  }
  P.ui.empty = (o) => stateBox(o.icon || 'tray', o.title || '这里还没有内容', o.detail, o.action);
  /* cy-empty kind=empty: the two-layer illustration, not the tray glyph. */
  P.ui.artEmpty = (o) => {
    const lg = !o || o.lg !== false;
    const fill = !!(o && o.fill);
    return `<div class="cy-empty${lg ? ' cy-empty--lg' : ''}${fill ? ' cy-empty--fill' : ''}"><div class="cy-empty-art" aria-hidden="true"><img class="cy-empty-art__bg" src="assets/empty/empty_state_bg.svg" alt=""><img class="cy-empty-art__figure" src="assets/empty/empty_state_figure.svg" alt=""></div><b class="cy-empty-title">${esc((o && o.title) || '')}</b>${o && o.detail ? `<p class="cy-empty-sub">${esc(o.detail)}</p>` : ''}</div>`;
  };
  if (typeof document !== 'undefined' && !document.getElementById('cy-empty-art')) {
    const st = document.createElement('style');
    st.id = 'cy-empty-art';
    st.textContent = `.cy-empty{display:flex;flex-direction:column;align-items:center;justify-content:center;padding:20px 16px;text-align:center}.cy-empty--fill{flex:1;min-height:280px}.cy-empty-art{position:relative;width:180px;height:173px;margin-bottom:12px}.cy-empty--lg .cy-empty-art{width:260px;height:250px}.cy-empty-art__bg,.cy-empty-art__figure{position:absolute;object-fit:contain}.cy-empty-art__bg{left:0;top:0;width:100%;height:100%}.cy-empty-art__figure{left:21.17%;top:14%;width:57.8%;height:72%}.cy-empty-title{font:600 16px/1.4 var(--sys);color:var(--ink)}.cy-empty--lg .cy-empty-title{font-size:18px}.cy-empty-sub{margin:6px 0 0;font-size:13px;color:var(--ink3)}`;
    document.head.appendChild(st);
  }
  P.ui.error = (o) => stateBox((o && o.icon) || 'warn', (o && o.title) || '加载失败', (o && o.detail) || '网络开小差了，请稍后重试', { label: (o && o.label) || '重试', on: (o && o.on) || { busy: '', 'busy-then': { state: 'normal' } } });
  P.ui.signedOut = (o) => stateBox('person', (o && o.title) || '登录后查看', (o && o.detail) || '登录城瘾，同步你的票夹、俱乐部和城市印记', { label: '登录', on: { push: 'login' } });
  P.ui.noPermission = (o) => stateBox('lock', (o && o.title) || '暂无权限', (o && o.detail) || '这个页面只对成员开放', (o && o.action) || { label: '返回', on: { back: '' } });
  P.ui.offline = () => `<div class="banner err">${P.icon('wifioff', 16)}网络未连接，显示的是上次缓存的内容</div>`;
  /* Tabs follow the mini-program's cy-tabs, not the native segmented control (owner review 12-11).
     variant: 'fill' (equal-width, short 36px bar — default when the tabs switch panes), 'wide' (full-width bar),
     'plain' (big label, colour-only, roam), 'icon' (3D icon over label + short bar, template 主题/玩法),
     'segmented' (pill with inverse selection — default for form choices without panes).
     Items: strings, or {t, icon} for the icon variant. Markup keeps data-seg / .thumb / button[data-p] / .sel. */
  P.ui.seg = (items, sel, pane, opts) => {
    const o = typeof opts === 'string' ? { variant: opts } : (opts || {});
    const v = o.variant || (pane ? 'fill' : 'segmented');
    return `<div class="seg cyt cyt-${v}" role="tablist" data-seg${pane ? ` data-pane="${pane}"` : ''}><span class="thumb"></span>${items.map((it, i) => {
      const t = typeof it === 'string' ? it : it.t;
      const ic = typeof it === 'object' && it.icon ? `<img class="ti-ic" src="${esc(it.icon)}" alt="">` : '';
      return `<button role="tab" class="${i === (sel || 0) ? 'sel' : ''}" data-p="${i}">${ic}<span class="lb">${esc(t)}</span></button>`;
    }).join('')}</div>`;
  };
  P.ui.placeThumb = (seg, b) => {
    const thumb = seg.querySelector('.thumb'); if (!b || !thumb) return;
    const v = (seg.className.match(/cyt-(\w+)/) || [])[1];
    if (v === 'fill' || v === 'icon') { const w = v === 'icon' ? 24 : 36; thumb.style.left = (b.offsetLeft + b.offsetWidth / 2 - w / 2) + 'px'; thumb.style.width = w + 'px'; }
    else { thumb.style.left = b.offsetLeft + 'px'; thumb.style.width = b.offsetWidth + 'px'; }
  };
  P.ui.pane = (pane, i, html, sel) => `<div data-pane-for="${pane}" data-p="${i}"${i === (sel || 0) ? '' : ' hidden'}>${html}</div>`;
  P.ui.chips = (items, sel) => `<div class="chips">${items.map((t, i) => `<button class="${i === (sel || 0) ? 'sel' : ''}">${esc(t)}</button>`).join('')}</div>`;
  P.ui.cell = (o) => `<div class="cell${o.icon ? ' icon' : ''}${o.destructive ? ' destructive' : ''}"${attrs(o.on)}>${o.icon ? `<span class="ic"${o.tint ? ` style="background:${o.tint}"` : ''}>${P.icon(o.icon, 18)}</span>` : ''}<div class="tx"><b>${esc(o.title)}</b>${o.sub ? `<span>${esc(o.sub)}</span>` : ''}</div>${o.value != null ? `<span class="val">${esc(o.value)}</span>` : ''}${o.toggle != null ? `<button class="toggle${o.toggle ? ' on' : ''}" data-toggle aria-label="${esc(o.title)}"></button>` : ''}${o.chev === false || o.toggle != null ? '' : P.icon('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
  P.ui.group = (cells, title, foot) => `${title ? `<div class="group-title">${esc(title)}</div>` : ''}<div class="group">${cells.map(P.ui.cell).join('')}</div>${foot ? `<div class="group-foot">${esc(foot)}</div>` : ''}`;
  P.img = (name) => `assets/${name}`;

  /* ---------------- DOM shell ---------------- */
  const phone = document.getElementById('phone');
  const stackEl = document.getElementById('stack');
  const scrim = document.getElementById('scrim');
  const sheetEl = document.getElementById('sheet');
  const asheetEl = document.getElementById('asheet');
  const dialogEl = document.getElementById('dialog');
  const toastEl = document.getElementById('toast');
  const tabbar = document.getElementById('tabbar');
  // Threads: when the dock slides away on post pages, a single floating ＋ takes its place
  const dockPlus = document.createElement('button'); dockPlus.className = 'dock-plus'; dockPlus.dataset.push = 'post-compose'; dockPlus.setAttribute('aria-label', '发帖');
  dockPlus.innerHTML = '<svg width="26" height="26" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 5v14M5 12h14" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" fill="none"/></svg>';
  if (tabbar) tabbar.after(dockPlus);
  const left = document.getElementById('tab-left');
  const right = document.getElementById('tab-right');
  const avatar = document.getElementById('tab-avatar');

  let stack = []; // [{id, params, state, el}]
  let currentTab = 'home';
  let expanded = false;

  function ctxFor(entry) {
    return { state: entry.state, params: entry.params || {}, P, ui: P.ui, data: P.data, icon: P.icon, esc };
  }
  function navBar(def, ctx, isRoot) {
    const nav = typeof def.nav === 'function' ? def.nav(ctx) : def.nav;
    if (nav === false) return '';
    const n = nav || {};
    const backBtn = !isRoot && n.back !== false ? `<button class="glass-btn${n.clear ? '' : ' plain'}" data-back aria-label="返回">${P.icon('back', 21)}</button>` : '';
    const keepLeft = isRoot && n.keepLeft;
    const leftHtml = keepLeft ? n.left : isRoot ? '' : (n.left ? n.left : backBtn);
    const rightHtml = (isRoot && n.left && !keepLeft ? n.left : '') + (n.right || []).map((b) => typeof b === 'string' ? b : `<button class="glass-btn" aria-label="${esc(b.label || b.icon)}"${attrs(b.on)}>${b.icon ? P.icon(b.icon, 21) : ''}${b.text ? esc(b.text) : ''}</button>`).join('');
    const t = n.title !== undefined ? n.title : (def.title || '');
    return `<div class="nav${n.clear ? ' clear' : ''}"><div class="side">${leftHtml}</div><span class="t">${esc(t)}</span><div class="side r">${rightHtml}</div></div>`;
  }
  /* Large title (owner review 12-11): every page title starts big at the top-left and glides into the centred
     nav title as the page scrolls up. Pages opt out with large:false; hero pages (nav.clear) and nav:false skip it. */
  function wantsLarge(def, ctx) {
    if (def.large === false) return false;
    const nav = typeof def.nav === 'function' ? def.nav(ctx) : def.nav;
    if (nav === false || (nav && nav.clear)) return false;
    return true;
  }
  function ambient(def, ctx) {
    const bg = typeof def.bg === 'function' ? def.bg(ctx) : def.bg;
    if (bg && bg.indexOf('map:') === 0) return `<div class="amb" aria-hidden="true"><i class="map"><b style="background-image:url(${bg.slice(4)})"></b></i></div>`;
    return `<div class="amb" aria-hidden="true"><i class="${bg ? 'img' : ''}">${bg ? `<b style="background-image:url(${bg})"></b>` : ''}</i></div>`;
  }
  function bindHeroTitle(el, def) {
    const t = el.querySelector(':scope > .nav .t');
    const clear = el.querySelector(':scope > .nav.clear');
    let src = null, at = 200;
    const onScroll = () => {
      const y = el.scrollTop;
      el.classList.toggle('scrolled', y > 4);
      if (!clear || !t) return;
      if (!src) { src = el.querySelector('[data-hero-title]'); at = src ? Math.max(80, src.offsetTop - 70) : 200; if (!t.textContent.trim()) t.textContent = src ? src.textContent.trim() : (def.title || ''); }
      el.classList.toggle('hero-past', y > at);
    };
    el.addEventListener('scroll', onScroll, { passive: true });
  }
  function bindLargeTitle(el) {
    const navEl = el.querySelector(':scope > .nav');
    const lt = el.querySelector(':scope > .lt') || el.querySelector('.lt');
    const t = navEl && navEl.querySelector('.t');
    const onScroll = () => {
      const s = el.scrollTop;
      el.classList.toggle('scrolled', s > 4);
      if (!lt || !t) return;
      const D = 56; const p = Math.min(1, Math.max(0, s / D));
      const w = lt.offsetWidth; const h = lt.offsetHeight;
      const dx = (el.clientWidth / 2 - (lt.offsetLeft + w / 2)) * p;
      const yAtEnd = lt.offsetTop + h / 2 - D; // where its centre would sit at p = 1 without help
      const dy = (80 - yAtEnd) * p; // 80 = centre of the nav title line
      lt.style.transform = `translate(${dx}px,${dy}px) scale(${1 - 0.5 * p})`;
      lt.style.opacity = p < 0.92 ? '1' : String(Math.max(0, (1 - p) / 0.08));
      t.style.opacity = p < 0.92 ? '0' : '1';
    };
    if (lt && t) {
      el.classList.add('has-lt');
      if (!t.textContent.trim()) t.textContent = lt.textContent.trim();
      t.style.opacity = '0';
    }
    el.addEventListener('scroll', onScroll, { passive: true });
  }
  function render(entry, isRoot) {
    const def = P.pages[entry.id];
    if (!def) { toast('页面未完成：' + entry.id); return null; }
    const ctx = ctxFor(entry);
    const el = document.createElement('section');
    el.className = 'screen' + ((isRoot || def.tabbar) ? ' with-tab' : '');
    el.dataset.page = entry.id;
    let body;
    try { body = def.render(ctx); } catch (e) { body = `<div class="state-box"><b>渲染出错</b><p>${esc(e.message)}</p></div>`; console.error(e); }
    let lead = '';
    if (wantsLarge(def, ctx) && !/class="lt[ "]/.test(body)) {
      const nav = (typeof def.nav === 'function' ? def.nav(ctx) : def.nav) || {};
      const tt = nav.title !== undefined ? nav.title : def.title;
      if (tt) lead = `<div class="lt">${esc(tt)}</div>`;
    }
    el.innerHTML = ambient(def, ctx) + navBar(def, ctx, isRoot) + lead + body;
    el.classList.toggle('is-root', !!isRoot);
    // owner 12-12: a back button sits in a glass circle only over imagery; on a plain dark page it is a bare chevron
    const bb = el.querySelector(':scope > .nav [data-back]');
    if (bb && !bb.classList.contains('plain') && !def.bg && !el.querySelector('[data-hero-title], .hero, .cover, .pcard.hero, [class*="-hero"], [class*="hero-"]')) bb.classList.add('plain');
    let lastY = 0;
    el.addEventListener('scroll', () => {
      const y = el.scrollTop; const d = y - lastY;
      if (stack[stack.length - 1] && stack[stack.length - 1].el === el) {
        const hideAll = P.pages[stack[stack.length - 1].id].dockHide;
        if (d > 6 && y > 60) { tabbar.classList.add(hideAll ? 'gone' : 'mini'); if (expanded) setExpanded(false); }
        else if (d < -6 || y < 20) tabbar.classList.remove('mini', 'gone');
        { const pdef = P.pages[stack[stack.length - 1].id] || {}; const want = tabbar.classList.contains('gone') && stack[stack.length - 1].id !== 'post-compose';
          if (want && !dockPlus.classList.contains('on')) { [...dockPlus.attributes].forEach((at) => { if (at.name.startsWith('data-')) dockPlus.removeAttribute(at.name); }); const on = pdef.plus || { push: 'post-compose' }; Object.entries(on).forEach(([k, v]) => dockPlus.setAttribute('data-' + k, typeof v === 'string' ? v : JSON.stringify(v))); dockPlus.setAttribute('aria-label', pdef.plus ? '发布' : '发帖'); }
          dockPlus.classList.toggle('on', want); }
        dockPlus.classList.toggle('lift', stack[stack.length - 1].id === 'post-detail'); // clear the reply bar
      }
      lastY = y;
    }, { passive: true });
    if (wantsLarge(def, ctx)) bindLargeTitle(el); else bindHeroTitle(el, def);
    stagger(el); progressive(el); requestAnimationFrame(() => floorText(el));
    initControls(el);
    if (def.bind) { try { def.bind(el, ctx); } catch (e) { console.error(e); } }
    reserveDock(el);
    return el;
  }
  /* Agreement text is position:fixed against #stack (see proto.css), so it stays put while the page scrolls.
     Leave room under the last field so the dock never covers it. */
  function reserveDock(el) {
    const dock = el.querySelector('.dock-legal');
    if (!dock) { el.style.removeProperty('padding-bottom'); return; }
    const apply = () => {
      const h = dock.offsetHeight || 120;
      const base = el.classList.contains('with-tab') ? 170 : 20;
      el.style.paddingBottom = (base + h) + 'px';
    };
    apply();
    requestAnimationFrame(apply);
  }
  /* motion: list items rise in with a short stagger (Threads/Discord feel); reduced-motion skips via CSS */
  function floorText(root) {
    if (!root.isConnected) return;
    root.querySelectorAll('*').forEach((n) => { if (!n.firstChild || n.childElementCount === n.childNodes.length) return; const f = parseFloat(getComputedStyle(n).fontSize); if (f && f < 12) n.style.fontSize = '12px'; });
  }
  P.floorText = floorText;
  function progressive(root) {
    root.querySelectorAll('.pcard').forEach((c) => { if (!c.querySelector(':scope > .pb')) c.insertAdjacentHTML('beforeend', '<i class="pb" aria-hidden="true"><i></i><i></i><i></i><i></i></i>'); });
  }
  P.ui.progressive = progressive;
  function stagger(root) {
    const items = root.querySelectorAll(':scope > .card, :scope > .lrow, :scope > .pcard, :scope > .group, :scope > .th-post, [data-pane-for] > .card, [data-pane-for] > .pcard, [data-pane-for] > .lrow, [data-pane-for] > .th-post');
    let i = 0;
    items.forEach((n) => { if (i > 9) return; n.classList.add('rise'); n.style.animationDelay = (0.04 * i++) + 's'; });
  }
  function initControls(root) {
    root.querySelectorAll('[data-seg]').forEach((seg) => {
      const thumb = seg.querySelector('.thumb');
      const btns = [...seg.querySelectorAll('button')];
      const place = (b) => { if (!b || !thumb) return; P.ui.placeThumb(seg, b); };
      btns.forEach((b) => b.addEventListener('click', () => {
        btns.forEach((x) => x.classList.toggle('sel', x === b));
        place(b);
        const pane = seg.dataset.pane;
        if (pane) root.querySelectorAll(`[data-pane-for="${pane}"]`).forEach((d) => { d.hidden = d.dataset.p !== b.dataset.p; });
      }));
      requestAnimationFrame(() => place(seg.querySelector('.sel') || btns[0]));
    });
    root.querySelectorAll('.chips').forEach((c) => c.addEventListener('click', (e) => {
      const b = e.target.closest('button'); if (!b) return;
      c.querySelectorAll('button').forEach((x) => x.classList.toggle('sel', x === b));
    }));
  }

  /* ---------------- navigation ---------------- */
  /* #/<id>?state=…&sheet=…&via=a,b — via is written only when the stack the person walked differs from the canonical
     chain (P.parents), so a copied link reopens exactly what they saw. */
  function hashFor(entry, sheet) {
    const q = [];
    if (entry.state && entry.state !== 'normal') q.push('state=' + entry.state);
    if (sheet) q.push('sheet=' + sheet);
    const walked = stack.slice(0, -1).map((e) => e.id); const canon = P.chainOf(entry.id).slice(0, -1);
    if (stack[stack.length - 1] === entry && walked.length && walked.join(',') !== canon.join(',')) q.push('via=' + walked.join(','));
    return '#/' + entry.id + (q.length ? '?' + q.join('&') : '');
  }
  function syncHash() {
    const top = stack[stack.length - 1]; if (!top) return;
    const sn = sheetEl.classList.contains('on') ? sheetEl.dataset.sheetName || '' : '';
    history.replaceState(null, '', /^__page:/.test(sn) ? '#/' + sn.slice(7) : hashFor(top, sn && !/^__/.test(sn) ? sn : ''));
    refreshPanel();
  }
  function parseHash(h) {
    const m = String(h || '').match(/^#\/([\w-]+)(?:\?(.*))?$/); if (!m) return null;
    const q = {}; (m[2] || '').split('&').forEach((kv) => { const [k, v] = kv.split('='); if (k) q[k] = decodeURIComponent(v || ''); });
    return { id: m[1], state: q.state || 'normal', sheet: q.sheet || '', via: q.via ? q.via.split(',').filter(Boolean) : null, cover: 'cover' in q };
  }
  P.parseHash = parseHash;
  function updateTabbar() {
    tabbar.classList.remove('mini', 'gone');
    dockPlus.classList.remove('on');
    tabbar.classList.toggle('pushed', stack.length > 1);
    const homeHero = currentTab === 'home' && stack.length === 1 && !(stack[0].el && stack[0].el.classList.contains('in-feed'));
    tabbar.classList.toggle('mp-off', !['home', 'roam'].includes(currentTab) || stack.length > 1 || homeHero); // 继续游戏: 漫游, and 首页 only once scrolled into the feed
    const top = stack[stack.length - 1];
    const def = top && P.pages[top.id];
    const hide = stack.length > 1 && !(def && def.tabbar);
    tabbar.classList.toggle('hide', hide);
    document.querySelectorAll('.ti').forEach((b) => b.classList.toggle('sel', b.dataset.tab === currentTab));
    avatar.classList.toggle('sel', currentTab === 'me');
    requestAnimationFrame(() => P.placeLens && P.placeLens(true));
  }
  function setExpanded(v) { expanded = v; tabbar.classList.toggle('expanded', v); avatar.setAttribute('aria-expanded', String(v)); if (v) tabbar.classList.remove('mini'); }
  function switchTab(tab, opts) {
    const id = ROOTS[tab] || tab;
    currentTab = Object.keys(ROOTS).find((k) => ROOTS[k] === id) || tab;
    if (['home', 'roam', 'clubs', 'posts'].includes(currentTab)) setExpanded(false);
    const entry = { id, params: (opts && opts.params) || {}, state: (opts && opts.state) || 'normal' };
    const el = render(entry, true); if (!el) return;
    // smooth cross-fade between tabs (no blank flash): old screens fade + sink while the new one rises in
    const old = [...stackEl.children];
    old.forEach((o) => { o.classList.add('out'); setTimeout(() => o.remove(), 360); });
    el.classList.add('fade'); stackEl.appendChild(el); entry.el = el;
    requestAnimationFrame(() => requestAnimationFrame(() => el.classList.remove('fade')));
    stack = [entry];
    updateTabbar(); syncHash();
  }
  /* Page transitions (owner refs 12-11, Trip Way): when a page is opened from a card, the new page grows out of that
     card's rectangle (clip + scale) on a jelly spring that overshoots and settles; back shrinks it into the card.
     Without an origin card it slides in from the right with a soft wobble. */
  let lastOrigin = null;
  P.setOrigin = (el) => { lastOrigin = el && el.getBoundingClientRect ? el : null; };
  const reduce = () => phone.classList.contains('reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); // also honours the review panel toggle
  function originRect(el) {
    const pr = phone.getBoundingClientRect(); const r = el.getBoundingClientRect(); const z = pr.width / phone.offsetWidth || 1;
    return { t: (r.top - pr.top) / z, l: (r.left - pr.left) / z, b: (pr.bottom - r.bottom) / z, r: (pr.right - r.right) / z, w: r.width / z, h: r.height / z };
  }
  function push(id, params, state, opts) {
    if (P.aliases[id]) { const al = P.aliases[id]; if (stack.some((e) => e.id === al)) { if (stack[stack.length - 1].id !== al) popTo(al); return; } id = al; state = 'normal'; }
    if (!P.pages[id]) { toast('页面未完成：' + id); return; }
    if (P.isRoot(id)) { switchTab(Object.keys(ROOTS).find((k) => ROOTS[k] === id), { state, params }); return; }
    // a page declared as a pop-up opens over whatever presents it (HIG: the parent stays visible behind)
    const pk = P.pages[id].present;
    if (pk === 'sheet' || pk === 'cover') { lastOrigin = null; openSheet('__page:' + id, false, pk === 'cover', false, { params: params || {}, state: state || 'normal' }); return; }
    const entry = { id, params: params || {}, state: state || 'normal' };
    const el = render(entry, false); if (!el) return;
    const prev = stack[stack.length - 1];
    if (opts && opts.instant) { // building a deep-linked stack: no motion, the page below simply sits under
      lastOrigin = null; stackEl.appendChild(el); entry.el = el; if (prev) prev.el.classList.add('under'); stack.push(entry);
      if (!opts.quiet) { updateTabbar(); syncHash(); }
      return;
    }
    const origin = lastOrigin && lastOrigin.isConnected && lastOrigin.closest('.pcard,.card,.lrow,.th-post,.ticket,.club-card,[data-zoom]') ? lastOrigin.closest('.pcard,.card,.lrow,.th-post,.ticket,.club-card,[data-zoom]') : null;
    lastOrigin = null;
    stackEl.appendChild(el); entry.el = el;
    if (origin && !reduce() && el.animate) {
      const o = originRect(origin); entry.origin = origin;
      // kept on the entry so a Back mid-flight can catch the zoom and run it backwards from where it is (interruptible)
      const za = el.animate([
        { clipPath: `inset(${o.t}px ${o.r}px ${o.b}px ${o.l}px round 20px)` },
        { clipPath: 'inset(0px 0px 0px 0px round 0px)' },
      ], { duration: 400, easing: 'cubic-bezier(.22,.8,.2,1)' });
      const ca = [...el.children].filter((ch) => !ch.classList.contains('amb')).map((ch) => ch.animate([{ opacity: 0 }, { opacity: 0, offset: 0.55 }, { opacity: 1 }], { duration: 560, easing: 'ease-out' }));
      const pa = prev ? prev.el.animate([{ transform: 'none', filter: 'brightness(1)' }, { transform: 'scale(.94)', filter: 'brightness(.55)' }], { duration: 520, easing: 'cubic-bezier(.2,.9,.25,1)', fill: 'forwards' }) : null;
      if (pa) pa.onfinish = function () { this.cancel(); if (!entry.caught) prev.el.classList.add('under', 'zoomed'); };
      entry.zoom = { za, ca, pa };
    } else {
      el.classList.add('enter');
      requestAnimationFrame(() => requestAnimationFrame(() => { el.classList.remove('enter'); el.classList.add('jelly'); setTimeout(() => el.classList.remove('jelly'), 700); if (prev) prev.el.classList.add('under'); }));
    }
    stack.push(entry);
    updateTabbar(); syncHash();
  }
  function pop() {
    if (stack.length < 2) return;
    const top = stack.pop(); const prev = stack[stack.length - 1];
    if (top.zoom && top.zoom.za.playState === 'running') { // caught mid-open: reverse from the current frame
      top.caught = true; const { za, ca, pa } = top.zoom;
      za.onfinish = () => top.el.remove(); za.reverse(); ca.forEach((a) => a.reverse());
      if (pa) { pa.onfinish = function () { this.cancel(); }; pa.reverse(); }
      prev.el.classList.remove('under', 'zoomed');
      updateTabbar(); syncHash(); return;
    }
    if (top.origin && top.origin.isConnected && !reduce() && top.el.animate) {
      const o = originRect(top.origin);
      prev.el.classList.remove('under', 'zoomed');
      prev.el.animate([{ transform: 'scale(.94)', filter: 'brightness(.55)' }, { transform: 'none', filter: 'brightness(1)' }], { duration: 480, easing: 'cubic-bezier(.2,.9,.25,1)' });
      top.el.style.overflow = 'hidden';
      [...top.el.children].forEach((ch) => { if (!ch.classList.contains('amb')) ch.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 60, fill: 'forwards' }); });
      const dip = o.h * 0.04;
      top.el.animate([
        { clipPath: 'inset(0px 0px 0px 0px round 0px)', opacity: 1 },
        { clipPath: `inset(${o.t}px ${o.r}px ${o.b + dip}px ${o.l}px round 20px)`, opacity: 1, offset: 0.62 },
        { clipPath: `inset(${o.t}px ${o.r}px ${o.b}px ${o.l}px round 20px)`, opacity: 1, offset: 0.85 },
        { clipPath: `inset(${o.t}px ${o.r}px ${o.b}px ${o.l}px round 20px)`, opacity: 0 },
      ], { duration: 420, easing: 'cubic-bezier(.3,.7,.3,1)', fill: 'forwards' }).onfinish = () => top.el.remove();
      top.origin.animate([{ transform: 'scale(.96)' }, { transform: 'scale(1.03)' }, { transform: 'none' }], { duration: 520, delay: 300, easing: 'cubic-bezier(.3,1.4,.5,1)' });
    } else {
      top.el.classList.add('leave'); prev.el.classList.remove('under', 'zoomed');
      setTimeout(() => top.el.remove(), 420);
    }
    updateTabbar(); syncHash();
  }
  function setState(state) {
    const top = stack[stack.length - 1]; if (!top) return;
    top.state = state;
    const el = render(top, stack.length === 1); if (!el) return;
    const prev = top.el; const y = prev.scrollTop;
    el.classList.add('xfade'); stackEl.insertBefore(el, prev.nextSibling); top.el = el;
    el.scrollTop = Math.min(y, 40);
    requestAnimationFrame(() => requestAnimationFrame(() => el.classList.remove('xfade')));
    prev.classList.add('out'); setTimeout(() => prev.remove(), 300);
    syncHash();
  }
  /* Open a page with its real stack: tab root → … → parent (instant) → page (animated push, or the pop-up over its
     parent). via overrides the canonical chain with the stack the person actually walked. */
  function open(id, o) {
    o = o || {};
    if (P.aliases[id]) { id = P.aliases[id]; o = Object.assign({}, o, { state: 'normal' }); }
    if (!P.pages[id]) { toast('页面未完成：' + id); return; }
    closeOverlays();
    let chain = o.via && o.via.length ? o.via.filter((x) => P.pages[x]).concat([id]) : P.chainOf(id);
    if (!P.isRoot(chain[0])) chain = P.chainOf(chain[0]).slice(0, -1).concat(chain);
    const root = chain[0]; const tab = Object.keys(ROOTS).find((k) => ROOTS[k] === root) || 'home';
    const target = chain[chain.length - 1];
    const sheetOver = o.sheet || '';
    if (chain.length === 1) { switchTab(tab, { state: o.state }); if (sheetOver) openLater(sheetOver, o.cover); return; }
    switchTab(tab);
    const mids = chain.slice(1, -1);
    mids.forEach((x) => push(x, {}, 'normal', { instant: true, quiet: true }));
    const pk = P.pages[target].present;
    if (o.animate === false || (pk !== 'sheet' && pk !== 'cover' && !o.animate)) push(target, o.params || {}, o.state || 'normal', { instant: true });
    else push(target, o.params || {}, o.state || 'normal');
    updateTabbar(); syncHash();
    if (sheetOver) openLater(sheetOver, o.cover);
  }
  // ?sheet= from a link: a page state may open that pop-up itself (e.g. my-teams?state=invite-open) — never twice
  function openLater(name, cover) { setTimeout(() => { if (!sheetEl.classList.contains('on') && !asheetEl.classList.contains('on') && !dialogEl.classList.contains('on')) openSheet(name, false, !!cover); }, 1100); }
  /* Pop back to an entry already on the stack (used when a link targets a page the person came from). */
  function popTo(id) { const i = stack.map((e) => e.id).lastIndexOf(id); if (i < 0) return false; while (stack.length - 1 > i + 1) { const t = stack.pop(); t.el.remove(); } if (stack.length - 1 > i) pop(); return true; }
  P.nav = { push, pop, switchTab, setState, open, popTo, stack: () => stack.map((e) => ({ id: e.id, state: e.state, params: e.params })), tab: () => currentTab };

  /* Notification banner (iOS push style): slides down under the island; tapping runs its action over the page the
     person is on (e.g. a team invitation sheet), swipe up or wait 5 s to dismiss.
     P.notify({ title, body, icon|img, app, on: { sheet: 'teamInviteCard' } }) */
  const banner = document.createElement('div'); banner.className = 'nf-banner'; banner.setAttribute('role', 'status'); phone.appendChild(banner);
  { const st = document.createElement('style'); st.textContent = '.nf-banner{position:absolute;left:10px;right:10px;top:54px;z-index:80;display:flex;gap:10px;align-items:center;padding:11px 14px;border-radius:22px;background:rgba(40,40,44,.72);-webkit-backdrop-filter:blur(24px) saturate(1.6);backdrop-filter:blur(24px) saturate(1.6);color:#fff;box-shadow:0 10px 30px rgba(0,0,0,.35);transform:translateY(-140%);opacity:0;transition:transform .5s cubic-bezier(.2,1.2,.3,1),opacity .3s;cursor:pointer}.nf-banner.on{transform:none;opacity:1}.nf-banner .nf-ic{width:38px;height:38px;border-radius:10px;flex:none;display:grid;place-items:center;background:#C8102E;overflow:hidden}.nf-banner .nf-ic img{width:100%;height:100%;object-fit:cover}.nf-banner .nf-tx{flex:1;min-width:0}.nf-banner .nf-tx small{display:flex;justify-content:space-between;font-size:12px;opacity:.6}.nf-banner .nf-tx b{display:block;font-size:15px;line-height:1.3}.nf-banner .nf-tx span{display:block;font-size:14px;line-height:1.3;opacity:.85;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.reduce-motion .nf-banner{transition:opacity .2s}'; document.head.appendChild(st); }
  let nfT; let nfOn = null; let nfY = null;
  P.notify = (cfg) => {
    nfOn = cfg.on || null;
    const ic = cfg.img ? `<img src="${esc(cfg.img)}" alt="">` : P.icon(cfg.icon || 'logo', 22);
    banner.innerHTML = `<span class="nf-ic">${ic}</span><span class="nf-tx"><small><em style="font-style:normal">${esc(cfg.app || '城瘾')}</em><em style="font-style:normal">${esc(cfg.when || '现在')}</em></small><b>${esc(cfg.title || '')}</b>${cfg.body ? `<span>${esc(cfg.body)}</span>` : ''}</span>`;
    banner.classList.remove('on'); void banner.offsetWidth; banner.classList.add('on'); P.haptic && P.haptic('light');
    clearTimeout(nfT); nfT = setTimeout(() => banner.classList.remove('on'), cfg.stay || 5000);
  };
  banner.addEventListener('pointerdown', (e) => { nfY = e.clientY; });
  banner.addEventListener('pointerup', (e) => { if (nfY != null && nfY - e.clientY > 20) { banner.classList.remove('on'); nfY = null; } });
  banner.addEventListener('click', (e) => { e.stopPropagation(); banner.classList.remove('on'); clearTimeout(nfT); if (nfOn) run(Object.assign({}, nfOn), null); });

  /* ---- Physics (design standards P0 #1): one spring integrator for everything that settles.
     response = seconds for one period, damping = 1 critically damped (<1 bounces), v0 in units/second.
     Returns a handle; stop() freezes it where it is so a new gesture can grab it mid-flight. */
  P.spring = function ({ from, to, v0 = 0, response = 0.34, damping = 0.86, onUpdate, onDone }) {
    const k = Math.pow(2 * Math.PI / response, 2), c = 4 * Math.PI * damping / response;
    let x = from, v = v0, last = performance.now(), raf = 0, live = true;
    if (phone.classList.contains('reduce-motion')) { onUpdate && onUpdate(to, 0); onDone && onDone(); return { stop() {}, get value() { return to; } }; }
    const step = (now) => {
      if (!live) return; let dt = Math.min(0.032, (now - last) / 1000); last = now;
      while (dt > 0) { const h = Math.min(dt, 1 / 240); const a = -k * (x - to) - c * v; v += a * h; x += v * h; dt -= h; }
      onUpdate && onUpdate(x, v);
      if (Math.abs(x - to) < 0.3 && Math.abs(v) < 4) { live = false; onUpdate && onUpdate(to, 0); onDone && onDone(); return; }
      raf = requestAnimationFrame(step);
    };
    raf = requestAnimationFrame(step);
    return { stop() { live = false; cancelAnimationFrame(raf); }, get value() { return x; }, get velocity() { return v; } };
  };

  /* Interactive edge swipe back (P0 #2, #3): tracks the finger 1:1, settles with a spring that starts at the
     finger's release velocity, can be grabbed again mid-settle, and a page opened from a card shrinks back into it. */
  (function edgeSwipe() {
    let g = null; let eatClick = 0; let settling = null;
    const st = document.createElement('style'); st.textContent = '#stack>.screen{touch-action:pan-y}'; document.head.appendChild(st);
    const W = () => phone.offsetWidth;
    const paint = (s, dx) => {
      const p = Math.max(0, Math.min(1, dx / W()));
      if (s.card) { // shrink toward the card it came from
        const o = s.card; const t = o.t * p, r = o.r * p, b = o.b * p, l = o.l * p, rad = 20 * p;
        s.top.el.style.clipPath = `inset(${t}px ${r}px ${b}px ${l}px round ${rad}px)`;
        s.top.el.style.transform = `translateX(${dx * 0.12}px)`;
        [...s.top.el.children].forEach((ch) => { if (!ch.classList.contains('amb')) ch.style.opacity = String(Math.max(0, 1 - p * 1.8)); });
        s.prev.el.style.transform = `scale(${0.94 + 0.06 * p})`; s.prev.el.style.filter = `brightness(${0.55 + 0.45 * p})`;
      } else {
        s.top.el.style.transform = `translateX(${dx}px)`;
        s.prev.el.style.transform = `translateX(${-30 * (1 - p)}%)`; s.prev.el.style.filter = `brightness(${0.8 + 0.2 * p})`;
      }
    };
    const clear = (el) => { ['transition', 'transform', 'filter', 'boxShadow', 'clipPath'].forEach((k) => { el.style[k] = ''; }); [...el.children].forEach((ch) => { ch.style.opacity = ''; }); };
    phone.addEventListener('pointerdown', (e) => {
      if (stack.length < 2 || (e.button && e.button > 0)) return;
      const pr = phone.getBoundingClientRect(); const z = pr.width / phone.offsetWidth || 1;
      if (settling && settling.s) { // grab it mid-flight
        settling.h.stop(); const s = settling.s; settling = null; g = Object.assign(s, { id: e.pointerId, x0: e.clientX - s.dx * z, z, pts: [[e.timeStamp, s.dx]], on: true }); return;
      }
      if ((e.clientX - pr.left) / z > 24) return;
      if (document.querySelector('.sheet.on,.dialog.on,.asheet.on,#ctx.on,.ctx.on,.feh')) return;
      const top = stack[stack.length - 1]; const prev = stack[stack.length - 2];
      if (!top || !prev || (top.zoom && top.zoom.za.playState === 'running')) return;
      const card = top.origin && top.origin.isConnected && !reduce() ? originRect(top.origin) : null;
      g = { id: e.pointerId, x0: e.clientX, z, top, prev, card, dx: 0, pts: [[e.timeStamp, 0]], on: false };
    }, true);
    window.addEventListener('pointermove', (e) => {
      if (!g || e.pointerId !== g.id) return;
      const raw = (e.clientX - g.x0) / g.z; const dx = raw < 0 ? raw / 3 : raw; // rubber-band past the start
      if (!g.on) { if (dx < 8) return; g.on = true; }
      if (!g.started) { g.started = true; [g.top.el, g.prev.el].forEach((el) => { el.style.transition = 'none'; }); g.prev.el.classList.remove('zoomed'); if (!g.card) g.top.el.style.boxShadow = '-14px 0 34px rgba(0,0,0,.5)'; g.top.el.style.overflow = 'hidden'; }
      g.dx = Math.max(-40, dx); g.pts.push([e.timeStamp, g.dx]); if (g.pts.length > 6) g.pts.shift();
      paint(g, g.dx);
    }, { passive: true });
    const end = (e) => {
      if (!g || e.pointerId !== g.id) return; const s = g; g = null; if (!s.on) return;
      eatClick = Date.now();
      const a = s.pts[0]; const b = s.pts[s.pts.length - 1]; const v = (b[1] - a[1]) / Math.max(1, b[0] - a[0]) * 1000; // px/s
      const projected = s.dx + v * 0.2; // where the finger was heading
      const go = projected > W() * 0.5;
      if (P.haptic) P.haptic(go ? 'light' : 'selection');
      const h = P.spring({ from: s.dx, to: go ? W() : 0, v0: v, response: go ? 0.32 : 0.36, damping: go ? 1 : 0.84,
        onUpdate: (x) => { s.dx = x; paint(s, x); },
        onDone: () => { settling = null;
          if (go) { const i = stack.indexOf(s.top); if (i >= 0) stack.splice(i, 1); s.top.el.remove(); s.prev.el.classList.remove('under', 'zoomed'); clear(s.prev.el); if (s.card && s.top.origin) s.top.origin.animate([{ transform: 'scale(.96)' }, { transform: 'scale(1.03)' }, { transform: 'none' }], { duration: 420, easing: 'cubic-bezier(.3,1.4,.5,1)' }); updateTabbar(); syncHash(); }
          else { clear(s.top.el); clear(s.prev.el); s.top.el.style.overflow = ''; }
        } });
      settling = { h, s };
    };
    window.addEventListener('pointerup', end); window.addEventListener('pointercancel', end);
    phone.addEventListener('click', (e) => { if (Date.now() - eatClick < 250) { e.stopPropagation(); e.preventDefault(); } }, true);
  })();

  /* Sheet drag (P0 #4): grab the grabber or the header and the sheet follows 1:1; release snaps by projected position
     to large / medium / dismissed; above large it rubber-bands; the scrim fades with it. */
  (function sheetDrag() {
    let d = null;
    sheetEl.addEventListener('pointerdown', (e) => {
      if (!sheetEl.classList.contains('on') || sheetEl.classList.contains('pop')) return;
      const handle = e.target.closest('.grab, h4, .tall-hd, .tall-title, .topic-template-pt-eh, .topic-template-fabu-sheethd, .tt-eh');
      const scroller = sheetEl.querySelector(':scope > .dock-scroll') || sheetEl;
      const atTop = scroller.scrollTop <= 0 && !e.target.closest('input,textarea,button,a,[data-dnd-grab],.dock-legal');
      if (!handle && !atTop) return;
      d = { y0: e.clientY, z: phone.getBoundingClientRect().height / phone.offsetHeight || 1, dy: 0, pts: [[e.timeStamp, 0]], on: false, h: sheetEl.offsetHeight, tall: sheetEl.classList.contains('tall') };
    });
    // the page behind follows the drag: card stack eases back to full size as the sheet goes down
    const follow = (y, h) => { const p = Math.max(0, Math.min(1, 1 - Math.max(0, y) / h)); scrim.style.opacity = String(p); phone.style.setProperty('--tp', String(p)); };
    window.addEventListener('pointermove', (e) => {
      if (!d) return; const raw = (e.clientY - d.y0) / d.z;
      if (!d.on) { if (Math.abs(raw) < 6) return; d.on = true; sheetEl.style.transition = 'none'; phone.classList.add('tall-drag'); }
      d.dy = raw < 0 ? -Math.pow(-raw, 0.7) : raw; // 1:1 down, rubber-band up
      d.pts.push([e.timeStamp, d.dy]); if (d.pts.length > 6) d.pts.shift();
      sheetEl.style.transform = `translateY(${d.dy}px)`; follow(d.dy, d.h);
    }, { passive: true });
    const up = () => {
      if (!d) return; const s = d; d = null; if (!s.on) return;
      const a = s.pts[0], b = s.pts[s.pts.length - 1]; const v = (b[1] - a[1]) / Math.max(1, b[0] - a[0]) * 1000;
      const proj = s.dy + v * 0.2;
      const finish = () => { sheetEl.style.transition = ''; sheetEl.style.transform = ''; scrim.style.opacity = ''; phone.style.removeProperty('--tp'); phone.classList.remove('tall-drag'); };
      // tall: past 25% of its height, or a downward flick, dismisses (Apple large detent); medium keeps 45%
      const gone = s.tall ? (s.dy > s.h * 0.25 || (v > 700 && s.dy > 12)) : proj > s.h * 0.45;
      if (gone && sheetEl.dataset.dirty) { P.spring({ from: s.dy, to: 0, v0: v, response: 0.34, damping: 0.82, onUpdate: (y) => { sheetEl.style.transform = `translateY(${y}px)`; follow(y, s.h); }, onDone: finish }); confirmDiscard(); return; }
      if (gone) { if (P.haptic) P.haptic('light'); P.spring({ from: s.dy, to: s.h + 40, v0: v, response: 0.3, damping: 1, onUpdate: (y) => { sheetEl.style.transform = `translateY(${y}px)`; follow(y, s.h); }, onDone: () => { closeTop(true); setTimeout(finish, 60); } }); return; }
      if (proj < -40 && !sheetEl.classList.contains('full') && !sheetEl.classList.contains('large')) { sheetEl.classList.add('large'); if (P.haptic) P.haptic('selection'); }
      P.spring({ from: s.dy, to: 0, v0: v, response: 0.34, damping: 0.82, onUpdate: (y) => { sheetEl.style.transform = `translateY(${y}px)`; follow(y, s.h); }, onDone: finish });
    };
    window.addEventListener('pointerup', up); window.addEventListener('pointercancel', up);
  })();

  /* Haptics (P0 #6): one vocabulary, mapped 1:1 to UIKit generators in the native build. The browser can't vibrate on
     iOS, so the prototype shows each haptic as a small cue under the phone for review. */
  (function haptics() {
    const MAP = { selection: 'UISelectionFeedbackGenerator', light: 'UIImpactFeedbackGenerator(.light)', medium: 'UIImpactFeedbackGenerator(.medium)', rigid: 'UIImpactFeedbackGenerator(.rigid)', heavy: 'UIImpactFeedbackGenerator(.heavy)', success: 'UINotificationFeedbackGenerator(.success)', warning: 'UINotificationFeedbackGenerator(.warning)', error: 'UINotificationFeedbackGenerator(.error)' };
    const PAT = { selection: 6, light: 10, medium: 16, rigid: 22, heavy: 30, success: [10, 40, 14], warning: [18, 50, 18], error: [24, 40, 24, 40, 24] };
    const cue = document.createElement('div'); cue.className = 'hap-cue'; cue.setAttribute('aria-hidden', 'true'); phone.appendChild(cue);
    let t;
    P.haptic = (name) => {
      const n = MAP[name] ? name : 'light';
      try { if (navigator.vibrate) navigator.vibrate(PAT[n]); } catch (e) { /* not supported on iOS Safari */ }
      cue.textContent = '◉ ' + n; cue.classList.remove('on'); void cue.offsetWidth; cue.classList.add('on'); clearTimeout(t); t = setTimeout(() => cue.classList.remove('on'), 900);
    };
    P.haptic.map = MAP;
    // the shared controls speak the vocabulary
    phone.addEventListener('click', (e) => {
      if (e.target.closest('.ti, [data-seg] button, .tgtabs button, .stepper button, .chips .chip, [role="radio"], [role="tab"]')) P.haptic('selection');
      else if (e.target.closest('[aria-label*="赞"], .like, .th2-like, [data-like], [aria-label*="收藏"], [aria-label*="感兴趣"]')) P.haptic('light');
      else if (e.target.closest('.rv-btn.danger, .btn.danger')) P.haptic('warning');
    }, true);
  })();

  /* ---------------- overlays ---------------- */
  /* Sheets (owner refs 12-11): clear glass, resizable medium ↔ large detents, layered (a sheet opened from a sheet
     pushes the first one back, scaled), and a full-screen cover type. closeOverlays() closes everything;
     data-close / scrim tap closes only the top layer. */
  const sheetStack = []; // ghost layers holding the moved DOM of covered sheets
  /* Pop-ups v3 (owner 12-18, Apple HIG modality / sheets / alerts / action sheets). Every pop-up is one of six types:
     A alert (openDialog) · B action sheet (openActionSheet) · C medium sheet · D tall sheet (large detent only)
     · E full-screen cover · F push (a page, not a pop-up). presentAs() below is the one place that picks C vs D. */
  P.popupTypes = { A: '居中提醒', B: '操作菜单', C: '中等弹层', D: '高弹层', E: '全屏覆盖', F: '推入页面' };
  // iOS card stack: while a tall sheet (or a medium sheet dragged to large) is up, the page behind scales back
  function syncStack() {
    const up = sheetEl.classList.contains('on') && !sheetEl.classList.contains('cover') && !sheetEl.classList.contains('pop') && (sheetEl.classList.contains('tall') || sheetEl.classList.contains('large'));
    phone.classList.toggle('tall-on', up);
  }
  new MutationObserver(syncStack).observe(sheetEl, { attributes: true, attributeFilter: ['class'] });
  function closeOverlays() {
    sheetStack.splice(0).forEach((g) => g.remove());
    scrim.classList.remove('on'); sheetEl.classList.remove('on', 'full', 'tall', 'collapsed', 'cover', 'large', 'pop', 'pick', 'verify', 'has-dock'); delete sheetEl.dataset.dirty; sheetEl.style.removeProperty('--ct'); asheetEl.classList.remove('on'); dialogEl.classList.remove('on'); statusPop.classList.remove('on');
    if (stack.length) syncHash();
  }
  // Unsaved input: swiping or × first asks (HIG sheets: "confirm before discarding changes")
  function confirmDiscard() {
    openActionSheet({ items: [{ t: '放弃修改', destructive: true, discard: '' }, { t: '保存草稿', draft: '' }], cancel: '继续编辑' });
  }
  P.confirmDiscard = confirmDiscard;
  function closeTop(force) {
    if (dialogEl.classList.contains('on') || asheetEl.classList.contains('on')) { dialogEl.classList.remove('on'); asheetEl.classList.remove('on'); if (!sheetEl.classList.contains('on')) scrim.classList.remove('on'); return; }
    if (!force && sheetEl.classList.contains('on') && sheetEl.dataset.dirty) { confirmDiscard(); return; }
    if (sheetStack.length) {
      const g = sheetStack.pop();
      sheetEl.classList.remove('on');
      setTimeout(() => { sheetEl.replaceChildren(...g.childNodes); sheetEl.className = g.dataset.cls; if (g.dataset.dirty) sheetEl.dataset.dirty = '1'; else delete sheetEl.dataset.dirty; g.remove(); sheetEl.classList.add('on'); }, 260);
      return;
    }
    closeOverlays();
  }
  P.closeTop = closeTop;
  sheetEl.addEventListener('input', (e) => { if (!e.target.closest('.pick-bar, .searchf, [data-no-dirty]')) sheetEl.dataset.dirty = '1'; });
  /* §1 rule. C (medium) only for short content: one info card, a picker of ≤ 6 options, quick toggles, a one-line
     input. Anything else is D (tall): forms / compose, search + list pickers, lists > 6 rows, details, rules text,
     and anything that would scroll at the medium detent (checked again after render). */
  function presentAs(res, html, flags) {
    if (flags.cover) return 'cover';
    if (flags.pop) return 'pop';
    if (res && res.tall) return 'tall';
    if (res && (res.medium || res.fit)) return 'medium';
    if (flags.full || (res && res.full)) return 'tall';
    if (flags.pick) return 'tall';
    const fields = (html.match(/<(input|textarea|select)\b[^>]*>/gi) || []).filter((t) => !/type="(checkbox|radio|hidden)"/.test(t));
    if (/<textarea\b/i.test(html) || fields.length > 1) return 'tall';
    // a search field means a search + list picker (D), even when its rows are custom markup
    if (/class="[^"]*\bsearchf\b/.test(html) || fields.some((t) => /type="search"|placeholder="[^"]*(搜索|查找)/.test(t))) return 'tall';
    const rows = (html.match(/class="[^"]*\b(cell|lrow|opt)\b/g) || []).length;
    if (rows > 6) return 'tall';
    return 'medium';
  }
  P.presentAs = presentAs;
  /* D chrome: grabber, round × top-right (optional round secondary button top-left), large left title that collapses
     into a small centred inline title once the body scrolls. Sheets that draw their own header keep it. */
  /* 12-19 audit (owner: pop-ups must look the same everywhere): a tall sheet whose page drew its own header row
     (P.ui.sheetHead's × / title / ✓, the publish flow's fabu header, …) gets the one D header instead. The page's
     own controls keep their actions: its × (or 退出) becomes the round × top right, a ‹ back becomes the round
     secondary button top left, and its ✓ / 完成 becomes the primary pill in the pinned dock unless the sheet
     already has one. Returns null when there is no such header. */
  const OWN_HEAD = '.ios-sh, .topic-template-fabu-sheethd, .topic-template-pt-eh, .xm-pd-sh, .gi-sh > .hd, .tto-hd';
  function adoptHeader() {
    const top0 = sheetEl.getBoundingClientRect().top;
    const h = [...sheetEl.querySelectorAll(OWN_HEAD)].find((x) => !x.closest('.dock-legal') && x.getBoundingClientRect().top - top0 < 140);
    if (!h) return null;
    const kids = [...h.children];
    const tEl = h.querySelector(':scope > h4, :scope > b');
    const btn = (k) => k && k !== tEl && k.matches('button, [role="button"]') && !k.hidden ? k : null;
    const left = btn(kids[0]); const right = kids.length > 1 ? btn(kids[kids.length - 1]) : null;
    const isBack = (k) => k && /返回|back/i.test((k.getAttribute('aria-label') || '') + k.textContent);
    const isX = (k) => k && /关闭|close/i.test(k.getAttribute('aria-label') || '');
    const back = isBack(left) ? left : null;
    const rx = right && right !== left && isX(right) ? right : null;
    return { el: h, title: tEl ? tEl.textContent.trim() : '', lead: back, close: rx || (back ? null : left), ok: right && right !== left && !rx ? right : null };
  }
  /* the same for a C medium sheet: a page-drawn header row takes the kit's C header look (round × left, centred
     title, round blue ✓ right — P.ui.sheetHead), controls and their actions unchanged */
  function adoptMediumHeader() {
    const own = adoptHeader(); if (!own || own.el.classList.contains('ios-sh')) return;
    own.el.classList.add('ios-sh', 'ios-adopt');
    const x = own.close || own.lead;
    if (x) { x.classList.add('ios-x'); if (!own.close) x.classList.add('ios-back'); if (!x.querySelector('svg')) x.innerHTML = P.icon(own.close ? 'xmark' : 'back', 16); if (!x.getAttribute('aria-label')) x.setAttribute('aria-label', own.close ? '关闭' : '返回'); }
    if (own.ok && !own.ok.classList.contains('btn')) { own.ok.classList.add('ios-ok'); if (!own.ok.querySelector('svg')) { own.ok.setAttribute('aria-label', own.ok.textContent.trim() || '完成'); own.ok.innerHTML = P.icon('check', 16); } }
  }
  function tallChrome(res, ownClose, own) {
    const r = res && typeof res === 'object' ? Object.assign({}, res) : {};
    if (own && !r.title) r.title = own.title;
    const grab = sheetEl.querySelector(':scope > .grab');
    let t = null;
    if (r.title) {
      t = document.createElement('div'); t.className = 'tall-title';
      t.innerHTML = `<b class="tall-t">${esc(r.title)}</b>${r.sub ? `<span class="tall-sub">${esc(r.sub)}</span>` : ''}`;
    } else {
      const h = sheetEl.querySelector(':scope > h4, :scope > .pad > h4:first-child');
      if (h) { h.classList.add('tall-t'); t = h; }
    }
    // a sheet that draws its own header with its own close control keeps it; every other tall sheet gets the round ×
    const ownX = [...sheetEl.querySelectorAll('[data-close-own], [data-close][aria-label]')].some((x) => !x.classList.contains('sh-x') && !x.closest('.dock-legal') && x.getBoundingClientRect().top - sheetEl.getBoundingClientRect().top < 90);
    if (!own && ownClose && ownX && !r.title) { if (grab) grab.classList.add('tall-grab'); return; }
    const hd = document.createElement('div'); hd.className = 'tall-hd';
    const lead = r.lead ? `<button class="tall-lead" aria-label="${esc(r.lead.label || '更多')}"${attrs(r.lead.on || {})}>${P.icon(r.lead.icon || 'ellipsis', 18)}</button>` : '<span></span>';
    hd.innerHTML = `${lead}<span class="tall-inline" aria-hidden="true">${esc(r.title || (t ? t.textContent.trim() : ''))}</span>`;
    let x = sheetEl.querySelector(':scope > .sh-x');
    if (own) {
      if (own.lead) { own.lead.className = 'tall-lead'; own.lead.innerHTML = P.icon('back', 18); own.lead.setAttribute('aria-label', '返回'); hd.firstElementChild.replaceWith(own.lead); }
      if (own.close) { x = own.close; x.className = 'sh-x'; x.innerHTML = P.icon('xmark', 16); }
      if (own.ok) {
        const label = own.ok.textContent.trim() || '完成';
        const acts = [...own.ok.attributes].some((a) => /^data-(?!ios-|close-own)/.test(a.name));
        if (!acts) own.ok.setAttribute('data-close', '');
        if (!sheetEl.querySelector('.btn.primary:not(.small), .dock-legal')) {
          own.ok.className = 'btn primary'; own.ok.removeAttribute('hidden'); own.ok.textContent = label; own.ok.removeAttribute('aria-label');
          const dk = document.createElement('div'); dk.className = 'dock-legal tall-dock'; dk.appendChild(own.ok); sheetEl.appendChild(dk);
        } else own.ok.remove();
      }
      own.el.remove();
    }
    if (!x) x = Object.assign(document.createElement('button'), { className: 'sh-x', innerHTML: P.icon('xmark', 16) });
    if (!own || !own.close) x.setAttribute('data-close', '');
    x.setAttribute('aria-label', '关闭'); hd.appendChild(x);
    if (grab) { grab.classList.add('tall-grab'); hd.prepend(grab); }
    sheetEl.prepend(hd);
    if (t && !t.parentNode) hd.after(t);
  }
  /* Primary action lives in a bottom dock: if a tall sheet ends with its primary pill (and nothing but other pills
     after it), lift those pills into the pinned dock. Content inside the sheet is not changed. */
  function autoDock() {
    if (sheetEl.querySelector('.dock-legal')) return;
    const all = [...sheetEl.querySelectorAll('.btn.primary:not(.small)')];
    const btn = all[all.length - 1]; if (!btn || btn.closest('.tall-hd')) return;
    const group = [btn]; let n = btn.nextElementSibling;
    while (n && n.matches('.btn:not(.small)')) { group.push(n); n = n.nextElementSibling; }
    let p = btn.previousElementSibling; // a secondary pill right before the primary goes with it
    if (p && p.matches('.btn.secondary:not(.small), .btn.line')) group.unshift(p);
    const last = group[group.length - 1];
    const w = document.createTreeWalker(sheetEl, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT);
    w.currentNode = last; let nx = last;
    while ((nx = w.nextNode())) {
      if (last.contains(nx)) continue;
      if (nx.nodeType === 3 ? nx.textContent.trim() : nx.matches('input,textarea,select,img,button,svg')) return;
    }
    const dock = document.createElement('div'); dock.className = 'dock-legal tall-dock';
    group.forEach((g) => dock.appendChild(g));
    sheetEl.appendChild(dock);
  }
  function openSheet(name, full, cover, pop, own) {
    const top = stack[stack.length - 1]; const def = top && P.pages[top.id];
    // a page declared present:'sheet' renders its own body (its own params / state) as the pop-up over the current page
    const pg = /^__page:/.test(name) ? P.pages[name.slice(7)] : null;
    const fn = pg ? (c) => { const r = pg.render(c); const n = typeof pg.nav === 'function' ? pg.nav(c) : pg.nav; return Object.assign({ title: (n && n.title) || pg.title }, pg.sheetOpts || {}, { html: typeof r === 'string' ? r : (r && r.html) || '' }); }
      : (def && def.sheets && def.sheets[name]) || (P.sheets && P.sheets[name]) || SYS_SHEETS[name];
    if (!fn) { toast('未定义的弹层：' + name); return; }
    const res = fn(pg ? Object.assign(ctxFor(top || { params: {} }), { params: (own && own.params) || {}, state: (own && own.state) || 'normal' }) : ctxFor(top));
    // 12-19 audit: a "sheet" that is really a destructive / irreversible confirm opens as the A centred alert
    if (res && res.alert) { openDialog(Object.assign({ danger: true, alert: true }, res.alert)); return; }
    const html = typeof res === 'string' ? res : res.html;
    // card stack is at most two levels (HIG + mini-program P-6): a third sheet replaces the top one
    if (sheetEl.classList.contains('on') && sheetStack.length >= 1) { sheetEl.className = 'sheet'; delete sheetEl.dataset.dirty; }
    else if (sheetEl.classList.contains('on')) { // layer: move current sheet into a ghost that sits behind, scaled back
      const g = document.createElement('div'); g.className = sheetEl.className + ' behind'; g.dataset.cls = sheetEl.className.replace(/\bon\b/, '').trim(); if (sheetEl.dataset.dirty) g.dataset.dirty = '1'; delete sheetEl.dataset.dirty;
      g.append(...sheetEl.childNodes); phone.insertBefore(g, sheetEl); sheetStack.push(g);
      sheetStack.forEach((x, i) => x.style.setProperty('--depth', String(sheetStack.length - i)));
      sheetEl.className = 'sheet';
    }
    const isCover = !!(cover || (res && res.cover));
    const ownClose = /data-close/.test(html.slice(0, 600)) || /data-close-own/.test(html) || /^\s*<h4/.test(html);
    sheetEl.innerHTML = isCover ? `<button class="glass-btn cover-x" data-close aria-label="关闭">${P.icon('xmark', 18)}</button>${html}` : `<div class="grab" role="button" aria-label="调整高度"></div>${ownClose ? '' : `<button class="sh-x" data-close aria-label="关闭">${P.icon('xmark', 16)}</button>`}${html}`;
    // owner 12-12: a form (or anything taller than the medium detent) is never shown cut off at half height — it opens full screen
    const isPop = !!(pop || (res && res.pop));
    // A search field plus a list (cells / groups) is a picker. Composer rows that only reuse .searchf are not.
    const isPick = !isCover && !isPop && /class="[^"]*\bsearchf\b/.test(html) && /class="[^"]*\b(?:cell|group|lrow)\b/.test(html);
    const isVerify = isCover && !/data-ct\b/.test(html) && !/<(input|textarea|select)\b/i.test(html) && !/pst-wrap/.test(html);
    const kind = presentAs(res, html, { cover: isCover, pop: isPop, pick: isPick, full });
    sheetEl.classList.toggle('full', kind === 'tall');
    sheetEl.classList.toggle('tall', kind === 'tall');
    sheetEl.classList.toggle('collapsed', false);
    delete sheetEl.dataset.dirty;
    sheetEl.dataset.sheetName = name;
    sheetEl.classList.toggle('cover', isCover);
    sheetEl.classList.toggle('pop', isPop);
    sheetEl.classList.toggle('pick', isPick);
    sheetEl.classList.toggle('verify', isVerify);
    if (isPick) {
      const sf = sheetEl.querySelector('.searchf');
      if (sf && !sf.closest('.pick-bar')) {
        const bar = document.createElement('div');
        bar.className = 'pick-bar';
        sf.parentNode.insertBefore(bar, sf);
        bar.appendChild(sf);
        let x = sheetEl.querySelector(':scope > .sh-x');
        if (!x) {
          x = document.createElement('button');
          x.className = 'sh-x';
          x.setAttribute('data-close', '');
          x.setAttribute('aria-label', '关闭');
          x.innerHTML = P.icon('xmark', 16);
        }
        bar.appendChild(x);
      }
    }
    sheetEl.classList.toggle('fit', !!(res && res.fit));
    // content taller than the medium detent never shows cut off: it opens as D (decided before the chrome is built)
    // a one-line input is C only while the sheet stays small; an input sheet past half the screen is a form (D)
    const grown = kind === 'medium' && /<(input|textarea|select)\b/i.test(html) && sheetEl.scrollHeight > phone.offsetHeight * 0.5;
    if (kind === 'medium' && !(res && (res.fit || res.medium)) && (grown || sheetEl.scrollHeight > sheetEl.clientHeight + 8)) { sheetEl.classList.add('full', 'tall'); }
    // owner 12-12: no scrolling centred pop-ups — a centred card that would scroll becomes the tall style
    if (isPop && sheetEl.scrollHeight > sheetEl.clientHeight + 8) { sheetEl.classList.remove('pop'); sheetEl.classList.add('full', 'tall'); }
    if (sheetEl.classList.contains('tall')) { if (!isPick) tallChrome(res, ownClose, adoptHeader()); autoDock(); }
    else if (!isCover && !isPop) adoptMediumHeader();
    pinSheetDock(sheetEl);
    sheetEl.scrollTop = 0;
    initControls(sheetEl); progressive(sheetEl); bindCreateTheme(sheetEl);
    scrim.classList.add('on'); requestAnimationFrame(() => requestAnimationFrame(() => { sheetEl.classList.add('on'); syncHash(); }));
    if (pg && pg.bind) { try { pg.bind(sheetEl, ctxFor({ params: (own && own.params) || {}, state: (own && own.state) || 'normal' })); } catch (e) { console.error(e); } }
  }
  // create-theme colour sheet behaviour
  function bindCreateTheme(root) {
    const ct = root.querySelector('[data-ct]'); if (!ct) return;
    const sw = ct.querySelector('[data-ct-sw]'); const name = ct.querySelector('[data-ct-name]'); const btns = [...sw.children];
    const hex = (h) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
    const paint = () => {
      const mid = sw.scrollLeft + sw.clientWidth / 2; let a = btns[0], b = btns[0], f = 0;
      for (let i = 0; i < btns.length - 1; i++) { const c0 = btns[i].offsetLeft + btns[i].offsetWidth / 2, c1 = btns[i + 1].offsetLeft + btns[i + 1].offsetWidth / 2; if (mid >= c0 && mid <= c1) { a = btns[i]; b = btns[i + 1]; f = (mid - c0) / (c1 - c0); break; } if (mid > c1) { a = b = btns[i + 1]; } }
      const ca = hex(a.dataset.c), cb = hex(b.dataset.c); const c = ca.map((v, i) => Math.round(v + (cb[i] - v) * f));
      const lum = (0.299 * c[0] + 0.587 * c[1] + 0.114 * c[2]) / 255;
      sheetEl.style.setProperty('--ct', `rgb(${c.join(',')})`); sheetEl.style.setProperty('--ct-ink', lum > 0.6 ? '#141416' : '#FFFFFF');
      btns.forEach((x) => x.classList.toggle('sel', x === (f < 0.5 ? a : b)));
    };
    sw.addEventListener('scroll', paint, { passive: true });
    btns.forEach((x) => x.addEventListener('click', () => sw.scrollTo({ left: x.offsetLeft + x.offsetWidth / 2 - sw.clientWidth / 2, behavior: 'smooth' })));
    ct.querySelectorAll('[data-ct-font]').forEach((x) => x.addEventListener('click', () => { ct.querySelectorAll('[data-ct-font]').forEach((y) => y.classList.toggle('sel', y === x)); name.dataset.font = x.dataset.ctFont; }));
    const go = ct.querySelector('[data-ct-go]');
    const upd = () => go.classList.toggle('on', !!name.value.trim()); name.addEventListener('input', upd);
    go.addEventListener('click', () => { if (!name.value.trim()) { name.focus(); toast('先给主题起个名字'); return; } const col = sheetEl.style.getPropertyValue('--ct'); closeOverlays(); setTimeout(() => { const nm = name.value.trim(); if (P.tt && P.tt.pub) { const d = P.tt.pub.reset(); d.name = nm; d.color = col; } push('publish-topic'); toast('已创建「' + nm + '」'); }, 250); });
    requestAnimationFrame(() => { sw.scrollLeft = btns[0].offsetLeft + btns[0].offsetWidth / 2 - sw.clientWidth / 2; paint(); });
  }
  sheetEl.addEventListener('scroll', () => { if (!sheetEl.classList.contains('large') && sheetEl.scrollTop > 12 && sheetEl.scrollHeight > sheetEl.clientHeight + 40) sheetEl.classList.add('large'); }, { passive: true });
  // D: the large title collapses into the small inline title once the body scrolls (iOS large titles)
  sheetEl.addEventListener('scroll', (e) => { if (!sheetEl.classList.contains('tall')) return; const sc = e.target === sheetEl || (e.target.classList && e.target.classList.contains('dock-scroll')) ? e.target : null; if (sc) sheetEl.classList.toggle('collapsed', sc.scrollTop > 34); }, { passive: true, capture: true });
  sheetEl.addEventListener('click', (e) => { if (e.target.closest('.grab')) sheetEl.classList.toggle('large'); });
  // Revolut-style pop-ups: no blue text buttons — a dark rounded card, bold title, grey explanation, full-width pills (white primary, grey secondary)
  const RV_IC = { ok: '<path d="M5 12.5l4.5 4.5L19 7.5" stroke="#5E9BFF" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>', error: '<path d="M6 6l12 12M18 6L6 18" stroke="#FF6B6B" stroke-width="2.6" stroke-linecap="round" fill="none"/>', warn: '<path d="M12 4l9 16H3z" stroke="#FFB340" stroke-width="2.2" stroke-linejoin="round" fill="none"/><path d="M12 10v4.5M12 17.2v.3" stroke="#FFB340" stroke-width="2.2" stroke-linecap="round"/>' };
  const rvIcon = (k) => (k && RV_IC[k] ? `<svg class="rv-ic" width="40" height="40" viewBox="0 0 24 24" aria-hidden="true">${RV_IC[k]}</svg>` : '');
  /* A search+list sheet pins its agreement (if any) and keeps the close control beside the field.
     A full-height sheet with a .dock-legal keeps that dock at the bottom while the rest scrolls. */
  function pinSheetDock(sheet) {
    const dock = sheet.querySelector('.dock-legal');
    const bar = sheet.querySelector(':scope > .pick-bar');
    if (!dock && !bar) { sheet.classList.remove('has-dock'); return; }
    if (dock && dock.parentElement !== sheet) sheet.appendChild(dock);
    const stay = (ch) => ch.nodeType === 1 && (ch.classList.contains('sh-x') || ch.classList.contains('cover-x') || ch.classList.contains('grab') || ch.classList.contains('tall-hd') || ch.classList.contains('pick-bar') || ch.classList.contains('ios-sh') || ch.classList.contains('dock-legal') || (ch.tagName === 'H4' && !ch.classList.contains('tall-t')));
    const scroll = document.createElement('div');
    scroll.className = 'dock-scroll';
    [...sheet.childNodes].forEach((ch) => { if (!stay(ch)) scroll.appendChild(ch); });
    if (dock) sheet.insertBefore(scroll, dock);
    else sheet.appendChild(scroll);
    sheet.classList.add('has-dock');
  }
  /* B action sheet: choices about an action the person just started. ≤ 6 rows, never scrolls; the destructive row is
     red and sits at the top. More than 6 rows is a list, so it opens as a D tall sheet instead. */
  let stash = null;
  // kept private: data.js replaces P.sheets after this file loads
  const SYS_SHEETS = {};
  SYS_SHEETS.__asTall = () => ({ tall: true, title: stash.title || '', sub: stash.msg || '', html: `<div class="group tall-list">${stash.items.map((it) => `<button class="cell as-row${it.destructive ? ' danger' : ''}"${attrs(Object.fromEntries(Object.entries(it).filter(([k]) => !['t', 'destructive'].includes(k))))}><span class="tx"><b>${esc(it.t)}</b></span></button>`).join('')}</div>` });
  SYS_SHEETS.__alertTall = () => ({ tall: true, title: stash.title || '', html: `<div class="pad tall-alert">${String(stash.msg || '').split(/\n+/).map((l) => `<p>${esc(l)}</p>`).join('')}</div><div class="dock-legal"><button class="btn primary${stash.danger ? ' danger' : ''}"${attrs(Object.assign({}, stash.then || { toast: stash.ok || '确定' }))}>${esc(stash.ok || '确定')}</button>${stash.cancel === false ? '' : `<button class="btn line" data-close>${esc(stash.cancel || '取消')}</button>`}</div>` });
  function openActionSheet(cfg) {
    let items = (cfg.items || []).map((it) => typeof it === 'string' ? Object.assign({ t: it }, P.outcomeFor(it)) : it);
    items = items.filter((x) => x.destructive).concat(items.filter((x) => !x.destructive));
    if (items.length > 6) { stash = Object.assign({}, cfg, { items }); asheetEl.classList.remove('on'); openSheet('__asTall'); return; }
    const info = !!(cfg.info || cfg.icon || cfg.msg) && items.length <= 1 && !items.some((x) => x.destructive);
    if (info && !items.length) items = [{ t: '知道了' }];
    const one = info && items.length === 1;
    const btns = items.map((it) => `<button class="rv-btn ${one || (items.length === 1 && !it.destructive) ? 'pri' : ''} ${it.destructive ? 'danger' : ''}"${attrs(Object.fromEntries(Object.entries(it).filter(([k]) => !['t', 'destructive'].includes(k))))}>${esc(it.t)}</button>`).join('');
    const cancel = one ? '' : `<button class="rv-btn sec" data-close>${esc(cfg.cancel || '取消')}</button>`;
    asheetEl.innerHTML = `<div class="rv-card${one ? ' info' : ''}"><span class="rv-grab"></span>${rvIcon(cfg.icon)}${cfg.title ? `<b class="rv-t">${esc(cfg.title)}</b>` : ''}${cfg.msg ? `<p class="rv-p">${esc(cfg.msg)}</p>` : ''}<div class="rv-acts">${btns}${cancel}</div></div>`;
    scrim.classList.add('on'); requestAnimationFrame(() => asheetEl.classList.add('on'));
  }
  /* A alert: needs an answer now (destructive confirm, payment confirm, blocking error). Two HIG guards decide the
     container here so every page inherits them:
     - an alert that only informs (one OK button, not destructive, no follow-up action) is a C info card (知道了 style);
     - an alert that would scroll or fill most of the screen becomes a D tall sheet with the same buttons docked. */
  function openDialog(cfg) {
    const ok = cfg.ok || '确定';
    const then = cfg.then || null;
    const passive = !then || Object.keys(then).every((k) => k === 'close' || k === 'toast');
    if (cfg.cancel === false && !cfg.danger && cfg.icon !== 'error' && cfg.icon !== 'warn' && passive && !cfg.alert) {
      // long rules / explanations read better as a tall sheet than as a card that would have to scroll
      if (String(cfg.msg || '').length > 120) { stash = Object.assign({}, cfg, { then: then && then.toast ? { toast: then.toast } : { close: '' } }); openSheet('__alertTall'); return; }
      return openActionSheet({ info: true, icon: cfg.icon, title: cfg.title, msg: cfg.msg, items: [Object.assign({ t: ok }, then && then.toast ? { toast: then.toast } : { close: '' })] });
    }
    const okOn = Object.assign({}, then || { toast: ok });
    const icon = cfg.icon || (cfg.danger ? 'warn' : '');
    dialogEl.innerHTML = `${rvIcon(icon)}<b>${esc(cfg.title || '')}</b>${cfg.msg ? `<p>${esc(cfg.msg)}</p>` : ''}<div class="acts"><button class="rv-btn pri ${cfg.danger ? 'danger' : ''}"${attrs(okOn)}>${esc(ok)}</button>${cfg.alt ? `<button class="rv-btn sec"${attrs(cfg.alt.on || {})}>${esc(cfg.alt.t)}</button>` : ''}${cfg.cancel === false ? '' : `<button class="rv-btn sec" data-close>${esc(cfg.cancel || '取消')}</button>`}</div>`;
    if (!cfg.alert && (dialogEl.offsetHeight > phone.offsetHeight * 0.6 || dialogEl.scrollHeight > dialogEl.clientHeight + 2)) {
      stash = cfg; dialogEl.innerHTML = ''; openSheet('__alertTall'); return;
    }
    scrim.classList.add('on'); requestAnimationFrame(() => dialogEl.classList.add('on'));
  }
  let tt;
  function toast(text) { if (P.c7 && P.c7.toast) { toastEl.textContent = text; P.c7.toast(text); return; } toastEl.textContent = text; toastEl.classList.add('show'); clearTimeout(tt); tt = setTimeout(() => toastEl.classList.remove('show'), 1600); }
  // A tap's toast says what HAPPENED, never repeats the button's label (final audit P0-7/8)
  const OUTCOME = { 复制链接: '已复制链接', 复制: '已复制', 保存图片: '已保存到相册', 微信好友: '已发送给微信好友', 朋友圈: '已分享到朋友圈', 生成海报: '海报已生成', 收藏: '已收藏', 不感兴趣: '将减少类似内容', 举报: null, 置顶: '已置顶', 静音: '已静音', 刷新票夹: '票夹已是最新', 拍照: '打开相机', 从相册选择: '打开相册', 扫一扫加入: '打开扫码' };
  P.outcomeFor = (label) => { if (label === '分享到…' || label === '分享') return { sheet: 'share' }; if (label === '举报') return { push: 'report' }; return { toast: OUTCOME[label] || (/^已/.test(label) ? label : '已' + label.replace(/^(去|立即)/, '')) }; };
  // Undo toast (final audit P0-10): destructive gestures always offer 4 s to take it back
  P.undoToast = (label, undo, commit) => {
    const el = document.createElement('div'); el.className = 'undo-toast'; el.setAttribute('role', 'status');
    el.innerHTML = `<span>${esc(label)}</span><button type="button">撤销</button>`; phone.appendChild(el);
    requestAnimationFrame(() => el.classList.add('on'));
    let done = false; const close = (u) => { if (done) return; done = true; el.classList.remove('on'); setTimeout(() => el.remove(), 300); if (u) undo && undo(); else commit && commit(); };
    el.querySelector('button').addEventListener('click', () => close(true)); setTimeout(() => close(false), 4000);
  };
  P.run = (d, el) => run(d, el || null); P.toast = toast; P.openSheet = openSheet; P.openDialog = openDialog; P.openActionSheet = openActionSheet; P.closeOverlays = closeOverlays;

  /* ---------------- declarative actions ---------------- */
  function parse(v) { if (v == null || v === '') return null; try { return JSON.parse(v); } catch (_) { return v; } }
  function run(d, el) {
    const inOverlay = el && el.closest('.sheet,.asheet,.dialog');
    const next = () => {
      if (inOverlay && !('keep' in d) && !d.sheet) closeOverlays();
      if ('discard' in d) return closeOverlays();
      if ('draft' in d) { closeOverlays(); return toast('已保存草稿'); }
      if ('back' in d) return pop();
      if (d.tab) return switchTab(d.tab, { state: d.state });
      if (d.push) return push(d.push, parse(d.params) || {}, d.pstate || 'normal');
      if (d.sheet) return openSheet(d.sheet, 'full' in d, 'cover' in d);
      if (d.asheet) return P.openActionSheet(parse(d.asheet));
      if (d.dialog) return setTimeout(() => openDialog(parse(d.dialog)), inOverlay ? 320 : 0);
      if (d.state) return setState(d.state);
      if (d.toast) return toast(d.toast);
    };
    if ('busy' in d && el) {
      el.classList.add('busy');
      const then = parse(d.busyThen) || {};
      setTimeout(() => { el.classList.remove('busy'); run(Object.assign({}, then, inOverlay ? {} : {}), null); P.haptic && P.haptic('success'); if (then.toast == null && !Object.keys(then).length) toast(el.dataset.done || (el.textContent.trim() ? '已' + el.textContent.trim().replace(/^(重新|立即|去)/, '') : '已完成')); }, 900);
      return;
    }
    next();
  }
  document.addEventListener('click', (e) => {
    if (!phone.contains(e.target)) return;
    const closer = e.target.closest('[data-close]');
    if (closer) { closeTop(); return; }
    if (e.target === scrim) { closeTop(); return; }
    const tog = e.target.closest('[data-toggle]');
    if (tog) { tog.classList.toggle('on'); tog.setAttribute('aria-pressed', String(tog.classList.contains('on'))); P.haptic && P.haptic('selection'); if (tog.dataset.toggle) toast(tog.classList.contains('on') ? tog.dataset.toggle : (tog.dataset.toggleOff || ('已关闭' + tog.dataset.toggle.replace(/^已(开启|打开|设为|设置)?/, '')))); e.stopPropagation(); return; }
    const t = e.target.closest('[data-push],[data-tab],[data-back],[data-sheet],[data-asheet],[data-dialog],[data-toast],[data-state],[data-busy],[data-discard],[data-draft]');
    if (!t || t.classList.contains('ti')) return;
    e.preventDefault();
    if (t.dataset.push && !t.closest('.sheet,.asheet,.dialog')) { const scr = t.closest('.screen'); const src = scr && scr.dataset.page;
      if (src && P.parentOf(src) === '' && P.pages[t.dataset.push]) { open(t.dataset.push, { state: t.dataset.pstate || 'normal', params: parse(t.dataset.params) || {}, sheet: t.dataset.psheet || '', animate: true }); return; } }
    if (t.dataset.push) { P.setOrigin(t); t.classList.add('tap-hl'); setTimeout(() => t.classList.remove('tap-hl'), 260); setTimeout(() => run(t.dataset, t), 90); return; }
    run(t.dataset, t);
  });
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape') closeTop(); });

  /* tab bar lens (Telegram iOS 26 reference): one shared highlight that travels between tabs. While it travels it
     swells into a clear glass droplet that overlaps the neighbours, then shrinks back onto the new tab. It can also be
     dragged along the bar; releasing selects the tab under it. */
  const lens = document.createElement('i'); lens.className = 'lens'; lens.setAttribute('aria-hidden', 'true'); left.prepend(lens);
  let lensX = null;
  function placeLens(animate) {
    const sel = left.querySelector('.ti.sel');
    if (!sel || sel.offsetWidth === 0) { lens.style.opacity = '0'; lens.style.visibility = 'hidden'; lens.classList.remove('moving'); left.classList.remove('swell'); clearTimeout(lens._t); return; }
    let x = sel.offsetLeft; let w = sel.offsetWidth; const inset = 5; // the well never touches the capsule's rounded ends
    if (x < inset) { w -= inset - x; x = inset; } const maxR = left.clientWidth - inset; if (x + w > maxR) w = maxR - x;
    lens.style.opacity = '1'; lens.style.visibility = ''; lens.style.setProperty('--lw', w + 'px');
    if (animate && lensX != null && Math.abs(lensX - x) > 2) {
      lens.classList.add('moving'); left.classList.add('swell'); clearTimeout(lens._t);
      lens._t = setTimeout(() => { lens.classList.remove('moving'); left.classList.remove('swell'); sel.classList.add('land'); setTimeout(() => sel.classList.remove('land'), 360); }, 250);
    }
    lens.style.transform = `translateX(${x}px)`; lensX = x;
  }
  P.placeLens = placeLens;
  let drag = null;
  left.addEventListener('pointerdown', (e) => {
    if (tabbar.classList.contains('mini') || tabbar.classList.contains('expanded')) return;
    drag = { x0: e.clientX, moved: false, start: lensX || 0 };
  });
  window.addEventListener('pointermove', (e) => {
    if (!drag) return; const z = phone.getBoundingClientRect().width / phone.offsetWidth || 1; const dx = (e.clientX - drag.x0) / z;
    if (!drag.moved && Math.abs(dx) < 8) return;
    drag.moved = true; lens.classList.add('moving', 'dragging');
    const maxX = left.offsetWidth - lens.offsetWidth - 4; lens.style.transform = `translateX(${Math.max(4, Math.min(maxX, drag.start + dx))}px)`;
  });
  window.addEventListener('pointerup', () => {
    if (!drag) return; const d = drag; drag = null;
    lens.classList.remove('dragging'); setTimeout(() => lens.classList.remove('moving'), 200);
    if (!d.moved) return;
    const lx = new DOMMatrix(getComputedStyle(lens).transform).m41 + lens.offsetWidth / 2;
    const tabs = [...left.querySelectorAll('.ti')]; let best = tabs[0];
    tabs.forEach((b) => { if (Math.abs(b.offsetLeft + b.offsetWidth / 2 - lx) < Math.abs(best.offsetLeft + best.offsetWidth / 2 - lx)) best = b; });
    left._suppress = true; setTimeout(() => { left._suppress = false; }, 50);
    if (best.dataset.tab !== currentTab) switchTab(best.dataset.tab); else placeLens(true);
  });

  /* tab bar */
  document.querySelectorAll('.ti').forEach((b) => b.addEventListener('click', () => {
    if (left._suppress) return;
    // owner 12-12: in the collapsed dock, tapping the tab circle only expands the dock — the page keeps its place
    if (b.closest('#tab-left') && tabbar.classList.contains('mini') && !expanded) { tabbar.classList.remove('mini'); if (expanded) setExpanded(false); requestAnimationFrame(() => P.placeLens && P.placeLens(true)); return; }
    if (b.dataset.tab === currentTab && stack.length === 1 && !b.closest('.extra')) { if (expanded) setExpanded(false); return; } // already here: stay put
    switchTab(b.dataset.tab);
  }));
  const statusPop = document.createElement('div'); statusPop.className = 'status-pop'; statusPop.setAttribute('role', 'menu');
  const STATUS = [['online', '在线', '#30D158'], ['idle', '闲置', '#FFD60A'], ['dnd', '请勿打扰', '#FF453A'], ['invisible', '隐身', '#8E8E93']];
  let status = 'online';
  const drawStatus = () => { statusPop.innerHTML = STATUS.map(([k, t, c]) => `<button data-st-k="${k}" role="menuitemradio" aria-checked="${k === status}"><i style="background:${c}"></i>${t}${k === status ? P.icon('check', 14) : ''}</button>`).join('') + '<hr><button data-st-k="me">查看我的主页</button>'; };
  drawStatus(); phone.appendChild(statusPop);
  statusPop.addEventListener('click', (e) => { const b = e.target.closest('[data-st-k]'); if (!b) return; e.stopPropagation(); const k = b.dataset.stK;
    if (k !== 'me') { status = k; const c = STATUS.find((x) => x[0] === k); avatar.querySelector('.presence').style.background = c[2]; avatar.querySelector('.presence').setAttribute('aria-label', c[1]); drawStatus(); toast('状态：' + c[1]); }
    else { statusPop.classList.remove('on'); if (expanded) setExpanded(false); if (stack.length > 1 || currentTab !== 'me') switchTab('me'); return; } // 查看我的主页 opens 我的
    statusPop.classList.remove('on'); });
  let pressT;
  avatar.addEventListener('pointerdown', () => { pressT = setTimeout(() => { pressT = 'fired'; statusPop.classList.add('on'); }, 450); });
  avatar.addEventListener('pointerup', () => { if (pressT !== 'fired') clearTimeout(pressT); });
  avatar.addEventListener('click', () => {
    if (pressT === 'fired') { pressT = null; return; }
    if (currentTab !== 'me') { switchTab('me'); setExpanded(true); }
    else if (!expanded) setExpanded(true);
    else statusPop.classList.toggle('on');
  });
  document.addEventListener('click', (e) => { if (!e.target.closest('.status-pop,#tab-avatar')) statusPop.classList.remove('on'); });

  /* mini player (the game you were last playing) + online/offline */
  const mp = document.getElementById('miniplayer');
  const mpPlay = document.getElementById('mp-play');
  const PLAY = '<svg viewBox="0 0 24 24"><path fill="currentColor" d="M7 4.5v15l12.5-7.5z"/></svg>';
  const PAUSE = '<svg viewBox="0 0 24 24"><path fill="currentColor" d="M6.5 4.5h4v15h-4zm7 0h4v15h-4z"/></svg>';
  let playing = false;
  mp.addEventListener('click', (e) => {
    if (e.target.closest('#mp-play')) {
      playing = !playing; mpPlay.innerHTML = playing ? PAUSE : PLAY; mpPlay.setAttribute('aria-label', playing ? '暂停' : '继续');
      if (playing) { mp.classList.add('playing'); if (P.play && P.play.active) P.play.openActive(); else push('play-hub'); } else { mp.classList.remove('playing'); toast('已暂停计时'); }
      return;
    }
    if (P.play && P.play.active) P.play.openActive(); else push('play-hub');
  });
  P.setOnline = (on) => {
    phone.classList.toggle('offline', !on);
    avatar.querySelector('.presence').setAttribute('aria-label', on ? '在线' : '离线');
    document.querySelectorAll('#pp-net [data-net]').forEach((b) => b.classList.toggle('sel', (b.dataset.net === 'on') === on));
    toast(on ? '已恢复网络连接' : '网络已断开');
  };
  document.getElementById('pp-net').addEventListener('click', (e) => {
    const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.net) P.setOnline(b.dataset.net === 'on');
    if (b.dataset.mp) { const off = tabbar.classList.toggle('no-mp'); b.textContent = off ? '显示继续游戏' : '隐藏继续游戏'; }
  });

  /* ---------------- language (中文 / English) ----------------
     Pages are authored in Chinese. In English mode every text node and label inside the phone is rewritten through
     the dictionary window.__EN (built from all page sources), longest phrases first, so interpolated fragments
     translate too. A MutationObserver keeps newly rendered content translated. */
  let lang = 'zh';
  try { lang = localStorage.getItem('cy-lang') || 'zh'; } catch (_) { /* storage blocked */ }
  if (/[?&]lang=en\b/.test(location.search)) lang = 'en';
  let enRe = null;
  function enRegex() {
    if (enRe) return enRe;
    // only phrases of 2+ CJK characters may be replaced inside longer text; single characters (天, 外, 家…) only match a whole node
    const keys = Object.keys(window.__EN || {}).filter((k) => (k.match(/[\u4e00-\u9fff]/g) || []).length >= 2).sort((a, b) => b.length - a.length);
    enRe = keys.length ? new RegExp(keys.map((k) => k.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')).join('|'), 'g') : null;
    return enRe;
  }
  const MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const WK = { 一: 'Mon', 二: 'Tue', 三: 'Wed', 四: 'Thu', 五: 'Fri', 六: 'Sat', 日: 'Sun', 天: 'Sun' };
  // dates, weekdays and relative times are formatted, not word-translated
  function enDates(s) {
    return s
      .replace(/(\d{4})\s*年\s*(\d{1,2})\s*月\s*(\d{1,2})\s*日/g, (m, y, mo, d) => `${MON[mo - 1]} ${+d}, ${y}`)
      .replace(/(\d{1,2})\s*月\s*(\d{1,2})\s*日/g, (m, mo, d) => `${MON[mo - 1]} ${+d}`)
      .replace(/(\d{1,2})\s*月/g, (m, mo) => MON[mo - 1] || m)
      .replace(/(?:周|星期)([一二三四五六日天])/g, (m, w) => WK[w])
      .replace(/(\d+)\s*天前/g, (m, n) => `${n}d ago`).replace(/(\d+)\s*小时前/g, (m, n) => `${n}h ago`).replace(/(\d+)\s*分钟前/g, (m, n) => `${n} min ago`)
      .replace(/(\d+)\s*秒后/g, (m, n) => `in ${n}s`).replace(/(\d+)\s*天后/g, (m, n) => `in ${n}d`)
      .replace(/(\d+)\s*小时(?!前)/g, (m, n) => `${n} h`).replace(/(\d+)\s*分钟/g, (m, n) => `${n} min`)
      .replace(/(\d+)\s*公里/g, (m, n) => `${n} km`).replace(/(\d+)\s*米(?![一-鿿])/g, (m, n) => `${n} m`);
  }
  const tr = (str) => {
    if (!/[一-鿿]/.test(str)) return str;
    const E = window.__EN || {}; const t = str.trim();
    if (/^[一-鿿]$/.test(t)) return str; // lone glyphs (avatar initials, seals) stay as they are
    if (E[t]) return str.replace(t, E[t]); // whole-node phrase first
    let out = enDates(str);
    const t2 = out.trim(); if (E[t2]) return out.replace(t2, E[t2]);
    const re = enRegex(); if (re) out = out.replace(re, (m) => ' ' + E[m] + ' ');
    return out.replace(/\s+([,.;:!?·)）])/g, '$1').replace(/([(（])\s+/g, '$1').replace(/ {2,}/g, ' ').replace(/^ | $/g, (m) => (str.startsWith(' ') || str.endsWith(' ') ? m : ''));
  };
  // shared date helper for page modules: P.fmtDate(date|'2026-12-12 19:30', {style:'md'|'mdw'|'time'|'mdt'|'rel'})
  P.fmtDate = (d, o) => {
    const dt = d instanceof Date ? d : new Date(String(d).replace(' ', 'T')); if (isNaN(dt)) return String(d);
    const st = (o && o.style) || 'md'; const en = lang === 'en'; const mo = dt.getMonth(), day = dt.getDate(), w = dt.getDay();
    const hm = `${String(dt.getHours()).padStart(2, '0')}:${String(dt.getMinutes()).padStart(2, '0')}`;
    const wz = '日一二三四五六'[w], we = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][w];
    if (st === 'rel') { const diff = (Date.now() - dt) / 1000; if (diff < 3600) return en ? `${Math.max(1, Math.round(diff / 60))} min ago` : `${Math.max(1, Math.round(diff / 60))} 分钟前`; if (diff < 86400) return en ? `${Math.round(diff / 3600)}h ago` : `${Math.round(diff / 3600)} 小时前`; return en ? `${Math.round(diff / 86400)}d ago` : `${Math.round(diff / 86400)} 天前`; }
    if (st === 'time') return hm;
    if (en) return st === 'mdw' ? `${we}, ${MON[mo]} ${day}` : st === 'mdt' ? `${MON[mo]} ${day}, ${hm}` : `${MON[mo]} ${day}`;
    return st === 'mdw' ? `${mo + 1}月${day}日 周${wz}` : st === 'mdt' ? `${mo + 1}月${day}日 ${hm}` : `${mo + 1}月${day}日`;
  };
  P.t = (str) => (lang === 'en' ? tr(str) : str);
  let translating = false;
  function translateTree(root) {
    if (!root) return;
    if (lang !== 'en' || !root) return;
    translating = true;
    const w = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    let n; while ((n = w.nextNode())) { if (n.parentElement && n.parentElement.closest('[translate="no"],.notranslate')) continue; const v = n.nodeValue; if (/[\u4e00-\u9fff]/.test(v)) { const t = tr(v); if (t !== v) n.nodeValue = t; } }
    if (root.querySelectorAll) [root, ...root.querySelectorAll('[placeholder],[aria-label],[title],input[value]')].forEach((el) => {
      ['placeholder', 'aria-label', 'title'].forEach((a) => { const v = el.getAttribute && el.getAttribute(a); if (v && /[\u4e00-\u9fff]/.test(v)) el.setAttribute(a, tr(v)); });
      if (el.tagName === 'INPUT' && el.value && /[\u4e00-\u9fff]/.test(el.value)) el.value = tr(el.value);
    });
    translating = false;
  }
  new MutationObserver((ms) => {
    if (lang !== 'en' || translating) return;
    ms.forEach((m) => { if (m.type === 'characterData') translateTree(m.target.parentNode); else m.addedNodes.forEach((x) => translateTree(x.nodeType === 3 ? x.parentNode : x)); });
  }).observe(phone, { subtree: true, childList: true, characterData: true });
  P.setLang = (l) => {
    lang = l; try { localStorage.setItem('cy-lang', l); } catch (_) { /* ignore */ }
    document.documentElement.lang = l === 'en' ? 'en' : 'zh-Hans';
    document.querySelectorAll('#pp-lang [data-lang]').forEach((b) => b.classList.toggle('sel', b.dataset.lang === l));
    const top = stack[0]; const tab = currentTab;
    if (l === 'zh') { location.reload(); return; } // source is Chinese: reload restores it
    translateTree(phone);
    if (top) { const cur = stack.map((e) => ({ id: e.id, params: e.params, state: e.state })); switchTab(tab, { state: cur[0].state }); cur.slice(1).forEach((e) => push(e.id, e.params, e.state)); }
  };
  P.lang = () => lang;
  document.getElementById('pp-lang').addEventListener('click', (e) => { const b = e.target.closest('[data-lang]'); if (b && b.dataset.lang !== lang) P.setLang(b.dataset.lang); });

  /* ---------------- review panel ---------------- */
  const REVIEW_MODE = !/[?&]phone\b/.test(location.search) || /[?&]review=1\b/.test(location.search);
  const panelTitle = document.getElementById('pp-title');
  const panelRoute = document.getElementById('pp-route');
  const panelStates = document.getElementById('pp-states');
  const panelRef = document.getElementById('pp-ref');
  const panelList = document.getElementById('pp-list');
  const panelFilter = document.getElementById('pp-filter');
  function refreshPanel() {
    const top = stack[stack.length - 1]; if (!top) return;
    const def = P.pages[top.id];
    panelTitle.textContent = (def.title || def.id) + (def.area ? ' · ' + def.area : '');
    { const r = (P.review || {})[def.id]; let b = document.getElementById('pp-review'); if (!b) { b = document.createElement('div'); b.id = 'pp-review'; panelTitle.parentNode.appendChild(b); }
      b.className = r ? 'rv-note ' + r.kind + ' ' + r.status : ''; const bt = r && r.bet && (P.reviewBets || {})[r.bet]; b.textContent = r ? `${r.kind === 'new' ? '新页面' : '新设计'}${bt ? ' · ' + bt.zh : ''} · ${r.status === 'pending' ? '待你审核' : '已通过'} · ${r.date} — ${typeof r.why === 'string' ? r.why + (r.ext ? '（对应：' + r.ext + '；入口：' + r.entry + '）' : '') + ' ｜ ' : ''}${r.note}` : ''; }
    panelRoute.textContent = (def.route || '(app-only)') + '  #' + def.id + '\n' + stack.map((e) => (P.pages[e.id] && P.pages[e.id].title) || e.id).join(' › ') + (P.parentOf(def.id) === '' ? '  (审阅页)' : '');
    panelRoute.style.whiteSpace = 'pre-line';
    { const r = (P.review || {})[def.id]; const bt = r && (P.reviewBets || {})[r.bet]; let bn = document.getElementById('rv-banner');
      if (!bn) { bn = document.createElement('div'); bn.id = 'rv-banner'; bn.setAttribute('aria-hidden', 'true'); phone.appendChild(bn); }
      const on = REVIEW_MODE && r && r.kind === 'new' && r.status === 'pending' && bt;
      bn.hidden = !on; bn.textContent = on ? (lang === 'en' ? `NEW · ${bt.en} · pending review` : `新 · ${bt.zh} · 待审`) : ''; }
    panelStates.innerHTML = def.states.map((s) => `<button class="${s === top.state ? 'sel' : ''}" data-st="${esc(s)}">${esc((P.stateNames && P.stateNames[s]) || s)}</button>`).join('');
    const ref = def.refs && (def.refs[top.state] || def.refs.normal);
    panelRef.innerHTML = ref ? `<img src="refs/${esc(ref)}.jpg" alt="小程序参考：${esc(def.title || def.id)}" loading="lazy">` : '<div class="none">此状态没有小程序截图</div>';
    renderList();
  }
  /* 12-18 integration: "新增 · 待审 (N)" filter chip; new pages grouped by feature (P.review[id].bet); the
     whats-new-1218 index pinned first. Redesigns pending review stay listed under their own head. */
  let rvFilter = 'all';
  const rvChips = document.createElement('div'); rvChips.className = 'rv-chips'; panelFilter.parentNode.insertBefore(rvChips, panelList);
  rvChips.addEventListener('click', (e) => { const b = e.target.closest('[data-rvf]'); if (!b) return; rvFilter = b.dataset.rvf; renderList(); });
  function renderList() {
    const q = (panelFilter.value || '').trim().toLowerCase();
    const top = stack[stack.length - 1];
    const R = P.review || {}; const B = P.reviewBets || {};
    const order = [...new Set(P.order)].filter((id) => P.pages[id]);
    const hit = (d) => !q || (d.id + ' ' + (d.title || '') + ' ' + (d.route || '') + ' ' + (d.area || '')).toLowerCase().includes(q);
    const groups = {};
    order.forEach((id) => { const d = P.pages[id]; if (id === 'whats-new-1218' || !hit(d)) return; (groups[d.area || '其他'] = groups[d.area || '其他'] || []).push(d); });
    const badge = (id) => { const r = R[id]; if (!r) return ''; return `<i class="rv-badge ${r.kind} ${r.status}">${r.kind === 'new' ? '新' : '改'}${r.status === 'pending' ? ' · 待审' : ''}</i>`; };
    const row = (d) => `<button class="${top && top.id === d.id ? 'cur' : ''}${R[d.id] ? ' rv-' + R[d.id].status : ''}" data-open="${d.id}">${esc(d.title || d.id)}${badge(d.id)}<small>${d.states.length} 态</small></button>`;
    const newPend = order.filter((id) => R[id] && R[id].kind === 'new' && R[id].status === 'pending');
    const rePend = order.filter((id) => R[id] && R[id].kind !== 'new' && R[id].status === 'pending').map((id) => P.pages[id]).filter(hit);
    rvChips.innerHTML = `<button data-rvf="all" class="${rvFilter === 'all' ? 'sel' : ''}">全部页面</button><button data-rvf="new" class="${rvFilter === 'new' ? 'sel' : ''}">新增 · 待审 (${newPend.length})</button>`;
    const byBet = {}; newPend.map((id) => P.pages[id]).filter(hit).forEach((d) => { const k = R[d.id].bet || '_'; (byBet[k] = byBet[k] || []).push(d); });
    const betKeys = (P.reviewBetOrder || []).filter((k) => byBet[k]).concat(Object.keys(byBet).filter((k) => !(P.reviewBetOrder || []).includes(k)));
    const newHtml = betKeys.map((k) => `<div class="area rv-area rv-feat">${esc(k === '_' ? '其他新页面（更早）' : (B[k] ? B[k].zh : k))} · ${byBet[k].length}</div>` + byBet[k].map(row).join('')).join('');
    const wn = P.pages['whats-new-1218'];
    const pin = wn && hit(wn) ? `<button class="rv-pin${top && top.id === wn.id ? ' cur' : ''}" data-open="${wn.id}">${esc(wn.title)}<small>索引</small></button>` : '';
    if (rvFilter === 'new') { panelList.innerHTML = pin + (newHtml || '<div class="area">没有匹配的新页面</div>'); return; }
    const head = !q && (newPend.length || rePend.length)
      ? `<div class="area rv-area">新增 · 待审 ${newPend.length}</div>` + newHtml + (rePend.length ? `<div class="area rv-area">改版 · 待审 ${rePend.length}</div>` + rePend.map(row).join('') : '') + '<div class="rv-sep"></div>' : '';
    panelList.innerHTML = pin + head + Object.entries(groups).map(([a, ds]) => `<div class="area">${esc(a)} · ${ds.length}</div>` + ds.map(row).join('')).join('');
  }
  panelStates.addEventListener('click', (e) => { const b = e.target.closest('[data-st]'); if (b) setState(b.dataset.st); });
  panelList.addEventListener('click', (e) => {
    const b = e.target.closest('[data-open]'); if (!b) return;
    open(b.dataset.open, { animate: true });
  });
  panelFilter.addEventListener('input', renderList);
  document.getElementById('pp-count').textContent = '';

  /* ---------------- boot ---------------- */
  function fitPhone() {
    const avail = window.innerHeight - 48; const k = Math.min(1, avail / 874);
    document.documentElement.style.setProperty('--fit', String(window.innerWidth <= 460 ? 1 : k));
  }
  window.addEventListener('resize', fitPhone);
  P.start = function () {
    setTimeout(() => {
      if (!P.play || !P.play.onChange) return;
      const sync = (a) => { tabbar.classList.toggle('no-mp', !a); if (!a) return;
        mp.querySelector('.mp-tx b').textContent = a.title; mp.querySelector('.mp-tx small').textContent = '继续 · ' + ((P.play.modes && P.play.modes[a.mode] && P.play.modes[a.mode].name) || '') + (a.chapter ? ' · ' + a.chapter : '');
        mp.querySelector('.mp-prog i').style.width = Math.round((a.progress || 0) * 100) + '%'; };
      P.play.onChange(sync); sync(P.play.active);
    }, 0);
    if (lang === 'en') setTimeout(() => { document.documentElement.lang = 'en'; document.querySelectorAll('#pp-lang [data-lang]').forEach((b) => b.classList.toggle('sel', b.dataset.lang === 'en')); translateTree(phone); }, 0);
    fitPhone();
    if (P.pages['post-feed']) { P.pages['post-feed'].large = true; P.pages['post-feed'].dockHide = true; }
    ['post-detail', 'post-compose'].forEach((k) => { if (P.pages[k]) P.pages[k].dockHide = true; });
    if (/[?&]phone\b/.test(location.search)) document.body.classList.add('phone-only');
    document.body.classList.toggle('rv-mode', REVIEW_MODE); // review marks: off in ?phone clean shots unless &review=1
    // QA: ?pop=asheet | dialog | done — show the Revolut-style pop-ups
    const pq = location.search.match(/[?&]pop=(\w+)/);
    if (pq) setTimeout(() => {
      if (pq[1] === 'asheet') openActionSheet({ title: '这条帖文', items: ['分享到…', '复制链接', '不感兴趣', { t: '举报', destructive: true }] });
      else if (pq[1] === 'dialog') openDialog({ title: '退出外滩夜行俱乐部？', msg: '退出后你将看不到俱乐部频道，已报名的活动会保留。', ok: '退出俱乐部', cancel: '再想想', danger: true });
      else if (pq[1] === 'verify') openSheet('__glassVerify', false, true);
      else openActionSheet({ icon: 'ok', title: '报名成功', msg: '活动开始前 2 小时会提醒你，票已放进票夹。' });
    }, 1500);
    P.sheets.__glassVerify = () => ({ cover: true, html: `<div class="verify-body"><span class="verify-ic">${P.icon('check', 36)}</span><b>验证完成</b><p>手机号已验证，可以继续。</p></div><div class="dock-legal"><button class="btn primary" data-close>继续</button><button class="btn line" data-close>返回</button></div>` });
    if (/[?&]offline\b/.test(location.search)) setTimeout(() => P.setOnline(false), 300);
    if (/[?&]expand\b/.test(location.search)) setTimeout(() => setExpanded(true), 300);
    const sh = location.search.match(/[?&]sheet=([\w-]+)/); if (sh) setTimeout(() => openSheet(sh[1], false, /[?&]cover\b/.test(location.search)), 700);
    // review tour: ?tour=id[:state][@scroll],… cycles pages every 4.5s (used for screenshot QA)
    const tour = location.search.match(/[?&]tour=([^&]+)/);
    if (tour) { const list = decodeURIComponent(tour[1]).split(','); let k = 0;
      const step = () => { const [idst0, sc2] = list[k].split('@'); const [idst, pq] = idst0.split('~'); const [id, st] = idst.split(':'); const prm = pq ? Object.fromEntries([pq.split('=').map((v, j) => (j ? (isNaN(+v) ? v : +v) : v))]) : {}; closeOverlays();
        open(id, { state: st || 'normal', params: prm });
        if (sc2) setTimeout(() => { stack[stack.length - 1].el.scrollTop = +sc2; }, 700); k++; if (k < list.length) setTimeout(step, 4500); };
      setTimeout(step, 800); }
    window.addEventListener('hashchange', () => { const h = parseHash(location.hash); if (!h || !P.pages[h.id]) return; const t2 = stack[stack.length - 1];
      if (t2 && t2.id === h.id && !h.via) { if (t2.state !== h.state) setState(h.state); if (h.sheet && !sheetEl.classList.contains('on')) openSheet(h.sheet, false, h.cover); return; }
      open(h.id, { state: h.state, via: h.via, sheet: h.sheet, cover: h.cover, animate: true }); });
    const sc = location.search.match(/[?&]scroll=(\d+)/); if (sc) setTimeout(() => { const t = stack[stack.length - 1]; if (t) t.el.scrollTop = +sc[1]; }, 600);
    document.getElementById('pp-count').textContent = `${P.order.length} 个页面 · ${P.order.reduce((n, id) => n + P.pages[id].states.length, 0)} 个状态`;
    const h = parseHash(location.hash);
    if (h && P.pages[h.id]) open(h.id, { state: h.state, via: h.via, sheet: h.sheet, cover: h.cover }); else switchTab('home');
  };
})();
