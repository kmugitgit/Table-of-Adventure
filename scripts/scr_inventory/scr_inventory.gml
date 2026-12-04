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
        case "structure": return "설치물";
        case "blueprint": return "설계도";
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
    var icon_box = 26;
    var kind_text = inventory_kind_label(item);
    var head_w = icon_box + 8 + max(string_width(item.name), string_width(kind_text));
    var effect_lines = [];
    for (var i = 0; i < effect_count; i++)
    {
        var level = i < array_length(levels) && is_numeric(levels[i]) ? levels[i] : 1;
        array_push(effect_lines, codex_effect_name(effects[i]) + "  Lv." + string(level));
    }
    var extra_line = "";
    var slot = variable_struct_exists(_data, "slot") ? _data.slot : undefined;
    if (is_struct(slot) && item.kind == "tool" && variable_struct_exists(item, "tool_kind") && item.tool_kind == "can")
        extra_line = "물 " + string(inventory_water_amount(slot)) + " / " + string(inventory_water_capacity(slot));
    else if (is_struct(slot) && variable_struct_exists(slot, "quantity") && slot.quantity > 1)
        extra_line = "보유 " + string(slot.quantity) + "개";
    // The tooltip shows name, kind, effects and counts only; long descriptions stay in the item book.
    var description = "";

    var body_w = head_w;
    for (var i = 0; i < array_length(effect_lines); i++) body_w = max(body_w, string_width(effect_lines[i]) + 12);
    if (extra_line != "") body_w = max(body_w, string_width(extra_line));
    var wrap_w = clamp(body_w, 140, 190);
    if (description != "") body_w = max(body_w, min(string_width(description), wrap_w));
    body_w = clamp(body_w, 112, 200);
    var desc_h = description != "" ? string_height_ext(description, line_h, body_w) : 0;
    var pad = 9;
    var src_w = body_w + pad * 2;
    var src_h = pad + icon_box + 6;
    var has_body = description != "" || array_length(effect_lines) > 0 || extra_line != "";
    if (has_body) src_h += 6;
    if (description != "") src_h += desc_h + 4;
    src_h += array_length(effect_lines) * line_h;
    if (extra_line != "") src_h += line_h;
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
    ui_draw_text_smooth(text_left, icon_top + px(14, scale), kind_text, scale, scale, 0);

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
    for (var i = 0; i < array_length(effect_lines); i++)
    {
        // 효과 앞에 작은 금색 마름모를 찍습니다.
        var mark_x = icon_left + px(3, scale);
        var mark_y = cursor_y + px(7, scale);
        draw_set_color(palette.gold);
        draw_rectangle(mark_x - scale, mark_y - scale, mark_x + scale, mark_y + scale, false);
        draw_set_color(palette.parchment);
        ui_draw_text_smooth(icon_left + px(12, scale), cursor_y, effect_lines[i], scale, scale, 0);
        cursor_y += px(line_h, scale);
    }
    if (extra_line != "")
    {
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
    return !is_undefined(_item) && _item.kind != "tool" && _item.kind != "bag";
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
    if((room!=rm_main&&room!=rm_survival)||!_player.inventory_open||!is_struct(_player.inventory_held_stack))return false;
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
    if(!item_drop_create(held.id,discard_quantity,landing_x,landing_y,room_get_name(room),held))return false;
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

function inventory_hold_left(_player, _slot_index)
{
    if (!is_struct(_player.inventory_held_stack)
        || _slot_index < 0 || _slot_index >= array_length(global.inventory_slots)) return false;
    var held = _player.inventory_held_stack;
    var target = global.inventory_slots[_slot_index];
    if (!is_struct(target))
    {
        global.inventory_slots[_slot_index] = held;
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
    global.inventory_slots[_slot_index] = held;
    _player.inventory_held_stack = target;
    _player.inventory_held_source = _slot_index;
    return true;
}

function inventory_hold_right(_player, _slot_index)
{
    if (!is_struct(_player.inventory_held_stack)
        || _slot_index < 0 || _slot_index >= array_length(global.inventory_slots)) return false;
    var held = _player.inventory_held_stack;
    var item = inventory_get_item(held.id);
    if (is_undefined(item)) return false;
    var target = global.inventory_slots[_slot_index];
    if (!inventory_item_stackable(item))
    {
        if (is_undefined(target)) return inventory_hold_left(_player, _slot_index);
        return false;
    }
    if (is_undefined(target))
    {
        global.inventory_slots[_slot_index] = inventory_make_slot(held.id, 1);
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
        var target = global.inventory_slots[slot_index];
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
        var target = global.inventory_slots[slot_index];
        if (is_undefined(target)) global.inventory_slots[slot_index] = inventory_make_slot(held.id, each);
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
    var slot = global.inventory_slots[_slot_index];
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
            global.inventory_slots[snapshot.index] = inventory_copy_stack(snapshot, snapshot.quantity);
        else global.inventory_slots[snapshot.index] = undefined;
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
    else held.quantity = left;
}

function inventory_snapshot()
{
    var result = array_create(array_length(global.inventory_slots), undefined);
    for (var i = 0; i < array_length(result); i++)
    {
        var slot = global.inventory_slots[i];
        if (is_struct(slot))
        {
            result[i] = { id: slot.id, quantity: slot.quantity };
            var item = inventory_get_item(slot.id);
            if (item.kind == "tool" && item.tool_kind == "can") result[i].water = inventory_water_amount(slot);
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
        if (inventory_item_stackable(item))
        {
            inventory_stack_add(item_id, floor(quantity));
        }
        else
        {
            restore_slot = inventory_empty_slot();
            if (restore_slot != -1) global.inventory_slots[restore_slot] = inventory_make_slot(item_id, 1);
        }
        if (item.kind == "tool" && item.tool_kind == "can" && restore_slot != -1)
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


function inventory_water_capacity(_slot)
{
    var item = inventory_get_item(_slot.id);
    var tier = !is_undefined(item) && item.kind == "tool" && item.tool_kind == "can"
        ? clamp(item.tier, 0, 4) : 0;
    var capacities = [6, 12, 18, 24, 36];
    return capacities[tier];
}

function inventory_water_amount(_slot)
{
    var water = variable_struct_get(_slot, "water");
    var capacity = inventory_water_capacity(_slot);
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
