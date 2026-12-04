/// Soft ground shadows under the hero and world objects, in the same style as the shadow of
/// dropped items (obj_item_drop): a black ellipse at 25 % alpha, drawn before the sprite.

/// Draws a shadow centred on ground point (_x, _y), _half_w by _half_h pixels.
function draw_ground_shadow(_x, _y, _half_w, _half_h, _alpha = 0.25)
{
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    draw_set_color(c_black);
    draw_set_alpha(_alpha);
    draw_ellipse(round(_x - _half_w), round(_y - _half_h), round(_x + _half_w), round(_y + _half_h), false);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
}

/// Shadow of a wild resource (tree, stump, stone, bush) at its base.
function draw_resource_shadow(_res)
{
    var area = wild_resource_footprint(_res);
    var cx = (area.x1 + area.x2) * 0.5;
    switch (wild_resource_family(_res))
    {
        case "tree":
            if (_res.stump) draw_ground_shadow(cx, area.y2 + 1, 6, 2);
            else draw_ground_shadow(cx, area.y2 + 1, 9, 3);
            break;
        case "bush":
            if (_res.resource_kind == "heartbeet") draw_ground_shadow(cx, area.y2, 6, 2);
            else draw_ground_shadow(cx, area.y2, 12, 3);
            break;
        default:
            draw_ground_shadow(cx, area.y2 - 1, 13, 3);
            break;
    }
}
