/// Collision against the water family of ts_all.
function terrain_water_rectangle(_map, _left, _top, _right, _bottom)
{
    if (_map == -1 || tilemap_get_tileset(_map) != ts_all) return false;
    var tile_width = tilemap_get_tile_width(_map);
    var tile_height = tilemap_get_tile_height(_map);
    var map_x = tilemap_get_x(_map);
    var map_y = tilemap_get_y(_map);
    var first_x = max(0, floor((_left - map_x) / tile_width));
    var first_y = max(0, floor((_top - map_y) / tile_height));
    var last_x = min(tilemap_get_width(_map) - 1, floor((_right - map_x) / tile_width));
    var last_y = min(tilemap_get_height(_map) - 1, floor((_bottom - map_y) / tile_height));
    for (var row = first_y; row <= last_y; row++)
    {
        for (var col = first_x; col <= last_x; col++)
        {
            var index = tile_get_index(tilemap_get(_map, col, row));
            // The 47 water autotiles occupy this range in ts_all.
            if (index >= 145 && index <= 191) return true;
        }
    }
    return false;
}

function terrain_keep_on_land(_player)
{
    var map = _player.terrain_tilemap;
    var foot_offset = (sprite_get_bbox_bottom(_player.sprite_index)
        - sprite_get_yoffset(_player.sprite_index)) * _player.image_yscale;
    var feet_y = _player.y + foot_offset;
    var half_width = 6 * abs(_player.image_xscale);
    var foot_height = 4 * abs(_player.image_yscale);
    if (!terrain_water_rectangle(map, _player.x - half_width, feet_y - foot_height,
        _player.x + half_width, feet_y)) return;

    // Older saves may contain a position inside the pond. Find the nearest dry footing.
    var tile_width = tilemap_get_tile_width(map);
    var tile_height = tilemap_get_tile_height(map);
    var map_x = tilemap_get_x(map);
    var map_y = tilemap_get_y(map);
    var best_distance = 1000000000000000000;
    var best_x = _player.x;
    var best_y = _player.y;
    var origin_x = sprite_get_xoffset(_player.sprite_index);
    var origin_y = sprite_get_yoffset(_player.sprite_index);
    var left_margin = (origin_x - sprite_get_bbox_left(_player.sprite_index)) * _player.image_xscale;
    var right_margin = (sprite_get_bbox_right(_player.sprite_index) + 1 - origin_x) * _player.image_xscale;
    var top_margin = (origin_y - sprite_get_bbox_top(_player.sprite_index)) * _player.image_yscale;
    var bottom_margin = (sprite_get_bbox_bottom(_player.sprite_index) + 1 - origin_y) * _player.image_yscale;
    for (var row = 0; row < tilemap_get_height(map); row++)
    {
        for (var col = 0; col < tilemap_get_width(map); col++)
        {
            var candidate_x = map_x + (col + 0.5) * tile_width;
            var candidate_feet_y = map_y + (row + 0.5) * tile_height;
            var candidate_y = candidate_feet_y - foot_offset;
            var distance_squared = sqr(candidate_x - _player.x) + sqr(candidate_feet_y - feet_y);
            if (distance_squared >= best_distance || candidate_x < left_margin
                || candidate_x > room_width - right_margin || candidate_y < top_margin
                || candidate_y > room_height - bottom_margin) continue;
            if (terrain_water_rectangle(map, candidate_x - half_width, candidate_feet_y - foot_height,
                candidate_x + half_width, candidate_feet_y)) continue;
            if (collision_rectangle(candidate_x - half_width, candidate_feet_y - foot_height,
                candidate_x + half_width, candidate_feet_y, obj_windmill, false, true) != noone) continue;
            if(cooking_building_blocks(candidate_x-half_width,candidate_feet_y-foot_height,candidate_x+half_width,candidate_feet_y))continue;
            best_distance = distance_squared;
            best_x = candidate_x;
            best_y = candidate_y;
        }
    }
    _player.x = best_x;
    _player.y = best_y;
}


// Persist only changed cells; the original room remains the source for neighbour_family tiles.
function terrain_restore_changes(_saved)
{
    global.terrain_changes = [];
    if (!is_array(_saved)) return;
    for (var i = 0; i < min(array_length(_saved), 160 * 90); i++)
    {
        var cell = _saved[i];
        if (!is_struct(cell)) continue;
        var col = variable_struct_get(cell, "column");
        var row = variable_struct_get(cell, "row");
        var index = variable_struct_get(cell, "index");
        if (!is_numeric(col) || !is_numeric(row) || !is_numeric(index)) continue;
        if (col != floor(col) || row != floor(row) || index != floor(index)
            || col < 0 || row < 0 || col >= 160 || row >= 90
            || index < 1 || index > 287 || index mod 48 == 0) continue;
        array_push(global.terrain_changes, { column: col, row: row, index: index });
    }
}

function terrain_apply_changes(_map)
{
    if (!variable_global_exists("terrain_changes")) global.terrain_changes = [];
    if (room != rm_main || _map == -1 || tilemap_get_tileset(_map) != ts_all) return;
    for (var i = 0; i < array_length(global.terrain_changes); i++)
    {
        var cell = global.terrain_changes[i];
        if (cell.column < tilemap_get_width(_map) && cell.row < tilemap_get_height(_map))
            tilemap_set(_map, cell.index, cell.column, cell.row);
    }
    minimap_invalidate();
    // Repair old saves that stored only a centre tile, before runtime autotiling existed.
    var changed_count = array_length(global.terrain_changes);
    for (var i = 0; i < changed_count; i++)
    {
        var cell = global.terrain_changes[i];
        terrain_retile_area(_map, cell.column, cell.row);
    }
}

function terrain_write_cell(_map, _col, _row, _index)
{
    tilemap_set(_map, _index, _col, _row);
    minimap_tile_changed(_map,_col,_row);
    if (!variable_global_exists("terrain_changes")) global.terrain_changes = [];
    for (var i = 0; i < array_length(global.terrain_changes); i++)
    {
        var cell = global.terrain_changes[i];
        if (cell.column == _col && cell.row == _row)
        {
            cell.index = _index;
            return;
        }
    }
    array_push(global.terrain_changes, { column: _col, row: _row, index: _index });
}

function terrain_use_tool_cell(_player, _target, _refill)
{
    if (room != rm_main || _player.inventory_open || is_undefined(_target) || !_target.within_reach) return false;
    if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) return false;
    var slot = global.inventory_slots[_player.inventory_selected_slot];
    if (!is_struct(slot)) return false;
    var item = inventory_get_item(slot.id);
    if (is_undefined(item)) return false;
    var map = _player.terrain_tilemap;
    if (map == -1 || tilemap_get_tileset(map) != ts_all) return false;
    if (collision_rectangle(_target.x, _target.y, _target.x + _target.width - 0.01,
        _target.y + _target.height - 0.01, obj_windmill, false, true) != noone) return false;
    if(cooking_building_blocks(_target.x,_target.y,_target.x+_target.width-0.01,_target.y+_target.height-0.01))return false;
    var index = tile_get_index(tilemap_get(map, _target.column, _target.row));
    if (!terrain_item_allows_tile(item, index)) return false;
    if (!_refill && item.kind == "seed")
    {
        var family = terrain_family(index);
        if ((family != 4 && family != 5) || terrain_crop_index(_target.column, _target.row) != -1) return false;
        array_push(global.planted_crops, farming_new_crop(_target.column, _target.row, slot.id, family == 5));
        slot.quantity--;
        if (slot.quantity <= 0) global.inventory_slots[_player.inventory_selected_slot] = undefined;
        return true;
    }
    if (item.kind != "tool") return false;
    if (_refill)
    {
        if (item.tool_kind != "can" || index < 145 || index > 191) return false;
        slot.water = inventory_water_capacity(slot);
    }
    else if (item.tool_kind == "sickle")
    {
        if (!farming_harvest(terrain_crop_index(_target.column, _target.row))) return false;
    }
    else if (item.tool_kind == "hoe")
    {
        // 괭이가 예전 삽의 기능까지 맡습니다.
        // 작물 → 뽑아서 씨앗 돌려받기, 밭 → 흙, 젖은 흙 → 풀, 풀·흙 → 밭.
        var crop_index = terrain_crop_index(_target.column, _target.row);
        if (crop_index != -1)
        {
            // 덜 자란 작물을 뽑으면 씨앗이 바닥에 떨어집니다 (가방으로 바로 들어가지 않습니다).
            var crop = global.planted_crops[crop_index];
            var seed_x = tilemap_get_x(map) + (crop.column + 0.5) * tilemap_get_tile_width(map);
            var seed_y = tilemap_get_y(map) + (crop.row + 0.5) * tilemap_get_tile_height(map);
            if (!item_drop_create(crop.seed_id, 1, seed_x, seed_y, room_get_name(room))) return false;
            array_delete(global.planted_crops, crop_index, 1);
        }
        else
        {
            var family = terrain_family(index);
            if (family == 0 || family == 1) terrain_change_cell(map, _target.column, _target.row, 198);
            else if (family == 4 || family == 5) terrain_change_cell(map, _target.column, _target.row, 54);
            else if (family == 2) terrain_change_cell(map, _target.column, _target.row, 6);
            else return false;
        }
    }
    else if (item.tool_kind == "can")
    {
        var water = inventory_water_amount(slot);
        if (water <= 0 || index < 193 || index > 239) return false;
        terrain_change_cell(map, _target.column, _target.row, index + 48);
        farming_water_crop(_target.column, _target.row);
    }
    // 삽은 지금은 아무 기능이 없습니다.
    else return false;
    _player.tool_use_duration = max(1, round(game_get_speed(gamespeed_fps)
        * (item.tool_kind == "can" ? 0.5 : 0.38)));
    _player.tool_use_timer = _player.tool_use_duration;
    _player.tool_use_item_id = slot.id;
    return true;
}

// Keep the grip fixed while the tool head swings down, then eases back to rest.
/// Which hand holds the item, Core Keeper style: the right hand when facing front, back or
/// right, the left hand when facing left. Facing front, the right hand is on the screen's left.
/// The hand position follows the character sprite frame by frame (measured from the art), so
/// the item moves with the walk cycle and with the attack pose.
function terrain_held_hand(_player)
{
    // Holding hand offset from the sprite origin at 1x, for each of the 13 frames of a
    // direction block (6 idle, 6 walk, 1 attack). Blocks: front, back, left, right.
    // Back is the front mirrored. Facing left the item is in the character's left hand
    // (12 px to the right of the near hand); facing right, in the right hand (12 px left).
    static hand_x = [
        [-5, -5, -5, -5, -5, -5, -5, -5, -5, -5, -5, -5, -2],
        [ 5,  5,  5,  5,  5,  5,  5,  5,  5,  5,  5,  5,  2],
        [ 4,  4,  4,  4,  4,  4,  4,  4,  4,  4,  4,  4, -7],   // attack: 11 px toward the facing side
        [-4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4, -4,  7]
    ];
    static hand_y = [
        [6, 6, 6, 7, 7, 7, 6, 5, 6, 6, 5, 6, 9],
        [6, 6, 6, 7, 7, 7, 6, 5, 6, 6, 5, 6, 9],
        [6, 6, 6, 7, 7, 7, 6, 5, 6, 6, 5, 6, 4],
        [6, 6, 6, 7, 7, 7, 6, 5, 6, 6, 5, 6, 4]
    ];
    var frame = max(0, floor(_player.image_index));
    var block = clamp(frame div 13, 0, 3);
    var step = frame mod 13;
    var side = (block == 0 || block == 2) ? -1 : 1;   // screen side of the hand
    return {
        x: _player.x + hand_x[block][step] * abs(_player.image_xscale),
        y: _player.y + hand_y[block][step] * abs(_player.image_yscale),
        side: side, mirror: side
    };
}

function terrain_held_tool_pose(_player, _item)
{
    // Same scale as the character, so tool pixels match the character's pixels.
    var tool_scale = abs(_player.image_yscale);
    var hand = terrain_held_hand(_player);
    // Held items are drawn mirrored left-right compared with the hand side.
    var mirror = -hand.mirror;
    var hand_x = hand.x;
    var hand_y = hand.y;
    var is_shovel = _item.tool_kind == "shovel";
    var is_can = _item.tool_kind == "can";
    var is_rod = _item.tool_kind == "rod";
    var handle_x = is_rod ? 5 : (is_shovel ? 24 : (is_can ? 11 : 8));
    var handle_y = is_rod ? 27 : (is_shovel ? 8 : (is_can ? 15 : 24));
    var swing = 0;
    // Tools no longer swing when used; only the watering can tilts to pour.
    // 사용 동작은 야생의 공격 자세를 따르므로 물뿌리개도 더 이상 기울이지 않습니다.
    if (false && is_can && _player.tool_use_timer > 0 && _player.tool_use_item_id == _item.id)
    {
        var progress = clamp(1 - _player.tool_use_timer / max(1, _player.tool_use_duration), 0, 1);
        if (is_can)
        {
            // Tilt the spout, hold briefly to pour, then lift it upright.
            var amount = progress < 0.25 ? progress / 0.25
                : (progress < 0.7 ? 1 : (1 - progress) / 0.3);
            amount = clamp(amount, 0, 1);
            swing = -45 * amount * amount * (3 - 2 * amount);
        }
    }
    // The shovel source points opposite to the hoe. Mirror the tilt with the hand.
    var tool_angle = (is_shovel ? 180 : 0) + swing * mirror;
    if (is_rod && fishing_busy(_player))
    {
        var action = _player.fishing;
        if (action.state == "casting")
        {
            var profile = global.fishing_rods[action.rod_tier];
            var progress = clamp(action.elapsed / max(0.1, profile.cast_seconds), 0, 1);
            tool_angle += -35 * sin(progress * pi) * mirror;
        }
        else if (action.state == "challenge") tool_angle += sin(action.elapsed * 8) * 3 * mirror;
    }
    var grip_offset_x = (sprite_get_xoffset(_item.sprite) - handle_x) * tool_scale * mirror;
    var grip_offset_y = (sprite_get_yoffset(_item.sprite) - handle_y) * tool_scale;
    var cosine = dcos(tool_angle);
    var sine = dsin(tool_angle);
    return {
        x: hand_x + grip_offset_x * cosine + grip_offset_y * sine,
        y: hand_y - grip_offset_x * sine + grip_offset_y * cosine,
        xscale: tool_scale * mirror, yscale: tool_scale, angle: tool_angle,
        hand_x: hand_x, hand_y: hand_y, handle_x: handle_x, handle_y: handle_y
    };
}

function terrain_draw_held_tool(_player, _behind)
{
    if ((_player.facing == HeroFacing.Up) != _behind) return;
    var slot = global.inventory_slots[_player.inventory_selected_slot];
    if (!is_struct(slot)) return;
    var item = inventory_get_item(slot.id);
    if (is_undefined(item) || !sprite_exists(item.sprite)) return;
    if (item.kind != "tool")
    {
        // Show the selected hotbar item in the character's hand, like equipped tools.
        var hand = terrain_held_hand(_player);
        // Held items are drawn mirrored left-right compared with the hand side.
        var mirror = -hand.mirror;
        var hand_x = hand.x;
        var hand_y = hand.y;
        var held_scale = abs(_player.image_yscale);
        // Items with a separate world frame (wild materials) show it in the hand; the icon frame stays for the bag.
        // 손에 든 모습은 따로 정하지 않았다면 2번 프레임입니다 (inventory_world_frame).
        var held_frame = inventory_world_frame(item);
        // 나무 낚싯대: 줄을 던진 동안에는 4번 프레임 (scr_wild_fishing)
        if (item.id == WFISH_ROD && wfish_line_out()) held_frame = clamp(3, 0, sprite_get_number(item.sprite) - 1);
        // Same subpixel position as the character, so the item doesn't shake while walking.
        // The item sits in the hand: its lower part rests on the hand pixel.
        draw_sprite_ext(item.sprite, held_frame, hand_x, hand_y - 4 * abs(_player.image_yscale),
            held_scale * mirror, held_scale, 0, c_white, _player.image_alpha);
        return;
    }
    var pose = terrain_held_tool_pose(_player, item);
    var frame = variable_struct_exists(item, "sprite_frame") ? item.sprite_frame : 0;
    if (item.tool_kind == "rod")
        frame = item.tier * 2 + (fishing_busy(_player) ? 1 : 0);
    frame = clamp(frame, 0, sprite_get_number(item.sprite) - 1);
    draw_sprite_ext(item.sprite, frame, pose.x, pose.y,
        pose.xscale, pose.yscale, pose.angle, c_white, _player.image_alpha);
}


// Match the IDE's 47-tile template: N, NE, E, SE, S, SW, W, NW.
function terrain_autotile_initialize()
{
    if (variable_global_exists("terrain_autotile_lookup")) return;
    var masks = [255, 127, 253, 125, 247, 119, 245, 117, 223, 95, 221, 93, 215, 87, 213, 85, 31, 29, 23, 21, 124, 116, 92, 84, 241, 209, 113, 81, 199, 71, 197, 69, 17, 68, 28, 20, 112, 80, 193, 65, 7, 5, 16, 4, 1, 64, 0];
    var families = [[6, 29, 24, 39, 23, 43, 26, 46, 28, 31, 42, 44, 38, 45, 47, 41, 2, 19, 18, 21, 5, 22, 27, 37, 10, 33, 34, 36, 7, 30, 25, 40, 14, 8, 1, 17, 9, 32, 11, 35, 3, 20, 13, 4, 15, 12, 16], [54, 77, 72, 87, 71, 91, 74, 94, 76, 79, 90, 92, 86, 93, 95, 89, 50, 67, 66, 69, 53, 70, 75, 85, 58, 81, 82, 84, 55, 78, 73, 88, 62, 56, 49, 65, 57, 80, 59, 83, 51, 68, 61, 52, 63, 60, 64], [102, 125, 120, 135, 119, 139, 122, 142, 124, 127, 138, 140, 134, 141, 143, 137, 98, 115, 114, 117, 101, 118, 123, 133, 106, 129, 130, 132, 103, 126, 121, 136, 110, 104, 97, 113, 105, 128, 107, 131, 99, 116, 109, 100, 111, 108, 112], [150, 173, 168, 183, 167, 187, 170, 190, 172, 175, 186, 188, 182, 189, 191, 185, 146, 163, 162, 165, 149, 166, 171, 181, 154, 177, 178, 180, 151, 174, 169, 184, 158, 152, 145, 161, 153, 176, 155, 179, 147, 164, 157, 148, 159, 156, 160], [198, 221, 216, 231, 215, 235, 218, 238, 220, 223, 234, 236, 230, 237, 239, 233, 194, 211, 210, 213, 197, 214, 219, 229, 202, 225, 226, 228, 199, 222, 217, 232, 206, 200, 193, 209, 201, 224, 203, 227, 195, 212, 205, 196, 207, 204, 208], [246, 269, 264, 279, 263, 283, 266, 286, 268, 271, 282, 284, 278, 285, 287, 281, 242, 259, 258, 261, 245, 262, 267, 277, 250, 273, 274, 276, 247, 270, 265, 280, 254, 248, 241, 257, 249, 272, 251, 275, 243, 260, 253, 244, 255, 252, 256]];
    global.terrain_autotile_lookup = array_create(256, 0);
    for (var i = 0; i < 47; i++) global.terrain_autotile_lookup[masks[i]] = i;
    global.terrain_autotile_families = families;
}

function terrain_family(_index)
{
    return _index > 0 && _index < 288 && _index mod 48 != 0 ? _index div 48 : -1;
}

function terrain_connects(_map, _col, _row, _family)
{
    if (_col < 0 || _row < 0 || _col >= tilemap_get_width(_map) || _row >= tilemap_get_height(_map)) return false;
    var neighbour_family = terrain_family(tile_get_index(tilemap_get(_map, _col, _row)));
    // Both sides of a material change need a border. Treating wet cells as dry
    // neighbours keeps the surrounding dry tiles on their old interior frames.
    return neighbour_family == _family;
}

function terrain_autotile_index(_map, _col, _row)
{
    var original = tile_get_index(tilemap_get(_map, _col, _row));
    var family = terrain_family(original);
    if (family == -1) return original;
    terrain_autotile_initialize();
    var north = terrain_connects(_map, _col, _row - 1, family);
    var east = terrain_connects(_map, _col + 1, _row, family);
    var south = terrain_connects(_map, _col, _row + 1, family);
    var west = terrain_connects(_map, _col - 1, _row, family);
    var mask = (north ? 1 : 0) | (east ? 4 : 0) | (south ? 16 : 0) | (west ? 64 : 0);
    if (north && east && terrain_connects(_map, _col + 1, _row - 1, family)) mask |= 2;
    if (east && south && terrain_connects(_map, _col + 1, _row + 1, family)) mask |= 8;
    if (south && west && terrain_connects(_map, _col - 1, _row + 1, family)) mask |= 32;
    if (west && north && terrain_connects(_map, _col - 1, _row - 1, family)) mask |= 128;
    return global.terrain_autotile_families[family][global.terrain_autotile_lookup[mask]];
}

function terrain_retile_area(_map, _col, _row)
{
    for (var row = max(0, _row - 1); row <= min(tilemap_get_height(_map) - 1, _row + 1); row++)
    {
        for (var col = max(0, _col - 1); col <= min(tilemap_get_width(_map) - 1, _col + 1); col++)
        {
            var index = terrain_autotile_index(_map, col, row);
            if (index != tilemap_get(_map, col, row)) terrain_write_cell(_map, col, row, index);
        }
    }
}

function terrain_change_cell(_map, _col, _row, _index)
{
    terrain_write_cell(_map, _col, _row, _index);
    terrain_retile_area(_map, _col, _row);
}

function terrain_crop_index(_col, _row)
{
    if (!variable_global_exists("planted_crops")) global.planted_crops = [];
    for (var i = 0; i < array_length(global.planted_crops); i++)
    {
        var crop = global.planted_crops[i];
        if (crop.column == _col && crop.row == _row) return i;
    }
    return -1;
}

function terrain_restore_crops(_saved)
{
    global.planted_crops = [];
    if (!is_array(_saved)) return;
    for (var i = 0; i < min(array_length(_saved), 160 * 90); i++)
    {
        var crop = _saved[i];
        if (!is_struct(crop)) continue;
        var col = variable_struct_get(crop, "column");
        var row = variable_struct_get(crop, "row");
        var seed = variable_struct_get(crop, "seed_id");
        if (!is_numeric(col) || !is_numeric(row) || !is_string(seed)) continue;
        if (col != floor(col) || row != floor(row) || col < 0 || row < 0 || col >= 160 || row >= 90) continue;
        var item = inventory_get_item(seed);
        if (is_undefined(item) || item.kind != "seed" || terrain_crop_index(col, row) != -1) continue;
        array_push(global.planted_crops, farming_restore_crop(crop, col, row, seed));
    }
}

function terrain_draw_crops()
{
    if (room != rm_main || !variable_global_exists("planted_crops")) return;
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero == noone || hero.terrain_tilemap == -1) return;
    var map = hero.terrain_tilemap;
    for (var i = 0; i < array_length(global.planted_crops); i++)
    {
        var crop = global.planted_crops[i];
        var definition = farming_definition(crop.seed_id);
        var sprite = definition.growth_sprite;
        if (!sprite_exists(sprite)) continue;
        var scale = tilemap_get_tile_width(map) / sprite_get_width(sprite);
        var px = tilemap_get_x(map) + (crop.column + 0.5) * tilemap_get_tile_width(map);
        var ground_y = tilemap_get_y(map) + (crop.row + 1) * tilemap_get_tile_height(map);
        // A fixed ground anchor keeps all four growth frames planted in the same place.
        draw_sprite_ext(sprite, farming_growth_frame(crop),
            px - (sprite_get_width(sprite) * 0.5 - sprite_get_xoffset(sprite)) * scale,
            ground_y - (sprite_get_bbox_bottom(sprite) + 1 - sprite_get_yoffset(sprite)) * scale,
            scale, scale, 0, c_white, 1);
    }
}


// Shared by the cursor colour and click handling, including stale cursor targets.
function terrain_item_allows_tile(_item, _index)
{
    var family = terrain_family(_index);
    if (_item.kind == "seed") return family == 4 || family == 5;
    if (_item.kind == "tool" && _item.tool_kind == "rod") return family == 3;
    if (family != 3) return true;
    return _item.kind == "tool" && _item.tool_kind == "can";
}


// Footprint follows the tool tier. The preview and action share freshly measured targets,
// and each tile still has to pass the tier-scaled reach check.
function terrain_tool_targets(_player, _target, _refill)
{
    var cells = [];
    if (is_undefined(_target)) return cells;
    var selector = instance_find(obj_tile_select, 0);
    if (selector == noone) return cells;
    var anchor = selector.selection_target(_player, _target.x + _target.width * 0.5,
        _target.y + _target.height * 0.5);
    if (is_undefined(anchor)) return cells;
    var slot = global.inventory_slots[_player.inventory_selected_slot];
    var item = is_struct(slot) ? inventory_get_item(slot.id) : undefined;
    var shape = _refill ? { width: 1, height: 1 } : inventory_tool_area_shape(slot);
    var shovel_mode = -1;
    // 괭이는 겨눈 칸에 맞춰 한 가지 작업만 범위 전체에 합니다 (예전 삽 방식).
    if (!_refill && !is_undefined(item) && item.kind == "tool" && item.tool_kind == "hoe")
    {
        var anchor_crop = terrain_crop_index(anchor.column, anchor.row);
        if (anchor_crop != -1) shovel_mode = 0; // Recover planted seeds.
        else
        {
            var anchor_family = terrain_family(tile_get_index(tilemap_get(
                _player.terrain_tilemap, anchor.column, anchor.row)));
            if (anchor_family == 4 || anchor_family == 5) shovel_mode = 1; // Farmland to dirt.
            else if (anchor_family == 2) shovel_mode = 2; // Wet dirt to grass.
            else if (anchor_family == 0 || anchor_family == 1) shovel_mode = 3; // Grass or dirt to farmland.
        }
    }
    var feet_y = _player.y + (sprite_get_bbox_bottom(_player.sprite_index)
        - sprite_get_yoffset(_player.sprite_index)) * _player.image_yscale;
    var aim_x = anchor.x + anchor.width * 0.5 - _player.x;
    var aim_y = anchor.y + anchor.height * 0.5 - feet_y;
    var horizontal = abs(aim_x) > abs(aim_y);
    if (abs(aim_x) + abs(aim_y) < 0.001)
        horizontal = _player.facing == HeroFacing.Left || _player.facing == HeroFacing.Right;
    var columns = horizontal ? shape.height : shape.width;
    var rows = horizontal ? shape.width : shape.height;
    var first_col = anchor.column - floor((columns - 1) * 0.5);
    var first_row = anchor.row - floor((rows - 1) * 0.5);
    // An even-length brush extends back toward the player rather than past the aim.
    if (columns mod 2 == 0 && aim_x >= 0) first_col--;
    if (rows mod 2 == 0 && aim_y >= 0) first_row--;
    for (var row = first_row; row < first_row + rows; row++)
    {
        for (var col = first_col; col < first_col + columns; col++)
        {
            var cell = selector.selection_target(_player,
                anchor.x + (col - anchor.column + 0.5) * anchor.width,
                anchor.y + (row - anchor.row + 0.5) * anchor.height);
            if (is_undefined(cell)) continue;
            cell.can_interact = anchor.can_interact && cell.can_interact;
            if (!_refill && !is_undefined(item) && item.kind == "tool" && item.tool_kind == "hoe")
            {
                var cell_crop = terrain_crop_index(cell.column, cell.row);
                var cell_family = terrain_family(tile_get_index(tilemap_get(
                    _player.terrain_tilemap, cell.column, cell.row)));
                var same_shovel_mode = shovel_mode == 0 ? cell_crop != -1
                    : (shovel_mode == 1 ? (cell_crop == -1 && (cell_family == 4 || cell_family == 5))
                    : (shovel_mode == 2 ? (cell_crop == -1 && cell_family == 2)
                    : (shovel_mode == 3 && cell_crop == -1 && (cell_family == 0 || cell_family == 1))));
                cell.shovel_mode_mismatch = !same_shovel_mode;
                if (!same_shovel_mode) cell.can_interact = false;
            }
            cell.area_distance = sqr(col - anchor.column) + sqr(row - anchor.row);
            array_push(cells, cell);
        }
    }
    // Process the aimed tile first if inventory limits permit only part of a batch.
    array_sort(cells, function(_a, _b) { return sign(_a.area_distance - _b.area_distance); });
    return cells;
}

function terrain_use_tool(_player, _target, _refill)
{
    var active_slot = global.inventory_slots[_player.inventory_selected_slot];
    var active_item = is_struct(active_slot) ? inventory_get_item(active_slot.id) : undefined;
    if (!is_undefined(active_item) && active_item.kind == "tool" && active_item.tool_kind == "rod")
        return !_refill && fishing_cast(_player, _target);
    var cells = terrain_tool_targets(_player, _target, _refill);
    var changed = false;
    for (var i = 0; i < array_length(cells); i++)
    {
        var cell = cells[i];
        if (cell.can_interact && terrain_use_tool_cell(_player, cell, _refill)) changed = true;
    }
    if (changed && !_refill)
    {
        var slot = global.inventory_slots[_player.inventory_selected_slot];
        var item = is_struct(slot) ? inventory_get_item(slot.id) : undefined;
        if (!is_undefined(item) && item.kind == "tool" && item.tool_kind == "can")
            slot.water = max(0, inventory_water_amount(slot) - 1);
    }
    return changed;
}


// ---- Ground decoration (grass tufts, soil specks, pebbles) ------------------------------
// Drawn from a layer script, so it needs no object: rm_main hooks the "Tiles" layer (hero Create),
// rm_survival is called from wild_draw_tile_cursor. The tile sprites are never changed; every cell
// is decorated from its own position, so nothing needs saving and digging updates it at once.
// Only plain interior cells get details: borders, water, walls and farmland stay clean.

#macro TERRAIN_DECOR_TEST false  // true shows a magenta test dot in every decorated cell

function terrain_decor_hash(_col, _row, _salt)
{
    var h = (_col * 374761393 + _row * 668265263 + _salt * 1274126177) & $FFFFFFFF;
    h = ((h ^ (h >> 13)) * 1274126177) & $FFFFFFFF;
    return (h ^ (h >> 16)) & $FFFF;
}

/// Smooth 0..1 noise, so details cluster instead of sitting evenly on every tile.
function terrain_decor_noise(_col, _row, _scale)
{
    var fx = _col / _scale;
    var fy = _row / _scale;
    var x0 = floor(fx);
    var y0 = floor(fy);
    var tx = fx - x0;
    var ty = fy - y0;
    tx = tx * tx * (3 - 2 * tx);
    ty = ty * ty * (3 - 2 * ty);
    var a = terrain_decor_hash(x0, y0, 90) / 65535;
    var b = terrain_decor_hash(x0 + 1, y0, 90) / 65535;
    var c = terrain_decor_hash(x0, y0 + 1, 90) / 65535;
    var d = terrain_decor_hash(x0 + 1, y0 + 1, 90) / 65535;
    return lerp(lerp(a, b, tx), lerp(c, d, tx), ty);
}

function terrain_decor_px(_x, _y, _w, _h, _colour)
{
    // A quad of exactly _w x _h pixels. draw_rectangle(x, y, x + w - 1, y + h - 1) draws nothing for
    // a 1 px wide or tall piece, and most details are 1 px thin.
    // [최적화] 예전에는 조각마다 draw_primitive_begin/end를 따로 해서 화면의 풀·흙 조각 수만큼
    // (프레임당 수천 번) 그리기 호출이 생겼습니다. 이제 terrain_decor_draw가 연 삼각형 목록 하나에
    // 두 삼각형으로 이어 붙여서 한 번에 그립니다. 모양은 같습니다.
    draw_vertex_colour(_x, _y, _colour, 1);
    draw_vertex_colour(_x + _w, _y, _colour, 1);
    draw_vertex_colour(_x, _y + _h, _colour, 1);
    draw_vertex_colour(_x + _w, _y, _colour, 1);
    draw_vertex_colour(_x + _w, _y + _h, _colour, 1);
    draw_vertex_colour(_x, _y + _h, _colour, 1);
}

/// A tiny flat pebble, 3 or 4 px wide. _ground is the shadow shade of the soil under it.
function terrain_decor_pebble(_x, _y, _size, _ground)
{
    var light = make_color_rgb(184, 184, 192);
    var mid = make_color_rgb(140, 140, 150);
    var dark = make_color_rgb(92, 92, 104);
    if (_size == 0)
    {
        terrain_decor_px(_x, _y, 2, 1, light);
        terrain_decor_px(_x, _y + 1, 3, 1, mid);
        terrain_decor_px(_x + 1, _y + 2, 2, 1, _ground);
    }
    else
    {
        terrain_decor_px(_x + 1, _y, 2, 1, light);
        terrain_decor_px(_x, _y + 1, 4, 1, mid);
        terrain_decor_px(_x + 1, _y + 2, 3, 1, dark);
        terrain_decor_px(_x + 1, _y + 3, 3, 1, _ground);
    }
}

function terrain_decor_grass(_x, _y, _col, _row)
{
    var dark = make_color_rgb(10, 84, 28);
    var mid = make_color_rgb(44, 160, 66);
    var light = make_color_rgb(104, 200, 100);
    var density = lerp(0.45, 1.55, terrain_decor_noise(_col, _row, 5));
    var roll = terrain_decor_hash(_col, _row, 1) % 100;
    var px = _x + 3 + terrain_decor_hash(_col, _row, 2) % 9;
    var py = _y + 5 + terrain_decor_hash(_col, _row, 3) % 8;
    if (roll < 15 * density)
    {
        terrain_decor_px(px - 2, py, 5, 1, dark);
        terrain_decor_px(px, py - 3, 1, 3, light);
        terrain_decor_px(px - 2, py - 2, 1, 2, mid);
        terrain_decor_px(px + 2, py - 2, 1, 2, mid);
    }
    else if (roll < 26 * density)
    {
        terrain_decor_px(px, py, 3, 1, dark);
        terrain_decor_px(px + 4, py - 3, 2, 1, mid);
    }
    else if (roll < 26 * density + 2)
    {
        terrain_decor_pebble(_x + 2 + terrain_decor_hash(_col, _row, 4) % 9, _y + 3 + terrain_decor_hash(_col, _row, 5) % 8,
            terrain_decor_hash(_col, _row, 6) % 2, dark);
    }
}

function terrain_decor_dirt(_x, _y, _col, _row)
{
    var dark = make_color_rgb(72, 34, 8);
    var light = make_color_rgb(172, 106, 48);
    var density = lerp(0.5, 1.5, terrain_decor_noise(_col + 40, _row + 40, 5));
    var roll = terrain_decor_hash(_col, _row, 11) % 100;
    var px = _x + 2 + terrain_decor_hash(_col, _row, 12) % 10;
    var py = _y + 3 + terrain_decor_hash(_col, _row, 13) % 10;
    if (roll < 17 * density)
    {
        terrain_decor_px(px, py, 3, 1, dark);
        terrain_decor_px(px + 4, py + 2, 2, 1, light);
        terrain_decor_px(px - 1, py + 3, 2, 1, dark);
    }
    else if (roll < 17 * density + 3)
    {
        terrain_decor_pebble(px - 1, py - 1, terrain_decor_hash(_col, _row, 14) % 2, dark);
        if (terrain_decor_hash(_col, _row, 15) % 3 == 0) terrain_decor_pebble(px + 5, py + 3, 0, dark);
    }
    else if (roll < 17 * density + 4)
    {
        terrain_decor_px(px, py, 3, 1, dark);
        terrain_decor_px(px + 3, py + 1, 2, 1, dark);
    }
}

function terrain_decor_stone(_x, _y, _col, _row)
{
    var dark = make_color_rgb(64, 64, 64);
    var light = make_color_rgb(142, 142, 142);
    var roll = terrain_decor_hash(_col, _row, 21) % 100;
    var px = _x + 2 + terrain_decor_hash(_col, _row, 22) % 10;
    var py = _y + 3 + terrain_decor_hash(_col, _row, 23) % 10;
    if (roll < 12)
    {
        terrain_decor_px(px, py, 2, 1, light);
        terrain_decor_px(px - 3, py + 3, 2, 1, dark);
    }
    else if (roll < 16)
    {
        terrain_decor_px(px, py, 3, 1, dark);
        terrain_decor_px(px + 3, py + 1, 2, 1, dark);
        terrain_decor_px(px + 5, py + 2, 1, 1, dark);
    }
}

/// Layer end script. Draws the details of the cells in view: 1 grass, 2 dirt, 3 stone floor.
function terrain_decor_draw()
{
    if (event_type != ev_draw || event_number != 0) return;
    var camera = view_camera[view_current];
    if (camera == -1) return;
    // The wild floor-side layer's shader can still be set when its end script was replaced.
    if (shader_current() != -1) shader_reset();

    var wild = room == rm_survival;
    var world = undefined;
    var map = -1;
    var columns = 0;
    var rows = 0;
    var tile = 16;
    var interior_grass = -1;
    var interior_dirt = -1;
    var farm_tiles = undefined;
    if (wild)
    {
        if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return;
        world = global.wild_world;
        columns = world.columns;
        rows = world.rows;
        tile = world.tile_size;
        // 괭이로 간 경작지에는 풀·흙·돌 장식을 그리지 않습니다 (scr_wild_farm).
        if (variable_global_exists("wild_farm") && is_struct(global.wild_farm)
            && variable_struct_names_count(global.wild_farm.tiles) > 0)
            farm_tiles = global.wild_farm.tiles;
    }
    else
    {
        var layer_id = layer_get_id("Tiles");
        if (layer_id == -1) return;
        map = layer_tilemap_get_id(layer_id);
        if (map == -1) return;
        terrain_autotile_initialize();
        interior_grass = global.terrain_autotile_families[0][0];
        interior_dirt = global.terrain_autotile_families[1][0];
        columns = tilemap_get_width(map);
        rows = tilemap_get_height(map);
        tile = tilemap_get_tile_width(map);
    }

    var view_left = camera_get_view_x(camera);
    var view_top = camera_get_view_y(camera);
    var first_col = max(0, floor(view_left / tile));
    var first_row = max(0, floor(view_top / tile));
    var last_col = min(columns - 1, floor((view_left + camera_get_view_width(camera)) / tile));
    var last_row = min(rows - 1, floor((view_top + camera_get_view_height(camera)) / tile));

    var previous_colour = draw_get_color();
    var previous_alpha = draw_get_alpha();
    draw_set_alpha(1);
    var drawn = 0;
    // [최적화] 모든 조각을 삼각형 목록 하나로 모읍니다 (terrain_decor_px). 셀 64개마다 한 번씩
    // 끊어서 그려 한 묶음이 너무 커지지 않게 합니다.
    draw_primitive_begin(pr_trianglelist);
    for (var row = first_row; row <= last_row; row++)
    {
        for (var col = first_col; col <= last_col; col++)
        {
            var kind = 0;
            if (wild)
            {
                if (col < 1 || row < 1 || col >= columns - 1 || row >= rows - 1) continue;
                var family = world.family_map[row * columns + col];
                if (family == WILD_GRASS) kind = 1;
                else if (family == WILD_DIRT) kind = 2;
                else if (family == WILD_STONE) kind = 3;
                if (kind == 0) continue;
                if (!is_undefined(farm_tiles) && variable_struct_exists(farm_tiles, string(col) + "_" + string(row))) continue;
                // Plain interior only: the eight neighbours are the same ground, with no wall edge.
                for (var dy = -1; dy <= 1 && kind != 0; dy++)
                {
                    for (var dx = -1; dx <= 1; dx++)
                    {
                        var n = (row + dy) * columns + col + dx;
                        if (world.family_map[n] != family || world.wall_map[n] != WILD_EDGE_NONE) { kind = 0; break; }
                    }
                }
            }
            else
            {
                var index = tile_get_index(tilemap_get(map, col, row));
                if (index == interior_grass) kind = 1;
                else if (index == interior_dirt) kind = 2;
            }
            if (kind == 0) continue;
            drawn++;
            if (drawn mod 64 == 0) { draw_primitive_end(); draw_primitive_begin(pr_trianglelist); }
            // TEMP test: a bright 4x4 square in every decorated cell. Remove with TERRAIN_DECOR_TEST.
            if (TERRAIN_DECOR_TEST) terrain_decor_px(col * tile + 6, row * tile + 6, 4, 4, c_fuchsia);
            if (kind == 1) terrain_decor_grass(col * tile, row * tile, col, row);
            else if (kind == 2) terrain_decor_dirt(col * tile, row * tile, col, row);
            else terrain_decor_stone(col * tile, row * tile, col, row);
        }
    }
    draw_primitive_end();
    draw_set_color(previous_colour);
    draw_set_alpha(previous_alpha);

    if (!variable_global_exists("terrain_decor_logged"))
    {
        global.terrain_decor_logged = true;
        show_debug_message("terrain_decor_draw: room=" + room_get_name(room) + " decorated cells in view=" + string(drawn));
    }
}
