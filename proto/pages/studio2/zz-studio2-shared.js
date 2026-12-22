/* studio2 · shared by the editor, place and test pages (ui2-1222 tidy).
   - walking distance of a story, computed once from its chapters' places (editor story flow and test report both use it)
   - where the author pages hang in the app (parents) and the review-panel names of their states
   The old brown studio2 kit, its five screens and the storyboard were removed in this tidy. */
(function (P) {
  'use strict';
  const W = (P.s2walk = P.s2walk || {});

  /* sample places of 雨夜的来信, GCJ-02 like the mini-program map. A place chip only carries a name,
     so the editor finds its coordinates here; the test draft carries them on each place. */
  W.PLACES = {
    '外滩源 33 号': { latitude: 31.2428, longitude: 121.4893 },
    '海关大楼': { latitude: 31.2377, longitude: 121.4906 },
    '圆明园路': { latitude: 31.2425, longitude: 121.4878 },
    '外白渡桥': { latitude: 31.2449, longitude: 121.4904 },
    '和平饭店': { latitude: 31.2406, longitude: 121.4904 },
  };

  /* metres on foot between two places: along the street grid (north–south leg + east–west leg),
     which is how the Bund blocks are walked; straight-line distance under-counts a walk. */
  W.metres = (a, b) => {
    if (!a || !b) return 0;
    const k = 111320; // metres per degree of latitude
    const c = Math.cos(((a.latitude + b.latitude) / 2) * Math.PI / 180);
    return Math.round(Math.abs(a.latitude - b.latitude) * k + Math.abs(a.longitude - b.longitude) * k * c);
  };

  /* a place given as {latitude, longitude}, or a name the table knows; anything else is skipped */
  W.where = (p) => {
    if (!p) return null;
    if (typeof p === 'string') return W.PLACES[p] || null;
    if (typeof p.latitude === 'number' && typeof p.longitude === 'number') return p;
    return p.name ? W.PLACES[p.name] || null : null;
  };

  /* the story's walk: chapter to chapter in story order, over the chapters that have a place */
  W.storyMetres = (places) => {
    const pts = (places || []).map(W.where).filter(Boolean);
    let m = 0;
    for (let i = 1; i < pts.length; i++) m += W.metres(pts[i - 1], pts[i]);
    return m;
  };
  W.km = (places) => (W.storyMetres(places) / 1000).toFixed(1);

  /* The ways through a story, the engine's rule: a fork has exactly two ways, both go forward, each has at least one
     chapter of its own, and they meet again before the next fork. chapters: [{id, fork: {to:[id, id], meet: id|''} | null}].
     side[i] = {fork, way: 0|1} for a chapter that only one way passes, else null. next(i) = the chapters after i. */
  P.s2ways = (chs) => {
    const at = (id) => chs.findIndex((c) => c.id === id);
    const side = chs.map(() => null); const jump = {};
    chs.forEach((c, i) => {
      if (!c.fork) return;
      const [a, b] = c.fork.to.map(at);
      if (a <= i || b <= i || a === b) return;
      const lo = Math.min(a, b), hi = Math.max(a, b);
      let m = c.fork.meet ? at(c.fork.meet) : -1; if (m <= hi) m = chs.length;
      for (let j = lo; j < m; j++) side[j] = { fork: i, way: (j < hi) === (lo === a) ? 0 : 1 };
      jump[hi - 1] = m;
    });
    const next = (i) => {
      const f = chs[i] && chs[i].fork;
      if (f) return f.to.map(at).filter((j) => j > i);
      const n = i in jump ? jump[i] : i + 1;
      return n < chs.length ? [n] : [];
    };
    return { side, next };
  };

  /* 我的 → 我的项目 → 故事编辑器 → 选地点 · 试玩 → 发布主题 */
  Object.assign(P.parents, { 'studio2-editor': 'my-projects', 'studio2-place': 'studio2-editor' });
  // the old kit also named 'map' for every page (漫游 uses it), so the name stays
  Object.assign(P.stateNames, { writing: '写作中', insert: '插入菜单', format: '格式栏', flow: '故事流', searching: '搜索地点', moving: '拖动地图', map: '地图', site: '现场问题', duo: '两人谜题', echo: '记得选择' });
})(window.Proto);
