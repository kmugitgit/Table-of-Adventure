"""Full workbook: one authored page for every supplied template page, plus source appendices."""
import sys,pathlib,json,re,copy,math,hashlib
HERE=pathlib.Path(__file__).resolve().parent;ROOT=HERE.parents[1]
sys.path.insert(0,str(HERE/'assets/libs'))
import build_workbook as b
from reportlab.pdfgen import canvas
import pymupdf as fitz
from PIL import Image,ImageDraw
OLD=copy.deepcopy(b.pages);BYTITLE={p['title']:p for p in OLD};b.pages=[]
P=b.P;p=b.p;h=b.h;t=b.t;note=b.note;ref=b.ref;flow=b.flow;fn=b.fn
CAP=HERE/'captures';TMP=ROOT/'tmp/pdfs';TMP.mkdir(parents=True,exist_ok=True)
ORIG={};CODE_CATALOG=[]
def photo(name,caption,height=275):return b.im('../captures/'+name,caption,height)
def art(name,caption,height=135):return b.im(name,caption,height)
def add(src,pg,sess,title,*blocks):
 q=P(title,sess,ref(f'원본 양식 대응: {"1~7차시 합본" if src==0 else str(src+7)+"차시 워크북"} {pg}쪽'),*blocks)
 q['original']=[src,pg];ORIG[(src,pg)]=q;return q
def clone(src,pg,sess,title,newtitle=None,image=None,tail=()):
 q=BYTITLE[title];blocks=[copy.deepcopy(x) for x in q['blocks'] if x[0]!='im']
 if image:blocks.insert(0,photo(*image))
 return add(src,pg,sess,newtitle or title,*blocks,*tail)
def divider(src,pg,sess,title,goals,image=None):
 blocks=[note(title),h('이번 차시에서 다룬 것'),t(['번호','작성 내용'],[[str(i+1),x] for i,x in enumerate(goals)],[40,453])]
 if image:blocks.append(photo(*image))
 blocks += [h('작성 원칙'),p('현재 프로젝트의 실제 이름과 규칙, 원본 PNG, 실행 화면을 서로 대조했다. 팀 전체 구현을 소개하며 확인되지 않은 개인 담당이나 과거 개발 발화를 만들어 넣지 않았다.')]
 return add(src,pg,sess,title,*blocks)
def ai_record(src,pg,sess,topics,change=None):
 rows=[]
 for topic,file,request in topics:rows.append([topic,request,file,'현재 분석·재현용 요청 정리'])
 return add(src,pg,sess,'부록 A·B. AI 사용과 변경 기록',
  note('과거 AI 대화 원문은 미제공이다. 아래 요청은 현재 코드를 설명·검증하기 위한 재현용 문장이며 과거에 실제 보낸 발화로 제시하지 않는다.'),
  t(['무엇','요청 내용·현재 작업','확인한 자료','결정'],rows,[70,200,145,78]),
  h('이번 작성에서 실제로 한 일'),p('사용자 요청에 따라 게임 파일을 읽고 실행 화면을 촬영하여 워크북을 작성했다. test1의 원본 JSON은 백업하고 해시를 비교한다. 기존 게임 소스는 바꾸지 않고 별도 촬영 복사본에서만 짧은 이동 입력과 장면 위치를 보조했다.'),
  h('부록 B. 기획·구현 변경'),t(['대상','현재 확인·이력','이유 또는 후속 과제'],change or [['해당 차시','현재 코드 기준으로 재구성','수업 당시 최초 구현일·이전 요청 원문은 자료 없음'],['공통 진행','야생에서 생활·식당 운영 연결','메인 필드 제거 이력 ece04ac'],['목표 전달','목표 안내·특수 농법은 미구현','사용자가 전달한 실제 피드백에 따라 후속 기획으로 분리']],[85,205,203]))
def issue_record(src,pg,sess,rows):
 return add(src,pg,sess,'부록 C. 문제 해결·확인 기록',
  t(['무엇','실제 상황·근거','처리·현재 결과'],rows,[106,195,192]),
  note('직접 보지 못한 오류의 문구나 과거 AI 해결 대화는 만들어 쓰지 않는다. 코드 검토로 발견한 문제 가능성과 실행 중 관찰한 현상을 구분한다.'),
  h('추가 확인할 것'),p('실행 사진만으로 성능·확률·장기 밸런스를 증명할 수는 없다. 반복 시험이 필요한 항목은 조건과 기대 결과를 명시하고, 이번에 성공한 동작만 실행 확인으로 표시한다.'))
def impl(src,pg,sess,cycle,files,features,request,choices=None):
 return add(src,pg,sess,'12. 구현: '+cycle,
  h('무엇을 만들었나'),t(['항목','실제 리소스·자료'],[['사이클',cycle],['첨부·분석 파일',' / '.join(files)],['필요한 기능',features]],[104,389]),
  h('보낸 프롬프트 칸 · 재현용 요청문'),p(request),
  note('위 문장은 현재 구현을 재현·설명하기 위한 요청문이다. 과거 대화의 원문은 제공되지 않았으며 이번 문서 작성 중 게임 기능을 새로 구현했다는 뜻이 아니다.'),
  h('후속 요청·고르고 고치기'),t(['대상','결정','이유'],choices or [['현재 리소스 이름','유지','코드·에셋·실행 화면을 같은 이름으로 추적'],['공통 아이템 ID','유지','가방·제작·도감·저장 연결 보존'],['미확인 추가 기능','완료로 기재하지 않음','실제 구현과 제안을 혼동하지 않기 위해']],[145,125,223]))
def verification(src,pg,sess,title,rows,image=None,extra=None):
 blocks=[]
 if image:blocks.append(photo(*image))
 blocks += [h('확인 목록'),t(['확인할 것','상태','어떻게 확인했나'],rows,[190,75,228])]
 if extra:blocks.append(p(extra))
 blocks += [h('오류와 해결'),p('재현 가능한 오류 창 문구를 관찰하지 않은 경우 임의로 채우지 않는다. 정상 화면 확인과 장기 반복 시험은 별개의 결과로 기록한다.')]
 return add(src,pg,sess,title,*blocks)
def code_index(src,pg,sess,title,files):
 rows=[]
 for path,what in files:
  txt=b.source(path);rows.append([path,str(len(txt.splitlines()))+'행',what,'현재 원문 / 아래 코드 부록'])
 return add(src,pg,sess,title,
  t(['파일·이벤트','길이','역할','수록 상태'],rows,[215,50,130,98]),
  note('“받은 코드” 칸은 과거 AI 답변이 확보되지 않아 현재 소스 목록으로 채웠다. 부록에는 이 목록의 실제 파일 또는 명시한 완전한 함수를 연속 수록한다. 생략한 줄은 전체 파일 수록이라고 표시하지 않는다.'),
  h('고르고 고치기'),t(['검토','결정·이유'],[['등록 여부','yyp에 등록된 리소스를 기준으로 설명한다.'],['단위와 상태','실제 초·게임 분·슬롯·품질 ID를 구분한다.'],['주석과 코드 충돌','동작을 결정하는 실제 값·분기를 우선한다.'],['이번 작성의 소스 변경','원본 게임은 변경하지 않았다. 촬영 보조 코드는 별도 복사본에만 존재한다.']],[130,363]))

# 1~7차시 합본 84쪽: 원본의 모든 쪽에 대응하는 작성 페이지.
q=copy.deepcopy(OLD[0]);q['blocks']=[x for x in q['blocks'] if x[0]!='im'];q['blocks'].insert(1,art('title.jpg','현재 게임의 실제 타이틀 화면',245));q['original']=[0,1];b.pages.append(q);ORIG[(0,1)]=q
add(0,2,0,'제출 확인표 · 1~3차시',t(['차시·장','작성한 내용','근거'],[['1차시 1~5장','개요·레퍼런스·시놉시스·흐름·주인공/적/장비','현재 규칙과 실제 피드백'],['1차시 검사·부록','문제와 정리, AI 원문 여부','현재 분석 / 미제공 원문 구분'],['2차시 6~9장','룸·오브젝트·관계·그림·소리·시작 수치','YY와 등록 yyp, GML'],['3차시 만든 그림','주인공·가공·설정·나머지 8개 리소스 시트','최종 PNG와 프레임 메타데이터'],['생성 이력','과거 생성 프롬프트는 자료 없음','재현용 요청문 별도 표기']],[123,240,130]),h('수록 방식'),p('1~7차시 합본 84쪽, 8차시 17쪽, 9차시 14쪽, 10차시 15쪽의 항목을 각각 대응시켰다. 원문 소스와 기능별 사진 설명을 추가한 쪽은 해당 차시의 연장 부록으로 이어 붙였다.'),note('페이지 수를 위해 빈 양식을 붙이지 않는다. 모든 원본 대응 페이지에 작성 내용·근거·확인 상태를 넣고, 원문 코드가 길면 읽을 수 있는 크기로 쪽을 나눈다.'))
add(0,3,0,'제출 확인표 · 4~10차시',t(['차시','작성·검증 내용','사진·증거'],[['4','이동·충돌·카메라·이벤트 원문','걷기·부활·방 진입'],['5','타이틀·가방·도감·로드·저장 구조','test1 Load와 실제 진행 상태'],['6','소리 설정·시간대·효과·선택·식사 파티클','음량/화면 옵션·야간 횃불·식사'],['7','농사·낚시·손질·조리·식당 영업','밭·물가·도마·조리대·주문·서빙'],['8','맵·광맥·제련·건축·마감','구리/철 광석·화로·상자·작업대'],['9','현재 수치·변경 diff·실행 기록·추가 시험','실제 변화와 계산 결과 구분'],['10','의견 3개·연출·최종 화면·후속 과제','원문 인용 / 목표 미구현 명시']],[45,268,180]),h('확인 표시의 뜻'),p('실행 확인은 실제 게임에서 화면과 결과를 관찰한 항목이다. 코드 확인은 호출과 분기를 읽어 확인한 항목이다. 촬영 배치는 사진에 필요한 위치나 시설 창을 촬영 도구로 맞춘 경우다. 미확인은 수행하지 않은 시험이다.'),note('두 판의 밸런스 변경 완주·과거 AI 대화·미구현 목표 수정의 전후 사진을 수행한 것처럼 꾸미지 않았다.'))
add(0,4,0,'전체 목차',t(['차시','장·내용','쪽'],[[str(i)+'차시',s,'자동 계산'] for i,s in enumerate(['1~5장 기획·검사·AI 기록','6~9장 구조·리소스·시작 수치','만든 그림·가공·GameMaker 설정','12·13장 이동 구현·확인','11~13장 메뉴·HUD·저장','소리·게임 효과 두 사이클','채집·농사·낚시·요리·식당 이벤트','맵·광석·화로·건설·마감','15장 수치와 이유·테스트','14~16장 피드백·연출·최종 화면'],1)],[60,343,90]),h('원본과 추가 부록'),p('원본 130개 페이지의 대응 내용 뒤에 각 차시 관련 코드와 실행 사진 설명을 추가한다. 각 코드 쪽에는 원본 파일·시작 행·계속 여부를 표기한다. PDF 책갈피로 차시와 하위 장으로 이동할 수 있다.'),note('10조(봉사동 보이즈) · 6011920 박형민 · 6012069 이주영 / 작성 기준 2026.12.10, HEAD da3c980'))
divider(0,5,1,'1부. 기획',['게임의 한 줄 소개와 핵심 재미','모험·재료 가공·식당 경영의 연결','현재 구현·미구현 목표·실제 의견 구분'])
clone(0,6,1,'1. 게임 개요')
clone(0,7,1,'2. 레퍼런스 분석')
clone(0,8,1,'3. 세계관과 등장인물')
clone(0,9,1,'4. 한 판 흐름과 상태')
clone(0,10,1,'4. 게임 화면과 조작',image=('14_restaurant_full_layout.jpg','test1의 식당: 작업 공간·테이블·손님·HUD의 실제 배치',245))
clone(0,11,1,'5. 주인공·적·장비와 기획 점검')
add(0,12,1,'5. 변형 적과 성장 요소',t(['항목','현재 구현','설계상 의미'],[['변형 적','그린 슬라임 외 추가 변형 적 미확인','색만 바꾼 적을 존재한다고 쓰지 않음'],['보스','시작 바이옴의 boss는 undefined','보스·클리어 연출은 후속 범위'],['경험치 성장','요구 XP=20+(레벨-1)×15','레벨별 요구량이 선형 증가'],['현재 test1','3레벨·XP 35·식당 1레벨 저장','실제 플레이가 누적된 세이브'],['식당 성장','5→9→18 메뉴칸, 1→3레벨','장기 재료 소비와 생활 공간 확장'],['강화 카드','레벨업 카드 선택 미구현','양식의 강화 칸을 경험치·장비·식당 성장으로 대체']],[105,215,173]),h('기획과 현재의 범위'),p('주인공이 강해지는 통로는 경험치와 장비, 생활 기반 확보다. 적 종류나 보스와 별개로 플레이 목적을 보여 주는 단계 안내가 부족하다는 피드백이 있어, 10차시에서는 목표 전달을 개선 과제로 다룬다.'),ref('근거: scr_ui_anim player_stats_xp_needed / scr_monsters / scr_building / test1 JSON'))
clone(0,13,1,'5. 주인공·적·장비와 기획 점검',newtitle='1~5장 검사와 정리')
divider(0,14,1,'1차시 부록',['개요·세계관은 현재 활동을 소개하는 문장으로 작성','플레이 경험·과거 AI 원문·개인 기여는 근거가 있을 때만 기재','미구현 엔딩과 특별한 농사법은 후속 범위로 표시'])
ai_record(0,15,1,[('개요','scr_wild_world·scr_restaurant_service','현재 게임의 반복 루프를 한 문장과 핵심 재미 3가지로 설명하라.'),('기획 검사','등록 yyp·GML','미구현 보스·엔딩·레벨업 카드를 현재 기능과 구별하라.')])
divider(0,16,2,'2부. 리소스',['룸과 오브젝트의 책임','스프라이트의 실제 크기·프레임·원점','그림·소리와 시작 수치'])
clone(0,17,2,'6. 게임 구조: 룸과 진행 사이클')
clone(0,18,2,'6. 오브젝트와 데이터 관계')
clone(0,19,2,'7. 스프라이트 목록')
add(0,20,2,'7. 아이템·배경·UI 리소스',t(['종류','실제 리소스','사용하는 곳'],[['성장 작물','spr_HeartBeet_crop / 16×16 / 4프레임','밭의 성장 단계를 image_index로 선택'],['작물 아이콘','spr_HeartBeet / 32×32 / 4프레임','일반·고품질·실루엣·손/바닥 표현'],['장비','spr_wooden_hoe / spr_wooden_fishing_rod','가방 아이콘과 사용 자세'],['원석·주괴','spr_raw_copper / spr_copper_bar / 철 계열','광석 채집과 제련 전후 구분'],['건물','spr_restaurant / 96×96 / 1프레임','건설 구역에 완성 건물 표시'],['바닥','ts_all·ts_farmland·ts_wetland','야생·경작지·물 상태 겹치기'],['화면 표시','도감·미니맵·핫바·식당 메뉴판','색·프레임·아이콘으로 정보 구분']],[80,245,168]),art('spr_raw_copper_sheet.png','프로젝트 원석 PNG 두 프레임',80),art('spr_copper_bar_sheet.png','프로젝트 주괴 PNG 두 프레임',80),ref('근거: sprites/*.yy·png / tilesets/*.yy / inventory_world_frame'))
clone(0,21,2,'8·9. 리소스 계획과 시작 숫자',newtitle='8. 그림과 사운드 계획')
clone(0,22,2,'8·9. 리소스 계획과 시작 숫자',newtitle='9. 시작 숫자와 진행 기준')
divider(0,23,2,'2차시 부록',['미등록 파일과 등록 리소스 수 구분','옛 농사·상태 스크립트와 현재 호출 구분','개인 담당은 미제공으로 공동 프로젝트 표기'])
ai_record(0,24,2,[('구조','Table of adventure.yyp','등록된 룸·오브젝트·스크립트 수와 책임을 추출하라.'),('메타데이터','sprites/*.yy','각 그림의 width·height·frames·sequence 원점을 대조하라.')])
divider(0,25,3,'2부. 리소스: 만든 그림',['주인공 52프레임과 방향 배열','투명 PNG·원점·게임 내 확대 표시','적·작물·도구·원석·건물·UI 시트'])
clone(0,26,3,'만든 그림 1. 주인공 시트')
clone(0,27,3,'만든 그림 2. 가공과 GameMaker 설정',newtitle='2. 가공과 파일 대응')
clone(0,28,3,'만든 그림 2. 가공과 GameMaker 설정',newtitle='3. GameMaker 설정 확인')
ART_SHEETS=[('그린 슬라임','spr_GreenSlime','중립 배회와 공격 12프레임','대기 0~5, 공격 6~11; 판정 프레임은 monster_rules에 정의'),('하트비트 성장','spr_HeartBeet_crop','성장 4단계','마지막 프레임 3 × 단계 120분 = 총 360게임분'),('하트비트 아이콘','spr_HeartBeet','작물·품질·실루엣·손의 표현','가방과 바닥에 사용하는 프레임이 다르므로 코드 확인'),('나무 괭이','spr_wooden_hoe','32×32 농기구','경작지 생성·되돌리기 동작과 연결'),('나무 낚싯대','spr_wooden_fishing_rod','낚시 도구 4프레임','도구 아이콘과 투척 자세, 낚싯대 끝 좌표 사용'),('원석·주괴','spr_raw_copper','제련 전 재료','furnace_recipes의 입력과 출력에 같은 아이템 ID 사용'),('나무 검','spr_wooden_sword','근접 장비','장비의 공격력 수치를 전투 함수가 읽음'),('식당 건물','spr_restaurant','96×96 완성 건물','6×3칸 건설 구역 아래 가운데에 맞춰 표시')]
for pg,(name,spr,desc,why) in enumerate(ART_SHEETS,29):
 meta=json.loads((HERE/'assets/manifest.json').read_text(encoding='utf-8'))['sprites'][spr]
 add(0,pg,3,'4. 나머지 그림 시트: '+name,
  art(spr+'_sheet.png',f'실제 PNG 미리보기: {spr}',175),t(['항목','작성'],[['시트 설명',desc],['크기·프레임',f'{meta["width"]}×{meta["height"]}px / {meta["frames"]}프레임'],['원점·YY 재생값',str(meta['origin'])+' / '+str(meta['fps'])+' fps'],['현재 채택','프로젝트 등록 및 코드 참조 확인'],['생성 프롬프트','과거 원문 미제공. 아래 재현용 요청문과 구분.'],['채택 이유·주의',why]],[115,378]),h('재현용 요청문'),p(f'“현재 {name}의 색·크기·실루엣을 유지하고 {desc}에 필요한 프레임을 투명 배경으로 구분하라. 게임에서 쓰는 원점과 프레임 구간을 바꾸지 말고 최종 PNG와 설정을 대조하라.”'),ref('자료: sprites/'+spr+'/*.png·yy / 현재 사용 코드'))
divider(0,37,3,'3차시 부록',['생성 원문·가공 당시 실험은 미제공','현재 PNG의 투명도·프레임·원점은 직접 확인','손님 전용 그림 대신 주인공 그림을 공유하는 상태'])
ai_record(0,38,3,[('주인공','spr_main_chracter','4방향·52프레임과 64×64 원점을 대조하라.'),('추가 그림','8종 시트 PNG','기존 그림의 실제 프레임을 문서에서 식별 가능한 크기로 배열하라.')])
divider(0,39,4,'3부. 구현: 첫 사이클',['주인공 이동 입력과 정규화','충돌과 깊이·카메라','실제 이벤트 전체를 코드 부록에 수록'])
clone(0,40,4,'12. 첫 코드 사이클: 주인공 이동')
clone(0,41,4,'12. 이동 코드와 고른 이유')
verification(0,42,4,'13. 이동과 플레이 룸 확인',[['로드와 부활','실행','test1의 HP·허기 0 저장 → 쓰러짐 → 부활'],['방 출입과 걷기','실행','식당 문 앞 이동 후 F로 진입'],['방향 정규화·충돌','코드','축별 재시도와 delta_time 상한 확인']],('03_respawn_outside_restaurant.jpg','test1 로드 후 실제 부활 상태와 바닥에 떨어진 가방 아이템',245))
divider(0,43,4,'4차시 부록',['원본 이동 규칙과 촬영용 입력 보조 구분','실제 단위 px/초·초·프레임 구간 확인','원문 이벤트를 행 번호와 함께 수록'])
ai_record(0,44,4,[('이동','obj_main_chr_girl Create·Step','60px/초 이동과 정규화·발끝 충돌·프레임 범위를 설명하라.'),('촬영','분리된 촬영 복사본','짧은 자동 입력을 보조하되 원본 소스와 저장은 보존하라.')])
issue_record(0,45,4,[['키 입력과 촬영','짧은 자동 키 입력이 연속 이동을 충분히 유지하지 못함','분리된 촬영 복사본에서 방향 입력 유지 시간만 보조'],['시작 저장 상태','test1의 hp=0, hunger=0','로드 시 실제 쓰러짐과 캠프 부활 확인'],['발끝 충돌','벽·물·자원·건물 검사 분리','해당 분기와 축별 재시도 코드 수록']])
divider(0,46,5,'3부. 구현: 게임 화면',['타이틀과 로드·일시정지','가방·도감·맵·옵션','저장 데이터를 쓰고 검증하는 경로'])
clone(0,47,5,'11·12. 게임 화면: 타이틀과 메뉴',newtitle='12. 게임 화면: 지금과 정할 것')
impl(0,48,5,'타이틀·HUD·가방·도감',['obj_title_menu','obj_main_chr_girl','scr_item_book','scr_inventory'],'Playing·Pause·Settings·Load 상태와 각 UI 입력을 분리한다.','“현재 메뉴 상태와 화면 전환을 설명하라. 열린 창의 Esc를 우선 처리하고, 도감과 메뉴가 열린 동안 월드 입력을 막아라. 가방과 도감의 아이템 ID·발견 상태는 저장 데이터와 연결한다.”')
code_index(0,49,5,'12. 받은 코드·고르고 고치기',[('objects/obj_title_menu/Create_0.gml','메뉴·시간·설정·저장 초기화'),('objects/obj_title_menu/Step_1.gml','상태 전환과 입력'),('scripts/scr_item_book/scr_item_book.gml','도감 입력과 상세 표시')])
verification(0,50,5,'13. 타이틀·게임·로드 확인',[['test1 목록 표시','실행','Load에서 이름과 저장 시각 확인'],['실제 진행 복원','실행','3레벨·식당·농장·가방 복원'],['기존 저장 무변경','해시 비교','촬영 전후 원본 파일의 SHA256 비교']],('01_load_test1.jpg','직접 선택한 Load → test1 저장 목록',250))
clone(0,51,5,'11·12. 게임 화면: 타이틀과 메뉴',newtitle='11. 타이틀 화면 배치')
clone(0,52,5,'11. 게임 HUD와 가방',newtitle='11. 게임 중 화면 배치')
add(0,53,5,'11. 끝 화면: 쓰러짐과 복귀',photo('02_respawn_countdown.jpg','실제 test1 로드 직후 쓰러짐과 부활 카운트',285),t(['요소','위치','기능'],[['쓰러졌습니다','화면 중앙','체력 0 상태를 명확히 알림'],['부활 초','중앙 아래','3초의 대기 시간을 카운트'],['어두운 배경','화면 전체','입력과 상태 변화를 구분'],['복귀','캠프','상태 최대치의 절반으로 회복, 핫바 외 가방은 드롭']],[100,100,293]),note('현재 게임에는 최종 STAGE CLEAR 화면이 없다. 양식의 끝 화면 칸은 실제 구현된 쓰러짐·부활을 기록하며 미구현 엔딩을 사진으로 꾸미지 않는다.'),ref('근거: player_death_draw_gui / player_respawn'))
divider(0,54,5,'5차시 부록',['test1 로드와 메뉴 직접 확인','현재 저장 방식과 실제 저장 복구 시험 구분','설정·표시·키 우선순위 기록'])
ai_record(0,55,5,[('메뉴 상태','obj_title_menu Create·Step','TitleMenuPage별 진입·종료 조건과 입력 우선순위를 정리하라.'),('저장','write_progress·read_progress_file','교대 파일 쓰기·revision·name·gold 검증과 식당 밖 복귀 좌표를 설명하라.')])
issue_record(0,56,5,[['test1 진행의 보존','화면 촬영은 플레이 상태를 바꿀 수 있음','원본 JSON 백업·저장 차단 복사본·해시 비교'],['현재 골드 해석','New와 Load의 값이 다름','New는 reset 10,000G / test1은 10,760G 복원'],['사진 반복','이전 문서가 캠프 사진을 반복','시설·행동·상태별 서로 다른 캡처로 대체']])
divider(0,57,6,'2부. 리소스: 만든 소리',['실제 사운드 이름과 재생 순간','전체·효과음·음악·환경음 구분','화면과 연동되는 효과 확인'])
clone(0,58,6,'만든 소리: 목록과 사용 순간',newtitle='소리: 지금 상태와 정하기')
clone(0,59,6,'만든 소리: 목록과 사용 순간',newtitle='만든 소리와 파일 목록')
divider(0,60,6,'3부. 구현: 소리와 효과',['사이클 ① 오디오 그룹과 음량','사이클 ② 선택·피격·시각 효과','시간대 연출·횃불·식사 피드백'])
impl(0,61,6,'① 소리 넣기',['scr_ui_anim','obj_title_menu','sounds/*'],'행동 효과음, 기본 음악, 낮밤 환경음을 별도 음량 경로로 재생한다.','“sfx_play의 사운드 존재·그룹 로드 검사와 재생 호출을 설명하라. BGM과 환경음을 구분하고 설정 슬라이더가 각 경로에 적용되는지 대조하라.”')
clone(0,62,6,'12. 사이클 ① 소리 넣기',newtitle='12. 소리 코드와 판단')
clone(0,63,6,'12. 사이클 ② 게임 효과',newtitle='게임 효과: 무엇을 다듬었나')
impl(0,64,6,'② 선택·피격·식사 효과',['scr_camera_zoom','scr_monsters','scr_see_through','scr_restaurant_service'],'대상 선택·피격 감쇠·가림 처리·음식 파티클을 담당 상태에 맞춰 그린다.','“효과가 발생하는 순간·지속 시간·그리는 층을 구분해 설명하라. 선택 테두리와 쓰러짐, 흔들림·식사 파티클이 어떤 상태를 알리는지 코드와 화면을 함께 대조하라.”')
clone(0,65,6,'12. 사이클 ② 게임 효과',newtitle='12. 효과 코드와 고른 이유')
verification(0,66,6,'13. 소리 넣기 확인',[['음량 항목 구분','실행','전체·효과음·음악·환경음 슬라이더'],['음악 15% 등 현재 설정','실행','test1 촬영 시 설정 창에서 관찰'],['소리의 실제 크기·혼합 품질','추가 청취','사진만으로 청취 결과를 대신하지 않음']],('12_audio_settings.jpg','실제 소리 설정: 전체·효과음·음악·배경음',260))
verification(0,67,6,'13. 효과 넣기 확인',[['식사 중 음식 표시','실행','서빙 후 테이블 위 그림자베리'],['주문 오류 안내','실행','다른 음식 선택 시 붉은 안내'],['피격 흔들림·투시','코드','감쇠 함수와 70% 가림 기준']],('10_food_on_table.jpg','실제 음식 서빙 직후의 테이블·손님 상태',245))
divider(0,68,6,'6차시 부록',['오디오 원문과 설정 창','실행 확인·코드 확인·청취 미검증 분리','효과를 상태 변화와 연결해 설명'])
ai_record(0,69,6,[('소리','sfx_play·오디오 설정','오디오 그룹별 음량과 실제 호출을 대조하라.'),('효과','screen_shake·투시·식사 파티클','시작 조건·지속 시간·그리는 위치를 목록으로 정리하라.')])
issue_record(0,70,6,[['배경음과 음악','서로 다른 음량 경로','전체·효과음·음악·환경음으로 구분'],['짧은 효과의 캡처','타격·결제 팝업은 짧게 표시','음식이 놓인 식사 상태·골드 변화도 함께 증거로 사용'],['미확보 수정 전 사진','현재 실행만 있음','Git 이력과 현재 화면을 구별해 표기']])
divider(0,71,7,'3부. 구현: 이벤트 추가',['① 채집·농사·낚시','② 손질·요리·식당 주문과 결제','입력·아이템·보상·저장 연결'])
clone(0,72,7,'12. 이벤트 ① 채집·농사',newtitle='12. 사이클 ① 정하기와 이벤트 표')
impl(0,73,7,'① 채집·농사·낚시',['scr_wild_resources','scr_wild_farm','scr_wild_fishing','obj_wild_controller'],'채집·물주기·성장·수확과 입질·장력 미니게임을 야생에 연결한다.','“도구 종류와 대상에 따라 채집·경작·낚시 입력이 중복되지 않게 흐름을 설명하라. 야생 밭의 물·성장값은 저장에 포함하고, 낚시 상태가 이동을 막는 구간과 취소 조건을 명시하라.”')
code_index(0,74,7,'12. 사이클 ① 코드와 선택',[('scripts/scr_wild_farm/scr_wild_farm.gml','야생 밭·물·성장·수확·저장'),('scripts/scr_wild_fishing/scr_wild_fishing.gml','투척·입질·장력·획득'),('objects/obj_wild_controller/Step_0.gml','입력 처리 순서')])
clone(0,75,7,'12. 이벤트 ④ 식당 운영',newtitle='12. 사이클 ② 식당 이벤트 정하기')
impl(0,76,7,'② 손질·조리·식당 운영',['scr_inventory 도마·조리대','scr_restaurant_service','scr_cooking_entries'],'도마 재료를 세 번 자르고 조리대의 그릇·재료 조합을 만든 뒤 주문에 맞게 서빙한다.','“현재 도마는 3번 자르기, 조리대는 그릇과 재료 조합을 사용한다. 레시피 데이터와 실제 조리대에서 가능한 2종 샐러드를 구분하라. 주문과 다른 음식은 소비하지 않고, 정확한 서빙 후 식사·결제를 진행하는 경로를 설명하라.”')
code_index(0,77,7,'12. 사이클 ② 코드와 선택',[('scripts/scr_inventory/scr_inventory.gml','도마·조리대·레시피북 함수는 완전한 함수 단위 수록'),('scripts/scr_restaurant_service/scr_restaurant_service.gml','주문·서빙·식사·결제 전체'),('scripts/scr_cooking_entries/scr_cooking_entries.gml','등록 레시피 정의')])
verification(0,78,7,'13. 사이클 ① 실행 화면',[['물과 성장 단계','코드','완성 360분·물 없으면 정지'],['test1 완성 밭','실행','성장한 하트비트와 경작지'],['낚시 미니게임','화면 확인','도구 선택·투척·입질·장력 화면은 촬영 기록에 구분']],None)
verification(0,79,7,'13. 사이클 ② 실행 화면',[['메뉴 등록과 영업','실행','3/5 메뉴, 영업 시작, 손님 입장'],['잘못된 음식','실행','다른 음식 안내, 수량 유지'],['정확한 서빙·판매','실행','베리 31→30, 골드 10,760→10,780G']],('08_customer_order.jpg','실제 입장한 손님과 하트비트 주문 말풍선',245))
divider(0,80,7,'7차시 부록',['실제 test1의 농장·식당을 활용','등록 레시피와 현재 조리 창의 범위 구분','주문·서빙·결제를 직접 확인'])
ai_record(0,81,7,[('농사·낚시','wild_farm·wfish 함수','상태·아이템·저장 연결과 취소 조건을 정리하라.'),('손질·조리','cutting_board·cooking_table','시간 레시피와 실제 3회 자르기·조리대 조합을 혼동하지 말라.'),('영업','restaurant_service','주문 오류·수량 감소·식사·결제의 실제 증거를 연결하라.')])
issue_record(0,82,7,[['레시피 설명 과대 해석','등록 레시피와 실제 조리대 목록이 다름','현재 cooking_table_recipes 2종과 도마 3회 자르기로 바로잡음'],['주문과 다른 음식','꿀사과 선택 시 베리 주문과 불일치','베리로 바꿔 E 서빙 후 20G 수입 확인'],['사망 저장 로드','가방 아이템이 바닥에 떨어짐','원본 test1을 변경하지 않고 촬영 복사본에서 회수·확인']])
code_index(0,83,7,'부록 D-①. 농사·낚시 원문 목록',[('scripts/scr_wild_farm/scr_wild_farm.gml','전체 파일'),('scripts/scr_wild_fishing/scr_wild_fishing.gml','전체 파일')])
code_index(0,84,7,'부록 D-②. 조리·영업 원문 목록',[('scripts/scr_restaurant_service/scr_restaurant_service.gml','전체 파일'),('scripts/scr_inventory/scr_inventory.gml','손질·조리·레시피북 완전한 함수 묶음')])

# 8차시 원본 17쪽.
divider(1,1,8,'8차시 · 맵·아이템과 마감',['게임: Table of Adventure','10조(봉사동 보이즈) / 박형민·이주영','현재 구현: 광맥·광석·제련·식당 확장'])
add(1,2,8,'이 문서의 뼈대: 8차시',t(['부·장','이번 차시 작성'],[['3부 12·13장','맵·광석·화로·건설과 실제 실행 화면'],['4부 14장','찾은 문제와 현재 변경 이력·검증'],['부록 A·B·C','AI 기록·기획 변경·문제 해결의 근거 수준'],['부록 D','세계 생성·바이옴·제련·건축의 실제 코드']],[145,348]),p('생활 기능을 별도 메인 필드가 아닌 야생에 통합한 현재 구조를 기준으로, 탐험에서 원석을 얻고 화로로 주괴를 만드는 흐름을 설명한다. 식당은 설계도·재료·실내·메뉴판으로 이어진다.'))
divider(1,3,8,'3부. 구현: 맵·아이템',['결정론적 시드·바이옴·광맥','광석·원석·주괴의 서로 다른 의미','건축·설치물 상태와 저장'])
clone(1,4,8,'12. 맵·아이템 추가: 무엇을 마감했나',newtitle='12. 사이클 ① 지금과 만들 것')
impl(1,5,8,'① 맵·광석·화로·건물',['scr_wild_world','scr_wild_biomes','scr_wild_veins','scr_furnace','scr_building'],'지형·자원 생성, 채광 산출물, 제련과 건설의 아이템 연결을 설명한다.','“현재 등록된 숲과 미개척 지역을 구별하라. 시드와 변경 상태, 광맥 확률과 보장 스폰을 설명하고 원석 1개가 5초 후 주괴 1개가 되는 경계를 검증하라. 식당 설치·저장 키와 내부 상태도 연결하라.”')
code_index(1,6,8,'12. 사이클 ① 받은 코드·선택',[('scripts/scr_wild_world/scr_wild_world.gml','세계 생성과 복원'),('scripts/scr_furnace/scr_furnace.gml','제련과 전용 창'),('scripts/scr_building/scr_building.gml','설계도·설치·철거 함수 묶음')])
clone(1,7,8,'12. 월드 생성·광맥·탐험 지도',newtitle='13. 맵·아이템 실행 확인')
divider(1,8,8,'4부. 게임성: 마감',['앞 차시 미확인 항목 추적','실제 Git 변경과 현재 UI 비교','완료·미완료·후속 기획 구분'])
clone(1,9,8,'14. 플레이 점검과 마감 기록')
impl(1,10,8,'② 마감과 기능 연결 점검',['Git ece04ac','7289839','9b1d42f','6e32ce2'],'현재 구현에서 실제로 달라진 구조·수치·표시를 추적한다.','“존재하는 커밋의 diff와 현재 소스를 근거로 문제·처리·결과를 정리하라. 광맥 밖 자원 밀도, 화로 제목, 식당 도감 접근을 확인하고 현재 화면을 수정 전 화면으로 표시하지 말라.”')
code_index(1,11,8,'14. 마감 코드와 고른 이유',[('scripts/scr_wild_biomes/scr_wild_biomes.gml','밀도와 광맥 boost'),('scripts/scr_controls/scr_controls.gml','단축키와 현재 안내 상태'),('scripts/scr_furnace/scr_furnace.gml','전용 팔레트와 UI')])
verification(1,12,8,'14. 마감 후 확인',[['식당 내부 복원','실행','test1의 화로·조리대·선반·테이블'],['식당에서 도감 접근','실행/코드','R 입력 경로와 현재 도감'],['광맥 밖 밀도 반감','diff','7289839 변경 전·후 값 확인'],['전체 신규 세계 분포','추가 시험','같은 조건의 여러 시드 자원 개수 측정 필요']],('14_restaurant_full_layout.jpg','저장된 식당 내부 배치: 조리 시설과 손님 공간',235))
divider(1,13,8,'8차시 부록',['본문의 맵·아이템·마감과 원문 연결','수정 전 이미지 미확보는 Git diff로 구별','원본 저장 해시 보존'])
ai_record(1,14,8,[('맵','wild_world·wild_biomes','등록된 바이옴과 고리 설정을 구분하라.'),('제련','furnace_tick','입출력 1:1·스택 99·5초·막힌 결과 칸을 설명하라.')])
issue_record(1,15,8,[['지역 과대 소개','바깥 고리 설정은 있으나 추가 바이옴은 미등록','시작 숲만 현재 플레이 가능한 지역으로 기술'],['화로 막힌 출력','출력이 다른 종류 또는 99개','시간을 완료 경계에서 유지하고 출력 비움 후 계속'],['보존 대상','사용자 test1','원본 소스·원본 저장은 수정하지 않음']])
code_index(1,16,8,'D-①. 맵·제련 코드 목록',[('scripts/scr_wild_world/scr_wild_world.gml','전체'),('scripts/scr_wild_biomes/scr_wild_biomes.gml','전체'),('scripts/scr_furnace/scr_furnace.gml','전체')])
code_index(1,17,8,'D-②. 건축·마감 코드 목록',[('scripts/scr_building/scr_building.gml','건설·설치·저장의 완전한 함수'),('scripts/scr_restaurant/scr_restaurant.gml','출입·내부 상태 완전한 함수')])

# 9차시 원본 14쪽.
divider(2,1,9,'9차시 · 게임성 ②',['15장: 규칙과 수치','현재 변경 이력과 직접 실행 기록','숫자 변경 실험은 수행 여부를 정확히 표기'])
add(2,2,9,'이 문서의 뼈대: 9차시',t(['단계','이번 문서에서 한 것'],[['① 규칙 확인','현재 값의 실제 호출 경로·기획 목적 대조'],['① 숫자 모으기','미사용 스크립트를 제외하고 규칙 함수와 매크로 목록 작성'],['② 실행 기록','test1 로드·부활·영업·서빙·수입·시설 사용을 기록'],['② 변경 수치','실제 Git 전후와 실험 제안을 구분'],['부록 D','슬라임·상태·현재 수치 원문 수록']],[130,363]),note('기존 원문을 모르는 수업 당시 두 판을 재현한 것처럼 쓰지 않는다. 이번 직접 실행 기록과 계산 검증을 분리하고, 단일 숫자 변경 실험은 미수행이면 그대로 표시한다.'))
divider(2,3,9,'4부. 게임성: 수치와 검증',['체력·허기·자원·성장·낚시·제련','실제 초와 게임 분 구분','진행 목표 문제는 수치 조정과 구분'])
clone(2,4,9,'15. 기획과 현재 규칙 비교')
impl(2,5,9,'규칙 확인·밸런스 위치 정리',['monster_rules','monster_spawn_rules','player_stats_hunger_rules','wild_crop_total_minutes'],'설정과 실제 호출, 과거 규칙과 현재 규칙을 구분한다.','“현재 플레이 경로에서 사용하는 수치를 표로 정리하라. 미사용 scr_player_stats와 옛 농사 240분을 현재 규칙으로 오인하지 말고, 실제 초·게임 분·스택 단위를 구분하라.”')
code_index(2,6,9,'15. 받은 코드와 판단',[('scripts/scr_monsters/scr_monsters.gml','전투·스폰·쓰러짐'),('scripts/scr_ui_anim/scr_ui_anim.gml','상태·허기·회복·경험치 함수'),('scripts/scr_wild_fishing/scr_wild_fishing.gml','등급별 가중치·장력')])
verification(2,7,9,'15. 규칙 확인 결과',[['test1 상태 복원과 부활','실행','HP·허기 0 → 쓰러짐 → 절반 회복'],['메뉴 가격과 수입','실행','그림자베리 서빙 후 +20G'],['서빙 재료 소비','실행','베리 31개에서 30개'],['비교용 숫자 임시 변경','없음','밸런스 값은 바꾸지 않음']],('11_sale_gold_10780.jpg','실제 판매 후 골드 10,780G: 이전 10,760G에서 20G 증가',250))
add(2,8,9,'15. 목표와 실제 실행 기록',t(['목표','확인 방법','현재 결과'],[['첫 활동의 이해','시작·도구·시설·판매 경로 설명','목표 안내 부족은 실제 피드백으로 남음'],['음식 판매의 연결','메뉴→주문→서빙→결제','이번 직접 실행에서 확인'],['가방과 저장 보존','동작 전후 수량·원본 해시 비교','수량 변화는 복사본, 원본 파일은 보존']],[110,200,183]),t(['판·구간','같게 둔 것','해 본 것·관찰','다음'],[['R1: 로드·부활','test1 revision 5','HP·허기 0으로 시작, 쓰러짐과 캠프 복귀','목표 안내와 상태 이해 확인'],['R2: 영업·서빙','메뉴 가격 20G 유지','다른 음식은 안내만, 베리 1개 서빙 후 20G','새 플레이어의 이해도 시험'],['R3: 시설·재료','현재 제작·조리 규칙','도마·조리대·화로 창과 재료 이동','경계 조건·긴 플레이 반복']],[63,110,220,100]),note('R1~R3는 이번 실행 구간 기록이다. 숫자 하나를 바꾸고 끝까지 완주한 비교 두 판은 아니며, 조건을 바꾼 실험 결과로 포장하지 않는다.'),ref('근거: 현재 test1 직접 실행·사진·현재 함수'))
clone(2,9,9,'15. 실제로 바뀐 숫자와 이유')
divider(2,10,9,'9차시 부록',['코드의 현재값과 실제 Git 변경','직접 실행·계산·제안의 구분','마지막에 남긴 수치는 원본 그대로'])
ai_record(2,11,9,[('수치 추적','Git 7289839','개별 density와 boost의 전후를 비교하라.'),('실행 기록','test1 사진·수량·골드','조작과 결과를 기록하고 미수행 숫자 실험은 구분하라.')])
issue_record(2,12,9,[['주석과 값 충돌','슬라임 주석의 “상한 없음”과 max_monsters=32','실제 값 32를 기준으로 표기'],['성장 시간 오독','옛 growth_minutes=240 / 야생 120×3','야생 총 성장 360게임분으로 정리'],['비교 시험 미수행','수치 변경 두 판 완주 기록 없음','실제 구간 기록·계산·실험안을 구별']])
code_index(2,13,9,'D-①. 규칙·수치 원문',[('scripts/scr_monsters/scr_monsters.gml','전체 전투 규칙'),('scripts/scr_ui_anim/scr_ui_anim.gml','상태·허기·음식·경험치 함수')])
code_index(2,14,9,'D-②. 현재 밸런스 표',[('scripts/scr_wild_biomes/scr_wild_biomes.gml','실제 density·boost'),('scripts/scr_wild_farming/scr_wild_farming.gml','')]) if False else add(2,14,9,'D-②. 마지막에 유지한 밸런스',t(['값','현재 값','이번 변경'],[['야생 성장 단계','120게임분','없음'],['씨앗 반환','50%','없음'],['제련','5초/원석','없음'],['슬라임 HP/피해','50 / 20','없음'],['허기 감소','10실초마다 1','없음'],['그림자베리 판매','20G','없음'],['현재 광맥 외 철 밀도','잔디/흙 0.0015','실제 이전 변경은 Git 7289839']],[150,170,173]),note('이번 문서 작성은 게임 밸런스 수정 작업이 아니다. 제안값과 실제 채택값을 혼동하지 않도록 현재 유지값을 그대로 적었다.'),ref('원문: scr_wild_farm / scr_furnace / scr_monsters / scr_ui_anim / scr_wild_biomes'))

# 10차시 원본 15쪽.
divider(3,1,10,'10차시 · 게임성 ③',['실제 외부 의견 3개','목표 안내와 특별한 농사법의 과제','현재 기능의 다양한 최종 실행 화면'])
add(3,2,10,'이 문서의 뼈대: 10차시',t(['장','작성 내용'],[['14. 플레이 테스트','사용자가 제공한 의견 원문과 원인·수정 범주'],['15. 바꾼 숫자','숫자 의견 없음 / 현재 값 유지 이유'],['16. 연출','현재 화면·고칠 것·구체 요청·미구현 구분'],['13. 마지막 실행','test1의 다양한 시설·행동·결과'],['부록 A~D','AI 기록·기획 변화·확인 문제·실제 원문 코드']],[135,358]),p('기능이 많다는 사실과 게임의 목표가 잘 전달된다는 평가는 다르다. 실제 의견은 현재 화면과 코드의 한계에 연결하고, 구현되지 않은 목표 패널을 완성된 화면으로 만들지 않는다.'))
divider(3,3,10,'4부. 게임성: 의견과 마무리',['실제 말 그대로 기록','목표 전달·차별화·숫자 문제 구분','현재 실행 결과와 다음 개선 사양'])
clone(3,4,10,'14. 실제 플레이 피드백')
clone(3,5,10,'15. 피드백 이후 숫자 판단')
clone(3,6,10,'16. 연출: 목표를 읽히게 하는 개선안')
impl(3,7,10,'목표를 읽히게 하는 연출 개선 사양',['scr_controls','obj_title_menu','기존 목재·양피지 UI'],'현재 미구현인 목표 단계 표시를 어떻게 추가할지 구체적으로 작성한다.','“첫 목표를 ‘내 식당에서 첫 음식 판매’로 제시한다. 목재→도구→식당 건설→메뉴 등록→첫 결제의 실제 성공 이벤트를 체크하고, 목표 상태를 저장한다. 낚시·가방·도감에서는 목표 패널을 가린다. 새 보스·엔딩·보상 수치를 임의로 추가하지 않는다.”',[['새 코드','미적용','사용자 요청은 문서 작성·사진 촬영이며 게임 변경은 하지 않음'],['새 그림','생성 안 함','기존 UI 리소스 재사용 제안'],['수정 후 사진','없음','목표 안내가 구현되지 않았으므로 미구현으로 표시']])
add(3,8,10,'16. 받은 것과 고르고 고치기',t(['항목','현재 자료','판단'],[['과거 AI 응답','원문 없음','현재 재현용 요청문과 실제 소스를 분리'],['목표 패널','현재 게임에 없음','완료로 표기하지 않음'],['화면 자산','목재·금속 테두리, 양피지 도감','새 목표도 같은 시각 언어 사용 제안'],['농사 고유성','공통 물주기·단계 성장','작물별 조건 실험이 필요'],['실제 현재 UI','음량·화면 옵션·도감·지도·메뉴판','기능별 실행 사진으로 근거 보완']],[110,183,200]),photo('13_display_settings.jpg','현재 화면 옵션: 인터페이스 크기·화면 모드·시간대·바라보는 방향',245),ref('근거: 실제 옵션 화면 / scr_controls / 사용자 의견'))
verification(3,9,10,'16. 현재 연출과 개선 후 확인 계획',[['현재 옵션·시간대 설정','실행','화면과 설정을 직접 확인'],['주문 상태와 오류 문구','실행','다른 음식 안내, 맞는 음식 E 제공'],['목표 안내 수정','미구현','현재 목표 패널 없음'],['처음 한 플레이어의 목적 이해','후속 시험','수정 후 자기 말로 설명하는지 확인']],('09_wrong_food.jpg','실제 주문 불일치 안내: 보상과 입력 피드백이 드러나는 화면',235))
add(3,10,10,'13. 최종 실행 화면과 목표 대조',photo('11_sale_gold_10780.jpg','최종 진행 확인: 식당에서 판매 후 10,780G',220),t(['목표','현재 게임에서','상태'],[['저장된 생활 공간 소개','test1의 식당·밭·설치물·진행 복원','확인'],['식재료를 판매로 연결','주문→베리 서빙→식사→20G 지급','확인'],['시설을 구분해 사용','도마·조리대·화로·상자·작업대 창','사진·코드 대조'],['명확한 장기 목표','현재 목표 단계·엔딩 없음','개선 필요'],['특별한 농사법','현재 공통 성장 규칙','개선 필요']],[120,290,83]),note('고정 클리어가 없는 샌드박스 게임이다. 최종 장면을 엔딩이라고 부르지 않고 현재판의 실제 반복 플레이 결과로 기록한다.'))
divider(3,11,10,'10차시 부록',['의견의 원문과 전달 경로','완료된 기능·미구현 개선안 구분','원본 코드·저장 보존 및 사진 출처'])
ai_record(3,12,10,[('실제 피드백','사용자 제공 3개 의견','말을 그대로 인용하고 문제를 목표 전달·고유 규칙으로 나누라.'),('사진 개선','test1 실행·촬영 복사본','같은 캠프 화면을 반복하지 말고 실제 시설·행동·결과를 각각 찍어라.')])
issue_record(3,13,10,[['불분명한 목표','의견 1·3','첫 영업 목표와 단계 안내를 구체 사양으로 작성'],['높은 레퍼런스 유사성','의견 2','고유 농사 규칙은 후속 실험으로 구분'],['기존 문서 축약','61쪽으로 원본 항목을 통합했음','130개 원본 대응 페이지와 코드·기능별 사진을 확장'],['사진 반복','캠프·가방 사진 집중','test1의 식당·농장·제작·제련·탐험 등 다른 장면 촬영']])
add(3,14,10,'D-①. 직접 바꾼 숫자 기록',t(['구분','이번 작업'],[['게임 밸런스','변경 없음'],['원본 test1 저장','변경하지 않음. 촬영 전후 해시 비교'],['촬영 복사본','키 입력 유지·장면 위치·창 열기·화면 저장 보조만 추가'],['시간대 사진','낮밤 표현 촬영에 시각을 맞춘 경우 캡션에 명시'],['사진과 원문 소스','원문 코드 부록에는 촬영용 코드 대신 원래 게임 소스만 수록']],[130,363]),note('문서의 수치·소스는 원래 게임 기준이다. 위치를 맞춘 사진을 별도 플레이 성공·자연 발생·완주 결과로 오인하지 않도록 촬영 방식을 구별한다.'))
code_index(3,15,10,'D-②. 연출과 최종 상태 원문',[('scripts/scr_controls/scr_controls.gml','단축키와 현재 비어 있는 안내'),('scripts/scr_camera_zoom/scr_camera_zoom.gml','줌·흔들림 전체'),('scripts/scr_see_through/scr_see_through.gml','가림 처리 전체')])

assert len(ORIG)==130,(len(ORIG),sorted(ORIG))

def add_sources():
 """Full event/files for central systems; other code is complete named functions."""
 units=[]
 def full(sess,path,title):units.append((sess,path,title,b.source(path),1,'파일 전체'))
 def selected(sess,path,names,title):
  chunks=[];starts=[]
  for name in names:
   txt,ln=b.extract_function(path,name);chunks.append(txt);starts.append(f'{name}:L{ln}')
  units.append((sess,path,title,'\n\n'.join(chunks),1,'완전한 함수 선택: '+', '.join(starts)))
 full(4,'objects/obj_main_chr_girl/Create_0.gml','주인공 Create 이벤트')
 full(4,'objects/obj_main_chr_girl/Step_0.gml','주인공 Step 이벤트')
 full(5,'objects/obj_title_menu/Step_1.gml','메뉴 Begin Step 이벤트')
 path='objects/obj_title_menu/Create_0.gml';s=b.source(path);aa=s.index('write_progress = function');zz=s.index('\nreturn_to_title',aa)
 units.append((5,path,'진행 저장 함수 전체',s[aa:zz].strip(),s[:aa].count('\n')+1,'write_progress 함수 전체'))
 selected(5,'scripts/scr_inventory/scr_inventory.gml',['inventory_initialize','inventory_make_slot','inventory_move','inventory_stack_add','inventory_snapshot','inventory_restore'],'가방 상태·이동·저장 함수')
 full(6,'scripts/scr_camera_zoom/scr_camera_zoom.gml','카메라 확대와 흔들림')
 full(6,'scripts/scr_ground_shadow/scr_ground_shadow.gml','지면 그림자')
 selected(6,'scripts/scr_ui_anim/scr_ui_anim.gml',['sfx_play'],'효과음 공통 재생')
 selected(6,'scripts/scr_wild_time/scr_wild_time.gml',['wild_time_of_day','wild_time_phase','wild_time_text'],'시간대 계산')
 full(7,'scripts/scr_wild_farm/scr_wild_farm.gml','야생 경작·성장·수확')
 full(7,'scripts/scr_wild_fishing/scr_wild_fishing.gml','야생 낚시 상태와 화면')
 full(7,'scripts/scr_restaurant_service/scr_restaurant_service.gml','식당 영업·손님·서빙·결제')
 selected(7,'scripts/scr_inventory/scr_inventory.gml',[
 'cutting_board_state','cutting_board_result','cutting_board_accepts','cutting_board_set_slot','cutting_board_spans','cutting_board_finish','cutting_board_step','cutting_board_split_piece','cutting_board_cut','cutting_board_handle_input',
 'cooking_table_containers','cooking_table_recipes','cooking_table_match','cooking_table_result_id','cooking_table_cook','cooking_table_accept','cooking_table_handle_input','recipe_book_apply'],
 '도마 자르기·조리대 조합·레시피 적용')
 full(8,'scripts/scr_wild_world/scr_wild_world.gml','세계 생성·캐시·복원')
 full(8,'scripts/scr_wild_biomes/scr_wild_biomes.gml','바이옴과 실제 자원 밀도')
 full(8,'scripts/scr_furnace/scr_furnace.gml','화로 제련과 전용 창')
 selected(8,'scripts/scr_building/scr_building.gml',['building_blueprints','building_snapshot','building_restore','building_construct','placeable_save_record','placeable_at_cell','placeable_place','placeable_hit'],'건설·설치·저장 함수')
 selected(8,'scripts/scr_restaurant/scr_restaurant.gml',['restaurant_try_door','restaurant_enter','restaurant_exit','restaurant_save_position','restaurant_inside_camera'],'식당 출입·저장 위치')
 full(9,'scripts/scr_monsters/scr_monsters.gml','슬라임·스폰·피해·부활')
 selected(9,'scripts/scr_ui_anim/scr_ui_anim.gml',['player_stats_defaults','player_stats_hunger_rules','player_stats_tick','player_stats_food','player_stats_xp_needed','player_stats_add_xp'],'플레이어 생존·음식·성장 수치')
 full(10,'scripts/scr_controls/scr_controls.gml','조작 안내와 단축키')
 full(10,'scripts/scr_see_through/scr_see_through.gml','가림 투시 효과')
 for sess,path,title,txt,start,scope in units:
  source_lines=txt.splitlines();chunks=[];current=[];wrapped=0;line_from=start
  for line_index,line in enumerate(source_lines):
   count=max(1,len(b.wrapped_code(line)))
   if current and wrapped+count>45:
    chunks.append(('\n'.join(current),line_from));current=[];wrapped=0;line_from=start+line_index
   current.append(line);wrapped+=count
  if current:chunks.append(('\n'.join(current),line_from))
  doc_ids=[]
  for k,(text,ln) in enumerate(chunks):
   title2=f'D-{sess}. {title} ({k+1}/{len(chunks)})'
   q=P(title2,sess,note('현재 게임 소스 원문 · '+('파일 전체를 연속 수록' if scope=='파일 전체' else '선택한 함수는 본문을 생략하지 않고 수록')),
       ref(path+f' · '+(f'L{ln}부터' if scope=='파일 전체' or '함수 전체' in scope else '선택 함수 연결 중간')),
       ('rawcode',text,ln),ref('원본 기준: HEAD da3c980. 긴 줄은 문서 폭 안에서만 줄바꿈. 촬영용 복사본의 보조 코드는 포함하지 않음.'))
   q['code_source']={'path':path,'scope':scope,'line':ln,'part':k+1,'parts':len(chunks)};doc_ids.append(q)
  CODE_CATALOG.append({'session':sess,'path':path,'title':title,'scope':scope,'lines':len(source_lines),'pages':doc_ids})

def add_photo_records():
 import base64
 for f in CAP.glob('*.b64'):
  f.with_suffix('.jpg').write_bytes(base64.b64decode(f.read_text().strip()))
 records=[
 (5,'저장 파일과 복원',('01_load_test1.jpg','Load 목록에서 사용자가 지정한 test1을 선택했다.'),('03_respawn_outside_restaurant.jpg','test1에서 복원된 식당 외부와 사용자가 배치한 설치물.'),'저장 파일을 읽어 생활 공간과 아이템을 복원한다. 체력이 0인 저장 상태여서 로드 직후에는 쓰러짐과 부활 과정도 발생했다.','원본 저장 파일은 별도 백업하고 읽기 전후 SHA-256을 대조한다. 촬영용 복사본은 저장 쓰기를 막았다.'),
 (7,'식당 안의 생활 공간',('05_restaurant_inside.jpg','실제 입장 후 확인한 식당 내부.'),('14_restaurant_full_layout.jpg','도마·조리대·화로·식탁·의자가 배치된 내부 전체.'),'야생에서 건설한 식당에 입장하면 실내 공간으로 이동한다. 시설들은 각각 전용 상호작용 창을 가진다.','내부 전경은 조리와 영업이 같은 생활 공간에서 이어지는 구성을 보여준다.'),
 (7,'메뉴 등록과 영업 시작',('06_menu_board.jpg','메뉴판에서 식재료와 메뉴를 확인.'),('07_service_open.jpg','실제 영업 시작 후 식당 화면.'),'M으로 메뉴판을 열고 판매할 메뉴를 정한 뒤 영업을 시작했다. test1에는 사과·하트비트·그림자베리가 등록되어 있었다.','메뉴 등록과 실제 손님 주문을 연결해 확인했다. 메뉴 이름만 등록되어 있다고 모든 가공 레시피가 구현된 것은 아니다.'),
 (7,'주문에 맞는 음식 서빙',('08_customer_order.jpg','손님의 주문 아이콘을 확인한 장면.'),('09_wrong_food.jpg','맞지 않는 음식을 선택했을 때 나타난 경고.'),'요구한 음식과 손에 든 아이템이 일치해야 서빙할 수 있다. 사과를 선택한 상태에서는 그림자베리 주문을 처리하지 못했다.','오류 입력도 함께 기록했다. 정답 음식만 보여주는 사진보다 주문 검사 규칙을 설명하기 쉽다.'),
 (7,'서빙과 판매 결과',('10_food_on_table.jpg','그림자베리를 서빙하여 식탁에 음식이 놓였다.'),('11_sale_gold_10780.jpg','식사 종료 후 보유 금액 10,780G 확인.'),'베리 수량이 31개에서 30개로 줄고, 식사 후 금액은 10,760G에서 10,780G로 증가했다. 실제 판매 1회로 20G가 지급된 사례다.','코드의 베리 판매가 20G와 실행 결과가 일치한다. 이 1회의 결과를 전체 경제 밸런스 검증으로 확대하지 않는다.'),
 (7,'도마와 재료 가공',('workbook_board_empty.png','도마 전용 창과 가방. 촬영을 위해 시설 앞에 위치를 배치했다.'),('15_board_with_heartbeet.jpg','실제로 하트비트를 도마에 놓은 상태.'),'가방에서 재료를 도마 슬롯에 옮겨 가공한다. 현재 절단 처리는 우클릭 드래그 입력을 세 번 누적하는 방식이다.','첫 사진은 빈 슬롯 구조, 두 번째는 실제 재료 배치 상태를 비교한다. 가공 완료를 보이지 않은 사진으로 완료했다고 주장하지 않는다.'),
 (7,'조리 레시피와 완성품',('16_fruit_salad_recipe.jpg','레시피를 선택하여 사과·베리·그릇이 조리대에 놓였다.'),('17_fruit_salad_cooked.jpg','실제로 과일 샐러드를 조리한 뒤의 창.'),'조리 전후 그릇 8→7, 사과 4→3, 베리 31→30을 확인했다. 가방이 가득 차 완성 음식은 바닥에 떨어지는 처리까지 확인했다.','현재 조리대 UI에서 조합하는 샐러드 두 종류와 다른 레시피 등록 데이터를 구분해 설명한다.'),
 (8,'시설별 전용 창',('workbook_cooking_table.png','조리대 전용 창. 촬영용 위치 배치.'),('workbook_furnace_empty.png','화로의 원석 투입·결과 슬롯. 촬영용 위치 배치.'),'조리대는 여러 재료를 조합하고, 화로는 원석을 주괴로 바꾸는 시설이다. 두 창은 같은 목재 테두리를 쓰면서 슬롯 구성을 달리한다.','사진은 빈 화로의 UI 확인이다. 이번 촬영에서 제련 완료를 직접 확인했다는 뜻은 아니며 5초 제련 규칙은 소스에서 확인했다.'),
 (8,'상자와 제작대',('workbook_chest_contents.png','test1 상자 안의 묘목·젤리·물고기. 촬영용 위치 배치.'),('workbook_workbench.png','도구·가구·그릇·화로를 고르는 작업대. 촬영용 위치 배치.'),'상자는 플레이어 가방과 별도 칸을 가진 보관 공간이다. 작업대는 제작 가능한 결과 아이콘을 보여주는 선택형 창이다.','동일한 외부 전경 대신 실제 시설 창을 각각 촬영해 저장·제작의 차이를 드러냈다.'),
 (7,'저장된 밭과 아침 풍경',('workbook_mature_farm.png','test1의 성장한 하트비트 밭. 촬영용 위치 배치.'),('workbook_farm_watering.png','같은 농장을 아침 시간대로 촬영하고 물뿌리개를 선택.'),'사용자가 키운 하트비트와 밭 배치를 확인했다. 성장은 세 단계, 단계당 게임 시간 120분이며 물 상태를 함께 검사한다.','시간과 위치는 촬영 복사본에서 조정했다. 사진은 수확·파종·성장 완료까지의 장기 관찰 결과가 아니며 성장 수치는 현재 코드 근거다.'),
 (7,'연못과 낚시 동작',('workbook_pond_fishing.png','식당 근처 물가에서 낚싯대를 선택. 촬영용 위치 배치.'),('workbook_manual_1073207.png','물 칸을 우클릭한 뒤 실제 낚시 진행 화면.'),'연못에서 물 칸을 선택해 낚시를 실행했다. 소스에는 입질 대기, 타이밍 판정, 이후 힘겨루기 상태가 나뉘어 있다.','이번 기록은 낚시 시작과 진행 화면 확인이다. 물고기 획득 성공이나 희귀도 확률의 반복 검증은 하지 않았다.'),
 (8,'구리와 철 광석',('workbook_copper_ore.png','구리 광맥의 색과 주변 나무·작물. 촬영용 위치 배치.'),('workbook_iron_ore.png','철 광맥과 주변 지형. 촬영용 위치 배치.'),'구리와 철은 서로 다른 스프라이트·내구도·드롭 규칙을 가진다. 화면에서는 광맥의 표면 색으로 자원 종류를 구분한다.','원석 채굴 완료 사진이 아니라 자원 오브젝트의 실제 배치 사진이다. 내구도·드롭 수치는 wild_world 등의 소스와 대조했다.'),
 (6,'숲의 자원과 채집 식물',('workbook_forest_tree.png','도끼를 들고 나무 앞에 선 장면. 촬영용 위치 배치.'),('workbook_berry_bush.png','베리 덤불과 슬라임이 함께 보이는 야생. 촬영용 위치 배치.'),'야생 공간에서 나무·열매·광석을 얻어 생활 시설과 음식에 사용한다. 같은 필드에 생존 위협인 몬스터도 존재한다.','사진에서는 자원 종류와 시각 구분을 설명하고, 자원 수확량은 별도의 코드 설명으로 추적한다.'),
 (6,'야간 조명과 실내 전경',('workbook_night_torches.png','밤 21:30으로 설정한 횃불 배치. 촬영용 시간·위치 조정.'),('workbook_inside_overview.png','조리 후 실내 전경. 북쪽 바닥의 음식도 관찰된다.'),'밤에는 어두운 야생 위에 광원 주변이 드러난다. 실내는 작업대와 가구를 중심으로 공간을 읽을 수 있다.','낮의 들판 사진을 반복하는 대신 시간·공간·기능이 다른 화면을 골랐다.'),
 (10,'설정 창의 정보 구조',('12_audio_settings.jpg','음량 설정 창의 실제 실행 화면.'),('13_display_settings.jpg','화면·인터페이스 설정 창의 실제 실행 화면.'),'음향과 화면 옵션은 각 항목의 현재 값을 보여주고 조절하는 UI다. 게임 중 Pause 화면에서 접근할 수 있다.','설정 항목을 사진으로 확인했으며 모든 장치·해상도·오디오 출력 조합을 시험한 것은 아니다.'),
 ]
 for sess,title,a,z,meaning,limit in records:
  P('실행 사진 기록 · '+title,sess,photo(a[0],a[1],190),photo(z[0],z[1],190),h('확인한 동작·구성'),p(meaning),note(limit))
 # Original character-design fields also retain actual source sprite images.
 for key,name in [((0,26),'spr_main_chracter_sheet.png')]:
  q=ORIG.get(key)
  if q and (b.TMP/name).exists():q['blocks'].append(art(name,'현재 프로젝트의 캐릭터 원본 프레임 시트',110))
 # Keep at most two appearances of any one captured screen.
 for key,name,caption in [((1,12),'workbook_menu_registered.png','식당 내부에서 확인한 등록 메뉴와 가방. 촬영용 위치 배치.'),((3,10),'workbook_outside_restaurant.png','test1의 실제 식당·밭·작업 공간. 촬영용 위치 배치.')]:
  q=ORIG[key]
  q['blocks']=[photo(name,caption,x[3]) if x[0]=='im' else x for x in q['blocks']]

def build_final():
 add_photo_records()
 add_sources()
 mainpages=list(b.pages)
 ordered=[x for x in mainpages if x['session']==0]
 for sess in range(1,11):ordered.extend(x for x in mainpages if x['session']==sess)
 b.pages[:]=ordered
 tocpage=ORIG[(0,4)]
 for block in tocpage['blocks']:
  if block[0]=='t':
   for sess,row in enumerate(block[2],1):
    ids=[i+1 for i,q in enumerate(b.pages) if q['session']==sess];row[2]=f'{min(ids)}~{max(ids)}쪽'
 total=len(b.pages);raw=TMP/'expanded_raw.pdf';c=canvas.Canvas(str(raw),pagesize=(b.W,b.H),pageCompression=1)
 c.setTitle('최종결과 워크북 | Table of Adventure | 전체 확장판');c.setAuthor('10조(봉사동 보이즈) · 박형민 · 이주영')
 for i,page in enumerate(b.pages):b.render_page(c,i,page,total)
 c.save();d=fitz.open(raw);toc=[]
 for sess in range(1,11):
  ids=[i for i,q in enumerate(b.pages) if q['session']==sess];toc.append([1,f'{sess}차시',ids[0]+1])
  for i in ids:
   if not b.pages[i].get('code_source') or b.pages[i]['code_source']['part']==1:toc.append([2,b.pages[i]['title'],i+1])
 d.set_toc(toc);out=ROOT/'output/pdf/최종결과 워크북.pdf';d.save(out,garbage=4,deflate=True);d.close()
 final=fitz.open(out)
 for sess in [8,9,10]:
  inds=[i for i,q in enumerate(b.pages) if q['session']==sess];sub=fitz.open()
  for i in inds:sub.insert_pdf(final,from_page=i,to_page=i)
  for j,pg in enumerate(sub):
   pg.draw_rect(fitz.Rect(b.W/2-50,b.H-34,b.W/2+50,b.H-13),color=None,fill=(1,1,1))
   pg.insert_textbox(fitz.Rect(b.W/2-50,b.H-31,b.W/2+50,b.H-13),f'{j+1} / {len(sub)}',fontsize=7,align=1,color=(.41,.41,.47))
  sub.save(ROOT/f'output/pdf/{sess}차시_작성완료_워크북.pdf',garbage=4,deflate=True)
 index=[]
 for i,(pg,q) in enumerate(zip(final,b.pages)):
  index.append({'page':i+1,'session':q['session'],'title':q['title'],'original':q.get('original'),'code':q.get('code_source')})
  pg.get_pixmap(matrix=fitz.Matrix(1.1,1.1)).save(TMP/f'expanded_{i+1:03}.png')
 for a in range(0,total,16):
  sheet=Image.new('RGB',(4*300,4*445),'#e8e7ed');dr=ImageDraw.Draw(sheet)
  for k in range(16):
   if a+k>=total:break
   im=Image.open(TMP/f'expanded_{a+k+1:03}.png');im.thumbnail((288,412));xx=(k%4)*300+6;yy=(k//4)*445+5;sheet.paste(im,(xx,yy));dr.text((xx+4,yy+417),str(a+k+1),fill='black')
  sheet.save(TMP/f'expanded_contact_{a//16+1:02}.jpg')
 (HERE/'확장판_페이지목록.json').write_text(json.dumps(index,ensure_ascii=False,indent=2),encoding='utf-8')
 print('FINAL PAGES',total,'ORIGINAL MAPPED',len(ORIG),'CODE UNITS',len(CODE_CATALOG))
if __name__=='__main__':build_final()
