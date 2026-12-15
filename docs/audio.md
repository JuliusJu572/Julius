# Julius 声音设计

## 乐谱与改编

三段音乐都改编自 Isaac Albéniz（伊萨克·阿尔贝尼斯）《西班牙之歌》Op. 232 第一首《前奏曲》（Prélude）。菜单先让独奏和低音和弦轮流出现。起飞时，旋律和反复拨响的同一个音交替，形成连续的十六分音符。进入 Boss 战后，速度加快，重音和弦插进原有节奏。

手工录谱依据巴塞罗那 Casa Dotesio 的钢琴谱，印版号 22。罗切斯特大学 Sibley 音乐图书馆将[馆藏扫描件](https://urresearch.rochester.edu/institutionalPublicationPublicView.action?institutionalItemVersionId=12871)标为公版。[IMSLP 版本记录](https://imslp.org/wiki/Chants_d%27Espagne,_Op.232_%28Alb%C3%A9niz,_Isaac%29)将这套未印年份的再版谱记为约 1901 年。选段位置按[原谱 PDF](https://urresearch.rochester.edu/fileDownloadForInstitutionalItem.action?itemId=13007&itemFileId=30118)标注。

| 文件 | 原谱选段 | 四分音符速度 | 循环长度 |
|---|---|---:|---:|
| `audio/menu.wav` | 第 4 页开头 8 小节，合并八度，简化装饰音和延长和弦 | 76 BPM | 18.95 秒 |
| `audio/run.wav` | 第 2 页，第 1–24 小节，低八度加厚左手，右手闷音 | 112 BPM | 38.57 秒 |
| `audio/boss.wav` | 第 2–3 页，第 17–36 小节，压低重音和弦的音区 | 146 BPM | 24.66 秒 |

三段统一从 G 小调移至 E 小调。渲染器模拟拨弦位置、钢弦的泛音衰减、拨片摩擦、放大器饱和和立体声弹簧混响。短延时和混响采用循环卷积，末尾的余响自然延续到下一轮。原始素材仅来自历史乐谱，未使用电影或游戏录音、现代吉他谱、现成 MIDI 或采样音源。

## 音效与授权

游戏保留九种通用短音效，另有五种技能音效。技能音效用滤波噪声、短促的压力脉冲和随机的纸屑摩擦声合成。每次拾取只触发一次对应的音效，不叠加通用拾取声。音量控制在 −15 至 −12 dB，重复触发有独立冷却时间。

| 道具与编号 | 素材 | 长度 | 听感 |
|---|---|---:|---|
| 爆墨 0 | `splash.wav` | 240 ms | 一记低沉的湿响，跟着几滴碎墨 |
| 滚刷 4 | `roller.wav` | 440 ms | 滚筒压纸，刷过纸纹再提起 |
| 炮台 24 | `foil.wav` | 320 ms | 一把金箔纸屑散开的轻响 |
| 折光 1、棱镜 26 | `ray.wav` | 310 ms | 短促气流从亮到暗 |
| 传送门 27 | `warp.wav` | 340 ms | 纸张向内收拢又弹开 |

`game/audio.gd` 的 `power(id)` 接收道具编号，未在表中列出的道具使用通用拾取声。技能音效和其他音效共用设置里的音效开关。

项目将对上述改编、渲染录音和音效可以主张的权利按 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) 放弃至法律允许的程度。渲染和播放代码沿用项目 MIT 许可。

## 构建与验证

仓库包含 32 kHz 立体声音乐和 24 kHz 单声道音效，均为 16 位 PCM WAV。正常运行游戏只需 Godot。重新渲染时建议使用 Python 3.11 以上版本和 NumPy。

```sh
python3 -m venv /tmp/julius-audio
/tmp/julius-audio/bin/python -m pip install numpy
/tmp/julius-audio/bin/python scripts/render_audio.py --music-only
godot --headless --path . --import
godot --headless --path . --script tests/test_audio.gd
```

将 `--music-only` 换成 `--powers-only` 可以单独渲染五个技能音效。省略参数会渲染所有音乐和音效。脚本固定随机种子，检查每个循环的首尾采样差与整体电平。测试核对导入后的声道、采样率、按原谱拍数推算的时长、循环边界、开关和交叉淡化。`game/audio.gd` 用 0.3 秒完成场景切换，限制同时播放的重复音效，音效变调使用独立随机数生成器。
