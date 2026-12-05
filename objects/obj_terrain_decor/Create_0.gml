/// Decorative layer drawn on top of the "Tiles" layer (grass tufts, dirt specks, pebbles).
/// The tileset sprites are never touched: everything is drawn from the live tilemap each frame,
/// so it follows digging/tilling automatically and nothing needs saving.
/// Only fully-interior grass, dirt and stone cells are decorated, so borders, water, walls and farmland stay clean.
/// rm_main reads the ts_all "Tiles" layer; rm_survival reads the generated map (global.wild_world.family_map),
/// because its visible ground is drawn by the WildFloor material layers, not by "Tiles".
decor_debug = true;   // TEMP: shows a magenta test square and logs cell counts; set to false when it works
decor_debug_logged = false;
depth = 90;   // above the Tiles layer (100) and the wild floor layers (99..93), below the hero and objects

terrain_layer = layer_get_id("Tiles");
terrain_map = terrain_layer == -1 ? -1 : layer_tilemap_get_id(terrain_layer);

terrain_autotile_initialize();
// Interior (all eight neighbours alike) frame of each family in ts_all.
interior_grass = global.terrain_autotile_families[0][0];
interior_dirt = global.terrain_autotile_families[1][0];
show_debug_message("obj_terrain_decor ready: tilemap=" + string(terrain_map) + " room=" + room_get_name(room));

// Palette picked from the tileset colours (grass 21,122,43 / dirt 116,63,20).
col_grass_dark = make_color_rgb(10, 84, 28);
col_grass_mid = make_color_rgb(44, 160, 66);
col_grass_light = make_color_rgb(104, 200, 100);
col_dirt_dark = make_color_rgb(72, 34, 8);
col_dirt_light = make_color_rgb(172, 106, 48);
col_floor_dark = make_color_rgb(64, 64, 64);
col_floor_light = make_color_rgb(142, 142, 142);
col_stone_dark = make_color_rgb(92, 92, 104);
col_stone_mid = make_color_rgb(140, 140, 150);
col_stone_light = make_color_rgb(184, 184, 192);

/// Stable pseudo random 0..65535 for a cell, so decoration never flickers or reshuffles.
decor_hash = function(_col, _row, _salt)
{
    var h = (_col * 374761393 + _row * 668265263 + _salt * 1274126177) & $FFFFFFFF;
    h = ((h ^ (h >> 13)) * 1274126177) & $FFFFFFFF;
    return (h ^ (h >> 16)) & $FFFF;
}

/// Smooth 0..1 noise so decoration clusters instead of sitting evenly on every tile.
decor_noise = function(_col, _row, _scale)
{
    var fx = _col / _scale;
    var fy = _row / _scale;
    var x0 = floor(fx);
    var y0 = floor(fy);
    var tx = fx - x0;
    var ty = fy - y0;
    tx = tx * tx * (3 - 2 * tx);
    ty = ty * ty * (3 - 2 * ty);
    var a = decor_hash(x0, y0, 90) / 65535;
    var b = decor_hash(x0 + 1, y0, 90) / 65535;
    var c = decor_hash(x0, y0 + 1, 90) / 65535;
    var d = decor_hash(x0 + 1, y0 + 1, 90) / 65535;
    return lerp(lerp(a, b, tx), lerp(c, d, tx), ty);
}

decor_pixel = function(_x, _y, _w, _h, _colour)
{
    draw_set_color(_colour);
    draw_rectangle(_x, _y, _x + _w - 1, _y + _h - 1, false);
}

/// A tiny flat pebble, 3 to 5 pixels wide. _ground_dark is the soil shade used for its shadow.
decor_pebble = function(_x, _y, _size, _ground_dark)
{
    if (_size == 0)
    {
        decor_pixel(_x, _y, 2, 1, col_stone_light);
        decor_pixel(_x, _y + 1, 3, 1, col_stone_mid);
        decor_pixel(_x + 1, _y + 2, 2, 1, _ground_dark);
    }
    else
    {
        decor_pixel(_x + 1, _y, 2, 1, col_stone_light);
        decor_pixel(_x, _y + 1, 4, 1, col_stone_mid);
        decor_pixel(_x + 1, _y + 2, 3, 1, col_stone_dark);
        decor_pixel(_x + 1, _y + 3, 3, 1, _ground_dark);
    }
}

decor_grass_cell = function(_x, _y, _col, _row)
{
    var density = lerp(0.45, 1.55, decor_noise(_col, _row, 5));
    var roll = decor_hash(_col, _row, 1) % 100;
    var px = _x + 3 + decor_hash(_col, _row, 2) % 9;
    var py = _y + 5 + decor_hash(_col, _row, 3) % 8;
    if (roll < 30 * density)
    {
        // Grass tuft: three short blades on a dark base.
        decor_pixel(px - 2, py, 5, 1, col_grass_dark);
        decor_pixel(px, py - 3, 1, 3, col_grass_light);
        decor_pixel(px - 2, py - 2, 1, 2, col_grass_mid);
        decor_pixel(px + 2, py - 2, 1, 2, col_grass_mid);
    }
    else if (roll < 52 * density)
    {
        // Darker and lighter speckle, barely there.
        decor_pixel(px, py, 3, 1, col_grass_dark);
        decor_pixel(px + 4, py - 3, 2, 1, col_grass_mid);
    }
    else if (roll < 52 * density + 4)
    {
        decor_pebble(_x + 2 + decor_hash(_col, _row, 4) % 9, _y + 3 + decor_hash(_col, _row, 5) % 8,
            decor_hash(_col, _row, 6) % 2, col_grass_dark);
    }
}

decor_dirt_cell = function(_x, _y, _col, _row)
{
    var density = lerp(0.5, 1.5, decor_noise(_col + 40, _row + 40, 5));
    var roll = decor_hash(_col, _row, 11) % 100;
    var px = _x + 2 + decor_hash(_col, _row, 12) % 10;
    var py = _y + 3 + decor_hash(_col, _row, 13) % 10;
    if (roll < 34 * density)
    {
        // Soil specks.
        decor_pixel(px, py, 3, 1, col_dirt_dark);
        decor_pixel(px + 4, py + 2, 2, 1, col_dirt_light);
        decor_pixel(px - 1, py + 3, 2, 1, col_dirt_dark);
    }
    else if (roll < 34 * density + 6)
    {
        // Pebbles, sometimes a pair.
        var size = decor_hash(_col, _row, 14) % 2;
        decor_pebble(px - 1, py - 1, size, col_dirt_dark);
        if (decor_hash(_col, _row, 15) % 3 == 0) decor_pebble(px + 5, py + 3, 0, col_dirt_dark);
    }
    else if (roll < 34 * density + 8)
    {
        // Short crack.
        decor_pixel(px, py, 3, 1, col_dirt_dark);
        decor_pixel(px + 3, py + 1, 2, 1, col_dirt_dark);
    }
}

decor_stone_cell = function(_x, _y, _col, _row)
{
    var roll = decor_hash(_col, _row, 21) % 100;
    var px = _x + 2 + decor_hash(_col, _row, 22) % 10;
    var py = _y + 3 + decor_hash(_col, _row, 23) % 10;
    if (roll < 22)
    {
        // Light and dark specks.
        decor_pixel(px, py, 2, 1, col_floor_light);
        decor_pixel(px - 3, py + 3, 2, 1, col_floor_dark);
    }
    else if (roll < 30)
    {
        // Hairline crack.
        decor_pixel(px, py, 3, 1, col_floor_dark);
        decor_pixel(px + 3, py + 1, 2, 1, col_floor_dark);
        decor_pixel(px + 5, py + 2, 1, 1, col_floor_dark);
    }
}

/// What a cell shows: 0 nothing, 1 grass, 2 dirt, 3 stone floor. Only plain interior cells count.
decor_kind = function(_col, _row)
{
    if (wild_mode)
    {
        var world = wild_world;
        var columns = world.columns;
        if (_col < 1 || _row < 1 || _col >= columns - 1 || _row >= world.rows - 1) return 0;
        var family = world.family_map[_row * columns + _col];
        var kind = 0;
        if (family == WILD_GRASS) kind = 1;
        else if (family == WILD_DIRT) kind = 2;
        else if (family == WILD_STONE) kind = 3;
        if (kind == 0) return 0;
        for (var dy = -1; dy <= 1; dy++)
        {
            for (var dx = -1; dx <= 1; dx++)
            {
                var i = (_row + dy) * columns + _col + dx;
                if (world.family_map[i] != family || world.wall_map[i] != WILD_EDGE_NONE) return 0;
            }
        }
        return kind;
    }
    var index = tile_get_index(tilemap_get(terrain_map, _col, _row));
    if (index == interior_grass) return 1;
    if (index == interior_dirt) return 2;
    return 0;
}

wild_mode = false;
wild_world = undefined;
