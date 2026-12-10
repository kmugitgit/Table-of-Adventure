// =============================================================================
// 화로 전용 창 (설치물 obj_brazier)
// - 설치한 화로를 마우스로 고르고(흰 테두리) 가까이서 E를 누르면 인벤토리와 함께 화로 창이 열립니다.
//   E, 멀어짐, 인벤토리 닫기(Tab)로 닫힙니다. 창을 닫아도 화로 안의 원석과 주괴는 그대로 남고, 제련도 계속됩니다.
// - 왼쪽 칸(재료)에는 구리 원석과 철 원석만 넣을 수 있고, 한 번에 한 종류만 들어갑니다 (칸당 99개).
//   원석 하나당 5초(FURNACE_SMELT_SECONDS)가 지나면 주괴 하나가 오른쪽 칸(결과)에 쌓입니다. 연료는 필요하지 않습니다.
//   결과 칸에 다른 주괴가 있거나 99개로 가득 차 있으면 제련이 멈춥니다.
// - 넣기: 아이템을 들고 재료 칸을 왼쪽 클릭하면 전부, 오른쪽 클릭하면 하나, 가방 칸을 Shift+클릭하면 그 칸의 전부가 들어갑니다.
// - 꺼내기: 빈손으로 칸을 왼쪽 클릭하면 손에, Shift+클릭하면 가방으로 옮깁니다 (결과 칸은 꺼내기만 가능).
// - 상태는 설치 기록(placed_record.furnace)에 저장되어, 저장/불러오기·방 이동 뒤에도 이어집니다.
// - 제련 목록은 furnace_recipes()에 항목만 더하면 늘어납니다.
// =============================================================================

#macro FURNACE_REACH 72
#macro FURNACE_SMELT_SECONDS 5     // 원석 하나를 녹이는 시간 (초)
#macro FURNACE_STACK_MAX 99
#macro FURNACE_REJECT "녹일 수 없는 아이템입니다."

/// 제련 목록: input 원석 -> result 주괴. 시간은 모두 FURNACE_SMELT_SECONDS.
function furnace_recipes()
{
    static recipes = [
        { input: "obj_raw_copper", result: "obj_copper_bar" },
        { input: "obj_raw_iron", result: "obj_iron_bar" }
    ];
    return recipes;
}

/// 원석 id에 맞는 제련 항목, 없으면 undefined.
function furnace_recipe_for(_item_id)
{
    var recipes = furnace_recipes();
    for (var i = 0; i < array_length(recipes); i++)
        if (recipes[i].input == _item_id) return recipes[i];
    return undefined;
}

/// 설치 기록에 붙은 화로 상태 (없으면 만듭니다).
/// in_id/in_n: 재료 칸, out_id/out_n: 결과 칸, t: 지금 녹이는 원석의 진행 시간(초).
function furnace_data(_record)
{
    if (!variable_struct_exists(_record, "furnace") || !is_struct(_record.furnace))
        _record.furnace = { in_id: "", in_n: 0, out_id: "", out_n: 0, t: 0 };
    return _record.furnace;
}

/// 저장 파일에서 읽은 화로 상태를 검사해서 쓸 수 있는 모양으로 돌려줍니다.
function furnace_sanitize(_saved)
{
    var data = { in_id: "", in_n: 0, out_id: "", out_n: 0, t: 0 };
    var in_id = variable_struct_get(_saved, "in_id");
    var in_n = variable_struct_get(_saved, "in_n");
    var out_id = variable_struct_get(_saved, "out_id");
    var out_n = variable_struct_get(_saved, "out_n");
    var progress = variable_struct_get(_saved, "t");
    if (is_string(in_id) && is_numeric(in_n) && in_n >= 1 && !is_undefined(furnace_recipe_for(in_id)))
    {
        data.in_id = in_id;
        data.in_n = clamp(floor(in_n), 1, FURNACE_STACK_MAX);
    }
    if (is_string(out_id) && is_numeric(out_n) && out_n >= 1 && !is_undefined(inventory_get_item(out_id)))
    {
        data.out_id = out_id;
        data.out_n = clamp(floor(out_n), 1, FURNACE_STACK_MAX);
    }
    if (is_numeric(progress)) data.t = clamp(progress, 0, FURNACE_SMELT_SECONDS);
    return data;
}

// ---- 제련 진행 ---------------------------------------------------------------------

/// 화로 하나의 시간을 _dt초 진행합니다. 막혀 있으면 (결과 칸이 다른 주괴 / 가득 참) 멈춥니다.
function furnace_tick(_data, _dt)
{
    if (_data.in_n <= 0) { _data.t = 0; return; }
    var recipe = furnace_recipe_for(_data.in_id);
    if (is_undefined(recipe)) return;
    _data.t += _dt;
    while (_data.t >= FURNACE_SMELT_SECONDS && _data.in_n > 0)
    {
        if (_data.out_n > 0 && (_data.out_id != recipe.result || _data.out_n >= FURNACE_STACK_MAX))
        {
            _data.t = FURNACE_SMELT_SECONDS;   // 다 녹았지만 놓을 자리가 없어 기다립니다
            return;
        }
        _data.t -= FURNACE_SMELT_SECONDS;
        _data.in_n -= 1;
        _data.out_id = recipe.result;
        _data.out_n += 1;
        if (_data.in_n <= 0) { _data.in_id = ""; _data.t = 0; }
    }
}

/// 설치된 모든 화로를 진행합니다 (플레이어 Step에서 매 프레임 한 번). 다른 방의 화로도 함께 흐릅니다.
function furnace_tick_all(_dt)
{
    var records = placeable_records();
    for (var i = 0; i < array_length(records); i++)
    {
        var record = records[i];
        if (record.item_id != "obj_brazier" || !variable_struct_exists(record, "furnace")) continue;
        furnace_tick(record.furnace, _dt);
    }
}

/// 화로를 부수거나 식당을 철거할 때: 안에 든 원석과 주괴를 바닥에 떨어뜨립니다.
function furnace_spill(_record, _x, _y, _room_key)
{
    if (!variable_struct_exists(_record, "furnace") || !is_struct(_record.furnace)) return;
    var data = _record.furnace;
    if (data.in_n > 0) item_drop_create(data.in_id, data.in_n, _x + random_range(-6, 6), _y, _room_key);
    if (data.out_n > 0) item_drop_create(data.out_id, data.out_n, _x + random_range(-6, 6), _y, _room_key);
    _record.furnace = { in_id: "", in_n: 0, out_id: "", out_n: 0, t: 0 };
}

// ---- 열기 / 닫기 ---------------------------------------------------------------------

function furnace_state(_hero)
{
    if (!variable_instance_exists(_hero, "furnace_ui"))
        _hero.furnace_ui = { open: false, inst: noone, message: "", message_time: 0 };
    return _hero.furnace_ui;
}

function furnace_open(_hero)
{
    if (!variable_instance_exists(_hero, "furnace_ui")) return false;
    return _hero.furnace_ui.open && instance_exists(_hero.furnace_ui.inst);
}

function furnace_say(_state, _text)
{
    _state.message = _text;
    _state.message_time = 1.8;
}

function furnace_close(_hero)
{
    var state = furnace_state(_hero);
    state.open = false;
    state.inst = noone;
    state.message = "";
    state.message_time = 0;
}

/// 플레이어 Step에서 부릅니다 (cooking_table_step 바로 뒤): 고른 화로 근처에서 E로 화로 창을 열고 닫습니다.
function furnace_step(_hero)
{
    furnace_tick_all(ui_dt());
    var state = furnace_state(_hero);
    var pressed = keyboard_check_pressed(ord("E"));
    if (state.open)
    {
        if (pressed || !_hero.inventory_open || !instance_exists(state.inst)
            || point_distance(_hero.x, _hero.y, state.inst.x, state.inst.y) > FURNACE_REACH)
        {
            furnace_close(_hero);
            if (_hero.inventory_open) _hero.inventory_close();
        }
        else if (state.message_time > 0) state.message_time -= ui_dt();
        return;
    }
    if (!pressed || _hero.inventory_open) return;
    if (!room_is_field()) return;
    // 설계도 구역 메뉴(E)와 겹치지 않게, 구역을 가리키거나 설계도를 들고 있을 때는 건드리지 않습니다.
    if (building_ui().selected != noone || !is_undefined(building_held_blueprint(_hero))) return;
    // 마우스로 고른(흰 테두리가 보이는) 화로에서만 열립니다. 멀리 있는 것은 제외.
    var target = placeable_ui().target;
    if (!instance_exists(target) || target.object_index != obj_brazier
        || point_distance(_hero.x, _hero.y, target.x, target.y) > FURNACE_REACH) return;
    furnace_data(target.placed_record);
    state.open = true;
    state.inst = target;
    state.message = "";
    state.message_time = 0;
    _hero.inventory_open = true;
    sfx_play(snd_inventory_open);
}

// ---- 창 배치 --------------------------------------------------------------------------

/// 조리대·상자 창과 같은 자리·너비 (인벤토리 위). 가운데 진행 막대, 왼쪽 재료 칸, 오른쪽 결과 칸, 아래 상태 글.
function furnace_layout(_hero)
{
    var inventory = _hero.inventory_layout();
    var scale = inventory.scale;
    var pad = _hero.inventory_padding;
    var size = _hero.inventory_slot_size;
    var step = _hero.inventory_slot_step;
    var width = pad * 2 + (CHEST_COLUMNS - 1) * step + size;
    var cs = size * 1.5;
    var height = pad + cs + 4 + pad;
    var left = inventory.x + (inventory.width - width) * 0.5 * scale;
    var max_rows = INVENTORY_MAX_SLOTS div _hero.inventory_columns;
    var max_height = _hero.inventory_row_top(max_rows - 1, _hero.inventory_grid_top) + size + pad;
    var max_top = display_get_gui_height() - max_height * scale;
    var top = max_top - (height + 24) * scale;
    var bar_half = 42;
    return {
        x: round(left), y: round(max(4 + 18 * scale, top)), scale: scale, width: width, height: height,
        pad: pad, size: size, cs: cs,
        cx: width * 0.5, slot_cy: pad + cs * 0.5 + 2,
        bar_half: bar_half, slot_dx: bar_half + 12 + cs * 0.5,   // 가운데에서 재료/결과 칸 중심까지
        status_y: 0
    };
}

/// 칸의 화면 영역 [왼, 위, 오른, 아래]. part: "input", "output", "bar".
function furnace_bounds(_layout, _part)
{
    var s = _layout.scale;
    var cs = _layout.cs;
    var cx = _layout.cx;
    if (_part == "input") cx -= _layout.slot_dx;
    else if (_part == "output") cx += _layout.slot_dx;
    if (_part == "bar")
    {
        var bar_w = _layout.bar_half * 2;
        var bar_h = 10;
        var bl = _layout.x + (_layout.cx - _layout.bar_half) * s;
        var bt = _layout.y + (_layout.slot_cy - bar_h * 0.5) * s;
        return [bl, bt, bl + bar_w * s, bt + bar_h * s];
    }
    var left = _layout.x + (cx - cs * 0.5) * s;
    var top = _layout.y + (_layout.slot_cy - cs * 0.5) * s;
    return [left, top, left + cs * s, top + cs * s];
}

function furnace_pointer_over(_layout)
{
    return point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
        _layout.x, _layout.y, _layout.x + _layout.width * _layout.scale, _layout.y + _layout.height * _layout.scale);
}

/// 마우스가 가리키는 칸 ("input" / "output"), 없으면 "".
function furnace_hover(_layout)
{
    var pointer_x = device_mouse_x_to_gui(0);
    var pointer_y = device_mouse_y_to_gui(0);
    var parts = ["input", "output"];
    for (var p = 0; p < array_length(parts); p++)
    {
        var b = furnace_bounds(_layout, parts[p]);
        if (point_in_rectangle(pointer_x, pointer_y, b[0], b[1], b[2], b[3])) return parts[p];
    }
    return "";
}

// ---- 넣기·꺼내기 ----------------------------------------------------------------------

/// _stack에서 _amount개까지 재료 칸에 넣습니다. 넣은 개수를 돌려주고, 못 넣으면 안내 문구를 띄웁니다.
function furnace_deposit(_state, _data, _stack, _amount)
{
    if (is_undefined(furnace_recipe_for(_stack.id)))
    {
        furnace_say(_state, FURNACE_REJECT);
        return 0;
    }
    if (_data.in_n > 0 && _data.in_id != _stack.id)
    {
        furnace_say(_state, "다른 종류의 원석이 들어 있습니다.");
        return 0;
    }
    var moved = min(_amount, _stack.quantity, FURNACE_STACK_MAX - _data.in_n);
    if (moved <= 0)
    {
        furnace_say(_state, "재료 칸이 가득 찼습니다.");
        return 0;
    }
    _data.in_id = _stack.id;
    _data.in_n += moved;
    _state.message_time = 0;
    return moved;
}

/// 칸의 내용을 손에 들거나 (Shift면) 가방으로 옮깁니다. 가방에 다 못 넣으면 남는 만큼은 칸에 남깁니다.
/// _from_input이 true면 재료 칸, false면 결과 칸. 옮겼으면 true.
function furnace_take(_hero, _state, _data, _from_input)
{
    var item_id = _from_input ? _data.in_id : _data.out_id;
    var count = _from_input ? _data.in_n : _data.out_n;
    if (count <= 0) return false;
    var remaining = 0;
    if (keyboard_check(vk_shift))
    {
        remaining = inventory_stack_add(item_id, count);
        if (remaining >= count) { furnace_say(_state, "가방이 가득 찼습니다."); return false; }
    }
    else
    {
        _hero.inventory_held_stack = inventory_make_slot(item_id, count);
        _hero.inventory_held_source = -1;
    }
    if (_from_input)
    {
        _data.in_n = remaining;
        if (remaining <= 0) { _data.in_id = ""; _data.t = 0; }
    }
    else
    {
        _data.out_n = remaining;
        if (remaining <= 0) _data.out_id = "";
    }
    if (!_from_input) codex_discover(inventory_get_item(item_id).object_id);
    sfx_play(snd_pickup_item, 0.08);
    return true;
}

/// 인벤토리가 열려 있을 때 플레이어 Step에서 부릅니다.
/// 마우스가 화로 창 위에 있으면 true (이때는 아이템 버리기를 막습니다).
function furnace_handle_input(_hero, _left_pressed, _right_pressed)
{
    if (!furnace_open(_hero)) return false;
    var state = furnace_state(_hero);
    var layout = furnace_layout(_hero);
    if (!furnace_pointer_over(layout)) return false;
    if (!_left_pressed && !_right_pressed) return true;
    // 가방에서 끌어서 나눠 놓던 중이면 화로 클릭은 받지 않습니다.
    if (_hero.inventory_drag_mode != "") return true;
    _hero.inventory_last_click_slot = -1;
    _hero.inventory_last_click_time = -1000;
    var part = furnace_hover(layout);
    if (part == "") return true;
    var data = furnace_data(state.inst.placed_record);
    var held = _hero.inventory_held_stack;

    if (is_struct(held))
    {
        // 결과 칸에는 넣을 수 없습니다.
        if (part == "output") { furnace_say(state, "결과 칸에는 넣을 수 없습니다."); return true; }
        var moved = furnace_deposit(state, data, held, _left_pressed ? held.quantity : 1);
        if (moved > 0)
        {
            held.quantity -= moved;
            if (held.quantity <= 0)
            {
                _hero.inventory_held_stack = undefined;
                _hero.inventory_held_source = -1;
            }
            sfx_play(snd_pickup_item, 0.08);
        }
        return true;
    }
    // 빈손: 왼쪽 클릭으로만 꺼냅니다.
    if (_left_pressed) furnace_take(_hero, state, data, part == "input");
    return true;
}

/// 화로 창이 열려 있을 때 가방 칸을 Shift+클릭하면 그 칸의 원석이 (넣을 수 있는 만큼) 화로에 들어갑니다.
function furnace_store_from_bag(_hero, _slot_index)
{
    if (!furnace_open(_hero) || _slot_index < 0 || _slot_index >= array_length(global.inventory_slots)) return false;
    var state = furnace_state(_hero);
    var source = global.inventory_slots[_slot_index];
    if (!is_struct(source)) return false;
    var data = furnace_data(state.inst.placed_record);
    var moved = furnace_deposit(state, data, source, source.quantity);
    if (moved <= 0) return false;
    source.quantity -= moved;
    if (source.quantity <= 0) global.inventory_slots[_slot_index] = undefined;
    sfx_play(snd_pickup_item, 0.08);
    return true;
}

// ---- 창 그리기 ------------------------------------------------------------------------

/// 가방 팔레트의 갈색·금색을 돌 회색으로 바꾼 복사본.
function furnace_palette(_base)
{
    var palette = {};
    var names = variable_struct_get_names(_base);
    for (var i = 0; i < array_length(names); i++) palette[$ names[i]] = _base[$ names[i]];
    palette.wood = make_color_rgb(98, 98, 108);
    palette.wood_highlight = make_color_rgb(140, 140, 150);
    palette.gold = make_color_rgb(196, 196, 206);
    palette.bronze = make_color_rgb(160, 160, 170);
    palette.shadow = make_color_rgb(40, 40, 48);
    palette.well = make_color_rgb(70, 70, 80);
    palette.selected_well = make_color_rgb(90, 90, 102);
    palette.parchment = make_color_rgb(226, 226, 232);
    return palette;
}

/// 플레이어 Draw GUI에서 인벤토리 패널을 그린 뒤 부릅니다 (조리대 창과 같은 자리).
function furnace_draw(_hero, _hover_enabled)
{
    if (!_hero.inventory_open || !furnace_open(_hero)) return;
    var state = furnace_state(_hero);
    var data = furnace_data(state.inst.placed_record);
    var layout = furnace_layout(_hero);
    var s = layout.scale;
    // 화로는 돌이라 가방 색을 회색으로 바꾼 팔레트를 씁니다 (칸 그리기에도 같은 팔레트를 잠깐 씁니다).
    var original_palette = _hero.inventory_colors;
    var palette = furnace_palette(original_palette);
    var open_anim = _hero.ui_inv_anim;
    var alpha = ui_ease_out_cubic(open_anim / 0.6);
    var rise = round((1 - ui_ease_out_cubic(open_anim)) * 14 * s);
    var x1 = layout.x;
    var y1 = layout.y + rise;
    var x2 = x1 + layout.width * s;
    var y2 = y1 + layout.height * s;

    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    var old_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    draw_set_font(_hero.inventory_font);

    // 인벤토리·상자·조리대 창과 같은 나무 틀
    // 화로는 돌이라 틀과 칸 모두 회색입니다.
    var ink = make_color_rgb(18, 18, 22);
    var gold_dark = make_color_rgb(92, 92, 102);
    var stone = make_color_rgb(104, 104, 114);
    var stone_light = make_color_rgb(150, 150, 160);
    var stone_edge = make_color_rgb(190, 190, 198);
    var stone_dark = make_color_rgb(54, 54, 62);
    draw_set_alpha(alpha * 0.45);
    draw_set_color(c_black);
    draw_rectangle(x1 + 3 * s, y1 + 3 * s, x2 + 3 * s, y2 + 3 * s, false);
    draw_set_alpha(alpha);
    draw_set_color(ink);
    draw_rectangle(x1, y1, x2, y2, false);
    draw_set_color(palette.wood);
    draw_rectangle(x1 + s, y1 + s, x2 - s, y2 - s, false);
    draw_set_color(palette.wood_highlight);
    draw_rectangle(x1 + 6 * s, y1 + s, x2 - 6 * s, y1 + 2 * s, false);
    draw_set_color(gold_dark);
    draw_rectangle(x1 + 4 * s, y1 + 4 * s, x2 - 4 * s, y2 - 4 * s, true);
    draw_set_color(palette.gold);
    draw_rectangle(x1 + 5 * s, y1 + 5 * s, x2 - 5 * s, y2 - 5 * s, true);

    // 제목 (패널 위에 붙임)
    draw_set_halign(fa_center);
    draw_set_valign(fa_bottom);
    draw_set_color(palette.shadow);
    ui_draw_text_smooth((x1 + x2) * 0.5 + s, y1 - 3 * s + s, "화로", s, s, 0);
    draw_set_color(palette.parchment);
    ui_draw_text_smooth((x1 + x2) * 0.5, y1 - 3 * s, "화로", s, s, 0);

    var hover = (_hover_enabled && open_anim >= 1) ? furnace_hover(layout) : "";
    var held = _hero.inventory_held_stack;
    var holding = is_struct(held);
    var input_slot = data.in_n > 0 ? inventory_make_slot(data.in_id, data.in_n) : undefined;
    var output_slot = data.out_n > 0 ? inventory_make_slot(data.out_id, data.out_n) : undefined;
    // 원석을 들고 재료 칸 위에 있으면 금색 테두리 (넣을 수 있다는 표시)
    var can_drop = holding && hover == "input" && !is_undefined(furnace_recipe_for(held.id))
        && (data.in_n == 0 || data.in_id == held.id);

    var b_in = furnace_bounds(layout, "input");
    var b_out = furnace_bounds(layout, "output");
    b_in[1] += rise; b_in[3] += rise;
    b_out[1] += rise; b_out[3] += rise;
    _hero.inventory_colors = palette;
    cooking_table_draw_slot(_hero, s, b_in, input_slot, hover == "input", can_drop, alpha);
    cooking_table_draw_slot(_hero, s, b_out, output_slot, hover == "output", false, alpha);
    _hero.inventory_colors = original_palette;

    // 진행 막대: 지금 녹이는 원석 하나의 진행 (5초)
    var bar = furnace_bounds(layout, "bar");
    bar[1] += rise; bar[3] += rise;
    var smelting = data.in_n > 0;
    var blocked = smelting && data.out_n > 0 && !is_undefined(furnace_recipe_for(data.in_id))
        && (data.out_id != furnace_recipe_for(data.in_id).result || data.out_n >= FURNACE_STACK_MAX);
    var ratio = smelting ? clamp(data.t / FURNACE_SMELT_SECONDS, 0, 1) : 0;
    draw_set_alpha(alpha);
    draw_set_color(ink);
    draw_rectangle(bar[0] - s, bar[1] - s, bar[2] + s, bar[3] + s, false);
    draw_set_color(palette.shadow);
    draw_rectangle(bar[0], bar[1], bar[2], bar[3], false);
    if (ratio > 0)
    {
        draw_set_color(blocked ? make_color_rgb(150, 86, 60) : make_color_rgb(240, 150, 60));
        draw_rectangle(bar[0] + s, bar[1] + s, bar[0] + s + (bar[2] - bar[0] - 2 * s) * ratio, bar[3] - s, false);
        draw_set_color(blocked ? make_color_rgb(190, 120, 90) : make_color_rgb(255, 214, 120));
        draw_rectangle(bar[0] + s, bar[1] + s, bar[0] + s + (bar[2] - bar[0] - 2 * s) * ratio, bar[1] + s + max(1, floor(s * 0.5)), false);
    }
    draw_set_color(gold_dark);
    draw_rectangle(bar[0] - s, bar[1] - s, bar[2] + s, bar[3] + s, true);

    draw_set_alpha(old_alpha);
    draw_set_color(old_colour);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
    gpu_set_texfilter(old_filter);
}
