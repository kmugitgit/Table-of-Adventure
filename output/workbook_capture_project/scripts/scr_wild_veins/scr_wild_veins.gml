/// 광맥(작은 바이옴), 청크, 광석 보장 스폰, F3 좌표·F4 청크 격자 (야생 룸 rm_survival).
///
/// - 광맥: 돌바닥과 돌 벽으로 이루어진, 작지도 크지도 않은 지역입니다. 지도에 이름은 나오지 않습니다
///   (바이옴 목록에 없고, 시작의 숲 지형 그리기 안에서만 처리합니다).
///   맵을 만들 때 시작의 숲 안에 무작위로 놓이며, 반드시 하나 이상 나오고, 그 뒤로는 청크마다 1% 확률로 더 생깁니다.
///   광맥 안에서는 돌·구리·철 광석 스폰 확률이 5배입니다 (scr_wild_biomes의 boost, wild_resources_spawn_rows).
/// - 청크: 맵 타일 16x16 묶음 (마인크래프트처럼). 청크 번호는 맵 왼쪽 위 타일(0, 0)에서 셉니다.
/// - 광석 보장: 청크 9개(3x3, 타일 48x48)마다 돌·구리·철 광석이 하나 이상 있도록, 자연 스폰 뒤에 모자란 곳에
///   하나를 더 둡니다. 종류는 돌 60% / 구리 25% / 철 15% (wild_resources_spawn_guarantee).
/// - F3: 미니맵 아래에 좌표 표시, F4: 청크 격자 표시 (9청크 경계는 노란 굵은 선).

#macro WILD_CHUNK_TILES 16        // 청크 한 변 (타일)
#macro WILD_GROUP_CHUNKS 3        // 광석 보장 구역 한 변 (청크): 3x3 = 9청크
#macro WILD_VEIN_CHANCE_PER_CHUNK 0.01
#macro WILD_VEIN_MIN_DIST 36      // 맵 중심(시작 캠프)에서 이만큼(타일) 안에는 광맥이 없습니다
#macro WILD_VEIN_MAX_DIST 118     // 시작의 숲 가장자리에 걸리지 않도록 바깥 한계
#macro WILD_VEIN_SEPARATION 34    // 광맥 중심끼리 최소 간격 (타일)

// ---- 광맥 계획 ----------------------------------------------------------------------

/// 시작의 숲 지형 준비 단계(wild_prepare_start_forest)에서 부릅니다: 광맥 중심·크기를 정하고
/// world.vein_map(광맥 안 칸 표시)을 만듭니다. 같은 시드면 같은 광맥입니다.
function wild_veins_plan(_world)
{
    var veins = [];
    _world.vein_map = array_create(_world.columns * _world.rows, false);
    random_set_seed(_world.seed + 910);
    var tries = 0;
    // 1) 반드시 하나: 겹치지 않는 자리가 나올 때까지 굴립니다.
    while (array_length(veins) < 1 && tries < 200)
    {
        tries++;
        var angle = random(360);
        var dist = random_range(WILD_VEIN_MIN_DIST, WILD_VEIN_MAX_DIST);
        wild_vein_try_add(_world, veins, _world.center_col + lengthdir_x(dist, angle), _world.center_row + lengthdir_y(dist, angle));
    }
    // 2) 그 뒤로는 청크마다 1%: 걸린 청크 안의 무작위 자리에 만듭니다.
    var chunk_columns = ceil(_world.columns / WILD_CHUNK_TILES);
    var chunk_rows = ceil(_world.rows / WILD_CHUNK_TILES);
    for (var cy = 0; cy < chunk_rows; cy++)
        for (var cx = 0; cx < chunk_columns; cx++)
        {
            if (random(1) >= WILD_VEIN_CHANCE_PER_CHUNK) continue;
            var col = (cx + random(1)) * WILD_CHUNK_TILES;
            var row = (cy + random(1)) * WILD_CHUNK_TILES;
            wild_vein_try_add(_world, veins, col, row);
        }
    return veins;
}

/// 중심이 (_col, _row)인 광맥을 더합니다. 시작의 숲 안이고 다른 광맥과 충분히 떨어져 있을 때만 (true).
function wild_vein_try_add(_world, _veins, _col, _row)
{
    var dist = point_distance(_world.center_col, _world.center_row, _col, _row);
    if (dist < WILD_VEIN_MIN_DIST || dist > WILD_VEIN_MAX_DIST) return false;
    for (var v = 0; v < array_length(_veins); v++)
        if (point_distance(_veins[v].col, _veins[v].row, _col, _row) < WILD_VEIN_SEPARATION) return false;
    array_push(_veins, {
        col: _col, row: _row, radius: random_range(8.5, 11.5),
        phase_a: random(2 * pi), phase_b: random(2 * pi)
    });
    return true;
}

/// 시작의 숲의 한 칸이 광맥 안이면 그 칸의 지형(돌 벽 / 돌바닥), 아니면 -1.
/// 광맥 안 칸은 world.vein_map에 표시됩니다. 길(흙)과 캠프는 이 함수보다 먼저 정해지므로 그대로 남습니다.
function wild_vein_paint(_world, _data, _col, _row)
{
    var veins = _data.veins;
    for (var v = 0; v < array_length(veins); v++)
    {
        var vein = veins[v];
        var dx = _col + 0.5 - vein.col;
        var dy = _row + 0.5 - vein.row;
        if (abs(dx) > vein.radius * 1.4 || abs(dy) > vein.radius * 1.4) continue;
        var d = sqrt(dx * dx + dy * dy);
        var angle = point_direction(0, 0, dx, dy) * pi / 180;
        // 가장자리가 동그랗지 않고 울퉁불퉁하게
        var reach = vein.radius * (0.86 + 0.14 * sin(angle * 3 + vein.phase_a) + 0.08 * sin(angle * 5 + vein.phase_b));
        if (d > reach) continue;
        _world.vein_map[_row * _world.columns + _col] = true;
        // 가운데와 바깥 가장자리는 열어 두고, 그 사이 띠에 돌 벽 덩어리를 세웁니다.
        if (d > reach * 0.3 && d < reach * 0.82)
        {
            var rock = wild_noise_sample(_data.rocks, _col, _row) * 0.78 + wild_noise_sample(_data.rock_detail, _col, _row) * 0.22;
            if (rock > 0.55) return WILD_WALL_STONE;
        }
        return WILD_STONE;
    }
    return -1;
}

/// 광맥 안 칸이면 true (스폰 확률 5배 판정용).
function wild_vein_at(_world, _col, _row)
{
    if (!variable_struct_exists(_world, "vein_map")) return false;
    return _world.vein_map[_row * _world.columns + _col];
}

// ---- 청크 ----------------------------------------------------------------------------

function wild_chunk_of(_col, _row)
{
    return { cx: _col div WILD_CHUNK_TILES, cy: _row div WILD_CHUNK_TILES };
}

// ---- 광석 보장 스폰 ------------------------------------------------------------------

/// 구역(9청크)별 돌·구리·철 광석 수를 셉니다. wild_resources_spawn_rows가 놓을 때마다 부릅니다
/// (이미 캐서 없어진 자리도 센다: 다시 만들 때 광석이 새로 생기지 않게).
function wild_spawn_note_node(_spawn, _kind, _col, _row)
{
    if (_kind != "stone" && _kind != "copper_ore" && _kind != "iron_ore") return;
    var size = WILD_CHUNK_TILES * WILD_GROUP_CHUNKS;
    var key = string(_col div size) + "_" + string(_row div size);
    _spawn.group_counts[$ key] = (variable_struct_exists(_spawn.group_counts, key) ? _spawn.group_counts[$ key] : 0) + 1;
}

/// 자연 스폰이 끝난 뒤: 광석이 하나도 없는 9청크 구역마다 돌 60% / 구리 25% / 철 15%로 하나를 놓습니다.
/// 시작의 숲에 놓을 자리가 없는 구역(물 바깥 등)은 건너뜁니다. 시드로 굴려서 같은 맵이면 같은 자리입니다.
function wild_resources_spawn_guarantee(_world, _spawn)
{
    var forest = wild_biome_find("start_forest");
    if (is_undefined(forest)) return;
    var size = WILD_CHUNK_TILES * WILD_GROUP_CHUNKS;
    var rule = { on: [WILD_GRASS, WILD_DIRT, WILD_STONE], gap: 1 };
    random_set_seed(_world.seed + 7770);
    for (var gy = 0; gy * size < _world.rows; gy++)
        for (var gx = 0; gx * size < _world.columns; gx++)
        {
            var key = string(gx) + "_" + string(gy);
            // 종류는 구역마다 먼저 굴려 둡니다 (자리가 있든 없든 다음 구역의 굴림이 밀리지 않게).
            var roll = random(1);
            var kind = roll < 0.60 ? "stone" : (roll < 0.85 ? "copper_ore" : "iron_ore");
            if (variable_struct_exists(_spawn.group_counts, key) && _spawn.group_counts[$ key] > 0) continue;
            var x0 = gx * size;
            var y0 = gy * size;
            for (var attempt = 0; attempt < 300; attempt++)
            {
                var col = irandom_range(max(1, x0), min(_world.columns - 3, x0 + size - 1));
                var row = irandom_range(max(1, y0), min(_world.rows - 3, y0 + size - 1));
                if (point_distance(_world.center_col, _world.center_row, col + 0.5, row + 0.5) < 9) continue;
                if (wild_resource_place(_world, _spawn, kind, col, row, rule, forest.index)) break;
            }
        }
}

// ---- F3 좌표 / F4 청크 격자 ------------------------------------------------------------

function wild_debug_state()
{
    if (!variable_global_exists("wild_debug") || !is_struct(global.wild_debug)) global.wild_debug = { coords: false, grid: false };
    return global.wild_debug;
}

/// F3: 좌표 표시, F4: 청크 격자 (야생 컨트롤러 Step에서 부릅니다).
function wild_debug_step()
{
    var state = wild_debug_state();
    if (keyboard_check_pressed(vk_f3)) state.coords = !state.coords;
    if (keyboard_check_pressed(vk_f4)) state.grid = !state.grid;
}

/// 주인공이 선 칸의 좌표 글자들 (미니맵 아래에 한 줄씩 그립니다).
function wild_debug_lines(_hero)
{
    var world = global.wild_world;
    var cell = wild_map_hero_cell(_hero);
    var col = clamp(floor(cell.col), 0, world.columns - 1);
    var row = clamp(floor(cell.row), 0, world.rows - 1);
    var chunk = wild_chunk_of(col, row);
    var group_size = WILD_GROUP_CHUNKS;
    return [
        "좌표 X " + string(floor(cell.col - world.center_col)) + "  Y " + string(floor(world.center_row - cell.row)),
        "타일 " + string(col) + ", " + string(row),
        "청크 " + string(chunk.cx) + ", " + string(chunk.cy) + " (칸 " + string(col mod WILD_CHUNK_TILES) + ", " + string(row mod WILD_CHUNK_TILES) + ")",
        "구역 " + string(chunk.cx div group_size) + ", " + string(chunk.cy div group_size) + " (9청크)"
    ];
}

/// F3가 켜져 있으면 작은 지도 밑에 오른쪽 맞춤으로 그립니다. _top: 첫 줄의 y.
function wild_debug_draw_coords(_view, _hero, _top, _scale)
{
    if (!wild_debug_state().coords) return;
    var lines = wild_debug_lines(_hero);
    var right = _view.left + _view.w;
    var line_y = _top;
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    for (var i = 0; i < array_length(lines); i++)
    {
        var pad = round(6 * _view.scale);
        var w = string_width(lines[i]) * _scale + pad * 2;
        var h = string_height(lines[i]) * _scale + pad;
        wild_map_draw_plate(right - w, line_y, lines[i], _scale);
        line_y += h + round(3 * _view.scale);
    }
}

/// F4가 켜져 있으면 화면(GUI) 위에 청크 경계선을 긋습니다. 9청크 경계는 노란 굵은 선, 청크 번호는 각 청크 왼쪽 위.
function wild_debug_draw_grid(_controller)
{
    if (!wild_debug_state().grid) return;
    if (view_camera[0] == -1) return;
    var camera = view_camera[0];
    var vx = camera_get_view_x(camera);
    var vy = camera_get_view_y(camera);
    var vw = camera_get_view_width(camera);
    var vh = camera_get_view_height(camera);
    var gui_w = display_get_gui_width();
    var gui_h = display_get_gui_height();
    var sx = gui_w / vw;
    var sy = gui_h / vh;
    var chunk_px = WILD_CHUNK_TILES * 16;
    var thin = max(1, round(min(sx, sy) * 0.5));
    var old_alpha = draw_get_alpha();
    var old_colour = draw_get_color();
    var old_font = draw_get_font();
    var old_h = draw_get_halign();
    var old_v = draw_get_valign();
    draw_set_font(_controller.panel_font);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    var first_cx = floor(vx / chunk_px);
    var last_cx = floor((vx + vw) / chunk_px);
    var first_cy = floor(vy / chunk_px);
    var last_cy = floor((vy + vh) / chunk_px);
    for (var cx = first_cx; cx <= last_cx + 1; cx++)
    {
        var gx = (cx * chunk_px - vx) * sx;
        var group = cx mod WILD_GROUP_CHUNKS == 0;
        draw_set_alpha(group ? 0.85 : 0.5);
        draw_set_color(group ? make_color_rgb(255, 214, 90) : c_white);
        var w = group ? thin * 2 : thin;
        draw_rectangle(round(gx), 0, round(gx) + w - 1, gui_h, false);
    }
    for (var cy = first_cy; cy <= last_cy + 1; cy++)
    {
        var gy = (cy * chunk_px - vy) * sy;
        var group = cy mod WILD_GROUP_CHUNKS == 0;
        draw_set_alpha(group ? 0.85 : 0.5);
        draw_set_color(group ? make_color_rgb(255, 214, 90) : c_white);
        var h = group ? thin * 2 : thin;
        draw_rectangle(0, round(gy), gui_w, round(gy) + h - 1, false);
    }
    for (var cy = first_cy; cy <= last_cy; cy++)
        for (var cx = first_cx; cx <= last_cx; cx++)
        {
            if (cx < 0 || cy < 0) continue;
            wild_map_text(round((cx * chunk_px - vx) * sx) + 4, round((cy * chunk_px - vy) * sy) + 3,
                string(cx) + ", " + string(cy), max(1, floor(min(sx, sy) * 0.5)), c_white);
        }
    draw_set_alpha(old_alpha);
    draw_set_color(old_colour);
    draw_set_font(old_font);
    draw_set_halign(old_h);
    draw_set_valign(old_v);
}
