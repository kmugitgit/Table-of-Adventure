/// 설계도와 건축 구역 (obj_blueprint, obj_blueprint_area).
///
/// - 설계도는 obj_blueprint 하나로 여러 종류를 씁니다. 인벤토리 아이템 id가 "blueprint_<종류>"이고,
///   종류별 이름·크기·아이콘 프레임은 building_blueprints()에 있습니다. (도구가 obj_hoe 하나로
///   "hoe_wood", "hoe_iron"...을 쓰는 것과 같은 방식)
/// - 설계도를 손에 들면 obj_blueprint_area 미리보기가 마우스를 따라 16px 칸에 맞춰 움직입니다.
///   구역은 spr_blueprint_area(울타리)로 그리고, 미리보기·이동 중에는 그 위에 spr_build_area를 덮습니다:
///   설치 불가능: spr_build_area 1번 프레임(index 0, 빨강) / 가능: 2번 프레임(index 1, 초록).
///   오른쪽 클릭으로 설치하면 울타리만 남고 설계도 1장을 씁니다. 이동한 구역을 놓을 때도 오른쪽 클릭입니다.
/// - 설치할 수 있는 곳은 주인공 기본 사거리의 2배 안입니다 (building_in_reach, 구역이 조금이라도 걸치면 됨).
/// - spr_blueprint_area는 48x48을 16px씩 3x3(9조각)으로 나눈 나인슬라이스입니다. 모서리는 그대로,
///   변과 가운데는 칸 수만큼 반복해서 그립니다(픽셀이 늘어나지 않게).
/// - spr_build_area는 테두리 1px + 반투명 채우기라서 칸 크기에 맞춰 늘려 그립니다 (횃불·작업대 설치에도 씀).
/// - 설치 불가: 물, 벽(절벽 윗면·옆면 포함), 나무·돌·덤불(그루터기 포함), 다른 건축 구역,
///   농장의 풍차·식당·작물. 맵 밖이나 빈 타일도 불가입니다.
/// - 설치된 구역은 global.build_areas에 저장되어 방을 다시 들어오거나 저장/불러오기 해도 유지됩니다.
/// - 설치된 구역도 오브젝트처럼 타일 커서로 고릅니다: 고르면 흰 테두리가 생기고 타일 커서는 숨습니다.
///   고른 상태에서 E를 누르면 전용 메뉴가 열립니다: 제거(X) / 이동(C) / 건설(E, 필요 재료 표시).
///   제거하면 설계도가 인벤토리로 돌아오고, 이동은 C를 한 번 더 누르면 취소됩니다.
///   건설은 지금은 재료만 소비합니다 (건설됨 표시만 남김).
/// - 미리보기 인스턴스(placed = false)가 방마다 하나 있어서 선택·메뉴·이동을 맡고 메뉴도 그립니다.

#macro BUILD_TILE 16
// 구역 인스턴스의 build_state에 담는 상태 (스프라이트 프레임 번호가 아님, building_draw_area 참고).
// spr_blueprint_area는 1프레임이라 image_index에 담으면 0으로 돌아가므로 따로 둡니다.
#macro BUILD_FRAME_PLACED 0    // 설치됨: 울타리(spr_blueprint_area)만
#macro BUILD_FRAME_BLOCKED 1   // 설치 불가: 울타리 + spr_build_area 1번 프레임(빨강)
#macro BUILD_FRAME_OK 2        // 설치 가능: 울타리 + spr_build_area 2번 프레임(초록)
#macro BUILD_OVERLAY_BLOCKED 0 // spr_build_area 프레임: 설치 불가
#macro BUILD_OVERLAY_OK 1      // spr_build_area 프레임: 설치 가능

// ---- 데이터 ---------------------------------------------------------------------

/// 설계도 종류. width/height는 칸(16px) 수입니다. 새 설계도는 여기에 한 줄 추가하면 됩니다.
/// icon_frame: 인벤토리 아이콘 프레임, world_frame: 손에 들거나 땅에 떨어졌을 때 프레임 (spr_blueprint).
function building_blueprints()
{
    static list = {
        restaurant: {
            name: "식당 설계도", width: 6, height: 3,
            icon_frame: 0, world_frame: 1,
            description: "식당을 지을 자리를 정하는 설계도.",
            // 건설에 드는 재료 (인벤토리 아이템 id, 개수)
            materials: [
                { id: "obj_wood", count: 30 },
                { id: "obj_stone", count: 15 }
            ],
            // 건설하면 생기는 건물 (scr_restaurant). 건물이 있는 구역은 E 메뉴가 업그레이드 메뉴가 됩니다.
            structure: "restaurant",
            structure_name: "식당",
            // 업그레이드: n번째 항목이 n레벨 -> n+1레벨에 드는 재료. 항목 수 + 1이 최대 레벨입니다.
            upgrades: [
                { materials: [ { id: "obj_wood", count: 40 }, { id: "obj_stone", count: 20 } ] },
                { materials: [ { id: "obj_wood", count: 60 }, { id: "obj_stone", count: 40 } ] }
            ]
        }
    };
    return list;
}

function building_blueprint(_blueprint_id)
{
    var list = building_blueprints();
    return variable_struct_exists(list, _blueprint_id) ? list[$ _blueprint_id] : undefined;
}

function building_item_id(_blueprint_id)
{
    return "blueprint_" + _blueprint_id;
}

/// 설계도 아이템을 인벤토리 정의에 등록합니다 (inventory_initialize에서 호출).
function building_register_items()
{
    var list = building_blueprints();
    var keys = variable_struct_get_names(list);
    for (var i = 0; i < array_length(keys); i++)
    {
        var blueprint = list[$ keys[i]];
        var item_id = building_item_id(keys[i]);
        global.inventory_definitions[$ item_id] = {
            id: item_id, object_id: obj_blueprint, kind: "blueprint", tab: "item",
            blueprint_id: keys[i], name: blueprint.name,
            sprite: spr_blueprint, fixed_sprite: spr_blueprint,
            sprite_frame: blueprint.icon_frame, world_frame: blueprint.world_frame,
            colour: c_white, price: 0, description: blueprint.description
        };
    }
}

/// 새 게임 시작 시 지급하는 설계도.
function building_grant_starter_blueprints()
{
    inventory_stack_add(building_item_id("restaurant"), 1);
}

/// 지금 고른 핫바 칸의 설계도 정의(blueprint_id 포함), 없으면 undefined.
function building_held_blueprint(_hero)
{
    if (_hero == noone || !instance_exists(_hero)) return undefined;
    if (!variable_global_exists("inventory_slots")) return undefined;
    if (_hero.inventory_selected_slot >= array_length(global.inventory_slots)) return undefined;
    var slot = global.inventory_slots[_hero.inventory_selected_slot];
    if (!is_struct(slot)) return undefined;
    var item = inventory_get_item(slot.id);
    if (is_undefined(item) || item.kind != "blueprint") return undefined;
    return item;
}

// ---- 저장 상태 ------------------------------------------------------------------

function building_reset()
{
    global.build_areas = [];
    global.placed_objects = [];
    global.build_click_block = false;
    building_ui_reset();
}

/// 선택·메뉴·이동 상태 (저장하지 않음).
function building_ui()
{
    if (!variable_global_exists("build_ui") || !is_struct(global.build_ui)) building_ui_reset();
    return global.build_ui;
}

function building_ui_reset()
{
    global.build_ui = {
        selected: noone,      // 타일 커서가 가리키는 설치된 구역
        menu: noone,          // E 메뉴가 열린 구역
        moving: noone,        // 이동 중인 구역
        move_col: 0, move_row: 0,   // 이동 전 자리 (취소하면 돌아감)
        message: "", message_time: 0
    };
}

function building_message(_text)
{
    var ui = building_ui();
    ui.message = _text;
    ui.message_time = 2.5;
}

function building_areas()
{
    if (!variable_global_exists("build_areas") || !is_array(global.build_areas)) global.build_areas = [];
    return global.build_areas;
}

/// 저장: 건축 구역과 설치한 아이템(횃불·작업대, kind: "placeable")을 한 목록으로 돌려줍니다.
function building_snapshot()
{
    var result = [];
    var areas = building_areas();
    for (var i = 0; i < array_length(areas); i++) array_push(result, areas[i]);
    var placed = placeable_records();
    for (var i = 0; i < array_length(placed); i++) array_push(result, placeable_save_record(placed[i]));
    return result;
}

function building_restore(_saved)
{
    building_reset();
    if (!is_array(_saved)) return;
    for (var i = 0; i < min(array_length(_saved), 1000); i++)
    {
        var area = _saved[i];
        if (!is_struct(area)) continue;
        if (variable_struct_get(area, "kind") == "placeable")
        {
            placeable_restore_record(area);
            continue;
        }
        var room_name = variable_struct_get(area, "room_name");
        var blueprint_id = variable_struct_get(area, "blueprint_id");
        var col = variable_struct_get(area, "col");
        var row = variable_struct_get(area, "row");
        var width = variable_struct_get(area, "width");
        var height = variable_struct_get(area, "height");
        if (!is_string(room_name) || !is_string(blueprint_id)) continue;
        if (!is_numeric(col) || !is_numeric(row) || !is_numeric(width) || !is_numeric(height)) continue;
        if (col < 0 || row < 0 || width < 1 || height < 1 || width > 64 || height > 64) continue;
        var record = {
            room_name: room_name, blueprint_id: blueprint_id,
            col: floor(col), row: floor(row), width: floor(width), height: floor(height),
            built: variable_struct_get(area, "built") == true
        };
        // 식당 번호(안쪽 방을 나눔)와 업그레이드 레벨 (scr_restaurant)
        var uid = variable_struct_get(area, "uid");
        var level = variable_struct_get(area, "level");
        if (is_numeric(uid) && uid >= 1) record.uid = floor(uid);
        if (is_numeric(level)) record.level = clamp(floor(level), 1, 99);
        if (variable_struct_get(area, "shelves_done") == true) record.shelves_done = true;
        var shelves_ver = variable_struct_get(area, "shelves_ver");
        if (is_numeric(shelves_ver)) record.shelves_ver = floor(shelves_ver);
        // 식당 메뉴판 칸 (메뉴 id, 빈 칸 "") (scr_restaurant_service)
        var menu = variable_struct_get(area, "menu");
        if (is_array(menu))
        {
            record.menu = [];
            for (var m = 0; m < min(array_length(menu), 32); m++)
                array_push(record.menu, (is_string(menu[m]) && !is_undefined(restaurant_menu_entry(menu[m]))) ? menu[m] : "");   // 빈 칸은 ""
        }
        array_push(global.build_areas, record);
    }
}

/// 방에 들어올 때 (obj_main_chr_girl Create): 이 방의 설치된 구역과 미리보기 하나를 만듭니다.
function building_spawn_room()
{
    with (obj_blueprint_area) instance_destroy();
    if (!variable_global_exists("build_click_block")) global.build_click_block = false;
    building_ui_reset();
    if (!room_is_field()) return;
    var areas = building_areas();
    var room_name = building_room_key();
    for (var i = 0; i < array_length(areas); i++)
    {
        var area = areas[i];
        if (area.room_name != room_name) continue;
        var inst = building_create_area(area, true);
        restaurant_spawn_structure(inst);   // 건설된 식당은 건물로 (scr_restaurant)
    }
    placeable_spawn_room();
    // 미리보기는 설계도를 들었을 때만 보입니다. 설치 전이라 벽·오브젝트보다 앞에 그립니다.
    var preview = building_create_area({ room_name: room_name, blueprint_id: "", col: 0, row: 0, width: 1, height: 1, built: false }, false);
    preview.depth = building_front_depth();
}

function building_create_area(_area, _placed)
{
    return instance_create_depth(_area.col * BUILD_TILE, _area.row * BUILD_TILE, building_depth(), obj_blueprint_area, {
        placed: _placed, area: _placed ? _area : undefined, blueprint_id: _area.blueprint_id,
        cell_col: _area.col, cell_row: _area.row, cell_w: _area.width, cell_h: _area.height,
        build_state: _placed ? BUILD_FRAME_PLACED : BUILD_FRAME_BLOCKED,
        preview_shown: false
    });
}

/// 땅 타일 레이어(깊이 93~100)와 타일 커서(obj_tile_select 50) 위, 모든 오브젝트(음수 깊이) 아래.
function building_depth()
{
    return 40;
}

/// 설치 전(설계도 미리보기, 이동 중)에는 벽·나무·돌·주인공보다 앞에 그려서 자리가 가려지지 않게 합니다.
function building_front_depth()
{
    return -15000;   // 야생 맵 맨 아래 줄 벽(-7424)보다 앞, 깊이 한계(±16000) 안
}

// ---- 설치 가능 판정 -----------------------------------------------------------------

/// 칸 영역 [col, col+w) x [row, row+h)에 설치할 수 있으면 true.
/// _ignore: 겹침 검사에서 뺄 구역 기록 (이동 중인 자기 자신).
function building_area_free(_col, _row, _w, _h, _ignore = undefined, _on_shelf = false, _over_hero = false)
{
    if (_col < 0 || _row < 0) return false;
    if ((_col + _w) * BUILD_TILE > room_width || (_row + _h) * BUILD_TILE > room_height) return false;

    // 다른 건축 구역과 겹치면 불가.
    var areas = building_areas();
    var room_name = building_room_key();
    for (var i = 0; i < array_length(areas); i++)
    {
        var a = areas[i];
        if (a.room_name != room_name || a == _ignore) continue;
        if (_col < a.col + a.width && _col + _w > a.col && _row < a.row + a.height && _row + _h > a.row) return false;
    }
    // 설치한 횃불·작업대가 있는 칸도 불가.
    var placed = placeable_records();
    for (var i = 0; i < array_length(placed); i++)
    {
        var p = placed[i];
        if (p.room_name != room_name) continue;
        // _on_shelf(나무 도마): 선반 위에는 놓을 수 있습니다.
        if (_on_shelf && p.item_id == "obj_wooden_shelf") continue;
        if (p.col >= _col && p.col < _col + _w && p.row >= _row && p.row < _row + _h) return false;
    }

    // 주인공이 서 있는 자리(발 상자, 이동 충돌과 같은 크기)에는 설치할 수 없습니다.
    // _over_hero: 길을 막지 않는 설치물(횃불·도마)은 캐릭터와 겹쳐도 놓을 수 있습니다.
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero != noone && !_over_hero)
    {
        var feet = building_hero_feet_box(hero, hero.x, hero.y);
        if (feet.x2 > _col * BUILD_TILE && feet.x1 < (_col + _w) * BUILD_TILE
            && feet.y2 > _row * BUILD_TILE && feet.y1 < (_row + _h) * BUILD_TILE) return false;
    }

    // 슬라임이 서 있는 자리에도 막는 것(건축 구역·작업대 등)을 놓을 수 없습니다 (안에 갇힘). 발 상자는 monster_blocked와 같습니다.
    if (!_over_hero)
    {
        var x1 = _col * BUILD_TILE, y1 = _row * BUILD_TILE;
        var x2 = (_col + _w) * BUILD_TILE, y2 = (_row + _h) * BUILD_TILE;
        var slime_inside = false;
        with (GreenSlime)
        {
            if (slime_inside || dying) continue;
            var feet = monster_feet(id);
            if (x + 5 > x1 && x - 5 < x2 && feet > y1 && feet - 4 < y2) slime_inside = true;
        }
        if (slime_inside) return false;
    }

    // 기본 사거리의 2배 밖에는 설치할 수 없습니다.
    if (hero != noone && !building_in_reach(hero, _col, _row, _w, _h)) return false;

    if (room == rm_survival) return building_area_free_wild(_col, _row, _w, _h);
    if (room == rm_main) return building_area_free_farm(_col, _row, _w, _h);
    if (room == rm_restaurant_inside) return restaurant_inside_free(_col, _row, _w, _h);
    return false;
}

/// 설치 사거리: 기본 사거리(hero_reach_box, 중심에서 24px)의 2배(48px = 1.5칸 더) 안에
/// 구역의 칸이 하나라도 들어오면 true.
#macro BUILD_REACH_MULTIPLIER 2
function building_in_reach(_hero, _col, _row, _w, _h)
{
    var extra_tiles = 24 * (BUILD_REACH_MULTIPLIER - 1) / BUILD_TILE;
    var box = hero_reach_box(_hero.x, wild_hero_feet(_hero), extra_tiles);
    return _col <= box.c2 && _col + _w - 1 >= box.c1 && _row <= box.r2 && _row + _h - 1 >= box.r1;
}

/// 주인공 이동 충돌에 쓰는 발 상자 (obj_main_chr_girl Step과 같은 크기).
function building_hero_feet_box(_hero, _x, _y)
{
    var feet_y = _y + (sprite_get_bbox_bottom(_hero.sprite_index) - sprite_get_yoffset(_hero.sprite_index)) * _hero.image_yscale;
    var half = 6 * abs(_hero.image_xscale);
    return { x1: _x - half, y1: feet_y - 4 * abs(_hero.image_yscale), x2: _x + half, y2: feet_y };
}

/// 설치된 구역이 사각형과 겹치면 true (주인공 이동 충돌). 이동 중인 구역은 빼고 봅니다.
function building_blocks_rect(_x1, _y1, _x2, _y2)
{
    var blocked = false;
    var moving = building_ui().moving;
    with (obj_blueprint_area)
    {
        if (blocked || !placed || id == moving) continue;
        var left = cell_col * BUILD_TILE;
        var top = cell_row * BUILD_TILE;
        if (_x2 > left && _x1 < left + cell_w * BUILD_TILE && _y2 > top && _y1 < top + cell_h * BUILD_TILE) blocked = true;
    }
    if (!blocked) blocked = placeable_blocks_rect(_x1, _y1, _x2, _y2);
    return blocked;
}

/// 야생: 물·벽은 지형 정보(family_map, wall_map)로, 나무·돌·덤불은 각자의 칸(footprint)으로 봅니다.
function building_area_free_wild(_col, _row, _w, _h)
{
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return false;
    var world = global.wild_world;
    if (_col + _w > world.columns || _row + _h > world.rows) return false;
    var water = wild_family_water();
    var wall_mat = wild_family_wall_material();
    for (var r = _row; r < _row + _h; r++)
        for (var c = _col; c < _col + _w; c++)
        {
            var i = r * world.columns + c;
            var family = world.family_map[i];
            if (water[family] == 1) return false;                    // 물
            if (wall_mat[family] != WILD_MAT_NONE) return false;     // 벽 칸
            // 벽 윗면이 덮은 칸, 물가의 바닥 옆면 칸도 벽/물로 봅니다 (나무·돌 배치 규칙과 같음).
            if (world.wall_map[i] != WILD_EDGE_NONE) return false;
        }

    // [최적화] 맵의 모든 자원 대신 칸 기록(wild_resource_grid)으로 봅니다.
    // 그루터기(stump)는 기록에 남아 있으니 막고, 부서진 돌·딴 하트비트는 기록에서 빠집니다.
    for (var r = _row; r < _row + _h; r++)
        for (var c = _col; c < _col + _w; c++)
        {
            if (is_struct(wild_resource_grid_get(c, r))) return false;
            if (wild_farm_has_crop(c, r)) return false;   // 경작지에 심은 작물 (scr_wild_farm)
        }
    return true;
}

/// 농장: 빈 타일·물·풍차·식당·작물이 있으면 불가.
function building_area_free_farm(_col, _row, _w, _h)
{
    var hero = instance_find(obj_main_chr_girl, 0);
    var map = hero == noone ? -1 : hero.terrain_tilemap;
    if (map == -1) return false;
    if (_col + _w > tilemap_get_width(map) || _row + _h > tilemap_get_height(map)) return false;
    for (var r = _row; r < _row + _h; r++)
        for (var c = _col; c < _col + _w; c++)
        {
            if (tile_get_index(tilemap_get(map, c, r)) == 0) return false;
            if (terrain_crop_index(c, r) != -1) return false;
        }
    var x1 = _col * BUILD_TILE;
    var y1 = _row * BUILD_TILE;
    var x2 = (_col + _w) * BUILD_TILE - 1;
    var y2 = (_row + _h) * BUILD_TILE - 1;
    if (terrain_water_rectangle(map, x1, y1, x2, y2)) return false;
    if (collision_rectangle(x1, y1, x2, y2, obj_windmill, false, true) != noone) return false;
    if (cooking_building_blocks(x1, y1, x2, y2)) return false;
    return true;
}

// ---- 입력 ------------------------------------------------------------------------

/// 설계도를 들고 있어서 왼쪽 클릭을 건축이 쓰는 중이면 true. 공격(휘두르기)은 이때 쉬어야 합니다.
/// 설치한 클릭은 버튼을 뗄 때까지 계속 막아서, 설계도가 사라진 손으로 바로 휘두르지 않게 합니다.
function building_blocks_attack(_hero)
{
    if (!variable_global_exists("build_click_block")) global.build_click_block = false;
    if (global.build_click_block && !mouse_check_button(mb_left)) global.build_click_block = false;
    return global.build_click_block || building_ui().moving != noone || !is_undefined(building_held_blueprint(_hero));
}

/// 미리보기가 마우스를 따라갈 수 있는 상태인지 (메뉴·인벤토리·지도·로딩 중이 아님).
function building_preview_allowed(_hero)
{
    if (!room_is_field()) return false;
    if (_hero == noone || _hero.inventory_open) return false;
    if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) return false;
    if (variable_global_exists("developer") && global.developer.open) return false;
    if (variable_global_exists("minimap") && global.minimap.expanded) return false;
    if (room == rm_survival && (wild_world_loading() || !variable_global_exists("wild_world") || !is_struct(global.wild_world))) return false;
    // 마우스가 핫바 위에 있으면 쉽니다 (야생 커서와 같음).
    var over_hotbar = false;
    with (_hero)
    {
        var layout = inventory_layout();
        over_hotbar = point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
            layout.x, layout.y, layout.x + layout.width * layout.scale, layout.y + layout.height * layout.scale);
    }
    return !over_hotbar;
}

/// 건물·설치물이 놓인 칸의 경작지를 원래 바닥으로 되돌립니다 (야생은 경작지 기록, 농장은 밭 타일).
/// 작물이 있는 칸에는 설치할 수 없으니 작물은 따로 처리하지 않습니다.
function building_clear_farmland(_col, _row, _w, _h)
{
    if (room == rm_survival)
    {
        if (!variable_global_exists("wild_farm") || !is_struct(global.wild_farm)) return;
        var st = wild_farm_state();
        var cleared = [];
        for (var r = _row; r < _row + _h; r++)
            for (var c = _col; c < _col + _w; c++)
            {
                var key = wild_farm_key(c, r);
                if (!variable_struct_exists(st.tiles, key)) continue;
                variable_struct_remove(st.tiles, key);
                array_push(cleared, { col: c, row: r });
            }
        for (var i = 0; i < array_length(cleared); i++) wild_farm_refresh_around(cleared[i].col, cleared[i].row);
    }
    else if (room == rm_main)
    {
        var hero = instance_find(obj_main_chr_girl, 0);
        var map = hero == noone ? -1 : hero.terrain_tilemap;
        if (map == -1) return;
        for (var r = _row; r < _row + _h; r++)
            for (var c = _col; c < _col + _w; c++)
            {
                var family = terrain_family(tile_get_index(tilemap_get(map, c, r)));
                // 밭(마른 땅·젖은 땅)은 괭이로 되돌릴 때와 같은 흙 타일로 바꿉니다.
                if (family == 4 || family == 5) terrain_change_cell(map, c, r, 54);
            }
    }
}

/// 설치: 저장 목록에 넣고, 설치된 구역을 만들고, 설계도 1장을 씁니다.
function building_place(_hero, _blueprint_item, _col, _row, _w, _h)
{
    var area = {
        room_name: building_room_key(), blueprint_id: _blueprint_item.blueprint_id,
        col: _col, row: _row, width: _w, height: _h, built: false
    };
    array_push(building_areas(), area);
    building_clear_farmland(_col, _row, _w, _h);
    building_create_area(area, true);
    var slot = global.inventory_slots[_hero.inventory_selected_slot];
    if (is_struct(slot))
    {
        slot.quantity -= 1;
        if (slot.quantity <= 0) global.inventory_slots[_hero.inventory_selected_slot] = undefined;
    }
    global.build_click_block = true;
}

// ---- 그리기 ----------------------------------------------------------------------

/// 구역 하나를 _w x _h 칸 크기로 그립니다. _frame은 BUILD_FRAME_* 상태입니다.
/// 울타리(spr_blueprint_area, 48x48 = 16px 3x3 조각)는 모서리는 한 번, 변과 가운데는 칸마다 반복하고,
/// 미리보기 상태면 그 위에 spr_build_area(빨강/초록)를 덮습니다.
function building_draw_area(_frame, _x, _y, _w, _h, _alpha = 1)
{
    building_draw_fence(_x, _y, _w, _h, _alpha);
    if (_frame == BUILD_FRAME_BLOCKED) building_draw_overlay(BUILD_OVERLAY_BLOCKED, _x, _y, _w, _h, _alpha);
    else if (_frame == BUILD_FRAME_OK) building_draw_overlay(BUILD_OVERLAY_OK, _x, _y, _w, _h, _alpha);
}

/// spr_build_area(테두리 1px + 반투명 채우기)를 칸 크기에 맞춰 그립니다.
/// 테두리가 늘어나 두꺼워지지 않게 가운데·네 변·네 모서리를 따로 그립니다.
function building_draw_overlay(_frame, _x, _y, _w, _h, _alpha = 1)
{
    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    var sw = sprite_get_width(spr_build_area);
    var sh = sprite_get_height(spr_build_area);
    var w = _w * BUILD_TILE;
    var h = _h * BUILD_TILE;
    var f = _frame;
    // 가운데
    draw_sprite_part_ext(spr_build_area, f, 1, 1, sw - 2, sh - 2, _x + 1, _y + 1, (w - 2) / (sw - 2), (h - 2) / (sh - 2), c_white, _alpha);
    // 위·아래·왼쪽·오른쪽 변
    draw_sprite_part_ext(spr_build_area, f, 1, 0, sw - 2, 1, _x + 1, _y, (w - 2) / (sw - 2), 1, c_white, _alpha);
    draw_sprite_part_ext(spr_build_area, f, 1, sh - 1, sw - 2, 1, _x + 1, _y + h - 1, (w - 2) / (sw - 2), 1, c_white, _alpha);
    draw_sprite_part_ext(spr_build_area, f, 0, 1, 1, sh - 2, _x, _y + 1, 1, (h - 2) / (sh - 2), c_white, _alpha);
    draw_sprite_part_ext(spr_build_area, f, sw - 1, 1, 1, sh - 2, _x + w - 1, _y + 1, 1, (h - 2) / (sh - 2), c_white, _alpha);
    // 모서리
    draw_sprite_part_ext(spr_build_area, f, 0, 0, 1, 1, _x, _y, 1, 1, c_white, _alpha);
    draw_sprite_part_ext(spr_build_area, f, sw - 1, 0, 1, 1, _x + w - 1, _y, 1, 1, c_white, _alpha);
    draw_sprite_part_ext(spr_build_area, f, 0, sh - 1, 1, 1, _x, _y + h - 1, 1, 1, c_white, _alpha);
    draw_sprite_part_ext(spr_build_area, f, sw - 1, sh - 1, 1, 1, _x + w - 1, _y + h - 1, 1, 1, c_white, _alpha);
    gpu_set_texfilter(previous_filter);
}

/// 울타리 (spr_blueprint_area 나인슬라이스).
function building_draw_fence(_x, _y, _w, _h, _alpha = 1)
{
    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    for (var r = 0; r < _h; r++)
    {
        var part_y = r == 0 ? 0 : (r == _h - 1 ? 2 : 1);
        for (var c = 0; c < _w; c++)
        {
            var part_x = c == 0 ? 0 : (c == _w - 1 ? 2 : 1);
            draw_sprite_part_ext(spr_blueprint_area, 0, part_x * BUILD_TILE, part_y * BUILD_TILE,
                BUILD_TILE, BUILD_TILE, _x + c * BUILD_TILE, _y + r * BUILD_TILE, 1, 1, c_white, _alpha);
        }
    }
    gpu_set_texfilter(previous_filter);
}

/// 흰 1px 테두리. 구역을 서피스에 한 번 그린 뒤 sh_build_outline으로 불투명 픽셀(알파 255)
/// 바로 옆 칸만 흰색으로 칠합니다. 반투명 픽셀은 테두리를 만들지 않고, 테두리 자리에 있으면 흰색이 됩니다.
/// 9조각이 이어 붙은 모양 그대로 판단하도록 서피스에 합쳐서 그립니다.
function building_draw_outline(_inst)
{
    var sw = _inst.cell_w * BUILD_TILE + 2;
    var sh = _inst.cell_h * BUILD_TILE + 2;
    if (!variable_instance_exists(_inst, "outline_surface")) _inst.outline_surface = -1;
    if (surface_exists(_inst.outline_surface)
        && (surface_get_width(_inst.outline_surface) != sw || surface_get_height(_inst.outline_surface) != sh))
        surface_free(_inst.outline_surface);
    if (!surface_exists(_inst.outline_surface)) _inst.outline_surface = surface_create(sw, sh);
    surface_set_target(_inst.outline_surface);
    draw_clear_alpha(c_black, 0);
    building_draw_area(_inst.build_state, 1, 1, _inst.cell_w, _inst.cell_h);
    surface_reset_target();

    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    shader_set(sh_build_outline);
    shader_set_uniform_f(shader_get_uniform(sh_build_outline, "u_texel"), 1 / sw, 1 / sh);
    draw_surface(_inst.outline_surface, _inst.x - 1, _inst.y - 1);
    shader_reset();
    gpu_set_texfilter(previous_filter);
}

// ---- 선택 · 메뉴 · 이동 · 제거 · 건설 -----------------------------------------------------

/// 타일 커서가 가리키는 칸 (손이 닿는 범위 안에 고정, 야생·농장 커서와 같은 칸). 없으면 undefined.
function building_aim_cell(_hero)
{
    if (room == rm_survival)
    {
        var point = wild_pointer_room();
        if (is_undefined(point)) return undefined;
        var target = wild_harvest_target(_hero, point);
        return is_undefined(target) ? undefined : { col: target.col, row: target.row };
    }
    if (room == rm_main)
    {
        var selector = instance_find(obj_tile_select, 0);
        if (selector == noone) return undefined;
        var aim = selector.cursor_target(_hero);
        return is_undefined(aim) ? undefined : { col: aim.column, row: aim.row };
    }
    if (room == rm_restaurant_inside)
    {
        var inside = restaurant_inside_aim(_hero, wild_pointer_room());
        return is_undefined(inside) ? undefined : { col: inside.col, row: inside.row };
    }
    return undefined;
}

/// 칸 위에 설치된 구역 인스턴스, 없으면 noone.
function building_area_at_cell(_col, _row)
{
    var found = noone;
    with (obj_blueprint_area)
    {
        if (found != noone || !placed) continue;
        if (_col >= cell_col && _col < cell_col + cell_w && _row >= cell_row && _row < cell_row + cell_h) found = id;
    }
    return found;
}

/// 고른 구역 / 메뉴 / 이동 중이면 타일 커서를 숨깁니다.
function building_hides_tile_cursor()
{
    var ui = building_ui();
    if (ui.selected != noone || ui.moving != noone) return true;
    // 횃불·작업대를 들고 있으면 설계도처럼 타일 커서 대신 설치 미리보기만 보입니다.
    return placeable_held_item(instance_find(obj_main_chr_girl, 0)) != "";
}

/// 손에 든 설계도가 없을 때: 구역 선택과 E 메뉴 입력. (미리보기 인스턴스의 Step에서 호출)
function building_select_step(_hero, _allowed)
{
    var ui = building_ui();
    ui.selected = noone;
    if (!_allowed) { ui.menu = noone; return; }
    var cell = building_aim_cell(_hero);
    if (!is_undefined(cell)) ui.selected = building_area_at_cell(cell.col, cell.row);
    // 커서가 구역을 벗어나면 메뉴를 닫습니다.
    if (ui.menu != noone && ui.menu != ui.selected) ui.menu = noone;

    if (ui.menu == noone)
    {
        if (ui.selected != noone && keyboard_check_pressed(ord("E"))) ui.menu = ui.selected;
        return;
    }
    if (keyboard_check_pressed(ord("X"))) building_remove(_hero, ui.menu);
    else if (keyboard_check_pressed(ord("C"))) building_move_start(ui.menu);
    else if (keyboard_check_pressed(ord("E")))
    {
        // 건설된 식당은 E가 업그레이드입니다 (scr_restaurant).
        if (building_area_has_structure(ui.menu)) restaurant_upgrade(ui.menu);
        else building_construct(ui.menu);
    }
    else if (mouse_check_button_pressed(mb_right)) ui.menu = noone;
}

/// 제거: 기록과 인스턴스를 지우고 설계도를 인벤토리로 돌려줍니다 (가방이 차면 발밑에 떨어뜨림).
function building_remove(_hero, _inst)
{
    var ui = building_ui();
    // 건설된 식당 철거: 건물을 없애고, 안에 있던 것은 문 앞에 떨어뜨립니다 (scr_restaurant).
    if (building_area_has_structure(_inst))
    {
        restaurant_spill_inside(_inst.area);
        with (obj_restaurant) if (area_inst == _inst) instance_destroy();
    }
    var areas = building_areas();
    for (var i = array_length(areas) - 1; i >= 0; i--)
        if (areas[i] == _inst.area) array_delete(areas, i, 1);
    var item_id = building_item_id(_inst.blueprint_id);
    instance_destroy(_inst);
    ui.menu = noone;
    ui.selected = noone;
    if (is_undefined(inventory_get_item(item_id))) return;
    if (inventory_stack_add(item_id, 1) == 0) inventory_notify_gain(item_id, 1);
    else
    {
        var feet = item_drop_hero_point(_hero);
        item_drop_create(item_id, 1, feet.x, feet.y, building_room_key());
    }
}

function building_move_start(_inst)
{
    var ui = building_ui();
    ui.moving = _inst;
    _inst.depth = building_front_depth();
    ui.move_col = _inst.cell_col;
    ui.move_row = _inst.cell_row;
    ui.menu = noone;
    ui.selected = noone;
    global.build_click_block = mouse_check_button(mb_left);
}

/// 이동 중: 구역이 마우스를 따라오고, 클릭하면 그 자리에 놓습니다. C를 한 번 더 누르면 취소.
function building_move_step(_hero, _allowed)
{
    var ui = building_ui();
    var inst = ui.moving;
    if (keyboard_check_pressed(ord("C")))
    {
        building_move_finish(inst, ui.move_col, ui.move_row);
        return;
    }
    if (!_allowed) return;
    var point = wild_pointer_room();
    if (is_undefined(point)) return;
    var col = round(point.x / BUILD_TILE - inst.cell_w / 2);
    var row = round(point.y / BUILD_TILE - inst.cell_h / 2);
    inst.cell_col = col;
    inst.cell_row = row;
    inst.x = col * BUILD_TILE;
    inst.y = row * BUILD_TILE;
    var can_place = building_area_free(col, row, inst.cell_w, inst.cell_h, inst.area);
    inst.build_state = can_place ? BUILD_FRAME_OK : BUILD_FRAME_BLOCKED;
    if (can_place && mouse_check_button_pressed(mb_right))
    {
        building_move_finish(inst, col, row);
        global.build_click_block = true;
    }
}

function building_move_finish(_inst, _col, _row)
{
    var ui = building_ui();
    _inst.cell_col = _col;
    _inst.cell_row = _row;
    _inst.x = _col * BUILD_TILE;
    _inst.y = _row * BUILD_TILE;
    _inst.build_state = BUILD_FRAME_PLACED;
    _inst.depth = building_depth();
    _inst.area.col = _col;
    _inst.area.row = _row;
    ui.moving = noone;
}

function building_item_count(_id)
{
    var total = 0;
    for (var i = 0; i < array_length(global.inventory_slots); i++)
    {
        var slot = global.inventory_slots[i];
        if (is_struct(slot) && slot.id == _id) total += slot.quantity;
    }
    return total;
}

function building_take_items(_id, _count)
{
    var left = _count;
    for (var i = array_length(global.inventory_slots) - 1; i >= 0 && left > 0; i--)
    {
        var slot = global.inventory_slots[i];
        if (!is_struct(slot) || slot.id != _id) continue;
        var used = min(slot.quantity, left);
        slot.quantity -= used;
        left -= used;
        if (slot.quantity <= 0) global.inventory_slots[i] = undefined;
    }
}

/// 건설: 재료를 소비하고 건설됨으로 표시합니다. 설계도에 structure가 있으면 건물이 생깁니다 (식당, scr_restaurant).
function building_construct(_inst)
{
    var blueprint = building_blueprint(_inst.blueprint_id);
    if (is_undefined(blueprint)) return;
    if (_inst.area.built) return;
    var materials = blueprint.materials;
    for (var i = 0; i < array_length(materials); i++)
        if (building_item_count(materials[i].id) < materials[i].count)
        {
            building_message("재료가 부족합니다.");
            return;
        }
    for (var i = 0; i < array_length(materials); i++) building_take_items(materials[i].id, materials[i].count);
    _inst.area.built = true;
    if (variable_struct_exists(blueprint, "structure"))
    {
        _inst.area.level = 1;
        restaurant_area_uid(_inst.area);
        restaurant_spawn_structure(_inst);
        sfx_play(snd_build, 0.04);
    }
    building_ui().menu = noone;
}

// ---- 메뉴 그리기 (Draw GUI) ------------------------------------------------------------

/// 방 좌표 -> GUI 좌표 (현재 카메라 기준).
function building_room_to_gui(_x, _y)
{
    var camera = view_camera[0];
    return {
        x: (_x - camera_get_view_x(camera)) * display_get_gui_width() / camera_get_view_width(camera),
        y: (_y - camera_get_view_y(camera)) * display_get_gui_height() / camera_get_view_height(camera)
    };
}

/// 글자 하나가 든 작은 키 상자. 크기는 원본 픽셀 단위 (_s = 배율).
function building_draw_key(_x, _y, _key, _s, _palette, _alpha = 1)
{
    var size = 14 * _s;
    draw_set_alpha(_alpha);
    draw_set_color(_palette.shadow);
    draw_rectangle(_x, _y, _x + size, _y + size, false);
    draw_set_color(_palette.gold);
    draw_rectangle(_x, _y, _x + size, _y + size, true);
    draw_set_color(_palette.parchment);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    ui_draw_text_smooth(_x + size * 0.5, _y + size * 0.5, _key, _s * 0.8, _s * 0.8, 0);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_alpha(1);
}

function building_draw_gui()
{
    if (view_camera[0] == -1) return;
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero == noone) return;
    var ui = building_ui();
    if (ui.message_time > 0) ui.message_time = max(0, ui.message_time - delta_time / 1000000);
    if (ui.menu == noone && ui.moving == noone && ui.selected == noone && ui.message_time <= 0) return;
    if (hero.inventory_open) return;
    if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) return;

    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    draw_set_font(hero.inventory_font);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    var palette = hero.inventory_colors;
    var s = min(display_get_gui_width() / 960, display_get_gui_height() / 540) * hero.inventory_scale;
    var ink = make_color_rgb(20, 15, 12);

    var target = ui.menu != noone ? ui.menu : (ui.moving != noone ? ui.moving : ui.selected);
    if (target != noone && instance_exists(target))
    {
        // 구역 위쪽 가운데에 붙여서 그립니다. 건설된 식당은 지붕 위에 붙입니다.
        var has_structure = building_area_has_structure(target);
        var anchor = building_room_to_gui(target.x + target.cell_w * BUILD_TILE * 0.5, has_structure ? target.y + target.cell_h * BUILD_TILE - restaurant_structure_height() - 2 : target.y);
        var blueprint = building_blueprint(target.blueprint_id);
        var title = is_undefined(blueprint) ? "건축 구역" : blueprint.name;
        if (ui.menu == target && !is_undefined(blueprint))
        {
            var line_h = 18;
            var pad = 8;
            var rows;
            var materials;
            var menu_done;   // true: 재료 목록 없이 E 줄을 흐리게 (건설 완료 / 최대 레벨)
            if (has_structure)
            {
                // 식당 업그레이드 창 (scr_restaurant): E 업그레이드 / C 이동 / X 철거, 다음 레벨 재료
                var upgrade_next = restaurant_next_upgrade(target);
                menu_done = is_undefined(upgrade_next);
                materials = menu_done ? [] : upgrade_next.materials;
                title = blueprint.structure_name + "  Lv." + string(restaurant_area_level(target.area));
                rows = [
                    { key: "E", text: menu_done ? "최대 레벨" : "업그레이드", dim: menu_done },
                    { key: "C", text: "이동", dim: false },
                    { key: "X", text: "철거", dim: false }
                ];
            }
            else
            {
                menu_done = target.area.built;
                materials = menu_done ? [] : blueprint.materials;
                rows = [
                    { key: "X", text: "제거", dim: false },
                    { key: "C", text: "이동", dim: false },
                    { key: "E", text: menu_done ? "건설 완료" : "건설", dim: menu_done }
                ];
            }
            var w = 150;
            var h = pad + 16 + 6 + array_length(rows) * line_h + array_length(materials) * 16 + pad;
            var left = round(clamp(anchor.x - w * s * 0.5, 4, display_get_gui_width() - w * s - 4));
            var top = round(clamp(anchor.y - h * s - 6 * s, 4, display_get_gui_height() - h * s - 4));
            // 그림자, 테두리, 나무판, 금테 (아이템 툴팁과 같은 모양)
            draw_set_alpha(0.45);
            draw_set_color(c_black);
            draw_rectangle(left + 3 * s, top + 3 * s, left + (w + 3) * s, top + (h + 3) * s, false);
            draw_set_alpha(1);
            draw_set_color(ink);
            draw_rectangle(left, top, left + w * s, top + h * s, false);
            draw_set_color(palette.wood);
            draw_rectangle(left + s, top + s, left + (w - 1) * s, top + (h - 1) * s, false);
            draw_set_color(palette.gold);
            draw_rectangle(left + 3 * s, top + 3 * s, left + (w - 3) * s, top + (h - 3) * s, true);

            var cx = left + pad * s;
            var cy = top + pad * s;
            draw_set_color(palette.parchment);
            ui_draw_text_smooth(cx, cy, title, s, s, 0);
            cy += 16 * s;
            draw_set_color(palette.bronze);
            draw_rectangle(cx, cy + 2 * s, left + (w - pad) * s, cy + 2 * s + max(1, floor(s)) - 1, false);
            cy += 6 * s;
            for (var i = 0; i < array_length(rows); i++)
            {
                var dim = rows[i].dim;
                building_draw_key(cx, cy, rows[i].key, s, palette, dim ? 0.5 : 1);
                draw_set_color(dim ? palette.muted : palette.parchment);
                ui_draw_text_smooth(cx + 20 * s, cy, rows[i].text, s, s, 0);
                cy += line_h * s;
            }
            // 건설(업그레이드)에 필요한 재료: 아이콘, 이름, 가진 수 / 필요한 수 (모자라면 빨강)
            {
                for (var m = 0; m < array_length(materials); m++)
                {
                    var need = materials[m];
                    var item = inventory_get_item(need.id);
                    var have = building_item_count(need.id);
                    var name = is_undefined(item) ? need.id : item.name;
                    if (!is_undefined(item)) ui_draw_item_icon(item, cx + 27 * s, cy + 6 * s, 12 * s, 1);
                    draw_set_color(have >= need.count ? palette.muted : make_color_rgb(235, 110, 90));
                    ui_draw_text_smooth(cx + 36 * s, cy - 1 * s, name + " " + string(have) + " / " + string(need.count), s * 0.85, s * 0.85, 0);
                    cy += 16 * s;
                }
            }
        }
        else
        {
            // 고르기만 한 상태: [E] 메뉴 / 이동 중: [C] 취소 안내
            var hint = ui.moving == target ? "우클릭: 놓기   C: 이동 취소" : (has_structure ? "E: 업그레이드   F: 들어가기" : "E: 메뉴");
            var tw = string_width(hint) * s * 0.85 + 12 * s;
            var th = 16 * s;
            var hl = round(anchor.x - tw * 0.5);
            var ht = round(anchor.y - th - 6 * s);
            draw_set_alpha(0.8);
            draw_set_color(ink);
            draw_rectangle(hl, ht, hl + tw, ht + th, false);
            draw_set_alpha(1);
            draw_set_color(palette.parchment);
            ui_draw_text_smooth(hl + 6 * s, ht + 1 * s, hint, s * 0.85, s * 0.85, 0);
        }
    }

    if (ui.message_time > 0)
    {
        // 짧은 알림: 화면 가운데 아래쪽 (핫바 위)
        var alpha = clamp(ui.message_time / 0.4, 0, 1);
        var mw = string_width(ui.message) * s + 16 * s;
        var ml = round((display_get_gui_width() - mw) * 0.5);
        var mt = round(display_get_gui_height() - 110 * s);
        draw_set_alpha(0.8 * alpha);
        draw_set_color(ink);
        draw_rectangle(ml, mt, ml + mw, mt + 20 * s, false);
        draw_set_alpha(alpha);
        draw_set_color(palette.parchment);
        ui_draw_text_smooth(ml + 8 * s, mt + 2 * s, ui.message, s, s, 0);
        draw_set_alpha(1);
    }

    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
}

// =============================================================================
// 설치 아이템 (횃불·나무 작업대)
// - 손에 들면 마우스가 가리키는 16px 칸에 초록(설치 가능)/빨강(불가) 칸과 반투명 미리보기가 보이고,
//   오른쪽 클릭으로 설치합니다. 설치 판정은 건축 구역과 같습니다 (building_area_free, 1x1칸).
// - 설치한 것은 왼쪽 클릭(공격)으로 부숴서 회수합니다. 부수면 아이템이 바닥에 떨어집니다.
// - 어떤 아이템이 설치되는지는 아이템 정의의 place 값으로 정합니다 (scr_inventory crafting_item_entries).
//     place: { object, hits, hit_reset, outline, blocks, anim_first, anim_count, anim_fps, base_y, base_inset }
// - 기록은 global.placed_objects에 { kind: "placeable", room_name, item_id, col, row }로 남고,
//   building_snapshot()에 건축 구역과 함께 들어갑니다. 나무 상자는 내용물 items도 함께 저장합니다.
// =============================================================================

function placeable_records()
{
    if (!variable_global_exists("placed_objects") || !is_array(global.placed_objects)) global.placed_objects = [];
    return global.placed_objects;
}

function placeable_ui()
{
    if (!variable_global_exists("placeable_ui_state") || !is_struct(global.placeable_ui_state))
        global.placeable_ui_state = { preview: undefined, target: noone, hit_cooldown: 0, version: 0 };
    return global.placeable_ui_state;
}

/// 설치할 수 있는 아이템이면 place 정보를, 아니면 undefined.
function placeable_info(_item_id)
{
    var item = inventory_get_item(_item_id);
    if (is_undefined(item) || !variable_struct_exists(item, "place") || !is_struct(item.place)) return undefined;
    return item.place;
}

function placeable_restore_record(_saved)
{
    var room_name = variable_struct_get(_saved, "room_name");
    var item_id = variable_struct_get(_saved, "item_id");
    var col = variable_struct_get(_saved, "col");
    var row = variable_struct_get(_saved, "row");
    if (!is_string(room_name) || !is_string(item_id) || !is_numeric(col) || !is_numeric(row)) return;
    if (col < 0 || row < 0) return;
    var record = { kind: "placeable", room_name: room_name, item_id: item_id, col: floor(col), row: floor(row) };
    // 벽에 건 횃불(wall), 심은 묘목의 심은 시각(planted_at) (scr_wild_time)
    if (variable_struct_get(_saved, "wall") == true) record.wall = true;
    var planted_at = variable_struct_get(_saved, "planted_at");
    if (is_numeric(planted_at)) record.planted_at = planted_at;
    // 나무 상자 내용물: id·개수(와 물·범위)만 받아 두고, 처음 열거나 부술 때 chest_items()가 진짜 칸으로 바꿉니다.
    var saved_items = variable_struct_get(_saved, "items");
    if (is_array(saved_items))
    {
        record.items = array_create(CHEST_SLOTS, undefined);
        for (var i = 0; i < min(array_length(saved_items), CHEST_SLOTS); i++)
        {
            var saved_slot = saved_items[i];
            if (!is_struct(saved_slot)) continue;
            var slot_id = variable_struct_get(saved_slot, "id");
            var slot_quantity = variable_struct_get(saved_slot, "quantity");
            if (!is_string(slot_id) || !is_numeric(slot_quantity) || slot_quantity < 1) continue;
            var entry = { id: slot_id, quantity: floor(slot_quantity) };
            var water = variable_struct_get(saved_slot, "water");
            var area_level = variable_struct_get(saved_slot, "area_level");
            if (is_numeric(water)) entry.water = water;
            if (is_numeric(area_level)) entry.area_level = area_level;
            record.items[i] = entry;
        }
    }
    array_push(placeable_records(), record);
}

/// 저장용 기록. 나무 상자는 내용물(items)을 id·개수(와 물뿌리개 물·도구 범위)만 남겨 저장합니다.
function placeable_save_record(_record)
{
    if (!variable_struct_exists(_record, "items") || !is_array(_record.items)) return _record;
    var items = array_create(array_length(_record.items), undefined);
    for (var i = 0; i < array_length(_record.items); i++)
    {
        var slot = _record.items[i];
        if (!is_struct(slot)) continue;
        var saved = { id: slot.id, quantity: slot.quantity };
        if (variable_struct_exists(slot, "water")) saved.water = slot.water;
        if (variable_struct_exists(slot, "area_level")) saved.area_level = slot.area_level;
        items[i] = saved;
    }
    return { kind: "placeable", room_name: _record.room_name, item_id: _record.item_id,
             col: _record.col, row: _record.row, items: items };
}

/// 방에 들어올 때 이 방에 설치된 것을 만듭니다 (building_spawn_room에서 호출).
function placeable_spawn_room()
{
    var ui = placeable_ui();
    ui.preview = undefined;
    ui.target = noone;
    ui.version += 1;
    if (!room_is_field()) return;
    var records = placeable_records();
    var room_name = building_room_key();
    for (var i = 0; i < array_length(records); i++)
        if (records[i].room_name == room_name) placeable_create(records[i]);
}

/// 설치된 모습에서 땅에 닿는 맨 아래 픽셀의 방 y (칸 아래쪽 끝에서 base_inset px 위).
/// 그리는 순서(depth)도 이 줄로 정해서, 주인공의 발이 이보다 아래면 주인공이 앞에 보입니다.
function placeable_base_y(_info, _row)
{
    return (_row + placeable_cell_h(_info)) * BUILD_TILE - _info.base_inset;
}

/// 설치물이 차지하는 칸 수 (기본 1x1, 나무 테이블은 2x2). 기록의 col,row는 왼쪽 위 칸입니다.
function placeable_cell_w(_info) { return variable_struct_exists(_info, "cell_w") ? _info.cell_w : 1; }
function placeable_cell_h(_info) { return variable_struct_exists(_info, "cell_h") ? _info.cell_h : 1; }

/// 선반 위에 놓이는 것(도마)이 바닥에 놓은 것보다 위로 떠 보이는 높이(px).
#macro PLACEABLE_SHELF_LIFT 6
function placeable_lift(_info, _col, _row)
{
    if (!variable_struct_exists(_info, "on_shelf") || !_info.on_shelf) return 0;
    return placeable_has_at("obj_wooden_shelf", _col, _row) ? PLACEABLE_SHELF_LIFT : 0;
}

/// 맨 아래 픽셀(base_y)이 placeable_base_y에 오도록 하는 인스턴스 y.
function placeable_origin_y(_info, _row)
{
    var sprite = object_get_sprite(_info.object);
    var offset = sprite_exists(sprite) ? _info.base_y - sprite_get_yoffset(sprite) : 0;
    return placeable_base_y(_info, _row) - offset;
}

function placeable_create(_record)
{
    var info = placeable_info(_record.item_id);
    if (is_undefined(info) || !object_exists(info.object)) return noone;
    var px = _record.col * BUILD_TILE + placeable_cell_w(info) * BUILD_TILE * 0.5;
    var lift = placeable_lift(info, _record.col, _record.row);
    var py = placeable_origin_y(info, _record.row) - lift;
    // 주인공 depth는 -발 y입니다 (obj_main_chr_girl Step). 같은 기준으로 맨 아래 픽셀 줄을 씁니다.
    // place.flat: 바닥에 놓인 것(도마)은 주인공·나무보다 늘 아래에 그립니다 (건설 구역 depth 40 바로 위).
    var inst_depth = (variable_struct_exists(info, "flat") && info.flat) ? 30 : -placeable_base_y(info, _record.row);
    // 선반 위에 놓인 것(도마)은 선반보다 한 단계 앞에 그립니다.
    if (variable_struct_exists(info, "on_shelf") && info.on_shelf && placeable_has_at("obj_wooden_shelf", _record.col, _record.row))
        inst_depth = -placeable_base_y(placeable_info("obj_wooden_shelf"), _record.row) - 1;
    // 벽에 건 횃불: 벽 옆면 가운데, 그 벽 줄보다 한 단계 앞에 그립니다 (scr_wild_time).
    var wall_mounted = variable_struct_exists(_record, "wall") && _record.wall;
    if (wall_mounted)
    {
        var wall_pos = wild_wall_torch_position(_record.col, _record.row);
        px = wall_pos.x;
        py = wall_pos.y;
        inst_depth = wall_pos.depth;
    }
    var inst = instance_create_depth(px, py, inst_depth, info.object, {
        placed_record: _record, item_id: _record.item_id, cell_col: _record.col, cell_row: _record.row,
        hits_taken: 0, last_hit_time: -100000, flash: 0, shake_time: 0, lift: lift,
        cell_w: placeable_cell_w(info), cell_h: placeable_cell_h(info), wall_mounted: wall_mounted
    });
    inst.image_speed = 0;
    inst.image_index = placeable_frame(info);
    return inst;
}

/// 설치된 모습·미리보기 프레임: 반복하는 것은 anim_first, 아니면 place.frame (없으면 0).
function placeable_frame(_info)
{
    if (_info.anim_count > 0) return _info.anim_first;
    return variable_struct_exists(_info, "frame") ? _info.frame : 0;
}

/// 설치물 오브젝트 목록 (설치 기록, 부수기, 애니메이션 처리 대상). 설치 아이템을 늘리면 여기에 더합니다.
function placeable_objects()
{
    return [obj_torch, obj_wood_crafting_table, obj_wood_board, obj_wood_sapling, obj_wood_chest, obj_wooden_shelf,
            obj_wooden_chair, obj_wooden_table, obj_brazier, obj_cooking_table];
}

function placeable_at_cell(_col, _row)
{
    var found = noone;
    var objects = placeable_objects();
    for (var o = 0; o < array_length(objects); o++)
    {
        with (objects[o])
        {
            if (found != noone || !variable_instance_exists(id, "placed_record")) continue;
            var fw = variable_instance_exists(id, "cell_w") ? cell_w : 1;
            var fh = variable_instance_exists(id, "cell_h") ? cell_h : 1;
            if (_col >= cell_col && _col < cell_col + fw && _row >= cell_row && _row < cell_row + fh) found = id;
        }
    }
    return found;
}

/// 작업대처럼 막는 것(place.blocks)은 주인공 이동을 막습니다. 칸 아래쪽 절반만 막아서 뒤로 살짝 겹쳐 걸을 수 있습니다.
function placeable_blocks_rect(_x1, _y1, _x2, _y2)
{
    var records = placeable_records();
    var room_name = building_room_key();
    for (var i = 0; i < array_length(records); i++)
    {
        var p = records[i];
        if (p.room_name != room_name) continue;
        var info = placeable_info(p.item_id);
        if (is_undefined(info) || !info.blocks) continue;
        var left = p.col * BUILD_TILE;
        var right = left + placeable_cell_w(info) * BUILD_TILE;
        var bottom = (p.row + placeable_cell_h(info)) * BUILD_TILE;
        // full_block(선반·테이블): 칸 전체를 막되 위쪽 4px은 비워 둡니다. 그 밖의 설치물은 맨 아래 칸의 아래쪽 절반만 막습니다.
        var top = (variable_struct_exists(info, "full_block") && info.full_block) ? p.row * BUILD_TILE + 4 : bottom - BUILD_TILE * 0.5;
        if (_x2 > left && _x1 < right && _y2 > top && _y1 < bottom) return true;
    }
    return false;
}

/// 손에 든(선택한 핫바 칸의) 설치 아이템 id, 없으면 "".
function placeable_held_item(_hero)
{
    if (_hero == noone || !variable_global_exists("inventory_slots")) return "";
    if (_hero.inventory_selected_slot >= array_length(global.inventory_slots)) return "";
    var slot = global.inventory_slots[_hero.inventory_selected_slot];
    if (!is_struct(slot) || is_undefined(placeable_info(slot.id))) return "";
    return slot.id;
}

/// 손에 든 것이 낚싯대면 왼쪽 클릭은 낚시가 씁니다.
function placeable_holding_rod(_hero)
{
    var slot = global.inventory_slots[_hero.inventory_selected_slot];
    if (!is_struct(slot)) return false;
    var item = inventory_get_item(slot.id);
    return !is_undefined(item) && item.kind == "tool" && item.tool_kind == "rod";
}

/// 매 스텝 (obj_blueprint_area 미리보기 인스턴스의 Step에서 호출): 횃불 애니메이션, 설치 미리보기와 설치, 부수기.
function placeable_step(_hero, _allowed)
{
    var ui = placeable_ui();
    var dt = min(delta_time / 1000000, 0.1);
    ui.hit_cooldown = max(0, ui.hit_cooldown - dt);
    ui.preview = undefined;
    ui.target = noone;

    // 설치된 것의 애니메이션 (횃불: place.anim_first부터 anim_count장 반복)과 맞은 효과
    var objects = placeable_objects();
    for (var o = 0; o < array_length(objects); o++)
    {
        with (objects[o])
        {
            if (!variable_instance_exists(id, "placed_record")) continue;
            var info = placeable_info(item_id);
            if (!is_undefined(info) && info.anim_count > 0)
                image_index = info.anim_first + (floor(current_time / 1000 * info.anim_fps) mod info.anim_count);
            if (flash > 0) flash = max(0, flash - dt * 7);
            // 마지막 타격 뒤 hit_reset초 안에 다시 맞지 않으면 처음부터 다시 셉니다.
            if (!is_undefined(info) && hits_taken > 0 && current_time - last_hit_time > info.hit_reset * 1000) hits_taken = 0;
            if (shake_time > 0) shake_time = max(0, shake_time - dt);
        }
    }
    // 벽이 사라진 벽 횃불은 바닥에 떨어집니다 (scr_wild_time).
    if (room == rm_survival)
    {
        var wall_torches = [];
        with (obj_torch) if (variable_instance_exists(id, "wall_mounted") && wall_mounted) array_push(wall_torches, id);
        for (var wt = 0; wt < array_length(wall_torches); wt++) wild_wall_torch_check(wall_torches[wt]);
    }

    if (!_allowed || _hero == noone) return;
    if (building_blocks_attack(_hero)) return;
    if (_hero.fishing.state != "idle") return;

    // 설치 미리보기: 마우스가 가리키는 칸 (건축 구역 미리보기와 같은 방식)
    var held_id = placeable_held_item(_hero);
    // 횃불은 벽 옆면에도 걸 수 있습니다 (코어키퍼·테라리아처럼, scr_wild_time).
    if (held_id == "obj_torch" && room == rm_survival && variable_global_exists("wild_world") && is_struct(global.wild_world))
    {
        var wall_point = wild_pointer_room();
        if (!is_undefined(wall_point))
        {
            var wall_col = floor(wall_point.x / BUILD_TILE);
            var wall_row = floor(wall_point.y / BUILD_TILE);
            if (wild_wall_shows_side(global.wild_world, wall_col, wall_row))
            {
                var wall_ok = wild_wall_torch_cell_ok(wall_col, wall_row) && building_in_reach(_hero, wall_col, wall_row, 1, 1);
                ui.preview = { col: wall_col, row: wall_row, item_id: held_id, ok: wall_ok, w: 1, h: 1, wall: true };
                if (wall_ok && mouse_check_button_pressed(mb_right)) placeable_place(_hero, held_id, wall_col, wall_row, true);
                held_id = "";
            }
        }
    }
    if (held_id != "")
    {
        var point = wild_pointer_room();
        if (!is_undefined(point))
        {
            var held_info = placeable_info(held_id);
            var fw = placeable_cell_w(held_info);
            var fh = placeable_cell_h(held_info);
            // 큰 설치물(테이블 2x2)은 마우스가 가운데쯤 오도록 왼쪽 위 칸을 정합니다.
            var col = floor((point.x - (fw - 1) * BUILD_TILE * 0.5) / BUILD_TILE);
            var row = floor((point.y - (fh - 1) * BUILD_TILE * 0.5) / BUILD_TILE);
            var ok = building_area_free(col, row, fw, fh, undefined, variable_struct_exists(held_info, "on_shelf") && held_info.on_shelf, !held_info.blocks);
            // 칸 전체를 막는 것(선반)은 주인공 발이 있는 칸에는 놓을 수 없습니다 (안 그러면 안에 갇힙니다).
            if (ok && variable_struct_exists(placeable_info(held_id), "full_block") && placeable_info(held_id).full_block)
            {
                var feet = wild_hero_feet(_hero);
                if (_hero.x + 6 > col * BUILD_TILE && _hero.x - 6 < (col + fw) * BUILD_TILE
                    && feet > row * BUILD_TILE && feet - 4 < (row + fh) * BUILD_TILE) ok = false;
            }
            ui.preview = { col: col, row: row, item_id: held_id, ok: ok, w: fw, h: fh };
            if (ok && mouse_check_button_pressed(mb_right)) placeable_place(_hero, held_id, col, row);
        }
    }

    // 부수기 대상: 손이 닿는 칸 (야생·농장 타일 커서와 같은 칸)
    var target = noone;
    if (room == rm_survival)
    {
        var aim_point = wild_pointer_room();
        var hover = is_undefined(aim_point) ? undefined : wild_harvest_target(_hero, aim_point);
        if (!is_undefined(hover) && hover.inst == noone) target = placeable_at_cell(hover.col, hover.row);
    }
    else
    {
        var cell = building_aim_cell(_hero);
        if (!is_undefined(cell)) target = placeable_at_cell(cell.col, cell.row);
    }
    ui.target = target;
    if (target != noone && !placeable_holding_rod(_hero) && mouse_check_button(mb_left) && ui.hit_cooldown <= 0)
    {
        ui.hit_cooldown = wild_harvest_rules().swing_seconds;
        placeable_hit(_hero, target);
    }
}

function placeable_place(_hero, _item_id, _col, _row, _wall = false)
{
    var record = { kind: "placeable", room_name: building_room_key(), item_id: _item_id, col: _col, row: _row };
    if (_wall) record.wall = true;   // 벽에 건 횃불
    // 나무 묘목: 심은 시각을 기억해 두고 24시간 뒤 나무로 자랍니다 (scr_wild_time).
    if (_item_id == "obj_wood_sapling") record.planted_at = wild_time_now();
    array_push(placeable_records(), record);
    if (!_wall)
    {
        var placed_info = placeable_info(_item_id);
        if (!is_undefined(placed_info)) building_clear_farmland(_col, _row, placeable_cell_w(placed_info), placeable_cell_h(placed_info));
    }
    placeable_ui().version += 1;
    placeable_create(record);
    var slot = global.inventory_slots[_hero.inventory_selected_slot];
    if (is_struct(slot))
    {
        slot.quantity -= 1;
        if (slot.quantity <= 0) global.inventory_slots[_hero.inventory_selected_slot] = undefined;
    }
    sfx_play(snd_pickup_item, 0.08);
}

/// 한 번 치기. 도구와 상관없이 place.hits번 맞으면 기록을 지우고 아이템을 바닥에 떨어뜨립니다.
function placeable_hit(_hero, _inst)
{
    var info = placeable_info(_inst.item_id);
    if (current_time - _inst.last_hit_time > info.hit_reset * 1000) _inst.hits_taken = 0;
    _inst.hits_taken += 1;
    _inst.last_hit_time = current_time;
    _inst.flash = 1;
    _inst.shake_time = 0.2;
    player_stats_on_attack_hit();
    sfx_play(snd_attack_tree, 0.04);
    if (_inst.hits_taken < info.hits) return;
    sfx_play(snd_break_tree, 0.025);
    var records = placeable_records();
    for (var i = array_length(records) - 1; i >= 0; i--)
        if (records[i] == _inst.placed_record) array_delete(records, i, 1);
    var drop_x = _inst.cell_col * BUILD_TILE + _inst.cell_w * BUILD_TILE * 0.5;
    var drop_y = (_inst.cell_row + _inst.cell_h) * BUILD_TILE + 4;
    item_drop_create(_inst.item_id, 1, drop_x, drop_y, building_room_key());
    // 나무 상자: 안에 든 것도 함께 바닥에 떨어뜨립니다 (도구의 물·범위 값은 그대로).
    if (variable_struct_exists(_inst.placed_record, "items") && is_array(_inst.placed_record.items))
    {
        var chest_slots = chest_items(_inst.placed_record);
        for (var c = 0; c < array_length(chest_slots); c++)
        {
            var stack = chest_slots[c];
            if (is_struct(stack)) item_drop_create(stack.id, stack.quantity, drop_x, drop_y, building_room_key(), stack);
        }
        _inst.placed_record.items = [];
    }
    instance_destroy(_inst);
    placeable_ui().target = noone;
    placeable_ui().version += 1;
}

/// 설치된 것 그리기 (obj_wood_crafting_table Draw에서 호출, 횃불은 기본 그리기를 씁니다).
/// 부술 대상으로 고른 것은 place.outline이 true일 때만 흰 1px 테두리를 그립니다.
function placeable_draw_instance(_inst)
{
    with (_inst)
    {
        if (!variable_instance_exists(id, "placed_record")) { draw_self(); continue; }
        var info = placeable_info(item_id);
        var wobble = shake_time > 0 ? round(sin(shake_time * 70) * 1 * (shake_time / 0.2)) : 0;
        // 벽에 건 횃불은 쇠 받침과 함께 벽 옆면에 그립니다 (scr_wild_time).
        if (variable_instance_exists(id, "wall_mounted") && wall_mounted) { wild_wall_torch_draw(id, wobble); continue; }
        var bottom = is_undefined(info) ? (cell_row + 1) * BUILD_TILE - 1 : placeable_base_y(info, cell_row);
        if (variable_instance_exists(id, "lift")) bottom -= lift;   // 선반 위에 놓인 것은 그림자도 같이 올립니다
        // 횃불은 떨어진 아이템 그림자와 비슷한 크기(가로 4, 세로 1.5), 작업대는 조금 더 큽니다.
        if (object_index == obj_torch) draw_ground_shadow(x, bottom, 4, 1.5);
        else if (!is_undefined(info) && variable_struct_exists(info, "shadow_dy"))
            draw_ground_shadow(x, bottom + info.shadow_dy, info.shadow_w, info.shadow_h); // 묘목처럼 그림자 위치를 따로 정한 것
        else draw_ground_shadow(x, bottom, 6, 2);
        if (!is_undefined(info) && info.outline && placeable_ui().target == id)
        {
            outline_request_sprite(sprite_index, image_index, x + wobble, y, image_xscale, image_yscale, depth);
        }
        var see_hole = see_through_begin(depth);   // 주인공을 가리면 둘레만 투명하게 (scr_see_through)
        draw_sprite_ext(sprite_index, image_index, x + wobble, y, image_xscale, image_yscale, 0, c_white, 1);
        see_through_end(see_hole);
        if (flash > 0)
        {
            gpu_set_fog(true, c_white, 0, 1);
            draw_sprite_ext(sprite_index, image_index, x + wobble, y, image_xscale, image_yscale, 0, c_white, flash * 0.6);
            gpu_set_fog(false, c_white, 0, 1);
        }
    }
}

// ---- 나무 의자 (앉기) ------------------------------------------------------------------
// 설치한 의자를 마우스로 가리키고(흰 테두리) E를 누르면 앉습니다. 앉는 그림이 없어서 의자와 겹쳐서 서 있고,
// E를 다시 누르면 일어납니다. 앉아서 이동키를 누르면 바라보는 방향만 바뀝니다.

/// 앉은 동안 주인공을 의자 위에 붙잡아 둡니다.
function seat_hold(_hero)
{
    var chair = _hero.seat;
    var foot = wild_hero_feet(_hero) - _hero.y;
    _hero.x = chair.x;
    _hero.y = chair.y + 6 - foot;   // 발이 의자 아래쪽 근처에 오도록 (몸이 의자 등받이에 겹침)
    _hero.image_index = _hero.idle_frame(_hero.facing);
    _hero.depth = chair.depth - 1;   // 의자보다 한 단계 앞
}

/// 일어납니다. 의자는 지나다닐 수 없는 칸이라, 앉기 전에 서 있던 자리로 돌려보냅니다.
function seat_stand(_hero)
{
    if (variable_instance_exists(_hero, "seat_from_x"))
    {
        _hero.x = _hero.seat_from_x;
        _hero.y = _hero.seat_from_y;
    }
    _hero.seat = noone;
}

/// 플레이어 Step에서 부릅니다 (cutting_board_step 바로 뒤).
function seat_step(_hero)
{
    if (!variable_instance_exists(_hero, "seat")) _hero.seat = noone;
    var pressed = keyboard_check_pressed(ord("E"));
    if (_hero.seat != noone)
    {
        // 이동키로는 일어나지 않습니다 (바라보는 방향만 바뀜). E로 일어납니다.
        if (!instance_exists(_hero.seat) || pressed) { seat_stand(_hero); return; }
        seat_hold(_hero);
        return;
    }
    if (!pressed || _hero.inventory_open || !room_is_field()) return;
    if (building_ui().selected != noone || !is_undefined(building_held_blueprint(_hero))) return;
    var target = placeable_ui().target;
    if (!instance_exists(target) || target.object_index != obj_wooden_chair
        || point_distance(_hero.x, _hero.y, target.x, target.y) > BOARD_REACH) return;
    // 식당 손님이 쓰는 의자에는 앉을 수 없습니다 (scr_restaurant_service).
    if (restaurant_chair_taken(target)) return;
    _hero.seat = target;
    _hero.seat_from_x = _hero.x;   // 일어날 때 돌아올 자리
    _hero.seat_from_y = _hero.y;
    _hero.facing = HeroFacing.Down;
    seat_hold(_hero);
}

// ---- 나무 선반 (오토타일) ------------------------------------------------------------

/// 이 방에 같은 아이템이 이 칸에 설치돼 있으면 true.
function placeable_has_at(_item_id, _col, _row)
{
    var records = placeable_records();
    var room_name = building_room_key();
    for (var i = 0; i < array_length(records); i++)
    {
        var p = records[i];
        if (p.item_id == _item_id && p.col == _col && p.row == _row && p.room_name == room_name) return true;
    }
    return false;
}

/// 이 칸의 선반 오토타일 칸 번호 (이웃 8칸: 모서리는 양옆이 모두 선반일 때만 셉니다).
function placeable_autotile_cell(_item_id, _col, _row)
{
    var n = placeable_has_at(_item_id, _col, _row - 1);
    var e = placeable_has_at(_item_id, _col + 1, _row);
    var so = placeable_has_at(_item_id, _col, _row + 1);
    var w = placeable_has_at(_item_id, _col - 1, _row);
    var mask = (n ? 1 : 0) | (e ? 4 : 0) | (so ? 16 : 0) | (w ? 64 : 0);
    if (n && e && placeable_has_at(_item_id, _col + 1, _row - 1)) mask |= 2;
    if (e && so && placeable_has_at(_item_id, _col + 1, _row + 1)) mask |= 8;
    if (so && w && placeable_has_at(_item_id, _col - 1, _row + 1)) mask |= 32;
    if (w && n && placeable_has_at(_item_id, _col - 1, _row - 1)) mask |= 128;
    terrain_autotile_initialize();
    return global.terrain_autotile_lookup[mask];
}

/// 선반 오토타일 한 칸을 그립니다 (시트는 9칸 너비, 0번 열은 비어 있음 = 야생 벽 타일과 같은 배치).
function placeable_shelf_draw_cell(_cell, _x, _y, _alpha, _colour)
{
    var sheet = wild_sheet_tile(_cell);
    draw_sprite_part_ext(spr_wooden_shelf_tile, 0, (sheet mod 9) * BUILD_TILE, (sheet div 9) * BUILD_TILE,
        BUILD_TILE, BUILD_TILE, _x, _y, 1, 1, _colour, _alpha);
}

/// obj_wooden_shelf Draw: 이웃이 바뀔 때만 칸 번호를 다시 구합니다 (placeable_ui().version).
function placeable_shelf_draw(_inst)
{
    with (_inst)
    {
        if (!variable_instance_exists(id, "placed_record")) return;
        var info = placeable_info(item_id);
        var ui = placeable_ui();
        if (!variable_instance_exists(id, "shelf_version") || shelf_version != ui.version)
        {
            shelf_version = ui.version;
            shelf_cell = placeable_autotile_cell(item_id, cell_col, cell_row);
        }
        var wobble = shake_time > 0 ? round(sin(shake_time * 70) * 1 * (shake_time / 0.2)) : 0;
        var gx = cell_col * BUILD_TILE + wobble;
        var gy = cell_row * BUILD_TILE;
        var previous_filter = gpu_get_texfilter();
        gpu_set_texfilter(false);
        if (!is_undefined(info) && info.outline && ui.target == id)
        {
            outline_request_cell(shelf_cell, gx, gy, depth);
        }
        placeable_shelf_draw_cell(shelf_cell, gx, gy, 1, c_white);
        if (flash > 0)
        {
            gpu_set_fog(true, c_white, 0, 1);
            placeable_shelf_draw_cell(shelf_cell, gx, gy, flash * 0.6, c_white);
            gpu_set_fog(false, c_white, 0, 1);
        }
        gpu_set_texfilter(previous_filter);
    }
}

/// 설치 미리보기 (obj_blueprint_area 미리보기 인스턴스의 Draw에서 호출, 맨 앞 깊이).
/// 칸은 spr_build_area의 빨강(불가, 1번 프레임)/초록(가능, 2번 프레임), 그 위에 아이템을 반투명하게 그립니다.
function placeable_draw_preview()
{
    var preview = placeable_ui().preview;
    if (!is_struct(preview)) return;
    var info = placeable_info(preview.item_id);
    if (is_undefined(info)) return;
    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    // 벽 횃불 미리보기는 벽 위에 보이도록 obj_wild_controller Draw가 그립니다 (wild_wall_torch_draw_preview).
    if (variable_struct_exists(preview, "wall") && preview.wall)
    {
        gpu_set_texfilter(previous_filter);
        return;
    }
    var cell_x = preview.col * BUILD_TILE;
    var cell_y = preview.row * BUILD_TILE;
    building_draw_overlay(preview.ok ? BUILD_OVERLAY_OK : BUILD_OVERLAY_BLOCKED, cell_x, cell_y, preview.w, preview.h, 1);
    if (variable_struct_exists(info, "autotile") && info.autotile)
    {
        // 이웃 선반에 맞춘 오토타일 모양으로 미리 보여 줍니다.
        placeable_shelf_draw_cell(placeable_autotile_cell(preview.item_id, preview.col, preview.row), cell_x, cell_y, 0.6,
            preview.ok ? c_white : make_color_rgb(255, 120, 110));
        gpu_set_texfilter(previous_filter);
        return;
    }
    var sprite = object_get_sprite(info.object);
    if (sprite_exists(sprite))
    {
        var px = cell_x + preview.w * BUILD_TILE * 0.5;
        var py = placeable_origin_y(info, preview.row) - placeable_lift(info, preview.col, preview.row);
        var frame = placeable_frame(info);
        draw_sprite_ext(sprite, frame, px, py, 1, 1, 0, preview.ok ? c_white : make_color_rgb(255, 120, 110), 0.6);
    }
    gpu_set_texfilter(previous_filter);
}
