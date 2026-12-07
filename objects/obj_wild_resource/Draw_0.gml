// A short sideways wobble on each hit, and a white flash that fades quickly.
var wobble = 0;
// Ground shadow at the base; it stays put while the sprite wobbles.
draw_resource_shadow(id);
if (shake_time > 0) wobble = round(sin(shake_time * 70) * 2 * (shake_time / 0.2));
// The resource the hero can act on gets a 1 px white outline around its silhouette.
var targeted = instance_exists(obj_wild_controller) && !is_undefined(obj_wild_controller.hover)
    && obj_wild_controller.hover.inst == id;
// 슬라임이 손 닿는 곳에서 가리켜지면 슬라임이 먼저 맞으니 나무·돌 테두리는 숨깁니다.
if (targeted && monster_hover_target() == noone)
{
    // 옆의 오브젝트가 테두리를 가리지 않도록 맨 앞에서 그립니다 (scr_outline).
    outline_request_sprite(sprite_index, image_index, x + wobble, y, image_xscale, image_yscale);
}
// 주인공을 가리면 주인공 둘레만 투명하게 그립니다 (scr_see_through).
var see_hole = stump ? false : see_through_begin(depth);   // 밑동은 투명하게 만들지 않습니다
draw_sprite_ext(sprite_index, image_index, x + wobble, y, image_xscale, image_yscale, 0, c_white, 1);
see_through_end(see_hole);
if (flash > 0)
{
    gpu_set_fog(true, c_white, 0, 1);
    draw_sprite_ext(sprite_index, image_index, x + wobble, y, image_xscale, image_yscale, 0, c_white, flash * 0.6);
    gpu_set_fog(false, c_white, 0, 1);
}
// Particles share the resource's depth: things in front of its base cover them.
if (array_length(particles) > 0)
{
    var old_colour = draw_get_color();
    wild_particles_draw(id);
    draw_set_color(old_colour);
}
