// Draw above the ground tiles (depth 100), behind the player and buildings.
depth = 50;
selection_active = false;
selection_in_range = false;
interaction_reach_tiles = 2; // Fishing rod cast reach; rod tiers add one tile each.

// Core Keeper style reach: a box 1.5 tiles (24 px) each way from the hero's centre and feet
// (hero_reach_box). Standing on a tile's centre that is the 3x3 square; standing between two
// tiles it reaches two tiles to each side. A tool with a wider brush may aim further: the box
// grows by half the brush. With _clamp the aimed tile is pinned to the furthest reachable tile
// toward the mouse instead of going out of range.
reach_extra = function(_item, _slot)
{
    if (is_undefined(_item) || _item.kind != "tool") return 0;
    var shape = inventory_tool_area_shape(_slot);
    return floor(max(shape.width, shape.height) / 2);
};

selection_target = function(_player, _mouse_room_x, _mouse_room_y, _clamp = false)
{
    if (_player == noone || _player.inventory_open || room != rm_main) return undefined;
    if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) return undefined;
    var selected = global.inventory_slots[_player.inventory_selected_slot];
    if (!is_struct(selected)) return undefined;
    var item = inventory_get_item(selected.id);
    if (is_undefined(item) || (item.kind != "tool" && item.kind != "seed")) return undefined;
    var map = _player.terrain_tilemap;
    if (map == -1) return undefined;

    var feet_y = _player.y + (sprite_get_bbox_bottom(_player.sprite_index)
        - sprite_get_yoffset(_player.sprite_index)) * _player.image_yscale;
    var mouse_col = tilemap_get_cell_x_at_pixel(map, _mouse_room_x, _mouse_room_y);
    var mouse_row = tilemap_get_cell_y_at_pixel(map, _mouse_room_x, _mouse_room_y);
    if (mouse_col < 0 || mouse_row < 0) return undefined;
    var is_rod = item.kind == "tool" && item.tool_kind == "rod";
    var extra = reach_extra(item, selected);
    var box = hero_reach_box(_player.x - tilemap_get_x(map), feet_y - tilemap_get_y(map), extra);
    if (_clamp && !is_rod)
    {
        mouse_col = clamp(mouse_col, max(0, box.c1), min(tilemap_get_width(map) - 1, box.c2));
        mouse_row = clamp(mouse_row, max(0, box.r1), min(tilemap_get_height(map) - 1, box.r2));
    }
    var tile_index = tile_get_index(tilemap_get(map, mouse_col, mouse_row));
    if (tile_index == 0) return undefined;
    var tile_width = tilemap_get_tile_width(map);
    var tile_height = tilemap_get_tile_height(map);
    var tile_x = tilemap_get_x(map) + mouse_col * tile_width;
    var tile_y = tilemap_get_y(map) + mouse_row * tile_height;
    var within_reach;
    if (is_rod)
    {
        // Casting keeps its longer round reach: two tiles plus one per rod tier.
        var reach = (interaction_reach_tiles + clamp(floor(item.tier), 0, 4)) * min(tile_width, tile_height);
        within_reach = point_distance(_player.x, feet_y, tile_x + tile_width * 0.5, tile_y + tile_height * 0.5) <= reach;
    }
    else
    {
        // Brush cells may sit up to the brush width past the aimed tile; the aimed tile itself
        // is clamped above, so allow the whole brush around the reach box.
        var brush = item.kind == "tool" ? max(1, max(inventory_tool_area_shape(selected).width, inventory_tool_area_shape(selected).height)) : 1;
        var outer = hero_reach_box(_player.x - tilemap_get_x(map), feet_y - tilemap_get_y(map), max(extra, brush - 1));
        within_reach = mouse_col >= outer.c1 && mouse_col <= outer.c2 && mouse_row >= outer.r1 && mouse_row <= outer.r2;
    }
    return {
        column: mouse_col, row: mouse_row,
        within_reach: within_reach,
        can_interact: within_reach && terrain_item_allows_tile(item, tile_index)
            && (item.kind != "seed" || terrain_crop_index(mouse_col, mouse_row) == -1)
            && (item.kind != "tool" || item.tool_kind != "sickle" || farming_cell_ready(mouse_col, mouse_row)),
        x: tile_x,
        y: tile_y,
        width: tile_width, height: tile_height
    };
};

// Resolve the hovered tile using the current camera.
pointer_target = function(_player)
{
    // Resolve the mouse after the following camera has updated for this draw.
    if (room != rm_main || view_camera[0] == -1) return undefined;
    var camera = view_camera[0];
    var application_rect = application_get_position();
    var pointer_x = window_mouse_get_x();
    var pointer_y = window_mouse_get_y();
    if (!point_in_rectangle(pointer_x, pointer_y, application_rect[0], application_rect[1],
    application_rect[2] - 1, application_rect[3] - 1)) return undefined;
    var room_mouse_x = camera_get_view_x(camera) + (pointer_x - application_rect[0])
    * camera_get_view_width(camera) / (application_rect[2] - application_rect[0]);
    var room_mouse_y = camera_get_view_y(camera) + (pointer_y - application_rect[1])
    * camera_get_view_height(camera) / (application_rect[3] - application_rect[1]);
    return selection_target(_player, room_mouse_x, room_mouse_y, true);
};

// 야생(wild_harvest_target)과 같은 커서: 마우스가 가리키는 칸을 손이 닿는 상자 안에 고정합니다.
// 손에 든 것과 상관없이(맨손 포함) 항상 한 칸을 고릅니다.
cursor_target = function(_player)
{
    if (room != rm_main || view_camera[0] == -1 || _player == noone || _player.inventory_open) return undefined;
    if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) return undefined;
    if (variable_global_exists("minimap") && global.minimap.expanded) return undefined;
    var map = _player.terrain_tilemap;
    if (map == -1) return undefined;
    var point = wild_pointer_room();
    if (is_undefined(point)) return undefined;
    var tile_width = tilemap_get_tile_width(map);
    var tile_height = tilemap_get_tile_height(map);
    var box = hero_reach_box(_player.x - tilemap_get_x(map), wild_hero_feet(_player) - tilemap_get_y(map));
    var col = clamp(floor((point.x - tilemap_get_x(map)) / tile_width), max(0, box.c1), min(tilemap_get_width(map) - 1, box.c2));
    var row = clamp(floor((point.y - tilemap_get_y(map)) / tile_height), max(0, box.r1), min(tilemap_get_height(map) - 1, box.r2));
    return { column: col, row: row, within_reach: true,
        x: tilemap_get_x(map) + col * tile_width, y: tilemap_get_y(map) + row * tile_height,
        width: tile_width, height: tile_height, point: point };
};

// 마우스가 핫바 위에 있으면 커서와 휘두르기를 쉬게 합니다 (야생과 같음).
pointer_over_hotbar = function(_player)
{
    var over = false;
    with (_player)
    {
        var layout = inventory_layout();
        over = point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
            layout.x, layout.y, layout.x + layout.width * layout.scale, layout.y + layout.height * layout.scale);
    }
    return over;
};
