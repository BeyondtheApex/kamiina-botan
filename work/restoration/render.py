from pathlib import Path
import base64,sys,getpass,time,requests,io
from PIL import Image
sys.path.insert(0,str(Path('desktop/scene_studio').resolve()))
import studio
d=Path(__file__).resolve().parent
assert studio.API=='https://generativelanguage.googleapis.com/v1beta/interactions'
key=getpass.getpass('Key: ').strip()
headers={'Api-Revision':'2026-05-20','x-goog-api-key':key}
for name in sys.argv[1:]:
 p=d/name
 job=p/'job.json'
 if (p/'result.json').exists():continue
 if not job.exists():
  body=dict(model=studio.MODEL,background=True,generation_config={'thinking_level':'high'},response_format=dict(type='image',image_size='4K',mime_type='image/png',aspect_ratio='1:1'))
  paths=[p/'main.png',p/'ref.jpg']
  body['input']=[dict(type='image',mime_type='image/'+('jpeg' if f.suffix=='.jpg' else 'png'),data=base64.b64encode(f.read_bytes()).decode()) for f in paths]+[dict(type='text',text=(p/'prompt.txt').read_text(encoding='utf8'))]
  (p/'submitted').touch(exist_ok=False)
  r=requests.post(studio.API,headers=headers,json=body,allow_redirects=False,timeout=(30,260))
  if not r.ok:
   print(r.status_code,r.json().get('error',{}).get('message','').replace(key,'[redacted]')[:350]);break
  reply=r.json()
  studio.save(job,dict(id=reply['id']))
  print(name,reply['status'],flush=True)
for _ in range(100):
 pending=False
 for name in sys.argv[1:]:
  p=d/name
  if (p/'result.json').exists() or not (p/'job.json').exists() or (p/'stopped').exists():continue
  pending=True
  try:
   r=requests.get(studio.API+'/'+studio.read(p/'job.json')['id'],headers=headers,timeout=(25,320),allow_redirects=False)
   if not r.ok:
    print('fetch',r.status_code,flush=True);continue
   reply=r.json()
   if reply['status']=='completed':
    studio.receive(p,reply)
    print(name,reply.get('usage'),flush=True)
   elif reply['status'] in ['failed','cancelled']:
    print(name,reply['status'],str(reply.get('error'))[:180],flush=True)
    (p/'stopped').touch()
  except requests.exceptions.RequestException as e: print(type(e).__name__,flush=True)
 if not pending:break
 time.sleep(12)
