"""Authored explanations, restricted examples to the printed workbook code."""
GROUPS={
'obj_main_chr_girl/Create_0':('주인공 생성과 메서드 등록','주인공 인스턴스가 생성될 때 한 번 실행한다. 방향별 프레임·타이머·카메라·가방 상태를 준비한다. function을 변수에 대입하는 줄은 그 순간 행동을 실행하는 것이 아니라 나중에 호출할 메서드를 만든다.','프레임 배열은 방향 번호를 시작 프레임에 대응시킨다. 이동 속도와 애니메이션은 목표 FPS를 기준으로 준비하고, 실제 Step에서는 delta_time도 사용한다. camera_follow_update는 주인공 인스턴스에 바인딩되어 카메라 콜백으로 넘겨진다.'),
'obj_main_chr_girl/Step_0':('주인공 입력과 행동의 우선순위','주인공의 매 Step에서 호출된다. 쓰러짐·일시정지·낚시처럼 이동을 막는 상태를 먼저 처리하고 가방, 시설, 핫바, 이동, 충돌과 애니메이션을 갱신한다.','exit가 있는 앞쪽 분기는 그 프레임의 나머지 주인공 처리를 막는다. 서빙을 시설 조작보다 먼저 처리하므로 같은 E 입력이 여러 행동으로 전달되는 것을 제어한다. 대각선 벡터는 길이를 나누어 속도를 맞추고, 충돌하면 축별로 이동 가능성을 다시 검사한다.'),
'obj_title_menu/Step_1':('메뉴의 Begin Step','obj_title_menu의 Begin Step 이벤트이다. Step_1의 숫자 1은 두 번째 Step이라는 뜻이 아니라 Begin Step 하위 이벤트 번호다. 메뉴 상태·Esc 처리·설정·불러오기·저장 이름 입력 등을 먼저 갱신한다.','Begin Step은 일반 Step보다 앞서 실행된다. 다른 인스턴스의 동일 이벤트 사이 순서는 보장된다고 가정하지 않는다. ui_escape_close_window 등으로 창이 입력을 소비한 뒤 gameplay_input_blocked를 갱신하여 게임 입력과 메뉴 입력의 충돌을 줄인다.'),
'obj_title_menu/Create_0':('저장 메서드 write_progress','obj_title_menu의 Create에서 정의한 저장 메서드만 수록되어 있다. Create 전체가 아니다. 실제 저장 동작은 이후 write_progress가 호출될 때 실행한다.','이전 저장의 반대 슬롯에 기록하고 revision을 증가시킨다. 파일을 쓴 다음 다시 읽어 revision·name·gold를 비교한다. 이 검사는 중요 필드의 읽기 검증이며 저장 전체에 대한 암호학적 무결성 검사는 아니다. 식당 안에서는 바깥 복귀 위치를 저장한다.'),
'scr_inventory':('가방과 조리 UI','스크립트 리소스다. 오브젝트 이벤트 자체가 아니며 호출한 주인공·메뉴 등의 실행 문맥에서 사용한다. 보고서에는 선택한 가방·도마·조리대·레시피 적용 함수만 들어 있다.','슬롯은 item_id·amount·water 등의 필드를 가진 struct다. 도마는 조각을 나누고 자른 횟수를 누적한다. 조리대는 레시피와 현재 그릇·재료를 비교한 후 재료를 소비한다. 등록만 되어 있는 다른 요리 데이터와 이 조리대에서 실제 가능한 조합을 혼동하면 안 된다.'),
'scr_camera_zoom':('카메라 확대와 피격 흔들림','주인공 Create의 초기 적용, Step의 창 크기 감시·휠 입력, 카메라 콜백의 흔들림 계산에서 사용한다.','카메라의 방 좌표 영역, 뷰포트의 창 픽셀, application_surface의 렌더링 해상도, GUI 크기를 구별한다. 확대는 그림을 개별 확대하는 대신 보이는 방 영역을 줄이는 방식이다. 흔들림은 남은 시간에 비례해 진폭을 줄인다.'),
'scr_ground_shadow':('바닥 그림자','Draw 경로에서 호출하는 타원 그림자 함수다. 물리 충돌이나 실제 광원 계산이 아니다.','현재 그리기 색·알파를 저장하고 그림자를 그린 다음 복구한다. 그리기 상태를 복구하지 않으면 다음 오브젝트까지 검거나 반투명하게 그려질 수 있다.'),
'scr_ui_anim':('효과음과 플레이어 상태 함수','보고서에는 sfx_play와 상태·허기·음식·경험치의 선택 함수가 수록되어 있다. 파일 이름이 UI라고 해서 상태 계산까지 화면 그리기 함수인 것은 아니다.','효과음은 리소스·오디오 그룹을 확인한 뒤 재생한다. 허기·회복은 실제 초를 누적하며, 상태 struct의 필드 갱신이 HUD와 게임 규칙에 함께 반영된다. 경험치는 필요량을 빼면서 레벨을 올려 한 번에 여러 레벨이 오르는 경우도 처리한다.'),
'scr_wild_time':('게임 시각 변환','저장된 게임 분을 하루 시각·시간대·표시 문자열로 변환하는 선택 함수다.','하루는 1,440게임 분이다. mod로 하루 범위를 순환하고 시·분으로 나누어 표시한다. 게임 시간과 실제 경과 초는 같은 단위가 아니며 이 함수들은 시간을 직접 흐르게 하는 루프가 아니다.'),
'scr_wild_farm':('야생 농사 상태와 타일','야생 컨트롤러·작물·저장 경로에서 호출한다. 칸 좌표를 문자열 키로 삼아 경작지와 작물을 관리한다.','물 상태와 게임 시간 차이를 바탕으로 성장을 누적한다. 타일 표현과 작물 인스턴스는 저장용 데이터와 구별한다. stage_minutes=120과 마지막 프레임 번호를 곱해 완성 시간을 계산한다. 씨앗 소비·수확·씨앗 반환·물뿌리개 물의 양은 각각 별도 분기다.'),
'scr_wild_fishing':('낚시 상태 기계','wfish_ 접두사는 이 프로젝트의 야생 낚시 함수를 묶는 이름 규칙이다. 컨트롤러 Step에서 진행하고 주인공 Step에서 이동을 막으며 Draw와 Draw GUI에서 표시한다.','idle→cast→wait→bite→reel→catch 상태가 입력·시간·성공 조건으로 전환된다. tier_weights는 등급별 선택 가중치이며 티어 숫자가 작을수록 귀하다. 장력과 감은 양은 서로 다른 값이다. 입질 누르기와 힘겨루기 누르고 있기도 별도 입력이다.'),
'scr_restaurant_service':('식당 주문·서빙·결제','식당 서비스 상태·손님 이동·메뉴판 UI·월드 및 GUI 그리기를 한 스크립트에서 제공한다.','손님은 빈 의자를 확보하고 경로를 따라 입장해 주문한다. 맞는 음식만 1개 소비하고 식사 상태로 바꾼다. 식사 시간 뒤 결제하고 퇴장한다. 주문 말풍선은 월드 위치를 카메라와 GUI 배율에 맞춰 변환해 배치한다. 메뉴 등록은 재료 보유 수량과 다른 개념이다.'),
'scr_wild_world':('월드 생성과 저장 복원','컨트롤러·메뉴 로딩 경로에서 사용하는 전역 월드 상태다.','시드·논리 지형·타일 캐시·설치물·농사 변경 사항을 분리한다. 한 프레임에 전체 맵을 만들지 않고 build_step의 단계와 행 단위 예산으로 나눠 처리한다. 저장된 캐시가 유효하면 재생성 대신 복원 경로를 선택한다. family_map은 1차원 배열에 row*columns+col로 접근한다.'),
'scr_wild_biomes':('바이옴 정의와 시작 숲','월드 생성 시 지역 종류·분포·자원 밀도를 정의하고 시작 숲의 지형을 준비한다.','설정 struct에 있는 density와 boost는 확률·배율이다. 노이즈의 연속적인 값으로 지형 경계를 만든다. 설정된 바깥 고리 값만으로 추가 바이옴이 플레이 가능하다고 해석하지 않는다.'),
'scr_furnace':('화로 상태·제련·입출력 창','설치 기록에 제련 데이터를 보존하고 주인공 Step에서 설치된 화로들을 갱신한다. Draw GUI 경로에서 전용 창을 그린다.','원석 1개를 5초 뒤 주괴 1개로 바꾼다. 결과 종류가 다르거나 수량 상한에 도달하면 완료 처리를 보류한다. 가방과 화로 사이 이동은 중복 생성·소실을 막도록 수량을 계산한다. 창을 닫는 것과 제련 중단은 같은 동작이 아니다.'),
'scr_building':('건설과 설치물 저장','선택 수록된 설계도·건설·설치·철거·저장 함수다.','건축 구역과 실제 인스턴스·저장 기록을 구분한다. 재료가 충분한지 확인하고 차감한 뒤 건물 상태를 만든다. 설치물의 크기와 해당 칸 점유를 검사하며, 철거 시 내용물과 자원을 드롭하는 경계를 다룬다.'),
'scr_restaurant':('식당 실내·실외 전환','주인공 상호작용에서 출입을 시도하고 저장 메서드에서 바깥 복귀 위치를 조회한다.','입장 시 야생의 위치·식당 UID를 보존하고 실내 방으로 이동한다. 퇴장 제한을 확인한 뒤 바깥 복귀 정보를 사용한다. room_goto를 호출했다고 현재 줄 다음의 모든 코드가 자동으로 중단된다고 가정하지 않는다.'),
'scr_monsters':('몬스터 전투·스폰·쓰러짐','몬스터 Step/전투 입력과 야생 스폰, 주인공의 피격·쓰러짐 경로에서 사용한다.','몬스터 발 좌표·이동 충돌·타격 거리와 플레이어 상태를 연결한다. 스폰 수 상한과 화면 밖 생성 조건을 별도로 검사한다. 사망 시 핫바와 나머지 가방의 처리가 다르며, 카운트 종료 후 캠프로 돌아와 최대 상태의 일부를 회복한다.'),
'scr_controls':('조작 안내와 단축키','튜토리얼 상태 기록 함수와 화면 왼쪽 단축키 그리기를 제공한다.','controls_draw는 안내 문구를 빈 문자열로 두고 종료하는 현재 경로가 있다. 아래에 안내용 코드가 남아 있다고 화면에 실제 안내가 나온다고 해석하면 안 된다. 단축키 아이콘은 GUI 크기·가방·HUD 상태에 따라 배치한다.'),
'scr_see_through':('가림 판정과 셰이더 연결','야생 컨트롤러 Step에서 가림 정도를 계산하고 자원·건물 등의 Draw에서 셰이더를 켜고 끈다.','몸의 5×6 표본점 중 70% 이상 가려지면 구멍을 켠다. 판정과 strength 갱신은 CPU의 GML, 실제 픽셀 처리는 GPU 셰이더다. 보고서에는 uniform을 보내는 GML까지만 있으며 .vsh/.fsh 원문은 없다. 따라서 GLSL 본문을 이 해설에 추가하지 않는다.'),
}

SPECIAL={}
def entries(s):
 for ln in s.strip().splitlines():
  k,v=ln.split('|',1);SPECIAL[k]=v
entries('''start_attack|공격 자세 유지 시간을 채우고 현재 방향의 공격 프레임을 선택한다
idle_frame|방향별 대기 시작 프레임에 현재 애니메이션 위상을 더한다
walk_frame|방향별 걷기 시작 프레임에 현재 애니메이션 위상을 더한다
camera_follow_update|주인공 중심 카메라 위치를 방 경계 안에 제한하고 실내 보정·피격 흔들림을 더한다
write_progress|상태를 직렬화해 반대 저장 슬롯에 쓰고 다시 읽어 핵심 값을 검증한다
inventory_initialize|아이템 등록과 가방 전역 상태를 준비한다. 기존 상태가 있으면 무조건 덮어쓰지 않는 조건도 확인한다
inventory_make_slot|아이템 ID·수량·물 상태를 담는 슬롯 struct를 만든다
inventory_move|출발·도착 가방 칸의 아이템을 합치거나 교환한다
inventory_stack_add|같은 아이템 스택에 더하고 칸 상한 때문에 남는 수량을 계산한다
inventory_snapshot|실행 중 슬롯을 저장 가능한 배열과 필드로 복사한다
inventory_restore|저장된 슬롯을 검증하고 현재 아이템 ID·수량 규칙에 맞춰 복원한다
screen_shake_start|지속 시간과 최대 진폭을 기록하여 피격 화면 흔들림을 시작한다
screen_shake_offset|남은 시간을 줄이고 감쇠된 진폭 안에서 임의의 정수 카메라 오프셋을 반환한다
camera_zoom_base_factor|창 높이와 기본 카메라 높이 비율에서 기본 정수 확대 배율을 계산한다
camera_zoom_apply|저장된 확대 단계에 맞춰 서피스·뷰포트·카메라 크기를 맞춘다
camera_zoom_watch|창·서피스·뷰포트 크기가 어긋났는지 감시하고 확대 설정을 재적용한다
camera_zoom_step|입력 방향을 확대 단계에 반영하되 허용 범위 안으로 제한한다
camera_zoom_restore|필드 외 방에서 게임 서피스 크기를 원래 값으로 돌린다
sfx_play|사운드 존재와 그룹 로드 여부를 확인하고 지정한 우선순위·볼륨으로 재생한다
wild_time_of_day|전체 게임 분을 하루 안의 분으로 순환시킨다
wild_time_phase|하루 시각으로 낮·밤 등 연출 단계의 값을 계산한다
wild_time_text|게임 분을 화면용 시:분 문자열로 변환한다
draw_ground_shadow|알파·색을 잠시 바꾸어 발밑 타원 그림자를 그린 뒤 상태를 복구한다
draw_resource_shadow|자원 종류와 그림 크기에 맞는 바닥 그림자 배치를 계산한다
wild_farm_key|칸 열·행을 저장용 문자열 키로 바꾼다
wild_farm_mask|인접 경작지 연결을 비트 마스크로 계산한다
wild_farm_advance|흐른 게임 분과 물 상태에 따라 작물 성장을 누적한다
wild_farm_act|선택한 도구·씨앗·작물 상태에 따라 농사 행동을 분기한다
wild_farm_use_hoe|괭이로 경작 가능성을 확인하고 경작지 상태와 타일을 갱신한다
wild_farm_use_can|물가에서는 물을 채우고 밭에서는 물을 소비해 젖은 상태를 만든다
wild_farm_plant|심을 수 있는 밭과 씨앗 수량을 확인해 씨앗을 소비하고 작물을 등록한다
wild_farm_harvest|다 자란 작물을 제거하고 수확물 및 확률에 따른 씨앗을 지급한다
wild_crop_total_minutes|단계당 시간에 마지막 성장 단계 번호를 곱해 완성 시간을 계산한다
wild_crop_stage|성장 누적 시간을 스프라이트 단계 번호로 바꾸되 마지막 단계로 제한한다
wild_crop_ready|성장 시간이 완성 기준에 도달했는지 반환한다
wfish_catalog|물고기 아이템 ID·표시 이름·티어의 정적 목록을 제공한다
wfish_rod_profile|낚싯대의 티어 가중치와 입질 대기 시간 범위를 제공한다
wfish_fight_profile|물고기 티어별 챔질 시간·장력 변동·감기·이탈 규칙을 제공한다
wfish_pick|가중치로 티어와 물고기를 선택하고 쓰레기 분기를 처리한다
wfish_update|현재 낚시 상태에 따라 타이머·입력·장력·감은 양을 갱신한다
wfish_cast_step|유효한 물 칸 우클릭을 받아 투척 상태로 전환한다
wfish_zoom_update|힘겨루기에 맞춘 확대 상태를 적용하거나 복구한다
wfish_grant|성공한 물고기를 가방 또는 바닥 드롭으로 지급한다
wfish_hold|마우스나 스페이스를 현재 누르고 있는지 검사한다
wfish_click_pressed|챔질용 입력이 이번 프레임에 새로 눌렸는지 검사한다
wfish_blocks_hero|현재 낚시 단계에서 주인공 이동을 막아야 하는지 반환한다
wfish_aim|커서가 사거리 안의 유효한 물 칸을 가리키는지 계산한다
restaurant_menu_catalog|판매 메뉴의 ID·아이템·가격 등 정적 목록을 제공한다
restaurant_service_step|영업 중 손님 생성·갱신·서비스 시간을 진행한다
restaurant_customer_spawn|빈 의자를 확보하고 새 손님과 입장 경로를 만든다
restaurant_customer_step|손님의 입장·착석·주문·식사·퇴장 상태를 갱신한다
restaurant_customer_serve|주문과 든 아이템이 맞는지 확인해 1개 소비하고 식사 상태로 전환한다
restaurant_customer_pay|식사한 메뉴 가격을 골드에 더하고 결제 피드백을 준비한다
restaurant_customer_pick_order|등록 메뉴에서 손님의 주문을 선택한다
restaurant_service_hero_step|주인공 근처 서빙 대상과 E 입력을 처리한다
restaurant_service_toggle_open|영업 가능 조건을 확인하고 열기·마감을 전환한다
restaurant_path_points|가구의 점유 칸을 반영한 격자에서 경로를 구해 이동 점 배열로 바꾼다
restaurant_menu_register|허용된 메뉴를 현재 식당 메뉴 목록에 등록한다
restaurant_chair_table|의자에 연결할 가까운 식탁을 찾는다
cutting_board_cut|드래그 절단선을 처리하고 자르기 횟수 및 재료 조각을 갱신한다
cutting_board_split_piece|절단선과 조각의 위치 관계를 이용해 조각을 나눈다
cutting_board_finish|필요한 절단 횟수에 도달한 재료를 결과 아이템으로 바꾼다
cutting_board_spans|재료 그림에서 불투명한 픽셀 범위를 읽어 자를 영역을 구한다
cutting_board_result|투입 재료에 대응하는 손질 결과 아이템 ID를 찾는다
cooking_table_match|현재 그릇·재료 구성이 등록된 레시피와 맞는지 검사한다
cooking_table_cook|가능한 레시피를 찾아 그릇·재료를 소비하고 완성품을 만든다
cooking_table_recipes|현재 조리대에서 사용하는 샐러드 두 조합을 제공한다
recipe_book_apply|선택 레시피에 필요한 그릇·재료를 가방에서 작업 시설 슬롯으로 옮긴다
wild_world_build_step|로딩 단계에 따라 생성·복원 작업을 행 단위 예산 안에서 나누어 진행한다
wild_world_begin|새 생성 또는 저장 복원을 위한 월드와 로딩 작업 상태를 준비한다
wild_world_plan_layout|중심·지역 고리와 노이즈를 준비해 맵 생성의 바탕을 정한다
wild_world_snapshot|시드·지형 캐시·변경 칸·농사·자원 등 저장용 월드 상태를 구성한다
wild_world_restore|저장 데이터의 유효성을 확인하고 월드 복원 작업을 시작한다
wild_noise_sample|주변 격자 노이즈 값을 보간해 연속적인 지형 값을 구한다
wild_ring_noise_sample|중심에서 바라본 각도에 따른 고리 경계의 흔들림을 구한다
wild_tile_cache_code|타일 표현을 저장용 코드 값으로 변환한다
wild_biomes_initialize|지역 정의와 시작 숲 등 바이옴 목록을 초기화한다
wild_prepare_start_forest|시작 숲 지형 생성에 필요한 노이즈와 지역 자료를 준비한다
wild_paint_start_forest|현재 칸의 노이즈·거리 등을 바탕으로 숲의 지형 종류를 선택한다
furnace_tick|유효 원석·결과 칸·5초 진행을 확인하고 원석 1개를 주괴 1개로 바꾼다
furnace_tick_all|현재 저장된 설치 화로를 순회하여 각 화로 제련 시간을 갱신한다
furnace_sanitize|저장된 화로 입력·출력·진행 값이 유효한 범위인지 정리한다
furnace_deposit|가방에서 옮길 원석의 종류·빈 공간·수량을 계산해 화로 입력에 더한다
furnace_take|화로의 입력 또는 결과물을 가방·커서로 회수한다
furnace_spill|화로 철거 등의 상황에서 남은 입력·출력을 바닥 아이템으로 내놓는다
building_blueprints|식당 등 건축 설계도의 크기·필요 재료·결과 정보를 제공한다
building_construct|설계도와 재료·지역 조건을 확인해 건축을 확정한다
placeable_place|설치물의 점유 크기·충돌·재료를 확인하고 저장 기록과 인스턴스를 만든다
placeable_hit|설치물 타격을 처리하고 내구도 소진 시 철거·드롭을 수행한다
restaurant_enter|바깥 위치·식당 UID를 저장하고 실내로 이동한다
restaurant_exit|영업 등 퇴장 제한을 확인한 뒤 저장된 바깥 위치로 돌아간다
restaurant_save_position|식당 안에서 저장할 때 사용할 바깥 방과 문 앞 좌표를 반환한다
restaurant_inside_camera|실내 구조를 화면 안에 놓을 카메라 위치를 계산한다
monster_rules|종류별 몬스터 HP·공격·이동 등 규칙을 제공한다
monster_spawn_rules|스폰 간격·확률·동시 개체 수·거리 제한을 제공한다
monster_move|몬스터의 이동을 벽·자원·건물 충돌과 함께 처리한다
monster_player_damage|플레이어의 선택 장비를 기준으로 공격 피해를 구한다
monster_take_hit|몬스터 HP를 줄이고 적대·피격 연출·사망 처리를 연결한다
monster_die|몬스터 사망 시 드롭·경험치·인스턴스 제거를 처리한다
monster_hit_player|접촉 공격 조건과 무적 시간을 확인해 주인공에게 피해·넉백을 준다
monster_spawn_step|스폰 타이머와 상한·거리·지형을 검사해 몬스터를 생성한다
player_death_begin|쓰러짐 상태와 복귀 정보를 만들고 핫바 밖 가방을 드롭한다
player_death_step|쓰러짐 카운트를 갱신하고 끝나면 부활시킨다
player_respawn|캠프 복귀 위치와 상태 회복·카메라·쓰러짐 해제를 처리한다
player_stats_tick|실제 경과 초에 맞춰 허기 감소·조건부 체력 회복·마나 회복을 진행한다
player_stats_food|음식 종류별 회복량을 제공한다
player_stats_add_xp|경험치를 더하고 필요 경험치만큼 반복 차감하며 레벨을 올린다
player_stats_xp_needed|레벨에 따른 다음 성장 요구 경험치를 계산한다
controls_draw|현재 경로에서는 빈 안내 문구 때문에 조기 종료한다
controls_draw_shortcuts|가방·도감·메뉴판 단축키 아이콘을 GUI에 그린다
see_through_update|주인공 몸의 30개 표본점 가림 비율을 검사하고 구멍 세기를 부드럽게 갱신한다
see_through_begin|적용 가능한 그리기인지 확인하고 가림 셰이더와 구멍 uniform을 설정한다
see_through_end|이 함수가 켠 가림 셰이더를 그리기 후 기본 셰이더로 되돌린다
see_through_wall_uniform|현재 벽 셰이더에 가림 구멍 값을 보내거나 효과를 0으로 지운다
see_through_active_for|야생이고 주인공보다 앞에 그리는 깊이인지와 가림 세기를 검사한다
see_through_wall_covers|표본점이 앞쪽 야생 벽의 윗면·옆면에 덮이는지 판정한다
see_through_hero_box|원점·바운딩 박스·배율을 반영해 주인공 몸의 방 좌표 사각형을 만든다
see_through_sprite_box|인스턴스 그림의 방 좌표 바운딩 사각형을 만든다''')

NATIVE={}
entries('''over_control|변환된 마우스 위치가 UI 사각형의 경계 안에 있는지 검사한다
wild_hero_feet|그림 원점·바운딩 박스·배율을 반영한 주인공 발의 세로 방 좌표를 구한다
restaurant_inside_room|현재 방이 식당 실내 방인지 검사한다
inventory_close|가방을 닫으며 커서에 든 스택·드래그·관련 시설 창의 상태를 정리한다
wild_resource_drop|채집 자원의 결과 아이템을 지정 위치에 드롭한다
item_drop_create|지정 아이템·수량의 바닥 아이템 인스턴스를 만든다
inventory_row_top|가방 행 번호에 대응하는 패널 내부 세로 위치를 구한다
inventory_layout|가방 패널의 위치·너비·높이·배율·행 배치 자료를 계산한다
save_settings|현재 음량·표시 등 사용자 설정을 설정 파일에 기록한다
placeable_records|현재 방의 설치물 저장 기록 목록을 조회한다
placeable_ui|현재 설치물 선택·배치 UI 상태를 조회한다
cooking_table_say|조리대 안내 문구와 표시 시간을 설정한다
cutting_board_open|선택한 도마를 대상으로 도마 창과 가방을 연다
return_to_title|현재 저장 이름 상태 등을 정리하고 타이틀 방 이동을 요청한다
building_areas|현재 방에 속한 건설 구역 목록을 얻는다
wild_harvest_rules|현재 자원 종류의 채집 피해·드롭 관련 규칙을 얻는다
cooking_table_state|주인공의 조리대 UI 상태를 준비하고 반환한다
wild_particles_burst|월드 위치에 채집·행동 관련 시각 입자 효과를 만든다
player_stats_initialize|플레이어 상태가 없으면 기본 체력·허기·마나·성장 자료를 준비한다
inventory_cancel_hold|커서가 들고 있는 스택을 돌려놓는 등 집기 상태를 취소한다
chest_open|가까운 상자를 대상으로 상자 창과 가방을 연다
cooking_table_open|선택 조리대의 창과 가방을 연다
inventory_drag_add_slot|드래그 분배 대상에 가방 칸을 추가한다
inventory_drop_held|커서가 든 스택의 지정 수량을 바닥으로 버린다
terrain_water_rectangle|주어진 이동 충돌 사각형이 물 지형에 닿는지 검사한다
wild_resource_blocks|주인공 이동 영역을 야생 자원이 막는지 검사한다
wild_wall_blocks|주인공 이동 영역을 야생 벽이 막는지 검사한다
codex_set_category|도감의 현재 분류를 바꾸고 선택·페이지 상태를 맞춘다
codex_select|도감에서 항목을 선택한다
codex_set_page|도감의 현재 페이지를 유효 범위 안에서 바꾼다
codex_page_size|도감 한 페이지의 칸 수를 구한다
named_save_files|이름 저장에 대응하는 교대 저장 파일 이름 쌍을 구한다
save_name_key|저장 이름으로 파일 식별용 키를 만든다
latest_progress|저장 파일 쌍 중 검증된 최신 개정 저장 정보를 고른다
end_save_name_input|저장 이름 입력 UI를 종료한다
refresh_load_entries|유효 저장들을 다시 조사해 Load 목록을 갱신한다
load_last_page|Load 목록의 마지막 페이지 번호를 구한다
wild_sheet_tile|지형 종류와 자동 타일 프레임을 실제 타일 번호로 바꾼다
placeable_cell_h|설치물이 세로로 점유하는 칸 수를 구한다
cooking_output_id|재료 품질 등을 고려한 요리 결과 아이템 ID를 선택한다
cutting_board_say|도마 안내 문구와 표시 시간을 설정한다
cooking_table_return_ingredients|조리대에 남은 재료를 가방이나 바닥으로 돌려준다
wild_resource_grid_reset|공간 충돌·자원 조회용 칸 기록을 초기화한다
wild_wall_layers_begin|월드 벽 재질·깊이별 타일 레이어 생성을 준비한다
wild_wall_layer_row|지정 행·재질·벽 면에 해당하는 레이어 자료를 얻는다
building_message|건설 안내 문구와 표시 시간을 설정한다
item_drop_hero_point|주인공 근처에 아이템을 떨어뜨릴 방 좌표를 구한다''')
entries('''inventory_seed_id|씨앗 정의의 숫자 오브젝트 참조를 이름 문자열로 바꾸거나 기존 문자열 ID를 유지한다
inventory_get_item|아이템 문자열 ID로 전역 아이템 정의 struct에서 해당 항목을 읽는다
inventory_copy_stack|지정 수량으로 슬롯을 복사하고 물·식당 레벨 같은 도구 부가 상태도 보존한다
inventory_pickup|선택 슬롯의 전부 또는 절반을 집어 커서가 든 스택으로 옮긴다
inventory_item_stackable|아이템 정의가 수량을 겹쳐 보관할 수 있는 종류인지 확인한다
inventory_empty_slot|가방의 비어 있는 칸 인덱스를 찾는다
inventory_notify_gain|아이템 획득 안내 기록을 추가한다
inventory_water_amount|물뿌리개 등 슬롯에 저장된 물의 양을 읽는다
inventory_holds_water|해당 아이템이 물을 담는 도구인지 검사한다
inventory_water_capacity|해당 물 도구가 담을 수 있는 최대 물의 양을 구한다
inventory_migrate_item_id|옛 저장에서 쓰던 아이템 ID를 현재 규칙의 ID로 변환한다
inventory_world_frame|아이템을 손·바닥에 그릴 때 사용할 프레임 번호를 선택한다
restaurant_menu_is_open|현재 주인공의 식당 메뉴판이 열려 있는지 반환한다
wild_loading_draw|로딩 문구와 장식 진행 막대를 Draw GUI End에서 그린다
ui_dt|인터페이스 애니메이션에 사용할 프레임 경과 시간을 초 단위로 얻는다
ui_ease_in_out_sine|0~1 진행값을 사인 곡선으로 완화해 시작·끝 변화를 부드럽게 한다
ui_ease_out_cubic|0~1 진행값을 끝에서 느려지는 3차 완화 곡선으로 바꾼다
ui_ease_out_back|끝에서 살짝 넘었다 돌아오는 완화값을 구한다
ui_tween_toward|현재 UI 값을 지정 시간에 맞춰 목표값 쪽으로 이동시킨다''')
entries('''building_restore|저장된 건축 구역과 설치 기록을 검사해 전역 건설 상태를 복원한다
camera_zoom_state|전역 확대 상태가 없으면 기본 struct를 만들고 기존 또는 새 상태를 반환한다
controls_complete|처음 사용한 조작을 완료로 기록하고 설정 파일에 남긴다
controls_initialize|조작 학습 상태를 설정 파일에서 읽고 전역 안내 상태를 준비한다
controls_reset|조작 학습 완료 기록과 현재 표시 상태를 초기화한다
cutting_board_state|주인공의 도마 창 상태를 확인하고 반환한다
furnace_close|화로 창의 열림·대상 인스턴스·안내 문구와 시간을 초기화한다. 제련 데이터 자체는 지우지 않는다
furnace_open|유효 화로를 선택해 전용 창과 가방을 연다
furnace_pointer_over|포인터가 화로 창 안에 있는지 검사한다
furnace_say|화로 안내 문구와 표시 시간을 설정한다
placeable_at_cell|현재 방의 지정 칸을 점유하는 설치물 기록을 찾는다
restaurant_chair_count|식당에서 사용할 수 있는 의자 수를 센다
restaurant_menu_entry|메뉴 카탈로그에서 ID가 맞는 항목을 찾는다
restaurant_menu_has|현재 식당 메뉴 슬롯에 지정 메뉴가 이미 있는지 검사한다
restaurant_menu_pointer_over|포인터가 메뉴판 패널 위인지 검사한다
restaurant_menu_slot_bounds|메뉴 칸 번호에 대응하는 GUI 경계 사각형을 구한다
restaurant_notice|식당 알림 문구와 지속 시간을 설정한다
restaurant_service_draw_gui|식당 알림·메뉴판 등 서비스의 화면 UI를 그린다
see_through_state|가림 구멍의 중심·반지름·세기·깊이·방을 담는 전역 상태를 준비하고 반환한다
wfish_draw_gui|낚시의 장력·감은 양·등급 등 화면 인터페이스를 그린다
wfish_fx_update|물결·물 튀김 효과의 시간을 진행시키고 끝난 효과를 제거한다
wfish_hero_pose|낚시 방향과 단계에 맞는 주인공 자세를 설정한다
wfish_holding_rod|주인공이 현재 나무 낚싯대를 선택했는지 검사한다
wfish_particle_for|이름 마지막 한글의 받침을 검사해 목적격 조사 을·를을 선택한다. 여기서 particle은 시각 입자가 아니라 문법 조사다
wfish_ripple|지정 물 위치에 물결 효과 기록을 추가한다
wfish_splash|지정 위치에 물 튀김 입자 기록을 추가한다
wfish_state|전역 낚시 상태가 없으면 새로 만들고 반환한다
wfish_tier_label|티어 숫자를 화면용 희귀도 이름으로 변환한다
wild_biome_define|바이옴 ID와 설정을 지역 정의 목록에 등록한다
wild_biome_find|지역 ID에 대응하는 바이옴 정의를 찾는다
wild_biomes_in_ring|해당 고리에 배치할 수 있는 바이옴 후보를 모은다
wild_cell_changes|원래 생성 지형과 달라진 칸의 변경 기록을 조회한다
wild_farm_crop|열·행 키에 대응하는 작물 상태를 조회한다
wild_farm_crop_instance|지정 칸의 작물 인스턴스를 찾는다
wild_farm_has_crop|지정 칸에 작물 데이터가 있는지 검사한다
wild_farm_has_tile|지정 칸이 경작지로 등록되어 있는지 검사한다
wild_farm_is_water|주어진 열·행의 칸이 월드 범위 안이고 물 지형인지 검사한다
wild_farm_is_wet|해당 경작지가 젖은 상태인지 검사한다
wild_farm_restore|저장된 경작지·작물을 검증해 농사 전역 상태를 복원한다
wild_farm_tile|열·행 키에 대응하는 경작지 데이터를 조회한다
wild_noise_create|지정 크기와 간격에 맞춰 지형용 격자 난수 배열을 만든다
wild_ring_noise_create|원형 고리 경계 변화를 위한 각도별 노이즈 자료를 만든다
wild_world_apply_cell_changes|저장한 칸별 지형 변경을 생성 또는 복원한 월드에 반영한다
wild_world_biome_at|특정 칸의 바이옴 정보를 반환한다
wild_world_cached|저장된 월드에 재사용 가능한 지형 캐시가 있는지 검사한다
wild_world_generate|월드 생성 작업을 시작하고 생성 단계를 진행한다
wild_world_loading|현재 월드 생성·복원 작업이 진행 중인지 검사한다
wild_world_paint|전체 월드 지형 선택을 행 처리 함수로 수행한다
wild_world_paint_rows|지정 행 구간의 각 칸 지형을 바이옴 생성 규칙으로 선택한다
wild_world_place_player|생성·복원한 월드의 유효 위치에 주인공을 둔다
wild_world_reset|월드와 자원 격자·농사 등 관련 전역 상태를 초기화한다
wild_world_restore_tile_rows|저장된 타일 캐시를 지정 행 구간에 복원한다
wild_world_settings|맵 크기·타일·고리·중심 등 월드 기본 설정을 제공한다
wild_world_smooth|월드 경계를 보정하는 행 처리 함수를 전체 범위에 적용한다
wild_world_smooth_rows|이웃 지형을 검사해 지정 행 범위의 경계를 보정한다
wild_world_write_tile_rows|지정 행 범위의 논리 지형을 화면용 타일맵에 기록한다
wild_world_write_tiles|월드 크기에 맞춘 타일맵을 준비하고 타일을 기록한다''')
def native(s):
 for ln in s.strip().splitlines():
  k,v=ln.split('|',1);NATIVE[k]=v
native('''min|인수 중 가장 작은 값을 고른다
max|인수 중 가장 큰 값을 고른다
clamp|첫 값을 두 번째 인수의 최솟값과 세 번째 인수의 최댓값 사이에 제한한다
floor|음의 무한대 방향으로 내림한다. 음수에서는 0 방향 절삭과 다르다
ceil|양의 무한대 방향으로 올림한다
round|가까운 정수로 반올림한다
abs|절댓값을 구한다
sqrt|제곱근을 구한다
sign|음수·0·양수를 -1·0·1로 바꾼다
lerp|첫 값과 둘째 값 사이를 세 번째 비율로 선형 보간한다
sin|라디안 각도의 사인 값을 구한다
dsin|도 단위 각도의 사인 값을 구한다
dcos|도 단위 각도의 코사인 값을 구한다
point_distance|두 좌표 사이의 유클리드 거리를 방 픽셀 단위로 구한다
point_direction|첫 좌표에서 둘째 좌표를 향하는 방향을 도 단위로 구한다
angle_difference|두 방향의 짧은 각도 차이를 구한다
lengthdir_x|길이와 도 단위 방향으로부터 가로 성분을 구한다
lengthdir_y|길이와 도 단위 방향으로부터 세로 성분을 구한다
point_in_rectangle|점이 지정한 사각형 안에 있는지 검사한다
random|0 이상 인수 미만의 난수 실수를 구한다
random_range|두 경계 사이의 난수 실수를 구한다
irandom|0부터 인수까지의 난수 정수를 구한다
irandom_range|양 끝을 포함한 범위의 난수 정수를 구한다
random_set_seed|이후 난수 수열의 시드를 지정한다
randomize|난수 시드를 다시 무작위로 정한다
choose|나열한 후보 중 하나를 무작위 선택한다
array_length|배열 원소 수를 구한다. 파이썬 len과 대응한다
array_create|길이와 초기값으로 배열을 만든다
array_push|배열 끝에 원소를 추가한다
array_copy|원본의 구간을 대상 배열의 지정 위치로 복사한다
array_delete|배열의 지정 위치부터 원소를 제거한다
array_insert|지정 인덱스에 원소를 삽입한다
array_resize|배열 길이를 바꾼다
array_sort|비교 기준에 따라 배열을 정렬한다
is_struct|값이 struct인지 검사한다
is_array|값이 배열인지 검사한다
is_string|값이 문자열인지 검사한다
is_numeric|값이 숫자 자료형인지 검사한다
is_undefined|값이 undefined인지 검사한다
variable_global_exists|이름으로 전역 변수가 존재하는지 검사한다
variable_instance_exists|지정 인스턴스에 이름의 변수가 있는지 검사한다
variable_struct_exists|struct에 이름의 필드가 있는지 검사한다
variable_struct_get|문자열 이름을 이용해 struct 필드를 읽는다
variable_struct_get_names|struct의 필드 이름 목록을 배열로 얻는다
variable_struct_remove|이름으로 struct 필드를 제거한다
instance_exists|인스턴스나 해당 오브젝트의 인스턴스가 현재 존재하는지 검사한다
instance_find|오브젝트 종류의 n번째 인스턴스를 찾는다. 없으면 noone이다
instance_number|오브젝트 종류의 인스턴스 수를 구한다
instance_create_depth|좌표·깊이·오브젝트 종류로 새 인스턴스를 생성한다. Create가 실행된다
instance_destroy|대상 인스턴스를 제거한다
object_exists|오브젝트 리소스가 존재하는지 확인한다
object_get_name|오브젝트 리소스 이름을 문자열로 얻는다
object_get_sprite|오브젝트의 기본 스프라이트 리소스를 얻는다
asset_get_index|문자열 이름에 해당하는 리소스 참조를 찾는다
keyboard_check|키가 현재 눌려 있는지 검사한다
keyboard_check_pressed|이번 Step에 키를 새로 눌렀는지 검사한다
keyboard_clear|해당 키의 입력 상태를 지운다
mouse_check_button|마우스 버튼을 현재 누르고 있는지 검사한다
mouse_check_button_pressed|마우스 버튼을 이번 Step에 새로 눌렀는지 검사한다
mouse_check_button_released|마우스 버튼을 이번 Step에 놓았는지 검사한다
mouse_wheel_up|이번 프레임의 휠 위 입력을 검사한다
mouse_wheel_down|이번 프레임의 휠 아래 입력을 검사한다
ord|한 글자의 문자 코드를 구한다. 숫자 키 코드를 만드는 데 사용한다
device_mouse_x_to_gui|장치 포인터의 가로 위치를 GUI 좌표로 변환한다
device_mouse_y_to_gui|장치 포인터의 세로 위치를 GUI 좌표로 변환한다
display_get_gui_width|GUI 좌표계의 가로 크기를 구한다
display_get_gui_height|GUI 좌표계의 세로 크기를 구한다
display_set_gui_size|GUI 좌표계 크기를 설정한다
game_get_speed|설정된 게임 실행 속도를 구한다. gamespeed_fps이면 목표 FPS다
get_timer|마이크로초 단위 고해상도 타이머 값을 구한다
room_get_name|방 리소스의 이름을 얻는다
room_goto|다음 이동할 방을 요청한다
room_exists|방 리소스가 유효한지 검사한다
game_end|게임 종료를 요청한다
camera_get_view_width|카메라가 보는 방 좌표 영역의 너비를 구한다
camera_get_view_height|카메라가 보는 방 좌표 영역의 높이를 구한다
camera_get_view_x|카메라 방 좌표 영역의 왼쪽 위치를 구한다
camera_get_view_y|카메라 방 좌표 영역의 위쪽 위치를 구한다
camera_set_view_size|카메라가 보는 방 좌표 영역의 크기를 설정한다
camera_set_view_pos|카메라가 보는 영역의 왼쪽 위 방 좌표를 설정한다
camera_get_update_script|카메라의 현재 갱신 콜백을 구한다
camera_set_update_script|카메라 갱신 콜백으로 함수 참조를 등록한다. 등록과 즉시 호출은 다르다
window_get_width|게임 창 내부의 가로 픽셀 수를 구한다
window_get_height|게임 창 내부의 세로 픽셀 수를 구한다
window_get_fullscreen|전체 화면 상태인지 검사한다
window_set_fullscreen|전체 화면 모드를 전환한다
surface_get_width|서피스 이미지의 가로 픽셀 수를 구한다
surface_get_height|서피스 이미지의 세로 픽셀 수를 구한다
surface_create|그리기용 오프스크린 이미지를 만든다
surface_free|서피스 리소스를 해제한다
surface_resize|서피스 픽셀 크기를 바꾼다
surface_set_target|이후 그리기를 지정 서피스로 보낸다
surface_reset_target|그리기 대상을 원래 렌더 타깃으로 복구한다
buffer_create|바이트를 저장할 버퍼를 만든다
buffer_get_surface|서피스 픽셀 데이터를 CPU 쪽 버퍼로 복사한다
buffer_peek|버퍼의 바이트 위치에서 지정 자료형 값을 읽는다
buffer_delete|사용한 버퍼를 해제한다
shader_current|현재 선택한 셰이더를 구한다. 사용자 셰이더가 없으면 -1이다
shader_get_uniform|셰이더 안의 이름에 대응하는 uniform 위치 핸들을 얻는다
shader_set|이후 그리기에 사용할 GPU 셰이더를 선택한다
shader_set_uniform_f|uniform 핸들에 실수 값을 전달한다. 여기서는 중심 x·y·반지름·세기다
shader_reset|이후 그리기를 기본 셰이더로 되돌린다
json_stringify|struct·배열 데이터를 저장 가능한 JSON 문자열로 직렬화한다
file_text_open_write|텍스트 파일을 쓰기 모드로 열어 핸들을 얻는다
file_text_write_string|열린 파일에 문자열을 기록한다
file_text_close|파일 핸들을 닫아 기록을 마무리한다
date_current_datetime|현재 날짜와 시각을 GameMaker 날짜값으로 얻는다
audio_exists|사운드 리소스가 존재하는지 검사한다
audio_group_is_loaded|오디오 그룹이 메모리에 로드되었는지 검사한다
audio_play_sound|사운드를 우선순위·반복 여부 등 인수에 맞춰 재생한다
audio_stop_sound|지정 사운드 또는 재생 핸들의 재생을 중지한다
audio_is_playing|사운드가 재생 중인지 검사한다
audio_sound_length|사운드의 전체 길이를 초 단위로 구한다
audio_sound_get_track_position|재생 위치를 초 단위로 구한다
audio_sound_set_track_position|재생 위치를 초 단위로 이동한다
audio_get_name|오디오 리소스 이름을 얻는다
gpu_get_texfilter|현재 텍스처 보간 상태를 읽는다
gpu_set_texfilter|텍스처 보간을 켜거나 끈다. 픽셀 그림의 흐림과 관련된다
draw_get_alpha|현재 그리기 불투명도를 저장하기 위해 읽는다
draw_get_color|현재 그리기 색을 읽는다
draw_get_font|현재 그리기 폰트를 읽는다
draw_get_halign|텍스트 가로 정렬을 읽는다
draw_get_valign|텍스트 세로 정렬을 읽는다
draw_set_alpha|이후 그리기의 불투명도를 0~1 범위 값으로 설정한다
draw_set_color|이후 도형·문자 등에 쓸 색을 설정한다
draw_set_colour|draw_set_color와 같은 색 설정 함수다
draw_set_font|이후 텍스트에 쓸 폰트를 선택한다
draw_set_halign|이후 텍스트의 가로 정렬을 설정한다
draw_set_valign|이후 텍스트의 세로 정렬을 설정한다
draw_rectangle|두 꼭짓점으로 사각형을 그린다. 마지막 인수는 윤곽선 여부다
draw_ellipse|경계 사각형 안에 타원을 그린다
draw_triangle|세 꼭짓점으로 삼각형을 그린다
draw_line|두 점 사이에 선을 그린다
draw_sprite|스프라이트의 지정 프레임을 좌표에 그린다
draw_sprite_ext|프레임·위치·배율·회전·색·알파를 지정하여 스프라이트를 그린다
draw_text_transformed|좌표·문자열·배율·각도를 지정해 문자를 그린다
draw_clear_alpha|현재 렌더 타깃을 지정 색과 알파로 비운다
make_color_rgb|RGB 세 성분으로 GameMaker 색 값을 만든다
make_colour_rgb|make_color_rgb와 같은 RGB 색 생성 함수다
merge_colour|두 색을 지정 비율로 섞는다
sprite_exists|스프라이트 리소스가 유효한지 검사한다
sprite_get_number|스프라이트 프레임 수를 구한다
sprite_get_width|스프라이트 원본 너비를 구한다
sprite_get_height|스프라이트 원본 높이를 구한다
sprite_get_xoffset|그림 좌표의 기준이 되는 가로 원점을 구한다
sprite_get_yoffset|그림 좌표의 기준이 되는 세로 원점을 구한다
sprite_get_bbox_left|스프라이트 바운딩 박스의 왼쪽 경계를 구한다
sprite_get_bbox_right|스프라이트 바운딩 박스의 오른쪽 경계를 구한다
sprite_get_bbox_top|스프라이트 바운딩 박스의 위 경계를 구한다
sprite_get_bbox_bottom|스프라이트 바운딩 박스의 아래 경계를 구한다
layer_get_id|이름에 해당하는 현재 방 레이어 ID를 구한다
layer_create|깊이·이름으로 새 레이어를 만든다
layer_tilemap_get_id|레이어에 속한 타일맵 ID를 구한다
layer_tilemap_create|레이어에 타일셋과 크기를 지정해 타일맵을 만든다
tilemap_set|타일맵의 칸에 타일 데이터를 기록한다
tilemap_set_width|타일맵의 가로 칸 수를 바꾼다
tilemap_set_height|타일맵의 세로 칸 수를 바꾼다
tilemap_get_tile_width|타일맵에서 쓰는 타일의 픽셀 너비를 구한다
mp_grid_create|경로 탐색용 격자를 만든다
mp_grid_add_cell|경로 격자의 칸을 통행 불가로 표시한다
mp_grid_clear_cell|경로 격자의 칸을 통행 가능으로 표시한다
mp_grid_path|통행 가능 칸을 따라 출발점과 도착점 사이 경로를 계산한다
mp_grid_destroy|경로 탐색 격자를 해제한다
path_add|빈 경로 리소스를 만든다
path_get_number|경로의 점 수를 구한다
path_get_point_x|경로의 n번째 점 가로 좌표를 읽는다
path_get_point_y|경로의 n번째 점 세로 좌표를 읽는다
path_delete|경로 리소스를 해제한다
string|값을 문자열로 변환한다
real|문자열 등의 값을 숫자로 변환한다
string_copy|1부터 시작하는 위치로 문자열 일부를 복사한다
string_delete|문자열의 지정 구간을 제거한다
string_split|구분자로 문자열을 나눠 배열을 만든다
string_trim|문자열 양쪽 공백을 제거한다
string_length|문자열 길이를 구한다
string_digits|문자열에서 숫자 문자만 남긴다
string_last_pos|부분 문자열이 마지막으로 나타난 위치를 구한다
string_char_at|1부터 시작하는 위치의 한 글자를 구한다
string_repeat|문자열을 지정 횟수 반복한다
string_width|현재 폰트로 그릴 문자열의 픽셀 너비를 잰다
string_height|현재 폰트로 그릴 문자열의 픽셀 높이를 잰다
ini_open|설정 파일을 연다
ini_close|설정 파일을 닫고 변경을 반영한다
ini_read_real|섹션·키에서 숫자 설정을 읽고 없으면 기본값을 쓴다
ini_write_real|섹션·키에 숫자 설정을 쓴다
clipboard_has_text|클립보드에 텍스트가 있는지 검사한다
clipboard_get_text|클립보드의 텍스트를 읽는다
show_debug_message|디버그 출력에 메시지를 기록한다''')
native('''font_add_enable_aa|이후 동적 폰트 생성의 안티앨리어싱 사용 여부를 설정한다
font_add_get_enable_aa|현재 동적 폰트 안티앨리어싱 생성 설정을 읽는다
font_get_info|폰트와 글리프의 메트릭 정보를 얻는다
view_get_wport|뷰포트의 창 픽셀 너비를 얻는다
view_get_hport|뷰포트의 창 픽셀 높이를 얻는다
view_set_wport|뷰포트의 창 픽셀 너비를 설정한다
view_set_hport|뷰포트의 창 픽셀 높이를 설정한다''')
