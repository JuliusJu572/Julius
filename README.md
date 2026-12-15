# Julius

一架小飞机，越追越紧的彩点，还有值得折返去抢的六边形。

Julius 是一款用 Godot 4.8 制作的竖屏单指街机游戏，献给小时候玩过 Charles 的人。离线运行，无账号、广告或内购。游戏独立开发，与原作发行方无隶属关系。

<p align="center">
  <img alt="Julius 主画面" width="29%" src="docs/home.png">
  <img alt="固定炮台的旋转扫射" width="29%" src="docs/light.png">
  <img alt="笑脸的两串泪滴" width="29%" src="docs/boss15.png">
</p>

## 开始飞行

从任意位置按住并拖动。默认手指与飞机位移相同，松手可以重新落指，快速划过的整段路线都会检测碰撞。设置里可以调节灵敏度或改成跟随触点。桌面版支持鼠标拖动、方向键与空格键，按 Esc 暂停。

- **无尽**  彩点会排成飞翼、旋涡和交错的墙。第 75 秒起会有 Emoji 首领来访，击退可得 10 枚金币，坚持 20 秒它也会离开。尽量活久一点，打破全局和单机型纪录。试试看能否达成五分钟的「2016」。
- **冒险**  17 章共 255 关。普通关坚持 60 秒，首领关靠自动追击和拾取道具击败 Emoji。门开后亲自飞出，留下的彩球依旧危险。
- **机库**  点首页的飞机，左右滑动切换 8 种固定特性的机型。金币解锁新机，局内只需专心走位。
- **图鉴**  点右下角奖杯，查看首领、36 种拾取物和 30 项成就。点任一道具可单独试飞，首页表情会随机轮换，点按可以直接试打对应的首领。试飞不计入正式进度。

每关可分次获得通关、无伤和收集三颗星。普通关要拾取 6 件道具，首领关要拾取 2 件。游戏自动保存最高进度和纪录。存档位于 Godot 的 `user://flight.json`，旁边会保留一份上次的有效存档。

## 0.4.0 的节奏与道具

金圈里的炮台会留在原地，五秒自动转两圈。走出金圈仍可借它清出的通道飞行。无尽的 17 种基础阵型之间会插入爱心、问候语、笑脸和星星。 [录像分析与道具玩法](docs/flight-study.md) · [36 个矢量道具标记](docs/powers.png) · [三个场景的吉他配乐](docs/audio.md)

<p align="center">
  <img alt="红色爆墨" width="29%" src="docs/burst.png">
  <img alt="闭环回接路线" width="29%" src="docs/loop.png">
  <img alt="无尽爱心阵型" width="29%" src="docs/heart.png">
</p>

## 飞行画册

彩点消除时会在白纸上留下自己的颜色。墨迹贯穿整局，色层有透明度上限，密集时给仍在移动的彩点加白边。中弹后结算时点「中弹瞬间」，或从左下角的「飞行记录」翻看最近四张。画册保存在本机，点照片可以放大。零消除也会保存，试飞和过关不占位置。

<p align="center">
  <img alt="无尽第 76 秒的笑脸首领" width="29%" src="docs/visitor.png">
  <img alt="中弹一刻的完整画面" width="29%" src="docs/paper.png">
  <img alt="滑动查看 30 枚原创奖章" width="29%" src="docs/awards.png">
</p>

## 模拟飞手

模拟飞手每 10 帧判断一次是否转弯、躲避或追道具。游戏使用版本固定的强度表，正式游玩不根据玩家成绩改变难度。通过 [离线调参说明](docs/balance.md) 可以复现全关筛查和前后配对实验。0.4.0 的两轮冒险测量逐局一致。通过双重复测的四关，独立检查共从 6 局过关升至 17 局，每组 32 局。成绩只代表模拟飞手。

```sh
godot --headless --script scripts/balance.gd -- --calibrate --all
```

命令生成 `builds/balance.json`。追加 `--apply` 才会按两轮校验结果更新强度表。下面的命令可录制 42 秒演示，包括八件道具的编排试飞、两局无尽节选、首领与中弹画册。

```sh
mkdir -p builds
godot --fixed-fps 30 --write-movie builds/showcase.avi --script scripts/showcase.gd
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
