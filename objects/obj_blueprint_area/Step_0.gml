// 설치된 구역은 가만히 있습니다. 미리보기 인스턴스(placed = false)는 방마다 하나 있어서
// 설계도 미리보기, 설치된 구역 선택과 E 메뉴, 이동을 맡습니다 (scr_building).
if (placed) exit;
preview_shown = false;
// 설치·이동한 클릭은 버튼을 뗄 때까지 공격과 다음 설치를 막습니다 (building_blocks_attack).
if (!mouse_check_button(mb_left)) global.build_click_block = false;

var ui = building_ui();
if (ui.menu != noone && !instance_exists(ui.menu)) ui.menu = noone;
if (ui.moving != noone && !instance_exists(ui.moving)) ui.moving = noone;

var hero = instance_find(obj_main_chr_girl, 0);
var allowed = hero != noone && building_preview_allowed(hero);
// 횃불·작업대 설치와 부수기 (scr_building 아래쪽 "설치 아이템")
placeable_step(hero, allowed);

// 이동 중이면 그것만 합니다.
if (ui.moving != noone)
{
    ui.selected = noone;
    ui.menu = noone;
    building_move_step(hero, allowed);
    exit;
}

var held = building_held_blueprint(hero);
if (is_undefined(held))
{
    building_select_step(hero, allowed);
    exit;
}
ui.selected = noone;
ui.menu = noone;
if (!allowed) exit;
// 식당 안에서는 설계도를 쓸 수 없습니다 (scr_restaurant).
if (restaurant_inside_room())
{
    if (mouse_check_button_pressed(mb_right)) building_message("식당 안에서는 설계도를 쓸 수 없어요.");
    exit;
}
var blueprint = building_blueprint(held.blueprint_id);
if (is_undefined(blueprint)) exit;
var point = wild_pointer_room();
if (is_undefined(point)) exit;

// 크기는 설계도마다 다릅니다. 마우스가 구역 가운데에 오도록 16px 칸에 맞춥니다.
blueprint_id = held.blueprint_id;
cell_w = blueprint.width;
cell_h = blueprint.height;
cell_col = round(point.x / BUILD_TILE - cell_w / 2);
cell_row = round(point.y / BUILD_TILE - cell_h / 2);
x = cell_col * BUILD_TILE;
y = cell_row * BUILD_TILE;

var can_place = building_area_free(cell_col, cell_row, cell_w, cell_h);
build_state = can_place ? BUILD_FRAME_OK : BUILD_FRAME_BLOCKED;
preview_shown = true;

// 설치는 오른쪽 클릭 (횃불·작업대와 같음).
if (can_place && mouse_check_button_pressed(mb_right))
{
    building_place(hero, held, cell_col, cell_row, cell_w, cell_h);
    preview_shown = false;
}
