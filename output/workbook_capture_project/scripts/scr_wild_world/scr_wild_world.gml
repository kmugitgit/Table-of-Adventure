/// Wild map generator for rm_survival.
/// The start biome (ring 0) sits at the map centre. Each outer ring is split into wedges,
/// one per biome registered for that ring in scr_wild_biomes, in a random order and size.
/// This file knows no biome by name: biomes only supply prepare() and paint().
/// paint(world, data, col, row, dist, edge) returns a ts_all terrain family for one cell;
/// dist is tiles from the map centre, edge is tiles left to the outer border of its ring.

function wild_world_settings()
{
    return {
        // Radii in tiles from the map centre. wobble bends each ring border by up to that many tiles.
        rings: [
            { outer: 150, wobble: 10 }, // ring 0: 시작의 숲
            { outer: 192, wobble: 7 },  // ring 1: first biomes after the forest
            { outer: 226, wobble: 6 }   // ring 2: later biomes (map is 464x464 tiles)
        ],
        wedge_size_jitter: 0.3,   // each wedge is 70% to 130% of an even share
        wedge_border_wobble: 9,   // degrees the wedge borders sway as they go outward
        border_jitter: 3,         // tiles of fine noise added along ring and wedge borders
        border_jitter_cell: 4,    // feature size of that noise in tiles
        smoothing_passes: 2       // removes one-tile slivers the 47-tile autotile draws badly
    };
}

/// Builds the whole map into the "Tiles" layer of the current room.
/// The same seed always gives the same map. Without a seed, one is kept for this session.
/// New game: forget the wild completely so the next visit builds a brand-new map
/// (new seed, unexplored minimap, every tree and stone back, no items left on the ground).
function wild_world_reset()
{
    global.wild_seed = undefined;
    global.wild_explored = undefined;
    global.wild_resource_states = undefined;
    global.wild_cell_changes = undefined;
    global.wild_place_at = undefined;
    global.wild_world = undefined;
    global.wild_world_cache = undefined;
    global.wild_farm = undefined;              // 야생 경작지·작물 (scr_wild_farm)
    global.wild_grown_tree_state = undefined;  // 묘목에서 자란 나무 (scr_wild_time)
    item_drops_reset();
}

/// The finished map of this session, kept in memory so re-entering rm_survival only lays the
/// tiles and trees back down instead of generating the whole map again.
/// Returns undefined when there is none for this seed and room size.
function wild_world_cached(_seed, _columns, _rows, _tile_size)
{
    if (!variable_global_exists("wild_world_cache")) return undefined;
    var cache = global.wild_world_cache;
    if (!is_struct(cache) || !variable_struct_exists(cache, "complete") || !cache.complete) return undefined;
    if (cache.seed != _seed || cache.columns != _columns || cache.rows != _rows || cache.tile_size != _tile_size)
        return undefined;
    if (!is_array(cache.cache_base) || array_length(cache.cache_base) != _columns * _rows) return undefined;
    if (array_length(cache.water_depth) != _columns * _rows || array_length(cache.map_colours) != _columns * _rows)
        return undefined;
    return cache;
}

/// Builds the whole map in one go (no loading screen). Kept for tools and tests.
function wild_world_generate(_seed = undefined)
{
    var job = wild_world_begin(_seed);
    if (is_undefined(job)) return undefined;
    while (!wild_world_build_step(job, 1000000000)) {}
    return job.world;
}

/// True while rm_survival is still building its map behind the loading screen.
function wild_world_loading()
{
    return variable_global_exists("wild_loading") && global.wild_loading;
}

/// Starts building the map. Call wild_world_build_step(job, budget_us) every step until it
/// returns true; job.progress (0-1) and job.label describe how far it is.
/// The same seed always gives the same map. Without a seed, one is kept for this session.
function wild_world_begin(_seed = undefined)
{
    wild_biomes_initialize();
    if (is_undefined(_seed))
    {
        if (!variable_global_exists("wild_seed") || is_undefined(global.wild_seed))
        {
            randomize();
            global.wild_seed = irandom(2000000000);
        }
        _seed = global.wild_seed;
    }

    var layer_id = layer_get_id("Tiles");
    var map = layer_id == -1 ? -1 : layer_tilemap_get_id(layer_id);
    if (map == -1) { show_debug_message("wild_world_begin: no Tiles tile layer"); return undefined; }

    var tile_size = tilemap_get_tile_width(map);
    var columns = room_width div tile_size;
    var rows = room_height div tile_size;
    tilemap_set_width(map, columns);
    tilemap_set_height(map, rows);
    // [최적화] 이 방의 자원 칸 기록을 비웁니다 (scr_wild_resources wild_resource_grid).
    wild_resource_grid_reset();

    // Re-entry: the map of this seed was already built this session. Reuse its data (terrain,
    // walls, minimap colours, water depth, tile numbers, tree/stone spots, and every cell
    // changed since) and only lay it back into this room's fresh tile layers.
    var cached = wild_world_cached(_seed, columns, rows, tile_size);
    if (!is_undefined(cached))
    {
        cached.tilemap = map;
        cached.reveal_col = -1;
        cached.reveal_row = -1;
        global.wild_world = undefined;
        global.wild_loading = true;
        wild_wall_layers_begin(cached);
        return { world: cached, stage: 4, row: 0, pass: 0, source: undefined, result: undefined,
            spawn: undefined, progress: 0, label: "타일을 까는 중", restore: true };
    }

    var cell_total = columns * rows;
    var world = {
        seed: _seed,
        settings: wild_world_settings(),
        tile_size: tile_size,
        columns: columns,
        rows: rows,
        center_col: columns * 0.5,
        center_row: rows * 0.5,
        spawn_x: columns * 0.5 * tile_size,
        spawn_y: rows * 0.5 * tile_size,
        ring_borders: [],
        wedges: [],
        biome_data: [],
        biome_map: array_create(columns * rows, 0),
        family_map: array_create(columns * rows, WILD_WATER),
        wall_map: array_create(columns * rows, WILD_EDGE_NONE),   // wall tops and sides (scr_wild_walls)
        border_noise: undefined,
        floor_tilemap: -1,        // material floors (one tilemap per material), scr_wild_walls
        side_tilemap: -1,         // floor sides (one tilemap per material)
        water_tilemap: -1,        // see-through water over its dirt bed (ts_water)
        depth_tilemap: -1,        // water depth gradient, 4 px pieces (ts_water_depth)
        foot_tilemap: -1,         // wall sides carried on into the water below them
        shore_tilemap: -1,        // land south of water, over the lowered water
        top_tilemaps: [],         // y-sorted wall layers per bottom row of wall runs, each one tilemap per material
        map_colours: [],
        water_depth: [],
        explored: [],
        reveal_col: -1,
        reveal_row: -1,
        tilemap: map,
        // Tile numbers written per cell (filled by wild_world_write_cell / wild_wall_write_cell),
        // so re-entry can lay them back without working out the autotiles again.
        // Material layers store tile * 4 + material + 1 (0 = empty); see wild_tile_cache_code.
        cache_base: array_create(cell_total, 0),     // "Tiles" (ts_all)
        cache_floor: array_create(cell_total, 0),
        cache_side: array_create(cell_total, 0),
        cache_foot: array_create(cell_total, 0),
        cache_shore: array_create(cell_total, 0),
        cache_water: array_create(cell_total, 0),    // ts_water tile number
        cache_top: array_create(cell_total, 0),      // wall top (drawn one row higher)
        cache_wall_side: array_create(cell_total, 0),
        cache_bottom: array_create(cell_total, -1),  // wall layer (bottom row) of a wall cell
        spawn_records: [],                           // trees/stones/bushes placed (wild_resources_spawn_rows)
        complete: false
    };
    // A new build replaces any kept map.
    global.wild_world_cache = undefined;
    // The minimap and harvesting wait until the map is finished.
    global.wild_world = undefined;
    global.wild_loading = true;
    wild_wall_layers_begin(world);
    return { world: world, stage: 0, row: 0, pass: 0, source: undefined, result: undefined,
        spawn: undefined, progress: 0, label: "지형을 그리는 중", restore: false };
}

/// Packs a material tile for the tile cache: 0 when the cell is empty in every material layer.
function wild_tile_cache_code(_material, _tile)
{
    return (_material < 0 || _tile <= 0) ? 0 : _tile * 4 + _material + 1;
}

/// Re-entry: lays rows [_row_from, _row_to) of the cached tile numbers into the fresh layers.
/// New tilemaps start empty, so only the filled cells are written.
function wild_world_restore_tile_rows(_world, _row_from, _row_to)
{
    var columns = _world.columns;
    var base = _world.cache_base;
    var floor_codes = _world.cache_floor;
    var side_codes = _world.cache_side;
    var foot_codes = _world.cache_foot;
    var shore_codes = _world.cache_shore;
    var water_tiles = _world.cache_water;
    var top_codes = _world.cache_top;
    var wall_side_codes = _world.cache_wall_side;
    var bottoms = _world.cache_bottom;
    var tiles = _world.tilemap;
    var floor_maps = _world.floor_tilemap;
    var side_maps = _world.side_tilemap;
    var foot_maps = _world.foot_tilemap;
    var shore_maps = _world.shore_tilemap;
    var water_map = _world.water_tilemap;
    for (var row = max(0, _row_from); row < min(_row_to, _world.rows); row++)
    {
        var i = row * columns;
        for (var col = 0; col < columns; col++)
        {
            tilemap_set(tiles, base[i], col, row);
            var code = floor_codes[i];
            if (code > 0) tilemap_set(floor_maps[(code mod 4) - 1], code div 4, col, row);
            code = side_codes[i];
            if (code > 0) tilemap_set(side_maps[(code mod 4) - 1], code div 4, col, row);
            code = foot_codes[i];
            if (code > 0) tilemap_set(foot_maps[(code mod 4) - 1], code div 4, col, row);
            code = shore_codes[i];
            if (code > 0) tilemap_set(shore_maps[(code mod 4) - 1], code div 4, col, row);
            if (water_tiles[i] > 0) tilemap_set(water_map, water_tiles[i], col, row);
            var top = top_codes[i];
            var wall_side = wall_side_codes[i];
            if ((top > 0 || wall_side > 0) && bottoms[i] >= 0)
            {
                var bottom = bottoms[i];
                var maps = wild_wall_top_tilemap(_world, bottom);
                if (top > 0) tilemap_set(maps[(top mod 4) - 1], top div 4, col, wild_wall_layer_row(bottom, row - 1));
                if (wall_side > 0) tilemap_set(maps[(wall_side mod 4) - 1], wall_side div 4, col, wild_wall_layer_row(bottom, row));
            }
            i++;
        }
    }
}

/// Does up to _budget_us microseconds of work. Returns true when the map is complete.
function wild_world_build_step(_job, _budget_us)
{
    var world = _job.world;
    var rows = world.rows;
    var start = get_timer();
    var passes = world.settings.smoothing_passes;
    var wall_settings = wild_wall_settings();
    var wall_passes = wall_settings.ca_passes;
    // Rough share of the total time each stage takes, for the progress bar.
    static weights = [0.02, 0.30, 0.13, 0.09, 0.20, 0.12, 0.02, 0.12];
    while (get_timer() - start < _budget_us)
    {
        switch (_job.stage)
        {
            case 0: // ring borders, wedges, biome noise
                wild_world_plan_layout(world);
                _job.stage = 1; _job.row = 0;
                break;
            case 1: // biome and terrain family of every cell
                wild_world_paint_rows(world, _job.row, _job.row + 4);
                _job.row += 4;
                if (_job.row >= rows) { _job.stage = 2; _job.row = 1; _job.pass = 0; }
                break;
            case 2: // smoothing passes
                if (_job.pass >= passes) { _job.stage = 3; _job.row = 1; _job.pass = 0; break; }
                if (_job.row == 1)
                {
                    _job.source = world.family_map;
                    _job.result = array_create(world.columns * rows, 0);
                    array_copy(_job.result, 0, _job.source, 0, world.columns * rows);
                }
                wild_world_smooth_rows(world, _job.source, _job.result, _job.row, min(rows - 1, _job.row + 8));
                _job.row += 8;
                if (_job.row >= rows - 1)
                {
                    world.family_map = _job.result;
                    _job.pass++; _job.row = 1;
                }
                break;
            case 3: // cellular automaton on the rock, one more smoothing pass for the bits
                    // of rock it leaves behind, a material per rock clump, then mark wall tops
                    // and sides
                if (_job.pass > wall_passes)
                {
                    // First time here: each rock clump becomes grass, dirt or stone.
                    if (_job.row == 1) wild_wall_assign_materials(world, wall_settings);
                    wild_wall_mark_rows(world, _job.row - 1, _job.row + 15);
                    _job.row += 16;
                    if (_job.row > rows) { _job.stage = 4; _job.row = 0; }
                    break;
                }
                if (_job.row == 1 && _job.pass < wall_passes)
                {
                    _job.source = world.family_map;
                    _job.result = array_create(world.columns * rows, 0);
                    array_copy(_job.result, 0, _job.source, 0, world.columns * rows);
                }
                // The last smoothing pass works in place: a two-buffer pass flips a checkerboard
                // of one-tile cells back and forth instead of removing it.
                else if (_job.row == 1) { _job.source = world.family_map; _job.result = world.family_map; }
                if (_job.pass < wall_passes)
                    wild_wall_ca_rows(world, _job.source, _job.result, _job.row, min(rows - 1, _job.row + 8), wall_settings);
                else
                    wild_world_smooth_rows(world, _job.source, _job.result, _job.row, min(rows - 1, _job.row + 8));
                _job.row += 8;
                if (_job.row >= rows - 1)
                {
                    world.family_map = _job.result;
                    _job.pass++; _job.row = 1;
                }
                break;
            case 4: // tiles into the tile layers
                if (_job.restore)
                {
                    // Re-entry: the tile numbers are known, just lay them down.
                    wild_world_restore_tile_rows(world, _job.row, _job.row + 24);
                    _job.row += 24;
                }
                else
                {
                    wild_world_write_tile_rows(world, _job.row, _job.row + 6);
                    wild_wall_write_tile_rows(world, _job.row, _job.row + 6);
                    _job.row += 6;
                }
                if (_job.row >= rows) { _job.stage = 5; _job.row = 0; }
                break;
            case 5: // minimap colours and water depth tint
                // Re-entry keeps the minimap colours and water depth; only the tint tiles are new.
                if (!_job.restore)
                {
                    if (_job.row == 0) wild_minimap_build_water(world);
                    wild_minimap_colour_rows(world, _job.row, _job.row + 8);
                }
                wild_water_depth_write_rows(world, _job.row, _job.row + 8);
                _job.row += 8;
                if (_job.row >= rows) { _job.stage = 6; _job.row = 0; }
                break;
            case 6: // explored cells (kept for the same seed)
                wild_minimap_prepare_exploration(world);
                _job.stage = 7; _job.row = _job.restore ? 0 : 1;
                break;
            case 7: // trees, stones, bushes
                if (_job.restore)
                {
                    // Re-entry: put back the trees and stones placed last time (row is the record index).
                    if (_job.row == 0) { with (obj_wild_resource) instance_destroy(); wild_resource_grid_reset(); }
                    _job.row = wild_resources_restore(world, _job.row, 300);
                    if (_job.row >= array_length(world.spawn_records)) _job.stage = 8;
                    break;
                }
                if (is_undefined(_job.spawn)) _job.spawn = wild_resources_spawn_begin(world);
                wild_resources_spawn_rows(world, _job.spawn, _job.row, _job.row + 6);
                _job.row += 6;
                if (_job.row >= rows - 2)
                {
                    wild_resources_spawn_guarantee(world, _job.spawn);   // 9청크마다 광석 하나 이상 (scr_wild_veins)
                    _job.stage = 8;
                }
                break;
            case 8: // done
                global.wild_world = world;
                global.wild_loading = false;
                // Keep the finished map for the next visit (cleared by a new game or loading a save).
                world.complete = true;
                global.wild_world_cache = world;
                wild_world_apply_cell_changes(world);   // walls built or dug after generation
                wild_grown_trees_spawn(world);           // 묘목에서 자란 나무 (scr_wild_time)
                wild_farm_spawn_room(world);             // 경작지·젖은 땅 타일과 작물 (scr_wild_farm)
                wild_world_place_player();
                randomize(); // generation fixed the random seed; give the rest of the game fresh rolls
                minimap_invalidate();
                _job.progress = 1;
                return true;
        }
    }
    // Progress: finished stages plus the share of the current one.
    // Re-entry skips stages 0-3, and its stage 7 counts placed records instead of rows.
    static restore_weights = [0, 0, 0, 0, 0.55, 0.15, 0.02, 0.28];
    var stage_weights = _job.restore ? restore_weights : weights;
    var done = 0;
    for (var i = 0; i < min(_job.stage, 8); i++) done += stage_weights[i];
    var part = 0;
    if (_job.restore && _job.stage == 7) part = _job.row / max(1, array_length(world.spawn_records));
    else if (_job.stage == 1 || _job.stage == 4 || _job.stage == 5 || _job.stage == 7) part = _job.row / rows;
    else if (_job.stage == 2) part = (_job.pass + _job.row / rows) / max(1, passes);
    else if (_job.stage == 3) part = (_job.pass + _job.row / rows) / (wall_passes + 2);
    if (_job.stage < 8) done += stage_weights[_job.stage] * clamp(part, 0, 1);
    _job.progress = clamp(done, 0, 0.99);
    static labels = ["지형을 그리는 중", "지형을 그리는 중", "지형을 다듬는 중", "벽을 세우는 중",
        "타일을 까는 중", "지도를 만드는 중", "지도를 만드는 중", "나무와 돌을 심는 중", "거의 다 됐어요"];
    _job.label = labels[_job.stage];
    return false;
}

/// Decides ring borders and which biome owns each wedge of each ring.
function wild_world_plan_layout(_world)
{
    var rings = _world.settings.rings;
    for (var r = 0; r < array_length(rings); r++)
    {
        random_set_seed(_world.seed + 10 + r);
        array_push(_world.ring_borders, wild_ring_noise_create(24, rings[r].wobble));

        var candidates = wild_biomes_in_ring(r);
        // Shuffle so the same biome is not always in the same direction.
        for (var i = array_length(candidates) - 1; i > 0; i--)
        {
            var j = irandom(i);
            var swap = candidates[i]; candidates[i] = candidates[j]; candidates[j] = swap;
        }
        if (array_length(candidates) == 0) candidates = [wild_biome_find("uncharted")];

        var shares = [];
        var total = 0;
        for (var i = 0; i < array_length(candidates); i++)
        {
            var share = candidates[i].weight * random_range(1 - _world.settings.wedge_size_jitter,
                1 + _world.settings.wedge_size_jitter);
            array_push(shares, share);
            total += share;
        }
        var wedge = { rotation: random(360), phase: random(2 * pi), ends: [], biomes: [] };
        var running = 0;
        for (var i = 0; i < array_length(candidates); i++)
        {
            running += shares[i];
            array_push(wedge.ends, running / total * 360);
            array_push(wedge.biomes, candidates[i].index);
        }
        array_push(_world.wedges, wedge);
    }

    // Fine noise that roughens ring and wedge borders (domain warp), so biome edges are not smooth arcs.
    _world.border_noise = wild_noise_create(_world, _world.settings.border_jitter_cell, 31);

    // Each biome builds its own noise fields once, from its own salted seed.
    for (var i = 0; i < array_length(global.wild_biomes); i++)
        array_push(_world.biome_data, global.wild_biomes[i].prepare(_world));
}

function wild_world_paint(_world)
{
    wild_world_paint_rows(_world, 0, _world.rows);
}

function wild_world_paint_rows(_world, _row_from, _row_to)
{
    var rings = _world.settings.rings;
    var ring_count = array_length(rings);
    var uncharted = wild_biome_find("uncharted").index;
    var columns = _world.columns;
    var sway = _world.settings.wedge_border_wobble;
    var jitter = _world.settings.border_jitter;
    for (var row = _row_from; row < min(_row_to, _world.rows); row++)
    {
        for (var col = 0; col < columns; col++)
        {
            var px = col + 0.5;
            var py = row + 0.5;
            var dist = point_distance(_world.center_col, _world.center_row, px, py);
            var angle = point_direction(_world.center_col, _world.center_row, px, py);
            // Borders are decided on a slightly warped distance and angle; dist itself stays exact.
            var warp = (wild_noise_sample(_world.border_noise, col, row) - 0.5) * 2 * jitter;
            var border_dist = dist + warp;
            var border_angle = angle + warp * 180 / (pi * max(dist, 8));

            var biome_index = uncharted;
            var edge = 999; // tiles left before this cell's ring border
            for (var r = 0; r < ring_count; r++)
            {
                var border = rings[r].outer + wild_ring_noise_sample(_world.ring_borders[r], angle);
                if (border_dist >= border) continue;
                edge = border - border_dist;
                var wedge = _world.wedges[r];
                var local = border_angle - wedge.rotation + sin(dist * 0.07 + wedge.phase) * sway;
                local = ((local mod 360) + 360) mod 360;
                var slot = 0;
                while (slot < array_length(wedge.ends) - 1 && local >= wedge.ends[slot]) slot++;
                biome_index = wedge.biomes[slot];
                break;
            }

            var i = row * columns + col;
            _world.biome_map[i] = biome_index;
            _world.family_map[i] = global.wild_biomes[biome_index].paint(_world,
                _world.biome_data[biome_index], col, row, dist, edge);
        }
    }
}

/// A cell with at most one matching side neighbour takes its neighbours' most common family.
function wild_world_smooth(_world)
{
    var columns = _world.columns;
    var rows = _world.rows;
    repeat (_world.settings.smoothing_passes)
    {
        var source = _world.family_map;
        var result = array_create(columns * rows, 0);
        array_copy(result, 0, source, 0, columns * rows);
        wild_world_smooth_rows(_world, source, result, 1, rows - 1);
        _world.family_map = result;
    }
}

function wild_world_smooth_rows(_world, _source, _result, _row_from, _row_to)
{
    var columns = _world.columns;
    var source = _source;
    var result = _result;
    for (var row = _row_from; row < _row_to; row++)
    {
        for (var col = 1; col < columns - 1; col++)
        {
            var i = row * columns + col;
            var family = source[i];
            var n = source[i - columns];
            var e = source[i + 1];
            var s = source[i + columns];
            var w = source[i - 1];
            var same = (n == family) + (e == family) + (s == family) + (w == family);
            if (same > 1) continue;
            // Most common side family; ties keep the first found (north, east, south, west).
            var best = n;
            var best_count = (n == n) + (e == n) + (s == n) + (w == n);
            var tally = (n == e) + (e == e) + (s == e) + (w == e);
            if (tally > best_count) { best = e; best_count = tally; }
            tally = (n == s) + (e == s) + (s == s) + (w == s);
            if (tally > best_count) { best = s; best_count = tally; }
            tally = (n == w) + (e == w) + (s == w) + (w == w);
            if (tally > best_count) { best = w; best_count = tally; }
            result[i] = best;
        }
}
}

/// Picks the 47-tile ts_all autotile frame of every cell from the family array.
function wild_world_write_tiles(_world)
{
    wild_world_write_tile_rows(_world, 0, _world.rows);
}

function wild_world_write_tile_rows(_world, _row_from, _row_to)
{
    // 47-tile ts_all autotile per cell. Stone floor and walls are drawn on their own
    // material layers above it (see scr_wild_walls).
    for (var row = _row_from; row < min(_row_to, _world.rows); row++)
        for (var col = 0; col < _world.columns; col++) wild_world_write_cell(_world, col, row);
}

/// Moves the hero (if the room has one) and the camera to the start forest camp, or to
/// global.wild_place_at (a loaded save's position) when one is waiting.
function wild_world_place_player()
{
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return;
    var world = global.wild_world;
    var place = variable_global_exists("wild_place_at") ? global.wild_place_at : undefined;
    global.wild_place_at = undefined;
    var focus_x = world.spawn_x;
    var focus_y = world.spawn_y;
    with (obj_main_chr_girl)
    {
        // spawn_x/spawn_y is where the feet stand.
        var foot_offset = (sprite_get_bbox_bottom(sprite_index) - sprite_get_yoffset(sprite_index)) * image_yscale;
        if (is_struct(place))
        {
            x = clamp(place.x, 0, room_width - 1);
            y = clamp(place.y, 0, room_height - 1);
        }
        else
        {
            x = world.spawn_x;
            y = world.spawn_y - foot_offset;
        }
        depth = -round(y + foot_offset);
        focus_x = x;
        focus_y = y + foot_offset;
    }
    if (view_enabled && view_camera[0] != -1)
    {
        var camera = view_camera[0];
        var width = camera_get_view_width(camera);
        var height = camera_get_view_height(camera);
        camera_set_view_pos(camera,
            clamp(focus_x - width * 0.5, 0, max(0, room_width - width)),
            clamp(focus_y - height * 0.5, 0, max(0, room_height - height)));
    }
}

// ---- Saving and loading the wild ---------------------------------------------
// The map itself is rebuilt from its seed; a save keeps only what changed since:
// the seed, explored minimap cells, tree/stone state and cells changed by wild_set_cell.

/// Cells changed by wild_set_cell for this seed: struct "col_row" -> family.
function wild_cell_changes(_seed)
{
    if (!variable_global_exists("wild_cell_changes") || !is_struct(global.wild_cell_changes)
        || global.wild_cell_changes.seed != _seed)
        global.wild_cell_changes = { seed: _seed, cells: {} };
    return global.wild_cell_changes.cells;
}

/// Re-applies saved wall/floor changes on a freshly built map (same seed).
function wild_world_apply_cell_changes(_world)
{
    var cells = wild_cell_changes(_world.seed);
    var keys = variable_struct_get_names(cells);
    for (var i = 0; i < array_length(keys); i++)
    {
        var parts = string_split(keys[i], "_");
        if (array_length(parts) != 2) continue;
        var col = real(parts[0]);
        var row = real(parts[1]);
        var family = cells[$ keys[i]];
        if (!is_numeric(family) || col < 0 || row < 0 || col >= _world.columns || row >= _world.rows) continue;
        if (_world.family_map[row * _world.columns + col] == family) continue;
        wild_set_cell(col, row, family);
    }
}

/// Everything a save file needs to rebuild the same wild, or undefined before the first visit.
function wild_world_snapshot()
{
    if (!variable_global_exists("wild_seed") || is_undefined(global.wild_seed)) return undefined;
    var seed = global.wild_seed;
    // Explored cells as run lengths (unexplored first), so 464x464 bools stay small.
    var runs = [];
    if (variable_global_exists("wild_explored") && is_struct(global.wild_explored)
        && global.wild_explored.seed == seed)
    {
        var cells = global.wild_explored.cells;
        var current = false;
        var run = 0;
        for (var i = 0; i < array_length(cells); i++)
        {
            if (cells[i] == current) { run++; continue; }
            array_push(runs, run);
            current = cells[i];
            run = 1;
        }
        array_push(runs, run);
    }
    var resources = {};
    if (variable_global_exists("wild_resource_states") && is_struct(global.wild_resource_states)
        && global.wild_resource_states.seed == seed)
        resources = global.wild_resource_states.cells;
    return {
        seed: seed,
        explored_runs: runs,
        resources: resources,
        cell_changes: wild_cell_changes(seed),
        farm: wild_farm_snapshot(),                 // 경작지·작물 (scr_wild_farm)
        grown_trees: wild_grown_trees_snapshot()    // 묘목에서 자란 나무 (scr_wild_time)
    };
}

/// Puts a save's wild back before the room is entered. Old saves without wild data get a new wild.
function wild_world_restore(_saved)
{
    global.wild_world = undefined;
    // A loaded save rebuilds its wild from its own seed and state; never reuse the kept map.
    global.wild_world_cache = undefined;
    global.wild_place_at = undefined;
    var seed = is_struct(_saved) ? variable_struct_get(_saved, "seed") : undefined;
    if (!is_numeric(seed))
    {
        global.wild_seed = undefined;
        global.wild_explored = undefined;
        global.wild_resource_states = undefined;
        global.wild_cell_changes = undefined;
        global.wild_farm = undefined;
        global.wild_grown_tree_state = undefined;
        return;
    }
    global.wild_seed = seed;
    wild_farm_restore(variable_struct_get(_saved, "farm"), seed);
    wild_grown_trees_restore(variable_struct_get(_saved, "grown_trees"), seed);

    global.wild_explored = undefined;
    var runs = variable_struct_get(_saved, "explored_runs");
    if (is_array(runs) && array_length(runs) > 0)
    {
        var cells = [];
        var current = false;
        for (var r = 0; r < array_length(runs); r++)
        {
            var count = runs[r];
            if (!is_numeric(count) || count < 0 || array_length(cells) + count > 4000000) { cells = undefined; break; }
            repeat (floor(count)) array_push(cells, current);
            current = !current;
        }
        // wild_minimap_prepare_exploration checks the length against the map size.
        if (is_array(cells)) global.wild_explored = { seed: seed, cells: cells };
    }

    var resources = {};
    var saved_resources = variable_struct_get(_saved, "resources");
    if (is_struct(saved_resources))
    {
        var keys = variable_struct_get_names(saved_resources);
        for (var i = 0; i < array_length(keys); i++)
        {
            var state = saved_resources[$ keys[i]];
            if (!is_struct(state)) continue;
            var hp = variable_struct_get(state, "hp");
            var stump = variable_struct_get(state, "stump");
            var removed = variable_struct_get(state, "removed");
            resources[$ keys[i]] = { hp: is_numeric(hp) ? hp : 0, stump: stump == true, removed: removed == true };
            var picked_at = variable_struct_get(state, "picked_at");   // 그림자베리를 딴 시각 (scr_wild_time)
            if (is_numeric(picked_at) && picked_at >= 0) resources[$ keys[i]].picked_at = picked_at;
        }
    }
    global.wild_resource_states = { seed: seed, cells: resources };

    var changes = {};
    var saved_changes = variable_struct_get(_saved, "cell_changes");
    if (is_struct(saved_changes))
    {
        var change_keys = variable_struct_get_names(saved_changes);
        for (var c = 0; c < array_length(change_keys); c++)
        {
            var family = saved_changes[$ change_keys[c]];
            var parts = string_split(change_keys[c], "_");
            if (!is_numeric(family) || family < 0 || family >= WILD_FAMILY_COUNT || array_length(parts) != 2) continue;
            if (string_digits(parts[0]) != parts[0] || string_digits(parts[1]) != parts[1]
                || parts[0] == "" || parts[1] == "") continue;
            changes[$ change_keys[c]] = floor(family);
        }
    }
    global.wild_cell_changes = { seed: seed, cells: changes };
}

/// Biome struct at a room position, or undefined outside the generated map.
function wild_world_biome_at(_x, _y)
{
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return undefined;
    var world = global.wild_world;
    var col = floor(_x / world.tile_size);
    var row = floor(_y / world.tile_size);
    if (col < 0 || row < 0 || col >= world.columns || row >= world.rows) return undefined;
    return global.wild_biomes[world.biome_map[row * world.columns + col]];
}

// ---- Noise helpers ---------------------------------------------------------

/// Smooth value noise over the tile grid. _cell is the feature size in tiles.
function wild_noise_create(_world, _cell, _salt)
{
    var cols = ceil(_world.columns / _cell) + 2;
    var rows = ceil(_world.rows / _cell) + 2;
    random_set_seed(_world.seed + _salt * 7919);
    var values = array_create(cols * rows, 0);
    for (var i = 0; i < cols * rows; i++) values[i] = random(1);
    return { cell: _cell, cols: cols, values: values };
}

function wild_noise_sample(_noise, _col, _row)
{
    var fx = _col / _noise.cell;
    var fy = _row / _noise.cell;
    var ix = floor(fx);
    var iy = floor(fy);
    var tx = fx - ix;
    var ty = fy - iy;
    tx = tx * tx * (3 - 2 * tx);
    ty = ty * ty * (3 - 2 * ty);
    var v = _noise.values;
    var i = iy * _noise.cols + ix;
    var top = lerp(v[i], v[i + 1], tx);
    var bottom = lerp(v[i + _noise.cols], v[i + _noise.cols + 1], tx);
    return lerp(top, bottom, ty);
}

/// Loops around 360 degrees, so ring borders close without a seam.
function wild_ring_noise_create(_samples, _amplitude)
{
    var values = array_create(_samples, 0);
    for (var i = 0; i < _samples; i++) values[i] = random_range(-_amplitude, _amplitude);
    return values;
}

function wild_ring_noise_sample(_values, _angle)
{
    var tally = array_length(_values);
    var f = (((_angle mod 360) + 360) mod 360) / 360 * tally;
    var i = floor(f);
    var t = f - i;
    t = t * t * (3 - 2 * t);
    return lerp(_values[i mod tally], _values[(i + 1) mod tally], t);
}

/// Full-screen "로딩 중..." overlay with a decorated progress bar. Drawn in Draw GUI End by
/// obj_title_menu, before it leaves for the wild and while the wild map builds.
function wild_loading_draw(_progress, _alpha)
{
    var gui_w = display_get_gui_width();
    var gui_h = display_get_gui_height();
    // Whole-number scale relative to the 384x216 base screen, so pixels stay crisp at any GUI size.
    var k = max(1, floor(min(gui_w / 384, gui_h / 216)));
    var t = current_time / 1000;
    var progress = clamp(_progress, 0, 1);
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();

    // Background: dark forest green, a little lighter towards the middle.
    draw_set_alpha(_alpha);
    draw_set_color(make_color_rgb(14, 18, 16));
    draw_rectangle(-1, -1, gui_w + 1, gui_h + 1, false);
    draw_set_alpha(_alpha * 0.5);
    draw_set_color(make_color_rgb(26, 36, 28));
    draw_rectangle(0, gui_h * 0.3, gui_w, gui_h * 0.7, false);
    draw_set_alpha(_alpha);

    // Falling leaves drifting across the screen.
    for (var i = 0; i < 18; i++)
    {
        var speed_y = (8 + (i mod 5) * 3) * k;
        var lx = (i * 71 * k + 13 * k) mod gui_w + sin(t * 1.1 + i * 1.7) * 8 * k;
        var ly = ((i * 43 * k + t * speed_y) mod (gui_h + 8 * k)) - 4 * k;
        lx = round(lx / k) * k; ly = round(ly / k) * k;
        draw_set_color(i mod 3 == 0 ? make_color_rgb(78, 132, 60) : (i mod 3 == 1 ? make_color_rgb(52, 98, 50) : make_color_rgb(150, 120, 52)));
        draw_rectangle(lx, ly, lx + 2 * k - 1, ly + k - 1, false);
        draw_rectangle(lx + k, ly + k, lx + 3 * k - 1, ly + 2 * k - 1, false);
    }

    var cx = round(gui_w * 0.5);
    var cy = round(gui_h * 0.5);

    // Bar frame: shadow, bronze and gold rims, dark wood inside.
    var bar_w = 176 * k;
    var bar_h = 8 * k;
    var left = cx - bar_w div 2;
    var top = cy + 4 * k;
    var right = left + bar_w - 1;
    var bottom = top + bar_h - 1;
    var shadow = make_color_rgb(8, 10, 9);
    var bronze = make_color_rgb(112, 74, 40);
    var gold = make_color_rgb(214, 170, 82);
    draw_set_color(shadow);
    draw_rectangle(left - 3 * k, top - 2 * k, right + 3 * k, bottom + 4 * k, false);
    draw_set_color(bronze);
    draw_rectangle(left - 3 * k, top - 3 * k, right + 3 * k, bottom + 3 * k, false);
    draw_set_color(gold);
    draw_rectangle(left - 2 * k, top - 2 * k, right + 2 * k, bottom + 2 * k, false);
    draw_set_color(make_color_rgb(54, 36, 24));
    draw_rectangle(left - k, top - k, right + k, bottom + k, false);
    draw_set_color(make_color_rgb(28, 22, 18));
    draw_rectangle(left, top, right, bottom, false);
    // Corner studs.
    draw_set_color(gold);
    draw_rectangle(left - 5 * k, top + 2 * k, left - 4 * k, bottom - 2 * k, false);
    draw_rectangle(right + 4 * k, top + 2 * k, right + 5 * k, bottom - 2 * k, false);

    // Fill: green with a light top edge, a darker bottom edge and stripes sliding along.
    var fill = round(bar_w / k * progress) * k;
    if (fill > 0)
    {
        var fill_right = left + fill - 1;
        draw_set_color(make_color_rgb(94, 168, 70));
        draw_rectangle(left, top, fill_right, bottom, false);
        draw_set_color(make_color_rgb(70, 132, 56));
        var stripe_shift = floor(t * 12) mod 8;
        for (var sx = -8 + stripe_shift; sx < fill / k; sx += 8)
        {
            var x1 = max(left, left + sx * k);
            var x2 = min(fill_right, left + (sx + 3) * k - 1);
            if (x2 >= x1) draw_rectangle(x1, top + 2 * k, x2, bottom - 2 * k, false);
        }
        draw_set_color(make_color_rgb(176, 232, 128));
        draw_rectangle(left, top, fill_right, top + k - 1, false);
        draw_set_color(make_color_rgb(126, 200, 92));
        draw_rectangle(left, top + k, fill_right, top + 2 * k - 1, false);
        draw_set_color(make_color_rgb(46, 96, 42));
        draw_rectangle(left, bottom - k + 1, fill_right, bottom, false);
    }

    // Text: "로딩 중" with 1 to 3 dots growing, the dots drawn after a fixed base so the word does not shift.
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero != noone && variable_instance_exists(hero, "inventory_font")) draw_set_font(hero.inventory_font);
    else if (instance_exists(obj_title_menu) && variable_instance_exists(obj_title_menu, "panel_font")) draw_set_font(obj_title_menu.panel_font);
    var base_text = "로딩 중";
    var dots = string_repeat(".", 1 + floor(t * 2.5) mod 3);
    var text_w = (string_width(base_text) + string_width("...")) * k;
    var text_x = cx - round(text_w / 2);
    var text_y = top - 14 * k;
    var bob = round(sin(t * 3) * 0.6) * k;
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    draw_set_color(shadow);
    draw_text_transformed(text_x + k, text_y + k + bob, base_text + dots, k, k, 0);
    draw_set_color(make_color_rgb(240, 226, 184));
    draw_text_transformed(text_x, text_y + bob, base_text + dots, k, k, 0);

    // Percentage under the bar.
    draw_set_halign(fa_center);
    draw_set_color(make_color_rgb(170, 160, 128));
    var pk = k > 1 ? k - 1 : 0.75;   // a size smaller than the title text
    draw_text_transformed(cx, bottom + 16 * k, string(floor(progress * 100)) + "%", pk, pk, 0);

    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
}
