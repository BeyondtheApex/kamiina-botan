from pathlib import Path
d=Path(__file__).resolve().parent
from PIL import Image,ImageOps
import json
out=Path('assets/folio')
im=Image.open(next(Path("C:/Users/kaiwe/Pictures").glob('Weixin Image_20261217*_10_27.jpg')))
im.crop((0,0,120,770)).save(out/'botan-leaf.jpg',quality=98,subsampling=0)
for name in ['botan','ibuki']:
 p=d/name
 for i in range(6):
  a=Image.open(p/f'{i}.png')
  size=2048 if i in ([1,4,5] if name=='botan' else [1,2,3,4,5]) else 1600
  a=a.resize((size,size),Image.Resampling.LANCZOS)
  if name=='botan' and i==0:
   a=a.point([round(x*.63+101) for x in range(256)]+[round(x*.57+113) for x in range(256)]+[min(255,round(x*.24+198)) for x in range(256)])
  if name=='botan' and i==4:
   art=Image.new('RGBA',(size,size))
   art.alpha_composite(a.resize((1495,1495),Image.Resampling.LANCZOS),(282,254))
   a=art
  if name=='ibuki' and i>=4:
   shadow=Image.new('RGBA',a.size,'#355ca9')
   shadow.putalpha(a.getchannel('A'))
   a=shadow
  a.save(out/f'{name}-{i}.webp',quality=96,method=5)
 u=json.loads((p/'result.json').read_text())['usage']
 print(name,(u['total_input_tokens']*1.5+u['total_thought_tokens']*7.5+u['total_output_tokens']*30)/1e6,flush=True)