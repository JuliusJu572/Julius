# Julius 声音设计

## 乐谱与改编

菜单保留一把带弹簧混响的钢弦吉他。起飞后，拨奏低音和短和弦轮流落下，电钢琴与弱音吉他每八小节交换一次主旋律。Boss 战加快速度，让吉他先出场，把几句高音回答抬回原谱音区。两首选段都移到 E 小调，切换时保留相同的低音色彩。

| 文件 | 公版钢琴谱选段 | 四分音符速度 | 循环长度 |
|---|---|---:|---:|
| `audio/menu.wav` | Isaac Albéniz《西班牙之歌》Op. 232 第一首《前奏曲》，第 4 页开头 8 小节 | 76 BPM | 18.95 秒 |
| `audio/run.wav` | Scott Joplin《Magnetic Rag》，第二段 16 小节，采用第一结尾 | 118 BPM | 32.54 秒 |
| `audio/boss.wav` | 同一段的加速演绎，吉他高音更明显 | 150 BPM | 25.60 秒 |

**菜单乐谱**取自巴塞罗那 Casa Dotesio 的印版号 22。罗切斯特大学 Sibley 音乐图书馆将[馆藏扫描件](https://urresearch.rochester.edu/institutionalPublicationPublicView.action?institutionalItemVersionId=12871)标为公版。[IMSLP 版本记录](https://imslp.org/wiki/Chants_d%27Espagne,_Op.232_%28Alb%C3%A9niz,_Isaac%29)将这套未印年份的再版谱记为约 1901 年。对照[钢琴原谱](https://urresearch.rochester.edu/fileDownloadForInstitutionalItem.action?itemId=13007&itemFileId=30118)，合并八度，简化装饰音和延长和弦。

**飞行和 Boss 乐谱**采用纽约 Scott Joplin Music Publishing Co. 于 1914 年出版的《Magnetic Rag》。[美国国会图书馆馆藏](https://tile.loc.gov/storage-services/public/music/musihas-200033258/musihas-200033258.pdf#page=2)可核对题名和出版年份。[IMSLP 版本目录](https://imslp.org/wiki/Magnetic_Rag_%28Joplin%2C_Scott%29)的 05484 号文件收录历史版面的影印件，经 Dover 于 1988 年重印。录谱只取[影印件第 2 页](https://s9.imslp.org/files/imglnks/usimg/b/be/IMSLP05484-Joplin_-_Magnetic_Rag.pdf#page=2)反复记号至第一结尾的旧谱音符。保留低音和原谱和弦，省略倚音，合并连音和八度，选取右手上声部为旋律。

摇摆感来自八分音符的时值与力度处理。飞行时，后半拍的音在一拍的 61.5% 处起音。Boss 战则在 58.5% 处起音。脚本只演奏谱中的声部，模拟拨弦位置、钢弦泛音、琴槌敲击簧片、放大器饱和和立体声弹簧混响。短延时和混响采用循环卷积，使末尾的余响延续到下一轮。渲染器完全离线，无需任何游戏安装包、现成录音、MIDI 或采样库。

## 擦过、消除与拾取

对照[实机录像 2 分钟附近](https://www.youtube.com/watch?v=nkTeyRU6YVw&t=120s)，在 25 帧画面中，右下角两次出现「!!!」气泡，约在 120.84–121.16 秒和 121.44–121.80 秒。用 5 毫秒窗口测量整段录音的均方根电平，两次都能看到约 0.17 秒的高频突起，约 40–50 毫秒抬升，末尾很快收住。低频没有同步大幅抬升。整段录音还包含配乐、其他效果和录屏延迟，无法由此确定单个原声文件的精确波形或音量。

Julius 独立合成了三种触感。下表的时长和增益是本项目的设计值，渲染器不读取参考音轨。

| 场景 | 素材 | 长度 | 增益 | 动作 |
|---|---|---:|---:|---|
| 消除彩点 | `pop.wav` | 76 ms | −13 dB | 墨滴落纸，两次压力变化后迅速消退。首颗原速播放，随连击逐渐升高，32 连击时达到 1.5 倍速。断连后恢复原速。 |
| 擦过 | `graze.wav` | 180 ms | −10.5 dB | 纸边擦过，44 毫秒内由轻变响，纹理逐渐变亮，末尾 17 毫秒收住。两次提示至少相隔 480 毫秒。 |
| 普通拾取 | `pickup.wav` | 172 ms | −8 dB | 湿纸边缘揭起，快速起音后留下较亮的短尾音。 |

## 技能音效与授权

连击按真实消除数量计算。同一瞬间爆开的多个彩点共用一次墨滴声，下一次响起时会跟上当前连击数。音量固定，声音逐渐变高、变短。

定时道具剩余 1.5 秒时，播放一次约 48 毫秒的到期提示。`expire` 复用 `tap.wav`，以 1.36 倍速、−10.5 dB 播放，独立于界面点击。330 毫秒内的多次提醒合并成一次。

游戏用九个通用音效文件和五个技能音效文件支持十五种声音事件。技能音效用滤波噪声、短促的压力脉冲和随机的纸屑摩擦声合成。每次拾取只触发一次对应的音效，不叠加通用拾取声。音量控制在 −15 至 −12 dB，重复触发有独立冷却时间。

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

将 `--music-only` 换成 `--powers-only` 可以单独渲染五个技能音效。省略参数会渲染所有音乐和音效。脚本固定随机种子，检查每个循环的首尾采样差与整体电平。测试核对导入后的声道、采样率、按原谱拍数推算的时长、循环边界、开关和交叉淡化。`game/audio.gd` 用 0.3 秒完成场景切换，限制同时播放的重复音效。连击变调由消除数量决定。
