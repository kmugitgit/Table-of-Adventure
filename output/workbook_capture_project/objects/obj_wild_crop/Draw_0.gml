/// 야생 경작지에 심은 작물 (scr_wild_farm). 생성 시 crop_col, crop_row를 받습니다.
var crop = wild_farm_crop(crop_col, crop_row);
if (!is_struct(crop)) { instance_destroy(); exit; }
var frame = wild_crop_stage(crop);
var ready = wild_crop_ready(crop);
// 다 자라 수확할 수 있는 작물을 가리키면 흰 테두리를 그립니다.
if (ready && instance_exists(obj_wild_controller))
{
    var hover = obj_wild_controller.hover;
    if (!is_undefined(hover) && hover.col == crop_col && hover.row == crop_row && hover.inst == noone)
        outline_request_sprite(spr_HeartBeet_crop, frame, x, y, 1, 1);
}
if (frame > 0) draw_ground_shadow(x, y + 6, 4, 1.5, 0.18);
draw_sprite_ext(spr_HeartBeet_crop, frame, x, y, 1, 1, 0, c_white, 1);
