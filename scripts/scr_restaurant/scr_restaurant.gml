/// 야생 식당 (obj_restaurant, rm_restaurant_inside, obj_restaurant_inside).
/// 농장의 예전 식당(obj_restaurant_test, rm_restaurant_test, scr_cooking)과는 따로 도는 새 시스템입니다.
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

// true: spr_restaurant 그림이 아직 비어 있어서 임시 건물 모양을 코드로 그립니다.
// spr_restaurant를 그리고 나면 false로 바꾸세요 (그림의 아래쪽 가운데가 구역 아래쪽 가운데에 맞춰집니다).
#macro RESTAURANT_PLACEHOLDER_ART false

// ---- 방 이름 / 상태 -----------------------------------------------------------------

/// 맵에서 걸어 다니며 설치·줍기·버리기를 하는 방 (농장, 야생, 식당 안).
function room_is_field()
{
    return room == rm_main || room == rm_survival || room == rm_restaurant_inside;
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
    if (is_undefined(upgrade_next)) { building_message("이미 최대 레벨이에요."); return; }
    var materials = upgrade_next.materials;
    for (var i = 0; i < array_length(materials); i++)
        if (building_item_count(materials[i].id) < materials[i].count)
        {
            building_message("재료가 부족해요.");
            return;
        }
    for (var i = 0; i < array_length(materials); i++) building_take_items(materials[i].id, materials[i].count);
    _area_inst.area.level = restaurant_area_level(_area_inst.area) + 1;
    sfx_play(snd_pickup_item, 0.08);
    building_message("식당을 " + string(_area_inst.area.level) + "레벨로 업그레이드했어요.");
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
        restaurant_exit(_hero);
        return true;
    }
    var building = restaurant_structure_at_door(_hero);
    if (building == noone) return false;
    restaurant_enter(_hero, building);
    return true;
}

function restaurant_enter(_hero, _building)
{
    with (_hero) inventory_close();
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
    // 농장은 주인공 Create가 restaurant_return을 씁니다. 야생은 보관해 둔 방으로 돌아가서
    // 주인공이 문 앞에 그대로 있습니다. 보관된 방이 없으면(새로 만들면) wild_place_at을 씁니다.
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
        || _y1 < RESTAURANT_IN_ROW0 * BUILD_TILE || _y2 > (RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS) * BUILD_TILE;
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
    var left = (RESTAURANT_IN_COL0 - 1) * BUILD_TILE;
    var right = (RESTAURANT_IN_COL0 + RESTAURANT_IN_COLS + 1) * BUILD_TILE;
    var top = (RESTAURANT_IN_ROW0 - 2) * BUILD_TILE;
    var bottom = (RESTAURANT_IN_ROW0 + RESTAURANT_IN_ROWS + 2) * BUILD_TILE;
    var cx = right - left <= _w ? (left + right - _w) * 0.5 : clamp(_x - _w * 0.5, left, right - _w);
    var cy = bottom - top <= _h ? (top + bottom - _h) * 0.5 : clamp(_y - _h * 0.5, top, bottom - _h);
    return { x: round(cx), y: round(cy) };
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
    if (placeable_holding_rod(hero)) return;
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

/// 바닥·벽·문·타일 커서 (obj_restaurant_inside Draw, 모든 오브젝트 아래).
/// 벽은 야생 벽처럼 한 칸 높이로 보입니다: 윗면은 한 칸 위에, 남쪽을 보는 옆면은 자기 칸에 그립니다.
function restaurant_inside_draw(_controller)
{
    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    var c0 = RESTAURANT_IN_COL0;
    var r0 = RESTAURANT_IN_ROW0;
    var c1 = c0 + RESTAURANT_IN_COLS - 1;   // 마지막 바닥 열
    var r1 = r0 + RESTAURANT_IN_ROWS - 1;   // 마지막 바닥 행
    var wall_top = make_color_rgb(150, 140, 135);
    var door_c1 = RESTAURANT_DOOR_COL0 + RESTAURANT_DOOR_COLS - 1;

    // 바닥 (흙 바닥 타일)
    for (var r = r0; r <= r1; r++)
        for (var c = c0; c <= c1; c++)
            restaurant_draw_sheet_cell(spr_dirt_tile, 0, c, r);
    // 위 벽 그림자
    draw_set_color(c_black);
    draw_set_alpha(0.22);
    draw_rectangle(c0 * BUILD_TILE, r0 * BUILD_TILE, (c1 + 1) * BUILD_TILE - 1, r0 * BUILD_TILE + 5, false);
    draw_set_alpha(1);
    // 문 앞 깔개
    draw_set_color(make_color_rgb(120, 52, 40));
    draw_rectangle(RESTAURANT_DOOR_COL0 * BUILD_TILE + 2, r1 * BUILD_TILE + 8, (door_c1 + 1) * BUILD_TILE - 3, (r1 + 1) * BUILD_TILE - 2, false);

    // 위 벽: 옆면(바닥 바로 위 줄), 윗면(그 위 줄)
    for (var c = c0; c <= c1; c++) restaurant_draw_sheet_cell(spr_stone_tile, 48, c, r0 - 1);
    for (var c = c0 - 1; c <= c1 + 1; c++) restaurant_draw_sheet_cell(spr_stone_tile, 0, c, r0 - 2, wall_top);
    // 왼쪽·오른쪽 벽 윗면
    for (var r = r0 - 1; r <= r1 + 1; r++)
    {
        restaurant_draw_sheet_cell(spr_stone_tile, 0, c0 - 1, r, wall_top);
        restaurant_draw_sheet_cell(spr_stone_tile, 0, c1 + 1, r, wall_top);
    }
    // 아래 벽: 윗면(바닥 바로 아래 줄)과 바깥 옆면(그 아래 줄). 문 자리는 비워 둡니다.
    for (var c = c0 - 1; c <= c1 + 1; c++)
    {
        var is_door = c >= RESTAURANT_DOOR_COL0 && c <= door_c1;
        if (!is_door) restaurant_draw_sheet_cell(spr_stone_tile, 0, c, r1 + 1, wall_top);
        restaurant_draw_sheet_cell(spr_stone_tile, 48, c, r1 + 2);
    }
    // 문 (나무 문)
    var dx1 = RESTAURANT_DOOR_COL0 * BUILD_TILE;
    var dx2 = (door_c1 + 1) * BUILD_TILE - 1;
    var dy1 = (r1 + 1) * BUILD_TILE;
    var dy2 = (r1 + 3) * BUILD_TILE - 1;
    draw_set_color(make_color_rgb(54, 34, 22));
    draw_rectangle(dx1, dy1, dx2, dy2, false);
    draw_set_color(make_color_rgb(128, 82, 48));
    draw_rectangle(dx1 + 2, dy1 + 2, dx2 - 2, dy2, false);
    draw_set_color(make_color_rgb(96, 60, 36));
    draw_line(dx1 + BUILD_TILE, dy1 + 2, dx1 + BUILD_TILE, dy2);
    draw_set_color(make_color_rgb(236, 188, 103));
    draw_rectangle(dx1 + BUILD_TILE - 4, dy1 + 18, dx1 + BUILD_TILE - 3, dy1 + 19, false);
    draw_rectangle(dx1 + BUILD_TILE + 2, dy1 + 18, dx1 + BUILD_TILE + 3, dy1 + 19, false);
    draw_set_color(c_white);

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
                gpu_set_fog(true, c_white, 0, 1);
                draw_sprite_ext(spr_restaurant, 0, sx - 1, sy, 1, 1, 0, c_white, 1);
                draw_sprite_ext(spr_restaurant, 0, sx + 1, sy, 1, 1, 0, c_white, 1);
                draw_sprite_ext(spr_restaurant, 0, sx, sy - 1, 1, 1, 0, c_white, 1);
                draw_sprite_ext(spr_restaurant, 0, sx, sy + 1, 1, 1, 0, c_white, 1);
                gpu_set_fog(false, c_white, 0, 1);
            }
            draw_sprite_ext(spr_restaurant, 0, sx, sy, 1, 1, 0, tint, alpha);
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

/// F 안내 상자 (풍차 문과 같은 모양). 바깥 문 앞이나 안쪽 문 앞에 서 있을 때 (obj_main_chr_girl Draw GUI).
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
/// 농장 지도는 집 모양, 야생 지도는 kind "wild_restaurant" 집 모양으로 그립니다.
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
