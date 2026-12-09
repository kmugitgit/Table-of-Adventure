/// 인벤토리 및 구매 처리
// 장비 가격은 상점의 기본 가격 × [나무, 구리, 철, 금, 티타늄] 배수입니다.
// 슬롯에는 id, quantity, 물뿌리개의 water, 도구의 area_level을 저장합니다.
function inventory_seed_id(_seed)
{
    return is_numeric(_seed.id) ? object_get_name(_seed.id) : _seed.id;
}

function inventory_migrate_item_id(_id)
{
    _id = fishing_migrate_item_id(_id);
    _id = cooking_migrate_item_id(_id);
    if (string_copy(_id, 1, 9) == "spr_seed_") return "obj_" + string_delete(_id, 1, 9) + "_seed";
    if (string_copy(_id, 1, 4) == "spr_" && string_copy(_id, string_length(_id) - 4, 5) == "_seed")
        return "obj_" + string_delete(_id, 1, 4);
    if (_id == "inventory_expansion") return object_get_name(obj_inventory_expansion);
    return _id;
}

function inventory_initialize()
{
    if (!variable_global_exists("inventory_gain_notices")) global.inventory_gain_notices = [];
    if (!variable_global_exists("inventory_definitions"))
    {
        global.inventory_definitions = {};
        var market_entries = scr_market_entries();
        var codex = scr_item_book_catalog();
        for (var i = 0; i < array_length(codex[0]); i++)
        {
            var seed = codex[0][i];
            seed.id = inventory_seed_id(seed);
            seed.kind = "seed";
            global.inventory_definitions[$ seed.id] = seed;
        }
        var tool_ids = ["hoe", "can", "shovel", "sickle", "rod"];
        var tier_prices = [1, 2, 4, 8, 16];
        for (var i = 0; i < array_length(codex[1]); i++)
        {
            var tool = codex[1][i];
            var tool_object = tool.id;
            tool.id = tool.inventory_id;
            tool.object_id = tool_object;
            tool.kind = "tool";
            tool.tool_kind = tool_ids[i div 5];
            tool.tier = i mod 5;
            var base_price = 0;
            var base_description = tool.description;
            for (var j = 0; j < array_length(market_entries); j++)
            {
                var market_entry = market_entries[j];
                if (market_entry.tab == "tool" && variable_struct_exists(market_entry, "tool_kind"))
                {
                    if (market_entry.tool_kind == tool.tool_kind)
                    {
                        base_price = market_entry.price;
                        base_description = market_entry.description;
                    }
                }
            }
            tool.price = base_price * tier_prices[tool.tier];
            tool.description = base_description;
            global.inventory_definitions[$ tool.id] = tool;
        }
        for (var i = 0; i < array_length(market_entries); i++)
        {
            var upgrade = market_entries[i];
            if (upgrade.id != obj_inventory_expansion) continue;
            upgrade.object_id = upgrade.id;
            upgrade.id = object_get_name(upgrade.id);
            upgrade.kind = "bag";
            global.inventory_definitions[$ upgrade.id] = upgrade;
        }
        for (var i = 0; i < array_length(market_entries); i++)
        {
            var extra_entry = market_entries[i];
            if (extra_entry.tab != "item" && extra_entry.tab != "structure") continue;
            if (is_numeric(extra_entry.id))
            {
                extra_entry.object_id = extra_entry.id;
                extra_entry.id = object_get_name(extra_entry.id);
            }
            extra_entry.kind = extra_entry.tab;
            extra_entry.colour = c_white;
            global.inventory_definitions[$ extra_entry.id] = extra_entry;
        }
        fishing_register_items();
        cooking_register_items();
    }
    if (!variable_struct_exists(global.inventory_definitions, "crop_HeartBeet_normal")) farming_register_items();
    if (!variable_struct_exists(global.inventory_definitions, "obj_ShadowBerry")) wild_register_items();
    if (!variable_struct_exists(global.inventory_definitions, building_item_id("restaurant"))) building_register_items();
    // 기본 조합법으로 만드는 아이템(나무 작업대·횃불·나무 곡괭이·나무 도끼)
    if (!variable_struct_exists(global.inventory_definitions, "obj_wooden_watering_can")) crafting_register_items();
    if (!variable_global_exists("inventory_objects_bound"))
    {
        inventory_bind_objects();
        global.inventory_objects_bound = true;
    }
    if (!variable_global_exists("inventory_slots"))
    {
        global.inventory_slots = array_create(18, undefined);
        // Starting straight in the wild gives an empty bag; the farm tools belong to the farm.
        if (room != rm_survival) inventory_grant_starter_tools();
    }
    if (!variable_global_exists("player_gold")) global.player_gold = 10000;
}

function inventory_notify_gain(_id, _quantity)
{
    if (_quantity <= 0) return;
    if (!variable_global_exists("inventory_gain_notices")) global.inventory_gain_notices = [];
    var item = inventory_get_item(_id);
    if (is_undefined(item)) return;
    // Some UI paths place a finished item directly into a chosen slot instead of
    // calling inventory_stack_add. Register every notified gain here as well.
    codex_discover(item.object_id,
        variable_struct_exists(item, "quality_id") ? item.quality_id : "normal");
    var notices = global.inventory_gain_notices;
    // Update the existing line when the same item is gained before its notice disappears.
    for (var i = 0; i < array_length(notices); i++)
    {
        if (notices[i].id == _id && notices[i].age < 2.5)
        {
            notices[i].quantity += _quantity;
            notices[i].age = 0;
            notices[i].overflow_age = -1;
            return;
        }
    }
    if (array_length(notices) >= 3)
        notices[array_length(notices) - 3].overflow_age = 0;
    array_push(notices, { id: _id, name: item.name, quantity: _quantity, age: 0, overflow_age: -1 });
}

function inventory_reset()
{
    inventory_initialize();
    global.inventory_gain_notices = [];
    global.inventory_slots = array_create(18, undefined);
    global.player_gold = 10000;
    codex_restore_history(undefined);
    global.terrain_changes = [];
    global.planted_crops = [];
    item_drops_reset();
    cooking_reset();
    building_reset();
    inventory_grant_starter_tools();
}

// 가방 확장으로 늘릴 수 있는 인벤토리 최대 칸 수(9열 x 4줄).
#macro INVENTORY_MAX_SLOTS 36
#macro INVENTORY_MAX_MESSAGE "가방은 최대 36칸까지만 확장할 수 있습니다."

function inventory_bag_maxed()
{
    return array_length(global.inventory_slots) >= INVENTORY_MAX_SLOTS;
}

function inventory_grant_starter_tools()
{
    var kinds = ["hoe", "can", "shovel", "sickle"];
    for (var tool = 0; tool < array_length(kinds); tool++)
    {
        if (inventory_tool_slot(kinds[tool]) != -1) continue;
        var target = inventory_empty_slot();
        if (target == -1)
        {
            target = array_length(global.inventory_slots);
            if (target + 9 > INVENTORY_MAX_SLOTS) continue;
            array_resize(global.inventory_slots, target + 9);
            for (var slot = target; slot < target + 9; slot++) global.inventory_slots[slot] = undefined;
        }
        var item_id = kinds[tool] + "_wood";
        global.inventory_slots[target] = inventory_make_slot(item_id, 1);
        codex_discover(inventory_get_item(item_id).object_id);
    }
}

function inventory_get_item(_id)
{
    return variable_struct_get(global.inventory_definitions, _id);
}

function inventory_hovered_item_data(_hero)
{
    if (!_hero.inventory_open || is_struct(_hero.inventory_held_stack)) return undefined;
    var layout = _hero.inventory_layout();
    var pointer_gui_x = device_mouse_x_to_gui(0);
    var pointer_gui_y = device_mouse_y_to_gui(0);
    for (var row = 0; row < layout.rows; row++)
    {
        var slot_top = _hero.inventory_row_top(row, layout.first_top);
        for (var column = 0; column < _hero.inventory_columns; column++)
        {
            var slot_index = row * _hero.inventory_columns + column;
            if (slot_index >= array_length(global.inventory_slots)) continue;
            var slot_left = _hero.inventory_padding + column * _hero.inventory_slot_step;
            var screen_left = layout.x + slot_left * layout.scale;
            var screen_top = layout.y + slot_top * layout.scale;
            var screen_right = screen_left + _hero.inventory_slot_size * layout.scale;
            var screen_bottom = screen_top + _hero.inventory_slot_size * layout.scale;
            if (!point_in_rectangle(pointer_gui_x, pointer_gui_y, screen_left, screen_top, screen_right, screen_bottom)) continue;
            var slot = global.inventory_slots[slot_index];
            if (!is_struct(slot)) return undefined;
            var item = inventory_get_item(slot.id);
            if (is_undefined(item)) return undefined;
            return {
                item: item,
                slot: slot,
                bounds: [screen_left, screen_top, screen_right, screen_bottom],
                scale: layout.scale,
                font: _hero.inventory_font,
                palette: _hero.inventory_colors
            };
        }
    }
    return undefined;
}

/// 아이템 종류를 한글로 (툴팁의 작은 분류 표시용).
function inventory_kind_label(_item)
{
    // 정의에 kind_label이 있으면 그 분류를 씁니다 (그림자베리·꿀사과 = "음식").
    if (variable_struct_exists(_item, "kind_label") && is_string(_item.kind_label)) return _item.kind_label;
    // 먹을 수 있는 아이템(player_stats_food)은 모두 "음식"입니다 (하트비트 포함).
    if (variable_struct_exists(_item, "id") && is_string(_item.id) && !is_undefined(player_stats_food(_item.id))) return "음식";
    var kind = variable_struct_exists(_item, "kind") ? _item.kind : "";
    switch (kind)
    {
        case "seed": return "씨앗";
        case "tool": return "도구";
        case "crop": return "작물";
        case "fish": return "물고기";
        case "food": return "요리";
        case "prepared": return "손질한 재료";
        case "bag": return "가방 확장";
        case "structure": return "구조물";
        case "blueprint": return "설계도";
        case "gear": return "도구";
    }
    if (variable_struct_exists(_item, "material") && _item.material) return "재료";
    return "아이템";
}

function inventory_draw_hover_tooltip(_data)
{
    if (!is_struct(_data)) return;
    var item = _data.item;
    var bounds = _data.bounds;
    var scale = _data.scale;
    var palette = _data.palette;
    var effects = variable_struct_exists(item, "effects") && is_array(item.effects) ? item.effects : [];
    var levels = variable_struct_exists(item, "levels") && is_array(item.levels) ? item.levels : [];
    if (array_length(effects) == 0 && variable_struct_exists(item, "effect_key")
        && is_string(item.effect_key) && item.effect_key != " ")
    {
        effects = [item.effect_key];
        levels = [variable_struct_exists(item, "effect_level") ? item.effect_level : 1];
    }
    var effect_count = min(3, array_length(effects));
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    draw_set_font(_data.font);

    // 모든 크기는 원본 픽셀 단위로 잡고 마지막에 scale을 곱합니다.
    var ink = make_color_rgb(20, 15, 12);
    var gold_dark = make_color_rgb(132, 93, 47);
    var line_h = 16;
    var icon_box = 30;
    var kind_text = inventory_kind_label(item);
    var head_w = icon_box + 8 + max(string_width(item.name), string_width(kind_text));
    // 본문 줄들. kind: "line"(금색 마름모가 붙는 줄), "head"(작은 제목), "rule"(실선).
    // 순서: 수치(능력치·회복량) -> 건축 재료 -> 실선 + "효과" 제목 + 효과 (회복 속도: Lv.1)
    var rows = [];
    // 도구 능력치 (나무 도끼·곡괭이 등, 정의의 stats)
    if (variable_struct_exists(item, "stats") && is_array(item.stats))
        for (var i = 0; i < array_length(item.stats); i++)
            array_push(rows, { kind: "line", text: item.stats[i].label + "  " + string(item.stats[i].value) });
    // 먹을 수 있는 아이템의 효과 (scr_ui_anim player_stats_food: 체력·허기·마나 회복량)
    var food_effects = is_string(item.id) ? player_stats_food(item.id) : undefined;
    if (is_struct(food_effects))
    {
        var food_keys = ["hp", "hunger", "mana"];
        var food_names = ["체력", "허기", "마나"];
        for (var i = 0; i < array_length(food_keys); i++)
            if (variable_struct_exists(food_effects, food_keys[i]))
                array_push(rows, { kind: "line", text: food_names[i] + " +" + string(food_effects[$ food_keys[i]]) });
    }
    // 설계도: 짓는 데 드는 재료를 "나무 x30"처럼 적습니다 (조합법과 달리 보유량은 안 적음).
    if (item.kind == "blueprint" && variable_struct_exists(item, "blueprint_id"))
    {
        var plan = building_blueprint(item.blueprint_id);
        if (!is_undefined(plan) && variable_struct_exists(plan, "materials") && array_length(plan.materials) > 0)
        {
            array_push(rows, { kind: "head", text: "재료" });
            for (var i = 0; i < array_length(plan.materials); i++)
            {
                var plan_item = inventory_get_item(plan.materials[i].id);
                var plan_name = is_undefined(plan_item) ? string(plan.materials[i].id) : plan_item.name;
                array_push(rows, { kind: "mat", item: plan_item, text: plan_name + " x" + string(plan.materials[i].count) });
            }
        }
    }
    // 효과 (회복 속도: Lv.1 ...)
    if (effect_count > 0)
    {
        if (array_length(rows) > 0) array_push(rows, { kind: "rule", text: "" });
        array_push(rows, { kind: "head", text: "효과" });
        for (var i = 0; i < effect_count; i++)
        {
            var level = i < array_length(levels) && is_numeric(levels[i]) ? levels[i] : 1;
            array_push(rows, { kind: "line", text: codex_effect_name(effects[i]) + ": Lv." + string(level) });
        }
    }
    var extra_line = "";
    var slot = variable_struct_exists(_data, "slot") ? _data.slot : undefined;
    if (is_struct(slot) && inventory_holds_water(item))
        extra_line = "물 " + string(inventory_water_amount(slot)) + " / " + string(inventory_water_capacity(slot));
    else if (is_struct(slot) && variable_struct_exists(slot, "quantity") && slot.quantity > 1)
        extra_line = "보유 " + string(slot.quantity) + "개";
    // The tooltip shows name, kind, effects and counts only; long descriptions stay in the item book.
    var description = "";
    // 도구(tooltip_description)만 설명을 보여 줍니다. 음식·설계도·재료는 이름·수치·효과만 적습니다.
    // (도구 설명도 지웠으므로 description은 비워 둡니다.)

    var body_w = head_w;
    for (var i = 0; i < array_length(rows); i++)
    {
        if (rows[i].kind == "mat") body_w = max(body_w, 12 + 4 + string_width(rows[i].text));
        else if (rows[i].kind != "rule") body_w = max(body_w, string_width(rows[i].text) + 12);
    }
    if (extra_line != "") body_w = max(body_w, string_width(extra_line));
    var wrap_w = clamp(body_w, 140, 190);
    if (description != "") body_w = max(body_w, min(string_width(description), wrap_w));
    body_w = clamp(body_w, 112, 200);
    var desc_h = description != "" ? string_height_ext(description, line_h, body_w) : 0;
    var pad = 9;
    var src_w = body_w + pad * 2;
    var src_h = pad + icon_box + 6;
    var has_body = description != "" || array_length(rows) > 0 || extra_line != "";
    if (has_body) src_h += 6;
    if (description != "") src_h += desc_h + 4;
    for (var i = 0; i < array_length(rows); i++) src_h += rows[i].kind == "rule" ? 8 : line_h;
    // 보유 개수 줄은 위 줄과 4px 띄우고, 틀도 3px 더 아래까지 그립니다.
    var extra_gap = (description != "" || array_length(rows) > 0) ? 4 : 0;
    if (extra_line != "") src_h += extra_gap + line_h + 3;
    src_h += pad - 4;

    var tip_width = min(display_get_gui_width() - 8, src_w * scale);
    var tip_height = src_h * scale;
    var tip_x = bounds[2] + 8 * scale;
    if (tip_x + tip_width > display_get_gui_width() - 4)
        tip_x = bounds[0] - tip_width - 8 * scale;
    tip_x = clamp(tip_x, 4, display_get_gui_width() - tip_width - 4);
    var tip_y = (bounds[1] + bounds[3] - tip_height) * 0.5;
    tip_y = clamp(tip_y, 4, display_get_gui_height() - tip_height - 4);
    tip_x = round(tip_x);
    tip_y = round(tip_y);
    var px = function(_value, _scale) { return round(_value * _scale); };

    // 그림자, 진한 테두리, 나무판, 금테 (야생 지도 틀과 같은 색)
    draw_set_alpha(0.45);
    draw_set_color(c_black);
    draw_rectangle(tip_x + 3 * scale, tip_y + 3 * scale, tip_x + tip_width + 3 * scale, tip_y + tip_height + 3 * scale, false);
    draw_set_alpha(1);
    draw_set_color(ink);
    draw_rectangle(tip_x, tip_y, tip_x + tip_width, tip_y + tip_height, false);
    draw_set_color(palette.wood);
    draw_rectangle(tip_x + scale, tip_y + scale, tip_x + tip_width - scale, tip_y + tip_height - scale, false);
    draw_set_color(palette.gold);
    draw_rectangle(tip_x + 3 * scale, tip_y + 3 * scale,
        tip_x + tip_width - 3 * scale, tip_y + tip_height - 3 * scale, true);

    // 아이콘 칸
    var icon_left = tip_x + px(pad, scale);
    var icon_top = tip_y + px(pad, scale);
    var icon_size = px(icon_box, scale);
    draw_set_color(ink);
    draw_rectangle(icon_left, icon_top, icon_left + icon_size, icon_top + icon_size, false);
    draw_set_color(palette.well);
    draw_rectangle(icon_left + scale, icon_top + scale, icon_left + icon_size - scale, icon_top + icon_size - scale, false);
    ui_draw_item_icon(item, icon_left + icon_size * 0.5, icon_top + icon_size * 0.5, icon_size - 4 * scale, 1);

    // 이름과 분류
    var text_left = icon_left + icon_size + px(8, scale);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_color(ink);
    ui_draw_text_smooth(text_left + scale, icon_top + scale, item.name, scale, scale, 0);
    draw_set_color(palette.parchment);
    ui_draw_text_smooth(text_left, icon_top, item.name, scale, scale, 0);
    draw_set_color(palette.gold);
    // 이름과 분류 사이를 조금 띄웁니다.
    ui_draw_text_smooth(text_left, icon_top + px(17, scale), kind_text, scale, scale, 0);

    var cursor_y = icon_top + icon_size + px(6, scale);
    if (has_body)
    {
        draw_set_color(gold_dark);
        draw_rectangle(icon_left, cursor_y, tip_x + tip_width - px(pad, scale), cursor_y + max(1, floor(scale)) - 1, false);
        cursor_y += px(6, scale);
    }
    if (description != "")
    {
        draw_set_color(palette.muted);
        var desc_smooth = ui_smooth_begin(scale);
        draw_text_ext_transformed(icon_left, cursor_y, description, line_h, body_w, scale, scale, 0);
        ui_smooth_end(desc_smooth);
        cursor_y += px(desc_h + 4, scale);
    }
    for (var i = 0; i < array_length(rows); i++)
    {
        var row = rows[i];
        if (row.kind == "rule")
        {
            // 실선
            draw_set_color(gold_dark);
            draw_rectangle(icon_left, cursor_y + px(3, scale), tip_x + tip_width - px(pad, scale),
                cursor_y + px(3, scale) + max(1, floor(scale)) - 1, false);
            cursor_y += px(8, scale);
            continue;
        }
        if (row.kind == "head")
        {
            draw_set_color(palette.muted);
            ui_draw_text_smooth(tip_x + (tip_width - string_width(row.text) * scale) * 0.5, cursor_y, row.text, scale, scale, 0);
            cursor_y += px(line_h, scale);
            continue;
        }
        if (row.kind == "mat")
        {
            // 재료는 제작법처럼 아이템 그림을 왼쪽에 보여 줍니다.
            var mat_left = icon_left;
            if (!is_undefined(row.item))
                ui_draw_item_icon(row.item, mat_left + 6 * scale, cursor_y + 7 * scale, 12 * scale, 1);
            draw_set_color(palette.parchment);
            ui_draw_text_smooth(mat_left + 16 * scale, cursor_y, row.text, scale, scale, 0);
            cursor_y += px(line_h, scale);
            continue;
        }
        // 줄 앞에 작은 금색 마름모를 찍습니다.
        var mark_x = icon_left + px(3, scale);
        var mark_y = cursor_y + px(7, scale);
        draw_set_color(palette.gold);
        draw_rectangle(mark_x - scale, mark_y - scale, mark_x + scale, mark_y + scale, false);
        draw_set_color(palette.parchment);
        ui_draw_text_smooth(icon_left + px(12, scale), cursor_y, row.text, scale, scale, 0);
        cursor_y += px(line_h, scale);
    }
    if (extra_line != "")
    {
        cursor_y += px(extra_gap, scale);
        draw_set_color(make_color_rgb(120, 190, 235));
        if (item.kind != "tool") draw_set_color(palette.muted);
        ui_draw_text_smooth(icon_left, cursor_y, extra_line, scale, scale, 0);
    }
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
}

function inventory_object_for_item(_item_id)
{
    if (string_length(_item_id) >= 13
        && string_copy(_item_id, string_length(_item_id) - 12, 13) == "_quality_high")
        _item_id = string_delete(_item_id, string_length(_item_id) - 12, 13);
    if (string_copy(_item_id, 1, 4) == "hoe_") return obj_hoe;
    if (string_copy(_item_id, 1, 4) == "can_") return obj_watering_can;
    if (string_copy(_item_id, 1, 7) == "shovel_") return obj_shovel;
    if (string_copy(_item_id, 1, 7) == "sickle_") return obj_sickle;
    if (string_copy(_item_id, 1, 4) == "rod_") return obj_fishing_rod;
    // 설계도는 obj_blueprint 하나로 여러 종류를 씁니다 ("blueprint_restaurant" 등, scr_building).
    if (string_copy(_item_id, 1, 10) == "blueprint_") return obj_blueprint;
    var object_name = "obj_" + _item_id;
    if (string_copy(_item_id, 1, 5) == "crop_")
    {
        var tail = string_delete(_item_id, 1, 5);
        var split_at = string_last_pos("_", tail);
        object_name = "obj_" + string_copy(tail, 1, split_at - 1);
    }
    else if (string_copy(_item_id, 1, 9) == "spr_seed_")
        object_name = "obj_" + string_delete(_item_id, 1, 9) + "_seed";
    else if (string_copy(_item_id, 1, 4) == "obj_") object_name = _item_id;
    else if (_item_id == "inventory_expansion") object_name = "obj_inventory_expansion";
    var object_asset = asset_get_index(object_name);
    if (object_asset != -1 && object_exists(object_asset)) return object_asset;
    return noone;
}

function inventory_bind_objects()
{
    var keys = variable_struct_get_names(global.inventory_definitions);
    for (var i = 0; i < array_length(keys); i++)
    {
        var item = global.inventory_definitions[$ keys[i]];
        item.object_id = inventory_object_for_item(item.id);
        item.sprite = variable_struct_exists(item, "fixed_sprite") ? item.fixed_sprite : noone;
        if (object_exists(item.object_id))
        {
            var object_sprite = object_get_sprite(item.object_id);
            if (object_sprite != -1) item.sprite = object_sprite;
        }
        if (variable_struct_exists(item, "quality_id")) item.sprite_frame = item.quality_id == "high" ? 1 : 0;
        else if (item.kind == "tool")
            item.sprite_frame = item.tool_kind == "rod" ? item.tier * 2 : item.tier;
    }
}

function inventory_make_slot(_id, _quantity)
{
    var item = inventory_get_item(_id);
    return { id: _id, object_id: is_undefined(item) ? noone : item.object_id, quantity: _quantity };
}

function inventory_tool_slot(_kind)
{
    var found = -1;
    var highest = -1;
    for (var i = 0; i < array_length(global.inventory_slots); i++)
    {
        var slot = global.inventory_slots[i];
        if (!is_struct(slot)) continue;
        var item = inventory_get_item(slot.id);
        if (is_undefined(item) || item.kind != "tool" || item.tool_kind != _kind) continue;
        if (item.tier > highest)
        {
            highest = item.tier;
            found = i;
        }
    }
    return found;
}

function inventory_empty_slot()
{
    for (var i = 0; i < array_length(global.inventory_slots); i++)
        if (is_undefined(global.inventory_slots[i])) return i;
    return -1;
}

function inventory_stack_slot(_id)
{
    for (var i = 0; i < array_length(global.inventory_slots); i++)
    {
        var slot = global.inventory_slots[i];
        if (is_struct(slot) && slot.id == _id && slot.quantity < 99) return i;
    }
    return -1;
}

function inventory_seed_slot(_id)
{
    return inventory_stack_slot(_id);
}

function inventory_purchase_error(_id)
{
    var item = inventory_get_item(_id);
    if (is_undefined(item)) return "구매할 수 없는 품목입니다.";
    if (!is_numeric(item.price) || item.price < 0 || item.price != floor(item.price))
        return "가격 설정을 확인해 주세요.";
    var target = -1;
    if (item.kind == "tool")
    {
        target = inventory_tool_slot(item.tool_kind);
        var current_tier = target == -1 ? -1 : inventory_get_item(global.inventory_slots[target].id).tier;
        if (item.tier != current_tier + 1) return "다음 단계 장비를 선택하세요.";
    }
    if (global.player_gold < item.price) return "골드가 부족합니다.";
    if (item.kind == "bag")
    {
        if (inventory_bag_maxed()) return INVENTORY_MAX_MESSAGE;
        return "";
    }
    if (inventory_item_stackable(item)) target = inventory_stack_slot(item.id);
    else if (item.kind == "tool") target = inventory_tool_slot(item.tool_kind);
    if (target == -1 && inventory_empty_slot() == -1) return "인벤토리가 가득 찼습니다.";
    return "";
}

function inventory_buy(_id)
{
    inventory_initialize();
    var error = inventory_purchase_error(_id);
    if (error != "") return error;

    var item = inventory_get_item(_id);
    if (item.kind == "bag")
    {
        var old_size = array_length(global.inventory_slots);
        var new_size = min(old_size + 9, INVENTORY_MAX_SLOTS);
        if (new_size <= old_size) return INVENTORY_MAX_MESSAGE;
        array_resize(global.inventory_slots, new_size);
        for (var i = old_size; i < new_size; i++) global.inventory_slots[i] = undefined;
    }
    else
    {
        var target = -1;
        if (inventory_item_stackable(item)) target = inventory_stack_slot(item.id);
        else if (item.kind == "tool") target = inventory_tool_slot(item.tool_kind);
        if (target == -1) target = inventory_empty_slot();
        if (inventory_item_stackable(item) && is_struct(global.inventory_slots[target]))
        {
            global.inventory_slots[target].quantity++;
        }
        else
        {
            // A tool upgrade replaces the old tool in its current slot.
            var water = item.kind == "tool" && item.tool_kind == "can"
                && is_struct(global.inventory_slots[target]) ? inventory_water_amount(global.inventory_slots[target]) : 6;
            global.inventory_slots[target] = inventory_make_slot(item.id, 1);
            if (item.kind == "tool" && item.tool_kind == "can") global.inventory_slots[target].water = water;
            if (item.kind == "tool")
            {
                for (var i = 0; i < array_length(global.inventory_slots); i++)
                {
                    if (i == target || !is_struct(global.inventory_slots[i])) continue;
                    var other_item = inventory_get_item(global.inventory_slots[i].id);
                    if (other_item.kind == "tool" && other_item.tool_kind == item.tool_kind)
                        global.inventory_slots[i] = undefined;
                }
            }
        }
        codex_discover(item.object_id);
    }
    global.player_gold -= item.price;
    return "";
}

function inventory_move(_source, _destination)
{
    var count = array_length(global.inventory_slots);
    if (_source < 0 || _source >= count || _destination < 0 || _destination >= count
        || _source == _destination) return false;
    var source = global.inventory_slots[_source];
    var destination = global.inventory_slots[_destination];
    if (!is_struct(source)) return false;
    var item = inventory_get_item(source.id);
    if (is_struct(destination) && source.id == destination.id
        && inventory_item_stackable(item))
    {
        var moved = min(99 - destination.quantity, source.quantity);
        if (moved <= 0) return false;
        destination.quantity += moved;
        source.quantity -= moved;
        if (source.quantity <= 0) global.inventory_slots[_source] = undefined;
    }
    else
    {
        global.inventory_slots[_destination] = source;
        global.inventory_slots[_source] = destination;
    }
    return true;
}

function inventory_item_stackable(_item)
{
    if (is_undefined(_item) || _item.kind == "tool" || _item.kind == "bag") return false;
    // 곡괭이·도끼처럼 한 칸에 하나씩만 들어가는 아이템은 정의에 stackable: false 를 둡니다.
    return !(variable_struct_exists(_item, "stackable") && !_item.stackable);
}

function inventory_stack_add(_id, _quantity)
{
    var item = inventory_get_item(_id);
    if (is_undefined(item)) return max(0, floor(_quantity));
    var stackable = inventory_item_stackable(item);
    var remaining = max(0, floor(_quantity));
    if (stackable)
    {
        for (var i = 0; i < array_length(global.inventory_slots) && remaining > 0; i++)
        {
            var slot = global.inventory_slots[i];
            if (!is_struct(slot) || slot.id != _id || slot.quantity >= 99) continue;
            var moved = min(99 - slot.quantity, remaining);
            slot.quantity += moved;
            remaining -= moved;
        }
    }
    while (remaining > 0)
    {
        var empty = inventory_empty_slot();
        if (empty == -1) break;
        var placed = stackable ? min(99, remaining) : 1;
        global.inventory_slots[empty] = inventory_make_slot(_id, placed);
        remaining -= placed;
    }
    if (remaining < max(0, floor(_quantity))) codex_discover(item.object_id,
        variable_struct_exists(item, "quality_id") ? item.quality_id : "normal");
    return remaining;
}

function inventory_quick_move(_source_index)
{
    if (_source_index < 0 || _source_index >= array_length(global.inventory_slots)) return false;
    var source = global.inventory_slots[_source_index];
    if (!is_struct(source)) return false;
    var item = inventory_get_item(source.id);
    if (is_undefined(item)) return false;
    var stackable = inventory_item_stackable(item);
    var first = _source_index < 9 ? 9 : 0;
    var last = _source_index < 9 ? array_length(global.inventory_slots) : min(9, array_length(global.inventory_slots));
    var remaining = source.quantity;
    if (stackable)
    {
        for (var i = first; i < last && remaining > 0; i++)
        {
            var target = global.inventory_slots[i];
            if (!is_struct(target) || target.id != source.id || target.quantity >= 99) continue;
            var moved = min(99 - target.quantity, remaining);
            target.quantity += moved;
            remaining -= moved;
        }
    }
    for (var i = first; i < last && remaining > 0; i++)
    {
        if (!is_undefined(global.inventory_slots[i])) continue;
        var placed = stackable ? min(99, remaining) : 1;
        global.inventory_slots[i] = inventory_make_slot(source.id, placed);
        remaining -= placed;
    }

    // If the hotbar has no room, compact a quick-moved item to the first
    // matching stack or empty cell in the main inventory, starting top-left.
    if (_source_index >= 9 && remaining > 0)
    {
        if (stackable)
        {
            for (var i = 9; i < array_length(global.inventory_slots) && remaining > 0; i++)
            {
                if (i == _source_index) continue;
                var target = global.inventory_slots[i];
                if (!is_struct(target) || target.id != source.id || target.quantity >= 99) continue;
                var moved = min(99 - target.quantity, remaining);
                target.quantity += moved;
                remaining -= moved;
            }
        }
        for (var i = 9; i < array_length(global.inventory_slots) && remaining > 0; i++)
        {
            if (i == _source_index || !is_undefined(global.inventory_slots[i])) continue;
            var placed = stackable ? min(99, remaining) : 1;
            global.inventory_slots[i] = inventory_make_slot(source.id, placed);
            remaining -= placed;
        }
    }
    if (remaining == source.quantity) return false;
    if (remaining <= 0) global.inventory_slots[_source_index] = undefined;
    else source.quantity = remaining;
    return true;
}

// Preserve tool state while carrying, dropping, saving, and picking the same item back up.
function inventory_copy_stack(_slot,_quantity)
{
    var result=inventory_make_slot(_slot.id,_quantity);
    if(variable_struct_exists(_slot,"water"))result.water=_slot.water;
    if(variable_struct_exists(_slot,"area_level"))result.area_level=_slot.area_level;
    return result;
}
function inventory_drop_held(_player,_quantity=undefined)
{
    if(!room_is_field()||!_player.inventory_open||!is_struct(_player.inventory_held_stack))return false;
    if(instance_exists(obj_title_menu)&&obj_title_menu.gameplay_input_blocked)return false;
    // Undo only uncommitted distribution previews before transferring the held stack.
    if(_player.inventory_drag_mode=="left"&&is_struct(_player.inventory_drag_baseline))inventory_drag_restore_preview(_player);
    var held=_player.inventory_held_stack;if(is_undefined(inventory_get_item(held.id)))return false;
    var feet=item_drop_hero_point(_player);var throw_angle=point_direction(feet.x,feet.y,mouse_x,mouse_y);
    var landing_x=clamp(feet.x+lengthdir_x(22,throw_angle),4,room_width-4);
    var landing_y=clamp(feet.y+lengthdir_y(22,throw_angle),4,room_height-4);
    var map=_player.terrain_tilemap;
    if(terrain_water_rectangle(map,landing_x-2,landing_y-2,landing_x+2,landing_y+2)
        ||collision_rectangle(landing_x-2,landing_y-2,landing_x+2,landing_y+2,obj_windmill,false,true)!=noone
        ||cooking_building_blocks(landing_x-2,landing_y-2,landing_x+2,landing_y+2)
        ||wild_resource_blocks(landing_x-2,landing_y-2,landing_x+2,landing_y+2)){
        landing_x=feet.x;landing_y=feet.y;
    }
    var discard_quantity=is_undefined(_quantity)?held.quantity:clamp(floor(_quantity),1,held.quantity);
    if(!item_drop_create(held.id,discard_quantity,landing_x,landing_y,building_room_key(),held))return false;
    var drop=global.item_drops[array_length(global.item_drops)-1];
    drop.start_x=feet.x;drop.start_y=feet.y-6;drop.x=drop.start_x;drop.y=drop.start_y;
    // Only stacks the player throws away must leave the pickup circle before they can return.
    drop.armed=false;
    held.quantity-=discard_quantity;
    if(held.quantity<=0){_player.inventory_held_stack=undefined;_player.inventory_held_source=-1;}
    _player.inventory_drag_mode="";_player.inventory_drag_slots=[];_player.inventory_drag_baseline=undefined;_player.inventory_drag_snapshots=[];
    _player.inventory_last_click_slot=-1;_player.inventory_last_click_time=-1000;
    return true;
}

function inventory_pickup(_player, _slot_index, _take_half)
{
    if (_slot_index < 0 || _slot_index >= array_length(global.inventory_slots)) return false;
    var slot = global.inventory_slots[_slot_index];
    if (!is_struct(slot)) return false;
    var item = inventory_get_item(slot.id);
    if (is_undefined(item)) return false;
    var quantity = slot.quantity;
    if (_take_half && inventory_item_stackable(item) && quantity > 1)
    {
        quantity = ceil(quantity * 0.5);
        slot.quantity -= quantity;
    }
    else global.inventory_slots[_slot_index] = undefined;
    _player.inventory_held_stack = inventory_copy_stack(slot, quantity);
    _player.inventory_held_source = _slot_index;
    return true;
}

// ---- 가방·상자 칸 공통 접근 (드래그) -------------------------------------------------
// 드래그 함수들(inventory_hold_left/right, inventory_distribute_held, inventory_drag_*)은 칸 번호로 일합니다.
// INVENTORY_CHEST_BASE 이상의 번호는 지금 열린 나무 상자의 칸(번호 - INVENTORY_CHEST_BASE)입니다.
// 그래서 가방과 상자 사이에서도 인벤토리처럼 끌어서 나눠 놓을 수 있습니다.
#macro INVENTORY_CHEST_BASE 1000

function inventory_slot_valid(_index)
{
    if (_index >= INVENTORY_CHEST_BASE)
    {
        var hero = instance_find(obj_main_chr_girl, 0);
        return hero != noone && chest_open(hero) && _index - INVENTORY_CHEST_BASE < CHEST_SLOTS;
    }
    return _index >= 0 && _index < array_length(global.inventory_slots);
}

function inventory_slot_get(_index)
{
    if (!inventory_slot_valid(_index)) return undefined;
    if (_index >= INVENTORY_CHEST_BASE)
    {
        var chest_slots = chest_items(chest_record(instance_find(obj_main_chr_girl, 0)));
        return chest_slots[_index - INVENTORY_CHEST_BASE];
    }
    return global.inventory_slots[_index];
}

function inventory_slot_set(_index, _value)
{
    if (!inventory_slot_valid(_index)) return;
    if (_index >= INVENTORY_CHEST_BASE)
    {
        var record = chest_record(instance_find(obj_main_chr_girl, 0));
        chest_items(record);
        record.items[_index - INVENTORY_CHEST_BASE] = _value;
        return;
    }
    global.inventory_slots[_index] = _value;
}

function inventory_hold_left(_player, _slot_index)
{
    if (!is_struct(_player.inventory_held_stack)
        || !inventory_slot_valid(_slot_index)) return false;
    var held = _player.inventory_held_stack;
    var target = inventory_slot_get(_slot_index);
    if (!is_struct(target))
    {
        inventory_slot_set(_slot_index, held);
        _player.inventory_held_stack = undefined;
        _player.inventory_held_source = -1;
        return true;
    }
    var held_item = inventory_get_item(held.id);
    if (target.id == held.id && inventory_item_stackable(held_item))
    {
        var moved = min(99 - target.quantity, held.quantity);
        if (moved <= 0) return false;
        target.quantity += moved;
        held.quantity -= moved;
        if (held.quantity <= 0)
        {
            _player.inventory_held_stack = undefined;
            _player.inventory_held_source = -1;
        }
        return true;
    }
    inventory_slot_set(_slot_index, held);
    _player.inventory_held_stack = target;
    _player.inventory_held_source = _slot_index;
    return true;
}

function inventory_hold_right(_player, _slot_index)
{
    if (!is_struct(_player.inventory_held_stack)
        || !inventory_slot_valid(_slot_index)) return false;
    var held = _player.inventory_held_stack;
    var item = inventory_get_item(held.id);
    if (is_undefined(item)) return false;
    var target = inventory_slot_get(_slot_index);
    if (!inventory_item_stackable(item))
    {
        if (is_undefined(target)) return inventory_hold_left(_player, _slot_index);
        return false;
    }
    if (is_undefined(target))
    {
        inventory_slot_set(_slot_index, inventory_make_slot(held.id, 1));
    }
    else if (target.id == held.id && target.quantity < 99)
    {
        target.quantity++;
    }
    else return false;
    held.quantity--;
    if (held.quantity <= 0)
    {
        _player.inventory_held_stack = undefined;
        _player.inventory_held_source = -1;
    }
    return true;
}

function inventory_distribute_held(_player, _slot_indices)
{
    if (!is_struct(_player.inventory_held_stack) || array_length(_slot_indices) == 0) return false;
    var held = _player.inventory_held_stack;
    var item = inventory_get_item(held.id);
    if (is_undefined(item)) return false;
    if (!inventory_item_stackable(item)) return inventory_hold_left(_player, _slot_indices[0]);

    var valid_slots = [];
    var smallest_room = 99;
    for (var i = 0; i < array_length(_slot_indices); i++)
    {
        var slot_index = _slot_indices[i];
        var target = inventory_slot_get(slot_index);
        if (is_undefined(target))
        {
            array_push(valid_slots, slot_index);
        }
        else if (target.id == held.id && target.quantity < 99)
        {
            array_push(valid_slots, slot_index);
            smallest_room = min(smallest_room, 99 - target.quantity);
        }
    }
    var count = array_length(valid_slots);
    if (count == 0) return false;
    var each = min(floor(held.quantity / count), smallest_room);
    if (each <= 0) return false;
    for (var i = 0; i < count; i++)
    {
        var slot_index = valid_slots[i];
        var target = inventory_slot_get(slot_index);
        if (is_undefined(target)) inventory_slot_set(slot_index, inventory_make_slot(held.id, each));
        else target.quantity += each;
    }
    held.quantity -= each * count;
    if (held.quantity <= 0)
    {
        _player.inventory_held_stack = undefined;
        _player.inventory_held_source = -1;
    }
    return true;
}

function inventory_collect_matching(_player, _id)
{
    if (!is_struct(_player.inventory_held_stack) || _player.inventory_held_stack.id != _id) return false;
    var item = inventory_get_item(_id);
    if (!inventory_item_stackable(item)) return false;
    var held = _player.inventory_held_stack;
    var remaining_capacity = max(0, 99 - held.quantity);
    // Prefer scattered, incomplete stacks; only collect full 99-stacks last.
    for (var pass = 0; pass < 2 && remaining_capacity > 0; pass++)
    {
        for (var i = 0; i < array_length(global.inventory_slots) && remaining_capacity > 0; i++)
        {
            var slot = global.inventory_slots[i];
            if (!is_struct(slot) || slot.id != _id) continue;
            var is_full_stack = slot.quantity >= 99;
            if ((pass == 0 && is_full_stack) || (pass == 1 && !is_full_stack)) continue;
            var moved = min(slot.quantity, remaining_capacity);
            slot.quantity -= moved;
            held.quantity += moved;
            remaining_capacity -= moved;
            if (slot.quantity <= 0) global.inventory_slots[i] = undefined;
        }
    }
    return true;
}

function inventory_drag_snapshot(_slot_index)
{
    var slot = inventory_slot_get(_slot_index);
    if (!is_struct(slot)) return { index: _slot_index, occupied: false };
    var snapshot=inventory_copy_stack(slot,slot.quantity);
    snapshot.index=_slot_index;snapshot.occupied=true;
    return snapshot;
}

function inventory_drag_restore_preview(_player)
{
    if (!is_struct(_player.inventory_drag_baseline)) return;
    for (var i = 0; i < array_length(_player.inventory_drag_snapshots); i++)
    {
        var snapshot = _player.inventory_drag_snapshots[i];
        if (snapshot.occupied)
            inventory_slot_set(snapshot.index, inventory_copy_stack(snapshot, snapshot.quantity));
        else inventory_slot_set(snapshot.index, undefined);
    }
    _player.inventory_held_stack = inventory_copy_stack(_player.inventory_drag_baseline,_player.inventory_drag_baseline.quantity);
}

function inventory_drag_add_slot(_player, _slot_index)
{
    if (_slot_index < 0 || array_contains(_player.inventory_drag_slots, _slot_index)) return false;
    if (_player.inventory_drag_mode == "left")
    {
        var item = inventory_get_item(_player.inventory_drag_baseline.id);
        if (inventory_item_stackable(item))
        {
            inventory_drag_restore_preview(_player);
            array_push(_player.inventory_drag_snapshots, inventory_drag_snapshot(_slot_index));
        }
        array_push(_player.inventory_drag_slots, _slot_index);
        if (inventory_item_stackable(item) && array_length(_player.inventory_drag_slots) > 1)
            inventory_distribute_held(_player, _player.inventory_drag_slots);
    }
    else if (_player.inventory_drag_mode == "right")
    {
        array_push(_player.inventory_drag_slots, _slot_index);
        inventory_hold_right(_player, _slot_index);
    }
    return true;
}

function inventory_cancel_hold(_player)
{
    if (!is_struct(_player.inventory_held_stack)) return;
    var held = _player.inventory_held_stack;
    var source_index = _player.inventory_held_source;
    if (source_index >= 0 && source_index < array_length(global.inventory_slots))
    {
        var source = global.inventory_slots[source_index];
        if (is_undefined(source))
        {
            global.inventory_slots[source_index] = held;
            _player.inventory_held_stack = undefined;
            _player.inventory_held_source = -1;
            return;
        }
        if (is_struct(source) && source.id == held.id)
        {
            var item = inventory_get_item(held.id);
            if (inventory_item_stackable(item))
            {
                var moved = min(99 - source.quantity, held.quantity);
                source.quantity += moved;
                held.quantity -= moved;
            }
        }
    }
    var left = inventory_stack_add(held.id, held.quantity);
    if (left <= 0)
    {
        _player.inventory_held_stack = undefined;
        _player.inventory_held_source = -1;
    }
    else
    {
        held.quantity = left;
        // 가방이 가득 차서 돌려놓지 못한 아이템(조합해서 손에 든 아이템 등)은
        // 사라지지 않게 발밑에 떨어뜨립니다.
        if (room_is_field())
        {
            var feet = item_drop_hero_point(_player);
            if (item_drop_create(held.id, held.quantity, feet.x, feet.y, building_room_key(), held, false))
            {
                _player.inventory_held_stack = undefined;
                _player.inventory_held_source = -1;
            }
        }
    }
}

function inventory_snapshot()
{
    // 나무 도마 위에 올려 둔 재료는 가방으로 돌려놓고 저장합니다.
    cutting_board_flush();
    cooking_table_flush();
    var result = array_create(array_length(global.inventory_slots), undefined);
    for (var i = 0; i < array_length(result); i++)
    {
        var slot = global.inventory_slots[i];
        if (is_struct(slot))
        {
            result[i] = { id: slot.id, quantity: slot.quantity };
            var item = inventory_get_item(slot.id);
            if (inventory_holds_water(item)) result[i].water = inventory_water_amount(slot);
            if (item.kind == "tool") result[i].area_level = inventory_tool_area_level(slot);
        }
    }
    return result;
}

function inventory_restore(_saved, _grant_starters = true)
{
    inventory_initialize();
    // Keep every slot from an existing save (up to 36); new inventories start with two rows.
    var count = is_array(_saved)
        ? clamp(ceil(array_length(_saved) / 9) * 9, 18, INVENTORY_MAX_SLOTS) : 18;
    global.inventory_slots = array_create(count, undefined);
    if (!is_array(_saved))
    {
        if(_grant_starters)inventory_grant_starter_tools();
        return;
    }
    for (var i = 0; i < array_length(_saved); i++)
    {
        var saved = _saved[i];
        if (!is_struct(saved)) continue;
        var item_id = variable_struct_get(saved, "id");
        var quantity = variable_struct_get(saved, "quantity");
        if (!is_string(item_id) || !is_numeric(quantity) || quantity < 1) continue;
        if (string_copy(item_id, 1, 7) == "trowel_")
            item_id = "shovel_" + string_delete(item_id, 1, 7);
        item_id = inventory_migrate_item_id(item_id);
        // Fold old crop grades into the two-grade system and old dish grades into one item.
        if (string_copy(item_id, 1, 5) == "crop_")
        {
            var last_underscore = string_last_pos("_", item_id);
            if (last_underscore > 0)
            {
                var old_grade = string_delete(item_id, 1, last_underscore);
                if (old_grade == "fine" || old_grade == "excellent" || old_grade == "premium")
                    item_id = string_copy(item_id, 1, last_underscore - 1) + "_high";
            }
        }
        else if (string_copy(item_id, 1, 5) == "food_" || string_copy(item_id, 1, 9) == "prepared_")
        {
            var last_underscore = string_last_pos("_", item_id);
            if (last_underscore > 0)
            {
                var old_grade = string_delete(item_id, 1, last_underscore);
                if (old_grade == "normal" || old_grade == "fine" || old_grade == "excellent" || old_grade == "premium")
                    item_id = string_copy(item_id, 1, last_underscore - 1);
            }
        }
        item_id = inventory_migrate_item_id(item_id);
        var item = inventory_get_item(item_id);
        if (is_undefined(item) || item.kind == "bag") continue;
        var restore_slot = -1;
        // 저장한 칸 그대로 되돌립니다 (예전에는 앞 칸부터 채워서 칸 위치가 바뀌었습니다).
        if (i < count && !is_struct(global.inventory_slots[i]))
        {
            restore_slot = i;
            global.inventory_slots[i] = inventory_make_slot(item_id, inventory_item_stackable(item) ? min(99, floor(quantity)) : 1);
        }
        else if (inventory_item_stackable(item))
        {
            inventory_stack_add(item_id, floor(quantity));
        }
        else
        {
            restore_slot = inventory_empty_slot();
            if (restore_slot != -1) global.inventory_slots[restore_slot] = inventory_make_slot(item_id, 1);
        }
        if (inventory_holds_water(item) && restore_slot != -1)
            global.inventory_slots[restore_slot].water = inventory_water_amount(saved);
        if (item.kind == "tool" && restore_slot != -1)
        {
            var saved_area = variable_struct_get(saved, "area_level");
            if (is_numeric(saved_area))
                global.inventory_slots[restore_slot].area_level = clamp(floor(saved_area), 0, item.tier);
        }
        codex_discover(item.object_id);
    }
    // Keep only the highest tier if an imported save contains duplicate tools.
    var kinds = ["hoe", "can", "shovel", "sickle", "rod"];
    for (var tool = 0; tool < array_length(kinds); tool++)
    {
        var keep = inventory_tool_slot(kinds[tool]);
        for (var i = 0; i < count; i++)
        {
            if (i == keep || !is_struct(global.inventory_slots[i])) continue;
            var item = inventory_get_item(global.inventory_slots[i].id);
            if (item.kind == "tool" && item.tool_kind == kinds[tool])
                global.inventory_slots[i] = undefined;
        }
    }
    if(_grant_starters)inventory_grant_starter_tools();
}

function market_stock_catalog()
{
    inventory_initialize();
    var base = scr_market_entries();
    var seeds = [];
    var tools = [];
    var items = [];
    var structures = [];
    var tier_ids = ["wood", "copper", "iron", "gold", "titanium"];
    var tier_names = ["나무", "구리", "철", "금", "티타늄"];
    for (var i = 0; i < array_length(base); i++)
    {
        var entry = base[i];
        if (entry.tab == "seed")
        {
            var seed = inventory_get_item(object_get_name(entry.id));
            if (!is_undefined(seed)) array_push(seeds, seed);
        }
        else if (entry.id == obj_inventory_expansion)
        {
            var bag = inventory_get_item(object_get_name(entry.id));
            if (!is_undefined(bag)) array_push(tools, bag);
        }
        else if (entry.tab == "tool")
        {
            var kind = entry.tool_kind;
            var owned_slot = inventory_tool_slot(kind);
            var tier = owned_slot == -1 ? (kind == "rod" ? 0 : 1) : inventory_get_item(global.inventory_slots[owned_slot].id).tier + 1;
            if (tier < array_length(tier_ids))
            {
                var next = inventory_get_item(kind + "_" + tier_ids[tier]);
                if (!is_undefined(next))
                {
                    var market_tool = {
                        id: next.id,
                        name: tier_names[tier] + " " + entry.name,
                        tab: entry.tab,
                        sprite: next.sprite,
                        sprite_frame: next.sprite_frame,
                        description: entry.description,
                        price: next.price,
                        kind: next.kind,
                        tier: next.tier
                    };
                    array_push(tools, market_tool);
                }
            }
        }
        else if (entry.tab == "item")
        {
            var market_item_entry = inventory_get_item(object_get_name(entry.id));
            if (!is_undefined(market_item_entry)) array_push(items, market_item_entry);
        }
        else if (entry.tab == "structure")
        {
            var market_structure_entry = inventory_get_item(object_get_name(entry.id));
            if (!is_undefined(market_structure_entry)) array_push(structures, market_structure_entry);
        }
        else
        {
            var fallback_market_entry = inventory_get_item(object_get_name(entry.id));
            if (!is_undefined(fallback_market_entry)) array_push(items, fallback_market_entry);
        }
    }
    return [seeds, tools, items, structures];
}


/// 물을 담는 아이템이면 true: 농장 물뿌리개(tool can)와 water_capacity가 있는 아이템(나무 물뿌리개).
function inventory_holds_water(_item)
{
    if (is_undefined(_item)) return false;
    if (variable_struct_exists(_item, "water_capacity")) return true;
    return _item.kind == "tool" && variable_struct_exists(_item, "tool_kind") && _item.tool_kind == "can";
}

function inventory_water_capacity(_slot)
{
    var item = inventory_get_item(_slot.id);
    if (!is_undefined(item) && variable_struct_exists(item, "water_capacity")) return item.water_capacity;
    var tier = !is_undefined(item) && item.kind == "tool" && item.tool_kind == "can"
        ? clamp(item.tier, 0, 4) : 0;
    var capacities = [6, 12, 18, 24, 36];
    return capacities[tier];
}

function inventory_water_amount(_slot)
{
    var water = variable_struct_get(_slot, "water");
    var capacity = inventory_water_capacity(_slot);
    // 나무 물뿌리개는 빈 채로 만들어집니다 (물 칸에서 채움).
    var item = inventory_get_item(_slot.id);
    if (!is_numeric(water) && !is_undefined(item) && variable_struct_exists(item, "water_capacity")) return 0;
    return is_numeric(water) ? clamp(floor(water), 0, capacity) : capacity;
}


function inventory_return_seed(_id)
{
    var item = inventory_get_item(_id);
    if (is_undefined(item) || item.kind != "seed") return false;
    var slot = inventory_seed_slot(_id);
    if (slot != -1) global.inventory_slots[slot].quantity++;
    else
    {
        slot = inventory_empty_slot();
        if (slot == -1) return false;
        global.inventory_slots[slot] = inventory_make_slot(_id, 1);
    }
    codex_discover(item.object_id);
    return true;
}


// Count all stacks of one seed across every inventory slot.
function inventory_seed_count(_id)
{
    var total = 0;
    for (var i = 0; i < array_length(global.inventory_slots); i++)
    {
        var slot = global.inventory_slots[i];
        if (is_struct(slot) && slot.id == _id) total += slot.quantity;
    }
    return total;
}


function inventory_tool_area_level(_slot)
{
    if (!is_struct(_slot)) return 0;
    var item = inventory_get_item(_slot.id);
    if (is_undefined(item) || item.kind != "tool") return 0;
    var saved_level = variable_struct_get(_slot, "area_level");
    if (is_numeric(saved_level)) return clamp(floor(saved_level), 0, item.tier);
    return clamp(floor(item.tier), 0, 4);
}

function inventory_tool_area_shape(_slot)
{
    var item = is_struct(_slot) ? inventory_get_item(_slot.id) : undefined;
    if (!is_undefined(item) && item.kind == "tool" && item.tool_kind == "rod") return { width: 1, height: 1 };
    var size = inventory_tool_area_level(_slot) + 1;
    return { width: size, height: size };
}

function inventory_adjust_tool_area(_slot, _change)
{
    if (!is_struct(_slot) || _change == 0) return;
    var item = inventory_get_item(_slot.id);
    if (is_undefined(item) || item.kind != "tool" || item.tool_kind == "rod") return;
    _slot.area_level = clamp(inventory_tool_area_level(_slot) + sign(_change), 0, item.tier);
}

// =============================================================================
// 기본 조합법
// 인벤토리를 열면 가방 왼쪽에 "기본 조합" 패널이 나옵니다. 칸에 마우스를 올리면
// 필요한 재료가 보이고, 왼쪽 클릭하면 가방의 재료를 써서 만듭니다.
// 빈 손이면 만든 아이템을 마우스로 집은 상태가 되고, 이미 무언가를 들고 있으면 가방에 바로 넣습니다.
// 작업대에서 만드는 조합법은 따로 만들 예정이라 여기에는 맨손 조합만 둡니다.
//
// 새 조합법 추가: crafting_basic_recipes()에 한 줄을 더하면 패널 칸이 자동으로 늘어납니다.
//   result   만들어지는 아이템 id (inventory_definitions의 키)
//   quantity 한 번에 만들어지는 개수
//   materials [{ id, quantity }, ...] 가방에서 빠지는 재료
// 결과 아이템이 아직 인벤토리에 등록되지 않았다면 crafting_item_entries()에도 추가하세요.
// =============================================================================

#macro CRAFTING_COLUMNS 2
#macro CRAFTING_NO_MATERIALS "재료가 부족합니다."

function crafting_basic_recipes()
{
    static recipes = [
        { result: "obj_wood_crafting_table", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 15 }, { id: "obj_stone", quantity: 5 }] },
        { result: "obj_torch", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 2 }] },
        { result: "obj_wooden_pickaxe", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 10 }] },
        { result: "obj_wooden_axe", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 8 }] }
    ];
    return recipes;
}

/// 나무 작업대 제작 목록. 품목을 늘릴 때는 여기에 항목만 더하면 됩니다 (재료 수량은 임시값).
function workbench_recipes()
{
    static recipes = [
        { result: "obj_wood_board", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 10 }] },
        // 나무 괭이(나무 10)·나무 물뿌리개(나무 8): 야생 경작 도구 (scr_wild_farm)
        { result: "obj_wooden_hoe", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 10 }] },
        { result: "obj_wooden_watering_can", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 8 }] },
        { result: "obj_wooden_shovel", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 10 }] },
        // 나무 낚싯대(나무 12): 물 칸을 우클릭해 낚시합니다 (scr_wild_fishing)
        { result: "obj_wooden_fishing_rod", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 12 }] },
        { result: "obj_wood_chest", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 12 }, { id: "obj_stone", quantity: 4 }] },
        { result: "obj_wooden_shelf", quantity: 2,
          materials: [{ id: "obj_wood", quantity: 6 }] },
        { result: "obj_wooden_chair", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 6 }] },
        { result: "obj_wooden_table", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 12 }] },
        // 나무 그릇·나무 접시(나무 2): 조리대에 올려 요리를 담는 식기 (아래 "조리대")
        { result: "obj_wooden_bowl", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 2 }] },
        { result: "obj_wooden_dish", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 2 }] },
        // 화로(돌 12, 1x1)와 조리대(나무 12 + 돌 6, 2x1)
        { result: "obj_brazier", quantity: 1,
          materials: [{ id: "obj_stone", quantity: 12 }] },
        { result: "obj_cooking_table", quantity: 1,
          materials: [{ id: "obj_wood", quantity: 12 }, { id: "obj_stone", quantity: 6 }] }
    ];
    return recipes;
}

/// 지금 패널이 보여 주는 제작 목록 (작업대가 열려 있으면 작업대 목록).
function crafting_current_recipes(_hero)
{
    return crafting_station_open(_hero) ? workbench_recipes() : crafting_basic_recipes();
}

function crafting_station_open(_hero)
{
    return variable_instance_exists(_hero, "crafting_ui") && _hero.crafting_ui.station_open;
}

function workbench_close(_hero)
{
    var state = crafting_state(_hero);
    state.station_open = false;
    state.station_inst = noone;
}

/// 플레이어 Step에서 부릅니다: 설치된 나무 작업대 근처에서 E로 제작 창을 열고 닫습니다.
function workbench_step(_hero)
{
    var state = crafting_state(_hero);
    var pressed = keyboard_check_pressed(ord("E"));
    if (state.station_open)
    {
        // 작업대 창은 인벤토리와 함께 열립니다: E, 멀어짐, 인벤토리 닫기(Tab)로 닫힙니다.
        if (pressed || !_hero.inventory_open || !instance_exists(state.station_inst)
            || point_distance(_hero.x, _hero.y, state.station_inst.x, state.station_inst.y) > 72)
        {
            workbench_close(_hero);
            if (_hero.inventory_open) _hero.inventory_close();
        }
        return;
    }
    if (!pressed || _hero.inventory_open) return;
    if (room == rm_kitchen || room == rm_restaurant_test || room == rm_market) return;
    // 설계도 구역 메뉴(E)와 겹치지 않게, 구역을 가리키거나 설계도를 들고 있을 때는 건드리지 않습니다.
    if (building_ui().selected != noone || !is_undefined(building_held_blueprint(_hero))) return;
    // 마우스로 고른(흰 테두리가 보이는) 나무 작업대에서만 열립니다. 멀리 있는 것은 제외.
    var nearest = placeable_ui().target;
    if (!instance_exists(nearest) || nearest.object_index != obj_wood_crafting_table
        || point_distance(_hero.x, _hero.y, nearest.x, nearest.y) > 72) nearest = noone;
    if (nearest == noone) return;
    // 인벤토리를 연 것처럼 열고, 제작 목록은 그 바로 위에 붙입니다.
    state.station_open = true;
    state.station_inst = nearest;
    state.flash_index = -1;
    state.message = "";
    _hero.inventory_open = true;
    sfx_play(snd_inventory_open);
}

/// 손에 들거나 바닥에 떨어졌을 때의 스프라이트 프레임. 인벤토리(핫바·가방·툴팁)는 항상 1번 프레임(index 0)이고,
/// 그 밖에는 따로 정하지 않은 아이템 모두 2번 프레임(index 1)입니다.
/// world_frame이 있으면 그 값을 쓰고, 도구는 등급 프레임(sprite_frame)을 그대로 씁니다.
/// 작물(quality_id)은 스프라이트 마지막 프레임(작은 모습)을 씁니다: 하트비트 등은 0 일반, 1 고품질, 2 실루엣, 3 손·바닥용.
function inventory_world_frame(_item)
{
    var frame = 1;
    if (variable_struct_exists(_item, "world_frame")) frame = _item.world_frame;
    else if (variable_struct_exists(_item, "tool_kind"))
        frame = variable_struct_exists(_item, "sprite_frame") ? _item.sprite_frame : 0;
    else if (variable_struct_exists(_item, "quality_id")) frame = 3;
    return clamp(frame, 0, max(0, sprite_get_number(_item.sprite) - 1));
}

/// 조합으로 만드는 아이템 정의 (이름·가격·설명은 임시값입니다).
/// 오브젝트를 직접 적어야 "사용하지 않는 에셋 제거" 빌드에서 빠지지 않습니다.
/// world_frame: 손에 들거나 땅에 떨어졌을 때 쓰는 스프라이트 프레임.
function crafting_item_entries()
{
    return [
        // place: 들고 오른쪽 클릭하면 설치 (scr_building "설치 아이템").
        //   hits: 도구와 상관없이 이만큼 때리면 부서짐 (마지막 타격 후 hit_reset초 안에 다시 안 때리면 처음부터),
        //   outline: 부술 대상일 때 흰 테두리, blocks: 주인공 이동을 막음,
        //   anim_first/anim_count/anim_fps: 설치 후 반복할 프레임,
        //   frame: 반복하지 않는 것의 설치 모습·설치 미리보기 프레임 (없으면 0). 작업대·도마는 1번 프레임(index 0)이 인벤토리 아이콘, 나머지는 2번 프레임(index 1).
        //   chest: true면 E로 여는 18칸 상자 (아래 "나무 상자").
        //   base_y: 설치된 모습에서 땅에 닿는 맨 아래 픽셀의 스프라이트 y (그리는 순서도 이 줄 기준),
        //   base_inset: 그 픽셀을 칸 아래쪽 끝에서 몇 px 위에 둘지.
        { id: "obj_wood_crafting_table", object: obj_wood_crafting_table, kind: "structure",
          name: "나무 작업대", price: 30, world_frame: 1,
          description: "나무와 돌로 만든 작업대. 작업대 조합법에 쓰입니다.",
          place: { object: obj_wood_crafting_table, hits: 3, hit_reset: 1, outline: true, blocks: true,
                   anim_first: 0, anim_count: 0, anim_fps: 0, frame: 1, base_y: 22, base_inset: 1 } },
        // 작업대에서 만드는 도마 (임시: 설치 기능은 아직 없음).
        // 나무 도마: 작업대에서 만들고, 들고 오른쪽 클릭하면 설치합니다 (spr_board: 1번 프레임 인벤토리, 2번 프레임 나머지).
        // 32x32 새 스프라이트: 작업대 2번 프레임의 맨 아래 픽셀은 y 22, 도마는 y 21 (예전 16px 그림과 같은 자리에 놓이도록).
        { id: "obj_wood_board", object: obj_wood_board, kind: "structure",
          name: "나무 도마", price: 12, world_frame: 1,
          description: "요리 재료를 써는 나무 도마.",
          place: { object: obj_wood_board, hits: 3, hit_reset: 1, outline: true, blocks: false,
                   anim_first: 0, anim_count: 0, anim_fps: 0, frame: 1, base_y: 21, base_inset: 1, flat: true, on_shelf: true } },
        // 나무 상자: 작업대에서 만들고 들고 오른쪽 클릭하면 설치, 고르고 E를 누르면 18칸 상자 창이 열립니다.
        // spr_wood_chest: 1번 프레임 인벤토리, 2번 프레임 설치·손·바닥(닫힘), 3번 프레임 열림. 2·3번 프레임의 맨 아래 픽셀은 y 22입니다.
        { id: "obj_wood_chest", object: obj_wood_chest, kind: "structure",
          name: "나무 상자", price: 20, world_frame: 1,
          description: "물건을 18칸까지 넣어 두는 나무 상자.",
          place: { object: obj_wood_chest, hits: 3, hit_reset: 1, outline: true, blocks: true,
                   anim_first: 0, anim_count: 0, anim_fps: 0, frame: 1, base_y: 22, base_inset: 1, chest: true } },
        // 나무 선반: 작업대에서 나무 6개로 2개를 만듭니다. 설치하면 이웃 선반과 이어지는 오토타일로 그려집니다
        // (spr_wooden_shelf_tile, 야생 벽 윗면과 같은 47칸 배치). spr_wooden_shelf: 1번 프레임 인벤토리, 2번 프레임 손·바닥·미리보기.
        { id: "obj_wooden_shelf", object: obj_wooden_shelf, kind: "structure",
          name: "나무 선반", price: 10, world_frame: 1,
          description: "나란히 놓으면 이어지는 나무 선반.",
          place: { object: obj_wooden_shelf, hits: 3, hit_reset: 1, outline: true, blocks: true,
                   anim_first: 0, anim_count: 0, anim_fps: 0, frame: 1, base_y: 22, base_inset: 1, autotile: true, full_block: true } },
        // 나무 의자(1x1): 1번 프레임 인벤토리, 2번 프레임 설치·손·바닥. E로 앉습니다 (scr_building "의자").
        { id: "obj_wooden_chair", object: obj_wooden_chair, kind: "structure",
          name: "나무 의자", price: 8, world_frame: 1,
          description: "앉을 수 있는 나무 의자. 설치한 의자를 가리키고 E. 지나다닐 수는 없습니다.",
          place: { object: obj_wooden_chair, hits: 3, hit_reset: 1, outline: true, blocks: true, full_block: true,
                   anim_first: 0, anim_count: 0, anim_fps: 0, frame: 1, base_y: 23, base_inset: 1, chair: true } },
        // 나무 테이블(2x2): 설치된 모습은 1번 프레임, 손·바닥은 2번 프레임. 맨 아래 픽셀은 y 30입니다.
        { id: "obj_wooden_table", object: obj_wooden_table, kind: "structure",
          name: "나무 테이블", price: 16, world_frame: 1,
          description: "2x2칸을 차지하는 나무 테이블.",
          place: { object: obj_wooden_table, hits: 3, hit_reset: 1, outline: true, blocks: true,
                   anim_first: 0, anim_count: 0, anim_fps: 0, frame: 0, base_y: 30, base_inset: 2,
                   cell_w: 2, cell_h: 2, full_block: true, shadow_dy: 0, shadow_w: 13, shadow_h: 3 } },
        // 나무 그릇·나무 접시: 설치하지 않는 아이템. 조리대에 먼저 올려야 요리를 만들 수 있습니다.
        // 스프라이트 1번 프레임은 인벤토리, 2번 프레임은 손·바닥.
        { id: "obj_wooden_bowl", object: obj_wooden_bowl, kind: "item", kind_label: "식기",
          name: "나무 그릇", price: 4, world_frame: 1,
          description: "조리대에 올리는 나무 그릇." },
        { id: "obj_wooden_dish", object: obj_wooden_dish, kind: "item", kind_label: "식기",
          name: "나무 접시", price: 4, world_frame: 1,
          description: "조리대에 올리는 나무 접시." },
        // 화로(1x1): 설치해 두는 구조물. 스프라이트 1번 프레임은 인벤토리, 2번 프레임은 설치된 모습·손·바닥 (맨 아래 픽셀은 y 22).
        { id: "obj_brazier", object: obj_brazier, kind: "structure",
          name: "화로", price: 24, world_frame: 1,
          description: "돌로 쌓은 화로.",
          place: { object: obj_brazier, hits: 3, hit_reset: 1, outline: true, blocks: true, full_block: true,
                   anim_first: 0, anim_count: 0, anim_fps: 0, frame: 1, base_y: 22, base_inset: 1 } },
        // 조리대(2x1, 가로로 긴 형태): 고르고 E를 누르면 조리대 창이 열립니다 (아래 "조리대").
        { id: "obj_cooking_table", object: obj_cooking_table, kind: "structure",
          name: "조리대", price: 40, world_frame: 1,
          description: "그릇에 재료를 올려 요리하는 조리대.",
          place: { object: obj_cooking_table, hits: 3, hit_reset: 1, outline: true, blocks: true, full_block: true,
                   anim_first: 0, anim_count: 0, anim_fps: 0, frame: 0, base_y: 24, base_inset: 1,
                   cell_w: 2, cell_h: 1, cooking_table: true } },
        // 횃불 스프라이트: 1번 프레임은 인벤토리 아이콘, 2번 프레임은 손에 들거나 바닥에 떨어졌을 때,
        // 설치하면 2~7번 프레임(index 1~6)을 반복합니다. 2~7번 프레임의 맨 아래 픽셀은 y 22입니다.
        { id: "obj_torch", object: obj_torch, kind: "structure",
          name: "횃불", price: 3, world_frame: 1,
          description: "나무로 만든 횃불.",
          place: { object: obj_torch, hits: 2, hit_reset: 1, outline: false, blocks: false,
                   anim_first: 1, anim_count: 6, anim_fps: 10, base_y: 22, base_inset: 4 } },
        // stats: 툴팁에 보이는 능력치. chop_power/mine_power: 나무/돌을 한 번 칠 때 피해 (wild_tool_damage).
        { id: "obj_wooden_pickaxe", object: obj_wooden_pickaxe, kind: "gear", stackable: false,
          name: "나무 곡괭이", price: 15, world_frame: 1,
          description: "돌을 캐는 나무 곡괭이.",
          stats: [{ label: "공격력", value: 8 }, { label: "채광", value: 7 }], mine_power: 7 },
        { id: "obj_wooden_axe", object: obj_wooden_axe, kind: "gear", stackable: false,
          name: "나무 도끼", price: 15, world_frame: 1,
          description: "나무를 베는 나무 도끼.",
          stats: [{ label: "공격력", value: 10 }, { label: "벌목", value: 7 }], chop_power: 7 },
        // 나무 괭이: 야생에서 들고 우클릭하면 잔디·흙·돌 바닥을 경작지로 만듭니다 (scr_wild_farm).
        { id: "obj_wooden_hoe", object: obj_wooden_hoe, kind: "gear", stackable: false,
          name: "나무 괭이", price: 12, world_frame: 1,
          description: "잔디·흙·돌 바닥을 우클릭하면 경작지로 만듭니다.",
          stats: [{ label: "공격력", value: 6 }] },
        // 나무 물뿌리개: 물 칸을 우클릭하면 물이 차고, 경작지를 우클릭하면 물 1을 써서 적십니다 (scr_wild_farm).
        // water_capacity가 있는 아이템은 칸에 물(water)을 저장하고 핫바에 물 막대를 그립니다.
        { id: "obj_wooden_watering_can", object: obj_wooden_watering_can, kind: "gear", stackable: false,
          name: "나무 물뿌리개", price: 12, world_frame: 1, water_capacity: 10,
          description: "물 칸을 우클릭해 채우고, 경작지를 우클릭해 물을 줍니다.",
          stats: [{ label: "물 용량", value: 10 }] },
        { id: "obj_wooden_shovel", object: obj_wooden_shovel, kind: "gear", stackable: false,
          name: "나무 삽", price: 15, world_frame: 1,
          description: "나무로 만든 삽.",
          stats: [{ label: "공격력", value: 8 }] },
        // 나무 낚싯대: 들고 물 칸을 우클릭하면 낚시합니다 (scr_wild_fishing).
        // spr_wooden_fishing_rod 프레임: 1번 인벤토리(줄 안 던짐), 2번 인벤토리(줄 던진 중), 3번 손에 든 모습·바닥(줄 안 던짐), 4번 손에 든 모습(줄 던진 중).
        // 던지는 동안의 2·4번 프레임 전환은 scr_wild_fishing이 합니다.
        { id: "obj_wooden_fishing_rod", object: obj_wooden_fishing_rod, kind: "gear", stackable: false,
          name: "나무 낚싯대", price: 15, world_frame: 2,
          description: "물 칸을 우클릭해 낚시합니다. 입질이 오면 클릭해서 챔질하세요.",
          stats: [{ label: "낚시", value: "물 칸 우클릭" }] }
    ];
}

function crafting_register_items()
{
    var entries = crafting_item_entries();
    for (var i = 0; i < array_length(entries); i++)
    {
        var entry = entries[i];
        var object_asset = entry.object;
        var item_sprite = object_exists(object_asset) ? object_get_sprite(object_asset) : noone;
        global.inventory_definitions[$ entry.id] = {
            id: entry.id, object_id: object_asset, kind: entry.kind, tab: "item",
            name: entry.name, sprite: item_sprite, sprite_frame: 0, world_frame: entry.world_frame,
            colour: c_white, price: entry.price, description: entry.description,
            stackable: variable_struct_exists(entry, "stackable") ? entry.stackable : true
        };
        var definition = global.inventory_definitions[$ entry.id];
        var extra_keys = ["place", "stats", "chop_power", "mine_power", "water_capacity", "kind_label"];
        for (var k = 0; k < array_length(extra_keys); k++)
            if (variable_struct_exists(entry, extra_keys[k])) definition[$ extra_keys[k]] = entry[$ extra_keys[k]];
        // 능력치가 있는 도구는 툴팁에 설명도 보여 줍니다.
        if (variable_struct_exists(entry, "stats")) definition.tooltip_description = true;
    }
}

/// 가방 전체(핫바 포함)에 있는 아이템 개수.
function crafting_count(_id)
{
    var total = 0;
    for (var i = 0; i < array_length(global.inventory_slots); i++)
    {
        var slot = global.inventory_slots[i];
        if (is_struct(slot) && slot.id == _id) total += slot.quantity;
    }
    return total;
}

function crafting_has_materials(_recipe)
{
    for (var i = 0; i < array_length(_recipe.materials); i++)
    {
        var material = _recipe.materials[i];
        if (crafting_count(material.id) < material.quantity) return false;
    }
    return true;
}

/// 재료를 뺀 뒤에 결과물이 가방에 들어갈 자리가 있는지 미리 계산합니다.
/// 재료가 빠지면서 빈 칸이 생기는 경우도 셉니다.
function crafting_result_fits(_recipe)
{
    var count = array_length(global.inventory_slots);
    var ids = array_create(count, "");
    var amounts = array_create(count, 0);
    for (var i = 0; i < count; i++)
    {
        var slot = global.inventory_slots[i];
        if (!is_struct(slot)) continue;
        ids[i] = slot.id;
        amounts[i] = slot.quantity;
    }
    for (var m = 0; m < array_length(_recipe.materials); m++)
    {
        var material = _recipe.materials[m];
        var remaining = material.quantity;
        for (var i = count - 1; i >= 0 && remaining > 0; i--)
        {
            if (ids[i] != material.id) continue;
            var taken = min(amounts[i], remaining);
            amounts[i] -= taken;
            remaining -= taken;
            if (amounts[i] <= 0) ids[i] = "";
        }
    }
    var stackable = inventory_item_stackable(inventory_get_item(_recipe.result));
    var space = 0;
    for (var i = 0; i < count; i++)
    {
        if (ids[i] == "") space += stackable ? 99 : 1;
        else if (stackable && ids[i] == _recipe.result) space += max(0, 99 - amounts[i]);
    }
    return space >= _recipe.quantity;
}

/// 만들 수 없으면 이유를, 만들 수 있으면 ""를 돌려줍니다.
/// _to_bag: 결과물을 가방에 바로 넣는 경우(이미 아이템을 들고 있을 때)만 빈자리를 검사합니다.
function crafting_recipe_error(_recipe, _to_bag = true)
{
    if (is_undefined(inventory_get_item(_recipe.result))) return "아직 만들 수 없는 아이템입니다.";
    if (!crafting_has_materials(_recipe)) return CRAFTING_NO_MATERIALS;
    if (_to_bag && !crafting_result_fits(_recipe)) return "인벤토리가 가득 찼습니다.";
    return "";
}

/// 손(마우스)에 같은 아이템을 들고 있고 한 묶음(99개)에 더 들어가면 true: 결과물을 든 묶음에 더합니다.
function crafting_adds_to_held(_hero, _recipe)
{
    var held = _hero.inventory_held_stack;
    if (!is_struct(held) || held.id != _recipe.result) return false;
    if (!inventory_item_stackable(inventory_get_item(_recipe.result))) return false;
    return held.quantity + _recipe.quantity <= 99;
}

/// 지금 제작하면 결과물이 가방으로 가는지.
/// 빈 손이면 마우스로 집은 상태, 같은 아이템을 들고 있으면 그 묶음에 더하고, 다른 것을 들고 있으면 가방.
function crafting_goes_to_bag(_hero, _recipe)
{
    return is_struct(_hero.inventory_held_stack) && !crafting_adds_to_held(_hero, _recipe);
}

/// 재료를 가방 뒤쪽 칸부터 뺍니다 (핫바에 둔 재료는 마지막에 씁니다).
function crafting_take(_id, _quantity)
{
    var remaining = _quantity;
    for (var i = array_length(global.inventory_slots) - 1; i >= 0 && remaining > 0; i--)
    {
        var slot = global.inventory_slots[i];
        if (!is_struct(slot) || slot.id != _id) continue;
        var taken = min(slot.quantity, remaining);
        slot.quantity -= taken;
        remaining -= taken;
        if (slot.quantity <= 0) global.inventory_slots[i] = undefined;
    }
}

function crafting_craft(_hero, _recipe)
{
    var to_bag = crafting_goes_to_bag(_hero, _recipe);
    var error = crafting_recipe_error(_recipe, to_bag);
    if (error != "") return error;
    for (var i = 0; i < array_length(_recipe.materials); i++)
        crafting_take(_recipe.materials[i].id, _recipe.materials[i].quantity);
    var item = inventory_get_item(_recipe.result);
    if (to_bag)
    {
        var left = inventory_stack_add(_recipe.result, _recipe.quantity);
        inventory_notify_gain(_recipe.result, _recipe.quantity - left);
    }
    else if (crafting_adds_to_held(_hero, _recipe))
    {
        _hero.inventory_held_stack.quantity += _recipe.quantity;
        codex_discover(item.object_id);
    }
    else
    {
        // 빈 손이면 만든 아이템을 마우스로 집은 상태로 둡니다. 원래 칸이 없으니 source는 -1이고,
        // 인벤토리를 닫으면 inventory_cancel_hold가 가방(가득 차면 발밑)으로 돌려놓습니다.
        _hero.inventory_held_stack = inventory_make_slot(_recipe.result, _recipe.quantity);
        _hero.inventory_held_source = -1;
        _hero.inventory_last_click_slot = -1;
        _hero.inventory_last_click_time = -1000;
        codex_discover(item.object_id);
    }
    return "";
}

// ---- 패널 배치 ------------------------------------------------------------------

function crafting_panel_visible(_hero)
{
    // 나무 상자 창이 열려 있으면 조합 패널은 숨깁니다.
    if (chest_open(_hero)) return false;
    // 나무 도마 창도 같은 자리를 쓰므로 숨깁니다.
    if (cutting_board_open(_hero)) return false;
    if (cooking_table_open(_hero)) return false;
    if (crafting_station_open(_hero)) return true;
    return _hero.inventory_open && room != rm_kitchen && room != rm_market;
}

/// 플레이어 인스턴스에 조합 패널 표시용 상태를 붙입니다 (Create 이벤트를 건드리지 않으려고).
function crafting_state(_hero)
{
    if (!variable_instance_exists(_hero, "crafting_ui"))
        _hero.crafting_ui = { message: "", message_time: 99, flash_index: -1, flash_time: 99, station_open: false, station_inst: noone, station_anim: 0 };
    return _hero.crafting_ui;
}

/// 인벤토리 패널 왼쪽(패널 너비의 절반만큼 더 띄움)에 붙는 조합 패널의 화면 위치와 크기.
/// 맨 아래 줄을 인벤토리 첫 줄(핫바)과 같은 높이에 두고, 그 위 줄은 한 칸씩 위로 올라갑니다 (제목은 패널 위에 붙음).
/// 왼쪽에 자리가 모자라면 덜 띄우고, 그래도 모자라면 인벤토리 위 왼쪽 끝으로 옮깁니다.
function crafting_layout(_hero)
{
    var inventory = _hero.inventory_layout();
    var scale = inventory.scale;
    var recipe_count = array_length(crafting_current_recipes(_hero));
    // 기본 조합은 2열, 작업대는 항목 수에 맞춰 가로로 넓은 직사각형 그리드 (13개면 6열 x 3줄, 인벤토리 열 수까지).
    var columns = CRAFTING_COLUMNS;
    if (crafting_station_open(_hero)) columns = clamp(ceil(sqrt(recipe_count * 2)), CRAFTING_COLUMNS, _hero.inventory_columns);
    var rows = max(1, ceil(recipe_count / columns));
    var pad = _hero.inventory_padding;
    var size = _hero.inventory_slot_size;
    var step = _hero.inventory_slot_step;
    var title_h = 0;
    var gap = 8;
    var width = pad * 2 + (columns - 1) * step + size;
    var height = pad + (rows - 1) * step + size + pad;
    var left = inventory.x - (width * 1.5 + gap) * scale;
    var top = inventory.y - (rows - 1) * step * scale;
    if (left < 4) left = inventory.x - (width + gap) * scale;
    if (left < 4)
    {
        left = inventory.x;
        // 제목과 위쪽 가운데의 아이템 이름 줄이 들어갈 자리를 띄웁니다.
        top = inventory.y - (height + gap + 34) * scale;
    }
    if (crafting_station_open(_hero))
    {
        // 작업대 창: 활짝 연 인벤토리 바로 위, 가로 가운데 (제목 줄 자리를 위에 남깁니다).
        // 기준은 가방을 최대(36칸)까지 넓혔을 때의 위쪽 끝입니다 (지금 가방 크기와 상관없이 고정).
        var max_rows = INVENTORY_MAX_SLOTS div _hero.inventory_columns;
        var max_height = _hero.inventory_row_top(max_rows - 1, _hero.inventory_grid_top) + size + pad;
        var max_top = display_get_gui_height() - max_height * scale;
        left = inventory.x + (inventory.width - width) * 0.5 * scale;
        top = max_top - (height + 12 + 12) * scale;
    }
    return {
        count: recipe_count,
        x: round(left), y: round(max(4, top)), scale: scale,
        width: width, height: height, columns: columns, rows: rows,
        pad: pad, size: size, step: step, title_h: title_h, row_gap: _hero.inventory_row_gap
    };
}

function crafting_slot_bounds(_layout, _index)
{
    var column = _index mod _layout.columns;
    var row = _index div _layout.columns;
    var left = _layout.x + (_layout.pad + column * _layout.step) * _layout.scale;
    var top = _layout.y + (_layout.pad + _layout.title_h + row * _layout.step) * _layout.scale;
    return [left, top, left + _layout.size * _layout.scale, top + _layout.size * _layout.scale];
}

function crafting_pointer_over(_layout)
{
    return point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
        _layout.x, _layout.y, _layout.x + _layout.width * _layout.scale, _layout.y + _layout.height * _layout.scale);
}

function crafting_hover_index(_layout)
{
    var pointer_x = device_mouse_x_to_gui(0);
    var pointer_y = device_mouse_y_to_gui(0);
    for (var i = 0; i < _layout.count; i++)
    {
        var bounds = crafting_slot_bounds(_layout, i);
        if (point_in_rectangle(pointer_x, pointer_y, bounds[0], bounds[1], bounds[2], bounds[3])) return i;
    }
    return -1;
}

// ---- 입력 ------------------------------------------------------------------------

/// 인벤토리가 열려 있을 때 플레이어 Step에서 부릅니다.
/// 마우스가 조합 패널 위에 있으면 true (이때는 아이템 버리기를 막습니다).
function crafting_handle_input(_hero, _left_pressed)
{
    if (!crafting_panel_visible(_hero)) return false;
    var layout = crafting_layout(_hero);
    if (!crafting_pointer_over(layout)) return false;
    if (!_left_pressed) return true;
    var index = crafting_hover_index(layout);
    if (index < 0) return true;
    var state = crafting_state(_hero);
    var recipes = crafting_current_recipes(_hero);
    var recipe = recipes[index];
    var error = crafting_craft(_hero, recipe);
    if (error == "")
    {
        sfx_play(snd_pickup_item, 0.08);
        state.flash_index = index;
        state.flash_time = 0;
        state.message = "";
    }
    else if (error != CRAFTING_NO_MATERIALS)
    {
        // 재료 부족은 안내 문구 없이 넘어갑니다 (툴팁의 빨간 숫자로 보임).
        state.message = error;
        state.message_time = 0;
    }
    return true;
}

// ---- 그리기 ----------------------------------------------------------------------

/// 플레이어 Draw GUI에서 인벤토리 패널을 그린 뒤에 부릅니다.
function crafting_draw(_hero, _hover_enabled)
{
    if (!crafting_panel_visible(_hero)) return;
    var state = crafting_state(_hero);
    state.message_time += ui_dt();
    state.flash_time += ui_dt();
    var layout = crafting_layout(_hero);
    var s = layout.scale;
    var palette = _hero.inventory_colors;
    var station = crafting_station_open(_hero);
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

    // 인벤토리와 같은 나무 틀
    var ink = make_color_rgb(20, 15, 12);
    var gold_dark = make_color_rgb(132, 93, 47);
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
    var title_x = (x1 + x2) * 0.5;
    var title_y = y1 - 3 * s;
    draw_set_color(palette.shadow);
    var title_text = station ? "나무 작업대" : "기본 조합";
    ui_draw_text_smooth(title_x + s, title_y + s, title_text, s, s, 0);
    draw_set_color(palette.parchment);
    ui_draw_text_smooth(title_x, title_y, title_text, s, s, 0);

    var recipes = crafting_current_recipes(_hero);
    var hovered = _hover_enabled && open_anim >= 1 ? crafting_hover_index(layout) : -1;
    for (var i = 0; i < array_length(recipes); i++)
    {
        var recipe = recipes[i];
        var bounds = crafting_slot_bounds(layout, i);
        var left = bounds[0];
        var top = bounds[1] + rise;
        var right = bounds[2];
        var bottom = bounds[3] + rise;
        var ready = crafting_recipe_error(recipe, crafting_goes_to_bag(_hero, recipe)) == "";
        var is_hover = i == hovered;
        // 만들 수 있는 칸은 테두리가 금빛을 띱니다.
        var border = is_hover ? palette.bronze : palette.wood_highlight;
        if (ready && !is_hover) border = merge_colour(palette.wood_highlight, palette.gold, 0.45);
        draw_set_alpha(alpha);
        draw_set_color(border);
        draw_rectangle(left + s, top, right - s, bottom, false);
        draw_rectangle(left, top + s, right, bottom - s, false);
        draw_set_color(palette.shadow);
        draw_rectangle(left + 2 * s, top + 2 * s, right - 2 * s, bottom - 2 * s, false);
        var well = is_hover ? palette.selected_well : palette.well;
        draw_set_color(well);
        draw_rectangle(left + 3 * s, top + 4 * s, right - 3 * s, bottom - 3 * s, false);
        draw_set_color(merge_colour(well, palette.parchment, 0.12));
        draw_rectangle(left + 4 * s, top + 4 * s, right - 4 * s, top + 4 * s + max(1, floor(s)) - 1, false);
        // 방금 만든 칸은 잠깐 밝게 번쩍입니다.
        if (state.flash_index == i && state.flash_time < 0.35)
        {
            draw_set_alpha(alpha * 0.55 * (1 - state.flash_time / 0.35));
            draw_set_color(palette.parchment);
            draw_rectangle(left + 3 * s, top + 4 * s, right - 3 * s, bottom - 3 * s, false);
            draw_set_alpha(alpha);
        }

        var item = inventory_get_item(recipe.result);
        if (!is_undefined(item) && item.sprite != noone && sprite_exists(item.sprite))
        {
            var lift = is_hover ? s : 0;
            var box = (layout.size - 6) * s;
            var source = max(sprite_get_width(item.sprite), sprite_get_height(item.sprite));
            var icon_size = source * max(1, floor((box - 2) / source));
            var cx = (left + right) * 0.5;
            var cy = (top + bottom) * 0.5 - lift;
            // 재료가 모자라면 아이콘을 흐리게 그립니다.
            codex_draw_item(item, [cx - icon_size * 0.5 - 1, cy - icon_size * 0.5 - 1,
                cx + icon_size * 0.5 + 1, cy + icon_size * 0.5 + 1], true, true, true, alpha * (ready ? 1 : 0.4));
        }
        if (recipe.quantity > 1)
        {
            draw_set_font(_hero.inventory_quantity_font);
            draw_set_halign(fa_right);
            draw_set_valign(fa_bottom);
            draw_set_color(palette.shadow);
            ui_draw_text_smooth(right - 2 * s, bottom - s, string(recipe.quantity), s, s, 0);
            draw_set_color(palette.parchment);
            ui_draw_text_smooth(right - 3 * s, bottom - 2 * s, string(recipe.quantity), s, s, 0);
            draw_set_font(_hero.inventory_font);
        }
    }

    // 제작 실패 안내 (패널 위에 잠깐 떠 있다가 사라집니다)
    if (state.message != "" && state.message_time < 1.8)
    {
        var message_alpha = alpha * (1 - clamp((state.message_time - 1.2) / 0.6, 0, 1));
        var message_rise = (1 - ui_ease_out_back(state.message_time / 0.25, 2)) * 4 * s;
        draw_set_halign(fa_left);
        draw_set_valign(fa_bottom);
        draw_set_alpha(message_alpha);
        draw_set_color(palette.shadow);
        // 제목 위 줄에 띄웁니다.
        ui_draw_text_smooth(x1 + s, y1 - 19 * s + message_rise, state.message, s, s, 0);
        draw_set_color(make_color_rgb(240, 120, 96));
        ui_draw_text_smooth(x1, y1 - 20 * s + message_rise, state.message, s, s, 0);
    }

    if (hovered >= 0)
    {
        var hover_bounds = crafting_slot_bounds(layout, hovered);
        crafting_draw_tooltip(_hero, recipes[hovered], hover_bounds, s);
    }

    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
}

/// 조합 칸 툴팁: 결과 아이템, 필요한 재료(보유/필요), 제작 가능 여부.
function crafting_draw_tooltip(_hero, _recipe, _bounds, _scale)
{
    var item = inventory_get_item(_recipe.result);
    if (is_undefined(item)) return;
    var palette = _hero.inventory_colors;
    var s = _scale;
    draw_set_font(_hero.inventory_font);
    draw_set_alpha(1);

    var ink = make_color_rgb(20, 15, 12);
    var gold_dark = make_color_rgb(132, 93, 47);
    var good = make_color_rgb(150, 215, 120);
    var bad = make_color_rgb(240, 120, 96);
    var line_h = 16;
    var icon_box = 30;
    var pad = 9;
    var material_icon = 12;
    var title = item.name + (_recipe.quantity > 1 ? " x" + string(_recipe.quantity) : "");
    var kind_text = inventory_kind_label(item);
    var header = "재료";
    var lines = [];
    for (var i = 0; i < array_length(_recipe.materials); i++)
    {
        var material = _recipe.materials[i];
        var material_item = inventory_get_item(material.id);
        var have = crafting_count(material.id);
        array_push(lines, {
            item: material_item,
            text: (is_undefined(material_item) ? material.id : material_item.name)
                + "  " + string(have) + " / " + string(material.quantity),
            colour: have >= material.quantity ? good : bad
        });
    }
    // 만들 수 있을 때는 따로 안내 문구를 넣지 않고, 못 만드는 이유만 보여 줍니다.
    var error = crafting_recipe_error(_recipe, crafting_goes_to_bag(_hero, _recipe));
    // 재료 부족은 재료 줄의 빨간 숫자로 보이니 문구는 따로 띄우지 않습니다.
    var status = error == CRAFTING_NO_MATERIALS ? "" : error;

    var body_w = icon_box + 8 + max(string_width(title), string_width(kind_text));
    body_w = max(body_w, string_width(header), string_width(status));
    for (var i = 0; i < array_length(lines); i++)
        body_w = max(body_w, material_icon + 4 + string_width(lines[i].text));
    var src_w = body_w + pad * 2;
    var src_h = pad + icon_box + 12 + line_h * (array_length(lines) + 1) + pad - 4;
    if (status != "") src_h += 4 + line_h;
    var tip_w = src_w * s;
    var tip_h = src_h * s;
    var gui_w = display_get_gui_width();
    var gui_h = display_get_gui_height();
    // 조합 패널은 인벤토리 왼쪽에 있으니 툴팁은 칸 오른쪽에 띄웁니다 (모자라면 왼쪽).
    var tip_x = _bounds[2] + 8 * s;
    if (tip_x + tip_w > gui_w - 4) tip_x = _bounds[0] - tip_w - 8 * s;
    tip_x = round(clamp(tip_x, 4, max(4, gui_w - tip_w - 4)));
    var tip_y = round(clamp((_bounds[1] + _bounds[3] - tip_h) * 0.5, 4, max(4, gui_h - tip_h - 4)));

    draw_set_alpha(0.45);
    draw_set_color(c_black);
    draw_rectangle(tip_x + 3 * s, tip_y + 3 * s, tip_x + tip_w + 3 * s, tip_y + tip_h + 3 * s, false);
    draw_set_alpha(1);
    draw_set_color(ink);
    draw_rectangle(tip_x, tip_y, tip_x + tip_w, tip_y + tip_h, false);
    draw_set_color(palette.wood);
    draw_rectangle(tip_x + s, tip_y + s, tip_x + tip_w - s, tip_y + tip_h - s, false);
    draw_set_color(palette.gold);
    draw_rectangle(tip_x + 3 * s, tip_y + 3 * s, tip_x + tip_w - 3 * s, tip_y + tip_h - 3 * s, true);

    // 결과 아이콘, 이름, 분류
    var icon_left = tip_x + round(pad * s);
    var icon_top = tip_y + round(pad * s);
    var icon_size = round(icon_box * s);
    draw_set_color(ink);
    draw_rectangle(icon_left, icon_top, icon_left + icon_size, icon_top + icon_size, false);
    draw_set_color(palette.well);
    draw_rectangle(icon_left + s, icon_top + s, icon_left + icon_size - s, icon_top + icon_size - s, false);
    ui_draw_item_icon(item, icon_left + icon_size * 0.5, icon_top + icon_size * 0.5, icon_size - 4 * s, 1);
    var text_left = icon_left + icon_size + round(8 * s);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_color(ink);
    ui_draw_text_smooth(text_left + s, icon_top + s, title, s, s, 0);
    draw_set_color(palette.parchment);
    ui_draw_text_smooth(text_left, icon_top, title, s, s, 0);
    draw_set_color(palette.gold);
    ui_draw_text_smooth(text_left, icon_top + round(17 * s), kind_text, s, s, 0);

    var cursor_y = icon_top + icon_size + round(6 * s);
    draw_set_color(gold_dark);
    draw_rectangle(icon_left, cursor_y, tip_x + tip_w - round(pad * s), cursor_y + max(1, floor(s)) - 1, false);
    cursor_y += round(6 * s);
    draw_set_color(palette.muted);
    ui_draw_text_smooth(tip_x + (tip_w - string_width(header) * s) * 0.5, cursor_y, header, s, s, 0);
    cursor_y += round(line_h * s);
    for (var i = 0; i < array_length(lines); i++)
    {
        var line = lines[i];
        if (!is_undefined(line.item))
            ui_draw_item_icon(line.item, icon_left + material_icon * 0.5 * s, cursor_y + 7 * s, material_icon * s, 1);
        draw_set_color(line.colour);
        ui_draw_text_smooth(icon_left + (material_icon + 4) * s, cursor_y, line.text, s, s, 0);
        cursor_y += round(line_h * s);
    }
    if (status != "")
    {
        cursor_y += round(4 * s);
        draw_set_color(bad);
        ui_draw_text_smooth(icon_left, cursor_y, status, s, s, 0);
    }
}

// =============================================================================
// 나무 상자
// - 설치한 나무 상자를 마우스로 고르고(흰 테두리) 가까이서 E를 누르면 인벤토리와 함께
//   18칸(9칸 x 2줄) 상자 창이 가방 위에 열립니다. E, 멀어짐, 인벤토리 닫기(Tab)로 닫힙니다.
// - 열려 있는 동안 상자는 3번 프레임(index 2), 닫히면 설치 프레임(2번, index 1)으로 돌아갑니다.
// - 칸 조작은 가방과 같습니다: 왼쪽 클릭 집기/놓기/바꾸기, 오른쪽 클릭 절반 집기/하나 놓기,
//   Shift+클릭으로 상자 칸은 가방으로, 가방 칸은 상자로 한 번에 옮깁니다.
// - 내용물은 설치 기록(global.placed_objects)의 items에 있고, building_snapshot()으로 함께 저장됩니다.
// - 상자를 부수면 내용물도 바닥에 떨어집니다 (scr_building placeable_hit).
// =============================================================================

#macro CHEST_COLUMNS 9
#macro CHEST_ROWS 2
#macro CHEST_SLOTS 18
#macro CHEST_FRAME_OPEN 2
#macro CHEST_REACH 72

/// 상자 칸 목록을 18칸으로 맞추고, 불러온 내용물(id·개수만 있는 칸)을 처음 쓸 때 진짜 칸으로 바꿉니다.
function chest_items(_record)
{
    if (!variable_struct_exists(_record, "items") || !is_array(_record.items))
        _record.items = array_create(CHEST_SLOTS, undefined);
    var old_count = array_length(_record.items);
    if (old_count != CHEST_SLOTS)
    {
        array_resize(_record.items, CHEST_SLOTS);
        for (var i = old_count; i < CHEST_SLOTS; i++) _record.items[i] = undefined;
    }
    for (var i = 0; i < CHEST_SLOTS; i++)
    {
        var saved = _record.items[i];
        if (!is_struct(saved)) { _record.items[i] = undefined; continue; }
        if (variable_struct_exists(saved, "object_id")) continue;
        var item_id = inventory_migrate_item_id(saved.id);
        var item = inventory_get_item(item_id);
        if (is_undefined(item) || item.kind == "bag") { _record.items[i] = undefined; continue; }
        var quantity = inventory_item_stackable(item) ? clamp(floor(saved.quantity), 1, 99) : 1;
        var slot = inventory_make_slot(item_id, quantity);
        if (variable_struct_exists(saved, "water") && is_numeric(saved.water)) slot.water = saved.water;
        if (variable_struct_exists(saved, "area_level") && is_numeric(saved.area_level))
            slot.area_level = item.kind == "tool" ? clamp(floor(saved.area_level), 0, item.tier) : saved.area_level;
        _record.items[i] = slot;
    }
    return _record.items;
}

function chest_state(_hero)
{
    if (!variable_instance_exists(_hero, "chest_ui")) _hero.chest_ui = { open: false, inst: noone };
    return _hero.chest_ui;
}

function chest_open(_hero)
{
    if (!variable_instance_exists(_hero, "chest_ui")) return false;
    return _hero.chest_ui.open && instance_exists(_hero.chest_ui.inst);
}

/// 지금 열린 상자의 설치 기록.
function chest_record(_hero)
{
    return chest_state(_hero).inst.placed_record;
}

function chest_close(_hero)
{
    var state = chest_state(_hero);
    if (instance_exists(state.inst))
    {
        var info = placeable_info(state.inst.item_id);
        state.inst.image_index = is_undefined(info) ? 1 : placeable_frame(info);
    }
    state.open = false;
    state.inst = noone;
}

/// 플레이어 Step에서 부릅니다 (workbench_step 바로 뒤): 고른 나무 상자 근처에서 E로 상자 창을 열고 닫습니다.
function chest_step(_hero)
{
    var state = chest_state(_hero);
    var pressed = keyboard_check_pressed(ord("E"));
    if (state.open)
    {
        if (pressed || !_hero.inventory_open || !instance_exists(state.inst)
            || point_distance(_hero.x, _hero.y, state.inst.x, state.inst.y) > CHEST_REACH)
        {
            // 가방을 먼저 닫아야 상자 칸으로 끌던 미리보기가 상자에 제대로 되돌아갑니다.
            if (_hero.inventory_open) _hero.inventory_close();
            chest_close(_hero);
        }
        else state.inst.image_index = CHEST_FRAME_OPEN;
        return;
    }
    if (!pressed || _hero.inventory_open) return;
    if (!room_is_field()) return;
    // 설계도 구역 메뉴(E)와 겹치지 않게, 구역을 가리키거나 설계도를 들고 있을 때는 건드리지 않습니다.
    if (building_ui().selected != noone || !is_undefined(building_held_blueprint(_hero))) return;
    // 마우스로 고른(흰 테두리가 보이는) 나무 상자에서만 열립니다. 멀리 있는 것은 제외.
    var target = placeable_ui().target;
    if (!instance_exists(target) || target.object_index != obj_wood_chest
        || !variable_instance_exists(target, "placed_record")
        || point_distance(_hero.x, _hero.y, target.x, target.y) > CHEST_REACH) return;
    chest_items(target.placed_record);
    state.open = true;
    state.inst = target;
    target.image_index = CHEST_FRAME_OPEN;
    _hero.inventory_open = true;
    sfx_play(snd_inventory_open);
}

/// 상자 칸의 묶음을 가방으로 옮깁니다 (Shift+클릭). 다 못 옮기면 남은 만큼 상자에 둡니다.
function chest_move_to_bag(_record, _index)
{
    var slot = _record.items[_index];
    if (!is_struct(slot)) return false;
    var item = inventory_get_item(slot.id);
    if (is_undefined(item)) return false;
    if (inventory_item_stackable(item))
    {
        var left = inventory_stack_add(slot.id, slot.quantity);
        if (left == slot.quantity) return false;
        if (left <= 0) _record.items[_index] = undefined;
        else slot.quantity = left;
        return true;
    }
    // 도구처럼 한 칸에 하나인 것은 물·범위 값을 그대로 지닌 채 빈 칸으로 옮깁니다.
    var empty = inventory_empty_slot();
    if (empty == -1) return false;
    global.inventory_slots[empty] = slot;
    _record.items[_index] = undefined;
    codex_discover(item.object_id);
    return true;
}

/// 상자가 열려 있을 때 가방 칸을 Shift+클릭하면 상자로 옮깁니다 (같은 묶음부터 채우고 빈 칸으로).
function chest_store_from_bag(_hero, _slot_index)
{
    if (!chest_open(_hero) || _slot_index < 0 || _slot_index >= array_length(global.inventory_slots)) return false;
    var source = global.inventory_slots[_slot_index];
    if (!is_struct(source)) return false;
    var item = inventory_get_item(source.id);
    if (is_undefined(item)) return false;
    var record = chest_record(_hero);
    chest_items(record);
    if (!inventory_item_stackable(item))
    {
        for (var i = 0; i < CHEST_SLOTS; i++)
        {
            if (is_struct(record.items[i])) continue;
            record.items[i] = source;
            global.inventory_slots[_slot_index] = undefined;
            return true;
        }
        return false;
    }
    var remaining = source.quantity;
    for (var i = 0; i < CHEST_SLOTS && remaining > 0; i++)
    {
        var target = record.items[i];
        if (!is_struct(target) || target.id != source.id || target.quantity >= 99) continue;
        var moved = min(99 - target.quantity, remaining);
        target.quantity += moved;
        remaining -= moved;
    }
    for (var i = 0; i < CHEST_SLOTS && remaining > 0; i++)
    {
        if (is_struct(record.items[i])) continue;
        var placed = min(99, remaining);
        record.items[i] = inventory_make_slot(source.id, placed);
        remaining -= placed;
    }
    if (remaining == source.quantity) return false;
    if (remaining <= 0) global.inventory_slots[_slot_index] = undefined;
    else source.quantity = remaining;
    return true;
}

// ---- 상자 창 배치 ----------------------------------------------------------------

/// 인벤토리 위, 같은 너비의 9x2 칸 창. 작업대 창처럼 가방을 최대(36칸)까지 넓혔을 때의 위쪽 끝을 기준으로
/// 고정해서, 지금 가방 크기와 상관없이 같은 자리에 열립니다 (사이에는 아이템 이름 줄 자리를 남깁니다).
function chest_layout(_hero)
{
    var inventory = _hero.inventory_layout();
    var scale = inventory.scale;
    var pad = _hero.inventory_padding;
    var size = _hero.inventory_slot_size;
    var step = _hero.inventory_slot_step;
    var width = pad * 2 + (CHEST_COLUMNS - 1) * step + size;
    var height = pad * 2 + (CHEST_ROWS - 1) * step + size;
    var left = inventory.x + (inventory.width - width) * 0.5 * scale;
    var max_rows = INVENTORY_MAX_SLOTS div _hero.inventory_columns;
    var max_height = _hero.inventory_row_top(max_rows - 1, _hero.inventory_grid_top) + size + pad;
    var max_top = display_get_gui_height() - max_height * scale;
    var top = max_top - (height + 24) * scale;
    return {
        x: round(left), y: round(max(4 + 18 * scale, top)), scale: scale,
        width: width, height: height, pad: pad, size: size, step: step
    };
}

function chest_slot_bounds(_layout, _index)
{
    var column = _index mod CHEST_COLUMNS;
    var row = _index div CHEST_COLUMNS;
    var left = _layout.x + (_layout.pad + column * _layout.step) * _layout.scale;
    var top = _layout.y + (_layout.pad + row * _layout.step) * _layout.scale;
    return [left, top, left + _layout.size * _layout.scale, top + _layout.size * _layout.scale];
}

function chest_pointer_over(_layout)
{
    return point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
        _layout.x, _layout.y, _layout.x + _layout.width * _layout.scale, _layout.y + _layout.height * _layout.scale);
}

function chest_hover_index(_layout)
{
    var pointer_x = device_mouse_x_to_gui(0);
    var pointer_y = device_mouse_y_to_gui(0);
    for (var i = 0; i < CHEST_SLOTS; i++)
    {
        var bounds = chest_slot_bounds(_layout, i);
        if (point_in_rectangle(pointer_x, pointer_y, bounds[0], bounds[1], bounds[2], bounds[3])) return i;
    }
    return -1;
}

// ---- 상자 창 입력 ----------------------------------------------------------------

/// 인벤토리가 열려 있을 때 플레이어 Step에서 부릅니다.
/// 마우스가 상자 창 위에 있으면 true (이때는 아이템 버리기를 막습니다).
/// 끌기 중 마우스가 가리키는 상자 칸 (INVENTORY_CHEST_BASE + 칸), 없으면 -1.
function chest_drag_pointer(_hero)
{
    if (!chest_open(_hero)) return -1;
    var index = chest_hover_index(chest_layout(_hero));
    return index < 0 ? -1 : INVENTORY_CHEST_BASE + index;
}

function chest_handle_input(_hero, _left_pressed, _right_pressed)
{
    if (!chest_open(_hero)) return false;
    var layout = chest_layout(_hero);
    if (!chest_pointer_over(layout)) return false;
    if (!_left_pressed && !_right_pressed) return true;
    // 가방에서 끌어서 나눠 놓던 중이면 상자 칸 클릭은 받지 않습니다.
    if (_hero.inventory_drag_mode != "") return true;
    var index = chest_hover_index(layout);
    if (index < 0) return true;
    var record = chest_record(_hero);
    chest_items(record);
    var slot = record.items[index];
    var held = _hero.inventory_held_stack;
    var has_held = is_struct(held);
    var changed = false;
    _hero.inventory_last_click_slot = -1;
    _hero.inventory_last_click_time = -1000;

    if (keyboard_check(vk_shift) && !has_held)
    {
        changed = chest_move_to_bag(record, index);
    }
    else if (has_held)
    {
        // 들고 있으면 인벤토리처럼 끌기를 시작합니다 (왼쪽: 끌어서 나눠 놓기, 오른쪽: 지나가는 칸마다 하나씩).
        // 놓는 것은 주인공 Step의 끌기 처리(inventory_drag_add_slot / inventory_hold_left)가 합니다.
        var drag_index = INVENTORY_CHEST_BASE + index;
        if (_left_pressed)
        {
            _hero.inventory_drag_mode = "left";
            _hero.inventory_drag_slots = [drag_index];
            _hero.inventory_drag_baseline = inventory_copy_stack(held, held.quantity);
            _hero.inventory_drag_snapshots = [inventory_drag_snapshot(drag_index)];
        }
        else
        {
            _hero.inventory_drag_mode = "right";
            _hero.inventory_drag_slots = [drag_index];
            changed = inventory_hold_right(_hero, drag_index);
        }
    }
    else if (_left_pressed)
    {
        if (!has_held)
        {
            // 집기: 원래 칸이 가방이 아니므로 source는 -1 (인벤토리를 닫으면 가방, 가득 차면 발밑으로).
            if (is_struct(slot))
            {
                _hero.inventory_held_stack = slot;
                _hero.inventory_held_source = -1;
                record.items[index] = undefined;
                changed = true;
            }
        }
        else if (!is_struct(slot))
        {
            record.items[index] = held;
            _hero.inventory_held_stack = undefined;
            _hero.inventory_held_source = -1;
            changed = true;
        }
        else if (slot.id == held.id && inventory_item_stackable(inventory_get_item(held.id)))
        {
            var moved = min(99 - slot.quantity, held.quantity);
            if (moved > 0)
            {
                slot.quantity += moved;
                held.quantity -= moved;
                if (held.quantity <= 0)
                {
                    _hero.inventory_held_stack = undefined;
                    _hero.inventory_held_source = -1;
                }
                changed = true;
            }
        }
        else
        {
            // 다른 아이템이면 서로 바꿉니다.
            record.items[index] = held;
            _hero.inventory_held_stack = slot;
            _hero.inventory_held_source = -1;
            changed = true;
        }
    }
    else if (_right_pressed)
    {
        if (!has_held)
        {
            // 절반 집기 (한 칸에 하나인 것과 1개짜리는 통째로).
            if (is_struct(slot))
            {
                var item = inventory_get_item(slot.id);
                var take = slot.quantity;
                if (inventory_item_stackable(item) && slot.quantity > 1) take = ceil(slot.quantity * 0.5);
                _hero.inventory_held_stack = inventory_copy_stack(slot, take);
                _hero.inventory_held_source = -1;
                slot.quantity -= take;
                if (slot.quantity <= 0) record.items[index] = undefined;
                changed = true;
                // 가방처럼 집은 채로 오른쪽 버튼을 끌면 지나가는 칸마다 하나씩 놓습니다.
                _hero.inventory_drag_mode = "right";
                _hero.inventory_drag_slots = [INVENTORY_CHEST_BASE + index];
            }
        }
        else if (inventory_item_stackable(inventory_get_item(held.id)))
        {
            // 하나 놓기.
            if (!is_struct(slot)) { record.items[index] = inventory_make_slot(held.id, 1); changed = true; }
            else if (slot.id == held.id && slot.quantity < 99) { slot.quantity += 1; changed = true; }
            if (changed)
            {
                held.quantity -= 1;
                if (held.quantity <= 0)
                {
                    _hero.inventory_held_stack = undefined;
                    _hero.inventory_held_source = -1;
                }
            }
        }
        else if (!is_struct(slot))
        {
            record.items[index] = held;
            _hero.inventory_held_stack = undefined;
            _hero.inventory_held_source = -1;
            changed = true;
        }
    }
    if (changed) sfx_play(snd_pickup_item, 0.08);
    return true;
}

// ---- 상자 창 그리기 --------------------------------------------------------------

/// 플레이어 Draw GUI에서 인벤토리 패널을 그린 뒤, 가방 툴팁보다 먼저 부릅니다.
function chest_draw(_hero, _hover_enabled)
{
    if (!_hero.inventory_open || !chest_open(_hero)) return;
    var layout = chest_layout(_hero);
    var s = layout.scale;
    var palette = _hero.inventory_colors;
    var open_anim = _hero.ui_inv_anim;
    var alpha = ui_ease_out_cubic(open_anim / 0.6);
    var rise = round((1 - ui_ease_out_cubic(open_anim)) * 14 * s);
    var x1 = layout.x;
    var y1 = layout.y + rise;
    var x2 = x1 + layout.width * s;
    var y2 = y1 + layout.height * s;
    var record = chest_record(_hero);
    var items = chest_items(record);

    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    var old_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    draw_set_font(_hero.inventory_font);

    // 인벤토리·조합 패널과 같은 나무 틀
    var ink = make_color_rgb(20, 15, 12);
    var gold_dark = make_color_rgb(132, 93, 47);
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
    var title_x = (x1 + x2) * 0.5;
    var title_y = y1 - 3 * s;
    var title_text = "나무 상자";
    draw_set_color(palette.shadow);
    ui_draw_text_smooth(title_x + s, title_y + s, title_text, s, s, 0);
    draw_set_color(palette.parchment);
    ui_draw_text_smooth(title_x, title_y, title_text, s, s, 0);

    var hovered = _hover_enabled && open_anim >= 1 ? chest_hover_index(layout) : -1;
    for (var i = 0; i < CHEST_SLOTS; i++)
    {
        var bounds = chest_slot_bounds(layout, i);
        var left = bounds[0];
        var top = bounds[1] + rise;
        var right = bounds[2];
        var bottom = bounds[3] + rise;
        var is_hover = i == hovered;
        draw_set_alpha(alpha);
        draw_set_color(is_hover ? palette.bronze : palette.wood_highlight);
        draw_rectangle(left + s, top, right - s, bottom, false);
        draw_rectangle(left, top + s, right, bottom - s, false);
        draw_set_color(palette.shadow);
        draw_rectangle(left + 2 * s, top + 2 * s, right - 2 * s, bottom - 2 * s, false);
        var well = is_hover ? palette.selected_well : palette.well;
        draw_set_color(well);
        draw_rectangle(left + 3 * s, top + 4 * s, right - 3 * s, bottom - 3 * s, false);
        draw_set_color(merge_colour(well, palette.parchment, 0.12));
        draw_rectangle(left + 4 * s, top + 4 * s, right - 4 * s, top + 4 * s + max(1, floor(s)) - 1, false);

        var slot = items[i];
        if (!is_struct(slot)) continue;
        var item = inventory_get_item(slot.id);
        if (is_undefined(item)) continue;
        if (item.sprite != noone && sprite_exists(item.sprite))
        {
            var box = (layout.size - 6) * s;
            var source = max(sprite_get_width(item.sprite), sprite_get_height(item.sprite));
            var icon_size = source * max(1, floor((box - 2) / source));
            var cx = (left + right) * 0.5;
            var cy = (top + bottom) * 0.5;
            codex_draw_item(item, [cx - icon_size * 0.5 - 1, cy - icon_size * 0.5 - 1,
                cx + icon_size * 0.5 + 1, cy + icon_size * 0.5 + 1], true, true, true, alpha);
        }
        if (inventory_item_stackable(item) && slot.quantity > 1)
        {
            draw_set_font(_hero.inventory_quantity_font);
            draw_set_halign(fa_right);
            draw_set_valign(fa_bottom);
            draw_set_alpha(alpha);
            draw_set_color(palette.shadow);
            ui_draw_text_smooth(right - 2 * s, bottom - s, string(slot.quantity), s, s, 0);
            draw_set_color(palette.parchment);
            ui_draw_text_smooth(right - 3 * s, bottom - 2 * s, string(slot.quantity), s, s, 0);
            draw_set_font(_hero.inventory_font);
        }
    }

    // 손에 든 것이 없을 때 상자 칸 아이템 설명창 (가방 칸과 같은 툴팁)
    if (hovered >= 0 && !is_struct(_hero.inventory_held_stack) && is_struct(items[hovered]))
    {
        var hover_item = inventory_get_item(items[hovered].id);
        if (!is_undefined(hover_item))
            inventory_draw_hover_tooltip({
                item: hover_item, slot: items[hovered], bounds: chest_slot_bounds(layout, hovered),
                scale: s, font: _hero.inventory_font, palette: palette
            });
    }

    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
}

// =============================================================================
// 나무 도마
// - 설치한 나무 도마를 마우스로 고르고(흰 테두리) 가까이서 E를 누르면 인벤토리와 함께 도마 창이 열립니다.
//   E, 멀어짐, 인벤토리 닫기(Tab)로 닫히고, 도마 위에 남은 재료는 가방으로 돌아갑니다 (가득 차면 발밑에 떨어짐).
// - 올리기: 작물·열매(하트비트, 꿀사과, 그림자베리 등)를 들고 도마를 왼쪽 클릭하거나 가방 칸을 Shift+클릭. 한 번에 하나씩.
// - 자르기: 도마 창 위에서 오른쪽 버튼을 누른 채 끌면 점선이 보이고, 떼면 그 선을 따라 재료가 잘립니다.
//   선이 조각을 절반 이상 가로지르면 그 조각이 둘로 나뉘어 살짝 벌어집니다. 여러 번 잘라 원하는 모양을 만들 수 있습니다.
// - 3번 자르면 요리 설정(scr_cooking_entries)의 station "board" 결과물로 바뀌고 잠시 뒤 가방에 들어갑니다:
//   하트비트 → 잘린 하트비트, 잘린 하트비트 → 채 썬 하트비트, 얼음당근 → 채 썬 얼음당근 (고품질은 고품질 그대로).
//   결과물이 없는 재료(꿀사과, 그림자베리 등)는 모양만 잘리고, 꺼내면 원래 재료 그대로 돌아옵니다.
// - 꺼내기: 빈손으로 도마를 왼쪽 클릭하면 손에 들고, Shift+클릭하면 가방으로 옮깁니다 (자르던 것은 원래 재료로).
// - 조각은 볼록 다각형이고, 자를 때 한 번 다각형 안의 픽셀 줄(span)을 구해 두었다가 draw_sprite_part_ext로
//   한 줄씩 그립니다 (픽셀 그림이 그대로 유지되고, 매 프레임은 조각 위치 보간만 합니다).
// =============================================================================

#macro BOARD_REACH 72
#macro BOARD_CUTS_NEEDED 3
#macro BOARD_MAX_PIECES 24
#macro BOARD_ITEM_ZOOM 3
#macro BOARD_PIP_AREA 44
#macro BOARD_GAP 1.5

function cutting_board_state(_hero)
{
    if (!variable_instance_exists(_hero, "board_ui"))
        _hero.board_ui = {
            open: false, inst: noone, slot: undefined, phase: "empty", cuts: 0, timer: 0, pop: 1,
            pieces: [], sprite: noone, frame: 0, sprite_w: 32, sprite_h: 32,
            stroke: false, stroke_x: 0, stroke_y: 0, flash: undefined,
            message: "", message_time: 0
        };
    return _hero.board_ui;
}

function cutting_board_open(_hero)
{
    if (!variable_instance_exists(_hero, "board_ui")) return false;
    return _hero.board_ui.open && instance_exists(_hero.board_ui.inst);
}

function cutting_board_say(_state, _text)
{
    _state.message = _text;
    _state.message_time = 1.8;
}

/// 도마에서 3번 잘랐을 때 바뀌는 아이템 id (요리 설정의 station "board"), 없으면 undefined.
function cutting_board_result(_item_id)
{
    var item = inventory_get_item(_item_id);
    if (is_undefined(item) || !variable_struct_exists(item, "object_id")) return undefined;
    cooking_initialize();
    var quality = variable_struct_exists(item, "quality_id") ? item.quality_id : "normal";
    for (var i = 0; i < array_length(global.cooking_recipes); i++)
    {
        var recipe = global.cooking_recipes[i];
        if (recipe.ingredient != item.object_id || !is_array(recipe.steps) || array_length(recipe.steps) == 0) continue;
        if (recipe.steps[0].station != "board") continue;
        var output = cooking_output_id(recipe, 0, quality);
        if (is_undefined(inventory_get_item(output))) output = cooking_output_id(recipe, 0);
        if (!is_undefined(inventory_get_item(output))) return output;
    }
    return undefined;
}

/// 도마에 올릴 수 있는 것: 작물, 먹을 수 있는 열매(꿀사과·그림자베리), 도마 조리법의 재료(잘린 하트비트 등).
function cutting_board_accepts(_item_id)
{
    var item = inventory_get_item(_item_id);
    if (is_undefined(item)) return false;
    if (item.kind == "crop") return true;
    if (item.kind == "item" && variable_struct_exists(item, "kind_label") && item.kind_label == "음식") return true;
    return !is_undefined(cutting_board_result(_item_id));
}

/// 도마 위 재료를 바꿉니다 (undefined면 비움). 조각은 스프라이트 전체 사각형 하나에서 시작합니다.
function cutting_board_set_slot(_state, _slot)
{
    _state.slot = _slot;
    _state.pieces = [];
    _state.cuts = 0;
    _state.timer = 0;
    _state.stroke = false;
    _state.phase = "empty";
    if (!is_struct(_slot)) return;
    _state.phase = "ready";
    _state.pop = 0;
    var item = inventory_get_item(_slot.id);
    if (is_undefined(item)) return;
    // 아이템 정의의 스프라이트가 없으면 오브젝트 스프라이트를 씁니다.
    var spr = variable_struct_exists(item, "sprite") ? item.sprite : noone;
    if (!sprite_exists(spr) && variable_struct_exists(item, "object_id") && object_exists(item.object_id))
        spr = object_get_sprite(item.object_id);
    if (!sprite_exists(spr)) return;
    var frame = variable_struct_exists(item, "quality_id") ? (item.quality_id == "high" ? 1 : 0)
        : (variable_struct_exists(item, "sprite_frame") ? item.sprite_frame : 0);
    frame = clamp(frame, 0, sprite_get_number(spr) - 1);
    var w = sprite_get_width(spr);
    var h = sprite_get_height(spr);
    _state.sprite = spr;
    _state.frame = frame;
    _state.sprite_w = w;
    _state.sprite_h = h;
    var pts = [0, 0, w, 0, w, h, 0, h];
    _state.pieces = [{ pts: pts, spans: cutting_board_spans(pts, h), ox: 0, oy: 0, tx: 0, ty: 0 }];
}

/// 볼록 다각형 안에 중심이 들어가는 스프라이트 픽셀을 줄마다 [y, 왼쪽 x, 너비]로 모읍니다 (자를 때 한 번).
/// 픽셀은 중심 기준으로 한쪽 조각에만 들어가므로 조각 사이에 빈틈이나 겹침이 없습니다.
function cutting_board_spans(_pts, _height)
{
    var spans = [];
    var count = array_length(_pts) div 2;
    for (var row = 0; row < _height; row++)
    {
        var yc = row + 0.5;
        var x_min = infinity;
        var x_max = -infinity;
        for (var i = 0; i < count; i++)
        {
            var j = (i + 1) mod count;
            var y1 = _pts[i * 2 + 1];
            var y2 = _pts[j * 2 + 1];
            if ((y1 <= yc && y2 > yc) || (y2 <= yc && y1 > yc))
            {
                var x1 = _pts[i * 2];
                var xc = x1 + (_pts[j * 2] - x1) * (yc - y1) / (y2 - y1);
                x_min = min(x_min, xc);
                x_max = max(x_max, xc);
            }
        }
        if (x_max <= x_min) continue;
        var left = ceil(x_min - 0.5);
        var right = floor(x_max - 0.5);
        if (right >= left) array_push(spans, row, left, right - left + 1);
    }
    return spans;
}

/// 마지막으로 자른 뒤: 결과물로 바꾸고 알림을 띄웁니다. 잠시 보여 준 뒤 가방에 넣습니다 (cutting_board_animate).
function cutting_board_finish(_state)
{
    var result_id = is_struct(_state.slot) ? cutting_board_result(_state.slot.id) : undefined;
    if (is_undefined(result_id)) { _state.phase = "ready"; return; }
    cutting_board_set_slot(_state, inventory_make_slot(result_id, 1));
    _state.phase = "result";
    _state.timer = 0.5;
    inventory_notify_gain(result_id, 1);
    sfx_play(snd_pickup_item, 0.05);
}

/// 도마 위 재료를 가방으로 돌려보냅니다. 가방이 가득 차면 발밑에 떨어뜨립니다.
function cutting_board_return_item(_hero)
{
    var state = cutting_board_state(_hero);
    if (state.phase == "settle") cutting_board_finish(state);
    var slot = state.slot;
    cutting_board_set_slot(state, undefined);
    if (!is_struct(slot)) return;
    var left = inventory_stack_add(slot.id, slot.quantity);
    if (left > 0)
    {
        var feet = item_drop_hero_point(_hero);
        item_drop_create(slot.id, left, feet.x, feet.y, building_room_key(), slot);
    }
}

function cutting_board_close(_hero)
{
    var state = cutting_board_state(_hero);
    cutting_board_return_item(_hero);
    state.open = false;
    state.inst = noone;
    state.flash = undefined;
    state.message = "";
    state.message_time = 0;
}

/// 저장 직전(inventory_snapshot): 도마 위에 있던 재료를 가방으로 돌려 저장에서 빠지지 않게 합니다.
function cutting_board_flush()
{
    with (obj_main_chr_girl)
        if (variable_instance_exists(id, "board_ui") && is_struct(board_ui.slot)) cutting_board_close(id);
}

/// 플레이어 Step에서 부릅니다 (chest_step 바로 뒤): 고른 나무 도마 근처에서 E로 도마 창을 열고 닫습니다.
function cutting_board_step(_hero)
{
    var state = cutting_board_state(_hero);
    var pressed = keyboard_check_pressed(ord("E"));
    if (state.open)
    {
        if (pressed || !_hero.inventory_open || !instance_exists(state.inst)
            || point_distance(_hero.x, _hero.y, state.inst.x, state.inst.y) > BOARD_REACH)
        {
            cutting_board_close(_hero);
            if (_hero.inventory_open) _hero.inventory_close();
        }
        else cutting_board_animate(state);
        return;
    }
    if (!pressed || _hero.inventory_open) return;
    if (!room_is_field()) return;
    // 설계도 구역 메뉴(E)와 겹치지 않게, 구역을 가리키거나 설계도를 들고 있을 때는 건드리지 않습니다.
    if (building_ui().selected != noone || !is_undefined(building_held_blueprint(_hero))) return;
    // 마우스로 고른(흰 테두리가 보이는) 나무 도마에서만 열립니다. 멀리 있는 것은 제외.
    var target = placeable_ui().target;
    if (!instance_exists(target) || target.object_index != obj_wood_board
        || point_distance(_hero.x, _hero.y, target.x, target.y) > BOARD_REACH) return;
    cutting_board_set_slot(state, undefined);
    state.open = true;
    state.inst = target;
    state.flash = undefined;
    state.message = "";
    state.message_time = 0;
    _hero.inventory_open = true;
    sfx_play(snd_inventory_open);
}

/// 창이 열려 있을 때 매 프레임: 조각을 목표 위치로 미끄러뜨리고 타이머를 진행합니다 (조각 수 최대 24개).
function cutting_board_animate(_state)
{
    var dt = ui_dt();
    var follow = 1 - exp(-14 * dt);
    var pieces = _state.pieces;
    for (var i = 0; i < array_length(pieces); i++)
    {
        var piece = pieces[i];
        piece.ox += (piece.tx - piece.ox) * follow;
        piece.oy += (piece.ty - piece.oy) * follow;
    }
    _state.pop = min(1, _state.pop + dt / 0.25);
    if (is_struct(_state.flash))
    {
        _state.flash.t -= dt;
        if (_state.flash.t <= 0) _state.flash = undefined;
    }
    if (_state.message_time > 0) _state.message_time -= dt;
    if (_state.phase == "settle")
    {
        _state.timer -= dt;
        if (_state.timer <= 0) cutting_board_finish(_state);
    }
    else if (_state.phase == "result" && _state.timer > 0)
    {
        _state.timer -= dt;
        if (_state.timer > 0) return;
        var slot = _state.slot;
        if (inventory_stack_add(slot.id, slot.quantity) <= 0)
        {
            cutting_board_set_slot(_state, undefined);
            sfx_play(snd_pickup_item, 0.08);
        }
        else cutting_board_say(_state, "가방이 가득 찼습니다.");
    }
}

// ---- 도마 창 배치 ----------------------------------------------------------------

/// 상자 창과 같은 자리·너비 (인벤토리 위). 가운데에 나무판, 왼쪽에 조작 안내, 오른쪽에 재료 이름과 진행도.
function cutting_board_layout(_hero)
{
    var inventory = _hero.inventory_layout();
    var scale = inventory.scale;
    var pad = _hero.inventory_padding;
    var width = pad * 2 + (CHEST_COLUMNS - 1) * _hero.inventory_slot_step + _hero.inventory_slot_size;
    var left = inventory.x + (inventory.width - width) * 0.5 * scale;
    var max_rows = INVENTORY_MAX_SLOTS div _hero.inventory_columns;
    var max_height = _hero.inventory_row_top(max_rows - 1, _hero.inventory_grid_top) + _hero.inventory_slot_size + pad;
    var max_top = display_get_gui_height() - max_height * scale;
    // 창 높이: 기본 크기, 단 화면 위쪽(4+18px)과 인벤토리(24px 간격) 사이에 들어가도록 줄입니다.
    var room_h = (max_top - (4 + 18 * scale) - 24 * scale) / scale;
    // 재료 크기: 인벤토리 아이콘(스프라이트 1px을 icon_k 화면 px로 그림)의 BOARD_ITEM_ZOOM배.
    // 창 높이는 그 재료와 아래 칸 줄이 딱 들어가는 크기로 하고, 화면이 낮으면 재료를 줄입니다.
    var icon_k = max(1, floor((_hero.inventory_slot_size - 6) * scale - 2) div 32);
    var item_k = icon_k * BOARD_ITEM_ZOOM;
    var wanted_h = 32 * item_k / scale + BOARD_PIP_AREA + 16 + pad * 2;
    var height = min(wanted_h, max(120, room_h));
    var top = max_top - (height + 24) * scale;
    // 나무판은 창을 거의 가득 채우고, 재료는 위쪽에, 자른 횟수 칸은 재료 아래 BOARD_PIP_AREA 줄에 둡니다.
    var board_h = height - pad * 2;
    var board_w = width - pad * 2;
    item_k = max(1, min(item_k, floor((board_h - BOARD_PIP_AREA - 16) * scale / 32)));
    var pixel = item_k / scale;
    return {
        x: recipe_book_panel_x(_hero, round(left), scale), y: round(max(4 + 18 * scale, top)), scale: scale, width: width, height: height, pad: pad,
        board_x: pad, board_y: pad, board_w: board_w, board_h: board_h,
        // 재료 스프라이트 1px을 몇 px로 그릴지 (나무판 안에서 가능한 가장 크게)
        pixel: pixel,
        // 재료 중심의 나무판 안쪽 y (위 여백과 아래 칸 영역 사이의 가운데), 칸 줄의 가운데 y
        center_y: (board_h - BOARD_PIP_AREA) * 0.5,
        pip_y: board_h - BOARD_PIP_AREA * 0.5 - 2
    };
}

function cutting_board_pointer_over(_layout)
{
    return point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
        _layout.x, _layout.y, _layout.x + _layout.width * _layout.scale, _layout.y + _layout.height * _layout.scale);
}

/// 재료 그림의 화면 중심과 배율(스프라이트 1px당 화면 px): [cx, cy, k]
function cutting_board_center(_layout)
{
    var s = _layout.scale;
    return [_layout.x + (_layout.board_x + _layout.board_w * 0.5) * s,
            _layout.y + (_layout.board_y + _layout.center_y) * s,
            _layout.pixel * s];
}

// ---- 자르기 ----------------------------------------------------------------------

function cutting_board_area(_pts)
{
    var count = array_length(_pts) div 2;
    var sum = 0;
    for (var i = 0; i < count; i++)
    {
        var j = (i + 1) mod count;
        sum += _pts[i * 2] * _pts[j * 2 + 1] - _pts[j * 2] * _pts[i * 2 + 1];
    }
    return abs(sum) * 0.5;
}

/// 볼록 다각형 조각을 선 A + t·D (조각 기준 좌표)로 나눕니다. 법선 N 쪽이 앞쪽.
/// 선분이 조각을 절반 이상 가로지르지 않거나 한쪽이 너무 작으면 undefined.
function cutting_board_split_piece(_piece, _ax, _ay, _dx, _dy, _nx, _ny, _height)
{
    var pts = _piece.pts;
    var count = array_length(pts) div 2;
    var line_d = _nx * _ax + _ny * _ay;
    var length_sq = _dx * _dx + _dy * _dy;
    var front = [];
    var back = [];
    var t_min = infinity;
    var t_max = -infinity;
    for (var i = 0; i < count; i++)
    {
        var j = (i + 1) mod count;
        var x1 = pts[i * 2];
        var y1 = pts[i * 2 + 1];
        var x2 = pts[j * 2];
        var y2 = pts[j * 2 + 1];
        var s1 = _nx * x1 + _ny * y1 - line_d;
        var s2 = _nx * x2 + _ny * y2 - line_d;
        if (s1 >= 0) array_push(front, x1, y1);
        if (s1 <= 0) array_push(back, x1, y1);
        if ((s1 > 0 && s2 < 0) || (s1 < 0 && s2 > 0))
        {
            var f = s1 / (s1 - s2);
            var ix = x1 + (x2 - x1) * f;
            var iy = y1 + (y2 - y1) * f;
            array_push(front, ix, iy);
            array_push(back, ix, iy);
            var t = ((ix - _ax) * _dx + (iy - _ay) * _dy) / length_sq;
            t_min = min(t_min, t);
            t_max = max(t_max, t);
        }
    }
    if (array_length(front) < 6 || array_length(back) < 6 || t_max <= t_min) return undefined;
    // 선을 조각 끝까지 긋지 않아도, 조각을 지나는 길이의 절반 이상을 그었으면 끝까지 자릅니다.
    if (min(t_max, 1) - max(t_min, 0) < (t_max - t_min) * 0.5) return undefined;
    var area_front = cutting_board_area(front);
    var area_back = cutting_board_area(back);
    if (min(area_front, area_back) < max(2, (area_front + area_back) * 0.06)) return undefined;
    var spans_front = cutting_board_spans(front, _height);
    var spans_back = cutting_board_spans(back, _height);
    if (array_length(spans_front) == 0 || array_length(spans_back) == 0) return undefined;
    return [
        { pts: front, spans: spans_front, ox: _piece.ox, oy: _piece.oy, tx: _piece.tx + _nx * BOARD_GAP, ty: _piece.ty + _ny * BOARD_GAP },
        { pts: back, spans: spans_back, ox: _piece.ox, oy: _piece.oy, tx: _piece.tx - _nx * BOARD_GAP, ty: _piece.ty - _ny * BOARD_GAP }
    ];
}

/// 화면 좌표 선(오른쪽 버튼을 누른 곳 → 뗀 곳)으로 자릅니다. 한 조각이라도 잘리면 1번 자른 것으로 셉니다.
function cutting_board_cut(_state, _layout, _gx1, _gy1, _gx2, _gy2)
{
    if (_state.phase != "ready" || array_length(_state.pieces) == 0) return false;
    if (point_distance(_gx1, _gy1, _gx2, _gy2) < 10 * _layout.scale) return false;
    var center = cutting_board_center(_layout);
    var half_w = _state.sprite_w * 0.5;
    var half_h = _state.sprite_h * 0.5;
    var ax = (_gx1 - center[0]) / center[2] + half_w;
    var ay = (_gy1 - center[1]) / center[2] + half_h;
    var bx = (_gx2 - center[0]) / center[2] + half_w;
    var by = (_gy2 - center[1]) / center[2] + half_h;
    var dx = bx - ax;
    var dy = by - ay;
    var seg_len = sqrt(dx * dx + dy * dy);
    if (seg_len <= 0) return false;
    var nx = -dy / seg_len;
    var ny = dx / seg_len;
    var pieces = _state.pieces;
    var count = array_length(pieces);
    var result = [];
    var cut_any = false;
    for (var i = 0; i < count; i++)
    {
        var piece = pieces[i];
        var split = array_length(result) + (count - i) + 1 <= BOARD_MAX_PIECES
            ? cutting_board_split_piece(piece, ax - piece.ox, ay - piece.oy, dx, dy, nx, ny, _state.sprite_h) : undefined;
        if (is_undefined(split)) { array_push(result, piece); continue; }
        array_push(result, split[0], split[1]);
        cut_any = true;
    }
    if (!cut_any) return false;
    _state.pieces = result;
    _state.cuts += 1;
    _state.flash = { x1: _gx1, y1: _gy1, x2: _gx2, y2: _gy2, t: 0.18 };
    sfx_play(snd_wooden_board, 0.1);
    if (_state.cuts >= BOARD_CUTS_NEEDED)
    {
        if (!is_undefined(cutting_board_result(_state.slot.id)))
        {
            _state.phase = "settle";
            _state.timer = 0.35;
        }
    }
    return true;
}

// ---- 도마 창 입력 ----------------------------------------------------------------

/// 인벤토리가 열려 있을 때 플레이어 Step에서 부릅니다.
/// 마우스가 도마 창 위에 있거나 자르는 중이면 true (이때는 아이템 버리기를 막습니다).
function cutting_board_handle_input(_hero, _left_pressed, _right_pressed, _right_released)
{
    if (!cutting_board_open(_hero)) return false;
    var state = cutting_board_state(_hero);
    var layout = cutting_board_layout(_hero);
    var pointer_x = device_mouse_x_to_gui(0);
    var pointer_y = device_mouse_y_to_gui(0);
    // 자르는 중: 오른쪽 버튼을 떼면 (창 밖에서 떼도) 그 선으로 자릅니다.
    if (state.stroke)
    {
        if (_right_released || !mouse_check_button(mb_right))
        {
            state.stroke = false;
            cutting_board_cut(state, layout, state.stroke_x, state.stroke_y, pointer_x, pointer_y);
        }
        return true;
    }
    if (!cutting_board_pointer_over(layout)) return false;
    if (!_left_pressed && !_right_pressed) return true;
    // 가방에서 끌어서 나눠 놓던 중이면 도마 클릭은 받지 않습니다.
    if (_hero.inventory_drag_mode != "") return true;
    _hero.inventory_last_click_slot = -1;
    _hero.inventory_last_click_time = -1000;

    if (_right_pressed)
    {
        if (state.phase == "ready" && array_length(state.pieces) > 0)
        {
            state.stroke = true;
            state.stroke_x = pointer_x;
            state.stroke_y = pointer_y;
        }
        return true;
    }

    var held = _hero.inventory_held_stack;
    if (is_struct(held))
    {
        // 올리기: 들고 있는 것에서 하나만 도마에 놓습니다.
        if (is_struct(state.slot)) return true;
        if (!cutting_board_accepts(held.id)) { cutting_board_say(state, "올릴 수 없는 아이템입니다."); return true; }
        cutting_board_set_slot(state, inventory_copy_stack(held, 1));
        held.quantity -= 1;
        if (held.quantity <= 0)
        {
            _hero.inventory_held_stack = undefined;
            _hero.inventory_held_source = -1;
        }
        sfx_play(snd_pickup_item, 0.08);
        return true;
    }

    // 꺼내기: 빈손 클릭은 손에, Shift+클릭은 가방으로. 자르던 것은 원래 재료로 돌아옵니다.
    if (!is_struct(state.slot) || state.phase == "settle") return true;
    var slot = state.slot;
    if (keyboard_check(vk_shift))
    {
        if (inventory_stack_add(slot.id, slot.quantity) > 0) { cutting_board_say(state, "가방이 가득 찼습니다."); return true; }
        cutting_board_set_slot(state, undefined);
    }
    else
    {
        cutting_board_set_slot(state, undefined);
        _hero.inventory_held_stack = slot;
        _hero.inventory_held_source = -1;
    }
    sfx_play(snd_pickup_item, 0.08);
    return true;
}

/// 도마 창이 열려 있을 때 가방 칸을 Shift+클릭하면 그 칸에서 하나를 도마에 올립니다.
function cutting_board_store_from_bag(_hero, _slot_index)
{
    if (!cutting_board_open(_hero) || _slot_index < 0 || _slot_index >= array_length(global.inventory_slots)) return false;
    var state = cutting_board_state(_hero);
    var source = global.inventory_slots[_slot_index];
    if (!is_struct(source)) return false;
    if (is_struct(state.slot)) return false;
    if (!cutting_board_accepts(source.id)) { cutting_board_say(state, "올릴 수 없는 아이템입니다."); return false; }
    cutting_board_set_slot(state, inventory_copy_stack(source, 1));
    source.quantity -= 1;
    if (source.quantity <= 0) global.inventory_slots[_slot_index] = undefined;
    sfx_play(snd_pickup_item, 0.08);
    return true;
}

// ---- 도마 창 그리기 --------------------------------------------------------------

/// 조각들을 픽셀 줄(span)마다 draw_sprite_part_ext로 그립니다. 그림자(검게 칠한 같은 조각)를 먼저, 그 위에 본체.
function cutting_board_draw_pieces(_state, _cx, _cy, _k, _shadow, _alpha)
{
    var pieces = _state.pieces;
    if (array_length(pieces) == 0 || !sprite_exists(_state.sprite)) return;
    var spr = _state.sprite;
    var frame = _state.frame;
    var half_w = _state.sprite_w * 0.5;
    var half_h = _state.sprite_h * 0.5;
    for (var pass = 0; pass < 2; pass++)
    {
        var colour = pass == 0 ? c_black : c_white;
        var alpha = pass == 0 ? _alpha * 0.3 : _alpha;
        var offset = pass == 0 ? _shadow : 0;
        for (var i = 0; i < array_length(pieces); i++)
        {
            var piece = pieces[i];
            var spans = piece.spans;
            var base_x = _cx + (piece.ox - half_w) * _k + offset;
            var base_y = _cy + (piece.oy - half_h) * _k + offset;
            for (var n = 0; n < array_length(spans); n += 3)
            {
                var row = spans[n];
                var left = spans[n + 1];
                draw_sprite_part_ext(spr, frame, left, row, spans[n + 2], 1,
                    base_x + left * _k, base_y + row * _k, _k, _k, colour, alpha);
            }
        }
    }
}

/// 흐르는 점선 (자르는 선 미리보기). 어두운 테두리 위에 밝은 선.
function cutting_board_draw_dashes(_x1, _y1, _x2, _y2, _s, _alpha)
{
    var seg_len = point_distance(_x1, _y1, _x2, _y2);
    if (seg_len < 1) return;
    var ux = (_x2 - _x1) / seg_len;
    var uy = (_y2 - _y1) / seg_len;
    var dash = 6 * _s;
    var period = dash + 4 * _s;
    var shift = (current_time * 0.02 * _s) mod period;
    var width = max(1, 2 * _s);
    for (var pass = 0; pass < 2; pass++)
    {
        draw_set_color(pass == 0 ? c_black : c_white);
        draw_set_alpha(_alpha * (pass == 0 ? 0.5 : 0.95));
        var line_width = pass == 0 ? width + 2 * max(1, floor(_s)) : width;
        for (var d = shift - period; d < seg_len; d += period)
        {
            var dash_from = max(0, d);
            var dash_to = min(seg_len, d + dash);
            if (dash_to <= dash_from) continue;
            draw_line_width(_x1 + ux * dash_from, _y1 + uy * dash_from, _x1 + ux * dash_to, _y1 + uy * dash_to, line_width);
        }
    }
}

/// 글자를 너비에 맞춰 줄여 그림자와 함께 씁니다. 쓴 줄의 높이를 돌려줍니다.
function cutting_board_text(_x, _y, _text, _max_width, _s, _colour, _shadow_colour, _alpha)
{
    var scale = ui_fit_scale(_text, _max_width, _s);
    draw_set_alpha(_alpha);
    draw_set_color(_shadow_colour);
    ui_draw_text_smooth(_x + _s, _y + _s, _text, scale, scale, 0);
    draw_set_color(_colour);
    ui_draw_text_smooth(_x, _y, _text, scale, scale, 0);
    return string_height(_text) * scale;
}

/// 플레이어 Draw GUI에서 인벤토리 패널을 그린 뒤 부릅니다 (상자 창과 같은 자리).
function cutting_board_draw(_hero, _hover_enabled)
{
    if (!_hero.inventory_open || !cutting_board_open(_hero)) return;
    var state = cutting_board_state(_hero);
    var layout = cutting_board_layout(_hero);
    var s = layout.scale;
    var palette = _hero.inventory_colors;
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

    // 인벤토리·상자 창과 같은 나무 틀
    var ink = make_color_rgb(20, 15, 12);
    var gold_dark = make_color_rgb(132, 93, 47);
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

    // 나무판: 밝은 나무색, 모서리를 깎은 테두리, 결 무늬 세 줄
    var bx1 = x1 + layout.board_x * s;
    var by1 = y1 + layout.board_y * s;
    var bx2 = bx1 + layout.board_w * s;
    var by2 = by1 + layout.board_h * s;
    var board_edge = make_color_rgb(106, 66, 38);
    var board_fill = make_color_rgb(192, 138, 86);
    var board_grain = make_color_rgb(172, 120, 72);
    var board_light = make_color_rgb(214, 166, 112);
    var holding = is_struct(_hero.inventory_held_stack);
    var can_drop = holding && !is_struct(state.slot) && cutting_board_accepts(_hero.inventory_held_stack.id);
    var hovering = _hover_enabled && open_anim >= 1 && cutting_board_pointer_over(layout);
    draw_set_alpha(alpha * 0.35);
    draw_set_color(c_black);
    draw_rectangle(bx1 + 2 * s, by1 + 3 * s, bx2 + 2 * s, by2 + 3 * s, false);
    draw_set_alpha(alpha);
    draw_set_color(board_edge);
    draw_rectangle(bx1 + 2 * s, by1, bx2 - 2 * s, by2, false);
    draw_rectangle(bx1, by1 + 2 * s, bx2, by2 - 2 * s, false);
    draw_set_color(board_fill);
    draw_rectangle(bx1 + 2 * s, by1 + 2 * s, bx2 - 2 * s, by2 - 2 * s, false);
    draw_set_color(board_light);
    draw_rectangle(bx1 + 4 * s, by1 + 2 * s, bx2 - 4 * s, by1 + 3 * s, false);
    draw_set_color(board_grain);
    for (var g = 1; g <= 3; g++)
    {
        var grain_y = by1 + round(layout.board_h * g / 4) * s;
        draw_rectangle(bx1 + 8 * s, grain_y, bx2 - 8 * s, grain_y + max(1, floor(s)) - 1, false);
    }
    // 올릴 수 있는 것을 들고 도마 위에 있으면 금색 테두리로 알려 줍니다.
    if (can_drop && hovering)
    {
        draw_set_color(palette.gold);
        draw_rectangle(bx1 - s, by1 - s, bx2 + s, by2 + s, true);
        draw_rectangle(bx1 - 2 * s, by1 - 2 * s, bx2 + 2 * s, by2 + 2 * s, true);
    }

    // 재료 조각
    var center = cutting_board_center(layout);
    var item = is_struct(state.slot) ? inventory_get_item(state.slot.id) : undefined;
    if (array_length(state.pieces) > 0)
    {
        var pop = state.pop >= 1 ? 1 : 0.55 + 0.45 * ui_ease_out_back(state.pop, 2.2);
        cutting_board_draw_pieces(state, center[0], center[1] + rise, center[2] * pop, 2 * s, alpha);
    }
    else if (!is_undefined(item))
    {
        // 조각을 만들 수 없는 그림이면 아이콘이라도 보여 줍니다.
        var icon = 32 * layout.pixel * s;
        codex_draw_item(item, [center[0] - icon * 0.5, center[1] + rise - icon * 0.5,
            center[0] + icon * 0.5, center[1] + rise + icon * 0.5], true, true, true, alpha);
    }

    // 방금 자른 선이 잠깐 하얗게 빛납니다.
    if (is_struct(state.flash))
    {
        draw_set_alpha(alpha * clamp(state.flash.t / 0.18, 0, 1));
        draw_set_color(c_white);
        draw_line_width(state.flash.x1, state.flash.y1 + rise, state.flash.x2, state.flash.y2 + rise, max(1, 2 * s));
    }
    // 오른쪽 버튼을 누르고 있는 동안 자를 선을 점선으로 보여 줍니다.
    if (state.stroke)
        cutting_board_draw_dashes(state.stroke_x, state.stroke_y, device_mouse_x_to_gui(0), device_mouse_y_to_gui(0), s, alpha);

    // 자른 횟수 칸: 재료 바로 아래, 나무판 가운데에 큼직하게 (글자 없음). 3칸이 다 차면 결과물로 바뀝니다.
    if (!is_undefined(item) && state.phase != "result")
    {
        var pip = 16 * s;
        var pip_gap = 10 * s;
        var pip_total = BOARD_CUTS_NEEDED * pip + (BOARD_CUTS_NEEDED - 1) * pip_gap;
        var pip_left = (bx1 + bx2) * 0.5 - pip_total * 0.5;
        var pip_top = by1 + layout.pip_y * s - pip * 0.5;
        for (var p = 0; p < BOARD_CUTS_NEEDED; p++)
        {
            var pip_x = pip_left + p * (pip + pip_gap);
            var filled = p < state.cuts;
            draw_set_alpha(alpha);
            draw_set_color(palette.shadow);
            draw_rectangle(pip_x, pip_top, pip_x + pip, pip_top + pip, false);
            draw_set_color(filled ? palette.gold : board_grain);
            draw_rectangle(pip_x + 2 * s, pip_top + 2 * s, pip_x + pip - 2 * s, pip_top + pip - 2 * s, false);
            if (filled)
            {
                draw_set_color(palette.parchment);
                draw_rectangle(pip_x + 3 * s, pip_top + 3 * s, pip_x + pip - 3 * s, pip_top + 4 * s, false);
            }
        }
    }

    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
}

// =============================================================================
// 조리대 (2x1 설치물)
// - 설치한 조리대를 마우스로 고르고(흰 테두리) 가까이서 E를 누르면 인벤토리와 함께 조리대 창이 열립니다.
//   E, 멀어짐, 인벤토리 닫기(Tab)로 닫히고, 올려 둔 것은 가방으로 돌아갑니다 (가득 차면 발밑에 떨어짐).
// - 올리기: 나무 그릇 또는 나무 접시를 먼저 그릇 칸에 올린 뒤 재료 칸(4칸)에 재료를 올립니다.
//   아이템을 들고 흰 천 위를 왼쪽 클릭하거나 가방 칸을 Shift+클릭하면 하나씩 올라갑니다.
// - 꺼내기: 빈손으로 칸을 왼쪽 클릭하면 손에, Shift+클릭하면 가방으로 옮깁니다 (그릇을 빼면 재료도 가방으로 돌아갑니다).
// - 조리: 조리 버튼을 누르면 올려 둔 재료에 맞는 레시피(cooking_table_recipes)의 결과물이 바로 가방에 들어가고,
//   그릇(또는 접시)과 재료는 사라집니다. 가방이 가득 차면 발밑에 떨어집니다.
// - 레시피는 cooking_table_recipes()에 항목만 더하면 늘어납니다 (재료 순서는 상관없고, 고품질 재료가 있으면 고품질 결과물).
// =============================================================================

#macro COOKING_TABLE_REACH 72
#macro COOKING_TABLE_SLOTS 4
#macro COOKING_TABLE_RESULT_SECONDS 0.5   // 완성품이 그릇 자리에 보이는 시간
#macro COOKING_TABLE_BUTTON_W 96
#macro COOKING_TABLE_BUTTON_H 26
#macro COOKING_TABLE_NEED_CONTAINER "그릇 또는 접시를 먼저 올려주세요."
#macro COOKING_TABLE_REJECT "올릴 수 없는 아이템입니다."

/// 조리대에 올릴 수 있는 그릇 아이템.
function cooking_table_containers()
{
    static containers = ["obj_wooden_bowl", "obj_wooden_dish"];
    return containers;
}

/// 조리대 레시피 목록. 레시피를 늘릴 때는 여기에 항목만 더하면 됩니다.
///   ingredients: 필요한 재료 (id는 품질 접미사 없는 기본 아이템 id, quantity개), 순서는 상관없음.
///   result/quantity: 결과 아이템과 개수. containers(선택): 이 레시피에 쓸 수 있는 그릇 (없으면 모든 그릇).
function cooking_table_recipes()
{
    static recipes = [
        // 그릇에 잘린 하트비트를 넣고 조리하면 하트비트 샐러드
        { ingredients: [{ id: "obj_HeartBeet_chopped", quantity: 1 }],
          result: "obj_HeartBeet_salad", quantity: 1 },
        // 그릇에 꿀사과와 그림자베리를 넣고 조리하면 과일 샐러드
        { ingredients: [{ id: "obj_HoneyApple", quantity: 1 }, { id: "obj_ShadowBerry", quantity: 1 }],
          result: "obj_fruit_salad", quantity: 1 }
    ];
    return recipes;
}

/// 고품질 접미사를 뺀 기본 아이템 id.
function cooking_table_base_id(_id)
{
    var suffix = "_quality_high";
    var suffix_length = string_length(suffix);
    if (string_length(_id) > suffix_length && string_copy(_id, string_length(_id) - suffix_length + 1, suffix_length) == suffix)
        return string_copy(_id, 1, string_length(_id) - suffix_length);
    return _id;
}

function cooking_table_is_container(_item_id)
{
    var containers = cooking_table_containers();
    for (var i = 0; i < array_length(containers); i++)
        if (containers[i] == _item_id) return true;
    return false;
}

/// 어떤 레시피의 재료로든 쓰이는 아이템이면 true.
function cooking_table_is_ingredient(_item_id)
{
    var base = cooking_table_base_id(_item_id);
    var recipes = cooking_table_recipes();
    for (var r = 0; r < array_length(recipes); r++)
    {
        var list = recipes[r].ingredients;
        for (var i = 0; i < array_length(list); i++)
            if (list[i].id == base) return true;
    }
    return false;
}

function cooking_table_state(_hero)
{
    if (!variable_instance_exists(_hero, "cook_ui"))
        _hero.cook_ui = {
            open: false, inst: noone, container: undefined, ingredients: array_create(COOKING_TABLE_SLOTS, undefined),
            result: undefined, result_t: 0, message: "", message_time: 0
        };
    return _hero.cook_ui;
}

function cooking_table_open(_hero)
{
    if (!variable_instance_exists(_hero, "cook_ui")) return false;
    return _hero.cook_ui.open && instance_exists(_hero.cook_ui.inst);
}

function cooking_table_say(_state, _text)
{
    _state.message = _text;
    _state.message_time = 1.8;
}

/// 올려 둔 재료와 그릇에 맞는 레시피, 없으면 undefined.
function cooking_table_match(_state)
{
    if (!is_struct(_state.container)) return undefined;
    var have = [];
    for (var i = 0; i < COOKING_TABLE_SLOTS; i++)
        if (is_struct(_state.ingredients[i])) array_push(have, cooking_table_base_id(_state.ingredients[i].id));
    if (array_length(have) == 0) return undefined;
    var recipes = cooking_table_recipes();
    for (var r = 0; r < array_length(recipes); r++)
    {
        var recipe = recipes[r];
        if (variable_struct_exists(recipe, "containers"))
        {
            var container_ok = false;
            for (var c = 0; c < array_length(recipe.containers); c++)
                if (recipe.containers[c] == _state.container.id) container_ok = true;
            if (!container_ok) continue;
        }
        // 필요한 재료를 개수만큼 펼쳐 두고, 올려 둔 재료를 하나씩 지워서 정확히 맞는지 봅니다.
        var need = [];
        for (var i = 0; i < array_length(recipe.ingredients); i++)
            for (var q = 0; q < recipe.ingredients[i].quantity; q++) array_push(need, recipe.ingredients[i].id);
        if (array_length(need) != array_length(have)) continue;
        var matched = true;
        for (var h = 0; h < array_length(have) && matched; h++)
        {
            var found = -1;
            for (var n = 0; n < array_length(need); n++) if (need[n] == have[h]) { found = n; break; }
            if (found < 0) matched = false;
            else array_delete(need, found, 1);
        }
        if (matched) return recipe;
    }
    return undefined;
}

/// 레시피 결과 아이템 id: 고품질 재료가 들어 있고 고품질 결과물이 있으면 고품질.
function cooking_table_result_id(_state, _recipe)
{
    var high = false;
    for (var i = 0; i < COOKING_TABLE_SLOTS; i++)
        if (is_struct(_state.ingredients[i]) && cooking_table_base_id(_state.ingredients[i].id) != _state.ingredients[i].id) high = true;
    var high_id = _recipe.result + "_quality_high";
    if (high && !is_undefined(inventory_get_item(high_id))) return high_id;
    return _recipe.result;
}

/// 슬롯 하나를 가방으로 돌려보냅니다. 가방이 가득 차면 발밑에 떨어뜨립니다.
function cooking_table_return_slot(_hero, _slot)
{
    if (!is_struct(_slot)) return;
    var left = inventory_stack_add(_slot.id, _slot.quantity);
    if (left > 0)
    {
        var feet = item_drop_hero_point(_hero);
        item_drop_create(_slot.id, left, feet.x, feet.y, building_room_key(), _slot);
    }
}

function cooking_table_return_ingredients(_hero)
{
    var state = cooking_table_state(_hero);
    for (var i = 0; i < COOKING_TABLE_SLOTS; i++)
    {
        cooking_table_return_slot(_hero, state.ingredients[i]);
        state.ingredients[i] = undefined;
    }
}

function cooking_table_close(_hero)
{
    var state = cooking_table_state(_hero);
    cooking_table_return_ingredients(_hero);
    cooking_table_return_slot(_hero, state.container);
    cooking_table_return_slot(_hero, state.result);
    state.container = undefined;
    state.result = undefined;
    state.open = false;
    state.inst = noone;
    state.message = "";
    state.message_time = 0;
}

/// 저장 직전(inventory_snapshot): 조리대 위에 있던 것을 가방으로 돌려 저장에서 빠지지 않게 합니다.
function cooking_table_flush()
{
    with (obj_main_chr_girl)
        if (variable_instance_exists(id, "cook_ui") && cook_ui.open) cooking_table_close(id);
}

/// 플레이어 Step에서 부릅니다 (cutting_board_step 바로 뒤): 고른 조리대 근처에서 E로 조리대 창을 열고 닫습니다.
function cooking_table_step(_hero)
{
    var state = cooking_table_state(_hero);
    var pressed = keyboard_check_pressed(ord("E"));
    if (state.open)
    {
        if (pressed || !_hero.inventory_open || !instance_exists(state.inst)
            || point_distance(_hero.x, _hero.y, state.inst.x, state.inst.y) > COOKING_TABLE_REACH)
        {
            cooking_table_close(_hero);
            if (_hero.inventory_open) _hero.inventory_close();
        }
        else
        {
            if (state.message_time > 0) state.message_time -= ui_dt();
            if (is_struct(state.result))
            {
                state.result_t -= ui_dt();
                if (state.result_t <= 0)
                {
                    cooking_table_return_slot(_hero, state.result);   // 가방으로 (가득 차면 발밑에)
                    state.result = undefined;
                    sfx_play(snd_pickup_item, 0.08);
                }
            }
        }
        return;
    }
    if (!pressed || _hero.inventory_open) return;
    if (!room_is_field()) return;
    // 설계도 구역 메뉴(E)와 겹치지 않게, 구역을 가리키거나 설계도를 들고 있을 때는 건드리지 않습니다.
    if (building_ui().selected != noone || !is_undefined(building_held_blueprint(_hero))) return;
    // 마우스로 고른(흰 테두리가 보이는) 조리대에서만 열립니다. 멀리 있는 것은 제외.
    var target = placeable_ui().target;
    if (!instance_exists(target) || target.object_index != obj_cooking_table
        || point_distance(_hero.x, _hero.y, target.x, target.y) > COOKING_TABLE_REACH) return;
    state.container = undefined;
    state.ingredients = array_create(COOKING_TABLE_SLOTS, undefined);
    state.result = undefined;
    state.open = true;
    state.inst = target;
    state.message = "";
    state.message_time = 0;
    _hero.inventory_open = true;
    sfx_play(snd_inventory_open);
}

// ---- 조리대 창 배치 ----------------------------------------------------------------

/// 상자 창과 같은 자리·너비 (인벤토리 위). 가운데 흰 천 위에 그릇(가운데)과 재료 칸 4개, 그 아래 조리 버튼.
function cooking_table_layout(_hero)
{
    var inventory = _hero.inventory_layout();
    var scale = inventory.scale;
    var pad = _hero.inventory_padding;
    var size = _hero.inventory_slot_size;
    var step = _hero.inventory_slot_step;
    var width = pad * 2 + (CHEST_COLUMNS - 1) * step + size;
    var cs = size * 2;                       // 그릇 칸 (가운데, 재료 칸보다 큼)
    var cloth_h = cs + 24;
    var inner = cs * 0.5 + 10 + size * 0.5;  // 가운데에서 안쪽 재료 칸 중심까지
    var outer = inner + size + 6;            // 바깥쪽 재료 칸 중심까지
    var height = pad + cloth_h + 10 + COOKING_TABLE_BUTTON_H + pad;
    var left = inventory.x + (inventory.width - width) * 0.5 * scale;
    var max_rows = INVENTORY_MAX_SLOTS div _hero.inventory_columns;
    var max_height = _hero.inventory_row_top(max_rows - 1, _hero.inventory_grid_top) + size + pad;
    var max_top = display_get_gui_height() - max_height * scale;
    var top = max_top - (height + 24) * scale;
    return {
        x: recipe_book_panel_x(_hero, round(left), scale), y: round(max(4 + 18 * scale, top)), scale: scale, width: width, height: height,
        pad: pad, size: size, step: step, cs: cs,
        // 흰 천은 갈색 틀의 금색 테두리 안쪽 끝까지 덮습니다 (그릇·칸·버튼 자리는 그대로).
        cloth_x: 6, cloth_y: 6, cloth_w: width - 12, cloth_h: height - 12,
        cx: width * 0.5, cy: height * 0.5,   // 그릇·재료 칸은 창의 한가운데
        ing_dx: [-inner, inner, -outer, outer],   // 재료 칸 순서: 안쪽 왼, 안쪽 오른, 바깥 왼, 바깥 오른
        pixel: max(1, floor((cs - 4) / 32)),      // 그릇 그림 1px을 몇 px로 그릴지
        button_x: (width - COOKING_TABLE_BUTTON_W) * 0.5, button_y: pad + cloth_h + 10
    };
}

/// 칸의 화면 영역 [왼, 위, 오른, 아래]. part: "container", "ingredient"(index), "button", "cloth".
function cooking_table_bounds(_layout, _part, _index = 0)
{
    var s = _layout.scale;
    var w = _layout.size;
    var h = _layout.size;
    var left = 0;
    var top = 0;
    switch (_part)
    {
        case "container":
            w = _layout.cs; h = _layout.cs;
            left = _layout.x + (_layout.cx - w * 0.5) * s;
            top = _layout.y + (_layout.cy - h * 0.5) * s;
            break;
        case "ingredient":
            left = _layout.x + (_layout.cx + _layout.ing_dx[_index] - w * 0.5) * s;
            top = _layout.y + (_layout.cy - h * 0.5) * s;
            break;
        case "button":
            w = COOKING_TABLE_BUTTON_W; h = COOKING_TABLE_BUTTON_H;
            left = _layout.x + _layout.button_x * s;
            top = _layout.y + _layout.button_y * s;
            break;
        case "cloth":
            w = _layout.cloth_w; h = _layout.cloth_h;
            left = _layout.x + _layout.cloth_x * s;
            top = _layout.y + _layout.cloth_y * s;
            break;
    }
    return [left, top, left + w * s, top + h * s];
}

function cooking_table_pointer_over(_layout)
{
    return point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
        _layout.x, _layout.y, _layout.x + _layout.width * _layout.scale, _layout.y + _layout.height * _layout.scale);
}

/// 마우스가 가리키는 칸: { part, index }, 없으면 undefined. 흰 천의 빈 곳은 part "cloth".
function cooking_table_hover(_layout)
{
    var pointer_x = device_mouse_x_to_gui(0);
    var pointer_y = device_mouse_y_to_gui(0);
    var parts = ["button", "container"];
    for (var p = 0; p < array_length(parts); p++)
    {
        var b = cooking_table_bounds(_layout, parts[p]);
        if (point_in_rectangle(pointer_x, pointer_y, b[0], b[1], b[2], b[3])) return { part: parts[p], index: 0 };
    }
    for (var i = 0; i < COOKING_TABLE_SLOTS; i++)
    {
        var b2 = cooking_table_bounds(_layout, "ingredient", i);
        if (point_in_rectangle(pointer_x, pointer_y, b2[0], b2[1], b2[2], b2[3])) return { part: "ingredient", index: i };
    }
    var b3 = cooking_table_bounds(_layout, "cloth");
    if (point_in_rectangle(pointer_x, pointer_y, b3[0], b3[1], b3[2], b3[3])) return { part: "cloth", index: 0 };
    return undefined;
}

// ---- 올리기·꺼내기·조리 --------------------------------------------------------------

/// 아이템 하나를 조리대에 올릴 수 있으면 올리고 true. 올릴 수 없으면 짧은 안내 문구를 띄우고 false.
/// _part/_index가 undefined면 알맞은 칸(그릇은 그릇 칸, 재료는 첫 빈 재료 칸)을 알아서 고릅니다.
function cooking_table_accept(_state, _stack, _part, _index)
{
    if (is_struct(_state.result)) return false;   // 완성품이 나와 있는 동안은 올리지 못합니다
    var is_container = cooking_table_is_container(_stack.id);
    if (is_container)
    {
        if (is_struct(_state.container)) return false;
        if (!is_undefined(_part) && _part != "container") { cooking_table_say(_state, COOKING_TABLE_REJECT); return false; }
        _state.container = inventory_copy_stack(_stack, 1);
        _state.message_time = 0;   // 알맞게 올리면 경고는 바로 사라집니다
        return true;
    }
    if (!is_struct(_state.container))
    {
        // 올릴 수 있는 재료인데 그릇이 없으면 그릇 먼저, 어차피 올릴 수 없는 아이템이면 그냥 올릴 수 없다고 알립니다.
        cooking_table_say(_state, cooking_table_is_ingredient(_stack.id) ? COOKING_TABLE_NEED_CONTAINER : COOKING_TABLE_REJECT);
        return false;
    }
    if (!cooking_table_is_ingredient(_stack.id) || (!is_undefined(_part) && _part != "ingredient"))
    {
        cooking_table_say(_state, COOKING_TABLE_REJECT);
        return false;
    }
    var target = _index;
    if (is_undefined(_part))
    {
        target = -1;
        for (var i = 0; i < COOKING_TABLE_SLOTS; i++) if (!is_struct(_state.ingredients[i])) { target = i; break; }
    }
    if (target < 0 || target >= COOKING_TABLE_SLOTS || is_struct(_state.ingredients[target])) return false;
    _state.ingredients[target] = inventory_copy_stack(_stack, 1);
    _state.message_time = 0;   // 알맞게 올리면 경고는 바로 사라집니다
    return true;
}

/// 조리: 레시피에 맞으면 그릇과 재료를 없애고 결과물을 바로 가방에 넣습니다 (가득 차면 발밑에 떨어집니다).
function cooking_table_cook(_hero)
{
    var state = cooking_table_state(_hero);
    if (is_struct(state.result)) return;   // 완성품이 가방으로 들어가는 중
    if (!is_struct(state.container)) { cooking_table_say(state, "그릇 또는 접시를 올려주세요."); return; }
    var recipe = cooking_table_match(state);
    if (is_undefined(recipe)) return;
    var result_id = cooking_table_result_id(state, recipe);
    var item = inventory_get_item(result_id);
    if (is_undefined(item)) return;
    state.container = undefined;
    state.ingredients = array_create(COOKING_TABLE_SLOTS, undefined);
    // 완성품이 그릇 자리에 잠깐 나타난 뒤 가방으로 들어갑니다 (cooking_table_step).
    state.result = inventory_make_slot(result_id, recipe.quantity);
    state.result_t = COOKING_TABLE_RESULT_SECONDS;
    codex_discover(item.object_id, variable_struct_exists(item, "quality_id") ? item.quality_id : "normal");
    sfx_play(snd_pickup_item, 0.08);
}

/// 칸에서 집은 묶음을 손에 들거나 (Shift면) 가방으로 옮깁니다. 옮기지 못하면 undefined 대신 false.
function cooking_table_take(_hero, _state, _slot)
{
    if (keyboard_check(vk_shift))
    {
        if (inventory_stack_add(_slot.id, _slot.quantity) > 0) { cooking_table_say(_state, "가방이 가득 찼습니다."); return false; }
        return true;
    }
    _hero.inventory_held_stack = _slot;
    _hero.inventory_held_source = -1;
    return true;
}

/// 인벤토리가 열려 있을 때 플레이어 Step에서 부릅니다.
/// 마우스가 조리대 창 위에 있으면 true (이때는 아이템 버리기를 막습니다).
function cooking_table_handle_input(_hero, _left_pressed, _right_pressed)
{
    if (!cooking_table_open(_hero)) return false;
    var state = cooking_table_state(_hero);
    var layout = cooking_table_layout(_hero);
    if (!cooking_table_pointer_over(layout)) return false;
    if (!_left_pressed) return true;
    // 가방에서 끌어서 나눠 놓던 중이면 조리대 클릭은 받지 않습니다.
    if (_hero.inventory_drag_mode != "") return true;
    _hero.inventory_last_click_slot = -1;
    _hero.inventory_last_click_time = -1000;
    var hover = cooking_table_hover(layout);
    if (is_undefined(hover)) return true;
    var held = _hero.inventory_held_stack;
    var has_held = is_struct(held);

    if (hover.part == "button")
    {
        cooking_table_cook(_hero);
        return true;
    }
    if (hover.part == "cloth")
    {
        // 흰 천의 빈 곳: 들고 있는 것을 알맞은 칸에 하나 올립니다.
        if (!has_held) return true;
        if (!cooking_table_accept(state, held, undefined, undefined)) return true;
        held.quantity -= 1;
        if (held.quantity <= 0)
        {
            _hero.inventory_held_stack = undefined;
            _hero.inventory_held_source = -1;
        }
        sfx_play(snd_pickup_item, 0.08);
        return true;
    }

    var slot = hover.part == "container" ? state.container : state.ingredients[hover.index];
    if (has_held)
    {
        // 올리기: 들고 있는 것에서 하나만 올립니다.
        if (is_struct(slot)) return true;
        if (!cooking_table_accept(state, held, hover.part, hover.index)) return true;
        held.quantity -= 1;
        if (held.quantity <= 0)
        {
            _hero.inventory_held_stack = undefined;
            _hero.inventory_held_source = -1;
        }
        sfx_play(snd_pickup_item, 0.08);
        return true;
    }

    // 꺼내기: 빈손 클릭은 손에, Shift+클릭은 가방으로.
    if (!is_struct(slot)) return true;
    if (!cooking_table_take(_hero, state, slot)) return true;
    if (hover.part == "container")
    {
        state.container = undefined;
        // 그릇이 없으면 재료를 둘 수 없으니 올려 둔 재료도 가방으로 돌려보냅니다.
        cooking_table_return_ingredients(_hero);
    }
    else state.ingredients[hover.index] = undefined;
    sfx_play(snd_pickup_item, 0.08);
    return true;
}

/// 조리대 창이 열려 있을 때 가방 칸을 Shift+클릭하면 그 칸에서 하나를 조리대에 올립니다.
function cooking_table_store_from_bag(_hero, _slot_index)
{
    if (!cooking_table_open(_hero) || _slot_index < 0 || _slot_index >= array_length(global.inventory_slots)) return false;
    var state = cooking_table_state(_hero);
    var source = global.inventory_slots[_slot_index];
    if (!is_struct(source)) return false;
    if (!cooking_table_accept(state, source, undefined, undefined)) return false;
    source.quantity -= 1;
    if (source.quantity <= 0) global.inventory_slots[_slot_index] = undefined;
    sfx_play(snd_pickup_item, 0.08);
    return true;
}

// ---- 조리대 창 그리기 ----------------------------------------------------------------

/// 칸 하나(인벤토리와 같은 모양)와 그 안의 아이템을 그립니다.
function cooking_table_draw_slot(_hero, _s, _bounds, _slot, _hover, _gold, _alpha)
{
    var s = _s;
    var palette = _hero.inventory_colors;
    var left = _bounds[0];
    var top = _bounds[1];
    var right = _bounds[2];
    var bottom = _bounds[3];
    draw_set_alpha(_alpha);
    draw_set_color(_gold ? palette.gold : (_hover ? palette.bronze : palette.wood_highlight));
    draw_rectangle(left + s, top, right - s, bottom, false);
    draw_rectangle(left, top + s, right, bottom - s, false);
    draw_set_color(palette.shadow);
    draw_rectangle(left + 2 * s, top + 2 * s, right - 2 * s, bottom - 2 * s, false);
    var well = _hover ? palette.selected_well : palette.well;
    draw_set_color(well);
    draw_rectangle(left + 3 * s, top + 4 * s, right - 3 * s, bottom - 3 * s, false);
    draw_set_color(merge_colour(well, palette.parchment, 0.12));
    draw_rectangle(left + 4 * s, top + 4 * s, right - 4 * s, top + 4 * s + max(1, floor(s)) - 1, false);
    if (!is_struct(_slot)) return;
    var item = inventory_get_item(_slot.id);
    if (is_undefined(item) || item.sprite == noone || !sprite_exists(item.sprite)) return;
    var box = (_bounds[2] - _bounds[0]) - 6 * s;
    var source = max(sprite_get_width(item.sprite), sprite_get_height(item.sprite));
    var icon_size = source * max(1, floor((box - 2) / source));
    var cx = (left + right) * 0.5;
    var cy = (top + bottom) * 0.5;
    codex_draw_item(item, [cx - icon_size * 0.5 - 1, cy - icon_size * 0.5 - 1,
        cx + icon_size * 0.5 + 1, cy + icon_size * 0.5 + 1], true, true, true, _alpha);
    if (inventory_item_stackable(item) && _slot.quantity > 1)
    {
        draw_set_font(_hero.inventory_quantity_font);
        draw_set_halign(fa_right);
        draw_set_valign(fa_bottom);
        draw_set_color(palette.shadow);
        ui_draw_text_smooth(right - 2 * s, bottom - s, string(_slot.quantity), s, s, 0);
        draw_set_color(palette.parchment);
        ui_draw_text_smooth(right - 3 * s, bottom - 2 * s, string(_slot.quantity), s, s, 0);
        draw_set_font(_hero.inventory_font);
    }
}

/// 플레이어 Draw GUI에서 인벤토리 패널을 그린 뒤 부릅니다 (상자 창과 같은 자리).
function cooking_table_draw(_hero, _hover_enabled)
{
    if (!_hero.inventory_open || !cooking_table_open(_hero)) return;
    var state = cooking_table_state(_hero);
    var layout = cooking_table_layout(_hero);
    var s = layout.scale;
    var palette = _hero.inventory_colors;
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

    // 인벤토리·상자 창과 같은 나무 틀
    var ink = make_color_rgb(20, 15, 12);
    var gold_dark = make_color_rgb(132, 93, 47);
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
    var title_text = "조리대";
    draw_set_color(palette.shadow);
    ui_draw_text_smooth((x1 + x2) * 0.5 + s, y1 - 3 * s + s, title_text, s, s, 0);
    draw_set_color(palette.parchment);
    ui_draw_text_smooth((x1 + x2) * 0.5, y1 - 3 * s, title_text, s, s, 0);

    var hover = (_hover_enabled && open_anim >= 1) ? cooking_table_hover(layout) : undefined;
    var held = _hero.inventory_held_stack;
    var holding = is_struct(held);
    var recipe = cooking_table_match(state);
    var has_container = is_struct(state.container);

    // 흰 천: 모서리를 깎은 테두리, 위쪽 밝은 줄, 접힌 자국 두 줄
    var cloth = cooking_table_bounds(layout, "cloth");
    cloth[1] += rise; cloth[3] += rise;
    var cloth_edge = make_color_rgb(176, 168, 152);
    var cloth_fill = make_color_rgb(244, 240, 230);
    var cloth_fold = make_color_rgb(228, 222, 208);
    var cloth_light = make_color_rgb(255, 253, 247);
    var cloth_h = cloth[3] - cloth[1];
    draw_set_alpha(alpha * 0.35);
    draw_set_color(c_black);
    draw_rectangle(cloth[0] + 2 * s, cloth[1] + 3 * s, cloth[2] + 2 * s, cloth[3] + 3 * s, false);
    draw_set_alpha(alpha);
    draw_set_color(cloth_edge);
    draw_rectangle(cloth[0] + 2 * s, cloth[1], cloth[2] - 2 * s, cloth[3], false);
    draw_rectangle(cloth[0], cloth[1] + 2 * s, cloth[2], cloth[3] - 2 * s, false);
    draw_set_color(cloth_fill);
    draw_rectangle(cloth[0] + 2 * s, cloth[1] + 2 * s, cloth[2] - 2 * s, cloth[3] - 2 * s, false);
    draw_set_color(cloth_light);
    draw_rectangle(cloth[0] + 4 * s, cloth[1] + 2 * s, cloth[2] - 4 * s, cloth[1] + 3 * s, false);


    // 올릴 수 있는 것을 들고 천 위에 있을 때 금색 테두리
    var over_cloth = !is_undefined(hover);
    var can_drop_any = holding && over_cloth && (cooking_table_is_container(held.id) ? !has_container
        : (has_container && cooking_table_is_ingredient(held.id)));
    if (can_drop_any && hover.part != "button")
    {
        draw_set_color(palette.gold);
        draw_rectangle(cloth[0] - s, cloth[1] - s, cloth[2] + s, cloth[3] + s, true);
        draw_rectangle(cloth[0] - 2 * s, cloth[1] - 2 * s, cloth[2] + 2 * s, cloth[3] + 2 * s, true);
    }

    // 가운데: 그릇 (가방과 같은 프레임). 비어 있으면 옅은 원만.
    var container_b = cooking_table_bounds(layout, "container");
    container_b[1] += rise; container_b[3] += rise;
    var ccx = (container_b[0] + container_b[2]) * 0.5;
    var ccy = (container_b[1] + container_b[3]) * 0.5;
    var container_hover = !is_undefined(hover) && hover.part == "container";
    // 비어 있을 때만 나무 그릇과 나무 접시가 2초 간격으로 번갈아 반투명하게 보입니다. 원 테두리는 늘 보입니다.
    var ghost_id = (floor(current_time / 2000) mod 2 == 0) ? "obj_wooden_bowl" : "obj_wooden_dish";
    var ghost_item = inventory_get_item(ghost_id);
    var ghost_hot = container_hover || (holding && cooking_table_is_container(held.id) && over_cloth);
    if (!has_container && !is_struct(state.result) && !is_undefined(ghost_item) && ghost_item.sprite != noone && sprite_exists(ghost_item.sprite))
    {
        var gspr = ghost_item.sprite;
        var gk = layout.pixel * s;
        draw_sprite_ext(gspr, cooking_table_item_frame(ghost_item),
            ccx + (sprite_get_xoffset(gspr) - sprite_get_width(gspr) * 0.5) * gk,
            ccy + (sprite_get_yoffset(gspr) - sprite_get_height(gspr) * 0.5) * gk,
            gk, gk, 0, c_white, alpha * (ghost_hot ? 0.6 : 0.35));
    }
    if (has_container)
    {
        var container_item = inventory_get_item(state.container.id);
        if (!is_undefined(container_item) && container_item.sprite != noone && sprite_exists(container_item.sprite))
        {
            var spr = container_item.sprite;
            var frame = cooking_table_item_frame(container_item);
            var k = layout.pixel * s;
            // 그림 그림자
            draw_set_alpha(alpha * 0.18);
            draw_set_color(c_black);
            draw_ellipse(ccx - 12 * k, ccy + 6 * k, ccx + 12 * k, ccy + 12 * k, false);
            draw_set_alpha(alpha);
            draw_sprite_ext(spr, frame,
                ccx + (sprite_get_xoffset(spr) - sprite_get_width(spr) * 0.5) * k,
                ccy + (sprite_get_yoffset(spr) - sprite_get_height(spr) * 0.5) * k,
                k, k, 0, c_white, alpha);
        }
    }
    // 원 테두리 (그릇 칸 표시)
    var ring_r = layout.cs * 0.5 * s;
    draw_set_alpha(alpha);
    draw_set_color(ghost_hot ? palette.gold : make_color_rgb(112, 98, 76));
    draw_circle(ccx, ccy, ring_r, true);
    draw_circle(ccx, ccy, ring_r - 1, true);
    if (s >= 2) draw_circle(ccx, ccy, ring_r - 2, true);

    // 조리한 뒤: 완성품이 그릇 자리에 톡 하고 나타납니다 (가방과 같은 프레임).
    if (is_struct(state.result))
    {
        var result_item = inventory_get_item(state.result.id);
        if (!is_undefined(result_item) && result_item.sprite != noone && sprite_exists(result_item.sprite))
        {
            var rspr = result_item.sprite;
            var rframe = cooking_table_item_frame(result_item);
            var pop_t = clamp(1 - state.result_t / COOKING_TABLE_RESULT_SECONDS, 0, 1);
            var rk = layout.pixel * s * (0.55 + 0.45 * ui_ease_out_back(min(1, pop_t / 0.3), 2.2));
            draw_set_alpha(alpha * 0.18);
            draw_set_color(c_black);
            draw_ellipse(ccx - 12 * rk, ccy + 6 * rk, ccx + 12 * rk, ccy + 12 * rk, false);
            draw_set_alpha(alpha);
            draw_sprite_ext(rspr, rframe,
                ccx + (sprite_get_xoffset(rspr) - sprite_get_width(rspr) * 0.5) * rk,
                ccy + (sprite_get_yoffset(rspr) - sprite_get_height(rspr) * 0.5) * rk,
                rk, rk, 0, c_white, alpha);
        }
    }

    // 재료 칸 4개: 천 위에 옅은 네모, 올리면 아이템 그림
    for (var i = 0; i < COOKING_TABLE_SLOTS; i++)
    {
        var b = cooking_table_bounds(layout, "ingredient", i);
        b[1] += rise; b[3] += rise;
        var is_hover = !is_undefined(hover) && hover.part == "ingredient" && hover.index == i;
        var can_drop = is_hover && holding && !is_struct(state.ingredients[i]) && has_container
            && cooking_table_is_ingredient(held.id);
        draw_set_alpha(alpha * (has_container ? 1 : 0.7));
        draw_set_color(make_color_rgb(234, 228, 212));   // 칸 안쪽을 천보다 살짝 어둡게
        draw_rectangle(b[0], b[1], b[2], b[3], false);
        draw_set_alpha(alpha * (has_container ? 1 : 0.7));
        draw_set_color(can_drop ? palette.gold : (is_hover ? palette.bronze : make_color_rgb(112, 98, 76)));
        draw_rectangle(b[0], b[1], b[2], b[3], true);
        draw_rectangle(b[0] + 1, b[1] + 1, b[2] - 1, b[3] - 1, true);
        if (s >= 2) draw_rectangle(b[0] + 2, b[1] + 2, b[2] - 2, b[3] - 2, true);
        var slot = state.ingredients[i];
        if (is_struct(slot))
        {
            var ing_item = inventory_get_item(slot.id);
            if (!is_undefined(ing_item) && ing_item.sprite != noone && sprite_exists(ing_item.sprite))
            {
                var box = (b[2] - b[0]) - 4 * s;
                var source = max(sprite_get_width(ing_item.sprite), sprite_get_height(ing_item.sprite));
                var icon_size = source * max(1, floor((box - 2) / source));
                var icx = (b[0] + b[2]) * 0.5;
                var icy = (b[1] + b[3]) * 0.5;
                // 조리대 위에서도 가방과 같은 프레임
                var ing_spr = ing_item.sprite;
                var ing_frame = cooking_table_item_frame(ing_item);
                var ik = icon_size / source;
                draw_sprite_ext(ing_spr, ing_frame,
                    icx + (sprite_get_xoffset(ing_spr) - sprite_get_width(ing_spr) * 0.5) * ik,
                    icy + (sprite_get_yoffset(ing_spr) - sprite_get_height(ing_spr) * 0.5) * ik,
                    ik, ik, 0, c_white, alpha);
            }
        }
    }

    // 조리 버튼: 레시피에 맞는 재료가 올라가 있으면 금빛
    var button_b = cooking_table_bounds(layout, "button");
    button_b[1] += rise; button_b[3] += rise;
    var ready = !is_undefined(recipe);
    var button_hover = !is_undefined(hover) && hover.part == "button";
    draw_set_alpha(alpha);
    draw_set_color(ink);
    draw_rectangle(button_b[0], button_b[1], button_b[2], button_b[3], false);
    draw_set_color(ready ? (button_hover ? palette.gold : palette.bronze) : palette.wood_highlight);
    draw_rectangle(button_b[0] + s, button_b[1] + s, button_b[2] - s, button_b[3] - s, false);
    draw_set_color(ready ? palette.shadow : palette.well);
    draw_rectangle(button_b[0] + 2 * s, button_b[1] + 2 * s, button_b[2] - 2 * s, button_b[3] - 2 * s, false);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    cutting_board_text((button_b[0] + button_b[2]) * 0.5, (button_b[1] + button_b[3]) * 0.5, "조리",
        (COOKING_TABLE_BUTTON_W - 12) * s, s, ready ? palette.parchment : palette.muted, palette.shadow, alpha);

    // 잠깐 뜨는 경고: 흰 천 한가운데에 어두운 띠를 깔고 띄웁니다.
    if (state.message_time > 0 && state.message != "")
    {
        var msg_alpha = alpha * clamp(state.message_time / 0.3, 0, 1);
        var msg_cx = (cloth[0] + cloth[2]) * 0.5;
        var msg_cy = ccy;
        var msg_w = min(layout.width - 24, 330) * s;
        var msg_h = 26 * s;
        draw_set_alpha(msg_alpha * 0.85);
        draw_set_color(ink);
        draw_rectangle(msg_cx - msg_w * 0.5, msg_cy - msg_h * 0.5, msg_cx + msg_w * 0.5, msg_cy + msg_h * 0.5, false);
        draw_set_color(palette.gold);
        draw_rectangle(msg_cx - msg_w * 0.5, msg_cy - msg_h * 0.5, msg_cx + msg_w * 0.5, msg_cy + msg_h * 0.5, true);
        draw_set_halign(fa_center);
        draw_set_valign(fa_middle);
        cutting_board_text(msg_cx, msg_cy, state.message, msg_w - 12 * s, s,
            make_color_rgb(255, 150, 120), palette.shadow, msg_alpha);
    }

    // 손에 든 것이 없을 때 칸 아이템 설명창 (가방 칸과 같은 툴팁)
    if (!is_undefined(hover) && !holding && (hover.part == "container" || hover.part == "ingredient"))
    {
        var hover_slot = hover.part == "container" ? state.container : state.ingredients[hover.index];
        if (is_struct(hover_slot))
        {
            var hover_item = inventory_get_item(hover_slot.id);
            if (!is_undefined(hover_item))
            {
                var hover_bounds = cooking_table_bounds(layout, hover.part, hover.index);
                inventory_draw_hover_tooltip({
                    item: hover_item, slot: hover_slot, bounds: hover_bounds,
                    scale: s, font: _hero.inventory_font, palette: palette
                });
            }
        }
    }

    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
}

/// 조리대 위의 아이템 그림 프레임: 가방 칸과 같은 프레임 (품질 등으로 정해진 sprite_frame, 없으면 0).
function cooking_table_item_frame(_item)
{
    var frame = variable_struct_exists(_item, "sprite_frame") ? _item.sprite_frame : 0;
    if (variable_struct_exists(_item, "quality_id")) frame = _item.quality_id == "high" ? 1 : 0;
    return clamp(frame, 0, max(0, sprite_get_number(_item.sprite) - 1));
}

// =============================================================================
// 레시피북 (도마·조리대 창에서 R)
// - 도마 또는 조리대 창이 열려 있을 때 왼쪽 단축키 칸에 레시피북(spr_recipe_book_UI, R)이 나타나고,
//   R을 누르면 그 도구로 만들 수 있는 레시피 목록이 창 왼쪽에 열립니다 (창은 그만큼 오른쪽으로 비킵니다).
// - 가로 3칸, 레시피가 늘면 세로로 늘어나고 5줄을 넘으면 도감처럼 스크롤됩니다 (마우스 휠, 스크롤바 드래그).
// - 만들 수 있는 레시피는 칸 테두리가 금빛으로 바뀌고, 재료가 모자라면 아이콘이 반투명해집니다 (나무 작업대와 같은 방식).
// - 만들 수 있는 칸을 클릭하면 필요한 아이템(조리대는 그릇·접시 포함)이 가방에서 창 위로 자동으로 올라갑니다.
// - 도마 레시피는 요리 설정(scr_cooking_entries)에서 첫 단계가 "board"인 것, 조리대 레시피는 cooking_table_recipes()에서 가져옵니다.
// =============================================================================

#macro RECIPE_BOOK_COLUMNS 3
#macro RECIPE_BOOK_VISIBLE_ROWS 5
#macro RECIPE_BOOK_GAP 8
#macro RECIPE_BOOK_SCROLL_W 10
#macro RECIPE_HINT_SECONDS 1   // "레시피를 떠올렸습니다." 문구가 캐릭터 위에 뜨는 시간

function recipe_book_state(_hero)
{
    if (!variable_instance_exists(_hero, "recipe_book_ui")) _hero.recipe_book_ui = { open: false, scroll: 0, dragging: false, age: 0, hints: [] };
    return _hero.recipe_book_ui;
}

/// 지금 열려 있는 창의 종류: "board"(도마), "table"(조리대), 없으면 "".
function recipe_book_kind(_hero)
{
    if (!_hero.inventory_open) return "";
    if (cutting_board_open(_hero)) return "board";
    if (cooking_table_open(_hero)) return "table";
    return "";
}

/// 도마 또는 조리대 창이 열려 있으면 true (이때는 R이 도감이 아니라 레시피북을 엽니다).
function recipe_book_window_open()
{
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero == noone) return false;
    return recipe_book_kind(hero) != "";
}

/// 가방에서 아이템 종류(오브젝트)가 같은 칸을 뒤쪽부터 찾습니다 (품질 상관없음), 없으면 -1.
function recipe_book_bag_index_object(_object)
{
    for (var i = array_length(global.inventory_slots) - 1; i >= 0; i--)
    {
        var slot = global.inventory_slots[i];
        if (!is_struct(slot)) continue;
        var item = inventory_get_item(slot.id);
        if (!is_undefined(item) && variable_struct_exists(item, "object_id") && item.object_id == _object) return i;
    }
    return -1;
}

/// 재료 id의 일반/고품질 중 가방에 있는 쪽을 돌려줍니다 (일반 우선), 없으면 "".
function recipe_book_bag_id(_base)
{
    if (crafting_count(_base) > 0) return _base;
    var high = _base + "_quality_high";
    if (!is_undefined(inventory_get_item(high)) && crafting_count(high) > 0) return high;
    return "";
}

/// 가방 칸에서 하나를 꺼내 한 개짜리 묶음으로 돌려줍니다.
function recipe_book_take_slot(_index)
{
    var slot = global.inventory_slots[_index];
    if (!is_struct(slot)) return undefined;
    var copy = inventory_copy_stack(slot, 1);
    slot.quantity -= 1;
    if (slot.quantity <= 0) global.inventory_slots[_index] = undefined;
    return copy;
}

/// 가방에서 id가 같은 아이템 하나를 꺼내 돌려줍니다 (없으면 undefined).
function recipe_book_take_from_bag(_id)
{
    for (var i = array_length(global.inventory_slots) - 1; i >= 0; i--)
    {
        var slot = global.inventory_slots[i];
        if (is_struct(slot) && slot.id == _id) return recipe_book_take_slot(i);
    }
    return undefined;
}

/// 조리대에서 쓸 그릇: 올려 둔 것, 없으면 가방에 있는 그릇, 그다음 접시 (아무것도 없으면 나무 그릇).
function recipe_book_container_id(_hero)
{
    var table = cooking_table_state(_hero);
    if (is_struct(table.container)) return table.container.id;
    var containers = cooking_table_containers();
    for (var c = 0; c < array_length(containers); c++)
        if (crafting_count(containers[c]) > 0) return containers[c];
    return containers[0];
}

/// 레시피북에 보일 레시피 목록. 각 항목: { kind, result, quantity, materials:[{id, quantity}] (툴팁용), ... }.
/// _all가 true면 아직 도감에 등록하지 못한 재료의 레시피까지 모두 돌려줍니다 (새로 떠올릴 레시피를 찾을 때).
function recipe_book_recipes(_kind, _hero = noone, _all = false)
{
    var list = [];
    if (_kind == "board")
    {
        cooking_initialize();
        for (var i = 0; i < array_length(global.cooking_recipes); i++)
        {
            var recipe = global.cooking_recipes[i];
            if (!is_array(recipe.steps) || array_length(recipe.steps) == 0 || recipe.steps[0].station != "board") continue;
            var ingredient_id = cooking_recipe_ingredient_item_id(recipe);
            var result_id = object_get_name(recipe.id);
            if (ingredient_id == "" || is_undefined(inventory_get_item(ingredient_id)) || is_undefined(inventory_get_item(result_id))) continue;
            var board_recipe = { kind: "board", result: result_id, quantity: 1, source: recipe.ingredient,
                materials: [{ id: ingredient_id, quantity: 1 }] };
            if (_all || recipe_book_unlocked(board_recipe)) array_push(list, board_recipe);
        }
    }
    else if (_kind == "table")
    {
        var container_id = _hero == noone ? cooking_table_containers()[0] : recipe_book_container_id(_hero);
        var recipes = cooking_table_recipes();
        for (var i = 0; i < array_length(recipes); i++)
        {
            var r = recipes[i];
            if (is_undefined(inventory_get_item(r.result))) continue;
            // 툴팁에는 그릇(또는 접시)도 재료로 함께 보입니다.
            var materials = [{ id: container_id, quantity: 1 }];
            for (var m = 0; m < array_length(r.ingredients); m++) array_push(materials, { id: r.ingredients[m].id, quantity: r.ingredients[m].quantity });
            var table_recipe = { kind: "table", result: r.result, quantity: r.quantity, ingredients: r.ingredients, materials: materials };
            if (_all || recipe_book_unlocked(table_recipe)) array_push(list, table_recipe);
        }
    }
    return list;
}

/// 레시피를 알고 있는지: 재료를 모두 도감에 등록했으면 true (그릇·접시는 도감에 없으므로 따지지 않습니다).
function recipe_book_unlocked(_recipe)
{
    if (_recipe.kind == "board") return codex_was_found(_recipe.source);
    for (var i = 0; i < array_length(_recipe.ingredients); i++)
        if (!codex_was_found(_recipe.ingredients[i].id)) return false;
    return true;
}

/// 새로 알게 된 레시피를 찾아 "떠올렸습니다." 문구를 띄웁니다 (0.17초마다 확인).
/// 게임을 시작한 지 1초 뒤의 첫 확인에서는 이미 아는 레시피를 조용히 기록만 합니다 (불러오기 직후 문구가 쏟아지지 않게).
function recipe_book_unlock_check(_hero)
{
    var state = recipe_book_state(_hero);
    state.age += 1;
    if (state.age < 60 || state.age mod 10 != 0) return;
    var discovered = variable_global_exists("codex_discovered") ? array_length(global.codex_discovered) : 0;
    var silent = !variable_global_exists("recipe_known") || !is_struct(global.recipe_known)
        || !variable_global_exists("recipe_known_count") || discovered < global.recipe_known_count;
    if (silent) global.recipe_known = {};
    global.recipe_known_count = discovered;
    var kinds = ["board", "table"];
    for (var k = 0; k < array_length(kinds); k++)
    {
        var recipes = recipe_book_recipes(kinds[k], _hero, true);
        for (var i = 0; i < array_length(recipes); i++)
        {
            var key = recipes[i].kind + ":" + recipes[i].result;
            if (variable_struct_exists(global.recipe_known, key) || !recipe_book_unlocked(recipes[i])) continue;
            global.recipe_known[$ key] = true;
            if (silent) continue;
            var item = inventory_get_item(recipes[i].result);
            var dish = is_undefined(item) ? recipes[i].result : item.name;
            array_push(state.hints, { text: dish + "의 레시피를 떠올렸습니다.", t: RECIPE_HINT_SECONDS });
        }
    }
}

/// 캐릭터 머리 위에 "레시피를 떠올렸습니다." 문구를 띄웁니다 (주인공 Draw GUI 맨 끝에서 부릅니다). 여러 개면 차례로.
function recipe_hint_draw(_hero)
{
    var state = recipe_book_state(_hero);
    if (array_length(state.hints) == 0) return;
    if (!room_is_field() || view_camera[0] == -1 || player_is_dead() || _hero.inventory_open) return;
    var hint = state.hints[0];
    hint.t -= ui_dt();
    if (hint.t <= 0) { array_delete(state.hints, 0, 1); return; }
    var sprite = _hero.sprite_index;
    var head_y = _hero.y + (sprite_get_bbox_top(sprite) - sprite_get_yoffset(sprite)) * _hero.image_yscale;
    var scale = max(1, _hero.inventory_layout().scale);
    // "배고파.." 문구가 떠 있으면 그 위에 띄웁니다.
    player_stats_initialize();
    var lift = global.player_stats.hunger <= global.player_stats.hunger_max * HUNGER_WARNING_RATIO ? 14 : 0;
    var p = building_room_to_gui(_hero.x, head_y - 6 - lift);
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    var old_alpha = draw_get_alpha();
    var old_colour = draw_get_color();
    draw_set_font(_hero.inventory_font);
    draw_set_halign(fa_center);
    draw_set_valign(fa_bottom);
    draw_set_alpha(clamp(hint.t / 0.2, 0, 1));
    draw_set_color(make_color_rgb(20, 15, 12));
    ui_draw_text_smooth(p.x + scale, p.y + scale, hint.text, scale, scale, 0);
    ui_draw_text_smooth(p.x - scale, p.y, hint.text, scale, scale, 0);
    ui_draw_text_smooth(p.x + scale, p.y, hint.text, scale, scale, 0);
    ui_draw_text_smooth(p.x, p.y - scale, hint.text, scale, scale, 0);
    draw_set_color(make_color_rgb(190, 235, 170));
    ui_draw_text_smooth(p.x, p.y, hint.text, scale, scale, 0);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
    draw_set_alpha(old_alpha);
    draw_set_color(old_colour);
}

/// 이미 창 위에 올려 둔 것과 가방에 있는 것을 합쳐 지금 만들 수 있는 레시피인지.
function recipe_book_ready(_hero, _recipe)
{
    if (_recipe.kind == "board")
    {
        var state = cutting_board_state(_hero);
        if (state.phase == "settle" || state.phase == "result") return false;
        if (recipe_book_bag_index_object(_recipe.source) >= 0) return true;
        if (!is_struct(state.slot)) return false;
        var placed = inventory_get_item(state.slot.id);
        return !is_undefined(placed) && variable_struct_exists(placed, "object_id") && placed.object_id == _recipe.source;
    }
    var table = cooking_table_state(_hero);
    if (is_struct(table.result)) return false;
    var total = 0;
    for (var m = 0; m < array_length(_recipe.ingredients); m++) total += _recipe.ingredients[m].quantity;
    if (total > COOKING_TABLE_SLOTS) return false;
    var has_container = is_struct(table.container);
    var containers = cooking_table_containers();
    for (var c = 0; c < array_length(containers); c++)
        if (crafting_count(containers[c]) > 0) has_container = true;
    if (!has_container) return false;
    for (var m = 0; m < array_length(_recipe.ingredients); m++)
    {
        var base = _recipe.ingredients[m].id;
        var have = crafting_count(base) + crafting_count(base + "_quality_high");
        for (var k = 0; k < COOKING_TABLE_SLOTS; k++)
            if (is_struct(table.ingredients[k]) && cooking_table_base_id(table.ingredients[k].id) == base) have += 1;
        if (have < _recipe.ingredients[m].quantity) return false;
    }
    return true;
}

/// 레시피를 클릭했을 때: 올려 둔 재료는 가방으로 돌려보내고, 이 레시피에 필요한 아이템을 가방에서 올립니다.
function recipe_book_apply(_hero, _recipe)
{
    if (!recipe_book_ready(_hero, _recipe)) return false;
    if (_recipe.kind == "board")
    {
        var state = cutting_board_state(_hero);
        cutting_board_return_item(_hero);
        var index = recipe_book_bag_index_object(_recipe.source);
        if (index < 0) return false;
        var stack = recipe_book_take_slot(index);
        if (!is_struct(stack)) return false;
        cutting_board_set_slot(state, stack);
        state.message_time = 0;
        sfx_play(snd_pickup_item, 0.08);
        return true;
    }
    var table = cooking_table_state(_hero);
    cooking_table_return_ingredients(_hero);
    if (!is_struct(table.container))
    {
        var containers = cooking_table_containers();
        for (var c = 0; c < array_length(containers) && !is_struct(table.container); c++)
        {
            if (crafting_count(containers[c]) <= 0) continue;
            table.container = recipe_book_take_from_bag(containers[c]);
        }
    }
    if (!is_struct(table.container)) return false;
    var target = 0;
    for (var m = 0; m < array_length(_recipe.ingredients); m++)
    {
        for (var q = 0; q < _recipe.ingredients[m].quantity; q++)
        {
            var bag_item = recipe_book_bag_id(_recipe.ingredients[m].id);
            if (bag_item == "" || target >= COOKING_TABLE_SLOTS) continue;
            var piece = recipe_book_take_from_bag(bag_item);
            if (!is_struct(piece)) continue;
            table.ingredients[target] = piece;
            target++;
        }
    }
    table.message_time = 0;
    sfx_play(snd_pickup_item, 0.08);
    return true;
}

/// 플레이어 Step에서 부릅니다: R로 레시피북을 열고 닫고, 도마·조리대 창이 닫히면 같이 닫습니다.
function recipe_book_step(_hero)
{
    recipe_book_unlock_check(_hero);
    var state = recipe_book_state(_hero);
    if (recipe_book_kind(_hero) == "") { state.open = false; state.dragging = false; state.scroll = 0; return; }
    if (keyboard_check_pressed(ord("R"))) { state.open = !state.open; state.dragging = false; }
}

// ---- 배치 · 입력 -------------------------------------------------------------------

/// 레시피북 창의 너비 (배치 단위). 5줄을 넘으면 스크롤바 자리가 더해집니다.
function recipe_book_width(_hero, _count)
{
    var scrollable = ceil(_count / RECIPE_BOOK_COLUMNS) > RECIPE_BOOK_VISIBLE_ROWS;
    return _hero.inventory_padding * 2 + (RECIPE_BOOK_COLUMNS - 1) * _hero.inventory_slot_step + _hero.inventory_slot_size
        + (scrollable ? RECIPE_BOOK_SCROLL_W : 0);
}

/// 레시피북 창의 왼쪽 화면 좌표: 레시피북의 3번째 칸이 핫바 1번째 칸과 가로 위치가 같아지게 합니다.
function recipe_book_x(_hero, _scale)
{
    return max(4, round(_hero.inventory_layout().x - (RECIPE_BOOK_COLUMNS - 1) * _hero.inventory_slot_step * _scale));
}

/// 도마·조리대 창의 왼쪽 화면 좌표. 레시피북이 열려 있으면 레시피북 바로 오른쪽으로 비키고, 닫혀 있으면 원래 자리(_left)입니다.
function recipe_book_panel_x(_hero, _left, _scale)
{
    var state = recipe_book_state(_hero);
    var kind = recipe_book_kind(_hero);
    if (!state.open || kind == "") return _left;
    var width = recipe_book_width(_hero, array_length(recipe_book_recipes(kind, _hero)));
    return recipe_book_x(_hero, _scale) + round((width + RECIPE_BOOK_GAP) * _scale);
}

/// 도마·조리대 창의 왼쪽 옆에 붙는 레시피북의 화면 위치와 크기.
function recipe_book_layout(_hero, _count, _kind)
{
    var panel = _kind == "board" ? cutting_board_layout(_hero) : cooking_table_layout(_hero);
    var scale = panel.scale;
    var pad = _hero.inventory_padding;
    var size = _hero.inventory_slot_size;
    var step = _hero.inventory_slot_step;
    var rows_total = max(1, ceil(_count / RECIPE_BOOK_COLUMNS));
    var visible_rows = min(rows_total, RECIPE_BOOK_VISIBLE_ROWS);
    var scrollable = rows_total > RECIPE_BOOK_VISIBLE_ROWS;
    var width = recipe_book_width(_hero, _count);
    var height = pad * 2 + (visible_rows - 1) * step + size;
    var left = recipe_book_x(_hero, scale);
    var top = panel.y + (panel.height - height) * 0.5 * scale;
    return {
        count: _count, x: round(max(4, left)), y: round(max(4, top)), scale: scale,
        width: width, height: height, columns: RECIPE_BOOK_COLUMNS, rows_total: rows_total, visible_rows: visible_rows,
        max_scroll: max(0, rows_total - visible_rows), scrollable: scrollable,
        pad: pad, size: size, step: step
    };
}

function recipe_book_slot_bounds(_layout, _index, _scroll)
{
    var column = _index mod _layout.columns;
    var row = (_index div _layout.columns) - _scroll;
    var left = _layout.x + (_layout.pad + column * _layout.step) * _layout.scale;
    var top = _layout.y + (_layout.pad + row * _layout.step) * _layout.scale;
    return [left, top, left + _layout.size * _layout.scale, top + _layout.size * _layout.scale];
}

/// 스크롤바 길 [왼, 위, 오른, 아래] (스크롤이 없는 크기면 빈 영역).
function recipe_book_track_bounds(_layout)
{
    var s = _layout.scale;
    var x2 = _layout.x + (_layout.width - 6) * s;
    return [x2 - 4 * s, _layout.y + _layout.pad * s, x2, _layout.y + (_layout.height - _layout.pad) * s];
}

function recipe_book_pointer_over(_layout)
{
    return point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
        _layout.x, _layout.y, _layout.x + _layout.width * _layout.scale, _layout.y + _layout.height * _layout.scale);
}

function recipe_book_hover_index(_layout, _scroll)
{
    var pointer_x = device_mouse_x_to_gui(0);
    var pointer_y = device_mouse_y_to_gui(0);
    var first = _scroll * _layout.columns;
    var last = min(_layout.count, (_scroll + _layout.visible_rows) * _layout.columns);
    for (var i = first; i < last; i++)
    {
        var b = recipe_book_slot_bounds(_layout, i, _scroll);
        if (point_in_rectangle(pointer_x, pointer_y, b[0], b[1], b[2], b[3])) return i;
    }
    return -1;
}

/// 플레이어 Step에서 마우스 휠을 읽기 전에 부릅니다: 레시피북 위에서 굴리면 스크롤하고 true (핫바가 바뀌지 않게).
function recipe_book_wheel(_hero)
{
    var state = recipe_book_state(_hero);
    var kind = recipe_book_kind(_hero);
    if (!state.open || kind == "") return false;
    var layout = recipe_book_layout(_hero, array_length(recipe_book_recipes(kind, _hero)), kind);
    if (!recipe_book_pointer_over(layout)) return false;
    var wheel = mouse_wheel_down() - mouse_wheel_up();
    if (wheel != 0) state.scroll = clamp(state.scroll + wheel, 0, layout.max_scroll);
    return wheel != 0;
}

/// 인벤토리가 열려 있을 때 플레이어 Step에서 부릅니다. 마우스가 레시피북 위에 있으면 true (아이템 버리기를 막습니다).
function recipe_book_handle_input(_hero, _left_pressed)
{
    var state = recipe_book_state(_hero);
    var kind = recipe_book_kind(_hero);
    if (!state.open || kind == "") return false;
    var recipes = recipe_book_recipes(kind, _hero);
    var layout = recipe_book_layout(_hero, array_length(recipes), kind);
    state.scroll = clamp(state.scroll, 0, layout.max_scroll);

    // 스크롤바 드래그 (도감처럼)
    if (layout.scrollable)
    {
        var track = recipe_book_track_bounds(layout);
        var pointer_y = device_mouse_y_to_gui(0);
        if (_left_pressed && point_in_rectangle(device_mouse_x_to_gui(0), pointer_y, track[0] - 3 * layout.scale, track[1], track[2] + 3 * layout.scale, track[3]))
            state.dragging = true;
        if (state.dragging)
        {
            if (!mouse_check_button(mb_left)) state.dragging = false;
            else
            {
                var ratio = clamp((pointer_y - track[1]) / max(1, track[3] - track[1]), 0, 1);
                state.scroll = clamp(round(ratio * layout.max_scroll), 0, layout.max_scroll);
                return true;
            }
        }
    }

    if (!recipe_book_pointer_over(layout)) return false;
    if (!_left_pressed) return true;
    var index = recipe_book_hover_index(layout, state.scroll);
    if (index >= 0) recipe_book_apply(_hero, recipes[index]);
    return true;
}

// ---- 그리기 ------------------------------------------------------------------------

/// 플레이어 Draw GUI에서 조리대·도마 창을 그린 뒤 부릅니다.
function recipe_book_draw(_hero, _hover_enabled)
{
    var state = recipe_book_state(_hero);
    var kind = recipe_book_kind(_hero);
    if (!state.open || kind == "") return;
    var recipes = recipe_book_recipes(kind, _hero);
    var layout = recipe_book_layout(_hero, array_length(recipes), kind);
    state.scroll = clamp(state.scroll, 0, layout.max_scroll);
    var s = layout.scale;
    var palette = _hero.inventory_colors;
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

    // 인벤토리와 같은 나무 틀
    var ink = make_color_rgb(20, 15, 12);
    var gold_dark = make_color_rgb(132, 93, 47);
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
    ui_draw_text_smooth((x1 + x2) * 0.5 + s, y1 - 3 * s + s, "레시피북", s, s, 0);
    draw_set_color(palette.parchment);
    ui_draw_text_smooth((x1 + x2) * 0.5, y1 - 3 * s, "레시피북", s, s, 0);

    var hovered = (_hover_enabled && open_anim >= 1) ? recipe_book_hover_index(layout, state.scroll) : -1;
    var first = state.scroll * layout.columns;
    var last = min(layout.count, (state.scroll + layout.visible_rows) * layout.columns);
    for (var i = first; i < last; i++)
    {
        var recipe = recipes[i];
        var bounds = recipe_book_slot_bounds(layout, i, state.scroll);
        var left = bounds[0];
        var top = bounds[1] + rise;
        var right = bounds[2];
        var bottom = bounds[3] + rise;
        var ready = recipe_book_ready(_hero, recipe);
        var is_hover = i == hovered;
        // 만들 수 있는 칸은 테두리가 금빛을 띱니다 (나무 작업대와 같은 방식).
        var border = is_hover ? palette.bronze : palette.wood_highlight;
        if (ready && !is_hover) border = merge_colour(palette.wood_highlight, palette.gold, 0.45);
        if (ready && is_hover) border = palette.gold;
        draw_set_alpha(alpha);
        draw_set_color(border);
        draw_rectangle(left + s, top, right - s, bottom, false);
        draw_rectangle(left, top + s, right, bottom - s, false);
        draw_set_color(palette.shadow);
        draw_rectangle(left + 2 * s, top + 2 * s, right - 2 * s, bottom - 2 * s, false);
        var well = is_hover ? palette.selected_well : palette.well;
        draw_set_color(well);
        draw_rectangle(left + 3 * s, top + 4 * s, right - 3 * s, bottom - 3 * s, false);
        draw_set_color(merge_colour(well, palette.parchment, 0.12));
        draw_rectangle(left + 4 * s, top + 4 * s, right - 4 * s, top + 4 * s + max(1, floor(s)) - 1, false);

        var item = inventory_get_item(recipe.result);
        if (!is_undefined(item) && item.sprite != noone && sprite_exists(item.sprite))
        {
            var box = (layout.size - 6) * s;
            var source = max(sprite_get_width(item.sprite), sprite_get_height(item.sprite));
            var icon_size = source * max(1, floor((box - 2) / source));
            var cx = (left + right) * 0.5;
            var cy = (top + bottom) * 0.5 - (is_hover ? s : 0);
            // 재료가 모자라면 아이콘을 반투명하게 그립니다.
            codex_draw_item(item, [cx - icon_size * 0.5 - 1, cy - icon_size * 0.5 - 1,
                cx + icon_size * 0.5 + 1, cy + icon_size * 0.5 + 1], true, true, true, alpha * (ready ? 1 : 0.4));
        }
    }

    // 스크롤바 (5줄이 넘을 때)
    if (layout.scrollable)
    {
        var track = recipe_book_track_bounds(layout);
        var track_h = track[3] - track[1];
        var thumb_h = max(8 * s, track_h * layout.visible_rows / layout.rows_total);
        var thumb_y = track[1] + rise + (track_h - thumb_h) * (layout.max_scroll > 0 ? state.scroll / layout.max_scroll : 0);
        draw_set_alpha(alpha);
        draw_set_color(palette.shadow);
        draw_rectangle(track[0], track[1] + rise, track[2], track[3] + rise, false);
        draw_set_color(state.dragging ? palette.gold : palette.bronze);
        draw_rectangle(track[0], thumb_y, track[2], thumb_y + thumb_h, false);
    }

    if (hovered >= 0) crafting_draw_tooltip(_hero, recipes[hovered], recipe_book_slot_bounds(layout, hovered, state.scroll), s);

    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
}
