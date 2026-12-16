# Julius

一架小飞机，越追越紧的彩点，还有值得折返去抢的六边形。

Julius 是一款用 Godot 4.8 制作的竖屏单指街机游戏，献给小时候玩过 Charles 的人。离线运行，无账号、广告或内购。游戏独立开发，与原作发行方无隶属关系。

<p align="center">
  <img alt="Julius 主画面" width="29%" src="docs/home.png">
  <img alt="滑动瞄准炮台" width="29%" src="docs/light.png">
  <img alt="笑脸的两串泪滴" width="29%" src="docs/boss15.png">
</p>

## 开始飞行

从任意位置按住并拖动。新存档默认 140% 灵敏度，位移分三次物理更新走完。松手可以重新落指，快速划过的整段路线都会检测碰撞。设置里可以调节灵敏度或改成跟随触点。桌面版支持鼠标拖动、方向键与空格键，按 Esc 暂停。

- **无尽**  彩点会排成飞翼、旋涡和交错的墙。第 75 秒起会有 Emoji 首领来访，击退可得 10 枚金币，坚持 20 秒它也会离开。尽量活久一点，打破全局和单机型纪录。试试看能否达成五分钟的「2016」。
- **冒险**  17 章共 255 关。204 个普通关每关 20–50 秒。每五关挑战一位 Emoji 首领，靠自动追击、抢道具和引敌反制取胜。门开后亲自飞出，留下的彩球依旧危险。
- **机库**  点首页的飞机，左右滑动切换 8 种固定特性的机型。金币解锁新机，局内只需专心走位。
- **图鉴**  点右下角奖杯，查看 51 位首领、61 种拾取物、30 项成就和 50 种特殊弹幕。点任一道具可单独试飞，首页表情会随机轮换，点按可以直接试打对应的首领。试飞不计入正式进度。

每关可分次获得通关、无伤和收集三颗星。普通关按关卡目标拾取 2 到 5 件道具，首领关要拾取 2 件。游戏自动保存最高进度和纪录。存档位于 Godot 的 `user://flight.json`，旁边会保留一份上次的有效存档。

## 0.7.1 · 航迹试飞

点右下角 **奖杯 → 道具 → 航迹试飞**，直接体验三种用走位控制的反击。拿到破空后滑动瞄准，0.70 秒自动冲出。纸火车沿你留下的弯路行驶，5.4 秒后沿最后方向开走。带着雷云先直飞再拐弯，让闪电在彩球之间接力。

<p align="center">
  <img alt="破空冲刺" width="29%" src="docs/flight-071/rush.png">
  <img alt="车厢依次过弯" width="29%" src="docs/flight-071/curve.png">
  <img alt="转角放电" width="29%" src="docs/flight-071/chain.png">
</p>

标准缺口环主开口恢复到 39.45°，环身从 36 颗减到 18 颗。来不及绕到主口时，等彩球稍微散开，从相邻两颗之间穿过去。[查看同手势对照、数值和回放命令](docs/release-0.7.1.md)

## 0.7.0 · 引开，再折返

- 在 **001** 拉开跟来的三个彩点，再折返抢爆墨。**004** 同时出现一对道具，飞到其中一个，另一个会消失。两边都能拿收集星。没有选牌或额外按键。
- **005** 先把红线引过折角，等它锁定再横移。也可以一直躲避，用自动弹和道具击退它。击败后最多再等 4 秒开门，亲自飞出才算成功。中弹后可拖动「最后两秒」，看清撞到哪一颗。
- 在奖杯的道具页试试黑洞、折尺和六件新画具。圆规跟着你绕纸心旋转，橡皮筋要先拉开，再回头。弹幕页新增数学曲线和彩球队列，一共 900 种节奏与间距组合。

[0.7.0 变更与实测](docs/release-0.7.0.md) · [道具实测](docs/tools-v2.md) · [首领反制](docs/duels-v2.md) · [逐关安排](docs/data/rooms.csv)

<p align="center">
  <img alt="第 004 关的两条路线" width="29%" src="docs/flight-070/choice.png">
  <img alt="第 005 关锁线" width="29%" src="docs/flight-070/lock.png">
  <img alt="中弹后拖动最后两秒" width="29%" src="docs/flight-070/review.png">
</p>

## 0.6.1 保留的改进

- 在奖杯的道具页点「炮台」，按住屏幕轻轻横划。瞄准上限减半，扫射从每秒 20 排增至 30 排。清彩点更密，对首领的伤害单独计时。[炮台实测](docs/shield-study.md#061-炮台试飞)
- 白纸上继续留下同色墨迹。新墨在 0.30 秒内干透，纸面不透明度最高 15%，飞散的短划都在活球下面。[墨迹显示与测试](docs/paint.md)
- iPhone 启动时显示纸飞机和彩点字标。用 Xcode 试玩可选 **Julius Play**，调试时选 **Julius**。[启动流程与故障排查](docs/export.md#在-iphone-上试飞)

## 弹幕试飞

**点右下角奖杯 → 弹幕 → 任选一个图案**。起飞前点「节奏」与「间距」，再在空白处拖动。节奏有原速、慢速、快速、突快、突慢和停冲。间距有宽松、标准和密集。共 900 种组合，选择「下一组」会沿用刚试过的设置。无尽模式自动混搭，试飞设置不会带进正式飞行。

预告位置会在整张纸上随机选择，锁定后不会移动。向左翻到第六页能试飞八组字母来信。缺口环每圈宽松 14 颗、标准 18 颗、密集 20 颗。沿着空隙的转向移动，彩点亮起白芯时留意它们会不会变速。[新增 20 种阵型的设计表](docs/data/patterns.csv)

<p align="center">
  <img alt="新增的十种阵型" width="29%" src="docs/patterns.png">
  <img alt="开飞之前切换速度和间距" width="29%" src="docs/choose.png">
  <img alt="下落的两行字母" width="29%" src="docs/hello.png">
</p>

## 蛛网和六件新道具

遇见蛛网，先看球的颜色。半灰的球已经被网拖住，仍会造成伤害。全彩的新球要等半秒才减速。网消失后，彩点恢复原色与正常速度。

<p align="center">
  <img alt="蛛网中的半灰彩点" width="29%" src="docs/web.png">
  <img alt="纸火车沿彩点扫过" width="29%" src="docs/train.png">
  <img alt="滚雪球越滚越大" width="29%" src="docs/snowball.png">
</p>

道具图鉴第九页有纸火车、滚雪球、三明治、纸蝶、红绿灯和纸皇冠。红灯期间可以穿过追兵之间的空隙，戴上皇冠时贴着彩点擦过能赚金币。菜单、飞行与首领战的九段公版乐谱选段换上了合成贝斯和调相键盘。

## 纸上的反击

短滑试着擦过彩点的边。靠得足够近又成功飞离，小飞机会冒出「!!!」。追踪球先在纸上长大一秒，密集时会微微让开。第 20 秒起，留意三角预告。打掉发射源能截住下一波，已经飞出的点仍要躲。

无尽每 4 秒尝试补给，场上最多 3 件。六边形外沿的彩色细线会逐渐缩短。捡到道具后，机头会冒出一个表情。新画具复用已有提示音。

- **炮台**把飞机固定在金圈里，滑动瞄准，抬手保持方向。预热 0.8 秒后每秒扫射 30 排。飞镖和炮台会让普通追兵逃开。
- **感应爆破**触发后在原地留下 2.4 秒的绿盘，飞离后还可以把追兵引回去。
- **爆墨**在拾取点清一次。红印轻轻收放两次，后来进入的点仍然危险。
- **三浪**固定朝上、右下、左下，转弯也能预判它会打到哪里。

[十八件纸上道具](docs/new-powers.md) · [八架飞机](docs/planes.png) · [51 位首领](docs/bosses.md) · [护盾与追兵](docs/shield-study.md) · [弹幕练习](docs/waves.md) · [渲染与碰撞对照](docs/performance.md)

![红色爆墨在 0 至 1.6 秒的半径变化](docs/red-scale.png)

[两代操作与判定对照](docs/flight-study.md) · [一代 11 项和二代 19 项道具](docs/item-study.md) · [彩点与换阵](docs/shooter-study.md) · [二代关卡与首领](docs/stage-study.md) · [54 个道具标记](docs/powers.png) · [音乐和音效来源](docs/audio.md)

<p align="center">
  <img alt="擦过后冒出的感叹号" width="29%" src="docs/near.png">
  <img alt="交叉点阵试验" width="29%" src="docs/cross.png">
  <img alt="红色爆墨和旋翼" width="29%" src="docs/print.png">
</p>

<p align="center">
  <img alt="红色爆墨" width="29%" src="docs/burst.png">
  <img alt="闭环回接路线" width="29%" src="docs/loop.png">
  <img alt="无尽爱心阵型" width="29%" src="docs/heart.png">
</p>

## 飞行画册

彩点消除时会在白纸上留下自己的颜色。墨迹贯穿整局，色层有透明度上限，密集时给仍在移动的彩点加白边。中弹后结算时点「中弹瞬间」，或从左下角的「飞行记录」翻看最近四张。画册保存在本机，点照片可以放大。零消除也会保存，试飞和过关不占位置。

<p align="center">
  <img alt="无尽第 76 秒的来访首领" width="29%" src="docs/visitor.png">
  <img alt="中弹一刻的完整画面" width="29%" src="docs/paper.png">
  <img alt="滑动查看 30 枚原创奖章" width="29%" src="docs/awards.png">
</p>

## 模拟飞手

默认飞手每 10 帧决定方向，第二种策略根据可见的道具和反制提示行动。成绩仅代表这一策略。正式游玩不会根据胜率自动改变难度。下列命令跑前五关、生成每次的输入与汇总，并重放首关。请给每次试验使用独立输出目录。

```sh
out=$(mktemp -d)
godot --headless --script scripts/mission_trials.gd -- "$out/screen" all 7101 4 default 1 5
python3 scripts/mission_summary.py "$out"
godot --headless --script scripts/mission_replay.gd -- "$out/screen/ch01/001-7101-default.json"
```

[旧版离线调参](docs/balance.md)采用统一时长，已在新时间表下禁用推荐与写回。以下命令可录制编排演示。

```sh
mkdir -p builds
godot --always-on-top --fixed-fps 30 --write-movie builds/showcase.avi --script scripts/showcase.gd
```

## 本地运行

使用 [Godot 4.8 stable 标准版](https://godotengine.org/download/archive/4.8-stable/) 打开 `project.godot` 并按 F5。在 macOS 上也可以双击 `Play Julius.command`。

```sh
godot --headless --import
godot --path .
```

Android、iOS 以及可移植数据包的操作见[构建说明](docs/export.md)。当前版本用于试玩，正式商店发行需要独立签名和审核。

## 项目结构

战斗与触控位于 `game/arena.gd`。主菜单、按键与场景切换位于 `game/main.gd`。动作为代码实时计算，表情图片来自 Noto Emoji。查阅[关卡节奏](docs/waves.md)、[星标与成就](docs/medals.md)和[声音来源](docs/audio.md)可了解设计及测试方法。

```sh
for test in tests/test_*.gd; do godot --headless --script "$test" || exit 1; done
```

全关流程测试使用受保护的模拟玩家。触控、碰撞、道具、判定顺序和存档另有独立测试。新增汉字时，使用 fontTools 运行 `python3 scripts/font.py /path/to/NotoSansSC.ttf`，输入为 [Noto Sans SC 原始可变字体](https://github.com/google/fonts/tree/main/ofl/notosanssc)。

## 开源许可

程序和文档使用 [MIT](LICENSE)。原创图标及程序绘制的美术按 CC BY 4.0 提供，项目音效和公版乐谱的改编录音按 CC0 提供。第三方资源各自保留许可，详见 [CREDITS.txt](CREDITS.txt)。开发和导出无需任何付费运行服务。
