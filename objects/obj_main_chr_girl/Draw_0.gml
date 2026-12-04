if (room == rm_market || room == rm_restaurant || room == rm_kitchen) exit;

var previous_filter = gpu_get_texfilter();
gpu_set_texfilter(false);
// Ground shadow under the feet (same style as dropped items).
draw_ground_shadow(x, wild_hero_feet(id), 5, 2);
terrain_draw_held_tool(id, true);
fishing_draw_world(id);
draw_sprite_ext(sprite_index, image_index, x, y,
    image_xscale, image_yscale, image_angle, image_blend, image_alpha);
terrain_draw_held_tool(id, false);
gpu_set_texfilter(previous_filter);
