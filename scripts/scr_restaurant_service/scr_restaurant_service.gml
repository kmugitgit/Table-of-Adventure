/// 식당 영업 (rm_restaurant_inside): 메뉴판, 영업 시작/종료, 손님, 서빙, 결제.
///
/// - 식당 안에서는 왼쪽 단축키 칸의 지도(M) 대신 메뉴판 아이콘(spr_restaurant_UI, M)이 보이고,
///   M을 누르면 가방과 함께 메뉴판 창이 열립니다. 칸 수는 식당 레벨 1: 5칸, 2: 9칸, 3: 18칸.
/// - 메뉴판 창: 상자처럼 음식을 칸에 넣지만 음식은 줄지 않고 아이콘만 등록됩니다. 등록된 칸을 클릭하면 뺍니다.
///   아래 버튼으로 영업 시작/영업 종료. M, Tab, ESC로 닫습니다.
///   메뉴는 식당마다 따로 저장됩니다 (건축 구역 기록의 menu, scr_building 저장/불러오기).
/// - 영업 중에는 빈 의자가 있으면 손님이 한 명씩(3~10초 간격) 문에서 들어와 빈 의자까지 걸어가 앉습니다.
///   빈 의자가 없으면 자리가 빌 때까지 새 손님은 들어오지 않습니다.
/// - 손님 상태: 입장(enter) → 착석(seated) → 주문 대기(wait) → 식사(eat) → 퇴장(leave).
///   주문 대기 중에는 머리 위 말풍선에 주문한 음식 아이콘이 보이고, 시간제한이 없습니다.
/// - 주문한 음식을 핫바에서 골라 든 채 손님 가까이 가면 "E 음식 건네기". E: 1개를 건네고 테이블 위에 음식이 놓입니다.
///   들고 있는 음식이 주문과 다르면 건넬 수 없고 음식도 줄지 않습니다.
/// - 테이블 위 음식은 떨어뜨린 아이템과 같은 프레임·크기로, 그림자 없이 10px 위에 그립니다. 식사 8초 뒤 판매가만큼 골드를 받고(+G 표시), 손님은 일어나 문으로 걸어 나갑니다.
///   손님이 의자 칸을 벗어나면 그 의자는 다시 빈 의자가 됩니다.
/// - 손님 그림은 몸·눈·머리카락·옷 파츠를 손님마다 무작위로 골라 겹쳐 그립니다. 프레임 배치는 주인공과 같고,
///   앉는 그림이 아직 없어서 의자와 겹쳐 서 있습니다.
/// - 식당을 나가면 영업은 끝나고 손님도 사라집니다.

// ---- 설정 ------------------------------------------------------------------------

#macro RESTAURANT_EAT_SECONDS 8        // 식사 시간 (초)
#macro RESTAURANT_SIT_SECONDS 0.6      // 앉은 뒤 주문하기까지 (초)
#macro RESTAURANT_SERVE_REACH 28       // 서빙할 수 있는 거리 (px, 주인공 발 ~ 손님 발)
#macro RESTAURANT_CUSTOMER_SPEED 40    // 손님 걷는 속도 (초당 px)
#macro RESTAURANT_POPUP_SECONDS 1.4    // +G 표시 시간 (초)
#macro RESTAURANT_MENU_SLOTS 18        // 메뉴판 칸 최대 수 (실제로 쓰는 칸은 식당 레벨에 따름, restaurant_menu_capacity)
#macro RESTAURANT_GAP_MIN 3            // 다음 손님이 들어오기까지 최소 (초)
#macro RESTAURANT_GAP_MAX 10           // 다음 손님이 들어오기까지 최대 (초)
#macro RESTAURANT_SALE_XP 1            // 음식 하나를 팔 때 얻는 경험치

/// 메뉴판에 올릴 수 있는 음식 (지금은 "음식" 분류인 꿀사과·그림자베리·하트비트만).
/// price: 손님이 내는 판매가(G). items: 이 메뉴로 건넬 수 있는 아이템 id (하트비트는 일반·고품질 모두).
/// 새 메뉴는 여기에 한 줄 추가하면 됩니다.
function restaurant_menu_catalog()
{
    static catalog = [
        { id: "obj_HoneyApple", name: "꿀사과", price: 30, items: ["obj_HoneyApple", "obj_HoneyApple_quality_high"] },
        { id: "obj_ShadowBerry", name: "그림자베리", price: 20, items: ["obj_ShadowBerry", "obj_ShadowBerry_quality_high"] },
        { id: "crop_HeartBeet", name: "하트비트", price: 50, items: ["crop_HeartBeet_normal", "crop_HeartBeet_high"] },
        { id: "obj_HeartBeet_salad", name: "하트비트 샐러드", price: 90, items: ["obj_HeartBeet_salad", "obj_HeartBeet_salad_quality_high"] },
        { id: "obj_fruit_salad", name: "과일 샐러드", price: 100, items: ["obj_fruit_salad", "obj_fruit_salad_quality_high"] }
    ];
    return catalog;
}

function restaurant_menu_entry(_id)
{
    var catalog = restaurant_menu_catalog();
    for (var i = 0; i < array_length(catalog); i++) if (catalog[i].id == _id) return catalog[i];
    return undefined;
}

/// 이 아이템으로 이 메뉴를 건넬 수 있으면 true.
function restaurant_menu_accepts(_entry, _item_id)
{
    if (!is_struct(_entry) || !is_string(_item_id)) return false;
    for (var i = 0; i < array_length(_entry.items); i++) if (_entry.items[i] == _item_id) return true;
    return false;
}

/// 메뉴 아이콘으로 쓸 아이템 정의.
function restaurant_menu_icon_item(_entry)
{
    return inventory_get_item(_entry.items[0]);
}

// ---- 상태 ------------------------------------------------------------------------

function restaurant_service()
{
    if (!variable_global_exists("restaurant_service_state") || !is_struct(global.restaurant_service_state))
        global.restaurant_service_state = {
            open: false, menu_open: false, anim: 1, hover: -1, spawn_timer: 0,
            popups: [], notice: "", notice_time: 0,
            serve_target: noone, serve_ok: false, serve_wrong: false,
            // 이번 영업 기록과, 영업 종료 후 띄우는 결과창 (undefined면 닫힘)
            stats: { visitors: 0, sold: 0, gold: 0, xp: 0 }, result: undefined
        };
    return global.restaurant_service_state;
}

/// obj_restaurant_inside Create: 식당에 들어올 때마다 영업은 꺼진 상태로 시작합니다.
function restaurant_service_room_start()
{
    var s = restaurant_service();
    s.open = false;
    s.menu_open = false;
    s.popups = [];
    s.spawn_timer = 0;
    s.notice_time = 0;
    s.serve_target = noone;
    s.result = undefined;
}

/// 일시정지·도감·개발자 창이 열려 있으면 손님도 멈춥니다.
function restaurant_service_paused()
{
    if (variable_global_exists("developer") && global.developer.open) return true;
    var menu = instance_find(obj_title_menu, 0);
    if (menu == noone) return false;
    return menu.menu_page != TitleMenuPage.Playing || menu.item_book_open;
}

/// 지금 들어와 있는 식당의 건축 구역 기록 (메뉴를 저장하는 곳), 없으면 undefined.
function restaurant_current_area()
{
    var state = restaurant_inside_state();
    if (!is_struct(state)) return undefined;
    var areas = building_areas();
    for (var i = 0; i < array_length(areas); i++)
        if (variable_struct_exists(areas[i], "uid") && areas[i].uid == state.uid) return areas[i];
    return undefined;
}

/// 메뉴판 칸 (식당마다 따로, RESTAURANT_MENU_SLOTS칸). 칸마다 메뉴 id, 빈 칸은 "".
/// 음식은 상자처럼 넣지만 소비되지 않고 아이콘만 등록됩니다. 개발자 이동처럼 식당 기록 없이 들어오면 임시 칸을 씁니다.
function restaurant_menu_slots()
{
    var area = restaurant_current_area();
    var slots;
    if (is_undefined(area))
    {
        if (!variable_global_exists("restaurant_menu_loose") || !is_array(global.restaurant_menu_loose)) global.restaurant_menu_loose = [];
        slots = global.restaurant_menu_loose;
    }
    else
    {
        if (!variable_struct_exists(area, "menu") || !is_array(area.menu)) area.menu = [];
        slots = area.menu;
    }
    var old_count = array_length(slots);
    if (old_count != RESTAURANT_MENU_SLOTS)
    {
        array_resize(slots, RESTAURANT_MENU_SLOTS);
        for (var i = old_count; i < RESTAURANT_MENU_SLOTS; i++) slots[i] = "";
    }
    for (var i = 0; i < RESTAURANT_MENU_SLOTS; i++)
        if (!is_string(slots[i]) || is_undefined(restaurant_menu_entry(slots[i]))) slots[i] = "";
    return slots;
}

/// 메뉴판에 쓸 수 있는 칸 수: 식당 레벨 1은 5칸, 2는 9칸, 3 이상은 18칸.
function restaurant_menu_capacity()
{
    var area = restaurant_current_area();
    var level = is_undefined(area) ? 1 : restaurant_area_level(area);
    if (level >= 3) return 18;
    if (level == 2) return 9;
    return 5;
}

/// 등록된 메뉴 id 목록 (빈 칸 제외, 쓸 수 있는 칸 안에서만).
function restaurant_menu_list()
{
    var slots = restaurant_menu_slots();
    var result = [];
    var capacity = restaurant_menu_capacity();
    for (var i = 0; i < capacity; i++) if (slots[i] != "") array_push(result, slots[i]);
    return result;
}

function restaurant_menu_has(_id)
{
    var slots = restaurant_menu_slots();
    var capacity = restaurant_menu_capacity();
    for (var i = 0; i < capacity; i++) if (slots[i] == _id) return true;
    return false;
}

/// 이 아이템이 메뉴판에 올릴 수 있는 음식이면 그 메뉴, 아니면 undefined.
function restaurant_menu_for_item(_item_id)
{
    var catalog = restaurant_menu_catalog();
    for (var i = 0; i < array_length(catalog); i++) if (restaurant_menu_accepts(catalog[i], _item_id)) return catalog[i];
    return undefined;
}

/// 아이템을 메뉴판 칸에 등록합니다 (_index < 0이면 첫 빈 칸). 아이템은 줄지 않습니다. 등록했으면 true.
function restaurant_menu_register(_item_id, _index)
{
    var entry = restaurant_menu_for_item(_item_id);
    if (is_undefined(entry)) { restaurant_notice("등록할 수 없는 아이템입니다."); return false; }
    var slots = restaurant_menu_slots();
    if (_index >= 0 && slots[_index] == entry.id) return false;
    if (restaurant_menu_has(entry.id)) { restaurant_notice("이미 등록된 메뉴입니다."); return false; }
    if (_index < 0)
    {
        var capacity = restaurant_menu_capacity();
        for (var i = 0; i < capacity; i++) if (slots[i] == "") { _index = i; break; }
        if (_index < 0) { restaurant_notice("메뉴판이 가득 찼습니다."); return false; }
    }
    slots[_index] = entry.id;
    return true;
}

function restaurant_notice(_text)
{
    var s = restaurant_service();
    s.notice = _text;
    s.notice_time = 2.5;
}

// ---- 의자 ------------------------------------------------------------------------

/// 손님이 쓰고 있는(가는 중·앉아 있음·아직 의자 칸을 벗어나지 않음) 의자면 true.
function restaurant_chair_taken(_chair)
{
    if (!instance_exists(obj_restaurant_customer)) return false;
    var taken = false;
    with (obj_restaurant_customer)
        if (kind == "customer" && chair == _chair && !chair_released) taken = true;
    return taken;
}

/// 빈 의자 목록 (손님도 주인공도 앉지 않은 설치된 나무 의자).
function restaurant_chairs_free()
{
    var result = [];
    var hero = instance_find(obj_main_chr_girl, 0);
    var hero_seat = (hero != noone && variable_instance_exists(hero, "seat")) ? hero.seat : noone;
    with (obj_wooden_chair)
    {
        if (!variable_instance_exists(id, "placed_record")) continue;
        if (id == hero_seat || restaurant_chair_taken(id)) continue;
        array_push(result, id);
    }
    return result;
}

function restaurant_chair_count()
{
    var count = 0;
    with (obj_wooden_chair) if (variable_instance_exists(id, "placed_record")) count++;
    return count;
}

/// 의자 옆(위·아래·왼쪽·오른쪽)에 붙은 테이블: { facing, x, y, depth }. 음식은 그 테이블 칸 위에 놓입니다.
/// 테이블이 없으면 아래를 보고, 음식은 의자 앞에 놓습니다.
function restaurant_chair_table(_chair)
{
    var dirs = [[0, -1, HeroFacing.Up], [0, 1, HeroFacing.Down], [-1, 0, HeroFacing.Left], [1, 0, HeroFacing.Right]];
    for (var i = 0; i < array_length(dirs); i++)
    {
        var c = _chair.cell_col + dirs[i][0];
        var r = _chair.cell_row + dirs[i][1];
        var table = placeable_at_cell(c, r);
        if (table != noone && table.object_index == obj_wooden_table)
        {
            // 2x2 테이블의 위쪽 줄에 붙은 의자(위쪽 2칸, 좌우 위쪽)는 음식을 5px, 아래쪽 줄(아래쪽 2칸, 좌우 아래쪽)은 3px 아래로.
            var upper = r == table.cell_row;
            return { facing: dirs[i][2], x: (c + 0.5) * BUILD_TILE, y: (r + 0.5) * BUILD_TILE - 4, depth: table.depth - 1,
                dish_dy: upper ? 5 : 3 };
        }
    }
    return { facing: HeroFacing.Down, x: _chair.x, y: (_chair.cell_row + 1) * BUILD_TILE - 2, depth: _chair.depth - 2, dish_dy: 0 };
}

// ---- 길 찾기 ----------------------------------------------------------------------

/// 바닥 칸 격자로 (_sx,_sy) -> (_gx,_gy) 길을 찾습니다 (발 좌표). 막는 설치물(테이블·선반·의자 등) 칸은 피하고,
/// _open_col/_open_row 칸(가려는 의자)만 열어 둡니다. 첫 점(출발점)은 빼고 돌려주며, 길이 없으면 undefined.
function restaurant_path_points(_sx, _sy, _gx, _gy, _open_col, _open_row)
{
    var grid = mp_grid_create(RESTAURANT_IN_COL0 * BUILD_TILE, RESTAURANT_IN_ROW0 * BUILD_TILE,
        RESTAURANT_IN_COLS, RESTAURANT_IN_ROWS, BUILD_TILE, BUILD_TILE);
    var records = placeable_records();
    var key = building_room_key();
    for (var i = 0; i < array_length(records); i++)
    {
        var p = records[i];
        if (p.room_name != key) continue;
        var info = placeable_info(p.item_id);
        if (is_undefined(info) || !info.blocks) continue;
        for (var r = p.row; r < p.row + placeable_cell_h(info); r++)
            for (var c = p.col; c < p.col + placeable_cell_w(info); c++)
                if (restaurant_inside_floor_cell(c, r)) mp_grid_add_cell(grid, c - RESTAURANT_IN_COL0, r - RESTAURANT_IN_ROW0);
    }
    if (_open_col >= 0) mp_grid_clear_cell(grid, _open_col - RESTAURANT_IN_COL0, _open_row - RESTAURANT_IN_ROW0);
    var path = path_add();
    var result = undefined;
    if (mp_grid_path(grid, path, _sx, _sy, _gx, _gy, false))
    {
        result = [];
        for (var n = 1; n < path_get_number(path); n++)
            array_push(result, { x: path_get_point_x(path, n), y: path_get_point_y(path, n) });
        if (array_length(result) == 0) array_push(result, { x: _gx, y: _gy });
    }
    path_delete(path);
    mp_grid_destroy(grid);
    return result;
}

// ---- 손님 ------------------------------------------------------------------------

/// 문에서 손님 한 명을 만들고 _chair까지 걷게 합니다. 길이 없으면 noone.
function restaurant_customer_spawn(_chair)
{
    var door = restaurant_inside_door_point();
    var goal_x = (_chair.cell_col + 0.5) * BUILD_TILE;
    var goal_y = (_chair.cell_row + 0.5) * BUILD_TILE;
    var points = restaurant_path_points(door.x, door.y, goal_x, goal_y, _chair.cell_col, _chair.cell_row);
    if (is_undefined(points)) return noone;
    array_insert(points, 0, { x: door.x, y: door.y });   // 문 밖에서 문 안쪽으로 먼저 들어옵니다
    var inst = instance_create_depth(door.x, door.y, -round(door.y), obj_restaurant_customer, { kind: "customer" });
    inst.sprite_index = spr_body;
    // 아래부터 그리는 순서: 몸, 눈, 머리카락, 옷
    inst.looks = [
        spr_body,
        choose(spr_eyes_black, spr_eyes_brown, spr_eyes_green, spr_eyes_red),
        choose(spr_hair_black, spr_hair_brown, spr_hair_red, spr_hair_white, spr_hair_yellow),
        choose(spr_cloth_gray, spr_cloth_green, spr_cloth_purple, spr_cloth_red),
    ];
    inst.image_speed = 0;
    inst.foot = (sprite_get_bbox_bottom(spr_body) - sprite_get_yoffset(spr_body)) * inst.image_yscale;
    inst.fx = door.x;
    inst.fy = door.y + 14;
    inst.state = "enter";
    inst.chair = _chair;
    inst.chair_released = false;
    inst.path = points;
    inst.path_i = 0;
    inst.exiting = false;
    inst.facing = HeroFacing.Up;
    inst.walk_phase = 0;
    inst.timer = 0;
    inst.alpha = 0;
    inst.order = undefined;
    inst.order_time = 0;
    inst.dish = noone;
    inst.spot = undefined;
    restaurant_customer_place(inst, true);
    return inst;
}

/// 발 좌표(fx, fy)에 맞춰 위치·깊이·그림 프레임을 정합니다.
function restaurant_customer_place(_inst, _walking)
{
    var walk_frames = [6, 19, 45, 32];   // 주인공과 같은 배치: 방향마다 6장 서기, 6장 걷기
    var idle_frames = [0, 13, 39, 26];
    _inst.x = _inst.fx;
    _inst.y = _inst.fy - _inst.foot;
    _inst.depth = -round(_inst.fy);
    var start = _walking ? walk_frames[_inst.facing] : idle_frames[_inst.facing];
    var available = max(1, min(6, sprite_get_number(_inst.sprite_index) - start));
    _inst.image_index = start + (floor(_inst.walk_phase) mod available);
}

/// 앉은 동안: 주인공이 의자에 앉을 때(seat_hold)처럼 의자와 겹쳐 서고, 의자보다 한 단계 앞에 그립니다.
function restaurant_customer_hold_seat(_inst, _dt)
{
    var chair = _inst.chair;
    _inst.walk_phase += 10 * _dt;
    _inst.fx = chair.x;
    _inst.fy = chair.y + 6;
    restaurant_customer_place(_inst, false);
    _inst.depth = chair.depth - 1;
}

/// 길을 따라 걷습니다. 끝까지 갔으면 true.
function restaurant_customer_walk(_inst, _dt)
{
    var move_left = RESTAURANT_CUSTOMER_SPEED * _dt;
    while (move_left > 0 && _inst.path_i < array_length(_inst.path))
    {
        var target = _inst.path[_inst.path_i];
        var dx = target.x - _inst.fx;
        var dy = target.y - _inst.fy;
        var dist = point_distance(0, 0, dx, dy);
        if (dist > 0.01)
        {
            if (abs(dx) >= abs(dy)) _inst.facing = dx >= 0 ? HeroFacing.Right : HeroFacing.Left;
            else _inst.facing = dy >= 0 ? HeroFacing.Down : HeroFacing.Up;
        }
        if (dist <= move_left)
        {
            _inst.fx = target.x;
            _inst.fy = target.y;
            move_left -= dist;
            _inst.path_i += 1;
        }
        else
        {
            _inst.fx += dx / dist * move_left;
            _inst.fy += dy / dist * move_left;
            move_left = 0;
        }
    }
    _inst.walk_phase += 10 * _dt;
    restaurant_customer_place(_inst, true);
    return _inst.path_i >= array_length(_inst.path);
}

/// 일어나서 문으로 걸어 나갑니다 (식사를 마쳤거나 의자가 없어졌을 때).
function restaurant_customer_leave(_inst)
{
    if (instance_exists(_inst.dish)) instance_destroy(_inst.dish);
    _inst.dish = noone;
    _inst.order = undefined;
    var door = restaurant_inside_door_point();
    var open_col = -1;
    var open_row = -1;
    if (instance_exists(_inst.chair) && !_inst.chair_released && _inst.state != "enter")
    {
        // 의자 칸 가운데에서 일어나 출발합니다 (의자 칸은 막힌 칸이라 길 찾기에서만 열어 둡니다).
        open_col = _inst.chair.cell_col;
        open_row = _inst.chair.cell_row;
        _inst.fx = (open_col + 0.5) * BUILD_TILE;
        _inst.fy = (open_row + 0.5) * BUILD_TILE;
    }
    var points = restaurant_path_points(_inst.fx, _inst.fy, door.x, door.y, open_col, open_row);
    if (is_undefined(points)) points = [{ x: door.x, y: door.y }];
    _inst.path = points;
    _inst.path_i = 0;
    _inst.exiting = false;
    _inst.state = "leave";
}

/// 주문: 메뉴판에 등록된 음식 중 하나. 등록된 것이 없으면 undefined.
function restaurant_customer_pick_order()
{
    var list = restaurant_menu_list();
    var choices = [];
    for (var i = 0; i < array_length(list); i++)
    {
        var entry = restaurant_menu_entry(list[i]);
        if (!is_undefined(entry)) array_push(choices, entry);
    }
    if (array_length(choices) == 0) return undefined;
    return choices[irandom(array_length(choices) - 1)];
}

/// obj_restaurant_customer Step.
function restaurant_customer_step(_inst)
{
    if (_inst.kind != "customer" || restaurant_service_paused()) return;
    var dt = min(delta_time / 1000000, 0.05);
    var seated_state = _inst.state == "seated" || _inst.state == "wait" || _inst.state == "eat";
    // 앉아 있는데 의자가 부서졌으면 (식사 중이어도) 그냥 나갑니다.
    if ((seated_state || _inst.state == "enter") && !instance_exists(_inst.chair))
    {
        _inst.chair_released = true;
        restaurant_customer_leave(_inst);
        return;
    }
    switch (_inst.state)
    {
        case "enter":   // 입장: 문에서 빈 의자까지 걷기
            _inst.alpha = min(1, _inst.alpha + dt * 4);
            if (restaurant_customer_walk(_inst, dt))
            {
                var spot = restaurant_chair_table(_inst.chair);
                _inst.spot = spot;
                _inst.facing = spot.facing;
                _inst.state = "seated";
                _inst.timer = RESTAURANT_SIT_SECONDS;
                restaurant_customer_hold_seat(_inst, dt);
            }
            break;

        case "seated":  // 착석: 잠깐 앉아 있다가 주문
            restaurant_customer_hold_seat(_inst, dt);
            _inst.timer -= dt;
            if (_inst.timer <= 0)
            {
                _inst.order = restaurant_customer_pick_order();
                if (is_undefined(_inst.order)) restaurant_customer_leave(_inst);
                else
                {
                    _inst.state = "wait";
                    _inst.order_time = 0;
                }
            }
            break;

        case "wait":    // 주문 대기: 시간제한 없음
            restaurant_customer_hold_seat(_inst, dt);
            _inst.order_time += dt;
            break;

        case "eat":     // 식사: 8초 뒤 결제하고 퇴장
            restaurant_customer_hold_seat(_inst, dt);
            if (instance_exists(_inst.dish)) restaurant_eat_particles(_inst.dish, dt);
            _inst.timer -= dt;
            if (_inst.timer <= 0)
            {
                restaurant_customer_pay(_inst);
                restaurant_customer_leave(_inst);
            }
            break;

        case "leave":   // 퇴장: 문까지 걷고, 문 밖으로 나가며 사라짐
            var done = restaurant_customer_walk(_inst, dt);
            if (!_inst.chair_released)
            {
                if (!instance_exists(_inst.chair)
                    || floor(_inst.fx / BUILD_TILE) != _inst.chair.cell_col || floor(_inst.fy / BUILD_TILE) != _inst.chair.cell_row)
                    _inst.chair_released = true;   // 의자 칸을 벗어나면 다시 빈 의자
            }
            var door = restaurant_inside_door_point();
            if (_inst.fy > door.y) _inst.alpha = clamp(1 - (_inst.fy - door.y) / 14, 0, 1);
            if (done)
            {
                if (_inst.exiting)
                {
                    // 손님이 나가면 다음 손님은 3~10초 뒤에 들어옵니다.
                    var gap_state = restaurant_service();
                    gap_state.spawn_timer = max(gap_state.spawn_timer, random_range(RESTAURANT_GAP_MIN, RESTAURANT_GAP_MAX));
                    instance_destroy(_inst);
                    return;
                }
                _inst.exiting = true;
                _inst.path = [{ x: door.x, y: door.y + 14 }];
                _inst.path_i = 0;
            }
            break;
    }
}

/// 음식 그림(한 프레임)에서 불투명한 픽셀 색을 모아 둡니다. 먹는 파티클 색으로 씁니다.
function restaurant_dish_colours(_sprite, _frame)
{
    static cache = {};
    var key = string(_sprite) + "_" + string(_frame);
    if (variable_struct_exists(cache, key)) return cache[$ key];
    var w = sprite_get_width(_sprite);
    var h = sprite_get_height(_sprite);
    var colours = [];
    var surf = surface_create(w, h);
    surface_set_target(surf);
    draw_clear_alpha(c_black, 0);
    draw_sprite(_sprite, _frame, sprite_get_xoffset(_sprite), sprite_get_yoffset(_sprite));
    surface_reset_target();
    var buf = buffer_create(w * h * 4, buffer_fixed, 1);
    buffer_get_surface(buf, surf, 0);
    surface_free(surf);
    for (var i = 0; i < w * h; i++)
    {
        var r = buffer_peek(buf, i * 4, buffer_u8);
        var g = buffer_peek(buf, i * 4 + 1, buffer_u8);
        var b = buffer_peek(buf, i * 4 + 2, buffer_u8);
        var a = buffer_peek(buf, i * 4 + 3, buffer_u8);
        if (a >= 200 && r + g + b > 90) array_push(colours, make_colour_rgb(r, g, b));
    }
    buffer_delete(buf);
    if (array_length(colours) == 0) array_push(colours, c_white);
    cache[$ key] = colours;
    return colours;
}

/// 식사 중 음식에서 튀는 작은 조각들 (색은 음식 그림에서 가져옴). 음식 인스턴스(dish)에 담습니다.
function restaurant_eat_particles(_dish, _dt)
{
    if (!variable_instance_exists(_dish, "parts")) { _dish.parts = []; _dish.part_t = 0; }
    for (var i = array_length(_dish.parts) - 1; i >= 0; i--)
    {
        var p = _dish.parts[i];
        p.life -= _dt;
        if (p.life <= 0) { array_delete(_dish.parts, i, 1); continue; }
        p.vy += 140 * _dt;
        p.x += p.vx * _dt;
        p.y += p.vy * _dt;
    }
    if (!variable_instance_exists(_dish, "colours") || !is_array(_dish.colours)) return;
    _dish.part_t -= _dt;
    if (_dish.part_t > 0) return;
    _dish.part_t = random_range(0.12, 0.25);
    var count = irandom_range(1, 2);
    for (var n = 0; n < count; n++)
    {
        array_push(_dish.parts, {
            x: random_range(-4, 4), y: -2,
            vx: random_range(-16, 16), vy: -random_range(28, 50),
            life: random_range(0.35, 0.6), size: choose(1, 1, 2),
            col: _dish.colours[irandom(array_length(_dish.colours) - 1)]
        });
    }
}

/// E로 건넸을 때: 말풍선을 없애고 테이블 위에 음식을 놓고 식사를 시작합니다.
function restaurant_customer_serve(_inst, _item_id)
{
    var spot = is_struct(_inst.spot) ? _inst.spot : restaurant_chair_table(_inst.chair);
    _inst.spot = spot;
    var dish = instance_create_depth(spot.x, spot.y, spot.depth, obj_restaurant_customer, { kind: "dish" });
    dish.dish_item = _item_id;
    dish.dish_dy = variable_struct_exists(spot, "dish_dy") ? spot.dish_dy : 0;
    _inst.dish = dish;
    _inst.state = "eat";
    _inst.timer = RESTAURANT_EAT_SECONDS;
}

/// 식사를 마치면 판매가만큼 골드를 주고 테이블 위에 "+N G"를 잠깐 띄웁니다.
function restaurant_customer_pay(_inst)
{
    if (!is_struct(_inst.order)) return;
    var price = round(_inst.order.price * skill_customer_pay_multiplier());   // 요리 스킬 "단골 손님"
    if (!variable_global_exists("player_gold")) global.player_gold = 0;
    global.player_gold += price;
    player_stats_add_xp(RESTAURANT_SALE_XP);
    var stats = restaurant_service().stats;
    stats.sold += 1;
    stats.gold += price;
    stats.xp += RESTAURANT_SALE_XP;
    var spot = is_struct(_inst.spot) ? _inst.spot : { x: _inst.x, y: _inst.y };
    array_push(restaurant_service().popups, { x: spot.x, y: spot.y - 6, text: "+" + string(price) + " G", t: 0 });
    sfx_play(snd_pickup_item, 0.08);
}

/// 손님의 파츠를 지금 프레임으로 겹쳐 그립니다.
function restaurant_customer_draw_parts(_inst, _x, _y, _alpha)
{
    for (var i = 0; i < array_length(_inst.looks); i++)
        draw_sprite_ext(_inst.looks[i], _inst.image_index, _x, _y, _inst.image_xscale, _inst.image_yscale, 0, c_white, _alpha);
}

/// obj_restaurant_customer Draw: 손님(그림자 + 파츠) 또는 테이블 위 음식.
function restaurant_customer_draw(_inst)
{
    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    if (_inst.kind == "dish")
    {
        var item = inventory_get_item(_inst.dish_item);
        if (is_struct(item) && variable_struct_exists(item, "sprite") && sprite_exists(item.sprite))
        {
            // 먹는 음식: 떨어뜨린 아이템(obj_item_drop Draw)과 같은 프레임·크기(1배)로, 그림자 없이 테이블 위 10px 올려 그립니다.
            var frame = inventory_world_frame(item);
            var cx = round(_inst.x);
            var cy = round(_inst.y) - 8 + (variable_instance_exists(_inst, "dish_dy") ? _inst.dish_dy : 0);   // 테이블 위 8px, 의자 자리에 따라 아래로
            draw_sprite_ext(item.sprite, frame, cx + sprite_get_xoffset(item.sprite) - sprite_get_width(item.sprite) / 2,
                cy + sprite_get_yoffset(item.sprite) - sprite_get_height(item.sprite) / 2, 1, 1, 0, item.colour, 1);
            if (!variable_instance_exists(_inst, "colours")) _inst.colours = restaurant_dish_colours(item.sprite, frame);
            if (variable_instance_exists(_inst, "parts"))
            {
                for (var pidx = 0; pidx < array_length(_inst.parts); pidx++)
                {
                    var part = _inst.parts[pidx];
                    draw_set_alpha(clamp(part.life / 0.2, 0, 1));
                    draw_set_colour(part.col);
                    var px = round(cx + part.x);
                    var py = round(cy + part.y);
                    draw_rectangle(px, py, px + part.size - 1, py + part.size - 1, false);
                }
                draw_set_alpha(1);
                draw_set_colour(c_white);
            }
        }
        gpu_set_texfilter(previous_filter);
        return;
    }
    var seated = _inst.state == "seated" || _inst.state == "wait" || _inst.state == "eat";
    if (!seated) draw_ground_shadow(_inst.x, _inst.fy, 5, 2);
    restaurant_customer_draw_parts(_inst, _inst.x, _inst.y, _inst.alpha);
    gpu_set_texfilter(previous_filter);
}

// ---- 영업 (obj_restaurant_inside Step) --------------------------------------------

function restaurant_service_step()
{
    var s = restaurant_service();
    var dt = min(delta_time / 1000000, 0.05);
    if (s.notice_time > 0) s.notice_time = max(0, s.notice_time - dt);
    for (var i = array_length(s.popups) - 1; i >= 0; i--)
    {
        s.popups[i].t += dt;
        if (s.popups[i].t >= RESTAURANT_POPUP_SECONDS) array_delete(s.popups, i, 1);
    }
    if (!restaurant_inside_room() || !s.open || restaurant_service_paused()) return;
    s.spawn_timer -= dt;
    if (s.spawn_timer > 0) return;
    s.spawn_timer = 0.5;   // 못 들어오면 0.5초 뒤 다시 확인
    if (array_length(restaurant_menu_list()) == 0) return;
    // 한 명씩: 앞 손님이 자리에 앉을 때까지 다음 손님은 들어오지 않습니다.
    var entering = false;
    with (obj_restaurant_customer) if (kind == "customer" && state == "enter") entering = true;
    if (entering) return;
    var chairs = restaurant_chairs_free();
    while (array_length(chairs) > 0)
    {
        var k = irandom(array_length(chairs) - 1);
        if (restaurant_customer_spawn(chairs[k]) != noone)
        {
            s.spawn_timer = random_range(RESTAURANT_GAP_MIN, RESTAURANT_GAP_MAX);
            s.stats.visitors += 1;
            return;
        }
        array_delete(chairs, k, 1);   // 길이 막힌 의자는 건너뜁니다
    }
}

function restaurant_service_toggle_open()
{
    var s = restaurant_service();
    if (s.open)
    {
        s.open = false;
        // 남은 손님은 모두 돌아갑니다. 식사 중인 손님은 계산을 하고 나가서 결과에 포함됩니다.
        with (obj_restaurant_customer)
        {
            if (kind != "customer" || state == "leave") continue;
            if (state == "eat") restaurant_customer_pay(id);
            restaurant_customer_leave(id);
        }
        s.result = { visitors: s.stats.visitors, sold: s.stats.sold, gold: s.stats.gold, xp: s.stats.xp };
        with (obj_main_chr_girl) inventory_close();
        s.menu_open = false;
        sfx_play(snd_inventory_close);
        return;
    }
    if (array_length(restaurant_menu_list()) == 0)
    {
        restaurant_notice("등록된 메뉴가 없습니다.");
        return;
    }
    s.open = true;
    s.stats = { visitors: 0, sold: 0, gold: 0, xp: 0 };
    s.result = undefined;
    s.spawn_timer = 0.8;
    sfx_play(snd_pickup_item, 0.05);
    if (restaurant_chair_count() == 0) restaurant_notice("앉을 의자가 없습니다.");
    else restaurant_notice("영업을 시작했습니다.");
}

// ---- 서빙 (obj_main_chr_girl Step) -----------------------------------------------

/// 주인공 근처에서 주문을 기다리는 가장 가까운 손님, 없으면 noone.
function restaurant_serve_candidate(_hero)
{
    if (!instance_exists(obj_restaurant_customer)) return noone;
    var feet = wild_hero_feet(_hero);
    var best = noone;
    var best_d = RESTAURANT_SERVE_REACH;
    with (obj_restaurant_customer)
    {
        if (kind != "customer" || state != "wait") continue;
        var d = point_distance(_hero.x, feet, fx, fy);
        if (d <= best_d) { best = id; best_d = d; }
    }
    return best;
}

/// 들고 있는 음식이 주문과 같으면 E로 1개를 건넵니다. 건넸으면 E 입력을 지워서 의자·상자 등이 같은 E를 받지 않게 합니다.
function restaurant_service_hero_step(_hero)
{
    var s = restaurant_service();
    s.serve_target = noone;
    s.serve_ok = false;
    s.serve_wrong = false;
    // 영업 결과창: E, Enter 또는 왼쪽 클릭으로 닫습니다 (ESC는 ui_escape_close_window).
    if (is_struct(s.result) && restaurant_inside_room() && !restaurant_service_paused()
        && (keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_enter) || mouse_check_button_pressed(mb_left)))
    {
        s.result = undefined;
        keyboard_clear(ord("E"));
        sfx_play(snd_inventory_close);
        return;
    }
    restaurant_menu_key_step(_hero);
    if (!restaurant_inside_room() || _hero.inventory_open || restaurant_service_paused()) return;
    var target = restaurant_serve_candidate(_hero);
    if (target == noone) return;
    s.serve_target = target;
    var slot_index = _hero.inventory_selected_slot;
    var slot = slot_index < array_length(global.inventory_slots) ? global.inventory_slots[slot_index] : undefined;
    var held_id = is_struct(slot) ? slot.id : "";
    s.serve_ok = restaurant_menu_accepts(target.order, held_id);
    if (!s.serve_ok)
    {
        // 다른 메뉴 음식을 들고 있으면 "주문과 다른 음식" 안내만 보여 줍니다 (음식은 그대로).
        var catalog = restaurant_menu_catalog();
        for (var i = 0; i < array_length(catalog); i++) if (restaurant_menu_accepts(catalog[i], held_id)) s.serve_wrong = true;
        return;
    }
    if (!keyboard_check_pressed(ord("E"))) return;
    slot.quantity -= 1;
    if (slot.quantity <= 0) global.inventory_slots[slot_index] = undefined;
    restaurant_customer_serve(target, held_id);
    sfx_play(snd_pickup_item, 0.08);
    s.serve_target = noone;
    keyboard_clear(ord("E"));
}

// ---- 메뉴판 창 (인벤토리 위, 나무 상자 창과 같은 자리) -----------------------------
// 식당 안에서 M: 가방과 메뉴판 창이 함께 열립니다. 상자처럼 음식을 메뉴판 칸에 넣지만(집어서 클릭, 또는 가방에서 Shift+클릭)
// 음식은 줄지 않고 아이콘만 등록됩니다. 메뉴판 칸을 클릭하면 등록을 뺍니다. 아래 줄의 버튼으로 영업 시작/종료.
// M, Tab, ESC로 가방을 닫으면 메뉴판도 닫힙니다.

function restaurant_menu_is_open()
{
    return restaurant_service().menu_open;
}

/// 주인공 Step (restaurant_service_hero_step 맨 앞): M으로 메뉴판 열기/닫기, 가방이 닫히면 메뉴판도 닫기.
function restaurant_menu_key_step(_hero)
{
    var s = restaurant_service();
    if (!restaurant_inside_room()) { s.menu_open = false; return; }
    if (s.menu_open && !_hero.inventory_open) s.menu_open = false;
    if (!keyboard_check_pressed(ord("M")) || restaurant_service_paused() || player_is_dead()) return;
    if (s.menu_open)
    {
        s.menu_open = false;
        _hero.inventory_close();
        return;
    }
    // 나무 상자·도마 창이 열려 있으면 그 창이 먼저입니다.
    if (chest_open(_hero) || cutting_board_open(_hero)) return;
    s.menu_open = true;
    s.hover = -1;
    if (!_hero.inventory_open)
    {
        _hero.inventory_open = true;
        sfx_play(snd_inventory_open);
    }
}

/// 창 위치: 나무 상자 창처럼 가방을 최대로 넓혔을 때의 위쪽 끝 위에 고정. 칸(한 줄 최대 9칸) + 아래 영업 줄.
/// 칸 수는 식당 레벨을 따릅니다 (5 / 9 / 18칸).
function restaurant_menu_layout(_hero)
{
    var inventory = _hero.inventory_layout();
    var scale = inventory.scale;
    var pad = _hero.inventory_padding;
    var size = _hero.inventory_slot_size;
    var step = _hero.inventory_slot_step;
    var strip = 34;
    var capacity = restaurant_menu_capacity();
    var cols = min(capacity, 9);
    var rows = ceil(capacity / cols);
    var width = pad * 2 + (cols - 1) * step + size;
    var height = pad * 2 + (rows - 1) * step + size + strip;
    var left = inventory.x + (inventory.width - width) * 0.5 * scale;
    var max_rows = INVENTORY_MAX_SLOTS div _hero.inventory_columns;
    var max_height = _hero.inventory_row_top(max_rows - 1, _hero.inventory_grid_top) + size + pad;
    var max_top = display_get_gui_height() - max_height * scale;
    var top = round(max(4 + 18 * scale, max_top - (height + 24) * scale));
    left = round(left);
    var strip_top = top + (pad + (rows - 1) * step + size + 6) * scale;
    var button_w = 96;
    var button = {
        x1: left + (width - pad - button_w) * scale, y1: strip_top,
        x2: left + (width - pad) * scale, y2: strip_top + 24 * scale
    };
    return {
        x: left, y: top, scale: scale, width: width, height: height, pad: pad, size: size, step: step,
        capacity: capacity, cols: cols,
        strip_top: strip_top, button: button
    };
}

function restaurant_menu_slot_bounds(_layout, _index)
{
    var left = _layout.x + (_layout.pad + (_index mod _layout.cols) * _layout.step) * _layout.scale;
    var top = _layout.y + (_layout.pad + (_index div _layout.cols) * _layout.step) * _layout.scale;
    return [left, top, left + _layout.size * _layout.scale, top + _layout.size * _layout.scale];
}

/// 마우스가 올라간 곳: 0~ 메뉴 칸, -2 영업 버튼, -1 없음.
function restaurant_menu_hover_index(_layout)
{
    var mx = device_mouse_x_to_gui(0);
    var my = device_mouse_y_to_gui(0);
    for (var i = 0; i < _layout.capacity; i++)
    {
        var b = restaurant_menu_slot_bounds(_layout, i);
        if (point_in_rectangle(mx, my, b[0], b[1], b[2], b[3])) return i;
    }
    var button = _layout.button;
    if (point_in_rectangle(mx, my, button.x1, button.y1, button.x2, button.y2)) return -2;
    return -1;
}

function restaurant_menu_pointer_over(_layout)
{
    return point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
        _layout.x, _layout.y, _layout.x + _layout.width * _layout.scale, _layout.y + _layout.height * _layout.scale);
}

/// 가방이 열려 있을 때 주인공 Step에서 부릅니다 (chest_handle_input 옆). 마우스가 창 위면 true (아이템 버리기를 막음).
/// 집은 음식으로 칸을 클릭하면 등록(음식은 손에 그대로), 빈 손으로 등록된 칸을 클릭하면 등록 해제.
function restaurant_menu_handle_input(_hero, _left_pressed, _right_pressed)
{
    var s = restaurant_service();
    if (!s.menu_open || !restaurant_inside_room()) return false;
    var layout = restaurant_menu_layout(_hero);
    s.hover = restaurant_menu_hover_index(layout);
    if (!restaurant_menu_pointer_over(layout)) return false;
    if (!_left_pressed && !_right_pressed) return true;
    if (_hero.inventory_drag_mode != "") return true;
    _hero.inventory_last_click_slot = -1;
    _hero.inventory_last_click_time = -1000;
    if (s.hover == -2)
    {
        if (_left_pressed) restaurant_service_toggle_open();
        return true;
    }
    if (s.hover < 0) return true;
    var slots = restaurant_menu_slots();
    var held = _hero.inventory_held_stack;
    if (is_struct(held))
    {
        if (restaurant_menu_register(held.id, s.hover)) sfx_play(snd_pickup_item, 0.08);
    }
    else if (slots[s.hover] != "")
    {
        slots[s.hover] = "";
        sfx_play(snd_pickup_item, 0.08);
    }
    return true;
}

/// 가방 칸 Shift+클릭: 그 음식을 첫 빈 메뉴판 칸에 등록합니다 (음식은 줄지 않음).
function restaurant_menu_store_from_bag(_hero, _slot_index)
{
    var slot = global.inventory_slots[_slot_index];
    if (!is_struct(slot)) return;
    if (restaurant_menu_register(slot.id, -1)) sfx_play(snd_pickup_item, 0.08);
}

/// 주인공 Draw GUI (chest_draw 바로 뒤).
function restaurant_menu_draw(_hero, _hover_enabled)
{
    var s = restaurant_service();
    if (!s.menu_open || !_hero.inventory_open || !restaurant_inside_room()) return;
    var layout = restaurant_menu_layout(_hero);
    var sc = layout.scale;
    var palette = _hero.inventory_colors;
    var open_anim = _hero.ui_inv_anim;
    var alpha = ui_ease_out_cubic(open_anim / 0.6);
    var rise = round((1 - ui_ease_out_cubic(open_anim)) * 14 * sc);
    var x1 = layout.x;
    var y1 = layout.y + rise;
    var x2 = x1 + layout.width * sc;
    var y2 = y1 + layout.height * sc;
    var slots = restaurant_menu_slots();

    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    var old_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    draw_set_font(_hero.inventory_font);

    // 나무 상자 창과 같은 나무 틀
    var ink = make_color_rgb(20, 15, 12);
    var gold_dark = make_color_rgb(132, 93, 47);
    draw_set_alpha(alpha * 0.45);
    draw_set_color(c_black);
    draw_rectangle(x1 + 3 * sc, y1 + 3 * sc, x2 + 3 * sc, y2 + 3 * sc, false);
    draw_set_alpha(alpha);
    draw_set_color(ink);
    draw_rectangle(x1, y1, x2, y2, false);
    draw_set_color(palette.wood);
    draw_rectangle(x1 + sc, y1 + sc, x2 - sc, y2 - sc, false);
    draw_set_color(palette.wood_highlight);
    draw_rectangle(x1 + 6 * sc, y1 + sc, x2 - 6 * sc, y1 + 2 * sc, false);
    draw_set_color(gold_dark);
    draw_rectangle(x1 + 4 * sc, y1 + 4 * sc, x2 - 4 * sc, y2 - 4 * sc, true);
    draw_set_color(palette.gold);
    draw_rectangle(x1 + 5 * sc, y1 + 5 * sc, x2 - 5 * sc, y2 - 5 * sc, true);

    // 제목 (패널 위에 붙임)
    draw_set_halign(fa_center);
    draw_set_valign(fa_bottom);
    var title_x = (x1 + x2) * 0.5;
    var title_y = y1 - 3 * sc;
    var title_text = "메뉴판 " + string(array_length(restaurant_menu_list())) + "/" + string(layout.capacity) + (s.open ? "  (영업 중)" : "");
    draw_set_color(palette.shadow);
    ui_draw_text_smooth(title_x + sc, title_y + sc, title_text, sc, sc, 0);
    draw_set_color(palette.parchment);
    ui_draw_text_smooth(title_x, title_y, title_text, sc, sc, 0);

    // 메뉴 칸: 등록된 음식 아이콘 (판매가는 아래 줄에 마우스를 올렸을 때)
    var hovered = _hover_enabled && open_anim >= 1 ? s.hover : -1;
    for (var i = 0; i < layout.capacity; i++)
    {
        var bounds = restaurant_menu_slot_bounds(layout, i);
        var left = bounds[0];
        var top = bounds[1] + rise;
        var right = bounds[2];
        var bottom = bounds[3] + rise;
        var is_hover = i == hovered;
        draw_set_alpha(alpha);
        draw_set_color(is_hover ? palette.bronze : palette.wood_highlight);
        draw_rectangle(left + sc, top, right - sc, bottom, false);
        draw_rectangle(left, top + sc, right, bottom - sc, false);
        draw_set_color(palette.shadow);
        draw_rectangle(left + 2 * sc, top + 2 * sc, right - 2 * sc, bottom - 2 * sc, false);
        var well = is_hover ? palette.selected_well : palette.well;
        draw_set_color(well);
        draw_rectangle(left + 3 * sc, top + 4 * sc, right - 3 * sc, bottom - 3 * sc, false);
        draw_set_color(merge_colour(well, palette.parchment, 0.12));
        draw_rectangle(left + 4 * sc, top + 4 * sc, right - 4 * sc, top + 4 * sc + max(1, floor(sc)) - 1, false);
        if (slots[i] == "") continue;
        var entry = restaurant_menu_entry(slots[i]);
        var icon_item = restaurant_menu_icon_item(entry);
        // 아이콘: 나무 상자 창(chest_draw)·인벤토리와 같은 크기 계산과 같은 그리기(codex_draw_item, 같은 프레임)를 씁니다.
        if (!is_undefined(icon_item) && icon_item.sprite != noone && sprite_exists(icon_item.sprite))
        {
            var icon_box = (layout.size - 6) * sc;
            var icon_source = max(sprite_get_width(icon_item.sprite), sprite_get_height(icon_item.sprite));
            var icon_size = icon_source * max(1, floor((icon_box - 2) / icon_source));
            var icon_cx = (left + right) * 0.5;
            var icon_cy = (top + bottom) * 0.5;
            codex_draw_item(icon_item, [icon_cx - icon_size * 0.5 - 1, icon_cy - icon_size * 0.5 - 1,
                icon_cx + icon_size * 0.5 + 1, icon_cy + icon_size * 0.5 + 1], true, true, true, alpha);
        }
    }

    // 아래 줄: 마우스를 올린 메뉴(이름·판매가), 알림, 또는 손님·빈 의자 수 / 영업 버튼
    var info_text;
    var info_dy = 0;   // 메뉴 이름·가격 두 줄은 6px 아래로
    var info_colour = palette.muted;
    if (hovered >= 0 && slots[hovered] != "")
    {
        var hover_entry = restaurant_menu_entry(slots[hovered]);
        info_text = hover_entry.name + " \n" + string(hover_entry.price) + "G";
        info_dy = 6 * sc;
        info_colour = palette.parchment;
    }
    else if (s.notice_time > 0)
    {
        info_text = s.notice;
        info_colour = palette.parchment;
    }
    else
    {
        var guests = 0;
        with (obj_restaurant_customer) if (kind == "customer") guests++;
        info_text = array_length(restaurant_menu_list()) == 0
            ? "메뉴를 등록하세요."
            : "손님 " + string(guests) + "명 · 빈 의자 " + string(array_length(restaurant_chairs_free())) + "개";
    }
    var button = layout.button;
    var bx1 = button.x1;
    var by1 = button.y1 + rise;
    var bx2 = button.x2;
    var by2 = button.y2 + rise;
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    draw_set_color(info_colour);
    var info_left = x1 + layout.pad * sc;
    var info_scale = ui_fit_scale(info_text, bx1 - info_left - 8 * sc, sc * 0.85);
    ui_draw_text_smooth(info_left, (by1 + by2) * 0.5 + info_dy, info_text, info_scale, info_scale, 0);

    var b_hover = hovered == -2;
    var b_colour = s.open ? make_color_rgb(150, 62, 50) : make_color_rgb(74, 122, 58);
    if (b_hover) b_colour = merge_colour(b_colour, c_white, 0.15);
    draw_set_color(ink);
    draw_rectangle(bx1, by1, bx2, by2, false);
    draw_set_color(b_colour);
    draw_rectangle(bx1 + sc, by1 + sc, bx2 - sc, by2 - 2 * sc, false);
    draw_set_color(b_hover ? palette.parchment : palette.gold);
    draw_rectangle(bx1 + 2 * sc, by1 + 2 * sc, bx2 - 2 * sc, by2 - 3 * sc, true);
    draw_set_halign(fa_center);
    draw_set_color(palette.parchment);
    ui_draw_text_smooth((bx1 + bx2) * 0.5, (by1 + by2) * 0.5 - sc, s.open ? "영업 종료" : "영업 시작", sc * 0.9, sc * 0.9, 0);

    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
}

// ---- 말풍선 · 건네기 안내 · +G (obj_main_chr_girl Draw GUI) ------------------------

/// 말풍선 아래쪽(꼬리 시작) 방 좌표 y. 머리 위 4px.
function restaurant_bubble_bottom(_inst)
{
    var head = _inst.y - (sprite_get_yoffset(_inst.sprite_index) - sprite_get_bbox_top(_inst.sprite_index)) * _inst.image_yscale;
    return round(head - 4 + sin(_inst.order_time * 3) * 1);
}

#macro RESTAURANT_BUBBLE_SIZE 14   // 말풍선 크기 (방 픽셀)
#macro RESTAURANT_BUBBLE_ICON 10   // 말풍선 안 음식 아이콘 크기 (방 픽셀)

/// 손님 머리 위 말풍선 (주문한 음식 아이콘). 화면 UI가 아니라 방 안(월드)에 그려서 메뉴판·가방 같은 UI 위로 튀어나오지 않습니다.
/// obj_restaurant_inside Draw End에서 그립니다 (모든 오브젝트 위, UI 아래).
function restaurant_draw_order_bubble(_inst)
{
    var item = restaurant_menu_icon_item(_inst.order);
    var pop = ui_ease_out_back(clamp(_inst.order_time / 0.25, 0, 1), 1.6);
    var size = round(RESTAURANT_BUBBLE_SIZE * pop);
    if (size < 2) return;
    var cx = round(_inst.x);
    var y2 = restaurant_bubble_bottom(_inst) - 3;
    var y1 = y2 - size;
    var x1 = cx - size div 2;
    var x2 = x1 + size;
    var tail = max(1, round(2 * pop));
    var ink = make_color_rgb(20, 15, 12);
    var paper = make_color_rgb(255, 232, 179);
    draw_set_color(ink);
    draw_rectangle(x1, y1 - 1, x2 - 1, y2, false);
    draw_rectangle(x1 - 1, y1, x2, y2 - 1, false);
    draw_triangle(cx - tail - 1, y2 - 1, cx + tail, y2 - 1, cx, y2 + tail + 1, false);
    draw_set_color(paper);
    draw_rectangle(x1, y1, x2 - 1, y2 - 1, false);
    draw_triangle(cx - tail, y2 - 1, cx + tail - 1, y2 - 1, cx, y2 + tail - 1, false);
    if (!is_undefined(item)) ui_draw_item_icon(item, cx, (y1 + y2) * 0.5, RESTAURANT_BUBBLE_ICON * pop, 1);
}

/// obj_restaurant_inside Draw End: 주문 말풍선.
function restaurant_service_draw_world()
{
    if (!restaurant_inside_room()) return;
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    draw_set_alpha(1);
    with (obj_restaurant_customer)
        if (kind == "customer" && state == "wait" && is_struct(order)) restaurant_draw_order_bubble(id);
    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
}

/// 영업 결과창 (화면 가운데). 글꼴은 부르는 쪽에서 정해 둡니다.
function restaurant_result_draw(_result, _palette, _sc)
{
    var sc = _sc;
    var gui_w = display_get_gui_width();
    var gui_h = display_get_gui_height();
    var w = 220 * sc;
    var h = 140 * sc;
    var x1 = round((gui_w - w) * 0.5);
    var y1 = round((gui_h - h) * 0.5);
    var ink = make_color_rgb(20, 15, 12);
    draw_set_alpha(0.55);
    draw_set_color(c_black);
    draw_rectangle(0, 0, gui_w, gui_h, false);
    draw_set_alpha(1);
    draw_set_color(ink);
    draw_rectangle(x1, y1, x1 + w, y1 + h, false);
    draw_set_color(_palette.wood);
    draw_rectangle(x1 + sc, y1 + sc, x1 + w - sc, y1 + h - sc, false);
    draw_set_color(_palette.gold);
    draw_rectangle(x1 + 5 * sc, y1 + 5 * sc, x1 + w - 5 * sc, y1 + h - 5 * sc, true);

    draw_set_valign(fa_top);
    draw_set_halign(fa_center);
    draw_set_color(_palette.gold);
    ui_draw_text_smooth(x1 + w * 0.5, y1 + 12 * sc, "영업 결과", sc * 1.2, sc * 1.2, 0);
    var labels = ["방문한 손님", "판매한 음식", "번 골드", "얻은 경험치"];
    var values = [string(_result.visitors) + "명", string(_result.sold) + "개", string(_result.gold) + " G", string(_result.xp)];
    for (var i = 0; i < array_length(labels); i++)
    {
        var line_y = y1 + (40 + i * 19) * sc;
        draw_set_color(_palette.parchment);
        draw_set_halign(fa_left);
        ui_draw_text_smooth(x1 + 22 * sc, line_y, labels[i], sc, sc, 0);
        draw_set_halign(fa_right);
        ui_draw_text_smooth(x1 + w - 22 * sc, line_y, values[i], sc, sc, 0);
    }
    draw_set_halign(fa_center);
    draw_set_color(_palette.gold);
    ui_draw_text_smooth(x1 + w * 0.5, y1 + h - 23 * sc, "E 또는 클릭으로 닫으세요.", sc * 0.8, sc * 0.8, 0);
}

function restaurant_service_draw_gui(_hero)
{
    if (!restaurant_inside_room() || view_camera[0] == -1) return;
    var s = restaurant_service();
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_font = draw_get_font();
    var old_h = draw_get_halign();
    var old_v = draw_get_valign();
    var old_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    draw_set_font(_hero.inventory_font);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_alpha(1);
    var palette = _hero.inventory_colors;
    var sc = min(display_get_gui_width() / 960, display_get_gui_height() / 540) * _hero.inventory_scale;
    var ink = make_color_rgb(20, 15, 12);

    // 건네기 안내는 말풍선(방 안에 그림) 바로 위에 붙입니다.
    var target_top = undefined;
    // 주인공 Step이 이번 프레임에 돌지 않으면(일시정지·낚시 등) 대상이 지난 프레임 값으로 남습니다.
    // 그 사이 손님이 식사를 시작하거나 나가서 주문(order)이 없어졌으면 안내를 그리지 않습니다.
    if (instance_exists(s.serve_target) && (s.serve_target.kind != "customer" || s.serve_target.state != "wait" || !is_struct(s.serve_target.order)))
        s.serve_target = noone;
    if (instance_exists(s.serve_target))
        target_top = building_room_to_gui(s.serve_target.x, restaurant_bubble_bottom(s.serve_target) - 3 - RESTAURANT_BUBBLE_SIZE - 1).y;

    // E 음식 주기 (주문한 음식을 들고 가까이 있을 때). 다른 메뉴 음식을 들고 있으면 안내만.
    var blocked = instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked;
    if (instance_exists(s.serve_target) && !_hero.inventory_open && !blocked && !is_undefined(target_top) && (s.serve_ok || s.serve_wrong))
    {
        var text = s.serve_ok ? s.serve_target.order.name + " 주기" : "주문과 다른 음식입니다.";
        var key_w = s.serve_ok ? 18 * sc : 0;
        var tw = string_width(text) * sc * 0.85 + 12 * sc + key_w;
        var th = 18 * sc;
        var anchor_x = building_room_to_gui(s.serve_target.x, 0).x;
        var hl = round(anchor_x - tw * 0.5);
        var ht = round(target_top - th - 6 * sc);
        draw_set_alpha(0.85);
        draw_set_color(ink);
        draw_rectangle(hl, ht, hl + tw, ht + th, false);
        draw_set_alpha(1);
        if (s.serve_ok) building_draw_key(hl + 3 * sc, ht + 2 * sc, "E", sc, palette);
        draw_set_color(s.serve_ok ? palette.parchment : make_color_rgb(235, 140, 120));
        ui_draw_text_smooth(hl + 6 * sc + key_w, ht + 2 * sc, text, sc * 0.85, sc * 0.85, 0);
    }

    // 결제 +N G: 테이블 위에서 떠오르며 사라집니다.
    draw_set_halign(fa_center);
    draw_set_valign(fa_bottom);
    for (var i = 0; i < array_length(s.popups); i++)
    {
        var p = s.popups[i];
        var k = p.t / RESTAURANT_POPUP_SECONDS;
        var point = building_room_to_gui(p.x, p.y);
        var py = point.y - ui_ease_out_cubic(clamp(k * 1.5, 0, 1)) * 18 * sc;
        var a = k < 0.65 ? 1 : clamp(1 - (k - 0.65) / 0.35, 0, 1);
        var ts = sc * 1.1;
        draw_set_alpha(a);
        draw_set_color(ink);
        ui_draw_text_smooth(point.x - sc, py, p.text, ts, ts, 0);
        ui_draw_text_smooth(point.x + sc, py, p.text, ts, ts, 0);
        ui_draw_text_smooth(point.x, py - sc, p.text, ts, ts, 0);
        ui_draw_text_smooth(point.x, py + sc, p.text, ts, ts, 0);
        draw_set_color(palette.gold);
        ui_draw_text_smooth(point.x, py, p.text, ts, ts, 0);
    }

    if (is_struct(s.result) && !blocked) restaurant_result_draw(s.result, palette, sc);

    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_h);
    draw_set_valign(old_v);
}
