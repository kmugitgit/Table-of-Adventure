import sys,pathlib,json,re,collections
sys.path.insert(0,str(pathlib.Path('tmp/pdfs/libs').resolve()))
from PIL import Image,ImageDraw
import pymupdf as fitz
root=pathlib.Path('.')
def yy(p):return json.loads(re.sub(r',\s*([}\]])',r'\1',p.read_text(encoding='utf-8-sig')))
pr=yy(root/'Table of adventure.yyp'); resources=[x['id']['path'] for x in pr['resources']]
manifest={'counts':dict(collections.Counter(x.split('/')[0] for x in resources)),'sprites':{},'rooms':{}}
for name in ['spr_main_chracter','spr_GreenSlime','spr_HeartBeet_crop','spr_HeartBeet','spr_wooden_hoe','spr_wooden_fishing_rod','spr_raw_copper','spr_raw_iron','spr_copper_bar','spr_iron_bar','spr_title','spr_restaurant','spr_wooden_sword']:
 p=root/'sprites'/name/(name+'.yy')
 if not p.exists():continue
 d=yy(p);seq=d['sequence']; frames=d['frames']; data={'width':d['width'],'height':d['height'],'frames':len(frames),'fps':seq['playbackSpeed'],'origin':[seq['xorigin'],seq['yorigin']]};manifest['sprites'][name]=data
 ims=[]
 for fr in frames[:13]:
  im=Image.open(p.parent/(fr['name']+'.png')).convert('RGBA')
  factor=96/max(im.size);im=im.resize((round(im.width*factor),round(im.height*factor)),Image.Resampling.NEAREST);ims.append(im)
 canvas=Image.new('RGB',(max(1,len(ims))*100,110),'#f6f4ff')
 for j,im in enumerate(ims):canvas.paste(im,(j*100+(100-im.width)//2,5),im)
 canvas.save(f'tmp/pdfs/{name}_sheet.png')
for name in ['rm_title','rm_survival','rm_restaurant_inside']:
 d=yy(root/'rooms'/name/(name+'.yy'));manifest['rooms'][name]=d['roomSettings']
pathlib.Path('tmp/pdfs/manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2),encoding='utf-8')
doc=fitz.open('C:/Users/user/Downloads/통합_워크북 중간_파일 (1).pdf');doc[5].get_pixmap(matrix=fitz.Matrix(3,3),clip=fitz.Rect(440,19,558,43)).save('tmp/pdfs/school_logo.png')
print(json.dumps(manifest,ensure_ascii=False,indent=2))
