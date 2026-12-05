if (terrain_map == -1) exit;

// The wild map is finished some time after the room starts: switch to it when it appears.
wild_mode = room == rm_survival && variable_global_exists("wild_world") && is_struct(global.wild_world);
wild_world = wild_mode ? global.wild_world : undefined;
if (room == rm_survival && !wild_mode) exit;

var camera = view_camera[view_current];
var view_left = camera_get_view_x(camera);
var view_top = camera_get_view_y(camera);
var view_right = view_left + camera_get_view_width(camera);
var view_bottom = view_top + camera_get_view_height(camera);

var tile_width = tilemap_get_tile_width(terrain_map);
var tile_height = tilemap_get_tile_height(terrain_map);
var map_x = tilemap_get_x(terrain_map);
var map_y = tilemap_get_y(terrain_map);
var first_col = max(0, floor((view_left - map_x) / tile_width));
var first_row = max(0, floor((view_top - map_y) / tile_height));
var last_col = min(tilemap_get_width(terrain_map) - 1, floor((view_right - map_x) / tile_width));
var last_row = min(tilemap_get_height(terrain_map) - 1, floor((view_bottom - map_y) / tile_height));

var grass_cells = 0;
var dirt_cells = 0;
var previous_colour = draw_get_color();
var previous_alpha = draw_get_alpha();
draw_set_alpha(1);

for (var row = first_row; row <= last_row; row++)
{
    for (var col = first_col; col <= last_col; col++)
    {
        var kind = decor_kind(col, row);
        if (kind == 0) continue;
        var cell_x = map_x + col * tile_width;
        var cell_y = map_y + row * tile_height;
        if (kind == 1) { grass_cells++; decor_grass_cell(cell_x, cell_y, col, row); }
        else if (kind == 2) { dirt_cells++; decor_dirt_cell(cell_x, cell_y, col, row); }
        else decor_stone_cell(cell_x, cell_y, col, row);
    }
}

if (decor_debug)
{
    // Test square at the top-left of the view: if you see it, this object draws above the tiles.
    draw_set_color(c_fuchsia);
    draw_rectangle(view_left + 4, view_top + 4, view_left + 19, view_top + 19, false);
    if (!decor_debug_logged)
    {
        decor_debug_logged = true;
        show_debug_message("obj_terrain_decor draw: grass_cells=" + string(grass_cells) + " dirt_cells=" + string(dirt_cells)
            + " view=" + string(view_left) + "," + string(view_top) + " depth=" + string(depth));
    }
}

draw_set_color(previous_colour);
draw_set_alpha(previous_alpha);
