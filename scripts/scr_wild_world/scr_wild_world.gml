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
    global.wild_world = undefined;
    item_drops_reset();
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
        map_colours: [],
        water_depth: [],
        explored: [],
        reveal_col: -1,
        reveal_row: -1,
        tilemap: map
    };
    // The minimap and harvesting wait until the map is finished.
    global.wild_world = undefined;
    global.wild_loading = true;
    return { world: world, stage: 0, row: 0, pass: 0, source: undefined, result: undefined,
        spawn: undefined, progress: 0, label: "지형을 그리는 중" };
}

/// Does up to _budget_us microseconds of work. Returns true when the map is complete.
function wild_world_build_step(_job, _budget_us)
{
    var world = _job.world;
    var rows = world.rows;
    var start = get_timer();
    var passes = world.settings.smoothing_passes;
    // Rough share of the total time each stage takes, for the progress bar.
    static weights = [0.02, 0.34, 0.16, 0.16, 0.14, 0.02, 0.16];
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
                if (_job.pass >= passes) { _job.stage = 3; _job.row = 0; break; }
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
            case 3: // autotiles into the tile layer
                wild_world_write_tile_rows(world, _job.row, _job.row + 6);
                _job.row += 6;
                if (_job.row >= rows) { _job.stage = 4; _job.row = 0; }
                break;
            case 4: // minimap colours
                if (_job.row == 0) wild_minimap_build_water(world);
                wild_minimap_colour_rows(world, _job.row, _job.row + 8);
                _job.row += 8;
                if (_job.row >= rows) { _job.stage = 5; _job.row = 0; }
                break;
            case 5: // explored cells (kept for the same seed)
                wild_minimap_prepare_exploration(world);
                _job.stage = 6; _job.row = 1;
                break;
            case 6: // trees, stones, bushes
                if (is_undefined(_job.spawn)) _job.spawn = wild_resources_spawn_begin(world);
                wild_resources_spawn_rows(world, _job.spawn, _job.row, _job.row + 6);
                _job.row += 6;
                if (_job.row >= rows - 2) _job.stage = 7;
                break;
            case 7: // done
                global.wild_world = world;
                global.wild_loading = false;
                wild_world_place_player();
                randomize(); // generation fixed the random seed; give the rest of the game fresh rolls
                minimap_invalidate();
                _job.progress = 1;
                return true;
        }
    }
    // Progress: finished stages plus the share of the current one.
    var done = 0;
    for (var i = 0; i < min(_job.stage, 7); i++) done += weights[i];
    var part = 0;
    if (_job.stage == 1 || _job.stage == 3 || _job.stage == 4 || _job.stage == 6) part = _job.row / rows;
    else if (_job.stage == 2) part = (_job.pass + _job.row / rows) / max(1, passes);
    if (_job.stage < 7) done += weights[_job.stage] * clamp(part, 0, 1);
    _job.progress = clamp(done, 0, 0.99);
    static labels = ["지형을 그리는 중", "지형을 그리는 중", "지형을 다듬는 중", "타일을 까는 중",
        "지도를 만드는 중", "지도를 만드는 중", "나무와 돌을 심는 중", "거의 다 됐어요"];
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
    for (var row = _row_from; row < min(_row_to, _world.rows); row++)
    {
        for (var col = 0; col < columns; col++)
        {
            var px = col + 0.5;
            var py = row + 0.5;
            var dist = point_distance(_world.center_col, _world.center_row, px, py);
            var angle = point_direction(_world.center_col, _world.center_row, px, py);

            var biome_index = uncharted;
            var edge = 999; // tiles left before this cell's ring border
            for (var r = 0; r < ring_count; r++)
            {
                var border = rings[r].outer + wild_ring_noise_sample(_world.ring_borders[r], angle);
                if (dist >= border) continue;
                edge = border - dist;
                var wedge = _world.wedges[r];
                var local = angle - wedge.rotation + sin(dist * 0.07 + wedge.phase) * sway;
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

/// Picks the 47-tile autotile frame for every cell, like terrain_autotile_index in scr_terrain,
/// but from the family array so the whole map is drawn in one pass.
function wild_world_write_tiles(_world)
{
    wild_world_write_tile_rows(_world, 0, _world.rows);
}

function wild_world_write_tile_rows(_world, _row_from, _row_to)
{
    terrain_autotile_initialize();
    var lookup = global.terrain_autotile_lookup;
    var sets = global.terrain_autotile_families;
    var map = _world.tilemap;
    var fam = _world.family_map;
    var columns = _world.columns;
    var rows = _world.rows;
    for (var row = _row_from; row < min(_row_to, rows); row++)
    {
        for (var col = 0; col < columns; col++)
        {
            var i = row * columns + col;
            var f = fam[i];
            // Cells outside the map count as the same family, so the map edge has no frame.
            var has_n = row > 0;
            var has_s = row < rows - 1;
            var has_w = col > 0;
            var has_e = col < columns - 1;
            var north = !has_n || fam[i - columns] == f;
            var south = !has_s || fam[i + columns] == f;
            var west = !has_w || fam[i - 1] == f;
            var east = !has_e || fam[i + 1] == f;
            var mask = (north ? 1 : 0) | (east ? 4 : 0) | (south ? 16 : 0) | (west ? 64 : 0);
            if (north && east && (!has_n || !has_e || fam[i - columns + 1] == f)) mask |= 2;
            if (east && south && (!has_s || !has_e || fam[i + columns + 1] == f)) mask |= 8;
            if (south && west && (!has_s || !has_w || fam[i + columns - 1] == f)) mask |= 32;
            if (west && north && (!has_n || !has_w || fam[i - columns - 1] == f)) mask |= 128;
            tilemap_set(map, sets[f][lookup[mask]], col, row);
        }
    }
}

/// Moves the hero (if the room has one) and the camera to the start forest camp.
function wild_world_place_player()
{
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return;
    var world = global.wild_world;
    with (obj_main_chr_girl)
    {
        // spawn_x/spawn_y is where the feet stand.
        var foot_offset = (sprite_get_bbox_bottom(sprite_index) - sprite_get_yoffset(sprite_index)) * image_yscale;
        x = world.spawn_x;
        y = world.spawn_y - foot_offset;
        depth = -round(world.spawn_y);
    }
    if (view_enabled && view_camera[0] != -1)
    {
        var camera = view_camera[0];
        var width = camera_get_view_width(camera);
        var height = camera_get_view_height(camera);
        camera_set_view_pos(camera,
            clamp(world.spawn_x - width * 0.5, 0, max(0, room_width - width)),
            clamp(world.spawn_y - height * 0.5, 0, max(0, room_height - height)));
    }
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
