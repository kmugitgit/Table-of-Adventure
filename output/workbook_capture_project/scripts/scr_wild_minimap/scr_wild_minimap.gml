/// Survival-room minimap data, drawn by scr_minimap.
/// One pixel per tile, using the most common colour of that tile in spr_tiles, then shaded
/// like a paper map: land facing a lower neighbour to the north is lit, deeper water is darker
/// with a checker dither, and unexplored tiles stay dark until the hero walks near them.

#macro WILD_MAP_REVEAL_RADIUS 13
// Developer "reveal whole map": cells filled per frame, so the 464x464 map never stalls one frame.
#macro WILD_MAP_REVEAL_ALL_CHUNK 8192

/// Most common opaque colour of each ts_all tile (index 0..287), measured from spr_tiles. -1 = empty.
function wild_minimap_tile_colours()
{
    static colours = [-1,2849301,2849301,2849301,2384658,2849301,2849301,2849301,2518547,2849301,2849301,2849301,2384658,2384658,2518547,2384658,2384658,2518547,2849301,2849301,2518547,2518547,2849301,2849301,2849301,2849301,2849301,2849301,2849301,2849301,2849301,2849301,2518547,2849301,2849301,2518547,2518547,2518547,2849301,2849301,2518547,2518547,2849301,2849301,2849301,2849301,2849301,2849301,-1,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,866413,866413,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,1326964,-1,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,866413,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,141141,-1,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,141141,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,16746527,-1,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,536415,-1,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661,270661];
    return colours;
}

function wild_minimap_unexplored() { return make_color_rgb(17, 16, 24); }

function wild_minimap_shade(_colour, _factor)
{
    return make_color_rgb(clamp(round(colour_get_red(_colour) * _factor), 0, 255),
        clamp(round(colour_get_green(_colour) * _factor), 0, 255),
        clamp(round(colour_get_blue(_colour) * _factor), 0, 255));
}

/// Builds world.map_colours once per generated world. Call again for a cell that changes.
function wild_minimap_build_colours(_world)
{
    wild_minimap_build_water(_world);
    wild_minimap_colour_rows(_world, 0, _world.rows);
}

/// Water depth for the minimap shading, and an empty colour array to fill.
function wild_minimap_build_water(_world)
{
    var columns = _world.columns;
    var rows = _world.rows;
    var cell_total = columns * rows;
    var fam = _world.family_map;

    // Water depth: tiles to the nearest non-water cell (two-pass chamfer distance).
    var water_d = array_create(cell_total, 0);
    for (var i = 0; i < cell_total; i++) water_d[i] = fam[i] == WILD_WATER ? 99 : 0;
    for (var row = 0; row < rows; row++)
        for (var col = 0; col < columns; col++)
        {
            var i = row * columns + col;
            if (water_d[i] == 0) continue;
            if (col > 0) water_d[i] = min(water_d[i], water_d[i - 1] + 1);
            if (row > 0) water_d[i] = min(water_d[i], water_d[i - columns] + 1);
        }
    for (var row = rows - 1; row >= 0; row--)
        for (var col = columns - 1; col >= 0; col--)
        {
            var i = row * columns + col;
            if (water_d[i] == 0) continue;
            if (col < columns - 1) water_d[i] = min(water_d[i], water_d[i + 1] + 1);
            if (row < rows - 1) water_d[i] = min(water_d[i], water_d[i + columns] + 1);
        }
    _world.water_depth = water_d;
    _world.map_colours = array_create(cell_total, 0);
}

/// Colours rows [_row_from, _row_to) of the minimap (after wild_minimap_build_water).
function wild_minimap_colour_rows(_world, _row_from, _row_to)
{
    for (var row = _row_from; row < min(_row_to, _world.rows); row++)
        for (var col = 0; col < _world.columns; col++) wild_minimap_refresh_cell(_world, col, row);
}

/// Pretend heights so the map gets the relief shading of a paper map.
function wild_minimap_height(_family)
{
    switch (_family)
    {
        case WILD_WATER: return 0;
        case WILD_GRASS: return 2;
        case WILD_WALL_STONE: case WILD_WALL_DIRT: case WILD_WALL_GRASS: return 4;
        default: return 1;
    }
}

function wild_minimap_refresh_cell(_world, _col, _row)
{
    var i = _row * _world.columns + _col;
    var index = tile_get_index(tilemap_get(_world.tilemap, _col, _row));
    var table = wild_minimap_tile_colours();
    var base = index >= 0 && index < array_length(table) ? table[index] : -1;
    if (base == -1) base = wild_minimap_unexplored();

    var family = _world.family_map[i];
    // Stone floor and walls are drawn from the material tilesets, not from the ts_all tile under them.
    switch (family)
    {
        case WILD_STONE: base = make_color_rgb(128, 126, 134); break;
        case WILD_WALL_STONE: base = make_color_rgb(92, 88, 102); break;
        case WILD_WALL_DIRT: base = make_color_rgb(96, 62, 34); break;
        case WILD_WALL_GRASS: base = make_color_rgb(34, 84, 40); break;
    }
    // The bottom wall cell of a column shows the wall side: darker on the map too.
    if (_world.wall_map[i] == WILD_EDGE_WALL && _row < _world.rows - 1
        && _world.wall_map[i + _world.columns] != WILD_EDGE_WALL) base = wild_minimap_shade(base, 0.6);
    var factor = 1;
    if (family == WILD_WATER)
    {
        var water_d = _world.water_depth[i];
        factor = 1.05 - 0.08 * min(water_d - 1, 5);
        // Checker dither between depth bands, like a printed map.
        if (water_d >= 2 && (_col + _row) mod 2 == 0) factor -= 0.04;
    }
    else if (_row > 0)
    {
        var here = wild_minimap_height(family);
        var north = wild_minimap_height(_world.family_map[i - _world.columns]);
        if (here > north) factor = 1.14;
        else if (here < north) factor = 0.78;
    }
    _world.map_colours[i] = wild_minimap_shade(base, factor);
}

/// Minimap colour of one cell, or the unexplored colour.
function wild_minimap_colour(_col, _row)
{
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return wild_minimap_unexplored();
    var world = global.wild_world;
    if (_col < 0 || _row < 0 || _col >= world.columns || _row >= world.rows) return wild_minimap_unexplored();
    var i = _row * world.columns + _col;
    if (!world.explored[i]) return wild_minimap_unexplored();
    return world.map_colours[i];
}

/// Explored cells survive leaving and re-entering the room in this session (same seed).
function wild_minimap_prepare_exploration(_world)
{
    if (variable_global_exists("wild_explored") && is_struct(global.wild_explored)
        && global.wild_explored.seed == _world.seed
        && array_length(global.wild_explored.cells) == _world.columns * _world.rows)
    {
        _world.explored = global.wild_explored.cells;
    }
    else
    {
        // Developer asked to reveal everything before this wild had explored cells: start fully explored.
        var reveal_all = variable_global_exists("wild_reveal_all_seed") && global.wild_reveal_all_seed == _world.seed;
        _world.explored = array_create(_world.columns * _world.rows, reveal_all);
        global.wild_explored = { seed: _world.seed, cells: _world.explored };
    }
    _world.explored_count = 0;
    for (var i = 0; i < array_length(_world.explored); i++)
    {
        if (_world.explored[i]) _world.explored_count++;
    }
    _world.reveal_col = -1;
    _world.reveal_row = -1;
    global.wild_reveal_all_seed = undefined;
}

// ---- Developer: reveal the whole wild map -----------------------------------
// The explored cells live in global.wild_explored.cells (shared with world.explored and saved by
// wild_world_snapshot as run lengths), so revealing them there also survives room changes and saves.

/// Starts revealing the whole wild map. Returns the message for the developer panel.
function wild_minimap_reveal_all_begin()
{
    if (!variable_global_exists("wild_seed") || is_undefined(global.wild_seed))
        return "아직 야생 지도가 없습니다. 야생에 한 번 들어간 뒤 사용하세요.";
    var seed = global.wild_seed;
    if (variable_global_exists("wild_explored") && is_struct(global.wild_explored)
        && global.wild_explored.seed == seed && is_array(global.wild_explored.cells))
    {
        global.wild_reveal_all = { seed: seed, cells: global.wild_explored.cells, index: 0 };
        return "야생 지도를 밝히는 중...";
    }
    // No explored cells yet for this seed: the next build of this wild starts fully explored.
    global.wild_reveal_all_seed = seed;
    return "다음에 야생에 들어가면 지도 전체가 밝혀집니다.";
}

/// Runs one slice of the reveal each frame. Returns a message when it finishes, else "".
function wild_minimap_reveal_all_step()
{
    if (!variable_global_exists("wild_reveal_all") || !is_struct(global.wild_reveal_all)) return "";
    var job = global.wild_reveal_all;
    // A new game or a loaded save replaced the explored cells: stop.
    if (!variable_global_exists("wild_explored") || !is_struct(global.wild_explored)
        || global.wild_explored.seed != job.seed || global.wild_explored.cells != job.cells)
    {
        global.wild_reveal_all = undefined;
        return "";
    }
    var cells = job.cells;
    var total = array_length(cells);
    // In the wild itself, also count the cells and redraw them on the minimap as they open.
    var world = undefined;
    if (room == rm_survival && !wild_world_loading() && variable_global_exists("wild_world")
        && is_struct(global.wild_world) && global.wild_world.seed == job.seed && global.wild_world.explored == cells)
        world = global.wild_world;
    var last = min(total, job.index + WILD_MAP_REVEAL_ALL_CHUNK);
    for (var i = job.index; i < last; i++)
    {
        if (cells[i]) continue;
        cells[i] = true;
        if (!is_undefined(world))
        {
            world.explored_count++;
            minimap_tile_changed(world.tilemap, i mod world.columns, i div world.columns);
        }
    }
    job.index = last;
    if (job.index < total) return "";
    global.wild_reveal_all = undefined;
    if (!is_undefined(world)) world.explored_count = total;
    return "야생 지도를 모두 밝혔습니다.";
}

/// Reveals a circle around the hero's feet. Cheap: only runs when the hero changes tile.
function wild_minimap_reveal(_hero)
{
    if (room != rm_survival || !variable_global_exists("wild_world") || !is_struct(global.wild_world)) return;
    var world = global.wild_world;
    var feet = _hero.y + (sprite_get_bbox_bottom(_hero.sprite_index) - sprite_get_yoffset(_hero.sprite_index)) * _hero.image_yscale;
    var centre_col = floor(_hero.x / world.tile_size);
    var centre_row = floor(feet / world.tile_size);
    if (centre_col == world.reveal_col && centre_row == world.reveal_row) return;
    world.reveal_col = centre_col;
    world.reveal_row = centre_row;
    var radius = WILD_MAP_REVEAL_RADIUS;
    for (var row = max(0, centre_row - radius); row <= min(world.rows - 1, centre_row + radius); row++)
        for (var col = max(0, centre_col - radius); col <= min(world.columns - 1, centre_col + radius); col++)
        {
            if (sqr(col - centre_col) + sqr(row - centre_row) > radius * radius) continue;
            var i = row * world.columns + col;
            if (world.explored[i]) continue;
            world.explored[i] = true;
            world.explored_count++;
            minimap_tile_changed(world.tilemap, col, row);
        }
}

/// Map markers for the survival room (same shape as minimap_landmarks entries).
function wild_minimap_landmarks(_map)
{
    var result = [];
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return result;
    var world = global.wild_world;
    array_push(result, { col: world.spawn_x / tilemap_get_tile_width(_map), row: world.spawn_y / tilemap_get_tile_height(_map),
        kind: "camp", name: "시작의 캠프", colour: make_color_rgb(255, 150, 64) });
    return result;
}

// ---- Survival map UI ------------------------------------------------------
// The farm keeps the original minimap. In rm_survival, scr_minimap hands drawing to
// wild_map_draw and asks wild_map_layout for its window, so zoom, drag, Space and ESC
// from minimap_step keep working with the new frame.

function wild_map_palette()
{
    static colours = {
        wood_dark: make_color_rgb(38, 26, 19),
        wood: make_color_rgb(70, 48, 33),
        wood_light: make_color_rgb(102, 72, 47),
        gold: make_color_rgb(219, 174, 94),
        gold_dark: make_color_rgb(132, 93, 47),
        cream: make_color_rgb(255, 238, 200),
        ink: make_color_rgb(20, 15, 12),
        ribbon: make_color_rgb(132, 50, 40),
        ribbon_dark: make_color_rgb(82, 28, 24),
        needle: make_color_rgb(214, 72, 58)
    };
    return colours;
}

function wild_map_layout()
{
    var m = global.minimap;
    var gui_w = display_get_gui_width();
    var gui_h = display_get_gui_height();
    var scale = min(gui_w / 960, gui_h / 540);
    if (!m.expanded)
    {
        // Small map: 60x60 tiles around the hero, whole screen pixels per tile.
        // 오른쪽 위에 둡니다 (왼쪽 위는 상태 바 HUD). 농장에선 시계·골드 패널 바로 아래.
        var dot = max(1, floor(2 * scale));
        var size = 60 * dot;
        var frame = max(4, round(6 * scale));
        var left = gui_w - round(14 * scale) - frame - size;
        var top = round(14 * scale) + frame;
        return { left: left, top: top, size: size, w: size, h: size, dot: dot, scale: scale, frame: frame,
            radius: size / 2, cx: left + size / 2, cy: top + size / 2, rect: true };
    }
    // Big map: a framed sheet that fills the screen, with room for the title ribbon.
    var frame = max(8, round(12 * scale));
    var left = round(34 * scale) + frame;
    var top = round(52 * scale) + frame;
    var w = gui_w - left * 2;
    var h = gui_h - top - round(22 * scale) - frame;
    var base_dot = max(1, floor(min(w, h) / 180));
    return { left: left, top: top, size: max(w, h), w: w, h: h, dot: base_dot * (1 + m.zoom), scale: scale,
        frame: frame, radius: min(w, h) / 2, cx: left + w / 2, cy: top + h / 2, rect: true };
}

/// The hero's feet in tile units (fractional).
function wild_map_hero_cell(_hero)
{
    var feet = _hero.y + (sprite_get_bbox_bottom(_hero.sprite_index) - sprite_get_yoffset(_hero.sprite_index)) * _hero.image_yscale;
    // 농장은 지형 타일맵 좌표를 그대로 씁니다.
    if (room != rm_survival)
    {
        var map = global.minimap.map;
        return { col: (_hero.x - tilemap_get_x(map)) / tilemap_get_tile_width(map),
            row: (feet - tilemap_get_y(map)) / tilemap_get_tile_height(map) };
    }
    var world = global.wild_world;
    return { col: _hero.x / world.tile_size, row: feet / world.tile_size };
}

/// Draws the map contents into minimap.view_surface. Returns what hover tests need.
function wild_map_render(_hero, _view)
{
    var m = global.minimap;
    var cell = wild_map_hero_cell(_hero);
    var centre_col = m.expanded ? m.centre_col : cell.col;
    var centre_row = m.expanded ? m.centre_row : cell.row;
    var offset_x = round(_view.w / 2 - centre_col * _view.dot);
    var offset_y = round(_view.h / 2 - centre_row * _view.dot);

    if (surface_exists(m.view_surface) && (surface_get_width(m.view_surface) != _view.w
        || surface_get_height(m.view_surface) != _view.h)) surface_free(m.view_surface);
    if (!surface_exists(m.view_surface)) m.view_surface = surface_create(_view.w, _view.h);
    var old_scissor = gpu_get_scissor();
    if (!surface_exists(m.view_surface) || !surface_set_target(m.view_surface)) return undefined;
    gpu_set_scissor(0, 0, _view.w, _view.h);
    draw_clear_alpha(room == rm_survival ? wild_minimap_unexplored() : m.blank, 1);
    draw_set_alpha(1);
    draw_set_color(c_white);
    gpu_set_texfilter(false);
    draw_surface_ext(m.surface, offset_x, offset_y, _view.dot, _view.dot, 0, c_white, 1);

    // Faint chunk grid every 16 tiles, like a surveyor's sheet.
    if (_view.dot >= 2)
    {
        var spacing = 16 * _view.dot;
        draw_set_color(c_black);
        draw_set_alpha(_view.dot >= 4 ? 0.12 : 0.07);
        var grid_x = ((offset_x mod spacing) + spacing) mod spacing;
        var grid_y = ((offset_y mod spacing) + spacing) mod spacing;
        for (var xx = grid_x; xx < _view.w; xx += spacing) draw_line(xx, 0, xx, _view.h);
        for (var yy = grid_y; yy < _view.h; yy += spacing) draw_line(0, yy, _view.w, yy);
        draw_set_alpha(1);
    }

    var landmarks = minimap_landmarks();
    var marker = max(3, round((m.expanded ? 5 : 3.5) * _view.scale));
    for (var i = 0; i < array_length(landmarks); i++)
    {
        var mark = landmarks[i];
        var mx = round(offset_x + mark.col * _view.dot);
        var my = round(offset_y + mark.row * _view.dot);
        wild_map_draw_marker(mx, my, marker, mark);
    }

    var px = round(offset_x + cell.col * _view.dot);
    var py = round(offset_y + cell.row * _view.dot);
    wild_map_draw_player(px, py, _hero.facing, max(4, round((m.expanded ? 7 : 5) * _view.scale)));

    surface_reset_target();
    gpu_set_scissor(old_scissor);
    return { offset_x: offset_x, offset_y: offset_y, landmarks: landmarks, marker: marker };
}

function wild_map_draw_marker(_x, _y, _size, _mark)
{
    var pal = wild_map_palette();
    if (_mark.kind == "camp")
    {
        // Campfire: dark ring, flame, pale core.
        draw_set_color(pal.ink);
        draw_circle(_x, _y, _size + 2, false);
        draw_set_color(_mark.colour);
        draw_circle(_x, _y, _size, false);
        draw_set_color(pal.cream);
        draw_circle(_x, _y - _size * 0.15, max(1, _size * 0.4), false);
        return;
    }
    if (_mark.kind == "wild_restaurant")
    {
        // 야생 식당 (scr_restaurant): 지붕 있는 작은 집. 건설 전에는 흐린 색입니다.
        draw_set_color(pal.ink);
        draw_rectangle(_x - _size - 2, _y - _size * 0.4 - 1, _x + _size + 2, _y + _size + 2, false);
        draw_triangle(_x - _size - 3, _y - _size * 0.4, _x + _size + 3, _y - _size * 0.4, _x, _y - _size * 1.5 - 2, false);
        draw_set_color(_mark.colour);
        draw_rectangle(_x - _size, _y - _size * 0.4, _x + _size, _y + _size, false);
        draw_triangle(_x - _size - 1, _y - _size * 0.4, _x + _size + 1, _y - _size * 0.4, _x, _y - _size * 1.5, false);
        draw_set_color(pal.ink);
        draw_rectangle(_x - max(1, _size * 0.3), _y + _size * 0.1, _x + max(1, _size * 0.3), _y + _size, false);
        return;
    }
    // Any other point of interest: a gold-rimmed diamond in its own colour.
    draw_set_color(pal.ink);
    draw_triangle(_x, _y - _size - 2, _x + _size + 2, _y, _x - _size - 2, _y, false);
    draw_triangle(_x, _y + _size + 2, _x + _size + 2, _y, _x - _size - 2, _y, false);
    draw_set_color(_mark.colour);
    draw_triangle(_x, _y - _size, _x + _size, _y, _x - _size, _y, false);
    draw_triangle(_x, _y + _size, _x + _size, _y, _x - _size, _y, false);
}

/// Arrow pointing the way the hero faces, with a soft pulse around it.
function wild_map_draw_player(_x, _y, _facing, _size)
{
    var pal = wild_map_palette();
    var angle = 270;
    if (_facing == HeroFacing.Up) angle = 90;
    else if (_facing == HeroFacing.Right) angle = 0;
    else if (_facing == HeroFacing.Left) angle = 180;

    var pulse = (current_time mod 1400) / 1400;
    draw_set_alpha(0.55 * (1 - pulse));
    draw_set_color(pal.cream);
    draw_circle(_x, _y, _size * (1 + pulse * 1.2), true);
    draw_circle(_x, _y, _size * (1 + pulse * 1.2) + 1, true);
    draw_set_alpha(1);

    for (var pass = 0; pass < 2; pass++)
    {
        var r = pass == 0 ? _size + 2 : _size;
        draw_set_color(pass == 0 ? pal.ink : make_color_rgb(255, 228, 120));
        var tip_x = _x + lengthdir_x(r, angle);
        var tip_y = _y + lengthdir_y(r, angle);
        var left_x = _x + lengthdir_x(r * 0.85, angle + 140);
        var left_y = _y + lengthdir_y(r * 0.85, angle + 140);
        var right_x = _x + lengthdir_x(r * 0.85, angle - 140);
        var right_y = _y + lengthdir_y(r * 0.85, angle - 140);
        var back_x = _x + lengthdir_x(r * 0.3, angle + 180);
        var back_y = _y + lengthdir_y(r * 0.3, angle + 180);
        draw_triangle(tip_x, tip_y, left_x, left_y, back_x, back_y, false);
        draw_triangle(tip_x, tip_y, right_x, right_y, back_x, back_y, false);
    }
}

/// Wooden frame with a double gold trim and corner studs around (_x1,_y1)-(_x2,_y2).
function wild_map_draw_frame(_x1, _y1, _x2, _y2, _thick)
{
    var pal = wild_map_palette();
    var shadow = max(2, round(_thick * 0.5));
    draw_set_alpha(0.45);
    draw_set_color(c_black);
    draw_rectangle(_x1 - _thick + shadow, _y1 - _thick + shadow, _x2 + _thick + shadow, _y2 + _thick + shadow, false);
    draw_set_alpha(1);
    draw_set_color(pal.wood_dark);
    draw_rectangle(_x1 - _thick, _y1 - _thick, _x2 + _thick, _y2 + _thick, false);
    draw_set_color(pal.wood);
    draw_rectangle(_x1 - _thick + 1, _y1 - _thick + 1, _x2 + _thick - 1, _y2 + _thick - 1, false);
    // Lighter top edge of the board.
    draw_set_color(pal.wood_light);
    draw_rectangle(_x1 - _thick + 1, _y1 - _thick + 1, _x2 + _thick - 1, _y1 - _thick + max(1, _thick div 4), false);
    var trim = max(1, _thick div 3);
    draw_set_color(pal.gold_dark);
    draw_rectangle(_x1 - trim - 1, _y1 - trim - 1, _x2 + trim + 1, _y2 + trim + 1, true);
    draw_set_color(pal.gold);
    draw_rectangle(_x1 - trim, _y1 - trim, _x2 + trim, _y2 + trim, true);
    draw_set_color(pal.ink);
    draw_rectangle(_x1 - 1, _y1 - 1, _x2 + 1, _y2 + 1, true);
    // Corner studs.
    var stud = max(2, round(_thick * 0.45));
    var cx = [_x1 - _thick * 0.5, _x2 + _thick * 0.5, _x1 - _thick * 0.5, _x2 + _thick * 0.5];
    var cy = [_y1 - _thick * 0.5, _y1 - _thick * 0.5, _y2 + _thick * 0.5, _y2 + _thick * 0.5];
    for (var i = 0; i < 4; i++)
    {
        draw_set_color(pal.ink);
        draw_rectangle(cx[i] - stud - 1, cy[i] - stud - 1, cx[i] + stud + 1, cy[i] + stud + 1, false);
        draw_set_color(pal.gold);
        draw_rectangle(cx[i] - stud, cy[i] - stud, cx[i] + stud, cy[i] + stud, false);
        draw_set_color(pal.gold_dark);
        draw_rectangle(cx[i] - stud div 2, cy[i] - stud div 2, cx[i] + stud div 2, cy[i] + stud div 2, false);
    }
}

/// Darkens the inner edge of the map so it sits inside the frame.
function wild_map_draw_vignette(_x1, _y1, _x2, _y2, _width)
{
    var a = 0.45;
    draw_primitive_begin(pr_trianglelist);
    // top
    draw_vertex_colour(_x1, _y1, c_black, a); draw_vertex_colour(_x2, _y1, c_black, a); draw_vertex_colour(_x1, _y1 + _width, c_black, 0);
    draw_vertex_colour(_x2, _y1, c_black, a); draw_vertex_colour(_x2, _y1 + _width, c_black, 0); draw_vertex_colour(_x1, _y1 + _width, c_black, 0);
    // bottom
    draw_vertex_colour(_x1, _y2, c_black, a); draw_vertex_colour(_x2, _y2, c_black, a); draw_vertex_colour(_x1, _y2 - _width, c_black, 0);
    draw_vertex_colour(_x2, _y2, c_black, a); draw_vertex_colour(_x2, _y2 - _width, c_black, 0); draw_vertex_colour(_x1, _y2 - _width, c_black, 0);
    // left
    draw_vertex_colour(_x1, _y1, c_black, a); draw_vertex_colour(_x1, _y2, c_black, a); draw_vertex_colour(_x1 + _width, _y1, c_black, 0);
    draw_vertex_colour(_x1, _y2, c_black, a); draw_vertex_colour(_x1 + _width, _y2, c_black, 0); draw_vertex_colour(_x1 + _width, _y1, c_black, 0);
    // right
    draw_vertex_colour(_x2, _y1, c_black, a); draw_vertex_colour(_x2, _y2, c_black, a); draw_vertex_colour(_x2 - _width, _y1, c_black, 0);
    draw_vertex_colour(_x2, _y2, c_black, a); draw_vertex_colour(_x2 - _width, _y2, c_black, 0); draw_vertex_colour(_x2 - _width, _y1, c_black, 0);
    draw_primitive_end();
}

function wild_map_text(_x, _y, _text, _scale, _colour)
{
    var offset = max(1, _scale);
    draw_set_color(wild_map_palette().ink);
    draw_text_transformed(_x + offset, _y + offset, _text, _scale, _scale, 0);
    draw_set_color(_colour);
    draw_text_transformed(_x, _y, _text, _scale, _scale, 0);
}

/// Red ribbon banner centred on (_cx,_cy) carrying _text.
function wild_map_draw_ribbon(_cx, _cy, _text, _scale)
{
    var pal = wild_map_palette();
    var text_w = string_width(_text) * _scale;
    var text_h = string_height(_text) * _scale;
    var half_w = round(text_w / 2 + 14 * _scale);
    var half_h = round(text_h / 2 + 3 * _scale);
    var tail = round(10 * _scale);
    // Folded tails behind the body.
    draw_set_color(pal.ribbon_dark);
    draw_rectangle(_cx - half_w - tail, _cy - half_h + 3 * _scale, _cx - half_w + 2, _cy + half_h + 3 * _scale, false);
    draw_rectangle(_cx + half_w - 2, _cy - half_h + 3 * _scale, _cx + half_w + tail, _cy + half_h + 3 * _scale, false);
    draw_set_color(c_black);
    draw_triangle(_cx - half_w - tail, _cy - half_h + 3 * _scale, _cx - half_w - tail, _cy + half_h + 3 * _scale,
        _cx - half_w - tail + tail * 0.6, _cy + 3 * _scale, false);
    draw_triangle(_cx + half_w + tail, _cy - half_h + 3 * _scale, _cx + half_w + tail, _cy + half_h + 3 * _scale,
        _cx + half_w + tail - tail * 0.6, _cy + 3 * _scale, false);
    // Body.
    draw_set_color(pal.ink);
    draw_rectangle(_cx - half_w - 1, _cy - half_h - 1, _cx + half_w + 1, _cy + half_h + 1, false);
    draw_set_color(pal.ribbon);
    draw_rectangle(_cx - half_w, _cy - half_h, _cx + half_w, _cy + half_h, false);
    draw_set_color(pal.gold);
    draw_line(_cx - half_w + 2, _cy - half_h + 2, _cx + half_w - 2, _cy - half_h + 2);
    draw_line(_cx - half_w + 2, _cy + half_h - 2, _cx + half_w - 2, _cy + half_h - 2);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    wild_map_text(_cx, _cy, _text, _scale, pal.cream);
}

/// Compass rose with a red north needle.
function wild_map_draw_compass(_cx, _cy, _r, _scale)
{
    var pal = wild_map_palette();
    draw_set_color(pal.ink);
    draw_circle(_cx, _cy, _r + 2, false);
    draw_set_color(pal.wood_dark);
    draw_circle(_cx, _cy, _r, false);
    draw_set_color(pal.gold);
    draw_circle(_cx, _cy, _r, true);
    draw_circle(_cx, _cy, _r - 1, true);
    var needle = _r * 0.72;
    var waist = _r * 0.2;
    draw_set_color(pal.needle);
    draw_triangle(_cx, _cy - needle, _cx - waist, _cy, _cx + waist, _cy, false);
    draw_set_color(pal.cream);
    draw_triangle(_cx, _cy + needle, _cx - waist, _cy, _cx + waist, _cy, false);
    draw_set_color(pal.gold_dark);
    draw_triangle(_cx - needle, _cy, _cx, _cy - waist, _cx, _cy + waist, false);
    draw_triangle(_cx + needle, _cy, _cx, _cy - waist, _cx, _cy + waist, false);
    draw_set_color(pal.gold);
    draw_circle(_cx, _cy, max(1, waist * 0.5), false);
    draw_set_halign(fa_center);
    draw_set_valign(fa_bottom);
    wild_map_text(_cx, _cy - _r - 2, "N", max(1, floor(_scale)), pal.cream);
}

/// Small wooden plate with text, anchored by its top-left corner. Returns its width.
function wild_map_draw_plate(_x, _y, _text, _scale)
{
    var pal = wild_map_palette();
    var pad = round(6 * _scale);
    var w = string_width(_text) * _scale + pad * 2;
    var h = string_height(_text) * _scale + pad;
    draw_set_color(pal.ink);
    draw_rectangle(_x - 1, _y - 1, _x + w + 1, _y + h + 1, false);
    draw_set_color(pal.wood);
    draw_rectangle(_x, _y, _x + w, _y + h, false);
    draw_set_color(pal.gold_dark);
    draw_rectangle(_x + 1, _y + 1, _x + w - 1, _y + h - 1, true);
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    wild_map_text(_x + pad, _y + h / 2, _text, _scale, pal.cream);
    return w;
}

function wild_map_draw(_controller, _hero)
{
    var farm = room != rm_survival;
    if (!farm && (!variable_global_exists("wild_world") || !is_struct(global.wild_world))) return;
    var m = global.minimap;
    var world = farm ? undefined : global.wild_world;
    var pal = wild_map_palette();
    var view = wild_map_layout();
    var info = wild_map_render(_hero, view);
    if (is_undefined(info)) return;
    // F4 청크 격자는 월드 위(지도 아래)에 깝니다 (scr_wild_veins).
    if (!farm) { draw_set_font(_controller.panel_font); wild_debug_draw_grid(_controller); }

    // Only places (camp, later bosses and portals) get a name on hover.
    m.hovered_label = undefined;
    if (m.expanded && _controller.menu_page == TitleMenuPage.Playing && !_controller.item_book_open
        && !global.developer.open && !m.dragging)
    {
        var hovered = minimap_landmark_hover(view, info.landmarks, info.offset_x, info.offset_y, info.marker, minimap_pointer());
        if (hovered != -1)
        {
            var hit = info.landmarks[hovered];
            m.hovered_label = { name: hit.name, x: view.left + info.offset_x + hit.col * view.dot,
                y: view.top + info.offset_y + hit.row * view.dot + info.marker + 5 };
        }
    }

    draw_set_font(_controller.panel_font);
    var text_scale = max(1, floor(view.scale));
    var x2 = view.left + view.w;
    var y2 = view.top + view.h;
    var biome = farm ? undefined : wild_world_biome_at(_hero.x, _hero.y);
    var biome_name = farm ? "농장" : (is_undefined(biome) ? "" : biome.name);

    if (m.expanded)
    {
        draw_set_alpha(0.72);
        draw_set_color(c_black);
        draw_rectangle(0, 0, display_get_gui_width(), display_get_gui_height(), false);
        draw_set_alpha(1);
        wild_map_draw_frame(view.left, view.top, x2, y2, view.frame);
        draw_set_color(c_white);
        draw_surface(m.view_surface, view.left, view.top);
        wild_map_draw_vignette(view.left, view.top, x2, y2, round(26 * view.scale));
        draw_set_color(pal.ink);
        draw_rectangle(view.left, view.top, x2, y2, true);

        wild_map_draw_ribbon(view.cx, view.top - view.frame - round(14 * view.scale), farm ? "농장 지도" : "야생 지도", text_scale);

        var compass_r = round(22 * view.scale);
        wild_map_draw_compass(x2 - compass_r - round(14 * view.scale), view.top + compass_r + round(22 * view.scale), compass_r, view.scale);

        // Bottom-left: where you are. Bottom-right: how much is explored.
        var cell = wild_map_hero_cell(_hero);
        var coord_x = farm ? floor(cell.col) : floor(cell.col - world.center_col);
        var coord_y = farm ? floor(cell.row) : floor(world.center_row - cell.row);
        var plate_y = y2 - round(10 * view.scale) - (string_height("가") * text_scale + round(6 * view.scale));
        var place = biome_name == "" ? "" : biome_name + "  ";
        wild_map_draw_plate(view.left + round(10 * view.scale), plate_y,
            place + "X " + string(coord_x) + "  Y " + string(coord_y), text_scale);

        // 농장은 탐험 개념이 없으니 확대 배율만 보여 줍니다.
        var label = farm ? "확대 x" + string(m.zoom + 1)
            : "탐험 " + string_format(world.explored_count / max(1, world.columns * world.rows) * 100, 0, 1) + "%";
        var label_w = string_width(label) * text_scale + round(12 * view.scale);
        wild_map_draw_plate(x2 - round(10 * view.scale) - label_w, plate_y, label, text_scale);

        // Zoom pips above the explore plate.
        var pip = max(2, round(3 * view.scale));
        for (var z = 0; z <= 5; z++)
        {
            var pip_x = x2 - round(10 * view.scale) - (5 - z) * (pip * 2 + 3) - pip;
            var pip_y = plate_y - pip * 2 - 3;
            draw_set_color(pal.ink);
            draw_rectangle(pip_x - pip - 1, pip_y - pip - 1, pip_x + pip + 1, pip_y + pip + 1, false);
            draw_set_color(z <= m.zoom ? pal.gold : pal.wood);
            draw_rectangle(pip_x - pip, pip_y - pip, pip_x + pip, pip_y + pip, false);
        }
    }
    else
    {
        wild_map_draw_frame(view.left, view.top, x2, y2, view.frame);
        draw_set_color(c_white);
        draw_surface(m.view_surface, view.left, view.top);
        wild_map_draw_vignette(view.left, view.top, x2, y2, round(10 * view.scale));
        draw_set_color(pal.ink);
        draw_rectangle(view.left, view.top, x2, y2, true);


        var below_y = y2 + view.frame + round(2 * view.scale);
        if (biome_name != "")
        {
            wild_map_draw_ribbon(view.cx, y2 + view.frame + round(10 * view.scale), biome_name, text_scale);
            below_y = y2 + view.frame + round(10 * view.scale) + round(string_height("가") * text_scale / 2 + 3 * text_scale) + round(8 * view.scale);
        }
        // F3: 미니맵 밑에 좌표 (scr_wild_veins)
        if (!farm) wild_debug_draw_coords(view, _hero, below_y, text_scale);
    }
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    minimap_draw_tooltip(_controller, view);
}
