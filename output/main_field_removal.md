# 메인필드 삭제 정리

브랜치 `remove-main-field`에서 메인필드(농장 `rm_main`과 그곳에서만 들어가는 상점·예전 식당·주방)를 삭제하고 야생(`rm_survival`)과 야생 식당(`rm_restaurant_inside`)만 남겼습니다.

- 기준점: `rm_title`(시작 메뉴), `rm_survival`, `rm_restaurant_inside`와 그 룸에 배치된 인스턴스, 그리고 이 룸들에서 실행되는 코드입니다.
- 남은 룸 순서: `rm_title` → `rm_survival` → `rm_restaurant_inside`입니다. `rm_title`이 첫 룸입니다.
- 새 게임 흐름(`rm_title` → 로딩 화면 → `rm_survival`)은 바꾸지 않았습니다.
- 작업 기준: main 작업 폴더에 커밋되지 않은 변경(과일 샐러드, 도감·레시피북 UI 스프라이트 등)이 있었으므로, 그 상태를 첫 커밋(`작업 트리의 미커밋 변경 사항 스냅샷`)으로 옮긴 뒤 그 위에서 삭제했습니다.

## 1. 룸 흐름 판단

| 룸 | 들어가는 방법 | 판단 |
|---|---|---|
| `rm_main` | 개발자 메뉴, 예전 저장 파일, 상점·식당에서 나올 때 | 메인필드 본체입니다. 삭제했습니다. |
| `rm_market` | `rm_main`의 풍차(`obj_windmill`) 문에서 F | 메인필드에서만 들어갑니다. 삭제했습니다. |
| `rm_restaurant_test` | `rm_main`의 예전 식당(`obj_restaurant_test`) 문에서 F (`cooking_try_enter`는 `room == rm_main`에서만 동작) | 메인필드에서만 들어갑니다. 삭제했습니다. |
| `rm_kitchen` | `rm_restaurant_test`의 주방 버튼 | 메인필드에서만 들어갑니다. 삭제했습니다. |
| `rm_restaurant_inside` | 야생에 설치한 식당(`obj_restaurant`) 문 | 야생 식당입니다. 유지했습니다. |

## 2. 삭제 목록 (리소스 15개)

### 룸 (4)
- `rm_main`, `rm_market`, `rm_restaurant_test`, `rm_kitchen`

### 오브젝트 (5)
- `obj_windmill` (풍차, 상점 입구, `rm_main`에만 배치)
- `obj_tile_select` (농장 타일 커서, `rm_main`에만 배치)
- `obj_restaurant_test` (예전 식당 건물, `rm_main`에만 배치)
- `obj_market` (상점 화면, `rm_market`에만 배치)
- `obj_cooking_room` (예전 식당·주방 화면, `rm_restaurant_test`·`rm_kitchen`에만 배치)

### 스크립트 (2)
- `scr_cooking_ui` (예전 식당·주방 화면 전용 UI, `obj_cooking_room`과 농장의 식당 문 안내에서만 호출)
- `scr_market_catalog` (프로젝트 파일 `.yyp`에 등록되지 않은 채 남아 있던 상점 목록 파일입니다. 어디서도 호출하지 않았습니다.)

### 스프라이트 (3)
- `spr_restaurant_test`, `spr_windmill_body`, `spr_windmill_rotor`

### 사운드 (1)
- `snd_bgm_farm` (농장 배경음, `room == rm_main`일 때만 재생)

`Table of adventure.yyp`의 resources·RoomOrderNodes와 `Table of adventure.resource_order`(git이 추적하지 않는 파일)에서도 위 항목을 지웠습니다. 폴더(Folders) 항목은 그대로 두었습니다.

## 3. 공유 시스템별 판단 근거

### 플레이어 (`obj_main_chr_girl`)
- 지운 것: 상점·주방·예전 식당 룸 분기, 풍차 문 진입과 F 안내, 예전 식당 문 진입, 풍차·예전 식당 충돌, 농장 타일 커서(`obj_tile_select`)를 쓰는 농사 클릭 블록, 예전 낚시 입력·그리기 호출, 풍차 복귀 위치(`windmill_return`), 농장 지형 변경 적용(`terrain_apply_changes`), `rm_main` 전용 지면 장식 레이어 연결, 주방 핫바 위치 보정입니다.
- 남긴 것: 야생 공격·채집·건축·야생 낚시·야생 식당 관련 코드, 물 충돌(`terrain_water_rectangle`)과 `terrain_keep_on_land`입니다. `rm_survival`에도 `ts_all` "Tiles" 레이어가 있어서 이 함수들은 야생에서도 동작합니다.

### 시작 메뉴·저장 (`obj_title_menu`)
- 지운 것: 농장 배경음 분기, 농장 전용 시계·골드 패널(`draw_game_hud`), 농장 전용 낮밤 색(`ui_draw_daylight` 호출), 상점에서 도감·일시정지를 막던 분기, 저장 파일의 `terrain_changes`·`planted_crops`·`cooking_state`·`entrance` 기록과 복원, 저장 목록의 농장·상점·주방 장소 이름입니다.
- 남긴 것: 야생 진입·로딩, 야생 시계·빛, 야생 식당 저장 위치, 도감(R 키는 야생에서 그대로 동작), 소리 설정입니다. 낮밤 색 켜기/끄기 설정은 야생 빛(`wild_light_draw`)에 계속 쓰입니다.
- 예전 저장 호환: `rm_main` 등 삭제한 룸에서 저장한 파일은 `read_progress_file`의 `room_exists` 검사에서 걸러져 불러오기 목록에 나오지 않습니다. 야생에서 저장한 파일에 남아 있는 옛 필드(`terrain_changes` 등)는 읽지 않고 무시합니다.

### 농사 (`scr_farming`, `scr_terrain`)
- 지운 것: 농장 밭 작물(`global.planted_crops`) 심기·성장·물주기·마르기·수확 함수 11개, 농장 타일 변경 기록(`global.terrain_changes`)과 타일 다시 맞추기, 괭이·물뿌리개·씨앗을 농장 타일에 쓰는 함수(`terrain_use_tool` 등), 농장 작물 그리기입니다.
- 남긴 것: 작물·씨앗 정의와 아이템 등록(`farming_initialize`, `farming_definition`, `farming_register_items`)입니다. 야생 경작(`scr_wild_farm`)과 인벤토리가 사용합니다. 손에 든 도구 그리기, 오토타일 표(`terrain_autotile_initialize`), 지면 장식(`terrain_decor_*`)도 야생에서 쓰여서 남겼습니다.

### 낚시 (`scr_fishing`)
- 지운 것: `rm_main` 전용 예전 낚시(던지기, 입질, WASD 입력 도전, 결과, 카메라, 그리기) 함수 14개입니다.
- 남긴 것: 물고기 아이템 등록·도감 항목·예전 아이템 ID 변환(`fishing_register_items`, `fishing_book_entries`, `fishing_migrate_item_id`)과 물고기 목록(`scr_fishing_entries`)입니다. 야생 낚시(`scr_wild_fishing`)와 도감이 사용합니다.

### 조리·식당 (`scr_cooking`)
- 지운 것: 예전 식당의 손님·주문·조리대·서빙·영업시간·저장 함수 20개와 `global.cooking_state`입니다.
- 남긴 것: 레시피(`scr_cooking_entries`)와 요리 아이템 정의(`cooking_recipe`, `cooking_output_id`, `cooking_register_items` 등)입니다. 인벤토리, 도감, 야생 조리대(`cooking_table_*`), 야생 식당이 사용합니다. `cooking_reset`은 야생 식당도 쓰는 `global.restaurant_return`만 초기화하도록 줄였습니다.

### 인벤토리 (`scr_inventory`)
- 지운 것: 상점 목록 만들기(`market_stock_catalog`), 상점 구매(`inventory_buy`, `inventory_purchase_error`), 농장 도구 범위(`inventory_tool_area_shape`), 상점·주방 룸 분기, 풍차·예전 식당 충돌입니다.
- 남긴 것: 아이템 정의(가격·설명을 읽는 `scr_market_entries` 포함), 작업대·상자·도마·조리대, 아이템 버리기입니다.

### 건축 (`scr_building`)
- 지운 것: 농장 설치 가능 검사(`building_area_free_farm`), 농장 밭 타일 되돌리기, 농장 타일 커서 조준입니다.
- 남긴 것: 야생·야생 식당 안의 설치·이동·제거·건설 전부입니다.

### 지도·UI·기타
- `scr_minimap`: 지도 지원 룸을 야생만으로 줄이고, 풍차(상점)·예전 식당 표식을 지웠습니다. 야생 식당 표식은 남겼습니다.
- `scr_ui_anim`: 농장 시계 패널 높이(`ui_clock_hud_bottom`)와 농장 낮밤 색(`ui_draw_daylight`)을 지웠습니다. 야생 미니맵이 쓰던 패널 높이 보정도 함께 지웠습니다(야생에서는 항상 0이었습니다).
- `scr_controls`: 상점·주방 분기를 지웠습니다.
- `scr_monsters`: 쓰러짐 처리를 야생에서만 하도록 `rm_main` 조건을 지웠습니다.
- `scr_restaurant`: `room_is_field()`에서 `rm_main`을 지웠습니다.
- `scr_developer`(F5 개발자 메뉴): 메인 필드·상점·식당·주방 이동, 좌표 이동, 농장 작물 조작, 경작지 만들기, 예전 식당 주문·서빙, 예전 낚시 입질·성공·취소 항목을 지웠습니다. 남은 항목 문구는 "~입니다/~하세요" 체 그대로입니다.
- 주석에 남아 있던 삭제 리소스 이름도 고쳤습니다.

## 4. 애매해서 남긴 항목

| 항목 | 남긴 이유 |
|---|---|
| `scr_customer_dialogue` | 예전 식당 손님 대사입니다. 이제 호출하는 곳은 없지만, 야생 식당 손님(`obj_restaurant_customer`)에 다시 쓸 수 있는 데이터라서 남겼습니다. |
| `scr_cooking_station_entries`, `scr_cooking_hours` (`scr_cooking_entries` 안) | 예전 식당의 조리대 목록·영업시간 데이터입니다. 호출은 없지만 레시피 파일 안의 데이터라서 남겼습니다. |
| `scr_market_entries` | 상점 판매 목록이지만 인벤토리 아이템 정의(가격·설명)와 도감이 읽고 있어서 남겼습니다. |
| 예전 농기구·낚싯대·씨앗 아이템(`obj_hoe`, `obj_fishing_rod`, `obj_*_seed` 등) | 아이템 카탈로그에 등록되어 있고 개발자 메뉴·야생 경작에서 쓰이므로 남겼습니다. |
| `fishing_new_state`, `fishing_busy`, `scr_fishing_rod_profiles` | 여러 곳(조작 안내, 건축, 손에 든 도구 그리기)이 `fishing.state`를 확인하므로 상태 구조만 남겼습니다. 이제 항상 "idle"입니다. |
| `terrain_family`, `inventory_bag_maxed` | 호출은 없지만 일반 보조 함수라서 남겼습니다. |
| `ts_all` 타일셋 | `rm_survival`의 "Tiles" 레이어가 사용합니다. |
| 이번 작업 전부터 어디서도 쓰지 않던 리소스: `obj_GreenSLime_core`, `obj_restaurant_door`, `obj_terrain_decor`, `obj_title`, `spr_GreenSlime_core`, `spr_HUD`, `spr_side_shade`, `ts_side_shade` | 메인필드 전용이라는 근거가 없어서 남겼습니다. |
| `output/backup_before_perf`, `output/backup_before_wild_time` | 예전 코드 백업 폴더라 삭제 리소스 이름이 남아 있지만 프로젝트 리소스가 아니므로 그대로 두었습니다. |

## 5. 검사 결과

- 남은 모든 `.gml`, `.yy`, `.yyp`, `.resource_order`에서 삭제한 리소스 15개의 이름이 0건입니다(`output/` 백업 폴더 제외).
- 지운 함수 90개를 부르는 곳이 남아 있지 않습니다.
- `.yyp`(316개 경로)와 `.resource_order`(173개 경로)가 가리키는 파일이 모두 있습니다. 두 파일 모두 JSON으로 읽힙니다(GameMaker식 끝 쉼표 허용).
- Igor(런타임 2026.1.1.30) 컴파일: 스크립트·룸·오브젝트 컴파일과 최종 컴파일이 오류 없이 끝났습니다(룸 3개, 오브젝트 102개). zip 포장 단계는 출력 파일 이름 인자 문제로 실패했지만 컴파일 결과와는 관계없습니다.
- 게임을 직접 실행해서 플레이해 보지는 않았습니다. IDE에서 새 게임 → 야생 → 야생 식당 → 저장/불러오기를 한 번 확인하세요.

## 6. 추가 삭제: 예전 농기구 (2026-12-10)

이름에 wooden이 붙지 않은 예전 농기구를 삭제했습니다. wooden이 붙은 아이템(나무 괭이·삽·물뿌리개·도끼·곡괭이·낚싯대·검 등)은 그대로 두었습니다.

### 삭제한 리소스 (10)
- 오브젝트 5개: `obj_hoe`, `obj_shovel`, `obj_sickle`, `obj_watering_can`, `obj_fishing_rod`
- 스프라이트 5개: `spr_hoe`, `spr_shovel`, `spr_sickle`, `spr_watering_can`, `spr_fishing_rod`
- 이름에 wooden이 없는 도끼·곡괭이는 원래 프로젝트에 없었습니다.

### 함께 지운 코드
- 아이템 정의: 괭이·물뿌리개·삽·낫·낚싯대 × 나무~티타늄 5단계(kind "tool", 25개)를 더 이상 등록하지 않습니다(`scr_inventory`, `scr_item_book_catalog`, `scr_market_entries`).
- 시작 지급 농기구(`inventory_grant_starter_tools`), 같은 종류 도구 정리, 도구 범위(`area_level`, Shift+휠)를 지웠습니다.
- 손에 든 도구 자세(`terrain_held_tool_pose`)를 지웠습니다. 손에 든 아이템은 모두 같은 방식으로 그립니다.
- 예전 낚시 상태(`fishing_new_state`, `fishing_busy`, 낚싯대 성능표 `scr_fishing_rod_profiles`, 시간 제한 `scr_fishing_time_limits`)를 지웠습니다. 예전 낚싯대가 없어져 더 이상 쓰이지 않습니다.
- 예전 낚싯대 판별(`placeable_holding_rod`, 야생 컨트롤러의 `holding_rod`)을 지웠습니다. 나무 낚싯대는 `scr_wild_fishing`이 따로 처리하므로 영향이 없습니다.
- 물 담기 아이템 판별은 `water_capacity`가 있는 아이템(나무 물뿌리개)만 확인하도록 줄였습니다.
- 예전 도감 화면의 "농기구" 탭을 지웠습니다.
- 개발자 메뉴: "장비 단계", "모든 농기구 교체", "낚싯대 티타늄으로" 항목을 지웠습니다. "나무 낚싯대 지급"은 나무 낚싯대(`obj_wooden_fishing_rod`)를 지급하도록 바꿨습니다. "물뿌리개 충전"은 나무 물뿌리개를 채웁니다.

### 저장 호환
- 예전 저장 파일의 `hoe_wood` 같은 도구 아이템은 정의가 없으므로 불러올 때 건너뜁니다. 저장에 남은 `area_level` 값은 읽지 않습니다.

### 애매해서 남긴 항목
- `obj_pot`, `obj_pan`, `obj_mortar`, `obj_plate`, `obj_board`: 이번 작업 전부터 코드에서 이름으로 참조되지 않는 조리도구 오브젝트입니다. 메인필드 전용이라는 근거가 없고 야생 조리에 쓰일 수 있어서 남겼습니다.
- `obj_inventory_expansion`(가방 확장): 상점 목록의 tool 탭에 있지만 농기구가 아니고 인벤토리가 사용하므로 남겼습니다.

### 검사 결과
- 삭제한 이름 10개, 지운 함수 이름이 남은 `.gml`/`.yy`/`.yyp`/`.resource_order`에서 0건입니다.
- `.yyp`와 `.resource_order`는 JSON으로 읽히고 가리키는 경로가 모두 있습니다.
- Igor 컴파일이 오류 없이 끝났습니다(룸 3개, 오브젝트 98개, 스프라이트 90개).
