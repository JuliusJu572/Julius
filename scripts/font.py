"""Build a local, redistributable UI subset. Use Google Fonts ofl/notosanssc/NotoSansSC[wght].ttf."""
from pathlib import Path
import sys
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools import subset

base = Path(__file__).resolve().parents[1]
chars = ''.join(f.read_text() for f in (base/'game').glob('*.gd')) + '当前关卡已满关卡未解锁开始下一关飞行员暂停继续飞行返回主菜单每日挑战'
font = TTFont(sys.argv[1])
opts = subset.Options()
opts.layout_features = []
sub = subset.Subsetter(options=opts)
sub.populate(text=''.join(c for c in set(chars) if ord(c) > 126))
sub.subset(font)
font = instantiateVariableFont(font, {'wght': 620})
for n in font['name'].names:
    if n.nameID in (1, 2, 3, 4, 6, 16, 17):
        value = 'Regular' if n.nameID in (2, 17) else 'JuliusSC'
        n.string = value.encode(n.getEncoding())
font.save(base/'fonts/JuliusSC.ttf')
