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
