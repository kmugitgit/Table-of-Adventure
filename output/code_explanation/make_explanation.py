import sys,re,json,html,hashlib,collections,math
from pathlib import Path
HERE=Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(ROOT/'output/workbook_source/assets/libs'))
from reportlab.pdfgen import canvas
from reportlab.platypus import SimpleDocTemplate,Paragraph,Spacer,PageBreak,KeepTogether,Table,TableStyle,Flowable
from reportlab.platypus.tableofcontents import TableOfContents
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.colors import HexColor,white
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
import pymupdf as fitz
from PIL import Image,ImageDraw
from knowledge import SPECIAL,NATIVE,GROUPS
_eng=json.loads((HERE/'english_comments.json').read_text(encoding='utf-8'))
_kor=(HERE/'comment_translations.txt').read_text(encoding='utf-8').splitlines()
assert len(_eng)==len(_kor)
COMMENTS=dict(zip(_eng,_kor))
TMP=ROOT/'tmp/pdfs/code_explanation';TMP.mkdir(parents=True,exist_ok=True)
MANIFEST=ROOT/'tmp/pdfs/explain_code_manifest.json';UNITS=json.loads(MANIFEST.read_text(encoding='utf-8'))
REPORT=ROOT/'output/pdf/최종결과 워크북.pdf';OUT=ROOT/'output/pdf/코드 설명.pdf'
if not REPORT.exists():REPORT=ROOT/'output/pdf/10조_워크북.pdf'
pdfmetrics.registerFont(TTFont('K','C:/Windows/Fonts/malgun.ttf'));pdfmetrics.registerFont(TTFont('KB','C:/Windows/Fonts/malgunbd.ttf'))
W,H=595.276,841.89;M=43;CW=W-2*M
INK=HexColor('#202328');GRAY=HexColor('#626971');ACC=HexColor('#175b53');LIGHT=HexColor('#f2f5f4')
BODY=ParagraphStyle('body',fontName='K',fontSize=9.1,leading=14.2,wordWrap='CJK',textColor=INK,spaceAfter=7)
SM=ParagraphStyle('sm',parent=BODY,fontSize=7.7,leading=11.5,spaceAfter=5,textColor=GRAY)
TITLE=ParagraphStyle('title',parent=BODY,fontName='KB',fontSize=21,leading=29,textColor=ACC,spaceAfter=15)
HEAD=ParagraphStyle('head',parent=BODY,fontName='KB',fontSize=13,leading=20,textColor=ACC,spaceAfter=10)
SUB=ParagraphStyle('sub',parent=BODY,fontName='KB',fontSize=10.2,leading=16,spaceBefore=8,spaceAfter=6)
LINE=ParagraphStyle('line',parent=BODY,leftIndent=35,firstLineIndent=-35,spaceAfter=8)
def E(s):return html.escape(str(s)).replace('\n','<br/>')
def para(s,style=BODY):return Paragraph(E(s),style)
def boldline(label,s):return Paragraph('<b>'+E(label)+'</b> '+E(s),LINE)
def table(rows,widths):
 t=Table([[para(c,SM if i==0 else BODY) for c in r] for i,r in enumerate(rows)],colWidths=widths,hAlign='LEFT')
 t.setStyle(TableStyle([('BACKGROUND',(0,0),(-1,0),LIGHT),('GRID',(0,0),(-1,-1),.35,HexColor('#d6ddda')),('VALIGN',(0,0),(-1,-1),'TOP'),('LEFTPADDING',(0,0),(-1,-1),8),('RIGHTPADDING',(0,0),(-1,-1),8),('TOPPADDING',(0,0),(-1,-1),6),('BOTTOMPADDING',(0,0),(-1,-1),6)]));return t

TOKENS=dict(x='가로 좌표',y='세로 좌표',col='열 번호',row='행 번호',columns='가로 칸 수',rows='세로 칸 수',width='너비',height='높이',left='왼쪽 경계',right='오른쪽 경계',top='위 경계',bottom='아래 경계',radius='반지름',strength='효과 세기',depth='그리기 깊이',room_id='방 리소스',tile_size='타일 한 칸의 픽셀 크기',hp='체력',max_hp='최대 체력',hunger='허기',max_hunger='최대 허기',mana='마나',max_mana='최대 마나',xp='경험치',level='레벨',amount='수량',item_id='아이템 문자열 ID',water='저장된 물의 양',growth='누적 성장 시간',stage_minutes='단계별 성장 시간',state='현재 상태',time='시간',timer='남은 시간 또는 누적 타이머',duration='지속 시간',power='세기',t='진행 시간',dt='이번 갱신의 경과 초',spr='스프라이트 참조',st='기능 상태 struct',data='저장 또는 처리 데이터',layout='UI 배치 정보',bounds='UI 경계 사각형',slot='슬롯',slots='슬롯 배열',index='배열 인덱스',i='반복 인덱스',j='반복 인덱스',k='반복 인덱스',count='개수',total='전체 수 또는 누적 합',covered='가려진 표본점 수',target='목표값 또는 대상',hero='주인공 인스턴스',player='주인공 인스턴스',world='월드 상태 struct',camera='카메라 참조',filename='저장 파일 이름',handle='파일 핸들',revision='저장 개정 번호',previous='이전 저장 정보',seed='난수 시드',family_map='지형 종류 1차원 배열',tile_cache='저장용 타일 캐시',changes='변경된 칸 기록',phase='진행 단계',progress='진행도',input='투입 재료',output='결과물',recipe='레시피 정보',recipes='레시피 목록',menu='등록 메뉴',customer='손님 상태',chair='의자 인스턴스',table='식탁 인스턴스',price='판매 가격',gold='골드',facing='바라보는 방향',image_index='표시할 스프라이트 프레임 번호',image_speed='자동 프레임 진행 속도',image_xscale='가로 그림 배율',image_yscale='세로 그림 배율',sprite_index='현재 스프라이트',object_index='오브젝트 리소스 종류',id='현재 인스턴스 참조',room='현재 방 리소스',room_width='현재 방의 가로 크기',room_height='현재 방의 세로 크기',delta_time='지난 Step 이후 마이크로초',inventory_selected_slot='선택된 가방 칸 번호',inventory_open='가방 열림 여부',inventory_columns='가방 열 수',inventory_rows='가방 행 수',inventory_slots='전역 가방 슬롯 배열',player_gold='보유 골드',walk_phase='대기·걷기 애니메이션 위상',walk_frame_count='걷기 프레임 수',walk_start_frames='방향별 걷기 시작 프레임 배열',idle_frames='방향별 대기 시작 프레임 배열',attack_frames='방향별 공격 프레임 배열',move_speed='한 Step 기준 이동 속도',follow_camera='따라가기 카메라',attack_timer='공격 자세 남은 시간',attack_seconds='공격 자세 유지 초',tool_cooldown_timer='도구 재사용 대기',hurt_timer='피격 무적 남은 시간',knock_x='가로 넉백 속도',knock_y='세로 넉백 속도',hurt_flash='피격 번쩍임 세기',gameplay_input_blocked='게임 조작 차단 여부',menu_page='현재 메뉴 상태',item_book_open='도감 열림 여부',game_minutes='누적 게임 분',terrain_tilemap='지형 타일맵 참조',u_hole='GPU 구멍 uniform의 위치 핸들',base_w='기본 카메라 너비',base_h='기본 카메라 높이',surface_w='기존 서피스 너비',surface_h='기존 서피스 높이',window_w='창 가로 픽셀',window_h='창 세로 픽셀',steps='확대 단계',tier='물고기 등급',tier_weights='등급별 선택 가중치',tension='낚싯줄 장력',reel='감은 양',wait_min='최소 입질 대기 초',wait_max='최대 입질 대기 초',bite='챔질 제한 초',rate='초당 감는 양',calm_min='최소 평온 시간',calm_max='최대 평온 시간',warn='경고 시간',dash='날뛰기 시간',drift='장력 편향 속도',wobble='평소 장력 흔들림',wander='적정 구간 이동 폭',decay='감은 양 감소 속도',tiles='타일 기록',crops='작물 기록',wet='밭의 젖음 여부',room_name='방 이름 문자열',saved_at='저장 시각',version='저장 형식 버전',path='이동 경로',speed='이동 속도',damage='피해량',max_monsters='동시 몬스터 수 상한',spawn_interval='스폰 시도 간격',spawn_chance='스폰 시도 성공 확률',density='배치 밀도',boost='배치 배율',uid='식당 고유 번호',placed_record='설치물 저장 기록',removed='제거됨 여부',stump='나무 밑동 여부',visible='보임 여부')
TOKEN_PARTS={'wild':'야생','farm':'농사','crop':'작물','fishing':'낚시','wfish':'낚시','restaurant':'식당','furnace':'화로','monster':'몬스터','player':'플레이어','hero':'주인공','inventory':'가방','menu':'메뉴','slot':'칸','state':'상태','timer':'타이머','time':'시간','count':'개수','index':'인덱스','selected':'선택','held':'들고 있는','amount':'수량','row':'행','col':'열','start':'시작','end':'종료','width':'너비','height':'높이','open':'열림','close':'닫기','cache':'캐시','level':'레벨','room':'방','water':'물','wood':'목재','stone':'돌','iron':'철','copper':'구리','name':'이름','result':'결과','input':'입력','output':'출력','colour':'색','color':'색','alpha':'불투명도','scale':'배율','offset':'보정','target':'목표','seed':'시드','hp':'체력','max':'최대','min':'최소','capacity':'최대 수용량','progress':'진행도','remaining':'남은 양','step':'갱신','draw':'그리기','begin':'시작','initialize':'초기화','reset':'초기화','snapshot':'저장용 변환','restore':'복원','new':'새로 만들기','list':'목록','get':'조회','set':'설정','has':'존재 검사','is':'상태 검사','active':'활성','accepts':'허용 검사','accept':'받기','pointer':'포인터','over':'겹침','hover':'가리킨 대상','bounds':'경계','layout':'배치','key':'키','tick':'시간 진행','all':'전체','spawn':'생성','held':'들고 있는','item':'아이템','for':'대응','at':'위치','cell':'칸','objects':'오브젝트 목록','feet':'발 좌표','ready':'완료 여부','can':'물뿌리개','tile':'타일','use':'사용','hit':'타격','box':'사각형','enter':'입장','exit':'퇴장','door':'문','data':'데이터','record':'기록','records':'기록 목록','copy':'복사','save':'저장','from':'출발','bag':'가방','store':'넣기','take':'꺼내기','say':'안내','draw':'그리기','handle':'처리','input':'입력','step':'갱신','paused':'일시정지','free':'빈','taken':'점유 여부','chair':'의자','table':'식탁','customer':'손님','capacity':'수용량','list':'목록','entry':'항목','catalog':'목록','icon':'아이콘','notice':'알림','walk':'걷기','place':'위치 배치','leave':'퇴장','hold':'유지','seat':'좌석','dish':'음식','colours':'색 목록','bubble':'말풍선','bottom':'아래 경계','world':'월드','gui':'GUI','pose':'자세','tip':'끝 좌표','splash':'물 튀김','ripple':'물결','particle':'입자','fx':'시각 효과','profile':'성능 설정','rod':'낚싯대','holding':'들기','line':'낚싯줄','out':'밖','sample':'표본 추출','noise':'노이즈','ring':'고리','build':'생성 작업','paint':'지형 선택','smooth':'경계 보정','write':'기록','rows':'행들','cached':'캐시 여부','settings':'설정','loading':'로딩','biome':'바이옴','biomes':'바이옴들','define':'정의','find':'찾기','prepare':'준비','forest':'숲','start':'시작','sanitize':'값 검증','spill':'내용물 드롭','palette':'색 구성','construct':'건설 확정','placeable':'설치물','blueprints':'설계도 목록','blocked':'충돌 검사','attack':'공격','die':'사망','despawn':'제거','death':'쓰러짐','respawn':'부활','hurt':'피격','stats':'상태 수치','food':'음식','xp':'경험치','needed':'요구량','add':'추가','controls':'조작 안내','complete':'완료 표시','shortcuts':'단축키','see':'가림','through':'투명 구멍','wall':'벽','covers':'가림 검사','uniform':'GPU 전달값','split':'분할','piece':'조각','spans':'불투명 범위','finish':'완성','cutting':'절단','board':'도마','cooking':'조리','containers':'그릇 목록','recipes':'레시피 목록','match':'조합 검사','book':'책','apply':'적용','grant':'지급','end':'종료','line':'줄','range':'범위'}
def name_meaning(s):
 raw=s.strip().lstrip('_');raw=re.sub(r'^global\.','',raw)
 if raw.endswith('.id'):return '해당 값의 ID 필드(아이템·바이옴 등의 데이터 ID인지 인스턴스 ID인지 대상 문맥으로 구분)'
 if raw=='quantity':return '아이템 수량'
 if raw in TOKENS:return TOKENS[raw]
 field=re.split(r'[.\[]',raw)[-1].rstrip(']')
 if field in TOKENS:return TOKENS[field]
 return '·'.join(TOKEN_PARTS.get(x,x) for x in raw.split('_'))
def group_for(path):
 for key,v in GROUPS.items():
  if key in path:return v
 return ('수록 코드','보고서에 수록된 코드 블록이다.','현재 코드의 입력·출력과 분기를 기준으로 읽는다.')

CUSTOM={}
for f in (ROOT/'scripts').glob('*/*.gml'):
 text=f.read_text(encoding='utf-8-sig');lines=text.splitlines()
 for i,l in enumerate(lines):
  m=re.match(r'\s*function\s+(\w+)\s*\(',l)
  if m:
   comments=[];j=i-1
   while j>=0 and (lines[j].strip().startswith('//') or not lines[j].strip()):
    if lines[j].strip().startswith('//'):comments.insert(0,lines[j].strip().lstrip('/').strip())
    else:
     if comments:break
    j-=1
   CUSTOM[m[1]]={'path':str(f.relative_to(ROOT)).replace('\\','/'),'line':i+1,'comment':' '.join(comments)}
def purpose(n):
 if n in SPECIAL:return SPECIAL[n]
 if n in NATIVE:return NATIVE[n]
 meta=CUSTOM.get(n)
 if meta and re.search('[가-힣]',meta['comment']) and 8<len(meta['comment'])<260:return meta['comment'].rstrip('.')
 words=name_meaning(n)
 suffix=n.split('_')[-1]
 # These descriptions name the actual function and operation without inventing a body.
 return words+' 처리를 수행한다'

def strip_comment(s):
 quote=None;escaped=False
 for i,ch in enumerate(s):
  if quote:
   if escaped:escaped=False
   elif ch=='\\':escaped=True
   elif ch==quote:quote=None
  elif ch in '\"\'':quote=ch
  elif s[i:i+2]=='//':return s[:i].rstrip(),s[i+2:].strip()
 return s.strip(),''
def split_top(s,sep=','):
 result=[];start=0;stack=[];quote=None;esc=False
 for i,ch in enumerate(s):
  if quote:
   if esc:esc=False
   elif ch=='\\':esc=True
   elif ch==quote:quote=None
   continue
  if ch in '\"\'':quote=ch;continue
  if ch in '([{':stack.append(ch)
  elif ch in ')]}':
   if stack:stack.pop()
  elif ch==sep and not stack:result.append(s[start:i].strip());start=i+1
 result.append(s[start:].strip());return [x for x in result if x]
def calls_in(s):
 # Remove quoted strings so text such as "GUI (" is not counted as a function.
 q=re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'','""',s)
 return [n for n in re.findall(r'\b([A-Za-z_]\w*)\s*\(',q) if n not in {'if','for','while','repeat','switch','function','catch','with','return','mod','div'}]
def paren_header(s):
 start=s.find('(');depth=0;quote=None;escape=False
 for i in range(start,len(s)):
  ch=s[i]
  if quote:
   if escape:escape=False
   elif ch=='\\':escape=True
   elif ch==quote:quote=None
  elif ch in '\"\'':quote=ch
  elif ch=='(':depth+=1
  elif ch==')':
   depth-=1
   if depth==0:return s[start+1:i],s[i+1:].strip()
 return s[start+1:],'(조건 또는 인수가 다음 줄로 이어짐)'
def expr(s):
 s=s.strip().rstrip(';').strip()
 if s=='true':return '참(조건 성립)'
 if s=='false':return '거짓(조건 불성립)'
 if s=='undefined':return '아직 값이 없는 undefined'
 if s=='noone':return '인스턴스 없음 표식 noone'
 if re.fullmatch(r'-?\d+(\.\d+)?',s):return s
 if re.fullmatch(r'"[^"\n]*"',s):return '문자열 '+s
 if s=='min(delta_time / 1000000, 0.05)':return '마이크로초를 초로 바꾸고 최대 0.05초로 제한한 프레임 경과 시간'
 if re.fullmatch(r'[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*',s):return s+'('+name_meaning(s)+')'
 if s.startswith('[') and s.endswith(']'):return '배열 ['+', '.join(split_top(s[1:-1]))+'] (순서대로 0번 인덱스부터 저장)'
 if s.startswith('{') and s.endswith('}'):return '필드들을 가진 struct. '+fields(s[1:-1])
 m=re.fullmatch(r'(\w+)\((.*)\)',s)
 if m and m[1] in NATIVE:
  args=split_top(m[2]);des=purpose(m[1])
  return m[1]+'의 계산 결과: '+des+(' (인수 순서: '+', '.join(args)+')' if args else '')
 cs=list(dict.fromkeys(calls_in(s)))
 if cs:return s+'의 결과. '+'; '.join(n+': '+purpose(n) for n in cs[:3])
 if '?' in s:return s+'에 따른 조건부 선택값. 물음표 앞 조건이 참이면 : 앞 값, 거짓이면 : 뒤 값을 사용한다'
 if ' div ' in s:return s+'의 정수 나눗셈 결과. 칸 번호를 행 번호 등으로 바꾼다'
 if ' mod ' in s:return s+'의 나머지. 범위 순환이나 열·프레임 번호 선택에 사용한다'
 return s+'를 계산한 값'
def fields(s):
 parts=split_top(s.rstrip(', '));out=[]
 for part in parts:
  m=re.match(r'([\w]+)\s*:\s*(.*)',part,re.S)
  if m:out.append(m[1]+'('+('해당 데이터의 식별 ID' if m[1]=='id' else name_meaning(m[1]))+') = '+m[2])
  else:out.append(part)
 return '; '.join(out)

UNHANDLED=[];EXPLANATIONS=[]
def explain(line,context,prev='',nextline=''):
 raw=line.strip()
 if not raw:return '빈 줄이다. 실행에는 영향을 주지 않으며 앞뒤 처리 단계를 시각적으로 나눈다.'
 if raw.startswith('//'):
  comment=raw.lstrip('/').strip()
  if not comment or re.fullmatch(r'[- =]+',comment):return '주석 구분선이다. 기능 묶음의 경계를 표시하며 실행되지 않는다.'
  return '주석이다. '+(('이 줄의 설명: '+comment) if re.search('[가-힣]',comment) else COMMENTS.get(comment,'이 구간의 설계와 연결을 설명하며 실행되지 않는다.'))
 s,comment=strip_comment(raw);extras=[]
 if comment and re.search('[가-힣]',comment):extras.append('원문 주석은 “'+comment+'”라고 설명한다.')
 m=re.match(r'function\s+(\w+)\s*\((.*)\)',s)
 if m:
  args=split_top(m[2]);return '스크립트 함수 '+m[1]+'을 정의한다. '+purpose(m[1])+'. '+('매개변수는 '+', '.join(a+'('+name_meaning(a.split('=')[0])+')' for a in args)+'.' if args else '매개변수는 없다.')+' 이 줄은 함수 본문을 즉시 수행하는 호출이 아니다.'
 m=re.match(r'(\w+)\s*=\s*function\s*\((.*?)\)',s)
 if m:return m[1]+' 변수에 함수 값을 넣어 메서드를 만든다. '+purpose(m[1])+'. 이 이벤트의 인스턴스에 바인딩되므로 나중에 다른 곳에서 호출해도 그 인스턴스의 상태를 사용한다. 괄호 없는 이름은 함수 참조, 뒤에 ()를 붙인 것은 호출이다.'
 if s.startswith('#macro '):
  m=re.match(r'#macro\s+(\w+)\s+(.*)',s);return '매크로 상수 '+m[1]+'를 '+m[2]+'로 정의한다. 컴파일 시 사용하는 이름이며 프레임마다 만드는 변수가 아니다. '+(' '.join(extras))
 if s.startswith('enum '):return '이름 붙은 정수 상수 묶음을 정의한다. HeroFacing은 Down·Up·Right·Left를 순서대로 0·1·2·3에 대응시켜 방향 배열의 인덱스로 쓴다.'
 if re.fullmatch(r'[{}\[\];,\s]+',s):
  if s.startswith('{'):return '앞에서 시작한 함수·조건·반복문 또는 struct의 중괄호 범위를 연다. 파이썬 들여쓰기 블록과 달리 GML은 중괄호로 범위를 표시한다.'
  if s.startswith(']'):return '앞에서 나열하던 배열 리터럴을 닫는다. 원소 목록을 완성하며 뒤의 세미콜론은 대입문 종료다.'
  return '현재 중괄호 범위를 닫는다. 함수·조건·반복 또는 struct 중 무엇을 닫는지는 위 코드의 여는 괄호와 맞춰 읽는다. 뒤에 ;가 있으면 해당 대입문도 끝낸다.'
 if s.startswith('else if'):return condition(s,True)+' '+' '.join(extras)
 if s.startswith('if ' ) or s.startswith('if('):return condition(s)+' '+' '.join(extras)
 if s.startswith('else'):
  tail=s[4:].lstrip(' {')
  return '직전 if 조건이 거짓인 경우의 대체 경로다. '+(simple(tail,context) if tail and tail!='}' else '들여쓰기만이 아니라 연결된 중괄호 범위를 확인한다.')
 if s.startswith('for ') or s.startswith('for('):
  head,tail=paren_header(s);a=split_top(head,';')
  return '반복문이다. '+('시작: '+a[0]+' / 계속 조건: '+a[1]+' / 매번 갱신: '+a[2]+'. ' if len(a)==3 else head+'. ')+'조건을 만족하는 동안 본문을 반복한다. '+(explain(tail,context) if tail and tail!='{' else '')
 if s.startswith('while'):return '조건 반복문이다. '+s+'의 괄호 조건을 매번 확인해 참일 동안 반복한다. 경험치 차감·재료 소비 등에서는 한 번 갱신에 여러 처리가 가능하도록 한다.'
 if s.startswith('repeat'):return '지정 횟수만큼 반복하는 GML 구문이다. '+s+'에서 반복 횟수를 정한다.'
 if s.startswith('with ' ) or s.startswith('with('):return 'with 대상의 인스턴스 문맥으로 전환해 블록을 실행한다. 블록 안 x·y·id 등은 대상 자신의 값이다. 원래 호출 문맥은 other로 접근할 수 있다. 파이썬의 파일 with 문처럼 자원을 자동 정리하는 구문이 아니다.'
 if s.startswith('switch'):return '괄호의 상태 값을 한 번 평가하고 해당 case로 분기한다. 상태 기계에서 메뉴나 월드 로딩 단계를 나누는 부분이다.'
 if s.startswith('case '):
  a,z=s[5:].split(':',1);return a+' 값에 대응하는 switch 분기다. '+(simple(z.strip(),context) if z.strip() else '이후 break 또는 다음 제어문까지 실행 흐름을 읽는다.')
 if s.startswith('default:'):return '어느 case에도 해당하지 않을 때 사용하는 기본 분기다. '+simple(s[8:].strip(),context)
 if s=='try' or s=='try {':return '파일 쓰기 등 실패할 수 있는 처리를 예외 감시 범위 안에서 시작한다. 오류가 발생하면 catch로 이동한다.'
 if s.startswith('catch'):return 'try에서 발생한 예외를 매개변수로 받는다. 아래에서 열린 파일 핸들을 닫고 실패를 반환하는 정리 경로를 실행한다.'
 # A line may close one scope and immediately start another.
 if s.startswith('}') and len(s)>1:return '앞 블록을 닫은 다음 이어지는 구문을 실행한다. '+explain(s[1:].strip(),context)
 return simple(s,context)+' '+(' '.join(extras))

def condition(s,elseif=False):
 pos=s.index('(') if '(' in s else -1
 if pos<0:return '조건 분기의 이어지는 줄이다. 앞 조건식과 함께 읽는다.'
 level=0;end=None;quote=None
 for i in range(pos,len(s)):
  ch=s[i]
  if quote:
   if ch==quote and s[i-1]!='\\':quote=None
  elif ch in '\"\'':quote=ch
  elif ch=='(':level+=1
  elif ch==')':
   level-=1
   if level==0:end=i;break
 cond=s[pos+1:end] if end is not None else s[pos+1:]
 tail=s[end+1:].strip().lstrip('{').strip() if end is not None else ''
 cs=list(dict.fromkeys(calls_in(cond)));note=[]
 if cs:note.append('; '.join(n+': '+purpose(n) for n in cs[:3]))
 if '&&' in cond:note.append('&&는 앞 조건이 참일 때만 뒤를 평가하는 AND라서 존재 검사를 먼저 할 수 있다')
 if '||' in cond:note.append('||는 앞 조건이 참이면 뒤를 평가하지 않는 OR다')
 if re.search(r'!(?!=)',cond):note.append('!는 참·거짓을 뒤집는다')
 lead='앞 조건이 거짓이고, ' if elseif else ''
 desc=lead+'조건 '+cond+'이 참일 때만 '+('같은 줄의 다음 처리를 한다. '+simple(tail,'분기 처리') if tail else '이어지는 한 문장 또는 중괄호 블록을 실행한다.')
 return desc+(' '+'. '.join(note)+'.' if note else '')

def simple(s,context):
 s=s.strip().strip(';').strip()
 if not s:return '구문의 끝이다.'
 if s=='{' or s=='}':return '이 줄에서 중괄호로 묶인 실행 범위를 '+('연다.' if s=='{' else '닫는다.')
 if s.startswith('{') and s.endswith('}') and not re.match(r'^\{\s*\w+\s*:',s):return '같은 줄의 실행 블록이다. '+simple(s[1:-1],context)
 if re.match(r'^(if|for|with|else)\b',s):return explain(s,context)
 # Split only top-level statements, respecting function calls and strings.
 parts=split_top(s,';')
 if len(parts)>1:return ' '.join(simple(part,context) for part in parts)
 if s=='return':return '현재 함수 실행을 끝내고 호출 위치로 돌아간다. 반환값은 명시하지 않는다.'
 if s.startswith('return('):return '현재 함수를 끝내고 호출자에게 '+expr(s[6:])+'를 돌려준다. return 뒤 괄호는 식을 묶은 것이며 return이라는 함수를 호출하는 구문이 아니다.'
 if s.startswith('return '):return '현재 함수를 끝내고 호출자에게 '+expr(s[7:])+'를 돌려준다.'
 if s=='exit':return '현재 실행 중인 이벤트 또는 함수 범위를 즉시 끝낸다. 여기의 뒤쪽 처리는 실행하지 않는다. 게임 전체 종료 명령은 아니다.'
 if s=='break':return '가장 안쪽 반복문 또는 switch에서 빠져나온다. 함수 전체의 종료는 아니다.'
 if s=='continue':return '현재 반복의 나머지를 건너뛰고 다음 반복으로 진행한다.'
 m=re.fullmatch(r'(.+?)(\+\+|--)',s)
 if m:return m[1]+'('+name_meaning(m[1])+')를 '+('1 증가' if m[2]=='++' else '1 감소')+'시킨다. 반복 인덱스나 프레임 카운터가 다음 값으로 진행한다.'
 # Struct field rows are data, not assignment to an independent variable.
 if re.match(r'^\{?\s*[A-Za-z_]\w*\s*:',s):return 'struct의 필드와 값을 나열한다. '+fields(s.lstrip('{').rstrip('},'))+'. 이 정보는 해당 게임 규칙·아이템·UI 상태가 읽는 데이터다.'
 scope=''
 if s.startswith('var '):scope='var로 현재 이벤트·함수의 지역 변수를 만든다. ';s=s[4:]
 elif s.startswith('static '):scope='static 지역값은 이 함수에서 처음 준비한 뒤 후속 호출에서도 보존한다. 매 호출마다 목록이나 uniform 핸들을 다시 만들지 않는다. ';s=s[7:]
 m=re.match(r'^(.+?)\s*(\+=|-=|\*=|/=|\|=|&=|(?<![<>=!])=(?!=))(.*)$',s,re.S)
 if m:
  lhs,op,rhs=m.groups();rhs=rhs.strip();meaning=name_meaning(lhs)
  loc='global.은 게임 전체가 공유하는 전역 상태다. ' if lhs.startswith('global.') else ''
  if rhs in ['{','[']:return scope+loc+lhs+'('+meaning+')에 '+('struct' if rhs=='{' else '배열')+'를 만드는 대입을 시작한다. 다음 줄들에서 필드나 원소가 이어진다.'
  if op=='=':out=scope+loc+lhs+'('+meaning+')에 '+expr(rhs)+'를 저장한다.'
  else:out=scope+loc+lhs+'('+meaning+')의 기존 값에 '+rhs+'를 '+{'+=':'더해 누적한다','-=':'빼서 감소시킨다','*=':'곱해 갱신한다','/=':'나누어 갱신한다','|=':'비트 OR로 합친다','&=':'비트 AND로 제한한다'}[op]+'.'
  if '1000000' in rhs:out+=' 1초=1,000,000마이크로초이므로 단위를 초로 환산한다.'
  if re.search(r'\bmod\b',rhs):out+=' mod는 나머지 연산으로 번호를 범위 안에서 순환시킨다.'
  if re.search(r'\bdiv\b',rhs):out+=' div는 정수 나눗셈이다. /의 실수 나눗셈과 구분한다.'
  if '?' in rhs:out+=' 조건 ? 참일 때 값 : 거짓일 때 값의 삼항식이다.'
  if lhs=='depth':out+=' GameMaker는 더 작은 depth를 앞쪽에 그리므로 발의 y를 음수로 쓰면 아래쪽 인물이 앞으로 온다.'
  if '[' in lhs:out+=' 대괄호는 대상 배열 원소를 지정한다. 배열 인덱스는 0부터 시작한다.'
  if '[$' in lhs:out=out.replace('대괄호는 대상 배열 원소를 지정한다. 배열 인덱스는 0부터 시작한다.','[$ 이름]은 배열 번호가 아니라 문자열 이름으로 struct 필드에 접근하는 GML 접근자다.')
  return out
 cs=list(dict.fromkeys(calls_in(s)))
 if cs:
  out=[]
  for n in cs[:5]:
   out.append(n+': '+purpose(n)+'.')
  return scope+'함수를 호출한다. '+' '.join(out)
 if s.startswith('&&') or s.startswith('||') or s.startswith('?') or s.startswith(':') or s.startswith(','):return '앞줄에서 시작한 표현식의 계속이다. '+s+'를 앞 조건·인수·데이터와 연결해 읽는다. 새 독립 실행문이 아니다.'
 if s==')':return '앞줄들에서 시작한 함수 호출의 인수 괄호를 닫는다. 뒤 세미콜론까지 그 호출문이 완성된다.'
 if s.endswith(')') and not calls_in(s):return '앞줄의 마지막 인수 또는 계산이 이어진다. '+s[:-1]+'까지 값을 계산한 뒤 바깥 함수 호출 괄호를 닫는다.'
 if s.startswith(('+','-','*','/')):return '앞줄의 계산에 이어 '+s+'를 적용한다. 줄을 바꾸었다고 새 문장이 되는 것은 아니며 세미콜론까지 하나의 값 계산이다.'
 if ',' in s:return '앞에서 연 함수 호출의 인수 또는 배열 원소가 이어진다. '+s+'를 왼쪽부터 같은 순서로 전달한다. 닫는 괄호는 해당 호출·배열의 끝이다.'
 if re.fullmatch(r'[\w.]+(?:\+\+|--)\)',s):return '앞 for 헤더의 마지막 부분이다. 반복 변수 값을 한 번 갱신하고 조건 검사로 돌아간다.'
 if re.match(r'^(<|>|==|!=|<=|>=)',s):return '앞줄에서 시작한 비교식의 계속이다. '+s+'와 앞의 값을 비교하며 조건이 성립하는지를 계산한다.'
 if scope:return scope+s+'를 선언한다. 아직 값을 대입하지 않은 이름은 이후 초기화 경로와 함께 확인한다.'
 UNHANDLED.append((context,s))
 return '앞뒤 줄과 연결된 표현식 또는 리터럴의 일부다. '+s+'의 값·괄호를 위 코드 블록에 이어서 읽는다.'

def wrap_code(s,size=8.0):
 out=[];cur=''
 for ch in s.expandtabs(4):
  if cur and pdfmetrics.stringWidth(cur+ch,'K',size)>CW-50:out.append(cur);cur='    '+ch
  else:cur+=ch
 out.append(cur);return out
class CodeBox(Flowable):
 def __init__(self,lines,start=1):
  Flowable.__init__(self);self.lines=lines;self.start=start;self.rows=[]
  for i,s in enumerate(lines):
   for j,part in enumerate(wrap_code(s)):self.rows.append((str(start+i) if j==0 else '·',part))
  self.width=CW;self.height=20+len(self.rows)*11.3
 def draw(self):
  c=self.canv;c.setFillColor(LIGHT);c.rect(0,0,CW,self.height,fill=1,stroke=0);y=self.height-15
  for n,s in self.rows:
   c.setFillColor(GRAY);c.setFont('K',6.8);c.drawRightString(29,y,n)
   c.setFillColor(INK);c.setFont('K',8.0);c.drawString(37,y,s);y-=11.3

EVENTS={'Create_0':'Create','Step_0':'Step','Step_1':'Begin Step','Step_2':'End Step','Draw_0':'Draw','Draw_64':'Draw GUI','Draw_72':'Draw Begin','Draw_73':'Draw End','Draw_75':'Draw GUI End','Other_4':'Room Start','Other_5':'Room End','CleanUp_0':'Clean Up','Destroy_0':'Destroy'}
def event_name(path):
 p=Path(path);return p.parent.name+' / '+EVENTS.get(p.stem,p.stem)
EVENTTEXTS={str(f.relative_to(ROOT)).replace('\\','/'):f.read_text(encoding='utf-8-sig') for f in (ROOT/'objects').glob('*/*.gml')}
def callers(path,text):
 names=set(re.findall(r'function\s+(\w+)\s*\(',text));result=[]
 if not names:return result
 for f,s in EVENTTEXTS.items():
  found=names.intersection(calls_in('\n'.join(strip_comment(x)[0] for x in s.splitlines())))
  if found:result.append((event_name(f),', '.join(sorted(found))))
 return result

BOOKMARKS=[]
class Doc(SimpleDocTemplate):
 def afterFlowable(self,f):
  if hasattr(f,'bookmark_key'):
   self.canv.bookmarkPage(f.bookmark_key);self.canv.addOutlineEntry(f.getPlainText(),f.bookmark_key,0,False)
   BOOKMARKS.append({'label':f.getPlainText(),'page':self.page,'key':f.bookmark_key})
   self.notify('TOCEntry',(0,f.getPlainText(),self.page,f.bookmark_key))
def heading(s,key):
 p=para(s,HEAD);p.bookmark_key=key;return p
def footer(c,doc):
 c.setStrokeColor(HexColor('#d8dedb'));c.setLineWidth(.4);c.line(M,H-29,W-M,H-29)
 c.setFont('K',7);c.setFillColor(GRAY);c.drawString(M,H-22,'Table of Adventure | 수록 코드 해설');c.drawRightString(W-M,23,str(doc.page))
STORY=[]
def guide(title,paras,rows=None):
 STORY.append(heading(title,'guide'+str(len(BOOKMARKS))+str(len(STORY))))
 for label,s in paras:STORY.extend([para(label,SUB),para(s)])
 if rows:STORY.append(table(rows,[125,CW-125]))
 STORY.append(PageBreak())

def make_guide():
 STORY.extend([Spacer(1,70),para('코드 설명',TITLE),para('파이썬 경험자를 위한 GML 줄별 해설',HEAD),para('Table of Adventure'),Spacer(1,18),para('해설 범위: 최종결과 워크북 316쪽에 코드 상자로 실린 177개 블록. 보고서 본문에 이름만 등장한 파일 전체나 수록되지 않은 셰이더 본문을 새 코드로 추가하지 않는다.'),para('읽는 방식: 원본 보고서 쪽수와 파일·이벤트 → 코드 원문 묶음 → 같은 번호의 각 줄 설명. 줄 번호는 이 문서의 해당 블록 안 번호다. 원본의 줄바꿈은 코드 내용을 바꾸지 않고 문서 폭에 맞춘다.'),para('반복 수록된 코드는 원본 위치를 각각 표시한다. 선택 함수가 연결된 부록의 번호를 실제 소스 파일 행 번호로 오해하지 않도록 블록 안 번호를 사용한다.'),Spacer(1,15),para('기준 보고서 SHA-256',SUB),para(hashlib.sha256(REPORT.read_bytes()).hexdigest(),SM),para('코드 내용은 제공된 최종 PDF와 대조했다. 함수 호출 맥락은 프로젝트의 오브젝트 이벤트를 읽어 확인하되, 설명 대상 코드의 범위는 PDF 안으로 제한했다.',SM),PageBreak()])
 STORY.extend([para('찾아보기',TITLE),para('원본 보고서 쪽수별 코드 블록을 아래에서 찾는다. PDF 책갈피에서도 같은 항목으로 이동할 수 있다.',SM)])
 toc=TableOfContents();toc.levelStyles=[ParagraphStyle('toc',fontName='K',fontSize=8.1,leading=14.2,leftIndent=0,rightIndent=20,wordWrap='CJK',spaceBefore=4)];STORY.extend([toc,PageBreak()])
 guide('먼저: 오브젝트·인스턴스·이벤트',[
 ('오브젝트와 인스턴스','obj_main_chr_girl은 설계도인 오브젝트 리소스다. 방에 실제로 생긴 주인공은 인스턴스이며 id로 참조한다. 파이썬 class와 instance에 비유할 수 있지만 GameMaker 오브젝트는 엔진 이벤트·스프라이트·충돌 설정을 함께 가진다. obj_로 시작하는 문자열 아이템 ID는 그 자체가 실행 중인 인스턴스가 아니다.'),
 ('이벤트는 누가 호출하는가','Create는 인스턴스가 만들어질 때 초기화한다. Begin Step→Step→End Step은 프레임의 갱신 단계다. Draw는 월드를, Draw GUI는 화면 인터페이스 좌표를 그린다. 이벤트를 파이썬 main 반복문에서 수동 호출하는 대신 엔진이 적절한 단계에 실행한다. 같은 이벤트를 가진 서로 다른 인스턴스의 실행 순서는 임의로 가정하면 안 된다.'),
 ('파일 이름 해석','Create_0.gml은 Create, Step_0.gml은 일반 Step, Step_1.gml은 Begin Step이다. 파일명의 숫자는 소스의 1·2번째 실행 순번이 아니다. 이 보고서에는 obj_main_chr_girl의 Create·Step, obj_title_menu의 Begin Step, Create 안 저장 메서드가 실려 있다.'),
 ('스크립트 함수는 별도 이벤트가 아니다','scripts 아래 함수 정의는 특정 이벤트에 자동 귀속되지 않는다. 주인공 Step에서 부르면 그 시점의 입력·상태 처리이고 Draw에서 부르면 그리기 처리다. 각 파일 도입부에 실제 직접 호출 이벤트를 적었다. 간접 호출과 콜백은 따로 설명하며 직접 호출이 없다고 사용하지 않는 함수라고 단정하지 않는다.')])
 guide('scr_ 파일·리소스 이름을 읽는 법',[
 ('src_와 scr_','질문에서 말한 src_에 해당하는 이 프로젝트의 실제 파일 접두사는 대부분 scr_이다. scr은 Script를 뜻하는 프로젝트 이름 관례이며 특별한 GML 키워드가 아니다. scr_inventory.gml 안에는 가방·도마·조리대 함수가 여러 개 들어 있다. 파일 이름과 함수 이름이 항상 같을 필요는 없다.'),
 ('import와의 차이','파이썬 모듈처럼 파일을 읽을 수 있지만 스크립트의 전역 함수는 프로젝트에 등록되어 컴파일된 뒤 이름으로 호출한다. 호출마다 파일을 여는 것이 아니며 매번 import하는 코드도 아니다. 이 해설은 보고서에 실린 정의와 호출만 설명한다.'),
 ('obj_·spr_·snd_·rm_·sh_','obj_는 오브젝트, spr_는 스프라이트, snd_는 사운드, rm_는 방, sh_는 셰이더라는 이름 규칙이다. 따옴표 없는 리소스 이름은 엔진이 인식하는 리소스 참조이고 따옴표 안의 이름은 문자열이다. asset_get_index는 문자열 이름으로 참조를 찾을 때 쓴다.'),
 ('.gml·.yy·.vsh·.fsh','.gml은 GML 소스, .yy는 리소스 설정 메타데이터다. 셰이더의 .vsh는 정점 단계, .fsh는 픽셀의 색을 계산하는 프래그먼트 단계다. 최종 보고서에는 .vsh/.fsh 원문이 없으므로 이 파일들의 코드를 추가하지 않았다.')])
 guide('파이썬과 다른 변수 범위',[
 ('var·인스턴스 변수·global','var dt는 현재 이벤트·함수에서 사용하는 지역 변수다. 이벤트에서 var 없이 만든 move_speed·facing 등은 현재 인스턴스의 필드다. global.inventory_slots처럼 global.을 붙이면 여러 인스턴스와 방에서 공유하는 전역 상태다. 파이썬은 대입이 기본 지역이지만 GML 이벤트의 무접두사 필드 접근은 인스턴스 문맥을 고려해야 한다.'),
 ('self·other·with','self는 현재 실행 문맥이다. with(obj_wild_resource)는 그 종류의 인스턴스를 대상으로 블록을 실행하고 내부의 id·x·y는 대상의 값이 된다. other는 전환 전 문맥에 접근할 때 쓰인다. 파이썬의 자원 관리 with와 목적이 다르다. 외부의 var 지역값과 대상 인스턴스 필드를 구분해 읽는다.'),
 ('static','함수 안 static 목록·uniform 핸들은 최초 초기화 후 다음 호출에도 유지된다. 매번 새 목록을 만드는 var와 다르다. 파이썬의 함수 속성·캐시에 비유할 수 있지만 문법과 초기화 규칙이 동일한 것은 아니다. static에 struct가 들어 있으면 필드가 상태로 남을 수 있으므로 원본 함수의 변경 여부를 확인한다.'),
 ('undefined·noone·-1','undefined는 아직 유효 값이 없는 상태, noone은 인스턴스 없음 표식이다. -1은 여러 엔진 API에서 유효하지 않은 리소스·핸들을 뜻하기도 한다. 서로 숫자가 같아 보이는 경우라도 역할에 맞는 검사를 쓴다. struct 필드를 읽기 전에 is_struct·variable_struct_exists로 확인하는 이유가 여기에 있다.')])
 guide('변수에 함수를 넣는다는 뜻',[
 ('start_attack = function()','원본 보고서의 주인공 Create에 있는 대입이다. 함수의 반환 결과가 아니라 함수 자체를 start_attack 변수에 보관한다. 그 아래 본문은 정의 시 즉시 실행되지 않고 start_attack() 호출 시 실행된다. 파이썬에서 함수 객체를 변수에 저장하거나 콜백으로 넘기는 경험과 연결해 이해하면 된다.'),
 ('GML 메서드는 문맥까지 기억한다','Create에서 만든 start_attack·idle_frame·walk_frame·camera_follow_update는 그 주인공 인스턴스에 바인딩된다. 다른 곳에서 메서드 참조를 호출하더라도 그 인스턴스의 attack_timer·facing·x 등을 사용한다. 이 점은 그냥 함수를 다른 변수에 대입한 파이썬 일반 함수보다 바인딩된 메서드에 가깝다.'),
 ('콜백 등록과 호출','camera_set_update_script(follow_camera, camera_follow_update)는 함수 이름 뒤에 ()가 없다. 지금 실행해 결과를 넘기는 것이 아니라 카메라가 나중에 실행할 함수 참조를 등록한다. 이전 콜백을 previous_camera_update에 저장하는 이유도 기존 갱신 설정을 추적하기 위해서다.'),
 ('스크립트의 function 이름(...)','스크립트 리소스의 function screen_shake_offset() 같은 정의는 어디서든 호출 가능한 스크립트 함수다. 인스턴스에서 만든 메서드와 달리 호출 시의 문맥을 사용한다. 인수로 _hero를 명시하면 어떤 대상을 읽고 바꾸는지가 더 분명하다. _ 접두사는 파라미터 이름 관례이며 특별한 문법이 아니다.')])
 guide('배열·struct·상태를 연결해 읽기',[
 ('배열과 struct','배열 [ ... ]은 0부터 인덱싱한다. struct { x: ..., y: ... }는 필드를 이름으로 가진 값이다. 파이썬 list·dict에 비유할 수 있지만 여기서는 st.x 같은 점 접근을 쓴다. variable_struct_get(st, 이름문자열)은 동적으로 이름을 고를 때 쓴다. 배열과 struct를 무조건 독립 깊은 복사라고 가정하지 않는다.'),
 ('슬롯과 상태 struct','가방 슬롯은 id·object_id·quantity를 가지며 물 도구는 water 등 추가 필드를 보존한다. id는 아이템 문자열 이름이고 현재 인스턴스를 뜻하는 내장 id와 구분한다. 낚시는 state·t·장력·감은 양 등의 상태를 묶는다. var st로 공용 struct를 받으면 필드 변경이 공용 상태에 반영될 수 있다. snapshot은 저장할 필드를 다시 구성하는 경계다.'),
 ('동적인 이름 접근','st.tiles[$ key]에서 [$ key]는 배열의 숫자 인덱스가 아니다. 문자열 key에 해당하는 struct 필드를 읽고 쓴다. 파이썬 dict의 문자열 키 접근에 비유할 수 있다. 단순 대괄호의 배열 접근과 구분한다. 같은 id라는 이름도 슬롯에서는 아이템 ID, 인스턴스 문맥에서는 엔진 인스턴스 참조일 수 있다.'),
 ('1차원 배열에 2차원 지도 넣기','row * columns + col은 열 개수만큼 행을 건너뛰고 해당 열로 이동하는 인덱스다. 반대로 div columns로 행, mod columns로 열을 구한다. 방 픽셀 좌표를 타일 크기로 나누고 floor하면 칸 좌표가 된다. 가방·맵 둘 다 비슷한 좌표 변환을 사용한다.'),
 ('상태 기계','낚시의 idle·cast·wait·bite·reel·catch, 손님의 입장·주문·식사·퇴장, 월드 로딩 phase는 한 번에 어떤 처리를 할지 정하는 상태다. 같은 함수라도 state 값에 따라 경로가 달라진다. 주석의 설명보다 실제 조건과 대입값을 최종 동작으로 읽는다.')])
 guide('조건·반복·단위를 읽는 기준',[
 ('조건과 짧은 평가','&&는 AND, ||는 OR, !는 NOT이다. 앞에서 instance_exists나 is_struct를 검사하고 뒤에서 필드에 접근하면 짧은 평가가 잘못된 접근을 막는다. ==는 비교, =는 대입이다. 조건 ? A : B는 파이썬 조건식과 비슷하게 한쪽 값만 선택한다.'),
 ('제어 흐름','if 뒤 중괄호가 없으면 바로 다음 한 문장만 조건에 묶인다. return은 함수 종료와 반환, exit는 현재 이벤트·함수 실행 종료, continue는 다음 반복, break는 반복문·switch 탈출이다. switch의 case는 파이썬 if 묶음과 달리 break 등으로 흐름을 읽어야 한다. for의 초기화;조건;증가 세 부분은 파이썬 range와 대응시켜 볼 수 있다.'),
 ('실제 초·게임 분·프레임','delta_time은 마이크로초다. 1,000,000으로 나누면 실제 경과 초가 되고 min(...,0.05)는 한 프레임의 과도한 점프를 제한한다. game_minutes는 게임 세계의 분이다. tool_cooldown_timer--처럼 프레임마다 1 감소하는 값과 시간 기반 값은 다르다. 60/game_get_speed(gamespeed_fps)는 목표 FPS 기준 한 Step 이동량이다.'),
 ('수학과 임계값','clamp는 범위 제한, lerp는 보간, floor는 아래 정수로 내림, round는 반올림이다. 대각 이동 길이를 sqrt로 나누면 직선과 같은 총 속도가 된다. sin은 라디안, dsin·dcos는 도 단위다. 확률 가중치·실제 초·거리 픽셀을 같은 종류의 수치로 읽지 않는다.')])
 guide('월드 좌표·GUI·그리기 상태',[
 ('세 좌표계','x·y는 방의 좌표다. 카메라는 그 방의 일부를 보고, 창은 그 결과를 실제 화면 픽셀로 표시한다. GUI는 HUD·버튼용 별도 좌표계다. device_mouse_x_to_gui 등으로 마우스를 UI 좌표로 바꾸어 버튼 경계와 비교한다. 월드 말풍선을 GUI에 그리려면 카메라 위치와 배율을 반영해야 한다.'),
 ('프레임과 원점','image_index는 프레임 번호이고 image_speed=0이면 엔진의 자동 진행 대신 코드가 프레임을 고른다. sprite_get_xoffset/yoffset은 그림을 배치하는 원점이다. 바운딩 박스 좌표에서 원점을 빼고 image_xscale/yscale을 곱한 다음 인스턴스 좌표를 더해야 월드 경계를 얻는다.'),
 ('깊이와 발 좌표','GameMaker는 작은 depth를 앞쪽에 그린다. depth=-발y를 쓰면 아래쪽에 있는 캐릭터가 앞쪽으로 나온다. 충돌용 발 좌표와 그림 전체 바운딩 박스, 투명 구멍 판정용 몸 영역은 용도가 달라서 항상 같은 사각형을 쓰지 않는다.'),
 ('설정 후 복구','draw_set_alpha·draw_set_color·gpu_set_texfilter·shader_set 등은 이후 그리기에 영향을 준다. 코드가 old_*에 이전 값을 저장하고 끝에서 돌리는 이유다. 그리기는 화면 표현을 바꾸며 저장 데이터나 충돌 물체를 자동으로 삭제하지 않는다.')])
 guide('셰이더 1: CPU 판정과 GPU 표현',[
 ('보고서에 실제로 있는 부분','원본 313~316쪽 scr_see_through 전체에 가림 검사와 shader_current·shader_get_uniform·shader_set·shader_set_uniform_f·shader_reset 호출이 있다. 이 해설은 이 GML만 코드 원문으로 다룬다. 외부 GLSL 예제·새 셰이더 프로그램은 넣지 않는다.'),
 ('왜 셰이더를 쓰는가','GML은 인스턴스·충돌·게임 규칙을 주로 CPU에서 처리한다. 셰이더는 그려질 픽셀의 색·투명도 등을 GPU에서 계산한다. 여기서는 나무나 벽 뒤 주인공 주변에 투명 구멍을 표현하는 연결을 한다. 나무를 지우거나 통과 가능하게 만드는 기능은 아니다.'),
 ('가려졌는지 먼저 계산','see_through_update는 몸 사각형 위 5×6=30개 점을 검사한다. 앞쪽에 그려질 자원·설치물·식당과 벽에 점이 덮이는지 센다. covered/total이 0.7 이상이면 목표 세기를 1로, 아니면 0으로 둔다. 실제 구멍 세기는 경과 초와 FADE_IN/OUT로 서서히 목표에 가까워진다.'),
 ('바로 픽셀을 바꾸는 코드는 아니다','st.x·st.y·st.radius·st.strength는 CPU 상태다. see_through_begin이 이 값을 GPU로 보내기 전까지 GML의 숫자일 뿐이다. 실제 프래그먼트 계산식은 보고서에 없으므로 이 해설에서 추정한 GLSL 수식을 원문처럼 설명하지 않는다.')])
 guide('셰이더 2: uniform·설정·복구',[
 ('uniform 핸들','shader_get_uniform(sh_see_through, "u_hole")은 u_hole이라는 셰이더 입력의 위치 핸들을 얻는다. 구멍 크기 자체가 아니다. static으로 핸들을 보관해 반복 조회를 피한다. 서로 다른 셰이더의 같은 uniform 이름도 각각의 핸들을 구해야 한다.'),
 ('네 개의 값 전달','shader_set_uniform_f(u_hole, st.x, st.y, st.radius, ui_ease_in_out_sine(st.strength))는 차례대로 중심 x, 중심 y, 반지름, 완화 곡선을 적용한 세기를 보낸다. uniform은 한 번의 그리기 작업에 공통으로 주는 입력이다. 파이썬 함수 인수에 비유할 수 있지만 GPU 프로그램의 입력 위치에 값을 쓰는 호출이다.'),
 ('그리기 범위 제한','shader_current()!=-1이면 다른 효과를 덮어쓰지 않도록 false를 반환한다. shader_set 이후의 그리기에 효과가 적용되고 see_through_end가 켰던 경우에만 shader_reset을 한다. 이 begin/end 함수 자체는 그림을 그리지 않는다. 호출자가 그 사이에서 그리는 그림에 효과가 걸리는 구조다.'),
 ('벽 uniform을 매번 쓰는 이유','벽은 sh_wild_wall을 이미 선택한 경로에서 같은 구멍 값을 받는다. 현재 깊이가 적용 대상이 아니면 0,0,0,0을 보내 지난 그리기의 값을 지운다. uniform은 다음 그리기까지 남을 수 있으므로 적용할 때만 설정하면 이전 구멍이 다른 층에도 남을 수 있다. 셰이더 관련 호출은 Draw 실행 경로에서 사용한다.')])
 guide('저장·자원·함수 밖 본문에 관한 주의',[
 ('저장 함수의 경계','JSON으로 바꾸는 것은 직렬화다. instance 참조나 GPU 리소스를 그대로 영구 보관하는 것과 다르다. snapshot에서 필요한 ID·수량·좌표·상태를 추리고 restore에서 검증해 다시 만든다. write_progress는 반대 슬롯 쓰기와 try/catch 및 읽기 검증을 하며, 내부 시설별 자료를 만드는 함수 본문이 보고서에 없으면 그 호출의 역할까지만 설명한다.'),
 ('리소스 수명','surface·buffer·mp_grid·path는 사용 후 free/delete/destroy를 호출하는 리소스다. 그림에서 픽셀을 읽거나 경로를 구한 뒤 임시 자원을 정리하는 줄을 생략하면 안 된다. 파이썬의 가비지 컬렉터가 모든 엔진 자원을 자동 관리한다고 가정하지 않는다.'),
 ('한 줄에 여러 문장','GML은 한 줄에 세미콜론으로 여러 문장을 쓸 수 있다. 아래 해설은 같은 줄에 있는 대입·조건·호출을 순서대로 설명한다. 한 문장이 여러 줄로 이어지면 각 줄에 이어지는 조건·필드·인수임을 적고, 위의 큰 코드 상자와 함께 읽도록 했다.'),
 ('주석과 실행의 구분','주석과 빈 줄도 원본 줄 번호를 유지하기 위해 설명한다. 주석은 실행되지 않으며 과거 설명과 현재 코드가 다르면 실제 값·분기가 우선한다. 보고서에서 같은 함수가 짧은 예시와 원문 부록에 반복되면 각 위치를 유지하되 기능이 두 개 생긴다는 뜻은 아니다.')])
 guide('공식 문법 확인 자료',[
 ('사용 원칙','아래 자료는 GML 용어와 엔진 기능의 뜻을 확인하는 참고 자료다. 설명 대상 소스는 오직 최종 보고서의 코드 상자다. 공식 문서의 예제 코드를 이 PDF에 추가하지 않았다.'),
 ('Method Variables','https://manual.gamemaker.io/lts/en/GameMaker_Language/GML_Overview/Method_Variables.htm'),
 ('Script Functions vs. Methods','https://manual.gamemaker.io/lts/en/GameMaker_Language/GML_Overview/Script_Functions_vs_Methods.htm'),
 ('Static Variables','https://manual.gamemaker.io/lts/en/GameMaker_Language/GML_Overview/Functions/Static_Variables.htm'),
 ('Shaders','https://manual.gamemaker.io/lts/en/GameMaker_Language/GML_Reference/Asset_Management/Shaders/Shaders.htm'),
 ('Event Order','https://manual.gamemaker.io/lts/en/The_Asset_Editors/Object_Properties/Event_Order.htm')])

def validate_report():
 # Match every drawn code row in order against text actually present in the PDF.
 sys.path.insert(0,str(ROOT/'output/workbook_source'));import build_workbook as b
 d=fitz.open(REPORT);fail=[];checked=0
 for unit in UNITS:
  text=d[unit['report_page']-1].get_text();norm=re.sub(r'\s+','',text)
  for row in b.wrapped_code(unit['text']):
   needle=re.sub(r'\s+','',row)
   if len(needle)<2:continue
   checked+=1
   if needle not in norm:fail.append({'page':unit['report_page'],'row':row})
 if fail:(TMP/'report_match_fail.json').write_text(json.dumps(fail,ensure_ascii=False,indent=2),encoding='utf-8')
 assert not fail,(len(fail),fail[:3])
 return checked

def build():
 matched=validate_report();make_guide();seen=set();contexts={};coverage=[]
 for uidx,u in enumerate(UNITS,1):
  path=u['path'];lines=u['text'].splitlines();group=group_for(path)
  if path not in seen:
   seen.add(path);STORY.extend([heading(group[0]+' · '+Path(path).stem,'file'+str(uidx)),para(path,SM),para(group[1]),para(group[2])])
   if path.startswith('objects/'):
    STORY.append(para('소속: '+event_name(path),SUB))
   else:
    text='\n'.join(x['text'] for x in UNITS if x['path']==path);cs=callers(path,text)
    STORY.append(para('이벤트 연결: 스크립트 자체에는 이벤트가 없다.',SUB))
    if cs:
     for event,funcs in cs:STORY.append(para('직접 호출 확인: '+event+' → '+funcs,SM))
    else:STORY.append(para('오브젝트 이벤트에서 이름으로 직접 호출한 위치는 이 함수 집합에서 찾지 못했다. 다른 스크립트나 메서드를 통한 간접 호출일 수 있다.',SM))
   STORY.append(PageBreak())
  title=f'{uidx:03}. 원본 {u["report_page"]}쪽 · '+u['title']
  STORY.extend([heading(title,'block'+str(uidx)),para('파일: '+path,SM),para(('소속: '+event_name(path)) if path.startswith('objects/') else '소속: 스크립트 함수 모음 / 이벤트는 호출 경로에 따라 달라짐',SM)])
  context=contexts.get(path,Path(path).stem)
  # Keep source blocks large, splitting only if their displayed height exceeds one page.
  chunks=[];cur=[];nwrap=0;start=1
  for j,l in enumerate(lines):
   n=len(wrap_code(l))
   if cur and nwrap+n>47:chunks.append((start,cur));start=j+1;cur=[];nwrap=0
   cur.append(l);nwrap+=n
  if cur:chunks.append((start,cur))
  for start,chunk in chunks:
   if start>1:STORY.extend([PageBreak(),para('원문 코드 계속 · '+str(start)+'번 줄부터',SUB)])
   STORY.extend([CodeBox(chunk,start),Spacer(1,12)])
  STORY.extend([PageBreak(),para(f'{uidx:03}. 줄별 설명 / 원본 보고서 {u["report_page"]}쪽',HEAD),para('번호는 바로 앞 코드 상자의 논리 줄 번호. 화면 폭 때문에 접힌 줄은 같은 번호다.',SM)])
  for i,line in enumerate(lines):
   code,_=strip_comment(line.strip());m=re.search(r'(?:function\s+(\w+)\s*\(|(\w+)\s*=\s*function\s*\()',code)
   if m:context=m[1] or m[2]
   desc=explain(line,context,lines[i-1] if i else '',lines[i+1] if i+1<len(lines) else '')
   if 'var move_step =' in code:desc+=' 여기서는 프레임당 속도를 초당 속도로 되돌리고 실제 경과 초를 곱하므로 프레임이 낮아져도 걷는 속도를 비슷하게 유지한다.'
   if code.startswith('move_x /=') or code.startswith('move_y /='):desc+=' 대각 입력 (1,1)의 길이는 √2이므로 나누면 각 성분이 약 0.707이 되어 전체 이동 속도가 1이 된다.'
   if context=='wfish_particle_for' and '44032' in code:desc+=' 44032~55203은 완성형 한글 범위다. 첫 한글 코드값을 뺀 나머지를 28로 나눈 나머지가 종성 번호라서 0이 아니면 받침이 있다.'
   if context=='write_progress' and '1 - previous.slot' in code:desc+=' 이전 슬롯이 0이면 1, 1이면 0이 되어 직전 저장을 즉시 덮어쓰지 않는다.'
   if 'shader_set_uniform_f(u_hole, 0, 0, 0, 0)' in code:desc+=' 전 그리기의 uniform이 남지 않도록 중심·반지름·세기를 모두 0으로 보낸다.'
   if 'st.strength' in code and ('FADE_IN' in code or 'FADE_OUT' in code):desc+=' 목표를 넘지 않게 min/max로 제한하며 화면이 순간 깜빡이지 않도록 연속적으로 켜고 끈다.'
   EXPLANATIONS.append({'block':uidx,'report_page':u['report_page'],'line':i+1,'source':line,'function_context':context,'explanation':desc})
   STORY.append(boldline(f'{i+1:02}줄',desc))
  contexts[path]=context;coverage.append({'block':uidx,'report_page':u['report_page'],'path':path,'lines':len(lines),'sha256':hashlib.sha256(u['text'].encode()).hexdigest()});STORY.append(PageBreak())
 if isinstance(STORY[-1],PageBreak):STORY.pop()
 doc=Doc(str(OUT),pagesize=(W,H),leftMargin=M,rightMargin=M,topMargin=43,bottomMargin=40,title='코드 설명 | Table of Adventure',author='Table of Adventure 코드 해설',pageCompression=1)
 doc.multiBuild(STORY,onFirstPage=footer,onLaterPages=footer)
 for name,data in [('line_explanations.json',EXPLANATIONS),('source_coverage.json',coverage),('bookmarks.json',BOOKMARKS),('unhandled_lines.json',UNHANDLED)]:
  (HERE/name).write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf-8')
 print('PDF',len(fitz.open(OUT)),'pages; matched code rows',matched,'blocks',len(coverage),'explained lines',len(EXPLANATIONS),'continuation cases',len(UNHANDLED))
if __name__=='__main__':build()
