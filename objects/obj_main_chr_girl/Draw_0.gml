if (room == rm_market || room == rm_restaurant_test || room == rm_kitchen) exit;

var previous_filter = gpu_get_texfilter();
gpu_set_texfilter(false);
// Ground shadow under the feet (same style as dropped items).
draw_ground_shadow(x, wild_hero_feet(id), 5, 2);
terrain_draw_held_tool(id, true);
fishing_draw_world(id);
wfish_draw_world(id);
draw_sprite_ext(sprite_index, image_index, x, y,
    image_xscale, image_yscale, image_angle, image_blend, image_alpha);
// 몬스터에게 맞은 순간 흰색으로 한 번 번쩍입니다 (scr_monsters).
if (hurt_flash > 0)
{
    gpu_set_fog(true, c_white, 0, 0);
    draw_sprite_ext(sprite_index, image_index, x, y,
        image_xscale, image_yscale, image_angle, c_white, hurt_flash);
    gpu_set_fog(false, c_white, 0, 0);
}
terrain_draw_held_tool(id, false);
// Wild map: walls straight behind a wall the hero touches are drawn over the hero (scr_wild_walls).
wild_hero_draw_wall_cover(id);
restaurant_inside_draw_cover(id);
gpu_set_texfilter(previous_filter);
