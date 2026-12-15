# Julius 声音设计

## 乐谱与改编

配乐取自以下公版乐谱。项目根据历史印本手工录入选段，简化和弦、八度、声部与力度，用有限泛音的脉冲波和短促的拨弦音色重新渲染。所有循环均来自这些选段，没有使用原游戏音频、现成录音、现代编曲或外部音源库。

| 文件 | 来源和改编 |
|---|---|
| `audio/menu.wav` | Scott Joplin《The Entertainer》第一段，保留第一结尾，87 BPM，约 22 秒。主音偏柔和。 |
| `audio/run.wav` | 同曲第一、二段，取第二结尾，107 BPM，约 36 秒。主音的高频更明显。 |
| `audio/boss.wav` | Edvard Grieg《In the Hall of the Mountain King》钢琴版，第 2 至 25 小节，154 BPM，约 37 秒。旋律和低声部移至手机扬声器更容易听清的音区。 |

- Scott Joplin，John Stark & Son，1902 年初版，印版号 10-4，印刷页码 2–3。[美国国会图书馆目录](https://www.loc.gov/item/2023864238/) · [IMSLP，编号 02607](https://imslp.org/wiki/The_Entertainer_%28Joplin%2C_Scott%29) · [乐谱扫描件](https://s9.imslp.org/files/imglnks/usimg/8/80/IMSLP02607-Joplin_-_The_Entertainer.pdf)
- Edvard Grieg，《Peer Gynt Suite No. 1, Op. 46》第四曲，作曲家本人钢琴改编，Leipzig，Edition Peters，约 1910 年版，印版号 9563，印刷页码 16–17。[IMSLP，编号 66080](https://imslp.org/wiki/Peer_Gynt_Suite_No.1%2C_Op.46_%28Grieg%2C_Edvard%29) · [乐谱扫描件](https://s9.imslp.org/files/imglnks/usimg/c/ca/IMSLP66080-PMLP02533-Grieg_Peer_Gynt_Suite_I_Op_46_Peters_9563.pdf#page=16)

## 音效与授权

界面点击、气泡、拾取、擦过、撞击、纸张解体、过关、选牌和破纪录音效都由脚本用短促的频率滑动、噪声和衰减包络生成。项目将对音效、乐谱简化改编与渲染录音可以主张的权利按 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) 放弃至法律允许的程度。两部原曲与所用历史印本属于公版。渲染和播放代码沿用项目的代码许可。

## 构建与验证

仓库直接提供 24 kHz、单声道、16 位 PCM WAV，全部音频合计约 4.5 MiB。正常运行游戏只需 Godot。重新制作时在仓库根目录执行以下命令，建议 Python 3.11+ 和 NumPy。

```sh
python3 -m venv /tmp/julius-audio
/tmp/julius-audio/bin/python -m pip install numpy
/tmp/julius-audio/bin/python scripts/render_audio.py
godot --headless --path . --import
godot --headless --path . --script tests/test_audio.gd
```

渲染器固定随机种子。音频切换和音量设置由 `game/audio.gd` 处理，三个循环随场景切换交叉淡入淡出。短时间内大量重复的气泡、拾取和擦弹事件会合并，音效变调使用独立的随机数生成器，避免影响关卡和卡牌随机性。
