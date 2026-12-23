# 网页逐条清单（审计组从网页源码列出来的）
交活时这张表每一行都要有结果：做了 / 已有（写文件名和行）/ 差在哪 / 不做（写依据）。标「网页已去掉」的不做。


## 骰子
- **L1-001** 倒了棱的二十面体，数字刻在面上，光在里面：每条棱收 9%，数字用距离图画，放大不糊｜stardust：里面是慢慢转的星尘；paper：里面透光像灯笼纸，外壳有纸纹；survival：里面是余烬裂纹；cyber：里面一根竖着的灯管，会闪（proto/run/src/die.js:75-90）
- **L1-002** 星尘五套颜色（骰子／数字／棱）：default #e6e9ef／#ffffff／#ffffff；blue #1f6a5a／#e6fff6／#9fe3cf；red #b3322b／#ffeadf／#ffb9a4；yellow #e2ad35／#2b1d05／#fff0bf；white #1b1c21／#ffffff／#8a8f9c｜星尘专用（proto/run/src/skin.js:5）
- **L1-003** 纸本五套颜色（骰子／数字／棱）：white #26231f／#f4ecdb／#a59a86；red #b23a2a／#fff1dc／#ffc7ae；yellow #f6ebcf／#5a2c16／#a9824f；blue #27405f／#f3e7cd／#a9bcd2；default #17130f／#e4b850／#b98f35｜纸本专用（proto/run/src/skin.js:6）
- **L1-004** 末世五套颜色（骰子／数字／棱）：yellow #c98f45／#23170a／#ffe0ad；blue #27475f／#eef8ff／#9cc3dc；default #373c43／#ffd54a／#98a1ab；red #9a4a28／#ffe6c9／#e9a37b；white #a3a9ac／#14181a／#e8ecee｜末世专用（proto/run/src/skin.js:7）
- **L1-005** 城市五套颜色（骰子／数字／棱）：white #f4f5f8／#e6256b／#ff8fb8；blue #16263c／#86d8ff／#4aa8e0；red #331628／#ff9dba／#ff5f8f；yellow #35200f／#ffbe57／#ff8a3c；default #12151d／#ff7bcb／#5fe3ff｜城市专用（proto/run/src/skin.js:8）
- **L1-006** 数字太淡时自动加深：数字对底色不到 3.8:1 就一步步加深，最多 12 步；白骰白字除外，靠刻痕看清｜同（proto/run/src/skin.js:27）
- **L1-007** 里面那团光的颜色：没掷出结果前｜stardust：#cfe0ff；paper：#ffb45c；survival：#ff7a2a；cyber：#7fe6ff（proto/run/src/skin.js:24）
- **L1-008** 过了变绿，没过变红，掷出 20 变金：从数字往外漫开：过 560 毫秒，没过 900 毫秒。金 #ffc233｜stardust：绿 #3dff86 红 #ff4a3d；paper：绿 #6fe07a 红 #ff5238；survival：绿 #4dff8a 红 #ff3a22；cyber：绿 #35ff9a 红 #ff3b52（proto/run/src/skin.js:24, proto/run/src/die.js:230-231）
- **L1-009** 幸运面 1～4 颗：一颗比一颗暖、亮，还不是金：有 N 颗，1～N 这几面变色；边线从三个角往中间长，N 越大越长｜stardust：#b98a7c #d28d6c #ea9358 #ff9c4a；paper：#b0826a #c9835a #e0854a #f58c42；survival：#b27f6c #cf7f58 #ea8044 #ff8636；cyber：#b88492 #d8867e #f28a66 #ff9552（proto/run/src/skin.js:26, proto/run/src/die.js:103-105,126-132,153）
- **L1-010** 幸运满 5 颗才是金：1～5 面变金，边线合上，整颗棱也带金，会随转动反光｜stardust：#ffd257，棱上星芒；paper：#f0bd4a，棱上烫金有缺口；survival：#ffbe32，棱上熔金在流；cyber：#ffc926，棱上金线路有光跑过（proto/run/src/skin.js:26, proto/run/src/die.js:97-99,116-120,153）
- **L1-011** 重掷时金色从里面一块块烧掉：600 毫秒，边上还红着｜什么时候：点再掷｜同（proto/run/src/die.js:103,166, proto/run/src/dice.js:178）
- **L1-012** 地上的影子和漏出来的光：离地越高越散｜同（proto/run/src/die.js:142-143,175）
- **L1-013** 开局时从上面掉下来，弹一下：从高 9 处落下，弹起剩 34%｜同（proto/run/src/die.js:215,238）
- **L1-014** 等你动手时，光慢慢呼吸：亮度 0.10±0.05｜同（proto/run/src/die.js:240）
- **L1-015** 拎起来：按在骰子 96 像素以内就算抓住；像皮筋吊着，手先走骰子后到，停手还晃｜什么时候：按住骰子拖｜同（proto/run/src/dice.js:120-124, proto/run/src/die.js:221-222）
- **L1-016** 拎着晃，里面的光越来越亮：随时间和速度升，每晃 46 像素震 3 毫秒｜同（proto/run/src/dice.js:100,124, proto/run/src/die.js:222）
- **L1-017** 甩出去：手势方向和力气决定怎么飞：力气定高度、转速、滚多久；不甩、只松手也能掷｜同（proto/run/src/dice.js:125, proto/run/src/die.js:55-58）
- **L1-018** 滚：撞地、撞四边，每下声音和亮度不同：总长 2.04～3.42 秒；四条看不见的边会弹回来｜同（proto/run/src/die.js:33-50,182-183,200,207）
- **L1-019** 滚的时候不压到宠物那颗：停的位置和那颗不重叠，整颗都在画面里｜同（proto/run/src/die.js:62-63,183）
- **L1-020** 最后一次翻棱放慢，看得清哪几个数在争：翻棱前 0.34 秒到后 0.12 秒慢到 0.3～0.7 倍｜同（proto/run/src/die.js:197-201）
- **L1-021** 停在哪就在哪，不拉回正中，也不硬扭：先定好点数，再换编号；最后 0.25 秒贴平｜同（proto/run/src/die.js:193-196,203）
- **L1-022** 朝着你的那一面就是点数：画面上的数要和服务器给的一样｜同（proto/run/src/die.js:20-28,204）
- **L1-023** 网慢时继续滚：网页没有，点数本来就在本机｜同（proto/run/src/dice.js:198）
- **L1-024** 落定：那个数先从缝里漏光，再整个亮：棱先亮，150 毫秒数字亮，430 毫秒周围亮，别的面暗到 85%｜同（proto/run/src/die.js:178）
- **L1-025** 数字换成新的：旧的边沿烧化再长成新的：加成时 90 毫秒一次｜同（proto/run/src/die.js:167-168, proto/run/src/dice.js:147）
- **L1-026** 落在幸运面：先灰 120 毫秒，再从里面亮成金：340 毫秒漫开，900 毫秒后收一点｜同（proto/run/src/die.js:230）

## 较量
- **L1-027** 整屏掷骰画面盖在故事上：顶栏几样东西淡出，故事退到后面｜同（proto/run/src/dice.js:42-56, proto/run/src/run.css:1-3,29）
- **L1-028** 宠物那颗骰子：已经掷好，亮着：写着门槛数，比你的大三成，放在右后方；15、22 这种数都能写｜stardust：同骰子；paper：同骰子；survival：同骰子；cyber：同骰子（proto/run/src/dice.js:79, proto/run/src/die.js:247-256）
- **L1-029** 从故事里飞过来：600 毫秒，走弧线，转 380 度，越来越大；落地震 12 毫秒（结尾 26）｜什么时候：路上、结尾｜同（proto/run/src/dice.js:113-115）
- **L1-030** 结尾进场：宠物一屁股坐下，把自己那颗震亮：330 毫秒后，震 45 毫秒，骰子蹦 12｜同（proto/run/src/dice.js:110-111）
- **L1-031** 向上的小箭头，指着骰子：没拎起来前一直在｜同（proto/run/src/dice.js:116）
- **L1-032** 等你时宠物三种动作轮着来：碰自己那颗、探头看你、摊手，每 2.3～3.6 秒一次｜同（proto/run/src/dice.js:105-108）
- **L1-033** 结尾说的话：这回，我可不让你。｜同（proto/run/src/dice.js:29,117）
- **L1-034** 拎起来时宠物后退、缩一下、盯着骰子：抓起震 10 毫秒｜同（proto/run/src/dice.js:122）
- **L1-035** 滚的时候宠物来回倒脚，越来越快：每 420 毫秒一步，快到 220｜同（proto/run/src/dice.js:103）
- **L1-036** 骰子撞地，宠物缩一下；第一下它那颗也蹦：｜同（proto/run/src/dice.js:90,133）
- **L1-037** 快停时镜头往前压：差得越近压得越多｜同（proto/run/src/dice.js:77,99,133）
- **L1-038** 快停时要是几个数有的够有的不够，它慌了：别停那儿！（900 毫秒），它往前冲三步｜同（proto/run/src/dice.js:29,133）
- **L1-039** 悬念按差几点给：差 0～1 最紧：差得远就快，差一两点才慢｜同（proto/run/src/dice.js:128,132）
- **L1-040** 落定那一下：26 毫秒；掷出 20 是 40-40-40-40-90｜同（proto/run/src/dice.js:140）
- **L1-041** 下面一排加成：每颗心一个，做成的事一个小图，线索一张小纸条，支线一个：顺序：心、事、线索、支线；加 2 的写 +2；超过 8 个就挤紧｜同（proto/run/src/dice.js:58-59, proto/run/src/run.css:4-5, proto/run/src/duel.css:2,22-23）
- **L1-042** 加成一颗颗飞进骰子：全部出发 150～320 毫秒，每颗飞 220～250，越往后越密；到一颗数字涨一次，震 8｜stardust：绕半圈飞；paper：纸片一样飘着落；survival：一跳一跳；cyber：走直角（proto/run/src/dice.js:20-23,146-151）
- **L1-043** 飞的时候拖一点尾巴：320 毫秒消失｜stardust：圆点；paper：斜纸片；survival：细竖线；cyber：扁方块（proto/run/src/dice.js:74, proto/run/src/duel.css:6-7）
- **L1-044** 要越过门槛的那一颗，先停一口气：停 400 毫秒，飞 320，到了震 46，它那颗蹦起来，宠物往后跳；剩下的一把收掉｜同（proto/run/src/dice.js:24,144-153）
- **L1-045** 越过前说的话：等等……｜同（proto/run/src/dice.js:29,152）
- **L1-046** 本来就够的时候：加成照飞，不停顿：｜同（proto/run/src/dice.js:139,153）
- **L1-047** 掷出 20：加成不飞，一排退下去：80 毫秒后直接出结果｜同（proto/run/src/dice.js:153, proto/run/src/duel.css:4-5）
- **L1-048** 落在幸运面：先看着像输，它得意：才 {n}？ 停 620 毫秒，再静 280 毫秒，然后翻成金的｜同（proto/run/src/dice.js:25,29,142-143）
- **L1-049** 落在幸运面时加成一排变淡：透明度 0.32｜同（proto/run/src/duel.css:24）
- **L1-050** 没掷过、还有幸运：问你要不要再来：左边 88 像素圆钮，里面几颗星就是几颗幸运，写「再掷」，一直轻轻跳；右边一句「认了」｜同（proto/run/src/dice.js:162-166, proto/run/src/duel.css:11-17）
- **L1-051** 问的时候说的话：认输？｜同（proto/run/src/dice.js:29,166）
- **L1-052** 你不动，它一步步过来收你的骰子：700 毫秒一步，五步｜同（proto/run/src/dice.js:167）
- **L1-053** 骰子也能直接拎起来当作再掷：｜同（proto/run/src/dice.js:123,170）
- **L1-054** 星星一起飞进骰子，金色烧掉：每颗隔 34 毫秒，飞 340（拎着是 200）；震 12-30-24｜同（proto/run/src/dice.js:171-178）
- **L1-055** 再掷时说的话：还来？｜同（proto/run/src/dice.js:29,174）
- **L1-056** 再掷时加成一颗颗回到下面：每颗隔 26 毫秒，300 毫秒｜同（proto/run/src/dice.js:163）
- **L1-057** 重掷把幸运全花光，只能一次：没幸运就不问，直接算输｜同（proto/run/src/dice.js:157,171-173）
- **L1-058** 点一下就赶到下一个落点：滚、算加成、开局后两屏都能点｜同（proto/run/src/dice.js:68-71,123）
- **L1-059** 路上那颗飞回故事，变成段尾的小骰子：420 毫秒，倒着转 360 度，带着总数和颜色｜同（proto/run/src/dice.js:186-194）
- **L1-060** 关掉时整屏退下：460 毫秒｜同（proto/run/src/dice.js:52）
- **L1-061** 掷到一半返回，收干净：不给结果，不留在首页｜同（proto/run/src/dice.js:53, proto/run/src/open.js:74）
- **L1-062** 读屏：画面、按钮、加成都有名字：掷骰，阿蓬掷了 N；一颗心，加 1；花光 N 颗幸运，再掷一次；藏着一个「掷」按钮给键盘｜同（proto/run/src/dice.js:46,58,117,165）
- **L1-063** 减弱动态：直接出结果，步骤一步不少：每段最多等 120 毫秒｜同（proto/run/src/dice.js:70,72, proto/run/src/die.js:205）
- **L1-064** 没有三维画面时：网页直接给结果，画面一闪就回故事｜同（proto/run/src/dice.js:55）

## 开局
- **L1-065** 「跟我摇骰子／决定你的点数」：34 像素，两行，一个字一个字立起来，每字隔 42 毫秒，0.45 秒后开始；扔出去时往下退掉｜同（proto/run/src/dice.js:57,130, proto/run/src/run.css:38-41, proto/run/src/packs.js）
- **L1-066** 说门槛：掷到 11，我给你看样东西。｜同（proto/run/src/open.js:11, proto/run/src/packs.js）
- **L1-067** 赢了：它把纸条从脚边推过来，推推停停：走 350、270 毫秒，停 170，最后 340 毫秒推到你手里｜同（proto/run/src/open.js:21-37）
- **L1-068** 递的时候说的话：……拿去吧。｜同（proto/run/src/open.js:7,36）
- **L1-069** 纸条：浅黄纸，21 像素字，微微歪：宽 334，角度 -1.2 度｜同（proto/run/src/open.js:23-24, proto/run/src/duel.css:18-19）
- **L1-070** 「收进背包」：纸条缩小往下飞走，300 毫秒，震 14｜同（proto/run/src/open.js:24-25）
- **L1-071** 输了：它把那张纸晃两下，塞回屁股底下：晃 520 毫秒，塞 220，坐下震 22｜同（proto/run/src/open.js:38-44）
- **L1-072** 输了说的话：先不给，路上再问我。｜同（proto/run/src/open.js:7,42）
- **L1-073** 输了又没有线索可给时：没事，路上还有机会。｜同（proto/run/src/open.js:7,13）
- **L1-074** 点数不到 6：它分几点给你：我分你 {n} 点。｜同（proto/run/src/open.js:45-47）
- **L1-075** 一点一点飞过来，它那颗暗，你的数往上涨：每点隔 130 毫秒，飞 300，每点震 8｜同（proto/run/src/open.js:48）

## 分点
- **L1-076** 骰子里的光漏下来，落成横杠：60～620 毫秒陆续出发，每格 330 毫秒，每格震 4；漏完骰子变暗｜同（proto/run/src/open.js:65-67）
- **L1-077** 先替你分好：生命、幸运各四分之一，剩下给体力｜同（proto/run/src/open.js:5,52）
- **L1-078** 三个大数：生命、体力、幸运：44 像素，下面图标加名字｜同（proto/run/src/open.js:53, proto/run/src/run.css:13）
- **L1-079** 一条横杠三种颜色，两个把手拨开：红 #ff453a、黄 #f0b414、绿 #34c759；拨一格震 5｜同（proto/run/src/open.js:54-63, proto/run/src/run.css:15-16）
- **L1-080** 键盘左右键也能拨：「生命和体力之间」「体力和幸运之间」｜同（proto/run/src/open.js:55）
- **L1-081** 拨幸运时，台上骰子跟着变色、转给你看：170 毫秒变色，再转｜同（proto/run/src/open.js:58-59）
- **L1-082** 上限：生命 5、体力 10、幸运 5：加起来等于点数｜同（proto/run/src/open.js:4,57）
- **L1-083** 「出发」：它跳一下，260 毫秒后进故事｜同（proto/run/src/open.js:68）

## 输赢
- **L1-084** 光沿着地面，从你那颗往它那颗走，要几格就几格：掷出几点亮几格｜stardust：圆光点；paper：六角纸片；survival：圆火点；cyber：扁方格（proto/run/src/win.js:4-7,149-162,185）
- **L1-085** 险胜（赢 0～1）的节奏：走 420，最后两格各 230，压灭后静 260，定住 90（毫秒）｜同（proto/run/src/win.js:14）
- **L1-086** 赢 2～5的节奏：走 380，静 170，定住 60（毫秒）｜同（proto/run/src/win.js:15）
- **L1-087** 大胜（赢 6 以上）的节奏：走 300，静 110，定住 50，不卖关子（毫秒）｜同（proto/run/src/win.js:16）
- **L1-088** 掷出 20的节奏：一下到头 170，静得最久 430，定住 100（毫秒）｜同（proto/run/src/win.js:17）
- **L1-089** 险输（差 1～2）的节奏：伸过去够 460，够不着，620 毫秒退回来（毫秒）｜同（proto/run/src/win.js:18）
- **L1-090** 惨败（差 3 以上）的节奏：走到哪停在哪，760 毫秒退（毫秒）｜同（proto/run/src/win.js:19）
- **L1-091** 幸运翻盘的节奏：走几格就灭，再把它那颗的光一格格吸回来 320，静 200，定住 110（毫秒）｜同（proto/run/src/win.js:20）
- **L1-092** 路上快到 0.74 倍，结尾 0.86 倍：开局按原速｜同（proto/run/src/win.js:24）
- **L1-093** 从落定到能点，最多 3.85 秒：超了就少留尾巴｜同（proto/run/src/win.js:22-24,196）
- **L1-094** 够到了：它那颗压灭，全场暗下去：90 毫秒变暗｜同（proto/run/src/win.js:178-182,235-239）
- **L1-095** 光从你那颗放开，照到它、照到地、照到整个画面：620 毫秒走到天边｜stardust：推开一圈尘；paper：一层层剪开的纸；survival：掀起来的雪；cyber：一块块亮起来的石板（proto/run/src/win.js:26,240-245）
- **L1-096** 宠物被照出影子：光从你那颗的方向来｜同（proto/run/src/win.js:43-46,86-89）
- **L1-097** 掷出 20：二十个面，一面一片光推出去：0.62 秒再推一次，震 30｜stardust：碎星；paper：三角纸片带影子；survival：雾一样的边；cyber：亮线（proto/run/src/win.js:75-85,248）
- **L1-098** 幸运赢：金从地缝里一段段通过去：满 5 颗再来一道，铺得更远，天边也暖｜stardust：尘连成的线；paper：纸的折痕；survival：冰下的裂；cyber：砖缝（proto/run/src/win.js:56-61,246-247）
- **L1-099** 尘和雪飞起来：星尘 900 粒，末世 620 粒｜stardust：尘散开；paper：没有；survival：雪掀起来；cyber：没有（proto/run/src/win.js:98-103,163-169）
- **L1-100** 赢的震动：平常 45；险胜 70-40-40；掷出 20 是 50-40-40-40-110；幸运 30-30-60-30-90｜同（proto/run/src/win.js:241）
- **L1-101** 输的震动：16｜同（proto/run/src/win.js:252）
- **L1-102** 你赢，它泄气：愣住、看自己的骰子、拱两下、垂头、偷看你：时间不够就只愣住再垂头｜同（proto/run/src/win.js:202-211）
- **L1-103** 你输，它得意：装没事、憋着抖、憋不住欢呼：还能再掷时只演到装没事｜同（proto/run/src/win.js:212-218）
- **L1-104** 结尾输了：它收住，走过来，把自己那点光分你：1.29 秒开始走，1.72 秒到，两颗骰子挨近不压着，震 8｜同（proto/run/src/win.js:216-221,253-255）
- **L1-105** 差几格就留几格红点在地上，不写字：红 #ff4a32｜同（proto/run/src/win.js:6,160,253）
- **L1-106** 镜头推近再放开：险胜 1.17 倍，20 是 1.24，大胜不推｜同（proto/run/src/win.js:25,136-138,243）
- **L1-107** 演的时候点一下就往下走：光放开 320 毫秒以后才能点｜同（proto/run/src/win.js:194）
- **L1-108** 减弱动态：直接是结果，留 1.3 秒看清：｜同（proto/run/src/win.js:24,189-190）
- **L1-109** 演完收场：300 毫秒把亮的暗的都收掉｜同（proto/run/src/win.js:261-263）
- **L1-110** 画布补一层底色，地上才没有黑弧：｜同（proto/run/src/win.js:121-123）

## 故事里的骰子
- **L1-111** 段尾那颗小骰子，会自己晃一下：34 像素，点得到的范围多 9 像素；每 3.4 秒晃一次｜同（proto/run/src/run.js:44-56, proto/run/src/run.css:18-20）
- **L1-112** 滑到它时，宠物开口问：那边好像有东西，要不要看看？｜同（proto/run/src/run.js:54, proto/run/src/packs.js）
- **L1-113** 掷完变成带总数的小骰子：40 像素，绿、红、金三种｜同（proto/run/src/run.js:43,53, proto/run/src/run.css:21-22,67）
- **L1-114** 路上没掷过时接的那一句：阿蓬绕了一圈回来，什么也没找着。｜同（proto/run/src/run.js:56, proto/run/src/packs.js）
- **L1-115** 结尾那一掷从章末按钮飞过来：｜同（proto/run/src/run.js:75-76）
- **L1-116** 结尾那一掷说的话：最后一次，我陪你掷。｜同（proto/run/src/run.js:76）

## 规则
- **L1-117** 开局门槛 11：能改｜同（proto/run/src/packs.js, proto/run/src/run.js:39）
- **L1-118** 路上门槛 16：能改｜同（proto/run/src/packs.js, proto/run/src/run.js:56）
- **L1-119** 结尾门槛 22：能改｜同（proto/run/src/packs.js, proto/run/src/run.js:76）
- **L1-120** 掷出 20 直接过：加成不算｜同（proto/run/src/dice.js:145,157）
- **L1-121** 落在 1～幸运数 就赢：不看门槛；开局没有｜同（proto/run/src/dice.js:132,157）
- **L1-122** 加成：每颗心 1，做成的事每件 1、最多 3 件：｜同（proto/run/src/run.js:41-42）
- **L1-123** 加成：开局赢的线索 2（只在路上）：｜同（proto/run/src/run.js:42）
- **L1-124** 加成：做完支线 2（只在结尾）：｜同（proto/run/src/run.js:42）
- **L1-125** 路上那一掷没掷，不能掷结尾：网页没拦｜同（proto/run/src/run.js:73-74）

## 声音
- **L1-126** 掷骰全部声音：抓起、甩出、撞地、落定、加成、输赢各有声｜同（proto/run/src/dice.js:115,122,140,147, proto/run/src/win.js:260）
