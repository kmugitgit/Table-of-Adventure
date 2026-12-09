import sys,json,re,hashlib,collections
from pathlib import Path
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'output/workbook_source/assets/libs'))
import pymupdf as fitz
from PIL import Image,ImageDraw
pdf=ROOT/'output/pdf/코드 설명.pdf';d=fitz.open(pdf);tmp=ROOT/'tmp/pdfs/code_explanation';tmp.mkdir(exist_ok=True)
coverage=json.loads((HERE/'source_coverage.json').read_text(encoding='utf-8'))
manifest=json.loads((ROOT/'tmp/pdfs/explain_code_manifest.json').read_text(encoding='utf-8'))
explanations=json.loads((HERE/'line_explanations.json').read_text(encoding='utf-8'))
assert len(coverage)==len(manifest)==177
assert len(explanations)==sum(len(u['text'].splitlines()) for u in manifest)==7221
assert not json.loads((HERE/'unhandled_lines.json').read_text(encoding='utf-8'))
for actual,original in zip(coverage,manifest):assert actual['sha256']==hashlib.sha256(original['text'].encode()).hexdigest()
outliers=[];empty=[];badglyph=[];alltext=[]
for i,pg in enumerate(d):
 txt=pg.get_text();alltext.append(txt)
 if len(txt.strip())<35:empty.append(i+1)
 if '\ufffd' in txt:badglyph.append(i+1)
 for b in pg.get_text('dict')['blocks']:
  for ln in b.get('lines',[]):
   for s in ln['spans']:
    x0,y0,x1,y1=s['bbox']
    if x0<0 or y0<0 or x1>pg.rect.width+.3 or y1>pg.rect.height+.3:outliers.append((i+1,s['text'],s['bbox']))
 pg.get_pixmap(matrix=fitz.Matrix(1,1)).save(tmp/f'page_{i+1:04}.png')
for a in range(0,len(d),24):
 sheet=Image.new('RGB',(6*230,4*346),'#dce1df');dr=ImageDraw.Draw(sheet)
 for k in range(24):
  if a+k>=len(d):break
  im=Image.open(tmp/f'page_{a+k+1:04}.png');im.thumbnail((222,315));x=(k%6)*230+4;y=(k//6)*346+3;sheet.paste(im,(x,y));dr.text((x+2,y+318),str(a+k+1),fill='black')
 sheet.save(tmp/f'contact_{a//24+1:02}.jpg')
assert not empty,empty
assert not badglyph,badglyph
assert not outliers,outliers[:5]
# No extra source file is introduced as an explanation block.
sourcepaths=sorted(set(q['path'] for q in coverage))
report={'pages':len(d),'source_code_blocks':len(coverage),'explained_logical_lines_including_comments_and_blanks':len(explanations),'source_files':sourcepaths,'shader_glsl_sources_added':False,'unknown_line_cases':0,'out_of_page_spans':outliers,'replacement_glyph_pages':badglyph,'empty_pages':empty,'rendered_pages':len(d),'contact_sheets':(len(d)+23)//24,'pdf_mb':round(pdf.stat().st_size/1024**2,2)}
(HERE/'검수결과.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(report,ensure_ascii=True,indent=2))
