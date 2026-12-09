/// 야생(rm_survival) 시간 시스템
///
/// - 시간은 obj_title_menu.game_minutes(인게임 시간)를 그대로 씁니다. 실제 1초에 1분이 흐릅니다.
/// - 시간대: 오전 06:00 ~ 11:50, 오후 12:00 ~ 20:50, 밤 21:00 ~ 05:50.
/// - 화면 위 가운데에 야생·식당 안 시계(시각만 표시)를 그립니다 (wild_time_draw_hud).
/// - 농장과 같은 시간대 색감(ui_daylight_sample)으로 화면을 어둡게 하고, 횃불 주변은 밝게 비춥니다
///   (wild_light_draw). 손에 든 횃불도 주변을 조금 밝힙니다.
/// - 횃불은 바닥뿐 아니라 벽 옆면에도 설치할 수 있습니다 (코어키퍼·테라리아의 벽 횃불).
/// - 그림자베리 덤불: 딴 뒤 처음 오는 밤 12시(00:00)에 다시 열매가 가득 찹니다.
/// - 나무 묘목: 야생에 심고 24시간이 지나면 나무로 자랍니다.

#macro WILD_DAY_MINUTES 1440
#macro WILD_MORNING_START 360      // 06:00
#macro WILD_AFTERNOON_START 720    // 12:00
#macro WILD_NIGHT_START 1260       // 21:00
#macro WILD_PHASE_MORNING 0
#macro WILD_PHASE_AFTERNOON 1
#macro WILD_PHASE_NIGHT 2
#macro WILD_BERRY_REGROW_MINUTES 1440   // 그림자베리: 24시간
#macro WILD_SAPLING_GROW_MINUTES 1440   // 나무 묘목: 24시간
#macro WILD_TORCH_LIGHT_RADIUS 104      // 횃불 빛 반경 (방 픽셀, 가장자리는 어둠에 서서히 녹아듭니다)
#macro WILD_HELD_TORCH_LIGHT_RADIUS 68  // 손에 든 횃불 빛 반경
#macro WILD_LIGHT_MAX_DISTANCE 480     // 주인공에서 30칸(30 x 16px)보다 먼 횃불은 빛을 끕니다 (방 픽셀)
#macro WILD_NIGHT_DARKEN 0.6            // 밤 화면 밝기 배율 (작을수록 더 어두움)

// ---- 시간 계산 -------------------------------------------------------------------

/// 지금 인게임 시간(분, 게임 시작부터 누적).
function wild_time_now()
{
    if (instance_exists(obj_title_menu)) return obj_title_menu.game_minutes;
    return WILD_MORNING_START;
}

/// 하루 중 분(0~1439).
function wild_time_of_day(_total)
{
    var m = floor(_total) mod WILD_DAY_MINUTES;
    return m < 0 ? m + WILD_DAY_MINUTES : m;
}

/// 시간대: WILD_PHASE_MORNING(오전), WILD_PHASE_AFTERNOON(오후), WILD_PHASE_NIGHT(밤).
function wild_time_phase(_total)
{
    var m = wild_time_of_day(_total);
    if (m >= WILD_MORNING_START && m < WILD_AFTERNOON_START) return WILD_PHASE_MORNING;
    if (m >= WILD_AFTERNOON_START && m < WILD_NIGHT_START) return WILD_PHASE_AFTERNOON;
    return WILD_PHASE_NIGHT;
}

function wild_time_phase_name(_phase)
{
    static names = ["오전", "오후", "밤"];
    return names[clamp(_phase, 0, 2)];
}

function wild_time_is_night(_total)
{
    return wild_time_phase(_total) == WILD_PHASE_NIGHT;
}

/// 24시간 표기, 10분 단위: "06:00", "14:30", "21:50".
function wild_time_text(_total)
{
    var m = wild_time_of_day(_total);
    var hours = m div 60;
    var tens = (m mod 60) div 10;
    return (hours < 10 ? "0" : "") + string(hours) + ":" + string(tens) + "0";
}

/// 지금 시간대가 얼마나 지났는지 (0~1).
function wild_time_phase_progress(_total)
{
    var m = wild_time_of_day(_total);
    switch (wild_time_phase(_total))
    {
        case WILD_PHASE_MORNING: return (m - WILD_MORNING_START) / (WILD_AFTERNOON_START - WILD_MORNING_START);
        case WILD_PHASE_AFTERNOON: return (m - WILD_AFTERNOON_START) / (WILD_NIGHT_START - WILD_AFTERNOON_START);
    }
    var into_night = m >= WILD_NIGHT_START ? m - WILD_NIGHT_START : m + WILD_DAY_MINUTES - WILD_NIGHT_START;
    return into_night / (WILD_DAY_MINUTES - WILD_NIGHT_START + WILD_MORNING_START);
}

/// _ready 이후(같은 순간 포함) 처음으로 밤인 순간. 이미 밤이면 _ready 그대로입니다.
function wild_time_first_night_from(_ready)
{
    if (wild_time_is_night(_ready)) return _ready;
    return _ready - wild_time_of_day(_ready) + WILD_NIGHT_START;
}

// ---- 시계 HUD (화면 위 가운데) -----------------------------------------------------------

#macro WILD_CLOCK_W 60
#macro WILD_CLOCK_H 20

/// 시계 패널의 화면 배율 (농장 시계·골드 패널과 같은 규칙).
function wild_time_hud_scale(_menu)
{
    var gui_w = display_get_gui_width();
    var gui_h = display_get_gui_height();
    var scale = min(gui_w / 960, gui_h / 540) * _menu.ui_percent / 100;
    return min(scale, gui_w / 240, gui_h / 108);
}

/// 하늘 창 색 (위, 아래). 시간에 따라 부드럽게 바뀝니다.
function wild_time_sky_colours(_minute_of_day)
{
    // [분, 위 R,G,B, 아래 R,G,B]
    static keys = [
        [   0,  18,  22,  52,   40,  44,  92],
        [ 300,  18,  22,  52,   40,  44,  92],
        [ 360,  96,  82, 140,  236, 150, 120],
        [ 450, 110, 170, 230,  250, 214, 170],
        [ 540,  84, 160, 232,  170, 220, 246],
        [1020,  84, 160, 232,  170, 220, 246],
        [1110,  98, 108, 190,  252, 170,  96],
        [1200,  60,  50, 110,  210,  96,  88],
        [1260,  18,  22,  52,   40,  44,  92],
        [1440,  18,  22,  52,   40,  44,  92]
    ];
    var m = clamp(_minute_of_day, 0, 1439.999);
    for (var i = 0; i < array_length(keys) - 1; i++)
    {
        var a = keys[i];
        var b = keys[i + 1];
        if (m >= a[0] && m <= b[0])
        {
            var t = (m - a[0]) / max(1, b[0] - a[0]);
            return {
                top: make_color_rgb(lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t)),
                bottom: make_color_rgb(lerp(a[4], b[4], t), lerp(a[5], b[5], t), lerp(a[6], b[6], t))
            };
        }
    }
    return { top: c_black, bottom: c_black };
}

/// obj_title_menu Draw GUI End에서 부릅니다. 야생에서만 화면 위 가운데에 시계를 그립니다.
function wild_time_draw_hud(_menu)
{
    // 야생과 식당 안(rm_restaurant_inside)에서 보입니다. 시간은 어느 방에 있든 같은 게임 시계입니다.
    if (room != rm_survival && room != rm_restaurant_inside) return;
    if (room == rm_survival && wild_world_loading()) return;
    if (_menu.menu_page == TitleMenuPage.Title) return;
    if (variable_global_exists("minimap") && global.minimap.expanded) return;
    if (!instance_exists(obj_main_chr_girl)) return;

    if (!variable_instance_exists(_menu, "wild_clock_surface"))
    {
        _menu.wild_clock_surface = -1;
        _menu.wild_clock_last_text = "";
        _menu.wild_clock_tick = 0;
    }
    if (!surface_exists(_menu.wild_clock_surface))
        _menu.wild_clock_surface = surface_create(WILD_CLOCK_W + 2, WILD_CLOCK_H + 3);
    if (!surface_exists(_menu.wild_clock_surface)) return;

    var total = wild_time_now();
    var dt = ui_dt();
    // 10분이 넘어갈 때마다 숫자가 살짝 내려앉습니다.
    var time_text = wild_time_text(total);
    if (time_text != _menu.wild_clock_last_text)
    {
        if (_menu.wild_clock_last_text != "") _menu.wild_clock_tick = 1;
        _menu.wild_clock_last_text = time_text;
    }
    _menu.wild_clock_tick = max(0, _menu.wild_clock_tick - dt * 5);

    var old_filter = gpu_get_texfilter();
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    gpu_set_texfilter(false);
    draw_set_alpha(1);

    var W = WILD_CLOCK_W;
    var H = WILD_CLOCK_H;
    var ink = make_color_rgb(31, 22, 18);
    var rim = make_color_rgb(163, 112, 61);
    var wood_dark = make_color_rgb(76, 47, 29);
    var wood = make_color_rgb(98, 65, 39);
    var cream = make_color_rgb(248, 224, 177);

    if (surface_set_target(_menu.wild_clock_surface))
    {
        draw_clear_alpha(c_black, 0);
        // 그림자와 테두리 (모서리 1px을 깎은 나무 패널)
        draw_set_color(ink);
        draw_rectangle(3, 3, W + 1, H + 2, false);
        draw_rectangle(1, 0, W - 2, H - 1, false);
        draw_rectangle(0, 1, W - 1, H - 2, false);
        draw_set_color(rim);
        draw_rectangle(2, 1, W - 3, H - 2, false);
        draw_rectangle(1, 2, W - 2, H - 3, false);
        draw_set_color(wood_dark);
        draw_rectangle(3, 3, W - 4, H - 4, false);
        draw_set_color(wood);
        draw_rectangle(4, 4, W - 5, H - 5, false);

        // 시각 (24시간, 10분 단위)
        draw_set_font(_menu.panel_font);
        draw_set_valign(fa_middle);
        draw_set_halign(fa_center);
        var text_x = round(W * 0.5);
        var text_y = round(H * 0.5) + round(_menu.wild_clock_tick);   // 10분이 바뀔 때 1px 내려앉음
        draw_set_color(ink);
        ui_draw_text_smooth(text_x + 1, text_y + 1, time_text, 1, 1, 0);
        draw_set_color(cream);
        ui_draw_text_smooth(text_x, text_y, time_text, 1, 1, 0);

        surface_reset_target();

        var scale = wild_time_hud_scale(_menu);
        var draw_scale = scale;
        var gui_w = display_get_gui_width();
        var margin = max(6, round(10 * scale));
        var dx = round(gui_w * 0.5 - (W + 2) * draw_scale * 0.5);
        var smooth_state = ui_smooth_begin(draw_scale);
        draw_surface_ext(_menu.wild_clock_surface, dx, margin, draw_scale, draw_scale, 0, c_white, 1);
        ui_smooth_end(smooth_state);
    }

    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
}

// ---- 어두워짐과 횃불 빛 -------------------------------------------------------------

/// 방 좌표 → GUI 좌표.
function wild_room_to_gui(_x, _y)
{
    var cam = view_camera[0];
    var vw = camera_get_view_width(cam);
    var vh = camera_get_view_height(cam);
    return {
        x: (_x - camera_get_view_x(cam)) * display_get_gui_width() / max(1, vw),
        y: (_y - camera_get_view_y(cam)) * display_get_gui_height() / max(1, vh),
        scale: display_get_gui_width() / max(1, vw)
    };
}

/// 설치된 횃불 불꽃의 방 좌표.
function wild_torch_flame_point(_inst)
{
    if (variable_instance_exists(_inst, "wall_mounted") && _inst.wall_mounted)
        return { x: _inst.x, y: _inst.y - 8 };
    return { x: _inst.x, y: _inst.y - 8 };
}

/// 빛 하나를 그립니다 (bm_max로 밝은 쪽만 남김). _base는 그 자리의 어둠 색.
function wild_light_blob(_x, _y, _radius, _warm, _base)
{
    // 겹겹의 고리로 중심에서 가장자리까지 부드럽게 식는 빛 (가장자리는 어둠 색과 같아 경계가 없습니다).
    static rings = 10;
    static segments = 28;
    var core = merge_colour(_warm, c_white, 0.3);
    draw_primitive_begin(pr_trianglelist);
    for (var i = 0; i < rings; i++)
    {
        var t0 = i / rings;
        var t1 = (i + 1) / rings;
        var c0 = merge_colour(_base, core, power(1 - t0, 2.4));
        var c1 = merge_colour(_base, core, power(1 - t1, 2.4));
        var r0 = _radius * t0;
        var r1 = _radius * t1;
        for (var k = 0; k < segments; k++)
        {
            var a0 = 360 * k / segments;
            var a1 = 360 * (k + 1) / segments;
            var x00 = _x + lengthdir_x(r0, a0), y00 = _y + lengthdir_y(r0, a0);
            var x01 = _x + lengthdir_x(r0, a1), y01 = _y + lengthdir_y(r0, a1);
            var x10 = _x + lengthdir_x(r1, a0), y10 = _y + lengthdir_y(r1, a0);
            var x11 = _x + lengthdir_x(r1, a1), y11 = _y + lengthdir_y(r1, a1);
            draw_vertex_colour(x00, y00, c0, 1);
            draw_vertex_colour(x10, y10, c1, 1);
            draw_vertex_colour(x11, y11, c1, 1);
            if (i > 0)
            {
                draw_vertex_colour(x00, y00, c0, 1);
                draw_vertex_colour(x11, y11, c1, 1);
                draw_vertex_colour(x01, y01, c0, 1);
            }
        }
    }
    draw_primitive_end();
}

/// 밤에만 화면을 더 어둡게 합니다 (낮 색은 그대로). 야생 전용이라 농장의 밤은 바뀌지 않습니다.
function wild_night_tint(_colour)
{
    var darkness = 1 - colour_get_value(_colour) / 255;
    var night = clamp((darkness - 0.05) / 0.25, 0, 1);
    var k = lerp(1, WILD_NIGHT_DARKEN, night);
    return make_color_rgb(colour_get_red(_colour) * k, colour_get_green(_colour) * k, colour_get_blue(_colour) * k);
}

/// obj_title_menu Draw GUI Begin에서 부릅니다. 농장과 같은 시간대 색감을 곱셈으로 입히되,
/// 횃불 주변은 어둠 색 대신 따뜻한 빛 색을 써서 밝게 남깁니다.
function wild_light_draw(_menu, _minute_of_day)
{
    static u_lights = shader_get_uniform(sh_wild_light, "u_lights");
    static u_count = shader_get_uniform(sh_wild_light, "u_count");
    static u_base = shader_get_uniform(sh_wild_light, "u_base");
    static u_warm = shader_get_uniform(sh_wild_light, "u_warm");
    static packed = array_create(64 * 3, 0);
    if (room != rm_survival || wild_world_loading()) return;
    if (!variable_global_exists("ui_daylight_enabled")) global.ui_daylight_enabled = true;
    if (!global.ui_daylight_enabled) return;
    if (view_camera[0] == -1) return;

    var sample = ui_daylight_sample(_minute_of_day);
    sample.colour = wild_night_tint(sample.colour);
    sample.vignette *= 1.15;
    var gui_w = display_get_gui_width();
    var gui_h = display_get_gui_height();
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();

    if (sample.colour != c_white)
    {
        // 반 해상도 빛 지도: 어둠 색으로 채우고, 빛 자리에 밝은 색을 그립니다.
        var lw = max(1, ceil(gui_w / 2));
        var lh = max(1, ceil(gui_h / 2));
        if (!variable_instance_exists(_menu, "wild_light_surface")) _menu.wild_light_surface = -1;
        if (surface_exists(_menu.wild_light_surface)
            && (surface_get_width(_menu.wild_light_surface) != lw || surface_get_height(_menu.wild_light_surface) != lh))
            surface_free(_menu.wild_light_surface);
        if (!surface_exists(_menu.wild_light_surface)) _menu.wild_light_surface = surface_create(lw, lh);

        if (surface_exists(_menu.wild_light_surface) && surface_set_target(_menu.wild_light_surface))
        {
            var cam = view_camera[0];
            var vx = camera_get_view_x(cam);
            var vy = camera_get_view_y(cam);
            var vw = camera_get_view_width(cam);
            var vh = camera_get_view_height(cam);
            var k = lw / max(1, vw);   // 방 픽셀 → 빛 지도 픽셀
            var flicker_time = current_time / 1000;
            // 주인공 기준: 너무 먼 횃불은 빛을 끄고, 남은 것 중 가까운 순서로 최대 64개만 씁니다.
            var hero = instance_find(obj_main_chr_girl, 0);
            var ref_x = hero != noone ? hero.x : vx + vw * 0.5;
            var ref_y = hero != noone ? hero.y : vy + vh * 0.5;
            var max_dist = WILD_LIGHT_MAX_DISTANCE;
            var lights = [];
            with (obj_torch)
            {
                if (!variable_instance_exists(id, "placed_record")) continue;
                var flame = wild_torch_flame_point(id);
                var r = WILD_TORCH_LIGHT_RADIUS;
                var dist = point_distance(flame.x, flame.y, ref_x, ref_y);
                if (dist > max_dist) continue;
                if (flame.x < vx - r || flame.x > vx + vw + r || flame.y < vy - r || flame.y > vy + vh + r) continue;
                // 횃불마다 흔들림이 어긋나도록 위치로 위상을 정합니다. 아주 느리고 작게 움직입니다.
                var flick_phase = flame.x * 0.37 + flame.y * 0.21;
                var flick = 1 + 0.018 * sin(flicker_time * 2.6 + flick_phase) + 0.01 * sin(flicker_time * 4.7 + flick_phase * 1.3);
                array_push(lights, { x: (flame.x - vx) * k, y: (flame.y - vy) * k, r: r * flick * k, d: dist });
            }
            if (array_length(lights) > 64)
            {
                array_sort(lights, function(_a, _b) { return _a.d - _b.d; });
                array_resize(lights, 64);
            }
            var count = array_length(lights);
            for (var li = 0; li < count; li++)
            {
                packed[li * 3] = lights[li].x;
                packed[li * 3 + 1] = lights[li].y;
                packed[li * 3 + 2] = lights[li].r;
            }
            // 손에 든 횃불도 주변을 조금 밝힙니다 (항상 포함).
            if (hero != noone && placeable_held_item(hero) == "obj_torch")
            {
                if (count >= 64) count = 63;
                var hr = WILD_HELD_TORCH_LIGHT_RADIUS * (1 + 0.015 * sin(flicker_time * 3.1));
                packed[count * 3] = (hero.x - vx) * k;
                packed[count * 3 + 1] = (hero.y - 4 - vy) * k;
                packed[count * 3 + 2] = hr * k;
                count++;
            }
            draw_clear(sample.colour);
            if (count > 0)
            {
                shader_set(sh_wild_light);
                shader_set_uniform_f_array(u_lights, packed);
                shader_set_uniform_f(u_count, count);
                shader_set_uniform_f(u_base, colour_get_red(sample.colour) / 255, colour_get_green(sample.colour) / 255, colour_get_blue(sample.colour) / 255);
                shader_set_uniform_f(u_warm, 1, 0.89, 0.70);
                draw_set_color(c_white);
                draw_rectangle(0, 0, lw, lh, false);
                shader_reset();
            }
            surface_reset_target();

            // 곱셈 합성: 화면색 × 빛 지도 (빛 지도는 절반 크기라 부드럽게 늘어납니다)
            var old_filter = gpu_get_texfilter();
            gpu_set_texfilter(true);
            gpu_set_blendmode_ext(bm_dest_colour, bm_zero);
            draw_surface_stretched(_menu.wild_light_surface, 0, 0, gui_w, gui_h);
            gpu_set_blendmode(bm_normal);
            gpu_set_texfilter(old_filter);
        }
    }
    ui_draw_vignette(sample.vignette, make_color_rgb(18, 12, 24));
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
}

// ---- 벽 횃불 -----------------------------------------------------------------------

/// 벽 옆면이 보이는 벽 칸이면 true (그 옆면에 횃불을 걸 수 있습니다).
function wild_wall_torch_cell_ok(_col, _row)
{
    if (room != rm_survival || !variable_global_exists("wild_world") || !is_struct(global.wild_world)) return false;
    var world = global.wild_world;
    if (_col < 0 || _row < 0 || _col >= world.columns || _row >= world.rows) return false;
    if (!wild_wall_shows_side(world, _col, _row)) return false;
    // 같은 칸에 이미 걸린 것이 있으면 불가
    var records = placeable_records();
    var room_name = building_room_key();
    for (var i = 0; i < array_length(records); i++)
    {
        var p = records[i];
        if (p.room_name == room_name && p.col == _col && p.row == _row) return false;
    }
    return true;
}

/// 벽 횃불 설치 위치: 벽 옆면 한가운데쯤. 그리는 순서는 그 벽 줄보다 한 단계 앞.
function wild_wall_torch_position(_col, _row)
{
    return { x: _col * BUILD_TILE + BUILD_TILE * 0.5, y: _row * BUILD_TILE + 8, depth: -((_row + 1) * BUILD_TILE) - 1 };
}

/// 벽 횃불 그리기 (placeable_draw_instance에서 부릅니다): 쇠 받침 + 살짝 기운 횃불.
function wild_wall_torch_draw(_inst, _wobble)
{
    with (_inst)
    {
        var bx = x + _wobble;
        var by = y;
        // 벽에 박힌 쇠 받침
        draw_set_alpha(1);
        draw_set_color(make_color_rgb(34, 28, 30));
        draw_rectangle(bx - 3, by + 3, bx + 2, by + 5, false);
        draw_set_color(make_color_rgb(92, 84, 86));
        draw_rectangle(bx - 2, by + 3, bx + 1, by + 3, false);
        // 벽에 드리운 작은 그림자
        draw_set_alpha(0.25);
        draw_set_color(c_black);
        draw_rectangle(bx - 1, by + 6, bx + 2, by + 7, false);
        draw_set_alpha(1);
        // 횃불 (바닥에 세운 것과 같은 그림, 받침 위에 올림)
        var spr_bottom = 22 - sprite_get_yoffset(sprite_index);   // 스프라이트 맨 아래 픽셀 (원점 기준)
        draw_sprite_ext(sprite_index, image_index, bx, by + 4 - spr_bottom, image_xscale, image_yscale, 0, c_white, 1);
        if (flash > 0)
        {
            gpu_set_fog(true, c_white, 0, 1);
            draw_sprite_ext(sprite_index, image_index, bx, by + 4 - spr_bottom, image_xscale, image_yscale, 0, c_white, flash * 0.6);
            gpu_set_fog(false, c_white, 0, 1);
        }
    }
}

/// 벽 횃불 미리보기 (placeable_draw_preview에서 부릅니다).
function wild_wall_torch_draw_preview(_col, _row, _ok)
{
    var pos = wild_wall_torch_position(_col, _row);
    var spr = spr_torch;
    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    building_draw_overlay(_ok ? BUILD_OVERLAY_OK : BUILD_OVERLAY_BLOCKED, _col * BUILD_TILE, _row * BUILD_TILE, 1, 1, 0.9);
    var spr_bottom = 22 - sprite_get_yoffset(spr);
    draw_sprite_ext(spr, 1, pos.x, pos.y + 4 - spr_bottom, 1, 1, 0, _ok ? c_white : make_color_rgb(255, 120, 120), 0.6);
    gpu_set_texfilter(previous_filter);
}

/// 벽이 사라진 칸의 벽 횃불은 바닥에 떨어집니다.
function wild_wall_torch_check(_inst)
{
    if (!variable_instance_exists(_inst, "wall_mounted") || !_inst.wall_mounted) return;
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return;
    var world = global.wild_world;
    if (wild_wall_shows_side(world, _inst.cell_col, _inst.cell_row)) return;
    var records = placeable_records();
    for (var i = array_length(records) - 1; i >= 0; i--)
        if (records[i] == _inst.placed_record) array_delete(records, i, 1);
    item_drop_create(_inst.item_id, 1, _inst.x, (_inst.cell_row + 1) * BUILD_TILE + 4, building_room_key());
    instance_destroy(_inst);
    placeable_ui().version += 1;
}

// ---- 그림자베리 다시 자라기 --------------------------------------------------------------

/// 덤불이 다시 열매를 맺는 시각: 딴 뒤 처음 오는 밤 12시(00:00).
function wild_berry_regrow_at(_picked_at)
{
    return floor(_picked_at / WILD_DAY_MINUTES) * WILD_DAY_MINUTES + WILD_DAY_MINUTES;
}

/// obj_wild_resource Step에서 부릅니다. 때가 되면 열매가 가득 찹니다.
function wild_berry_regrow_check(_res)
{
    if (_res.resource_kind != "berry_bush" || _res.hp >= _res.max_hp) return;
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return;   // 월드를 다시 만드는 중
    if (!variable_instance_exists(_res, "picked_at") || _res.picked_at < 0)
    {
        // 예전 저장 데이터처럼 딴 시각이 없으면 지금부터 셉니다.
        _res.picked_at = wild_time_now();
        wild_resource_save(_res);
        return;
    }
    if (wild_time_now() < wild_berry_regrow_at(_res.picked_at)) return;
    _res.hp = _res.max_hp;
    _res.picked_at = -1;
    _res.shake_time = 0.15;
    var def = wild_resource_kind(_res.resource_kind);
    wild_particles_leaves(_res, wild_resource_base(_res), def.leaf_colours, 4, 6, 20);
    wild_resource_refresh_frame(_res);
    wild_resource_save(_res);
}

// ---- 나무 묘목 자라기 ------------------------------------------------------------------

/// 야생에서 자란 나무 목록 (같은 시드에서만 유효). 다시 들어오거나 불러올 때 되살립니다.
function wild_grown_trees()
{
    var seed = variable_global_exists("wild_seed") ? global.wild_seed : undefined;
    if (!variable_global_exists("wild_grown_tree_state") || !is_struct(global.wild_grown_tree_state)
        || global.wild_grown_tree_state.seed != seed)
        global.wild_grown_tree_state = { seed: seed, list: [] };
    return global.wild_grown_tree_state.list;
}

/// 나무 한 그루를 칸에 만듭니다. 생성 기록(spawn_records)에는 넣지 않고 wild_grown_trees로 따로 기억합니다.
function wild_grown_tree_create(_world, _col, _row)
{
    var key = string(_col) + "_" + string(_row);
    var cells = wild_resource_state(_world.seed);
    var saved = variable_struct_exists(cells, key) ? cells[$ key] : undefined;
    if (is_struct(saved) && saved.removed) return noone;
    var count = variable_struct_exists(_world, "spawn_records") ? array_length(_world.spawn_records) : -1;
    var inst = wild_resource_create(_world, "tree", _col, _row, key, saved);
    if (count >= 0 && array_length(_world.spawn_records) > count) array_resize(_world.spawn_records, count);
    return inst;
}

/// 지도를 다 만든 직후 (scr_wild_world stage 8): 자란 나무를 되살립니다.
function wild_grown_trees_spawn(_world)
{
    var list = wild_grown_trees();
    for (var i = 0; i < array_length(list); i++)
    {
        var t = list[i];
        if (is_struct(wild_resource_grid_get(t.col, t.row))) continue;
        wild_grown_tree_create(_world, t.col, t.row);
    }
}

/// 심은 묘목이 24시간이 지났으면 나무로 바꿉니다. obj_wild_controller Step에서 부릅니다.
function wild_saplings_step(_hero)
{
    if (room != rm_survival || !variable_global_exists("wild_world") || !is_struct(global.wild_world)) return;
    var now = wild_time_now();
    var grow = [];
    with (obj_wood_sapling)
    {
        if (!variable_instance_exists(id, "placed_record")) continue;
        var rec = placed_record;
        if (!variable_struct_exists(rec, "planted_at") || !is_numeric(rec.planted_at)) rec.planted_at = now;
        if (now >= rec.planted_at + WILD_SAPLING_GROW_MINUTES) array_push(grow, id);
    }
    for (var i = 0; i < array_length(grow); i++) wild_sapling_grow(grow[i], _hero);
}

function wild_sapling_grow(_inst, _hero)
{
    var world = global.wild_world;
    var col = _inst.cell_col;
    var row = _inst.cell_row;
    // 주인공이 그 칸에 서 있으면 나무 안에 갇히지 않게 비킬 때까지 기다립니다.
    if (_hero != noone)
    {
        var area = wild_resource_footprint_at("tree", col, row);
        var feet = wild_hero_feet(_hero);
        if (_hero.x + 6 > area.x1 && _hero.x - 6 < area.x2 && feet > area.y1 && feet - 4 < area.y2) return;
    }
    var records = placeable_records();
    for (var i = array_length(records) - 1; i >= 0; i--)
        if (records[i] == _inst.placed_record) array_delete(records, i, 1);
    instance_destroy(_inst);
    placeable_ui().version += 1;
    if (is_struct(wild_resource_grid_get(col, row))) return;
    // 그 칸의 예전 기록(예: 딴 하트비트)을 지우고 새 나무로 시작합니다.
    var cells = wild_resource_state(world.seed);
    cells[$ string(col) + "_" + string(row)] = { hp: wild_resource_kind("tree").hp, stump: false, removed: false };
    var tree = wild_grown_tree_create(world, col, row);
    if (tree == noone) return;
    array_push(wild_grown_trees(), { col: col, row: row });
    var def = wild_resource_kind("tree");
    wild_particles_leaves(tree, wild_resource_base(tree), def.leaf_colours, 8);
    sfx_play(snd_pickup_item, 0.1);
}

/// 저장용 (scr_wild_world snapshot).
function wild_grown_trees_snapshot()
{
    var list = wild_grown_trees();
    var out = [];
    for (var i = 0; i < array_length(list); i++) array_push(out, { col: list[i].col, row: list[i].row });
    return out;
}

function wild_grown_trees_restore(_saved, _seed)
{
    var list = [];
    if (is_array(_saved))
    {
        for (var i = 0; i < array_length(_saved); i++)
        {
            var t = _saved[i];
            if (!is_struct(t)) continue;
            var col = variable_struct_get(t, "col");
            var row = variable_struct_get(t, "row");
            if (!is_numeric(col) || !is_numeric(row) || col < 0 || row < 0) continue;
            array_push(list, { col: floor(col), row: floor(row) });
        }
    }
    global.wild_grown_tree_state = { seed: _seed, list: list };
}
