var previous_filter = gpu_get_texfilter();
gpu_set_texfilter(false);
var feet = monster_feet(id);
draw_ground_shadow(x, feet, 7, 2);

// 맞으면 살짝 납작해졌다가 돌아옵니다 (발끝은 제자리).
var sx = 1 + squash * 0.25;
var sy = 1 - squash * 0.2;
var foot = sprite_get_bbox_bottom(sprite_index) + 1 - sprite_get_yoffset(sprite_index);
var draw_y = y + foot * (1 - sy);
draw_sprite_ext(sprite_index, image_index, x, draw_y, sx, sy, 0, c_white, 1);

// 손이 닿는 곳에서 가리켜 공격할 수 있으면 흰 테두리 (맨 앞에서 그림, scr_outline)
if (!dying && monster_hover_target() == id)
    outline_request_sprite(sprite_index, image_index, x, draw_y, sx, sy);

// 흰색 플래시
if (flash > 0)
{
    gpu_set_fog(true, c_white, 0, 0);
    draw_sprite_ext(sprite_index, image_index, x, draw_y, sx, sy, 0, c_white, flash);
    gpu_set_fog(false, c_white, 0, 0);
}

// 머리 위 체력바 (나무·돌과 같은 모양)
if (hp_bar_timer > 0 && hp < hp_max)
{
    var alpha = clamp(hp_bar_timer / 0.4, 0, 1);
    var width = 16;
    var left = round(x) - width div 2;
    var top = round(feet) - 20;
    var fill = round((width - 2) * hp / hp_max);
    var ratio = hp / hp_max;
    var colour = ratio > 0.5 ? make_color_rgb(116, 206, 84) : (ratio > 0.25 ? make_color_rgb(236, 196, 70) : make_color_rgb(226, 82, 64));
    var old_colour = draw_get_color();
    draw_set_alpha(alpha);
    draw_set_color(make_color_rgb(20, 15, 12));
    draw_rectangle(left, top, left + width, top + 3, false);
    draw_set_color(make_color_rgb(70, 54, 42));
    draw_rectangle(left + 1, top + 1, left + width - 1, top + 2, false);
    if (fill > 0)
    {
        draw_set_color(colour);
        draw_rectangle(left + 1, top + 1, left + fill, top + 2, false);
    }
    draw_set_alpha(1);
    draw_set_color(old_colour);
}
gpu_set_texfilter(previous_filter);
