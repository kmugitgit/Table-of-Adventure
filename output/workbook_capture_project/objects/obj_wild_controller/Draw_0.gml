var old_colour = draw_get_color();
var old_alpha = draw_get_alpha();

// [최적화] 체력바가 보일 때만 함수를 부릅니다 (켜져 있는 자원만 돕니다).
with (obj_wild_resource) if (hp_bar_timer > 0) wild_draw_hp_bar(id);
wild_particles_draw(id);

if (!is_undefined(hover))
{
    // The resource that will be hit draws its own white outline (obj_wild_resource Draw).
    // The aimed tile cursor is drawn right after the Tiles layer (wild_draw_tile_cursor),
    // so trees, stones and the hero cover it.
}

// 벽 횃불 설치 미리보기: 벽 위에 보이도록 여기서 그립니다 (scr_wild_time).
var torch_preview = placeable_ui().preview;
if (is_struct(torch_preview) && variable_struct_exists(torch_preview, "wall") && torch_preview.wall)
    wild_wall_torch_draw_preview(torch_preview.col, torch_preview.row, torch_preview.ok);

draw_set_color(old_colour);
draw_set_alpha(old_alpha);
