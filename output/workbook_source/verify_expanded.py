import sys,json,hashlib,collections
from pathlib import Path
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE));import expanded_workbook as w
w.add_photo_records();w.add_sources()
root=w.ROOT;pdf=root/'output/pdf/최종결과 워크북.pdf';d=w.fitz.open(pdf)
index=json.loads((HERE/'확장판_페이지목록.json').read_text(encoding='utf-8'))
assert len(d)==len(index)==316
orig=[tuple(q['original']) for q in index if q['original']]
assert len(orig)==len(set(orig))==130
assert set(orig)==set([(0,i) for i in range(1,85)]+[(s,i) for s,n in [(1,17),(2,14),(3,15)] for i in range(1,n+1)])
outside=[];replacement=[];empty=[]
for i,pg in enumerate(d):
 text=pg.get_text()
 if len(text.strip())<40:empty.append(i+1)
 if '\ufffd' in text:replacement.append(i+1)
 for block in pg.get_text('dict')['blocks']:
  for line in block.get('lines',[]):
   for span in line['spans']:
    x0,y0,x1,y1=span['bbox']
    if x0<0 or y0<0 or x1>pg.rect.width+.3 or y1>pg.rect.height+.3:outside.append([i+1,span['text'],span['bbox']])
assert not outside,outside[:5]
assert not replacement,replacement
assert not empty,empty
images=collections.Counter(x[1] for q in w.b.pages for x in q['blocks'] if x[0]=='im')
captures={k:v for k,v in images.items() if 'captures/' in k}
assert max(captures.values())<=2,captures
assert len(captures)>=30
full=[]
for u in w.CODE_CATALOG:
 if u['scope']=='파일 전체':
  actual='\n'.join(block[1] for q in u['pages'] for block in q['blocks'] if block[0]=='rawcode')
  assert actual.splitlines()==w.b.source(u['path']).splitlines(),u['path']
  full.append(u['path'])
save=Path('C:/Users/user/AppData/Local/Table_of_adventure')
savechecks={}
for suffix,expected in [('a','87319CF64D597B8A331C0974069E7BD2F3856C72B4D35478B703B53027905D08'),('b','5FC926F641C8C5D36FAE323F9A13C3136102DB3AD6C52A897E669E525608AF88')]:
 f=save/f'progress_named_5a105e8b9d40e1329780d62ea2265d8a_{suffix}.json'
 v=hashlib.sha256(f.read_bytes()).hexdigest().upper();assert v==expected;savechecks[suffix]=v
subs={}
for sess in [8,9,10]:
 sub=w.fitz.open(root/f'output/pdf/{sess}차시_작성완료_워크북.pdf')
 expected=sum(q['session']==sess for q in index);assert len(sub)==expected
 subs[str(sess)]=len(sub)
report={'pages':len(d),'original_template_pages_covered':len(orig),'code_appendix_pages':sum(q['code'] is not None for q in index),'code_units':len(w.CODE_CATALOG),'full_source_files_verified':full,'distinct_gameplay_screenshots':len(captures),'max_same_screenshot_reuses':max(captures.values()),'out_of_page_text':outside,'replacement_char_pages':replacement,'empty_pages':empty,'session_pdfs':subs,'save_sha256_unchanged':savechecks,'final_pdf_mb':round(pdf.stat().st_size/1024**2,2)}
(HERE/'확장판_검수결과.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
print(json.dumps(report,ensure_ascii=True,indent=2))
