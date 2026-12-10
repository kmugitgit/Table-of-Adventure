/// Walls, floor sides and the extra ground families of rm_survival (Core Keeper style height).
///
/// Height has three steps: WALL (raised) > FLOOR (walkable) > LOW (liquids, later dug pits).
/// - A wall stands one tile tall. Its cell blocks walking. The wall is drawn raised: its TOP is
///   drawn one cell higher (over the cell north of it), and the bottom wall cell of a column
///   shows the WALL SIDE in its own cell. A vertical run of wall cells in one column is sorted
///   as one piece, by the bottom edge of its lowest cell: the hero is drawn behind the whole
///   run when standing behind or beside it, and in front of it when standing south of it.
/// - Low cells (water) under a floor cell show the FLOOR SIDE of that floor, up to
///   wild_family_side_rows() rows deep, on the ground under every object.
///
/// Art: one sprite and tileset per material, 144 x 208 px (see wild_sheet_tile()):
///   spr_grass_tile -> ts_grass, spr_dirt_tile -> ts_dirt, spr_stone_tile -> ts_stone
///   first column empty; in the other 8 columns, cells in slot order (full tile first):
///   cells 0-46 floor and wall top (47-tile autotile, same art), 48 the side tile
/// Grass, dirt and stone floors are drawn from their tilesets. Water: the ts_all water tile stays
/// in "Tiles" (water collision and fishing read it), a dirt bed covers it in the floor layer,
/// the floor sides go over the bed, and the see-through water of ts_water (spr_water_tile) goes
/// on top in its own layer, so the bed and the sides show through it.

// Families beyond the ts_all ones (0-5). WILD_GRASS, WILD_DIRT, WILD_WATER are in scr_wild_biomes.
#macro WILD_STONE 6         // stone floor, walkable
#macro WILD_WALL_STONE 7    // stone wall
#macro WILD_WALL_DIRT 8     // dirt wall
#macro WILD_WALL_GRASS 9    // grass wall
#macro WILD_FAMILY_COUNT 10

// Materials; each has its own tileset (wild_material_tilesets()).
#macro WILD_MAT_NONE -1
#macro WILD_MAT_GRASS 0
#macro WILD_MAT_DIRT 1
#macro WILD_MAT_STONE 2
#macro WILD_MAT_COUNT 3

// Parts of a material tileset.
#macro WILD_PART_FLOOR 0
#macro WILD_PART_WALL_TOP 1
#macro WILD_PART_FLOOR_SIDE 2
#macro WILD_PART_WALL_SIDE 3

// Side strip frames (columns 0-3 of a side row).
#macro WILD_STRIP_LEFT 0
#macro WILD_STRIP_MIDDLE 1
#macro WILD_STRIP_RIGHT 2
#macro WILD_STRIP_SINGLE 3
#macro WILD_SHADER_COLUMNS 64   // visible columns sh_wild_wall gets strip ends for

// Wall layer height in rows. A run of walls is sorted in pieces of this many rows minus one
// (one row is left for the top of its highest cell). 2: every wall cell is sorted on its own
// row, so a tree or the hero beside a tall wall is only covered by the wall cells in front.
#macro WILD_WALL_SORT_ROWS 2

// Water depth gradient: pieces per tile side (4 px each), tint levels in ts_water_depth, and the
// depth in tiles from the shore that gets the darkest level.
#macro WILD_WATER_SUB 4
#macro WILD_WATER_LEVELS 12
#macro WILD_WATER_DEEP 5

// world.wall_map values.
#macro WILD_EDGE_NONE 0
#macro WILD_EDGE_WALL 1         // wall cell: blocks
#macro WILD_EDGE_UNDER_TOP 2    // floor cell covered by the raised top of the wall south of it
#macro WILD_EDGE_FLOOR_SIDE 3   // low cell (water) showing a floor side; the water itself blocks

/// Tileset of each material, in WILD_MAT_* order. Add a material: new sprite + tileset here.
function wild_material_tilesets()
{
    static t = [ts_grass, ts_dirt, ts_stone];
    return t;
}

/// One tilemap per material on layer _layer, all at (_x, _y) and _w x _h tiles.
function wild_material_tilemaps(_layer, _x, _y, _w, _h)
{
    var sets = wild_material_tilesets();
    var maps = array_create(WILD_MAT_COUNT, -1);
    for (var m = 0; m < WILD_MAT_COUNT; m++) maps[m] = layer_tilemap_create(_layer, _x, _y, sets[m], _w, _h);
    return maps;
}

/// Puts _tile of _material in one cell of a material tilemap set and empties that cell in the
/// others. _material WILD_MAT_NONE empties the cell everywhere.
function wild_material_set(_maps, _material, _tile, _col, _row)
{
    for (var m = 0; m < WILD_MAT_COUNT; m++) tilemap_set(_maps[m], m == _material ? _tile : 0, _col, _row);
}

/// Tile number of cell _n of a tile sheet. Every tile sprite (spr_grass_tile, spr_dirt_tile,
/// spr_stone_tile, spr_water_tile) is 9 tiles wide: the first column stays empty (tile 0 is
/// always empty in GameMaker) and the art fills the other 8 columns, cell 0 at the top left.
function wild_sheet_tile(_n)
{
    return (_n div 8) * 9 + (_n mod 8) + 1;
}

/// Tile number inside a material tileset. For WILD_PART_FLOOR and WILD_PART_WALL_TOP, _k is the
/// autotile slot (0-46, from global.terrain_autotile_lookup, full tile first); the sides are one
/// tile. Sheet cells: 0-46 floor and wall top, 48 side (one per floor side row and wall side).
function wild_tile(_part, _k, _row = 0)
{
    switch (_part)
    {
        case WILD_PART_FLOOR: return wild_sheet_tile(_k);
        case WILD_PART_WALL_TOP: return wild_sheet_tile(_k);   // same art as the floor
        case WILD_PART_FLOOR_SIDE: return wild_sheet_tile(48);
        case WILD_PART_WALL_SIDE: return wild_sheet_tile(48);
    }
    return 0;
}

/// Side strip frame from whether the cells left and right continue the same strip.
function wild_strip(_left, _right)
{
    return _left && _right ? WILD_STRIP_MIDDLE
        : (_right ? WILD_STRIP_LEFT : (_left ? WILD_STRIP_RIGHT : WILD_STRIP_SINGLE));
}

/// 47-tile mask of a cell: neighbours whose _table value equals this cell's (N=1, NE=2, E=4,
/// SE=8, S=16, SW=32, W=64, NW=128). Outside the map counts as the same, so the map edge has
/// no frame. Corners only count when both sides next to them do.
/// With _walls_join, a wall cell never counts as the same, so a floor shows its edge all round
/// a wall; behind it the edge sits in the cell under the raised top.
function wild_autotile_mask(_fam, _table, _columns, _rows, _col, _row, _walls_join = false, _priority = false)
{
    var i = _row * _columns + _col;
    var f = _table[_fam[i]];
    var wall_mat = wild_family_wall_material();
    var has_n = _row > 0;
    var has_s = _row < _rows - 1;
    var has_w = _col > 0;
    var has_e = _col < _columns - 1;
    var north = !has_n || wild_autotile_same(_fam, _table, wall_mat, i - _columns, f, _walls_join, _priority, _columns);
    var south = !has_s || wild_autotile_same(_fam, _table, wall_mat, i + _columns, f, _walls_join, _priority, _columns);
    var west = !has_w || wild_autotile_same(_fam, _table, wall_mat, i - 1, f, _walls_join, _priority, _columns);
    var east = !has_e || wild_autotile_same(_fam, _table, wall_mat, i + 1, f, _walls_join, _priority, _columns);
    var mask = (north ? 1 : 0) | (east ? 4 : 0) | (south ? 16 : 0) | (west ? 64 : 0);
    if (north && east && (!has_n || !has_e || wild_autotile_same(_fam, _table, wall_mat, i - _columns + 1, f, _walls_join, _priority, _columns))) mask |= 2;
    if (east && south && (!has_s || !has_e || wild_autotile_same(_fam, _table, wall_mat, i + _columns + 1, f, _walls_join, _priority, _columns))) mask |= 8;
    if (south && west && (!has_s || !has_w || wild_autotile_same(_fam, _table, wall_mat, i + _columns - 1, f, _walls_join, _priority, _columns))) mask |= 32;
    if (west && north && (!has_n || !has_w || wild_autotile_same(_fam, _table, wall_mat, i - _columns - 1, f, _walls_join, _priority, _columns))) mask |= 128;
    return mask;
}

/// True when cell _j joins a cell whose _table value is _f (see wild_autotile_mask).
/// _priority: compare floor priorities instead of equality (not used for now).
function wild_autotile_same(_fam, _table, _wall_mat, _j, _f, _walls_join, _priority, _columns)
{
    var fj = _fam[_j];
    // A floor never joins a wall cell, so it shows its edge all round the wall: below, beside,
    // and behind it in the cell under the raised top (the cell above that stays a full floor).
    if (_walls_join && _wall_mat[fj] != WILD_MAT_NONE) return false;
    if (_priority) return _table[fj] >= _f;
    return _table[fj] == _f;
}

// ---- Family tables (index = family value) ------------------------------------------

/// ts_all family drawn into the "Tiles" layer under each family (its full square tile).
/// Stone floor and stone walls sit on dirt; the stone floor tile covers it.
function wild_family_ts_all()
{
    static t = [WILD_GRASS, WILD_DIRT, 2, WILD_WATER, 4, 5, WILD_DIRT, WILD_DIRT, WILD_DIRT, WILD_GRASS];
    return t;
}

/// Material whose own floor tile covers the cell, or WILD_MAT_NONE when the ts_all tile is
/// shown. Walls stand on the floor of their own material; water lies on a dirt bed.
function wild_family_wild_floor()
{
    static t = [WILD_MAT_GRASS, WILD_MAT_DIRT, -1, WILD_MAT_DIRT, -1, -1, WILD_MAT_STONE, WILD_MAT_STONE,
        WILD_MAT_DIRT, WILD_MAT_GRASS];
    return t;
}

/// Material of a wall family, or WILD_MAT_NONE for anything that is not a wall.
function wild_family_wall_material()
{
    static t = [-1, -1, -1, -1, -1, -1, -1, WILD_MAT_STONE, WILD_MAT_DIRT, WILD_MAT_GRASS];
    return t;
}

/// Material of a walkable floor family (for its floor side), WILD_MAT_NONE for liquids and walls.
function wild_family_floor_material()
{
    static t = [WILD_MAT_GRASS, WILD_MAT_DIRT, WILD_MAT_DIRT, -1, WILD_MAT_DIRT, WILD_MAT_DIRT,
        WILD_MAT_STONE, -1, -1, -1];
    return t;
}

/// Floor autotile groups: each floor material joins only itself, so every material shows its own
/// edge where it meets another. The water bed is its own group, so land shows its edge to water.
function wild_family_floor_join()
{
    static t = [WILD_MAT_GRASS, WILD_MAT_DIRT, -1, 10, -1, -1, WILD_MAT_STONE, WILD_MAT_STONE,
        WILD_MAT_DIRT, WILD_MAT_GRASS];
    return t;
}

/// 1 for liquid water, 0 for everything else (for the water autotile).
function wild_family_water()
{
    static t = [0, 0, 0, 1, 0, 0, 0, 0, 0, 0];
    return t;
}

/// How many rows of floor side a low family shows under a floor edge (0 = not low).
/// Water shows the first row only; dug pits can show all 3 later.
function wild_family_side_rows()
{
    static t = [0, 0, 0, 1, 0, 0, 0, 0, 0, 0];
    return t;
}

/// Wall family of each floor material, for placing walls: wild_wall_of_material(WILD_MAT_DIRT).
function wild_wall_of_material(_material)
{
    static t = [WILD_WALL_GRASS, WILD_WALL_DIRT, WILD_WALL_STONE];
    return _material >= 0 && _material < WILD_MAT_COUNT ? t[_material] : -1;
}

function wild_wall_settings()
{
    return {
        // Cellular automaton that rounds off generated rock: [wall family, its floor family].
        ca_pairs: [[WILD_WALL_STONE, WILD_STONE]],
        ca_passes: 3,
        ca_birth: 5,           // a floor cell with this many wall neighbours (of 8) becomes wall
        ca_survive: 4,         // a wall cell with fewer wall neighbours than this becomes floor
        // Chance of each material for a rock clump (wall plus the stone floor around it),
        // in WILD_MAT_* order: grass, dirt, stone. The whole clump gets one material.
        clump_weights: [1, 1, 1],
        layer_floor_depth: 99, // material floors: right above the "Tiles" layer (depth 100)
        layer_side_depth: 98,  // floor sides: above the floors, below every instance
        layer_foot_depth: 97,  // wall sides carried on into the water cell below them
        layer_depth_depth: 96, // blue water depth gradient, over the bed and the bank
        layer_water_depth: 95, // see-through water: over the gradient
        layer_shore_depth: 94, // land just south of water, drawn again over the lowered water
        layer_contact_shadow_depth: 93, // floor shadow along walls: over the floor, sides and shore
        contact_shadow_below: 0.3,      // alpha at the wall foot, fading out over 5 px
        contact_shadow_beside: 0.3,     // alpha next to a wall's left / right, fading over 5 px
        wall_top_shade: 0.28, // how much darker wall tops are than the floor (sh_wild_wall)
        water_drop: 8          // pixels the water surface (tint + water) sits lower than the land
        // The depth tint itself is spr_water_depth: tiles 1-4 are 1, 2, 3 and 4+ tiles from the
        // shore (see-through blue, darker further out). Repaint it to change the bands.
    };
}

// ---- Clump materials --------------------------------------------------------------

/// Gives every rock clump one material, after the cellular automaton. A clump is a group of
/// stone walls and stone floor touching each other (8 directions). Clumps with a wall become
/// grass, dirt or stone (clump_weights): walls turn into that wall, the stone floor around them
/// into that floor. Stone floor patches with no wall stay stone. Same seed, same materials.
function wild_wall_assign_materials(_world, _settings)
{
    var fam = _world.family_map;
    var columns = _world.columns;
    var rows = _world.rows;
    var count = columns * rows;
    var seen = array_create(count, false);
    var stack = array_create(1024, 0);
    var cells = array_create(1024, 0);
    var floor_of = [WILD_GRASS, WILD_DIRT, WILD_STONE];
    var weights = _settings.clump_weights;
    var total = 0;
    for (var m = 0; m < WILD_MAT_COUNT; m++) total += weights[m];
    random_set_seed(_world.seed + 4241);
    for (var start = 0; start < count; start++)
    {
        if (seen[start]) continue;
        var f0 = fam[start];
        if (f0 != WILD_WALL_STONE && f0 != WILD_STONE) continue;
        // Flood fill the clump.
        var top = 0;
        var n = 0;
        var has_wall = false;
        var in_vein = false;   // 광맥에 닿은 덩어리는 항상 돌 재질입니다 (scr_wild_veins)
        stack[top++] = start;
        seen[start] = true;
        while (top > 0)
        {
            var i = stack[--top];
            cells[n++] = i;
            if (fam[i] == WILD_WALL_STONE) has_wall = true;
            if (variable_struct_exists(_world, "vein_map") && _world.vein_map[i]) in_vein = true;
            var col = i mod columns;
            var row = i div columns;
            for (var dy = -1; dy <= 1; dy++)
            {
                var ny = row + dy;
                if (ny < 0 || ny >= rows) continue;
                for (var dx = -1; dx <= 1; dx++)
                {
                    var nx = col + dx;
                    if (nx < 0 || nx >= columns || (dx == 0 && dy == 0)) continue;
                    var j = ny * columns + nx;
                    if (seen[j]) continue;
                    var fj = fam[j];
                    if (fj != WILD_WALL_STONE && fj != WILD_STONE) continue;
                    seen[j] = true;
                    stack[top++] = j;
                }
            }
        }
        if (!has_wall || in_vein) continue;
        // Pick the clump's material.
        var roll = random(total);
        var mat = WILD_MAT_COUNT - 1;
        for (var w = 0; w < WILD_MAT_COUNT; w++)
        {
            if (roll < weights[w]) { mat = w; break; }
            roll -= weights[w];
        }
        if (mat == WILD_MAT_STONE) continue;
        var wall = wild_wall_of_material(mat);
        for (var k = 0; k < n; k++)
        {
            var c = cells[k];
            fam[c] = fam[c] == WILD_WALL_STONE ? wall : floor_of[mat];
        }
    }
}

// ---- Cellular automaton ----------------------------------------------------------

/// One pass over rows [_row_from, _row_to) from _source into _result. Only the wall/floor pairs
/// in ca_pairs change, so trails, ponds and the camp are never walled in: rock grows only into
/// its own stone floor, and isolated rock crumbles back into stone floor.
function wild_wall_ca_rows(_world, _source, _result, _row_from, _row_to, _settings)
{
    var columns = _world.columns;
    var birth = _settings.ca_birth;
    var survive = _settings.ca_survive;
    for (var p = 0; p < array_length(_settings.ca_pairs); p++)
    {
        var wall = _settings.ca_pairs[p][0];
        var floor_family = _settings.ca_pairs[p][1];
        for (var row = max(1, _row_from); row < min(_row_to, _world.rows - 1); row++)
        {
            for (var col = 1; col < columns - 1; col++)
            {
                var i = row * columns + col;
                var f = _source[i];
                if (f != wall && f != floor_family) continue;
                var up = i - columns;
                var down = i + columns;
                var n = (_source[up - 1] == wall) + (_source[up] == wall) + (_source[up + 1] == wall)
                    + (_source[i - 1] == wall) + (_source[i + 1] == wall)
                    + (_source[down - 1] == wall) + (_source[down] == wall) + (_source[down + 1] == wall);
                if (f == wall) _result[i] = n >= survive ? wall : floor_family;
                else _result[i] = n >= birth ? wall : floor_family;
            }
        }
    }
}

/// Edge kind of one cell from the family map (see WILD_EDGE_*).
function wild_wall_edge_of(_world, _col, _row)
{
    var fam = _world.family_map;
    var columns = _world.columns;
    var i = _row * columns + _col;
    var f = fam[i];
    var wall_mat = wild_family_wall_material();
    if (wall_mat[f] != WILD_MAT_NONE) return WILD_EDGE_WALL;
    if (_row < _world.rows - 1 && wall_mat[fam[i + columns]] != WILD_MAT_NONE) return WILD_EDGE_UNDER_TOP;
    if (wild_floor_side_row(_world, _col, _row) >= 0) return WILD_EDGE_FLOOR_SIDE;
    return WILD_EDGE_NONE;
}

/// Row (0-2) of the floor side shown in a low cell, or -1. Counts low cells upward until the
/// floor whose edge this is; deeper than the low family allows shows nothing.
function wild_floor_side_row(_world, _col, _row)
{
    var fam = _world.family_map;
    var columns = _world.columns;
    var side_rows = wild_family_side_rows();
    var floor_mat = wild_family_floor_material();
    var max_rows = side_rows[fam[_row * columns + _col]];
    for (var k = 1; k <= max_rows; k++)
    {
        if (_row - k < 0) return -1;
        var above = fam[(_row - k) * columns + _col];
        if (side_rows[above] > 0) continue;   // still in the pit / water
        return floor_mat[above] != WILD_MAT_NONE ? k - 1 : -1;
    }
    return -1;
}

/// Marks rows [_row_from, _row_to) of world.wall_map.
function wild_wall_mark_rows(_world, _row_from, _row_to)
{
    for (var row = max(0, _row_from); row < min(_row_to, _world.rows); row++)
        for (var col = 0; col < _world.columns; col++)
            _world.wall_map[row * _world.columns + col] = wild_wall_edge_of(_world, col, row);
}

/// Tile number in ts_water for autotile slot _k (same sheet layout, cells 0-46).
function wild_water_tile(_k)
{
    return wild_sheet_tile(_k);
}

/// Water depth gradient of one cell, in WILD_WATER_SUB x WILD_WATER_SUB pieces (4 px each): the
/// depth (tiles to the shore, 0 on land) is blended between cell centres, so the water darkens
/// smoothly from a light rim to a deep middle. Pieces use tiles 1-12 of ts_water_depth (light to
/// dark). Needs world.water_depth (wild_minimap_build_water); until then the cell stays clear.
function wild_water_depth_write_cell(_world, _col, _row)
{
    var columns = _world.columns;
    var rows = _world.rows;
    var sub = WILD_WATER_SUB;
    var water = _world.family_map[_row * columns + _col] == WILD_WATER
        && array_length(_world.water_depth) == columns * rows;
    for (var sy = 0; sy < sub; sy++)
    {
        for (var sx = 0; sx < sub; sx++)
        {
            var level = 0;
            if (water)
            {
                var u = _col + (sx + 0.5) / sub - 0.5;
                var v = _row + (sy + 0.5) / sub - 0.5;
                var c0 = floor(u);
                var r0 = floor(v);
                var fx = u - c0;
                var fy = v - r0;
                var upper = lerp(wild_water_depth_at(_world, c0, r0), wild_water_depth_at(_world, c0 + 1, r0), fx);
                var lower = lerp(wild_water_depth_at(_world, c0, r0 + 1), wild_water_depth_at(_world, c0 + 1, r0 + 1), fx);
                var d = lerp(upper, lower, fy);
                level = clamp(round(d / WILD_WATER_DEEP * WILD_WATER_LEVELS), 1, WILD_WATER_LEVELS);
            }
            tilemap_set(_world.depth_tilemap, level, _col * sub + sx, _row * sub + sy);
        }
    }
}

/// Tiles from cell (_col, _row) to the shore, 0 on land and outside the map.
function wild_water_depth_at(_world, _col, _row)
{
    if (_col < 0 || _row < 0 || _col >= _world.columns || _row >= _world.rows) return 0;
    return min(_world.water_depth[_row * _world.columns + _col], WILD_WATER_DEEP);
}

/// Depth gradient of the water cells in rows [_row_from, _row_to), once the depth is known
/// (the gradient layer starts empty, so land cells are skipped).
function wild_water_depth_write_rows(_world, _row_from, _row_to)
{
    var fam = _world.family_map;
    for (var row = max(0, _row_from); row < min(_row_to, _world.rows); row++)
        for (var col = 0; col < _world.columns; col++)
            if (fam[row * _world.columns + col] == WILD_WATER) wild_water_depth_write_cell(_world, col, row);
}

// ---- Layers ----------------------------------------------------------------------

/// Removes the layers of an earlier build in this room and makes the floor and side layers.
/// Wall layers are made per bottom row while the tiles are written.
function wild_wall_layers_begin(_world)
{
    var all_layers = layer_get_all();
    for (var i = 0; i < array_length(all_layers); i++)
    {
        var name = layer_get_name(all_layers[i]);
        if (string_pos("WildTop_", name) == 1 || name == "WildFloor" || name == "WildSide" || name == "WildWater"
            || name == "WildShadow" || name == "WildWaterDepth" || name == "WildShore" || name == "WildSideShade" || name == "WildWallFoot"
            || name == "WildWallShadow" || name == "WildFarmland" || name == "WildWetland")
            layer_destroy(all_layers[i]);
    }
    var settings = wild_wall_settings();
    var floor_layer = layer_create(settings.layer_floor_depth, "WildFloor");
    var side = layer_create(settings.layer_side_depth, "WildSide");
    _world.floor_tilemap = wild_material_tilemaps(floor_layer, 0, 0, _world.columns, _world.rows);
    _world.side_tilemap = wild_material_tilemaps(side, 0, 0, _world.columns, _world.rows);
    wild_wall_layer_shader(side, { mode: 1, side_y: 0, top_shade: 0, world: _world, bottom: -1 });
    // Wall sides carried on down into the water cell below them (shaded as their continuation).
    var foot = layer_create(settings.layer_foot_depth, "WildWallFoot");
    _world.foot_tilemap = wild_material_tilemaps(foot, 0, 0, _world.columns, _world.rows);
    wild_wall_layer_shader(foot, { mode: 2, side_y: 0, top_shade: 0, world: _world, bottom: -1 });
    // Water sits half a tile lower than the land: its tint and surface are moved down, the upper
    // half of the bank (floor side) in the top water row stays dry, and the land south of the
    // water is drawn again on top so the lowered water does not spill onto it.
    var drop = settings.water_drop;
    var tint = layer_create(settings.layer_depth_depth, "WildWaterDepth");
    _world.depth_tilemap = layer_tilemap_create(tint, 0, drop, ts_water_depth,
        _world.columns * WILD_WATER_SUB, _world.rows * WILD_WATER_SUB);
    var water = layer_create(settings.layer_water_depth, "WildWater");
    _world.water_tilemap = layer_tilemap_create(water, 0, drop, ts_water, _world.columns, _world.rows);
    var shore = layer_create(settings.layer_shore_depth, "WildShore");
    _world.shore_tilemap = wild_material_tilemaps(shore, 0, 0, _world.columns, _world.rows);
    _world.top_tilemaps = array_create(_world.rows, -1);
    // Soft shadow on the floor where it meets a wall (drawn by its layer script, no tiles).
    var contact = layer_create(settings.layer_contact_shadow_depth, "WildWallShadow");
    layer_script_begin(contact, method({ world: _world }, wild_wall_contact_shadow_draw));
    layer_tilemap_create(contact, 0, 0, ts_water, 1, 1);   // empty element, so the layer is never skipped
    // 경작지(가운데)와 젖은 땅(맨 위) 레이어: 바닥 위, 모든 오브젝트 아래 (scr_wild_farm).
    wild_farm_layers_begin(_world);
}

/// Layer begin script of "WildWallShadow" (bound to { world }): for the visible cells, darkens
/// the floor along the edges where it meets a wall: below a wall side, and left and right of
/// wall cells. Water cells are left alone (the wall foot covers them).
function wild_wall_contact_shadow_draw()
{
    if (event_type != ev_draw || event_number != 0) return;
    var settings = wild_wall_settings();
    var below_alpha = settings.contact_shadow_below;
    var beside_alpha = settings.contact_shadow_beside;
    var ts = world.tile_size;
    var cam = view_camera[0];
    var c0 = max(0, floor(camera_get_view_x(cam) / ts) - 1);
    var r0 = max(0, floor(camera_get_view_y(cam) / ts) - 1);
    var c1 = min(world.columns - 1, c0 + ceil(camera_get_view_width(cam) / ts) + 2);
    var r1 = min(world.rows - 1, r0 + ceil(camera_get_view_height(cam) / ts) + 2);
    var fam = world.family_map;
    var columns = world.columns;
    var wall_mat = wild_family_wall_material();
    draw_primitive_begin(pr_trianglelist);
    for (var row = r0; row <= r1; row++)
    {
        for (var col = c0; col <= c1; col++)
        {
            var f = fam[row * columns + col];
            if (wall_mat[f] != WILD_MAT_NONE || f == WILD_WATER) continue;
            var x1 = col * ts;
            var y1 = row * ts;
            if (wild_wall_shows_side(world, col, row - 1))
                wild_shadow_quad(x1, y1, x1 + ts, y1 + 5, below_alpha, below_alpha, 0, 0);
            // Beside a wall side only: next to a raised top there is nothing on the ground to cast it.
            if (wild_wall_shows_side(world, col - 1, row))
                wild_shadow_quad(x1, y1, x1 + 5, y1 + ts, beside_alpha, 0, beside_alpha, 0);
            if (wild_wall_shows_side(world, col + 1, row))
                wild_shadow_quad(x1 + ts - 5, y1, x1 + ts, y1 + ts, 0, beside_alpha, 0, beside_alpha);
        }
    }
    draw_primitive_end();
}

/// Black quad (_x1, _y1)-(_x2, _y2) with a corner alpha each (top left, top right, bottom left,
/// bottom right), for draw_primitive_begin(pr_trianglelist).
function wild_shadow_quad(_x1, _y1, _x2, _y2, _a_tl, _a_tr, _a_bl, _a_br)
{
    draw_vertex_colour(_x1, _y1, c_black, _a_tl);
    draw_vertex_colour(_x2, _y1, c_black, _a_tr);
    draw_vertex_colour(_x1, _y2, c_black, _a_bl);
    draw_vertex_colour(_x2, _y1, c_black, _a_tr);
    draw_vertex_colour(_x2, _y2, c_black, _a_br);
    draw_vertex_colour(_x1, _y2, c_black, _a_bl);
}

/// Bottom row of the wall run that cell (_col, _row) belongs to: walls straight below it in
/// the same column, any material. Very long runs are cut at fixed rows (every
/// WILD_WALL_SORT_ROWS - 1 rows) so every cell of a piece finds the same bottom.
function wild_wall_run_bottom(_world, _col, _row)
{
    var fam = _world.family_map;
    var columns = _world.columns;
    var wall_mat = wild_family_wall_material();
    var bottom = _row;
    var piece = WILD_WALL_SORT_ROWS - 1;
    var limit = min(_world.rows - 1, (_row div piece + 1) * piece - 1);
    while (bottom < limit && wall_mat[fam[(bottom + 1) * columns + _col]] != WILD_MAT_NONE) bottom++;
    return bottom;
}

/// Depth of the wall runs ending at row _bottom: the bottom edge of that cell, like the hero's
/// feet (depth = -feet y) and tree trunks.
function wild_wall_top_depth(_world, _bottom)
{
    // The bottom edge of the cell: the hero beside the wall (feet in the same row) or north of it
    // is drawn behind it; only south of the wall is the hero in front.
    return -((_bottom + 1) * _world.tile_size);
}

/// Tile layer of the wall runs ending at row _bottom, made the first time it is needed. It
/// covers WILD_WALL_SORT_ROWS rows ending at _bottom; tops sit one row above their cell.
function wild_wall_top_tilemap(_world, _bottom)
{
    var map = _world.top_tilemaps[_bottom];
    if (is_array(map)) return map;
    var top_layer = layer_create(wild_wall_top_depth(_world, _bottom), "WildTop_" + string(_bottom));
    map = wild_material_tilemaps(top_layer, 0, (_bottom - WILD_WALL_SORT_ROWS + 1) * _world.tile_size,
        _world.columns, WILD_WALL_SORT_ROWS);
    // The layer is drawn with sh_wild_wall: tops (above row _bottom) darker than the floor for
    // height, sides (row _bottom) shaded from the lip down and darker at the strip ends.
    wild_wall_layer_shader(top_layer, { mode: 0, side_y: _bottom * _world.tile_size,
        top_shade: wild_wall_settings().wall_top_shade, world: _world, bottom: _bottom });
    _world.top_tilemaps[_bottom] = map;
    return map;
}

/// Draws layer _layer with sh_wild_wall. _data: mode (0 wall layer, 1 floor sides, 2 wall
/// foot in the water), side_y (wall layer: y of its side row), top_shade, world, bottom.
function wild_wall_layer_shader(_layer, _data)
{
    layer_script_begin(_layer, method(_data, wild_wall_layer_shader_begin));
    layer_script_end(_layer, wild_wall_layer_shader_end);
}

/// Layer begin script (bound to the struct given to wild_wall_layer_shader).
function wild_wall_layer_shader_begin()
{
    if (event_type != ev_draw || event_number != 0) return;
    static u_mode = shader_get_uniform(sh_wild_wall, "u_mode");
    static u_side_y = shader_get_uniform(sh_wild_wall, "u_side_y");
    static u_top_shade = shader_get_uniform(sh_wild_wall, "u_top_shade");
    static u_col0 = shader_get_uniform(sh_wild_wall, "u_col0");
    static u_ends = shader_get_uniform(sh_wild_wall, "u_ends");
    static ends = array_create(WILD_SHADER_COLUMNS, 0);
    var cam = view_camera[0];
    var vx = camera_get_view_x(cam);
    var vy = camera_get_view_y(cam);
    var vh = camera_get_view_height(cam);
    var ts = world.tile_size;
    var col0 = floor(vx / ts) - 1;
    if (mode == 0)
    {
        // Off screen: nothing of this layer is drawn, so skip the work.
        if (side_y + ts < vy || side_y - WILD_WALL_SORT_ROWS * ts > vy + vh) return;
        // Strip ends of the side row, for the visible columns (1 left end, 2 right end).
        var side_seen = side_y + ts >= vy && side_y <= vy + vh;
        for (var k = 0; k < WILD_SHADER_COLUMNS; k++)
            ends[k] = side_seen ? wild_wall_side_ends(world, col0 + k, bottom) : 0;
    }
    shader_set(sh_wild_wall);
    shader_set_uniform_f(u_mode, mode);
    shader_set_uniform_f(u_side_y, side_y);
    shader_set_uniform_f(u_top_shade, top_shade);
    shader_set_uniform_f(u_col0, col0);
    if (mode == 0) shader_set_uniform_f_array(u_ends, ends);
    // 주인공이 벽 뒤에 가려지면 주인공 둘레를 투명하게 그립니다 (scr_see_through). 옆면·물가 층은 구멍 없음.
    see_through_wall_uniform(mode == 0 ? wild_wall_top_depth(world, bottom) : 100000);
}

/// Layer end script of the shaded layers.
function wild_wall_layer_shader_end()
{
    if (event_type != ev_draw || event_number != 0) return;
    if (shader_current() == sh_wild_wall) shader_reset();
}

/// Wall side strip ends in cell (_col, _row): 0 when it shows no wall side or continues on both
/// sides, +1 when the strip ends on its left, +2 when it ends on its right.
function wild_wall_side_ends(_world, _col, _row)
{
    if (!wild_wall_shows_side(_world, _col, _row)) return 0;
    var wall_mat = wild_family_wall_material();
    var fam = _world.family_map;
    var w = wall_mat[fam[_row * _world.columns + _col]];
    var left = _col > 0 && wild_wall_shows_side(_world, _col - 1, _row)
        && wall_mat[fam[_row * _world.columns + _col - 1]] == w;
    var right = _col < _world.columns - 1 && wild_wall_shows_side(_world, _col + 1, _row)
        && wall_mat[fam[_row * _world.columns + _col + 1]] == w;
    return (left ? 0 : 1) + (right ? 0 : 2);
}

/// True when cell (_col, _row) is a wall with no wall below it (its side shows).
function wild_wall_shows_side(_world, _col, _row)
{
    if (_col < 0 || _row < 0 || _col >= _world.columns || _row >= _world.rows) return false;
    var wall_mat = wild_family_wall_material();
    var i = _row * _world.columns + _col;
    if (wall_mat[_world.family_map[i]] == WILD_MAT_NONE) return false;
    return _row == _world.rows - 1 || wall_mat[_world.family_map[i + _world.columns]] == WILD_MAT_NONE;
}

/// Row inside the wall layer of _bottom for map row _row.
function wild_wall_layer_row(_bottom, _row)
{
    return _row - (_bottom - WILD_WALL_SORT_ROWS + 1);
}

/// Clears column _col of every wall layer between rows _row_from and _row_to (inclusive).
function wild_wall_clear_column(_world, _col, _row_from, _row_to)
{
    for (var bottom = max(0, _row_from); bottom <= min(_world.rows - 1, _row_to + WILD_WALL_SORT_ROWS); bottom++)
    {
        var maps = _world.top_tilemaps[bottom];
        if (!is_array(maps)) continue;
        for (var row = max(_row_from, bottom - WILD_WALL_SORT_ROWS + 1); row <= min(_row_to, bottom); row++)
        {
            wild_material_set(maps, WILD_MAT_NONE, 0, _col, wild_wall_layer_row(bottom, row));
        }
    }
}

/// ts_all tile of one cell ("Tiles" layer: drawn, and used for collision and the minimap),
/// 47-tile autotile against the same ts_all family.
function wild_world_write_cell(_world, _col, _row)
{
    terrain_autotile_initialize();
    var families = wild_family_ts_all();
    var mask = wild_autotile_mask(_world.family_map, families, _world.columns, _world.rows, _col, _row, true);
    var i = _row * _world.columns + _col;
    var base = families[_world.family_map[i]];
    var tile = global.terrain_autotile_families[base][global.terrain_autotile_lookup[mask]];
    tilemap_set(_world.tilemap, tile, _col, _row);
    _world.cache_base[i] = tile;   // re-entry lays this back (wild_world_restore_tile_rows)
}

/// Writes the material floor, floor side, wall top and wall side of one cell
/// (after wild_wall_mark_rows).
function wild_wall_write_cell(_world, _col, _row)
{
    terrain_autotile_initialize();
    var lookup = global.terrain_autotile_lookup;
    var fam = _world.family_map;
    var columns = _world.columns;
    var rows = _world.rows;
    var i = _row * columns + _col;
    var f = fam[i];
    var wild_floor = wild_family_wild_floor();
    var wall_mat = wild_family_wall_material();
    var floor_mat = wild_family_floor_material();

    // Floor: 47 tiles against the cells with the same material floor. A water bed is always the
    // full tile, and land never joins a water bed, so a dirt shore keeps its edge.
    var floor_tile = 0;
    if (f == WILD_WATER)
        floor_tile = wild_tile(WILD_PART_FLOOR, 0);
    else if (wild_floor[f] != WILD_MAT_NONE)
        floor_tile = wild_tile(WILD_PART_FLOOR, lookup[wild_autotile_mask(fam, wild_family_floor_join(), columns, rows, _col, _row, true)]);
    wild_material_set(_world.floor_tilemap, wild_floor[f], floor_tile, _col, _row);
    // Every layer this cell writes is also kept in the tile cache for re-entry (scr_wild_world).
    _world.cache_floor[i] = wild_tile_cache_code(wild_floor[f], floor_tile);

    // Floor side over a low cell: depth row from the floor edge above, ends from the neighbours.
    var side_tile = 0;
    var edge_mat = WILD_MAT_NONE;
    var side_row = wild_floor_side_row(_world, _col, _row);
    if (side_row >= 0)
    {
        edge_mat = floor_mat[fam[(_row - side_row - 1) * columns + _col]];
        var left = _col > 0 && wild_floor_side_row(_world, _col - 1, _row) == side_row;
        var right = _col < columns - 1 && wild_floor_side_row(_world, _col + 1, _row) == side_row;
        side_tile = wild_tile(WILD_PART_FLOOR_SIDE, wild_strip(left, right), side_row);
    }
    wild_material_set(_world.side_tilemap, edge_mat, side_tile, _col, _row);
    _world.cache_side[i] = wild_tile_cache_code(edge_mat, side_tile);
    // Wall right above water: its side runs on down to the lowered water surface (the water
    // covers the lower half), shaded as the continuation of the wall side.
    var foot_mat = WILD_MAT_NONE;
    var side_rows = wild_family_side_rows();
    if (side_row < 0 && side_rows[f] > 0 && _row > 0 && wall_mat[fam[i - columns]] != WILD_MAT_NONE)
        foot_mat = wall_mat[fam[i - columns]];
    var foot_tile = wild_tile(WILD_PART_WALL_SIDE, WILD_STRIP_SINGLE);
    wild_material_set(_world.foot_tilemap, foot_mat, foot_tile, _col, _row);
    _world.cache_foot[i] = wild_tile_cache_code(foot_mat, foot_tile);

    // Water: 47 tiles against the other water cells, see-through over the bed and sides.
    var water_tile = 0;
    if (f == WILD_WATER)
    {
        water_tile = wild_water_tile(lookup[wild_autotile_mask(fam, wild_family_water(), columns, rows, _col, _row)]);
    }
    tilemap_set(_world.water_tilemap, water_tile, _col, _row);
    _world.cache_water[i] = water_tile;
    // Depth gradient: written for the whole map once the depth is known (build stage 5);
    // after that, cells changed by wild_set_cell redraw their own pieces here.
    if (array_length(_world.water_depth) > 0) wild_water_depth_write_cell(_world, _col, _row);

    // Shore: land right under a water cell, again over the lowered water (same floor tile).
    var shore_mat = WILD_MAT_NONE;
    if (f != WILD_WATER && wild_floor[f] != WILD_MAT_NONE && _row > 0 && fam[i - columns] == WILD_WATER)
        shore_mat = wild_floor[f];
    wild_material_set(_world.shore_tilemap, shore_mat, floor_tile, _col, _row);
    _world.cache_shore[i] = wild_tile_cache_code(shore_mat, floor_tile);

    // Wall: top one cell higher (47 tiles), side in the cell itself when no wall is below.
    // Every cell of a run goes into the layer of the run's bottom row.
    var w = wall_mat[f];
    _world.cache_top[i] = 0;
    _world.cache_wall_side[i] = 0;
    _world.cache_bottom[i] = -1;
    if (w != WILD_MAT_NONE)
    {
        var bottom = wild_wall_run_bottom(_world, _col, _row);
        var maps = wild_wall_top_tilemap(_world, bottom);
        var top_tile = wild_tile(WILD_PART_WALL_TOP,
            lookup[wild_autotile_mask(fam, wall_mat, columns, rows, _col, _row)]);
        wild_material_set(maps, w, top_tile, _col, wild_wall_layer_row(bottom, _row - 1));
        _world.cache_top[i] = wild_tile_cache_code(w, top_tile);
        _world.cache_bottom[i] = bottom;
        if (_row == rows - 1 || wall_mat[fam[i + columns]] == WILD_MAT_NONE)
        {
            // The strip continues where the neighbour is the same wall showing a side too.
            var left_side = _col > 0 && wall_mat[fam[i - 1]] == w
                && (_row == rows - 1 || wall_mat[fam[i - 1 + columns]] == WILD_MAT_NONE);
            var right_side = _col < columns - 1 && wall_mat[fam[i + 1]] == w
                && (_row == rows - 1 || wall_mat[fam[i + 1 + columns]] == WILD_MAT_NONE);
            var wall_side_tile = wild_tile(WILD_PART_WALL_SIDE, wild_strip(left_side, right_side));
            wild_material_set(maps, w, wall_side_tile, _col, wild_wall_layer_row(bottom, _row));
            _world.cache_wall_side[i] = wild_tile_cache_code(w, wall_side_tile);
        }
    }
}

/// Writes rows [_row_from, _row_to) of the material layers.
function wild_wall_write_tile_rows(_world, _row_from, _row_to)
{
    for (var row = max(0, _row_from); row < min(_row_to, _world.rows); row++)
        for (var col = 0; col < _world.columns; col++) wild_wall_write_cell(_world, col, row);
}

// ---- Placing and digging (for building tools) ------------------------------------

/// Changes one cell of the finished wild map to _family and redraws everything it touches
/// (47-tile neighbours, sides, the raised top). Examples:
///   wild_set_cell(col, row, wild_wall_of_material(WILD_MAT_DIRT));   // build a dirt wall
///   wild_set_cell(col, row, WILD_STONE);                              // mine a stone wall
/// Returns false outside the map or before the map is built.
function wild_set_cell(_col, _row, _family)
{
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return false;
    var world = global.wild_world;
    if (_col < 0 || _row < 0 || _col >= world.columns || _row >= world.rows) return false;
    if (_family < 0 || _family >= WILD_FAMILY_COUNT) return false;
    world.family_map[_row * world.columns + _col] = _family;
    // Remember the change: rebuilding from the seed (re-entry, loading a save) puts it back.
    var changes = wild_cell_changes(world.seed);
    changes[$ string(_col) + "_" + string(_row)] = _family;
    // Wall runs through this column may change length: clear and redraw their walls.
    var span_from = max(0, _row - WILD_WALL_SORT_ROWS);
    var span_to = min(world.rows - 1, _row + WILD_WALL_SORT_ROWS);
    for (var col = max(0, _col - 1); col <= min(world.columns - 1, _col + 1); col++)
    {
        wild_wall_clear_column(world, col, span_from, span_to);
        for (var row = span_from; row <= span_to; row++)
            if (wild_family_wall_material()[world.family_map[row * world.columns + col]] != WILD_MAT_NONE)
                wild_wall_write_cell(world, col, row);
    }
    // Floor sides reach up to 3 rows down; neighbours' 47 tiles and strip ends change too.
    wild_wall_mark_rows(world, _row - 1, _row + 4);
    for (var row = max(0, _row - 1); row <= min(world.rows - 1, _row + 3); row++)
    {
        for (var col = max(0, _col - 1); col <= min(world.columns - 1, _col + 1); col++)
        {
            if (row <= _row + 1) wild_world_write_cell(world, col, row);
            wild_wall_write_cell(world, col, row);
            if (array_length(world.map_colours) > 0) wild_minimap_refresh_cell(world, col, row);
            minimap_tile_changed(world.tilemap, col, row);
        }
    }
    return true;
}

// ---- Collision -------------------------------------------------------------------

/// True when the room rectangle touches a wall cell of the wild map.
function wild_wall_blocks(_x1, _y1, _x2, _y2)
{
    if (room != rm_survival) return false;
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return false;
    var world = global.wild_world;
    if (!variable_struct_exists(world, "wall_map")) return false;
    var ts = world.tile_size;
    var first_col = max(0, floor(_x1 / ts));
    var first_row = max(0, floor(_y1 / ts));
    var last_col = min(world.columns - 1, floor(_x2 / ts));
    var last_row = min(world.rows - 1, floor(_y2 / ts));
    for (var row = first_row; row <= last_row; row++)
        for (var col = first_col; col <= last_col; col++)
        {
            if (world.wall_map[row * world.columns + col] == WILD_EDGE_WALL) return true;
        }
    return false;
}

/// Depth of the hero (_depth = -feet y). Walls beside the hero no longer move it back: a wall
/// layer spans the whole map width, so that also put walls of other columns (diagonally behind)
/// in front of the hero. wild_hero_draw_wall_cover() covers the hero per column instead.
function wild_hero_wall_depth(_hero, _feet_y, _depth)
{
    return _depth;
}

/// Drawn right after the hero (Draw event): where the hero sprite reaches into a neighbouring
/// column whose wall it touches (a wall in the hero's own row), the raised tops of the walls
/// straight behind that wall (same column, rows further north) are drawn again over the hero,
/// so the hero stands beside the wall instead of poking out of it. Walls in other columns
/// (diagonally behind) are left alone; they keep the normal feet-y order.
function wild_hero_draw_wall_cover(_hero)
{
    static u_mode = shader_get_uniform(sh_wild_wall, "u_mode");
    static u_side_y = shader_get_uniform(sh_wild_wall, "u_side_y");
    static u_top_shade = shader_get_uniform(sh_wild_wall, "u_top_shade");
    if (room != rm_survival || !variable_global_exists("wild_world") || !is_struct(global.wild_world)) return;
    var world = global.wild_world;
    if (!variable_struct_exists(world, "family_map") || array_length(world.family_map) == 0) return;
    if (!variable_struct_exists(world, "top_tilemaps") || !variable_struct_exists(world, "cache_bottom")) return;
    var ts = world.tile_size;
    var row = floor(wild_hero_feet(_hero) / ts);
    if (row < 1 || row >= world.rows) return;
    var spr = _hero.sprite_index;
    var a = (sprite_get_bbox_left(spr) - sprite_get_xoffset(spr)) * _hero.image_xscale;
    var b = (sprite_get_bbox_right(spr) + 1 - sprite_get_xoffset(spr)) * _hero.image_xscale;
    var ta = (sprite_get_bbox_top(spr) - sprite_get_yoffset(spr)) * _hero.image_yscale;
    var tb = (sprite_get_bbox_bottom(spr) + 1 - sprite_get_yoffset(spr)) * _hero.image_yscale;
    var left = _hero.x + min(a, b);
    var right = _hero.x + max(a, b);
    var top = _hero.y + min(ta, tb);
    var own = floor(_hero.x / ts);
    var wall_mat = wild_family_wall_material();
    var fam = world.family_map;
    var columns = world.columns;
    var shading = false;
    for (var col = max(0, floor(left / ts)); col <= min(columns - 1, floor((right - 1) / ts)); col++)
    {
        if (col == own) continue;
        if (wall_mat[fam[row * columns + col]] == WILD_MAT_NONE) continue;   // not touching a wall here
        // Walls straight behind the touched one: each shows its raised top in the row above it.
        for (var r = row - 1; r >= 1 && r * ts > top; r--)
        {
            var i = r * columns + col;
            if (wall_mat[fam[i]] == WILD_MAT_NONE) break;
            var bottom = world.cache_bottom[i];
            if (bottom < 0) continue;
            var maps = world.top_tilemaps[bottom];
            if (!is_array(maps)) continue;
            var layer_row = wild_wall_layer_row(bottom, r - 1);
            for (var m = 0; m < WILD_MAT_COUNT; m++)
            {
                var data = tilemap_get(maps[m], col, layer_row);
                if (data == -1 || tile_get_empty(data) || tile_get_index(data) == 0) continue;
                if (!shading)
                {
                    // Same look as the wall layer: tops darkened by wall_top_shade (sh_wild_wall).
                    shader_set(sh_wild_wall);
                    shader_set_uniform_f(u_mode, 0);
                    shader_set_uniform_f(u_side_y, world.rows * ts + ts);   // every pixel is a top
                    shader_set_uniform_f(u_top_shade, wild_wall_settings().wall_top_shade);
                    see_through_wall_uniform(_hero.depth - 1);   // 주인공 위에 다시 그리는 벽도 구멍을 적용합니다
                    shading = true;
                }
                draw_tile(tilemap_get_tileset(maps[m]), data, 0, col * ts, (r - 1) * ts);
            }
        }
    }
    if (shading) shader_reset();
}
