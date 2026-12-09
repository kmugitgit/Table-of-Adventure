/// 야생 식당 (obj_restaurant, rm_restaurant_inside, obj_restaurant_inside).
///
/// - 식당 설계도(scr_building "restaurant")로 구역을 설치하고, 구역 메뉴(E)에서 재료를 넣어 건설하면
///   구역 자리에 obj_restaurant가 생깁니다. 건설된 구역은 울타리 대신 건물로 보입니다.
/// - 건물 문 앞(구역 아래쪽 가운데)에서 F: 들어가기 (rm_restaurant_inside).
/// - 건물을 고르고 E: 업그레이드 메뉴. 메뉴 안에서 E 업그레이드(재료 소비) / C 이동 / X 철거.
///   철거하면 설계도가 돌아오고, 안에 설치했던 것과 바닥에 떨어진 아이템은 문 앞에 떨어집니다.
/// - 안(rm_restaurant_inside)은 10x10 칸 바닥에 사방이 벽인 방입니다. 야생처럼 걷고, 휘두르고,
///   횃불·작업대·상자 같은 설치 아이템을 놓고 부술 수 있습니다. 설계도는 쓸 수 없습니다.
///   아래 벽 가운데 문 앞에서 F를 누르면 들어왔던 자리로 나갑니다.
/// - 식당마다 안이 따로입니다. 설치 기록·바닥 아이템은 방 이름 대신 "rm_restaurant_inside#<uid>"로
///   저장합니다 (building_room_key).

// ---- 설정 ------------------------------------------------------------------------

// 안쪽 바닥: 10x10칸. 방(100x60칸) 가운데에 놓습니다. 카메라가 넓게 보여도 방이 화면보다 크도록 방을 크게 잡았습니다.
#macro RESTAURANT_IN_COLS 10
#macro RESTAURANT_IN_ROWS 10
#macro RESTAURANT_IN_COL0 45        // 바닥 첫 칸 (열)
#macro RESTAURANT_IN_ROW0 25        // 바닥 첫 칸 (행)
#macro RESTAURANT_DOOR_COL0 49      // 아래 벽 문 (2칸: 49, 50열)
#macro RESTAURANT_DOOR_COLS 2

// true: spr_restaurant 대신 임시 건물 모양을 코드로 그립니다. spr_restaurant를 그렸으니 false입니다.
// false: spr_restaurant 그림의 아래쪽 가운데가 구역 아래쪽 가운데에 맞춰집니다.
#macro RESTAURANT_PLACEHOLDER_ART false

// 식당 안 나무 타일 (spr_wood_tile, 9칸 너비 시트의 칸 번호): 0~46 벽 윗면(47칸 오토타일),
// 48 맨 아래 한 칸 = 벽 옆면이자 바닥 (바닥은 옆면 없이 한 면만 깝니다).
#macro RESTAURANT_WALL_SIDE_CELL 48
#macro RESTAURANT_FLOOR_CELL 48
#macro RESTAURANT_STONE_ROWS 3   // 바닥 맨 위에서부터 돌 벽돌을 까는 줄 수

// ---- 방 이름 / 상태 -----------------------------------------------------------------

/// 맵에서 걸어 다니며 설치·줍기·버리기를 하는 방 (야생, 식당 안).
function room_is_field()
{
    return room == rm_survival || room == rm_restaurant_inside;
}

function restaurant_inside_room()
{
    return room == rm_restaurant_inside;
}

/// 지금 들어와 있는 식당 정보 { uid, return_room, return_x, return_y }, 없으면 undefined.
function restaurant_inside_state()
{
    if (!variable_global_exists("restaurant_inside") || !is_struct(global.restaurant_inside)) return undefined;
    return global.restaurant_inside;
}

/// 설치 기록·바닥 아이템을 나누는 방 이름. 식당 안은 식당마다 "rm_restaurant_inside#<uid>"입니다.
function building_room_key()
{
    var name = room_get_name(room);
    if (room == rm_restaurant_inside)
    {
        var state = restaurant_inside_state();
        if (is_struct(state)) name += "#" + string(state.uid);
    }
    return name;
}

/// "rm_restaurant_inside#3" -> "rm_restaurant_inside" (방이 실제로 있는지 확인할 때).
function building_room_base(_name)
{
    if (!is_string(_name)) return "";
    var p = string_pos("#", _name);
    return p > 0 ? string_copy(_name, 1, p - 1) : _name;
}

function restaurant_inside_key(_uid)
{
    return "rm_restaurant_inside#" + string(_uid);
}

// ---- 건설된 건물 ------------------------------------------------------------------

/// 건설하면 건물이 생기는 구역(설계도에 structure가 있고 built)이면 true.
function building_area_has_structure(_inst)
{
    if (!instance_exists(_inst) || !_inst.placed || !is_struct(_inst.area) || !_inst.area.built) return false;
    var blueprint = building_blueprint(_inst.blueprint_id);
    return !is_undefined(blueprint) && variable_struct_exists(blueprint, "structure");
}

/// 건설된 구역의 식당 번호. 예전 저장처럼 번호가 없으면 새로 붙입니다.
function restaurant_area_uid(_area)
{
    if (variable_struct_exists(_area, "uid") && is_numeric(_area.uid)) return _area.uid;
    var top = 0;
    var areas = building_areas();
    for (var i = 0; i < array_length(areas); i++)
        if (variable_struct_exists(areas[i], "uid") && is_numeric(areas[i].uid)) top = max(top, areas[i].uid);
    _area.uid = top + 1;
    return _area.uid;
}

function restaurant_area_level(_area)
{
    return (variable_struct_exists(_area, "level") && is_numeric(_area.level)) ? max(1, floor(_area.level)) : 1;
}

/// 구역 인스턴스에 건물(obj_restaurant)을 붙입니다. 이미 있으면 그대로 둡니다.
function restaurant_spawn_structure(_area_inst)
{
    if (!building_area_has_structure(_area_inst)) return noone;
    var found = noone;
    with (obj_restaurant) if (area_inst == _area_inst) found = id;
    if (found != noone) return found;
    restaurant_area_uid(_area_inst.area);
    if (!variable_struct_exists(_area_inst.area, "level")) _area_inst.area.level = 1;
    var inst = instance_create_depth(_area_inst.x, _area_inst.y, 0, obj_restaurant, { area_inst: _area_inst });
    restaurant_structure_sync(inst);
    return inst;
}

/// 건물 위치·깊이를 구역에 맞춥니다. x는 구역 가운데, y는 구역 아래쪽 끝(문 줄).
function restaurant_structure_sync(_inst)
{
    with (_inst)
    {
        x = area_inst.x + area_inst.cell_w * BUILD_TILE * 0.5;
        y = area_inst.y + area_inst.cell_h * BUILD_TILE;
        depth = -round(y);
    }
}

/// 건물 문 앞에 서 있으면 그 건물, 아니면 noone. 문은 구역 아래쪽 가운데입니다.
function restaurant_structure_at_door(_hero)
{
    if (_hero == noone || !instance_exists(_hero)) return noone;
    var feet = wild_hero_feet(_hero);
    var moving = building_ui().moving;
    var found = noone;
    with (obj_restaurant)
    {
        if (found != noone || !instance_exists(area_inst) || area_inst == moving) continue;
        var dx = _hero.x - x;
        var dy = feet - y;
        if (abs(dx) <= 12 && dy >= -2 && dy <= 16) found = id;
    }
    return found;
}

/// 다음 업그레이드 정의 { materials }, 최대 레벨이면 undefined.
function restaurant_next_upgrade(_area_inst)
{
    var blueprint = building_blueprint(_area_inst.blueprint_id);
    if (is_undefined(blueprint) || !variable_struct_exists(blueprint, "upgrades")) return undefined;
    var level = restaurant_area_level(_area_inst.area);
    if (level - 1 >= array_length(blueprint.upgrades)) return undefined;
    return blueprint.upgrades[level - 1];
}

/// 업그레이드: 재료를 넣고(소비) 레벨을 1 올립니다.
function restaurant_upgrade(_area_inst)
{
    var upgrade_next = restaurant_next_upgrade(_area_inst);
    if (is_undefined(upgrade_next)) { building_message("최대 레벨입니다."); return; }
    var materials = upgrade_next.materials;
    for (var i = 0; i < array_length(materials); i++)
        if (building_item_count(materials[i].id) < materials[i].count)
        {
            building_message("재료가 부족합니다.");
            return;
        }
    for (var i = 0; i < array_length(materials); i++) building_take_items(materials[i].id, materials[i].count);
    _area_inst.area.level = restaurant_area_level(_area_inst.area) + 1;
    sfx_play(snd_pickup_item, 0.08);
}

/// 철거할 때: 그 식당 안에 설치한 것(상자 내용물 포함)과 바닥 아이템을 문 앞에 떨어뜨립니다.
function restaurant_spill_inside(_area)
{
    if (!variable_struct_exists(_area, "uid")) return;
    var key = restaurant_inside_key(_area.uid);
    var door_x = (_area.col + _area.width * 0.5) * BUILD_TILE;
    var door_y = (_area.row + _area.height) * BUILD_TILE + 6;
    var here = building_room_key();
    var records = placeable_records();
    for (var i = array_length(records) - 1; i >= 0; i--)
    {
        var record = records[i];
        if (record.room_name != key) continue;
        item_drop_create(record.item_id, 1, door_x + random_range(-8, 8), door_y + random_range(0, 6), here);
        furnace_spill(record, door_x, door_y, here);   // 화로 안의 원석·주괴 (scr_furnace)
        if (variable_struct_exists(record, "items") && is_array(record.items))
        {
            var chest_slots = chest_items(record);
            for (var c = 0; c < array_length(chest_slots); c++)
            {
                var stack = chest_slots[c];
                if (is_struct(stack)) item_drop_create(stack.id, stack.quantity, door_x + random_range(-8, 8), door_y + random_range(0, 6), here, stack);
            }
        }
        array_delete(records, i, 1);
    }
    item_drops_initialize();
    for (var i = 0; i < array_length(global.item_drops); i++)
    {
        var drop = global.item_drops[i];
        if (drop.room_name != key) continue;
        drop.room_name = here;
        drop.home_x = door_x + random_range(-8, 8);
        drop.home_y = door_y + random_range(0, 6);
    }
    item_drops_sync();
}

// ---- 들어가기 / 나가기 -------------------------------------------------------------

/// F 키 (obj_main_chr_girl Step): 식당 문 앞이면 들어가고, 식당 안 문 앞이면 나갑니다. 처리했으면 true.
function restaurant_try_door(_hero)
{
    if (restaurant_inside_room())
    {
        if (!restaurant_inside_at_door(_hero)) return false;
        // 영업 중에는 나갈 수 없습니다 (scr_restaurant_service). 메뉴판(M)에서 영업 종료 후 나갈 수 있습니다.
        if (restaurant_service().open)
        {
            building_message("영업 중에는 나갈 수 없습니다. 메뉴판(M)에서 영업을 종료하십시오.");
            return true;
        }
        restaurant_exit(_hero);
        return true;
    }
    var building = restaurant_structure_at_door(_hero);
    if (building == noone) return false;
    restaurant_enter(_hero, building);
    return true;
}

/// 식당 안 기본 배치: 4번째 줄 선반(가장 왼쪽 칸 제외)과 아래 맨 윗줄 배치 (식당마다 처음 들어갈 때 한 번만, area.shelves_done가 저장에 남아서 부수고 나면 다시 생기지 않습니다).
/// 내부 맨 윗줄(1번째 줄)에, 왼쪽에서 3~4번째 칸에 나무 선반 2개, 5~6번째 칸(가운데)에 조리대(2칸),
/// 가장 왼쪽 선반(3번째 칸) 위에 나무 도마. 조리대와 도마는 식당을 지을 때 낸 재료입니다 (scr_building 설계도 재료).
/// 이전 버전(shelves_ver 2, 4번째 줄에 선반을 깐 식당)은 그대로 둡니다. 예전 버전(shelves_ver 1)은 한 줄 위(3번째 줄)에
/// 놓았으므로, 처음 들어갈 때 그 줄의 선반(과 그 위 도마)을 4번째 줄로 내립니다.
#macro RESTAURANT_SHELF_ROW 3
function restaurant_seed_shelves(_area)
{
    var room_name = restaurant_inside_key(restaurant_area_uid(_area));
    var row = RESTAURANT_IN_ROW0 + RESTAURANT_SHELF_ROW;
    var done = variable_struct_exists(_area, "shelves_done") && _area.shelves_done;
    var version = variable_struct_exists(_area, "shelves_ver") && is_numeric(_area.shelves_ver) ? _area.shelves_ver : 1;
    if (done && version >= 2) return;
    _area.shelves_done = true;
    _area.shelves_ver = done ? 2 : 3;
    var records = placeable_records();
    if (done)
    {
        var old_row = RESTAURANT_IN_ROW0 + 2;
        for (var i = 0; i < array_length(records); i++)
        {
            var p = records[i];
            if (p.room_name == room_name && p.row == old_row
                && (p.item_id == "obj_wooden_shelf" || p.item_id == "obj_wood_board")) p.row = row;
        }
        return;
    }
    // 기존 선반: 4번째 줄의 가장 왼쪽 칸만 빼고 모두.
    for (var c = RESTAURANT_IN_COL0 + 1; c < RESTAURANT_IN_COL0 + RESTAURANT_IN_COLS; c++)
        array_push(records, { kind: "placeable", room_name: room_name, item_id: "obj_wooden_shelf", col: c, row: row });
    // 맨 윗줄: 선반 (3, 4)칸, 도마는 (3)칸 선반 위, 조리대는 (5~6)칸. 칸 번호는 1부터 셉니다.
    var top_row = RESTAURANT_IN_ROW0;
    var first_col = RESTAURANT_IN_COL0;
    array_push(records, { kind: "placeable", room_name: room_name, item_id: "obj_wooden_shelf", col: first_col + 2, row: top_row });
    array_push(records, { kind: "placeable", room_name: room_name, item_id: "obj_wooden_shelf", col: first_col + 3, row: top_row });
    array_push(records, { kind: "placeable", room_name: room_name, item_id: "obj_wood_board", col: first_col + 2, row: top_row });
    array_push(records, { kind: "placeable", room_name: room_name, item_id: "obj_cooking_table", col: first_col + 4, row: top_row });
}

function restaurant_enter(_hero, _building)
{
    with (_hero) inventory_close();
    sfx_play(snd_open_door, 0.03);
    restaurant_seed_shelves(_building.area_inst.area);
    global.restaurant_inside = {
        uid: restaurant_area_uid(_building.area_inst.area),
        return_room: room, return_x: _hero.x, return_y: _hero.y
    };
    // 야생은 방을 떠나도 그대로 보관합니다. 나올 때 지도를 다시 깔지 않아 바로 돌아옵니다
    // (restaurant_survival_room_start). 다른 길로 야생에 들어가면 보관한 방을 버리고 새로 만듭니다.
    if (room == rm_survival) room_persistent = true;
    global.restaurant_resume_survival = false;
    room_goto(rm_restaurant_inside);
}

function restaurant_exit(_hero)
{
    with (_hero) inventory_close();
    sfx_play(snd_open_door, 0.03);
    var state = restaurant_inside_state();
    var destination = rm_survival;
    var px = _hero.x;
    var py = _hero.y;
    if (is_struct(state) && room_exists(state.return_room) && state.return_room != rm_restaurant_inside)
    {
        destination = state.return_room;
        px = state.return_x;
        py = state.return_y;
    }
    global.restaurant_inside = undefined;
    // 보관해 둔 야생 방으로 돌아가면 주인공이 문 앞에 그대로 있습니다. 보관된 방이 없으면(새로 만들면) wild_place_at을 씁니다.
    global.restaurant_return = { room_id: destination, x: px, y: py };
    if (destination == rm_survival)
    {
        global.wild_place_at = { x: px, y: py };
        global.restaurant_resume_survival = true;
    }
    room_goto(destination);
}

/// obj_title_menu Room Start 맨 앞에서 부릅니다. 야생 방이 보관된 상태 그대로 다시 열렸을 때:
/// - 식당 문으로 나온 것이면 그대로 이어 씁니다 (카메라·커서·건축 선택만 다시 맞춤). false.
/// - 다른 길(불러오기, 새 게임, 개발자 이동 등)이면 보관한 방을 버리고 처음부터 다시 엽니다. true를
///   돌려주면 Room Start의 나머지(불러오기 적용)는 다시 열린 방에서 합니다.
function restaurant_survival_room_start()
{
    var expected = variable_global_exists("restaurant_resume_survival") && global.restaurant_resume_survival;
    global.restaurant_resume_survival = false;
    if (room != rm_survival) return false;
    // 새로 만든 야생은 컨트롤러가 지도를 만드는 중(wild_job이 있음)입니다. 보관된 방은 이미 다 만들어져 있습니다.
    var resumed = false;
    with (obj_wild_controller) if (is_undefined(wild_job)) resumed = true;
    if (!resumed) { global.restaurant_survival_restarted = false; return false; }
    room_persistent = false;   // 다음에 떠나면 보통처럼 버립니다.
    // 한 번 다시 열었는데도 보관된 방이 또 열리면(혹시 모를 무한 반복 방지) 그대로 씁니다.
    var restarted = variable_global_exists("restaurant_survival_restarted") && global.restaurant_survival_restarted;
    if (!expected && !restarted)
    {
        global.restaurant_survival_restarted = true;
        room_restart();
        return true;
    }
    global.restaurant_survival_restarted = false;
    global.restaurant_return = undefined;
    global.wild_place_at = undefined;
    building_ui_reset();
    placeable_ui().target = noone;
    with (obj_main_chr_girl)
    {
        if (view_enabled && view_camera[0] != -1)
        {
            follow_camera = view_camera[0];
            camera_set_update_script(follow_camera, camera_follow_update);
        }
        walk_phase = 0;
        attack_timer = 0;
        inventory_open = false;
    }
    camera_zoom_apply();
    var cursor_layer = layer_get_id("WildSide");
    if (cursor_layer == -1) cursor_layer = layer_get_id("Tiles");
    if (cursor_layer != -1) layer_script_end(cursor_layer, wild_draw_tile_cursor);
    return false;
}

/// 저장할 때 식당 안이면 나가는 자리(바깥 문 앞)로 저장합니다. { room_name, x, y } 또는 undefined.
function restaurant_save_position()
{
    if (!restaurant_inside_room()) return undefined;
    var state = restaurant_inside_state();
    if (!is_struct(state) || !room_exists(state.return_room)) return undefined;
    return { room_name: room_get_name(state.return_room), x: state.return_x, y: state.return_y };
}

// ---- 식당 안 ------------------------------------------------------------------------

function restaurant_inside_floor_cell(_col, _row)
{
    return _col >= RESTAURANT_IN_COL0 && _col < RESTAURANT_IN_COL0 + RESTAURANT_IN_COLS
        && _row >= RESTAURANT_IN_ROW0 && _row < RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS;
}

/// 주인공 발 상자가 바닥 밖(벽)으로 나가면 true (이동 충돌). 식당 안이 아니면 늘 false.
function restaurant_inside_blocks(_x1, _y1, _x2, _y2)
{
    if (!restaurant_inside_room()) return false;
    return _x1 < RESTAURANT_IN_COL0 * BUILD_TILE || _x2 > (RESTAURANT_IN_COL0 + RESTAURANT_IN_COLS) * BUILD_TILE
        || _y1 < RESTAURANT_IN_ROW0 * BUILD_TILE || _y2 > (RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS + 1) * BUILD_TILE;   // 아래 벽 윗면 칸까지 걸어갈 수 있음
}

/// 설치 가능 판정 (building_area_free에서): 모든 칸이 바닥이면 됩니다.
function restaurant_inside_free(_col, _row, _w, _h)
{
    for (var r = _row; r < _row + _h; r++)
        for (var c = _col; c < _col + _w; c++)
            if (!restaurant_inside_floor_cell(c, r)) return false;
    return true;
}

/// 들어올 때 서는 자리 / 문 앞: 아래쪽 바닥 줄, 문 2칸 가운데.
function restaurant_inside_door_point()
{
    return {
        x: (RESTAURANT_DOOR_COL0 + RESTAURANT_DOOR_COLS * 0.5) * BUILD_TILE,
        y: (RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS) * BUILD_TILE - 3
    };
}

function restaurant_inside_at_door(_hero)
{
    if (!restaurant_inside_room() || _hero == noone) return false;
    var feet = wild_hero_feet(_hero);
    return _hero.x >= RESTAURANT_DOOR_COL0 * BUILD_TILE - 4
        && _hero.x <= (RESTAURANT_DOOR_COL0 + RESTAURANT_DOOR_COLS) * BUILD_TILE + 4
        && feet >= (RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS - 1) * BUILD_TILE;
}

/// 손 닿는 칸 (야생 wild_harvest_target과 같은 규칙, 바닥 안으로 고정). { col, row, x, y, inst: noone }
function restaurant_inside_aim(_hero, _point)
{
    if (is_undefined(_point) || _hero == noone) return undefined;
    var box = wild_hero_reach(_hero);
    var col = clamp(floor(_point.x / BUILD_TILE), max(RESTAURANT_IN_COL0, box.c1), min(RESTAURANT_IN_COL0 + RESTAURANT_IN_COLS - 1, box.c2));
    var row = clamp(floor(_point.y / BUILD_TILE), max(RESTAURANT_IN_ROW0, box.r1), min(RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS - 1, box.r2));
    return { col: col, row: row, x: col * BUILD_TILE, y: row * BUILD_TILE, inst: noone };
}

/// 카메라 위치: 방 안(벽 포함)이 화면보다 작으면 가운데에 두고, 크면(확대) 주인공을 따라가되 벽 밖은 안 보이게.
function restaurant_inside_camera(_x, _y, _w, _h)
{
    // 항상 주인공을 따라갑니다 (방 가장자리 밖은 어두운 배경).
    // 반올림하지 않습니다: 주인공은 소수 위치로 움직이니 카메라도 같은 소수 위치여야 대각선에서 떨리지 않습니다.
    return { x: clamp(_x - _w * 0.5, 0, max(0, room_width - _w)), y: clamp(_y - _h * 0.5, 0, max(0, room_height - _h)) };
}

/// obj_restaurant_inside Step: 야생 컨트롤러처럼 손이 닿는 칸을 고르고, 왼쪽 버튼으로 휘두릅니다.
/// 설치한 것을 부수는 것은 placeable_step(scr_building)이 같은 칸으로 합니다.
function restaurant_inside_step(_controller)
{
    var dt = min(delta_time / 1000000, 0.05);
    with (_controller)
    {
        if (swing_timer > 0) swing_timer = max(0, swing_timer - dt);
        hover = undefined;
    }
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero == noone || player_is_dead() || hero.inventory_open) return;
    if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) return;
    if (variable_global_exists("developer") && global.developer.open) return;
    if (building_blocks_attack(hero)) return;
    var over_hotbar = false;
    with (hero)
    {
        var layout = inventory_layout();
        over_hotbar = point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
            layout.x, layout.y, layout.x + layout.width * layout.scale, layout.y + layout.height * layout.scale);
    }
    if (over_hotbar) return;
    var point = wild_pointer_room();
    if (is_undefined(point)) return;
    _controller.hover = restaurant_inside_aim(hero, point);
    if (mouse_check_button(mb_left) && _controller.swing_timer <= 0)
    {
        var dx = point.x - hero.x;
        var dy = point.y - hero.y;
        if (abs(dx) >= abs(dy)) hero.facing = dx >= 0 ? HeroFacing.Right : HeroFacing.Left;
        else hero.facing = dy >= 0 ? HeroFacing.Down : HeroFacing.Up;
        hero.start_attack();
        _controller.swing_timer = wild_harvest_rules().swing_seconds;
    }
}

/// 한 칸 그리기: 타일 시트(spr_stone_tile 등, 9칸 너비)의 _cell번 칸.
function restaurant_draw_sheet_cell(_sprite, _cell, _col, _row, _colour = c_white)
{
    var sheet = wild_sheet_tile(_cell);
    var sx = (sheet mod 9) * BUILD_TILE;
    var sy = (sheet div 9) * BUILD_TILE;
    draw_sprite_part_ext(_sprite, 0, sx, sy, BUILD_TILE, BUILD_TILE, _col * BUILD_TILE, _row * BUILD_TILE, 1, 1, _colour, 1);
}

/// 바닥 한 칸: 벽(세로 널빤지)과 구분되도록 90도 돌려서 가로 널빤지로 깝니다.
function restaurant_draw_floor_cell(_col, _row)
{
    // 맨 위 3줄은 돌 벽돌 바닥(spr_stone_brick_tile, 16x16 한 장).
    if (_row < RESTAURANT_IN_ROW0 + RESTAURANT_STONE_ROWS)
    {
        draw_sprite(spr_stone_brick_tile, 0, _col * BUILD_TILE + sprite_get_xoffset(spr_stone_brick_tile),
            _row * BUILD_TILE + sprite_get_yoffset(spr_stone_brick_tile));
        return;
    }
    var sheet = wild_sheet_tile(RESTAURANT_FLOOR_CELL);
    draw_sprite_general(spr_wood_tile, 0, (sheet mod 9) * BUILD_TILE, (sheet div 9) * BUILD_TILE, BUILD_TILE, BUILD_TILE,
        _col * BUILD_TILE, (_row + 1) * BUILD_TILE, 1, 1, 90, c_white, c_white, c_white, c_white, 1);
}

/// 벽 칸: 바닥을 둘러싼 한 줄. 아래 벽은 바닥에서 한 칸 띄운 줄(바로 아래 줄은 그 벽의 윗면이 덮음)이고,
/// 문 자리는 비웁니다. 왼쪽·오른쪽 벽은 위 벽부터 아래 벽까지 이어집니다.
function restaurant_inside_wall_cell(_col, _row)
{
    var c0 = RESTAURANT_IN_COL0 - 1;
    var c1 = RESTAURANT_IN_COL0 + RESTAURANT_IN_COLS;
    var r0 = RESTAURANT_IN_ROW0 - 1;
    var r1 = RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS + 1;
    if (_col < c0 || _col > c1 || _row < r0 || _row > r1) return false;
    if (_col == c0 || _col == c1 || _row == r0) return true;
    if (_row == r1) return _col < RESTAURANT_DOOR_COL0 || _col >= RESTAURANT_DOOR_COL0 + RESTAURANT_DOOR_COLS;
    return false;
}

/// 벽 칸의 8방향 오토타일 번호 (칸 번호 0~46).
function restaurant_inside_wall_tile(_c, _r)
{
    var n = restaurant_inside_wall_cell(_c, _r - 1);
    var e = restaurant_inside_wall_cell(_c + 1, _r);
    var so = restaurant_inside_wall_cell(_c, _r + 1);
    var w = restaurant_inside_wall_cell(_c - 1, _r);
    var mask = (n ? 1 : 0) | (e ? 4 : 0) | (so ? 16 : 0) | (w ? 64 : 0);
    if (n && e && restaurant_inside_wall_cell(_c + 1, _r - 1)) mask |= 2;
    if (e && so && restaurant_inside_wall_cell(_c + 1, _r + 1)) mask |= 8;
    if (so && w && restaurant_inside_wall_cell(_c - 1, _r + 1)) mask |= 32;
    if (w && n && restaurant_inside_wall_cell(_c - 1, _r - 1)) mask |= 128;
    terrain_autotile_initialize();
    return global.terrain_autotile_lookup[mask];
}

/// 벽 한 칸: 옆면(아래가 벽이 아닐 때, 자기 칸)과 윗면(한 칸 위)을 그립니다.
function restaurant_inside_draw_wall_cell(_c, _r)
{
    if (!restaurant_inside_wall_cell(_c, _r)) return;
    if (!restaurant_inside_wall_cell(_c, _r + 1))
    {
        restaurant_draw_sheet_cell(spr_wood_tile, RESTAURANT_WALL_SIDE_CELL, _c, _r);
        // 옆면은 바닥과 같은 널빤지라 구분되도록 한 톤 어둡게(통으로), 윗면과 맞닿는 위쪽 3픽셀만 한 단계 더 어둡게.
        // draw_rectangle은 맨 아래·오른쪽 1픽셀이 빠지므로, 같은 타일을 어두운 색 안개로 다시 그려 딱 맞게 덮습니다.
        var shade_sheet = wild_sheet_tile(RESTAURANT_WALL_SIDE_CELL);
        var shade_x = (shade_sheet mod 9) * BUILD_TILE;
        var shade_y = (shade_sheet div 9) * BUILD_TILE;
        gpu_set_fog(true, make_color_rgb(20, 10, 4), 0, 1);
        draw_sprite_part_ext(spr_wood_tile, 0, shade_x, shade_y, BUILD_TILE, BUILD_TILE, _c * BUILD_TILE, _r * BUILD_TILE, 1, 1, c_white, 0.30);
        draw_sprite_part_ext(spr_wood_tile, 0, shade_x, shade_y, BUILD_TILE, 3, _c * BUILD_TILE, _r * BUILD_TILE, 1, 1, c_white, 0.22);
        gpu_set_fog(false, c_white, 0, 1);
        draw_set_color(c_white);
    }
    restaurant_draw_sheet_cell(spr_wood_tile, restaurant_inside_wall_tile(_c, _r), _c, _r - 1);
}

/// 아래 벽의 문 (spr_restaurant_door): 문 자리 가운데에, 아래 벽 옆면 줄의 맨 아래에 맞춰 그립니다.
function restaurant_inside_draw_door()
{
    var bottom = (RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS + 2) * BUILD_TILE;
    var centre = (RESTAURANT_DOOR_COL0 + RESTAURANT_DOOR_COLS * 0.5) * BUILD_TILE;
    draw_sprite(spr_restaurant_door, 0, centre, bottom - sprite_get_height(spr_restaurant_door) + sprite_get_yoffset(spr_restaurant_door));
}

/// 주인공 Draw 끝: 문은 항상 주인공보다 앞에 그립니다. 바닥 아래 줄(아래 벽 윗면 칸)까지 내려가면
/// 아래 벽(윗면·옆면)도 주인공 위에 다시 그려서, 발 그림자가 윗면과 옆면 사이에 비치지 않게 합니다.
function restaurant_inside_draw_cover(_hero)
{
    if (!restaurant_inside_room()) return;
    var floor_bottom = (RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS) * BUILD_TILE;
    if (wild_hero_feet(_hero) > floor_bottom)
    {
        var wall_row = RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS + 1;
        for (var c = RESTAURANT_IN_COL0 - 1; c <= RESTAURANT_IN_COL0 + RESTAURANT_IN_COLS; c++)
            restaurant_inside_draw_wall_cell(c, wall_row);
    }
    restaurant_inside_draw_door();
}

/// 바닥·벽·문·타일 커서 (obj_restaurant_inside Draw, 모든 오브젝트 아래).
/// 벽은 야생 벽처럼 한 칸 높이로 보입니다: 윗면은 한 칸 위에, 남쪽을 보는 옆면은 자기 칸에 그립니다.
function restaurant_inside_draw(_controller)
{
    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    var c0 = RESTAURANT_IN_COL0;
    var r0 = RESTAURANT_IN_ROW0;
    var door_c1 = RESTAURANT_DOOR_COL0 + RESTAURANT_DOOR_COLS - 1;
    var c1 = c0 + RESTAURANT_IN_COLS - 1;   // 마지막 바닥 열
    var r1 = r0 + RESTAURANT_IN_ROWS - 1;   // 마지막 바닥 행

    // 바닥: spr_wood_tile 맨 아래 한 칸을 깔기만 합니다 (양탄자처럼 얹는 바닥이라 옆면 없음).
    for (var r = r0; r <= r1; r++)
        for (var c = c0; c <= c1; c++)
            restaurant_draw_floor_cell(c, r);
    // 문 앞 깔개
    draw_set_color(make_color_rgb(120, 52, 40));
    draw_rectangle(RESTAURANT_DOOR_COL0 * BUILD_TILE + 2, r1 * BUILD_TILE + 8, (door_c1 + 1) * BUILD_TILE - 3, (r1 + 1) * BUILD_TILE - 2, false);

    // 나무 벽 (spr_wood_tile): 야생 벽처럼 한 칸 높이입니다. 벽 칸의 윗면(47칸 오토타일)은 한 칸 위에,
    // 아래가 벽이 아닌 칸은 자기 칸에 옆면(맨 아래 한 칸)을 그립니다.
    for (var r = r0 - 1; r <= r1 + 2; r++)
        for (var c = c0 - 1; c <= c1 + 1; c++)
        {
            restaurant_inside_draw_wall_cell(c, r);
        }
    restaurant_inside_draw_door();

    // 타일 커서 (야생과 같은 커서). 건축 구역을 고르거나 설치 아이템을 들면 숨깁니다.
    var hover = _controller.hover;
    if (!is_undefined(hover) && !building_hides_tile_cursor())
        draw_sprite_stretched(spr_tile_select, 0, hover.x, hover.y, BUILD_TILE, BUILD_TILE);
    gpu_set_texfilter(previous_filter);
}

// ---- 건물 그리기 ------------------------------------------------------------------

/// obj_restaurant Draw. 고르면 흰 테두리, 이동 중이면 반투명(놓을 수 없으면 붉게).
function restaurant_structure_draw(_inst)
{
    with (_inst)
    {
        if (!instance_exists(area_inst)) return;
        var ui = building_ui();
        var moving = ui.moving == area_inst;
        var selected = !moving && (ui.selected == area_inst || ui.menu == area_inst);
        var alpha = moving ? 0.6 : 1;
        var tint = (moving && area_inst.build_state == BUILD_FRAME_BLOCKED) ? make_color_rgb(255, 120, 110) : c_white;
        var w = area_inst.cell_w * BUILD_TILE;
        var left = x - w * 0.5;
        var previous_filter = gpu_get_texfilter();
        gpu_set_texfilter(false);
        draw_ground_shadow(x, y - 1, w * 0.5, 3);
        if (RESTAURANT_PLACEHOLDER_ART) restaurant_draw_placeholder(left, y, w, selected, alpha, tint);
        else if (sprite_exists(spr_restaurant))
        {
            var sx = x - sprite_get_width(spr_restaurant) * 0.5 + sprite_get_xoffset(spr_restaurant);
            var sy = y - sprite_get_height(spr_restaurant) + sprite_get_yoffset(spr_restaurant);
            if (selected)
            {
                outline_request_sprite(spr_restaurant, 0, sx, sy, 1, 1);
            }
            var see_hole = see_through_begin(depth);   // 주인공이 건물 뒤에 가려지면 둘레만 투명하게 (scr_see_through)
            draw_sprite_ext(spr_restaurant, 0, sx, sy, 1, 1, 0, tint, alpha);
            see_through_end(see_hole);
        }
        gpu_set_texfilter(previous_filter);
    }
}

/// 임시 건물 그림 (spr_restaurant를 그리기 전까지). 구역 너비만큼의 나무 벽, 지붕, 문, 간판.
function restaurant_draw_placeholder(_left, _bottom, _w, _selected, _alpha, _tint)
{
    var right = _left + _w - 1;
    var wall_top = _bottom - 34;
    var roof_top = wall_top - 22;
    var cx = _left + _w * 0.5;
    draw_set_alpha(_alpha);
    if (_selected)
    {
        draw_set_color(c_white);
        draw_rectangle(_left - 1, wall_top - 1, right + 1, _bottom, false);
        draw_triangle(_left - 5, wall_top + 1, right + 5, wall_top + 1, cx, roof_top - 2, false);
    }
    // 벽
    draw_set_color(merge_color(make_color_rgb(150, 98, 58), _tint, 0.35));
    draw_rectangle(_left, wall_top, right, _bottom - 1, false);
    draw_set_color(make_color_rgb(112, 72, 42));
    for (var yy = wall_top + 6; yy < _bottom - 1; yy += 6) draw_line(_left, yy, right, yy);
    // 지붕
    draw_set_color(merge_color(make_color_rgb(176, 72, 52), _tint, 0.35));
    draw_triangle(_left - 4, wall_top + 1, right + 4, wall_top + 1, cx, roof_top, false);
    draw_set_color(make_color_rgb(120, 46, 36));
    draw_line(_left - 4, wall_top + 1, right + 4, wall_top + 1);
    // 창문
    draw_set_color(make_color_rgb(255, 214, 140));
    draw_rectangle(_left + 8, wall_top + 8, _left + 19, wall_top + 17, false);
    draw_rectangle(right - 19, wall_top + 8, right - 8, wall_top + 17, false);
    // 문
    draw_set_color(make_color_rgb(54, 34, 22));
    draw_rectangle(cx - 8, _bottom - 20, cx + 7, _bottom - 1, false);
    draw_set_color(make_color_rgb(128, 82, 48));
    draw_rectangle(cx - 6, _bottom - 18, cx + 5, _bottom - 1, false);
    // 간판
    draw_set_color(make_color_rgb(236, 188, 103));
    draw_rectangle(cx - 12, wall_top - 6, cx + 11, wall_top + 2, false);
    draw_set_color(make_color_rgb(65, 44, 33));
    draw_rectangle(cx - 10, wall_top - 4, cx + 9, wall_top, false);
    draw_set_alpha(1);
    draw_set_color(c_white);
}

/// F 안내 상자. 바깥 문 앞이나 안쪽 문 앞에 서 있을 때 (obj_main_chr_girl Draw GUI).
function restaurant_draw_door_hint(_hero)
{
    if (_hero.inventory_open || view_camera[0] == -1) return;
    if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) return;
    var anchor = undefined;
    if (restaurant_inside_room())
    {
        if (restaurant_inside_at_door(_hero))
        {
            var door = restaurant_inside_door_point();
            anchor = { x: door.x, y: door.y - 40 };
        }
    }
    else
    {
        var building = restaurant_structure_at_door(_hero);
        if (building != noone) anchor = { x: building.x, y: building.y - 46 };
    }
    if (is_undefined(anchor)) return;
    var point = building_room_to_gui(anchor.x, anchor.y);
    var size = _hero.interaction_key_size;
    var left = round(point.x - size * 0.5);
    var top = round(point.y - size);
    var old_colour = draw_get_color();
    var old_font = draw_get_font();
    var old_h = draw_get_halign();
    var old_v = draw_get_valign();
    draw_set_font(_hero.inventory_font);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_color(make_color_rgb(49, 35, 24));
    draw_rectangle(left, top, left + size, top + size, false);
    draw_set_color(make_color_rgb(250, 222, 163));
    draw_rectangle(left, top, left + size, top + size, true);
    ui_draw_text_smooth(left + _hero.interaction_key_x, top + _hero.interaction_key_y, "F",
        _hero.interaction_key_scale, _hero.interaction_key_scale, 0);
    draw_set_color(old_colour);
    draw_set_font(old_font);
    draw_set_halign(old_h);
    draw_set_valign(old_v);
}

// ---- 지도 표시 ----------------------------------------------------------------------

/// 지도 표식 (minimap_landmarks에서 부름): 이 방에 설치한 식당 설계도 구역마다 하나.
/// 건설 전은 "식당 (건설 전)", 건설 후는 "식당 Lv.N". 위치는 구역 아래쪽 가운데(문)입니다.
/// 야생 지도는 kind "wild_restaurant" 집 모양으로 그립니다.
function restaurant_map_landmarks(_map)
{
    var result = [];
    if (_map == -1 || room == rm_restaurant_inside) return result;
    var tw = tilemap_get_tile_width(_map);
    var th = tilemap_get_tile_height(_map);
    var areas = building_areas();
    var key = building_room_key();
    for (var i = 0; i < array_length(areas); i++)
    {
        var area = areas[i];
        if (area.room_name != key) continue;
        var blueprint = building_blueprint(area.blueprint_id);
        if (is_undefined(blueprint) || !variable_struct_exists(blueprint, "structure")) continue;
        var door_x = (area.col + area.width * 0.5) * BUILD_TILE;
        var door_y = (area.row + area.height) * BUILD_TILE;
        // 이동 중이면 지금 옮기는 자리 대신 원래 자리(기록)에 표시됩니다.
        array_push(result, {
            col: (door_x - tilemap_get_x(_map)) / tw, row: (door_y - tilemap_get_y(_map)) / th,
            kind: room == rm_survival ? "wild_restaurant" : "restaurant",
            name: area.built ? blueprint.structure_name + " Lv." + string(restaurant_area_level(area)) : blueprint.structure_name + " (건설 전)",
            colour: area.built ? make_color_rgb(224, 105, 78) : make_color_rgb(150, 128, 104)
        });
    }
    return result;
}

/// 건물 그림의 높이 (메뉴를 지붕 위에 띄울 때 씀).
function restaurant_structure_height()
{
    if (RESTAURANT_PLACEHOLDER_ART || !sprite_exists(spr_restaurant)) return 58;
    return sprite_get_height(spr_restaurant);
}
