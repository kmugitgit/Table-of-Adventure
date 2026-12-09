/// UI 애니메이션 공용 도구 (트윈, 이징, 화면 연출)
// 모든 값은 delta_time 기준이라 FPS가 달라도 같은 속도로 움직입니다.
// 애니메이션은 "그리기"에만 적용되고, 클릭 판정 좌표는 바꾸지 않습니다.

/// 이번 프레임의 경과 시간(초). 렉이 걸려도 한 번에 크게 튀지 않도록 제한합니다.
function ui_dt()
{
    return min(delta_time / 1000000, 0.1);
}

/// 0..1 진행도를 _target(0 또는 1) 쪽으로 _duration초에 걸쳐 이동합니다.
function ui_tween_toward(_value, _target, _duration)
{
    var step = ui_dt() / max(0.0001, _duration);
    if (_value < _target) return min(_target, _value + step);
    return max(_target, _value - step);
}

/// 지수 감쇠로 부드럽게 따라갑니다. _rate가 클수록 빠릅니다.
function ui_approach(_value, _target, _rate)
{
    return _value + (_target - _value) * (1 - exp(-_rate * ui_dt()));
}

function ui_ease_out_cubic(_t)
{
    _t = clamp(_t, 0, 1);
    return 1 - power(1 - _t, 3);
}

function ui_ease_in_out_sine(_t)
{
    _t = clamp(_t, 0, 1);
    return -(cos(pi * _t) - 1) * 0.5;
}

/// 살짝 지나쳤다가 돌아오는 "통통 튀는" 이징.
function ui_ease_out_back(_t, _overshoot = 1.70158)
{
    _t = clamp(_t, 0, 1);
    var c3 = _overshoot + 1;
    return 1 + c3 * power(_t - 1, 3) + _overshoot * power(_t - 1, 2);
}

/// 한 번 튀어오르는 곡선 (0 -> 1 -> 0). 선택 슬롯 점프 등에 사용합니다.
function ui_bump(_t)
{
    _t = clamp(_t, 0, 1);
    return sin(pi * _t) * (1 - _t * 0.35);
}

/// 시간 기반 사인파 (초 단위 주기).
function ui_wave(_period_seconds, _phase = 0)
{
    return sin((current_time / 1000) * 2 * pi / _period_seconds + _phase);
}

/// 이후 GUI 그리기를 (_cx,_cy) 기준으로 확대/축소하고 이동합니다.
/// 반드시 ui_transform_end()로 되돌려야 합니다.
function ui_transform_begin(_cx, _cy, _scale, _offset_x = 0, _offset_y = 0)
{
    var to_origin = matrix_build(-_cx, -_cy, 0, 0, 0, 0, 1, 1, 1);
    var scaled = matrix_build(0, 0, 0, 0, 0, 0, _scale, _scale, 1);
    var back = matrix_build(_cx + _offset_x, _cy + _offset_y, 0, 0, 0, 0, 1, 1, 1);
    matrix_set(matrix_world, matrix_multiply(matrix_multiply(to_origin, scaled), back));
}

function ui_transform_end()
{
    matrix_set(matrix_world, matrix_build_identity());
}

/// 화면 전체를 어둡게 덮습니다 (메뉴 뒤 배경).
function ui_draw_dim(_alpha)
{
    if (_alpha <= 0) return;
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    draw_set_color(c_black);
    draw_set_alpha(_alpha);
    draw_rectangle(0, 0, display_get_gui_width(), display_get_gui_height(), false);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
}

/// 아이템 아이콘을 알파값과 함께 그립니다 (획득 알림처럼 사라지는 UI용).
function ui_draw_item_icon(_item, _cx, _cy, _size, _alpha)
{
    if (!is_struct(_item) || !variable_struct_exists(_item, "sprite")) return;
    var item_sprite = _item.sprite;
    if (item_sprite == noone || !sprite_exists(item_sprite)) return;
    var frame = 0;
    if (variable_struct_exists(_item, "quality_id")) frame = _item.quality_id == "high" ? 1 : 0;
    else if (variable_struct_exists(_item, "sprite_frame")) frame = _item.sprite_frame;
    frame = clamp(frame, 0, sprite_get_number(item_sprite) - 1);
    var source = max(sprite_get_width(item_sprite), sprite_get_height(item_sprite));
    var scale = _size / max(1, source);
    if (scale >= 1) scale = floor(scale);
    var w = sprite_get_width(item_sprite) * scale;
    var h = sprite_get_height(item_sprite) * scale;
    var tint = variable_struct_exists(_item, "colour") && is_numeric(_item.colour) ? _item.colour : c_white;
    draw_sprite_stretched_ext(item_sprite, frame, round(_cx - w * 0.5), round(_cy - h * 0.5),
        w, h, tint, _alpha);
}

// ─────────────────────────────────────────────
// 하루 시간대 연출 (농장 맵 전용)
// 새벽은 분홍빛, 낮은 그대로, 노을은 주황빛, 밤은 푸른빛으로 화면을 곱셈 합성합니다.
// global.ui_daylight_enabled = false 로 끌 수 있습니다.
// ─────────────────────────────────────────────

/// 하루 중 분(0~1439)에 맞는 화면 색과 비네트 세기를 돌려줍니다.
function ui_daylight_sample(_minute_of_day)
{
    // [분, R, G, B, 비네트]
    static keys = [
        [   0, 104, 116, 178, 0.42],
        [ 300, 104, 116, 178, 0.42],
        [ 360, 236, 196, 196, 0.26],
        [ 450, 255, 240, 222, 0.16],
        [ 540, 255, 255, 255, 0.12],
        [1020, 255, 255, 255, 0.12],
        [1110, 255, 206, 158, 0.20],
        [1170, 214, 150, 140, 0.28],
        [1230, 104, 116, 178, 0.42],
        [1440, 104, 116, 178, 0.42]
    ];
    var m = clamp(_minute_of_day, 0, 1439.999);
    for (var i = 0; i < array_length(keys) - 1; i++)
    {
        var a = keys[i];
        var b = keys[i + 1];
        if (m >= a[0] && m <= b[0])
        {
            var t = ui_ease_in_out_sine((m - a[0]) / max(1, b[0] - a[0]));
            return {
                colour: make_color_rgb(lerp(a[1], b[1], t), lerp(a[2], b[2], t), lerp(a[3], b[3], t)),
                vignette: lerp(a[4], b[4], t)
            };
        }
    }
    return { colour: c_white, vignette: 0.12 };
}

/// 화면 가장자리를 살짝 어둡게 해서 아늑한 느낌을 줍니다.
function ui_draw_vignette(_strength, _colour = c_black)
{
    if (_strength <= 0) return;
    var w = display_get_gui_width();
    var h = display_get_gui_height();
    var ix = w * 0.22;
    var iy = h * 0.22;
    draw_primitive_begin(pr_trianglelist);
    // 위, 아래, 왼쪽, 오른쪽 사다리꼴 (바깥 알파 -> 안쪽 0)
    var outer = [[0, 0], [w, 0], [w, h], [0, h]];
    var inner = [[ix, iy], [w - ix, iy], [w - ix, h - iy], [ix, h - iy]];
    for (var s = 0; s < 4; s++)
    {
        var n = (s + 1) mod 4;
        draw_vertex_colour(outer[s][0], outer[s][1], _colour, _strength);
        draw_vertex_colour(outer[n][0], outer[n][1], _colour, _strength);
        draw_vertex_colour(inner[s][0], inner[s][1], _colour, 0);
        draw_vertex_colour(outer[n][0], outer[n][1], _colour, _strength);
        draw_vertex_colour(inner[n][0], inner[n][1], _colour, 0);
        draw_vertex_colour(inner[s][0], inner[s][1], _colour, 0);
    }
    draw_primitive_end();
}

/// Draw GUI Begin에서 호출: 월드 위, UI 아래에 시간대 색을 입힙니다.
function ui_draw_daylight(_minute_of_day)
{
    if (!variable_global_exists("ui_daylight_enabled")) global.ui_daylight_enabled = true;
    if (!global.ui_daylight_enabled) return;
    var sample = ui_daylight_sample(_minute_of_day);
    var w = display_get_gui_width();
    var h = display_get_gui_height();
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    if (sample.colour != c_white)
    {
        // 곱셈 합성: 화면색 × 시간대색
        gpu_set_blendmode_ext(bm_dest_colour, bm_zero);
        draw_set_alpha(1);
        draw_set_color(sample.colour);
        draw_rectangle(0, 0, w, h, false);
        gpu_set_blendmode(bm_normal);
    }
    ui_draw_vignette(sample.vignette, make_color_rgb(18, 12, 24));
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
}

// ─────────────────────────────────────────────
// 텍스트 깨짐 방지 도구
// ─────────────────────────────────────────────

/// 픽셀 폰트(Galmuri)를 불러옵니다. 한글 글리프가 실제로 들어갔는지 확인하고,
/// 빠져 있으면 범위를 넓혀 다시 불러옵니다. 파일을 못 찾으면 작업 폴더에서 한 번 더 찾습니다.
function ui_font_add(_size, _need_hangul = true)
{
    var previous_aa = font_add_get_enable_aa();
    font_add_enable_aa(false);
    var font_file = "Galmuri14.ttf";
    if (!file_exists(font_file) && file_exists(working_directory + font_file))
        font_file = working_directory + font_file;
    var loaded = font_add(font_file, _size, false, false, 32, 126);
    if (loaded != -1 && _need_hangul)
    {
        var info = font_get_info(loaded);
        var has_hangul = is_struct(info) && is_struct(info.glyphs)
            && variable_struct_exists(info.glyphs, "한");
        if (!has_hangul)
        {
            // ASCII 범위만 구워져 한글이 비는 경우: 한글 음절 끝(U+D7A3)까지 확장합니다.
            font_delete(loaded);
            loaded = font_add(font_file, _size, false, false, 32, 55203);
        }
    }
    font_add_enable_aa(previous_aa);
    return loaded;
}

/// 배율이 정수가 아니면 선형 보간을 켭니다. 1픽셀 획의 한글이 배율 때문에 끊겨 보이는 것을 막습니다.
/// 반환값(이전 필터 상태)을 ui_smooth_end()에 넘겨 되돌리세요.
function ui_smooth_begin(_scale)
{
    var previous = gpu_get_texfilter();
    var fractional = abs(_scale - round(_scale)) > 0.02 || _scale < 1;
    gpu_set_texfilter(fractional);
    return previous;
}

function ui_smooth_end(_previous)
{
    gpu_set_texfilter(_previous);
}

/// _text가 _max_width(화면 픽셀)를 넘으면 배율을 줄여 한 줄에 맞춥니다. 현재 폰트 기준.
function ui_fit_scale(_text, _max_width, _scale)
{
    var width = string_width(_text) * _scale;
    if (width <= _max_width || width <= 0) return _scale;
    return _scale * _max_width / width;
}

/// draw_text_transformed와 같지만 배율이 정수가 아니면 선형 보간으로 그려 글자가 끊기지 않게 합니다.
function ui_draw_text_smooth(_x, _y, _text, _xscale, _yscale, _angle = 0)
{
    var previous = ui_smooth_begin(min(_xscale, _yscale));
    draw_text_transformed(_x, _y, _text, _xscale, _yscale, _angle);
    ui_smooth_end(previous);
}

/// 효과음 한 번 재생. audiogroup_sfx 소리는 설정창 효과음 볼륨을 그대로 따릅니다.
/// _pitch_range > 0 이면 매번 음높이를 살짝 바꿔 같은 소리가 반복돼도 덜 단조롭게 합니다.
function sfx_play(_sound, _pitch_range = 0, _priority = 1)
{
    if (!audio_exists(_sound)) return -1;
    if (!audio_group_is_loaded(audiogroup_sfx)) return -1;
    var pitch = _pitch_range > 0 ? random_range(1 - _pitch_range, 1 + _pitch_range) : 1;
    return audio_play_sound(_sound, _priority, false, 1, 0, pitch);
}

// ─────────────────────────────────────────────
// 캐릭터 상태값 (체력·허기·마나·경험치/레벨)과 오른쪽 위 상태 바 HUD
// ─────────────────────────────────────────────
// 주인공(obj_main_chr_girl)은 방을 옮길 때마다 새로 만들어지므로, 값은 골드처럼
// 전역 구조체 global.player_stats 에 둡니다. 저장/불러오기는 obj_title_menu 가 처리합니다.

/// 새 게임 시작 값.
function player_stats_defaults()
{
    return {
        hp: 100, hp_max: 100,
        hunger: 100, hunger_max: 100,
        mana: 50, mana_max: 50,
        level: 1, xp: 0,
        hit_count: 0    // 공격 성공 횟수 (3번마다 허기 1 감소)
    };
}

/// 허기가 줄어드는 규칙.
function player_stats_hunger_rules()
{
    static rules = {
        seconds_per_point: 10,   // 가만히 있어도 10초마다 허기 1 감소
        hits_per_point: 3,       // 공격을 3번 맞힐 때마다 허기 1 감소
        starve_hp_per_second: 1, // 허기가 0이면 체력이 초당 1씩 감소
        regen_hunger_ratio: 0.8, // 허기가 80% 이상이면
        regen_hp_per_second: 1,  // 체력이 초당 1씩 회복
        regen_mana_per_second: 1 // 마나가 초당 1씩 회복
    };
    return rules;
}

/// 게임 시간이 흐를 때 (일시정지·메뉴 중에는 불리지 않음) obj_title_menu.game_clock_advance 가 부릅니다.
function player_stats_tick(_seconds)
{
    if (_seconds <= 0) return;
    var rules = player_stats_hunger_rules();
    player_stats_initialize();
    // 마나: 항상 초당 1씩 차오릅니다.
    if (global.player_stats.mana < global.player_stats.mana_max)
        player_stats_change("mana", _seconds * rules.regen_mana_per_second);
    player_stats_change("hunger", -_seconds / rules.seconds_per_point);
    // 굶주림: 허기가 바닥나면 체력이 줄어듭니다.
    var s = global.player_stats;
    if (s.hunger <= 0) player_stats_change("hp", -_seconds * rules.starve_hp_per_second);
    // 배부름: 허기가 80% 이상이면 체력이 차오릅니다.
    else if (s.hunger >= s.hunger_max * rules.regen_hunger_ratio && s.hp < s.hp_max)
        player_stats_change("hp", _seconds * rules.regen_hp_per_second);
}

/// 먹을 수 있는 음식과 채워 주는 양. 새 음식은 여기에 한 줄 추가하면 됩니다.
function player_stats_food(_item_id)
{
    static foods = {
        obj_ShadowBerry: { hunger: 10, mana: 15 },   // 그림자베리
        obj_HoneyApple: { hunger: 20, hp: 10 },      // 꿀사과
        obj_ShadowBerry_quality_high: { hunger: 10, mana: 15 },   // 고품질은 일반과 같은 수치
        obj_HoneyApple_quality_high: { hunger: 20, hp: 10 },
        obj_HeartBeet_salad: { hunger: 25, hp: 30 },              // 하트비트 샐러드
        obj_HeartBeet_salad_quality_high: { hunger: 25, hp: 30 },
        obj_fruit_salad: { hunger: 30, hp: 15, mana: 20 },        // 과일 샐러드
        obj_fruit_salad_quality_high: { hunger: 30, hp: 15, mana: 20 },
        crop_HeartBeet_normal: { hunger: 15, hp: 20 },   // 하트비트 (일반·고품질 같음)
        crop_HeartBeet_high: { hunger: 15, hp: 20 }
    };
    return variable_struct_exists(foods, _item_id) ? foods[$ _item_id] : undefined;
}

/// 들고 있는(선택된 핫바 칸의) 음식을 하나 먹습니다. 먹었으면 true.
/// 채울 값이 모두 가득 차 있으면 아깝지 않게 먹지 않습니다.
function player_stats_try_eat(_hero)
{
    player_stats_initialize();
    var slot_index = _hero.inventory_selected_slot;
    var slot = global.inventory_slots[slot_index];
    if (!is_struct(slot)) return false;
    var food = player_stats_food(slot.id);
    if (is_undefined(food)) return false;

    var s = global.player_stats;
    var keys = variable_struct_get_names(food);
    var useful = false;
    for (var i = 0; i < array_length(keys); i++)
    {
        var limit = variable_struct_get(s, keys[i] + "_max");
        if (is_numeric(limit) && variable_struct_get(s, keys[i]) < limit) useful = true;
    }
    if (!useful) return false;

    for (var i = 0; i < array_length(keys); i++) player_stats_change(keys[i], food[$ keys[i]]);
    slot.quantity--;
    if (slot.quantity <= 0) global.inventory_slots[slot_index] = undefined;
    sfx_play(snd_eat_food, 0.04);   // 음식을 먹는 소리
    return true;
}

/// 공격이 무언가에 맞았을 때 부릅니다 (scr_wild_resources 의 wild_harvest_hit).
function player_stats_on_attack_hit()
{
    player_stats_initialize();
    var s = global.player_stats;
    if (!variable_struct_exists(s, "hit_count")) s.hit_count = 0;
    s.hit_count++;
    var need = player_stats_hunger_rules().hits_per_point;
    if (s.hit_count >= need)
    {
        s.hit_count -= need;
        player_stats_change("hunger", -1);
    }
}

/// 다음 레벨까지 필요한 경험치. 레벨마다 15씩 늘어납니다 (1→2: 20, 2→3: 35 ...).
function player_stats_xp_needed(_level)
{
    return 20 + (max(1, _level) - 1) * 15;
}

function player_stats_initialize()
{
    if (!variable_global_exists("player_stats") || !is_struct(global.player_stats))
        global.player_stats = player_stats_defaults();
}

/// 새 게임: 모든 값을 처음으로 되돌립니다.
function player_stats_reset()
{
    global.player_stats = player_stats_defaults();
    with (obj_title_menu) ui_stats_shown = undefined;
}

/// 저장 파일에 넣을 사본.
function player_stats_snapshot()
{
    player_stats_initialize();
    var s = global.player_stats;
    return {
        hp: s.hp, hp_max: s.hp_max,
        hunger: s.hunger, hunger_max: s.hunger_max,
        mana: s.mana, mana_max: s.mana_max,
        level: s.level, xp: s.xp,
        hit_count: variable_struct_exists(s, "hit_count") ? s.hit_count : 0
    };
}

/// 저장 파일에서 읽어 옵니다. 값이 없거나(예전 저장) 이상하면 기본값을 씁니다.
function player_stats_restore(_data)
{
    var s = player_stats_defaults();
    if (is_struct(_data))
    {
        var read = function(_data, _key, _fallback, _low, _high)
        {
            var value = variable_struct_get(_data, _key);
            if (!is_numeric(value) || is_nan(value)) return _fallback;
            return clamp(value, _low, _high);
        };
        s.hp_max = read(_data, "hp_max", s.hp_max, 1, 99999);
        s.hunger_max = read(_data, "hunger_max", s.hunger_max, 1, 99999);
        s.mana_max = read(_data, "mana_max", s.mana_max, 1, 99999);
        s.hp = read(_data, "hp", s.hp_max, 0, s.hp_max);
        s.hunger = read(_data, "hunger", s.hunger_max, 0, s.hunger_max);
        s.mana = read(_data, "mana", s.mana_max, 0, s.mana_max);
        s.level = floor(read(_data, "level", 1, 1, 999));
        s.xp = read(_data, "xp", 0, 0, player_stats_xp_needed(s.level) - 1);
        s.hit_count = floor(read(_data, "hit_count", 0, 0, 99));
    }
    global.player_stats = s;
    with (obj_title_menu) ui_stats_shown = undefined;
}

/// 체력/허기/마나를 _amount 만큼 바꿉니다 (음수면 감소). 바뀐 뒤의 값을 돌려줍니다.
/// 예: player_stats_change("hp", -10);  player_stats_change("hunger", 25);
function player_stats_change(_key, _amount)
{
    player_stats_initialize();
    var s = global.player_stats;
    var limit = variable_struct_get(s, _key + "_max");
    if (!is_numeric(limit)) return 0;
    var value = clamp(variable_struct_get(s, _key) + _amount, 0, limit);
    variable_struct_set(s, _key, value);
    return value;
}

/// 경험치를 더하고, 넘치면 레벨을 올립니다. 오른 레벨 수를 돌려줍니다.
function player_stats_add_xp(_amount)
{
    player_stats_initialize();
    var s = global.player_stats;
    var gained = 0;
    s.xp = max(0, s.xp + _amount);
    while (s.level < 999 && s.xp >= player_stats_xp_needed(s.level))
    {
        s.xp -= player_stats_xp_needed(s.level);
        s.level++;
        gained++;
    }
    if (s.level >= 999) s.xp = min(s.xp, player_stats_xp_needed(s.level) - 1);
    return gained;
}

// ─────────────────────────────────────────────
// 상태 바 HUD (왼쪽 위, 코드로 직접 그림)
// ─────────────────────────────────────────────
// 인벤토리·지도와 같은 나무 틀(검은 테두리, 이중 금테, 모서리 징) 안에
// 왼쪽은 레벨 칸, 오른쪽은 체력(굵게)·마나·허기·경험치(가늘게) 바를 쌓습니다.
// 모든 좌표는 "도트" 단위이고, 화면에는 정수배(px)로 그려 선명합니다.

/// 패널 크기(도트)와 칸 위치. 숫자만 바꾸면 모양이 바뀝니다.
function player_stats_hud_geometry()
{
    static geo = {
        w: 342, h: 77,                    // 패널 (아래 4도트는 그림자 턱)
        level: [10, 10, 65, 65],          // 레벨 칸 (정사각형)
        // 바 칸: [x1, y1, x2, y2] (테두리 포함). 순서 = 체력, 마나, 허기, 경험치.
        bars: [
            [71, 10, 332, 27],
            [71, 33, 332, 41],
            [71, 47, 332, 55],
            [71, 60, 332, 65]
        ]
    };
    return geo;
}

/// 이 방/화면에서 상태 바를 보여 줄지.
function player_stats_hud_visible(_menu)
{
    if (!room_is_field() && room != rm_restaurant_test) return false;
    if (_menu.menu_page == TitleMenuPage.Title || _menu.wild_loading_goto > 0) return false;
    if (variable_global_exists("minimap") && global.minimap.expanded) return false;
    if (room == rm_survival && wild_world_loading()) return false;
    return instance_exists(obj_main_chr_girl);
}

/// 화면 위치와 배율. 단축키 아이콘(scr_controls)도 이 아래에 붙입니다.
function player_stats_hud_layout(_menu)
{
    // HUD_SIZE: 크기 배율 (1 = 기본, 2 = 두 배).
    var HUD_SIZE = 1;
    var gui_w = display_get_gui_width();
    var gui_h = display_get_gui_height();
    var base = min(gui_w / 960, gui_h / 540) * _menu.ui_percent / 100;
    base = min(base, gui_w / 240, gui_h / 108);
    var px = max(1, round(base)) * HUD_SIZE;
    var geo = player_stats_hud_geometry();
    // 화면 왼쪽 위 모서리에 딱 붙입니다.
    return { left: 0, top: 0, px: px, w: geo.w, h: geo.h,
        right: geo.w * px, bottom: geo.h * px };
}

/// 시계·골드 패널(obj_title_menu.draw_game_hud)의 화면 아래쪽 끝. 그 패널이 없는 방이면 0.
function ui_clock_hud_bottom()
{
    if (room != rm_main && room != rm_restaurant_test && room != rm_kitchen) return 0;
    if (!instance_exists(obj_title_menu)) return 0;
    var gui_w = display_get_gui_width();
    var gui_h = display_get_gui_height();
    var scale = min(gui_w / 960, gui_h / 540) * obj_title_menu.ui_percent / 100;
    scale = min(scale, gui_w / 240, gui_h / 108);
    var margin = max(6, round(12 * scale));
    return margin + ceil((room == rm_kitchen ? 52 : 84) * scale);
}

/// 도트 좌표(양 끝 포함)의 사각형을 화면에 칠합니다.
function player_stats_dot(_left, _top, _px, _x1, _y1, _x2, _y2, _colour)
{
    if (_x2 < _x1 || _y2 < _y1) return;
    draw_set_color(_colour);
    draw_rectangle(_left + _x1 * _px, _top + _y1 * _px,
        _left + (_x2 + 1) * _px - 1, _top + (_y2 + 1) * _px - 1, false);
}

/// 모서리 1도트를 깎은 사각형.
function player_stats_round_rect(_left, _top, _px, _x1, _y1, _x2, _y2, _colour)
{
    player_stats_dot(_left, _top, _px, _x1 + 1, _y1, _x2 - 1, _y2, _colour);
    player_stats_dot(_left, _top, _px, _x1, _y1 + 1, _x2, _y2 - 1, _colour);
}

/// obj_title_menu 의 Draw GUI End 에서 부릅니다.
function player_stats_draw_hud(_menu)
{
    if (!player_stats_hud_visible(_menu)) return;
    player_stats_initialize();
    var s = global.player_stats;
    var xp_need = player_stats_xp_needed(s.level);
    var values = [s.hp, s.mana, s.hunger, s.xp];
    var maxes = [s.hp_max, s.mana_max, s.hunger_max, xp_need];
    var dt = ui_dt();

    // 처음 쓰는 연출 상태 (Create를 건드리지 않도록 여기서 만듭니다)
    if (!variable_instance_exists(_menu, "ui_stats_hurt"))
    {
        _menu.ui_stats_hurt = 0;
        _menu.ui_stats_prev_hp = s.hp;
    }

    var layout = player_stats_hud_layout(_menu);
    var px = layout.px;
    var left = layout.left;
    var top = layout.top;
    var W = layout.w;
    var H = layout.h;
    var geo = player_stats_hud_geometry();

    // 체력이 깎이면 0.3초 동안 패널이 살짝 흔들립니다.
    // (굶주림처럼 매 프레임 조금씩 줄 때는 흔들지 않고, 한 번에 0.5 이상 깎일 때만)
    if (s.hp < _menu.ui_stats_prev_hp - 0.5) _menu.ui_stats_hurt = 1;
    _menu.ui_stats_prev_hp = s.hp;
    _menu.ui_stats_hurt = max(0, _menu.ui_stats_hurt - dt / 0.3);
    if (_menu.ui_stats_hurt > 0)
    {
        left += round(sin(current_time * 0.09) * _menu.ui_stats_hurt * 2) * px;
        top += round(cos(current_time * 0.11) * _menu.ui_stats_hurt) * px;
    }

    // ── 애니메이션: 바는 부드럽게 따라가고, 줄어든 부분은 잠깐 밝게 남았다 사라집니다. ──
    var ratios = array_create(4, 0);
    for (var i = 0; i < 4; i++) ratios[i] = clamp(values[i] / max(1, maxes[i]), 0, 1);
    if (!is_array(_menu.ui_stats_shown) || _menu.ui_stats_level != s.level)
    {
        if (is_array(_menu.ui_stats_shown) && s.level > _menu.ui_stats_level) _menu.ui_stats_level_flash = 1;
        _menu.ui_stats_shown = array_create(4, 0);
        _menu.ui_stats_ghost = array_create(4, 0);
        _menu.ui_stats_hold = array_create(4, 0);
        array_copy(_menu.ui_stats_shown, 0, ratios, 0, 4);
        array_copy(_menu.ui_stats_ghost, 0, ratios, 0, 4);
        _menu.ui_stats_level = s.level;
    }
    for (var i = 0; i < 4; i++)
    {
        _menu.ui_stats_shown[i] = ui_approach(_menu.ui_stats_shown[i], ratios[i], 14);
        if (abs(_menu.ui_stats_shown[i] - ratios[i]) < 0.002) _menu.ui_stats_shown[i] = ratios[i];
        if (ratios[i] >= _menu.ui_stats_ghost[i])
        {
            _menu.ui_stats_ghost[i] = ratios[i];
            _menu.ui_stats_hold[i] = 0;
        }
        else
        {
            _menu.ui_stats_hold[i] += dt;
            if (_menu.ui_stats_hold[i] > 0.4)
                _menu.ui_stats_ghost[i] = max(ratios[i], ui_approach(_menu.ui_stats_ghost[i], ratios[i], 5) - 0.002);
        }
    }
    _menu.ui_stats_level_flash = max(0, _menu.ui_stats_level_flash - dt * 1.5);

    var old_filter = gpu_get_texfilter();
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    gpu_set_texfilter(false);
    draw_set_alpha(1);

    // 인벤토리 패널과 같은 색
    var ink = make_color_rgb(20, 15, 12);
    var shadow = make_color_rgb(29, 22, 18);
    var wood = make_color_rgb(65, 44, 33);
    var wood_hi = make_color_rgb(95, 63, 43);
    var gold = make_color_rgb(236, 188, 103);
    var gold_dark = make_color_rgb(132, 93, 47);
    var well = make_color_rgb(44, 32, 26);
    var well_top = make_color_rgb(34, 25, 20);
    var tick = make_color_rgb(66, 48, 37);
    var cream = make_color_rgb(255, 232, 179);
    // 바마다 [밝은색, 본색, 어두운색]
    var bar_colours = [
        [make_color_rgb(255, 118, 100), make_color_rgb(222, 52, 46), make_color_rgb(148, 26, 30)],
        [make_color_rgb(118, 150, 245), make_color_rgb(60, 96, 218), make_color_rgb(36, 58, 152)],
        [make_color_rgb(250, 194, 96), make_color_rgb(228, 148, 44), make_color_rgb(168, 102, 30)],
        [make_color_rgb(198, 240, 114), make_color_rgb(140, 206, 60), make_color_rgb(84, 142, 36)]
    ];

    // ── 1. 나무 틀 (인벤토리 패널과 같은 구성) ──
    var fb = H - 4;
    player_stats_dot(left, top, px, 4, 3, W - 5, H - 1, ink);
    player_stats_dot(left, top, px, 0, 7, W - 1, H - 5, ink);
    player_stats_dot(left, top, px, 3, 0, W - 4, fb, ink);
    player_stats_dot(left, top, px, 0, 3, W - 1, fb - 3, ink);
    player_stats_dot(left, top, px, 3, 1, W - 4, fb - 1, wood);
    player_stats_dot(left, top, px, 1, 3, W - 2, fb - 3, wood);
    player_stats_dot(left, top, px, 7, 1, W - 8, 2, wood_hi);
    var outline = function(_l, _t, _p, _x1, _y1, _x2, _y2, _c)
    {
        player_stats_dot(_l, _t, _p, _x1, _y1, _x2, _y1, _c);
        player_stats_dot(_l, _t, _p, _x1, _y2, _x2, _y2, _c);
        player_stats_dot(_l, _t, _p, _x1, _y1, _x1, _y2, _c);
        player_stats_dot(_l, _t, _p, _x2, _y1, _x2, _y2, _c);
    };
    outline(left, top, px, 4, 4, W - 5, fb - 4, gold_dark);
    outline(left, top, px, 5, 5, W - 6, fb - 5, gold);
    outline(left, top, px, 6, 6, W - 7, fb - 6, shadow);
    var stud_xs = [5, W - 6, 5, W - 6];
    var stud_ys = [5, 5, fb - 5, fb - 5];
    for (var k = 0; k < 4; k++)
    {
        player_stats_dot(left, top, px, stud_xs[k] - 3, stud_ys[k] - 3, stud_xs[k] + 3, stud_ys[k] + 3, ink);
        player_stats_dot(left, top, px, stud_xs[k] - 2, stud_ys[k] - 2, stud_xs[k] + 2, stud_ys[k] + 2, gold);
        player_stats_dot(left, top, px, stud_xs[k], stud_ys[k], stud_xs[k], stud_ys[k], gold_dark);
    }

    // ── 2. 바: 검은 테두리 홈 + 3단 색 채움, 빈 곳은 어두운 홈에 4등분 눈금 ──
    var low_hp = ratios[0] <= 0.25 && s.hp < s.hp_max;
    var blink = 0.5 + 0.5 * ui_wave(0.8);
    var mouse_gx = device_mouse_x_to_gui(0);
    var mouse_gy = device_mouse_y_to_gui(0);
    var hover_label = "";
    var hover_scale = px;
    var hover_x = 0;
    var hover_y = 0;
    for (var i = 0; i < 4; i++)
    {
        var bar = geo.bars[i];
        var pal = bar_colours[i];
        var x1 = bar[0], y1 = bar[1], x2 = bar[2], y2 = bar[3];
        // 홈: 테두리 → 어두운 바닥 → 윗줄 그림자, 아래엔 밝은 나무 선으로 파인 느낌
        player_stats_round_rect(left, top, px, x1, y1, x2, y2, ink);
        player_stats_dot(left, top, px, x1 + 1, y1 + 1, x2 - 1, y2 - 1, well);
        player_stats_dot(left, top, px, x1 + 1, y1 + 1, x2 - 1, y1 + 1, well_top);
        player_stats_dot(left, top, px, x1 + 1, y2 + 1, x2 - 1, y2 + 1, wood_hi);

        var ix1 = x1 + 1, iy1 = y1 + 1, ix2 = x2 - 1, iy2 = y2 - 1;
        var inner = ix2 - ix1 + 1;
        var fill = round(inner * _menu.ui_stats_shown[i]);
        var ghost = round(inner * _menu.ui_stats_ghost[i]);
        var fill_end = ix1 + fill - 1;
        var rows = iy2 - iy1 + 1;
        var band = rows >= 18 ? 3 : (rows >= 9 ? 2 : 1);

        for (var q = 1; q < 4; q++)
        {
            var tick_x = ix1 + round(inner * q / 4);
            if (tick_x > fill_end) player_stats_dot(left, top, px, tick_x, iy2 - max(0, rows div 3 - 1), tick_x, iy2, tick);
        }
        if (ghost > fill)
        {
            draw_set_alpha(1);   // 줄어든 만큼 뒤에 남는 이중 레이어: 흰색
            player_stats_dot(left, top, px, ix1 + fill, iy1, ix1 + ghost - 1, iy2, c_white);
            draw_set_alpha(1);
        }
        if (fill > 0)
        {
            var main = pal[1];
            var light = pal[0];
            if (i == 0 && low_hp) main = merge_colour(main, light, blink * 0.6);
            if (i == 3 && _menu.ui_stats_level_flash > 0)
            {
                main = merge_colour(main, c_white, _menu.ui_stats_level_flash * 0.6);
                light = merge_colour(light, c_white, _menu.ui_stats_level_flash * 0.6);
            }
            player_stats_dot(left, top, px, ix1, iy1, fill_end, iy2, main);
            player_stats_dot(left, top, px, ix1, iy1, fill_end, iy1 + band - 1, light);
            if (rows > 2) player_stats_dot(left, top, px, ix1, iy2 - band + 1, fill_end, iy2, pal[2]);
            // 윗줄 왼쪽의 작은 반사광, 채움 끝의 밝은 선
            if (rows >= 5 && fill > 8) player_stats_dot(left, top, px, ix1 + 2, iy1 + band, ix1 + 2 + band * 2, iy1 + band, merge_colour(light, c_white, 0.55));
            if (fill < inner && fill > 1) player_stats_dot(left, top, px, fill_end, iy1, fill_end, iy2, merge_colour(light, c_white, 0.3));
        }

        // 마우스를 올린 바만 숫자 (가는 바는 위아래 2도트 여유)
        var pad_y = rows < 9 ? 2 : 0;
        if (point_in_rectangle(mouse_gx, mouse_gy, left + x1 * px, top + (y1 - pad_y) * px,
            left + (x2 + 1) * px - 1, top + (y2 + 1 + pad_y) * px - 1))
        {
            // 허기는 조금씩(소수로) 줄어드므로 올림해서 보여 줍니다 (100 → 99.9 도 100).
            hover_label = string(ceil(values[i])) + "/" + string(floor(maxes[i]));
            hover_scale = rows >= 14 ? px * 2 : px;
            hover_x = left + (x1 + x2 + 1) * px * 0.5;
            hover_y = top + (y1 + y2 + 1) * px * 0.5;
        }
    }

    // ── 3. 레벨 칸: 인벤토리 슬롯과 같은 모양 ──
    var lv = geo.level;
    var lx1 = lv[0], ly1 = lv[1], lx2 = lv[2], ly2 = lv[3];
    var flash = _menu.ui_stats_level_flash;
    player_stats_round_rect(left, top, px, lx1, ly1, lx2, ly2, merge_colour(gold, cream, flash * 0.6));
    player_stats_dot(left, top, px, lx1 + 2, ly1 + 2, lx2 - 2, ly2 - 2, shadow);
    player_stats_dot(left, top, px, lx1 + 3, ly1 + 4, lx2 - 3, ly2 - 3, well);
    player_stats_dot(left, top, px, lx1 + 4, ly1 + 4, lx2 - 4, ly1 + 4, merge_colour(well, cream, 0.12));
    if (flash > 0)
    {
        draw_set_alpha(flash * 0.5);
        player_stats_dot(left, top, px, lx1 + 3, ly1 + 4, lx2 - 3, ly2 - 3, make_color_rgb(255, 244, 200));
        draw_set_alpha(1);
    }
    var font = _menu.hud_stat_font != -1 ? _menu.hud_stat_font : _menu.panel_font;
    draw_set_font(font);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    var lv_cx = left + (lx1 + lx2 + 1) * px * 0.5;
    player_stats_text(lv_cx, top + (ly1 + 12) * px, "LV", px * 2, gold, ink);
    var lv_text = string(s.level);
    var lv_scale = px * 3;
    while (lv_scale > px && string_width(lv_text) * lv_scale > (lx2 - lx1 - 8) * px) lv_scale -= px;
    var lv_pop = flash > 0 ? 1 + 0.25 * ui_bump(1 - flash) : 1;
    player_stats_text(lv_cx, top + (ly2 - 18) * px, lv_text, lv_scale * lv_pop, merge_colour(cream, c_white, flash), ink);

    // ── 4. 숫자는 게이지 가운데에 (모든 그림 위에) ──
    if (hover_label != "")
        player_stats_text(hover_x, hover_y, hover_label, hover_scale, cream, ink);

    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
}

/// 정수 배율 글자 + 상하좌우 외곽선.
function player_stats_text(_x, _y, _text, _px, _colour, _outline)
{
    var o = max(1, _px div 2);
    draw_set_color(_outline);
    draw_text_transformed(_x - o, _y, _text, _px, _px, 0);
    draw_text_transformed(_x + o, _y, _text, _px, _px, 0);
    draw_text_transformed(_x, _y - o, _text, _px, _px, 0);
    draw_text_transformed(_x, _y + o, _text, _px, _px, 0);
    draw_set_color(_colour);
    draw_text_transformed(_x, _y, _text, _px, _px, 0);
}

/// ESC로 열려 있는 창을 먼저 닫습니다. 닫은 창이 있으면 true (이때는 일시정지 메뉴를 열지 않습니다).
/// 가방을 닫으면 작업대·상자·도마·조리대·식당 메뉴판 창도 함께 닫힙니다 (각 창이 가방이 닫히면 닫히도록 되어 있음).
function ui_escape_close_window(_minimap_was_open = false)
{
    if (_minimap_was_open) return true;
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero != noone && hero.inventory_open)
    {
        with (hero) inventory_close();
        return true;
    }
    var build = building_ui();
    if (build.menu != noone)
    {
        build.menu = noone;
        return true;
    }
    return false;
}

// ---- 허기 문구 ----------------------------------------------------------------------

#macro HUNGER_WARNING_RATIO 0.2   // 허기가 이 비율 이하이면 캐릭터 위에 "배고파.." 표시

/// 허기가 20% 이하일 때 캐릭터 머리 위에 문구를 띄웁니다 (주인공 Draw GUI 맨 끝에서 부릅니다).
function hunger_warning_draw(_hero)
{
    if (!room_is_field() || view_camera[0] == -1 || player_is_dead()) return;
    // 인벤토리·작업대·조리대 같은 창이나 메뉴가 열려 있으면 UI를 가리지 않게 그리지 않습니다.
    if (_hero.inventory_open) return;
    if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) return;
    player_stats_initialize();
    var s = global.player_stats;
    if (s.hunger > s.hunger_max * HUNGER_WARNING_RATIO) return;
    var sprite = _hero.sprite_index;
    var head_y = _hero.y + (sprite_get_bbox_top(sprite) - sprite_get_yoffset(sprite)) * _hero.image_yscale;
    var bob = sin(current_time / 1000 * 3) * 1.2;
    var p = building_room_to_gui(_hero.x, head_y - 6 + bob);
    var scale = max(1, _hero.inventory_layout().scale);
    var text = "배고파..";
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    var old_alpha = draw_get_alpha();
    var old_colour = draw_get_color();
    draw_set_font(_hero.inventory_font);
    draw_set_halign(fa_center);
    draw_set_valign(fa_bottom);
    draw_set_alpha(0.8 + 0.2 * sin(current_time / 1000 * 4));
    draw_set_color(make_color_rgb(20, 15, 12));
    ui_draw_text_smooth(p.x + scale, p.y + scale, text, scale, scale, 0);
    ui_draw_text_smooth(p.x - scale, p.y, text, scale, scale, 0);
    ui_draw_text_smooth(p.x + scale, p.y, text, scale, scale, 0);
    ui_draw_text_smooth(p.x, p.y - scale, text, scale, scale, 0);
    draw_set_color(make_color_rgb(255, 214, 140));
    ui_draw_text_smooth(p.x, p.y, text, scale, scale, 0);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
    draw_set_alpha(old_alpha);
    draw_set_color(old_colour);
}

// ---- 데미지 표시 ----------------------------------------------------------------------

#macro DAMAGE_POPUP_SECONDS 0.8

function damage_popup_list()
{
    if (!variable_global_exists("damage_popups") || !is_array(global.damage_popups)) global.damage_popups = [];
    return global.damage_popups;
}

/// 방 좌표(_x, _y) 위에 데미지 숫자를 띄웁니다. _colour: 글자색 (몬스터에게 준 피해는 노랑, 주인공이 받은 피해는 빨강).
function damage_popup_add(_x, _y, _amount, _colour)
{
    array_push(damage_popup_list(), {
        x: _x + random_range(-3, 3), y: _y, text: string(max(1, round(_amount))), colour: _colour, time: 0
    });
}

/// 데미지 숫자를 위로 떠오르며 사라지게 그립니다 (주인공 Draw GUI 맨 끝에서 부릅니다).
function damage_popups_draw(_hero)
{
    var list = damage_popup_list();
    if (array_length(list) == 0) return;
    if (view_camera[0] == -1) { array_resize(list, 0); return; }
    var dt = ui_dt();
    var scale = max(1, _hero.inventory_layout().scale);
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    var old_alpha = draw_get_alpha();
    var old_colour = draw_get_color();
    draw_set_font(_hero.inventory_font);
    draw_set_halign(fa_center);
    draw_set_valign(fa_bottom);
    for (var i = array_length(list) - 1; i >= 0; i--)
    {
        var popup = list[i];
        popup.time += dt;
        if (popup.time >= DAMAGE_POPUP_SECONDS) { array_delete(list, i, 1); continue; }
        var k = popup.time / DAMAGE_POPUP_SECONDS;
        var rise = 16 * (1 - power(1 - k, 3));
        var p = building_room_to_gui(popup.x, popup.y - rise);
        var pop = k < 0.15 ? 1 + (1 - k / 0.15) * 0.5 : 1;
        var size = scale * 1.2 * pop;
        draw_set_alpha(k > 0.6 ? 1 - (k - 0.6) / 0.4 : 1);
        draw_set_color(make_color_rgb(20, 15, 12));
        ui_draw_text_smooth(p.x + scale, p.y + scale, popup.text, size, size, 0);
        ui_draw_text_smooth(p.x - scale, p.y, popup.text, size, size, 0);
        ui_draw_text_smooth(p.x + scale, p.y, popup.text, size, size, 0);
        draw_set_color(popup.colour);
        ui_draw_text_smooth(p.x, p.y, popup.text, size, size, 0);
    }
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
    draw_set_alpha(old_alpha);
    draw_set_color(old_colour);
}
