var old_colour = draw_get_color();
var old_alpha = draw_get_alpha();

with (obj_wild_resource) wild_draw_hp_bar(id);
wild_particles_draw(id);

if (!is_undefined(hover))
{
    // The resource that will be hit draws its own white outline (obj_wild_resource Draw).
    // The aimed tile cursor is drawn right after the Tiles layer (wild_draw_tile_cursor),
    // so trees, stones and the hero cover it.
}

draw_set_color(old_colour);
draw_set_alpha(old_alpha);
