// 多选的手势剧本，三边走同一份：小程序的真代码、照抄的 JS、XCTest。
// 一步一个：['run',秒] ['tap',第几个] ['drag',第几个,横着走多远,竖着走多远] ['hold',第几个,横着走多远] ['up'] ['cancel'] ['go'] ['right'] ['wrong'] ['ended'] ['lost'] ['again'] ['refused'] ['demo']
// lost 是没送到，again 是外壳重交同一份，refused 是服务器没收。
export const texts = { 短: ['那盘录音带', '一只旧手套', '半张末班船票', '登记簿'], 长句: ['她在河边等了一整夜，天亮的时候把船票撕成了两半', '她把地址写错了一个字', '守门人说，那天没有人来过', '不知道', '她来过，门关着', '没有人告诉她'] };
const both = [['tap', 0], ['run', 0.4], ['tap', 2], ['run', 0.5]];
export const scenes = [
  { name: '打开、示范', steps: [['run', 3]] },
  { name: '开场没演完就点', steps: [['run', 0.4], ['tap', 1], ['run', 0.6]] },
  { name: '抽、推回去', steps: [['run', 2.6], ['drag', 0, 40, 0], ['run', 0.5], ['tap', 0], ['run', 0.6]] },
  { name: '抽一半停着、抽不到一半', steps: [['run', 2.6], ['hold', 1, 20], ['run', 0.3], ['up'], ['run', 0.5]] },
  { name: '竖着划不算、收走不算', steps: [['run', 2.6], ['drag', 1, 3, 40], ['run', 0.3], ['hold', 2, 40], ['run', 0.2], ['cancel'], ['run', 0.5]] },
  { name: '选两个、交、等', steps: [['run', 2.6], ...both, ['go'], ['run', 1.6]] },
  { name: '对', steps: [['run', 2.6], ...both, ['go'], ['run', 0.2], ['right'], ['run', 2.8]] },
  { name: '错了再来', steps: [['run', 2.6], ...both, ['go'], ['run', 0.3], ['wrong'], ['run', 2.4], ['tap', 1], ['run', 0.5], ['go'], ['run', 1], ['right'], ['run', 2.8]] },
  { name: '没做对就结束', steps: [['run', 2.6], ...both, ['go'], ['run', 0.3], ['ended'], ['run', 2.6]] },
  { name: '服务器没收，改一下再交', steps: [['run', 2.6], ...both, ['go'], ['run', 0.9], ['refused'], ['run', 0.6], ['tap', 2], ['run', 0.5], ['tap', 1], ['run', 0.5], ['go'], ['run', 0.3], ['right'], ['run', 2.8]] },
  { name: '没送到，重交同一份', steps: [['run', 2.6], ...both, ['go'], ['run', 0.9], ['lost'], ['run', 0.8], ['again'], ['run', 0.3], ['wrong'], ['run', 2]] },
  { name: '停手以后再示范', steps: [['run', 2.6], ['tap', 0], ['run', 0.2], ['demo'], ['run', 1.4]] },
];
