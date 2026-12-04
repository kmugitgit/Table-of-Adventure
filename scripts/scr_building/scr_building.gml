/// 설계도와 건축 구역 (obj_blueprint, obj_build_area).
///
/// - 설계도는 obj_blueprint 하나로 여러 종류를 씁니다. 인벤토리 아이템 id가 "blueprint_<종류>"이고,
///   종류별 이름·크기·아이콘 프레임은 building_blueprints()에 있습니다. (도구가 obj_hoe 하나로
///   "hoe_wood", "hoe_iron"...을 쓰는 것과 같은 방식)
/// - 설계도를 손에 들면 obj_build_area 미리보기가 마우스를 따라 16px 칸에 맞춰 움직입니다.
///   설치 가능: 3번째 프레임(index 2, 초록) / 불가능: 2번째 프레임(index 1, 빨강).
///   왼쪽 클릭으로 설치하면 1번 프레임(index 0, 울타리)으로 남고 설계도 1장을 씁니다.
/// - spr_build_area는 48x48을 16px씩 3x3(9조각)으로 나눈 나인슬라이스입니다. 모서리는 그대로,
///   변과 가운데는 칸 수만큼 반복해서 그립니다(픽셀이 늘어나지 않게).
/// - 설치 불가: 물, 벽(절벽 윗면·옆면 포함), 나무·돌·덤불(그루터기 포함), 다른 건축 구역,
///   농장의 풍차·식당·작물. 맵 밖이나 빈 타일도 불가입니다.
/// - 설치된 구역은 global.build_areas에 저장되어 방을 다시 들어오거나 저장/불러오기 해도 유지됩니다.
/// - 설치된 구역도 오브젝트처럼 타일 커서로 고릅니다: 고르면 흰 테두리가 생기고 타일 커서는 숨습니다.
///   고른 상태에서 E를 누르면 전용 메뉴가 열립니다: 제거(X) / 이동(C) / 건설(E, 필요 재료 표시).
///   제거하면 설계도가 인벤토리로 돌아오고, 이동은 C를 한 번 더 누르면 취소됩니다.
///   건설은 지금은 재료만 소비합니다 (건설됨 표시만 남김).
/// - 미리보기 인스턴스(placed = false)가 방마다 하나 있어서 선택·메뉴·이동을 맡고 메뉴도 그립니다.

#macro BUILD_TILE 16
#macro BUILD_FRAME_PLACED 0    // 1번 프레임: 설치됨
#macro BUILD_FRAME_BLOCKED 1   // 2번 프레임: 설치 불가
#macro BUILD_FRAME_OK 2        // 3번 프레임: 설치 가능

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

function building_snapshot()
{
    return building_areas();
}

function building_restore(_saved)
{
    building_reset();
    if (!is_array(_saved)) return;
    for (var i = 0; i < min(array_length(_saved), 1000); i++)
    {
        var area = _saved[i];
        if (!is_struct(area)) continue;
        var room_name = variable_struct_get(area, "room_name");
        var blueprint_id = variable_struct_get(area, "blueprint_id");
        var col = variable_struct_get(area, "col");
        var row = variable_struct_get(area, "row");
        var width = variable_struct_get(area, "width");
        var height = variable_struct_get(area, "height");
        if (!is_string(room_name) || !is_string(blueprint_id)) continue;
        if (!is_numeric(col) || !is_numeric(row) || !is_numeric(width) || !is_numeric(height)) continue;
        if (col < 0 || row < 0 || width < 1 || height < 1 || width > 64 || height > 64) continue;
        array_push(global.build_areas, {
            room_name: room_name, blueprint_id: blueprint_id,
            col: floor(col), row: floor(row), width: floor(width), height: floor(height),
            built: variable_struct_get(area, "built") == true
        });
    }
}

/// 방에 들어올 때 (obj_main_chr_girl Create): 이 방의 설치된 구역과 미리보기 하나를 만듭니다.
function building_spawn_room()
{
    with (obj_build_area) instance_destroy();
    if (!variable_global_exists("build_click_block")) global.build_click_block = false;
    building_ui_reset();
    if (room != rm_main && room != rm_survival) return;
    var areas = building_areas();
    var room_name = room_get_name(room);
    for (var i = 0; i < array_length(areas); i++)
    {
        var area = areas[i];
        if (area.room_name != room_name) continue;
        building_create_area(area, true);
    }
    // 미리보기는 설계도를 들었을 때만 보입니다. 설치 전이라 벽·오브젝트보다 앞에 그립니다.
    var preview = building_create_area({ room_name: room_name, blueprint_id: "", col: 0, row: 0, width: 1, height: 1, built: false }, false);
    preview.depth = building_front_depth();
}

function building_create_area(_area, _placed)
{
    return instance_create_depth(_area.col * BUILD_TILE, _area.row * BUILD_TILE, building_depth(), obj_build_area, {
        placed: _placed, area: _placed ? _area : undefined, blueprint_id: _area.blueprint_id,
        cell_col: _area.col, cell_row: _area.row, cell_w: _area.width, cell_h: _area.height,
        image_index: _placed ? BUILD_FRAME_PLACED : BUILD_FRAME_BLOCKED,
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
function building_area_free(_col, _row, _w, _h, _ignore = undefined)
{
    if (_col < 0 || _row < 0) return false;
    if ((_col + _w) * BUILD_TILE > room_width || (_row + _h) * BUILD_TILE > room_height) return false;

    // 다른 건축 구역과 겹치면 불가.
    var areas = building_areas();
    var room_name = room_get_name(room);
    for (var i = 0; i < array_length(areas); i++)
    {
        var a = areas[i];
        if (a.room_name != room_name || a == _ignore) continue;
        if (_col < a.col + a.width && _col + _w > a.col && _row < a.row + a.height && _row + _h > a.row) return false;
    }

    // 주인공이 서 있는 자리(발 상자, 이동 충돌과 같은 크기)에는 설치할 수 없습니다.
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero != noone)
    {
        var feet = building_hero_feet_box(hero, hero.x, hero.y);
        if (feet.x2 > _col * BUILD_TILE && feet.x1 < (_col + _w) * BUILD_TILE
            && feet.y2 > _row * BUILD_TILE && feet.y1 < (_row + _h) * BUILD_TILE) return false;
    }

    if (room == rm_survival) return building_area_free_wild(_col, _row, _w, _h);
    if (room == rm_main) return building_area_free_farm(_col, _row, _w, _h);
    return false;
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
    with (obj_build_area)
    {
        if (blocked || !placed || id == moving) continue;
        var left = cell_col * BUILD_TILE;
        var top = cell_row * BUILD_TILE;
        if (_x2 > left && _x1 < left + cell_w * BUILD_TILE && _y2 > top && _y1 < top + cell_h * BUILD_TILE) blocked = true;
    }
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

    var blocked = false;
    with (obj_wild_resource)
    {
        if (blocked || removed) continue;   // 그루터기(stump)는 남아 있으니 막습니다
        var def = wild_resource_kind(resource_kind);
        if (cell_col < _col + _w && cell_col + def.footprint_w > _col
            && cell_row < _row + _h && cell_row + def.footprint_h > _row) blocked = true;
    }
    return !blocked;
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
    if (room != rm_main && room != rm_survival) return false;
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

/// 설치: 저장 목록에 넣고, 설치된 구역을 만들고, 설계도 1장을 씁니다.
function building_place(_hero, _blueprint_item, _col, _row, _w, _h)
{
    var area = {
        room_name: room_get_name(room), blueprint_id: _blueprint_item.blueprint_id,
        col: _col, row: _row, width: _w, height: _h, built: false
    };
    array_push(building_areas(), area);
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

/// spr_build_area(48x48 = 16px 3x3 조각)를 _w x _h 칸 크기로 그립니다.
/// 모서리는 한 번, 변과 가운데는 칸마다 반복합니다.
function building_draw_area(_frame, _x, _y, _w, _h, _alpha = 1)
{
    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    for (var r = 0; r < _h; r++)
    {
        var part_y = r == 0 ? 0 : (r == _h - 1 ? 2 : 1);
        for (var c = 0; c < _w; c++)
        {
            var part_x = c == 0 ? 0 : (c == _w - 1 ? 2 : 1);
            draw_sprite_part_ext(spr_build_area, _frame, part_x * BUILD_TILE, part_y * BUILD_TILE,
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
    building_draw_area(_inst.image_index, 1, 1, _inst.cell_w, _inst.cell_h);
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
    return undefined;
}

/// 칸 위에 설치된 구역 인스턴스, 없으면 noone.
function building_area_at_cell(_col, _row)
{
    var found = noone;
    with (obj_build_area)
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
    return ui.selected != noone || ui.moving != noone;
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
    else if (keyboard_check_pressed(ord("E"))) building_construct(ui.menu);
    else if (mouse_check_button_pressed(mb_right)) ui.menu = noone;
}

/// 제거: 기록과 인스턴스를 지우고 설계도를 인벤토리로 돌려줍니다 (가방이 차면 발밑에 떨어뜨림).
function building_remove(_hero, _inst)
{
    var ui = building_ui();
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
        item_drop_create(item_id, 1, feet.x, feet.y, room_get_name(room));
        building_message("가방이 가득 차서 설계도를 바닥에 내려놨어요.");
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
    inst.image_index = can_place ? BUILD_FRAME_OK : BUILD_FRAME_BLOCKED;
    if (can_place && !global.build_click_block && mouse_check_button_pressed(mb_left))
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
    _inst.image_index = BUILD_FRAME_PLACED;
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

/// 건설: 지금은 재료만 소비하고 건설됨으로 표시합니다.
function building_construct(_inst)
{
    var blueprint = building_blueprint(_inst.blueprint_id);
    if (is_undefined(blueprint)) return;
    if (_inst.area.built) { building_message("이미 건설했어요."); return; }
    var materials = blueprint.materials;
    for (var i = 0; i < array_length(materials); i++)
        if (building_item_count(materials[i].id) < materials[i].count)
        {
            building_message("재료가 부족해요.");
            return;
        }
    for (var i = 0; i < array_length(materials); i++) building_take_items(materials[i].id, materials[i].count);
    _inst.area.built = true;
    building_message("재료를 사용해 건설했어요.");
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
        // 구역 위쪽 가운데에 붙여서 그립니다.
        var anchor = building_room_to_gui(target.x + target.cell_w * BUILD_TILE * 0.5, target.y);
        var blueprint = building_blueprint(target.blueprint_id);
        var title = is_undefined(blueprint) ? "건축 구역" : blueprint.name;
        if (ui.menu == target && !is_undefined(blueprint))
        {
            var line_h = 18;
            var pad = 8;
            var rows = [
                { key: "X", text: "제거" },
                { key: "C", text: "이동" },
                { key: "E", text: target.area.built ? "건설 완료" : "건설" }
            ];
            var materials = blueprint.materials;
            var w = 150;
            var h = pad + 16 + 6 + array_length(rows) * line_h + (target.area.built ? 0 : array_length(materials) * 16) + pad;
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
                var dim = i == 2 && target.area.built;
                building_draw_key(cx, cy, rows[i].key, s, palette, dim ? 0.5 : 1);
                draw_set_color(dim ? palette.muted : palette.parchment);
                ui_draw_text_smooth(cx + 20 * s, cy, rows[i].text, s, s, 0);
                cy += line_h * s;
            }
            // 건설에 필요한 재료: 아이콘, 이름, 가진 수 / 필요한 수 (모자라면 빨강)
            if (!target.area.built)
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
            var hint = ui.moving == target ? "클릭: 놓기   C: 이동 취소" : "E: 메뉴";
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
