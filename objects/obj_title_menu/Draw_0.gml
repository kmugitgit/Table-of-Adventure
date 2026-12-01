if (room != rm_title || menu_page != TitleMenuPage.Title) exit;

var previous_filter = gpu_get_texfilter();
gpu_set_texfilter(false);

if (menu_page == TitleMenuPage.Title)
{
    // 버튼이 순서대로 아래에서 튀어 올라오고, 마우스를 올리면 부드럽게 커집니다.
    ui_title_intro += ui_dt();
    var sprite_w = sprite_get_width(button_sprite);
    var sprite_h = sprite_get_height(button_sprite);
    var centre_dx = sprite_w * 0.5 - sprite_get_xoffset(button_sprite);
    var centre_dy = sprite_h * 0.5 - sprite_get_yoffset(button_sprite);
    for (var i = 0; i < TitleMenuButton.Count; i++)
    {
        ui_title_hover[i] = ui_approach(ui_title_hover[i], i == hovered_button ? 1 : 0, 16);
        var hover_amount = ui_title_hover[i];
        var intro = clamp((ui_title_intro - 0.15 - i * 0.09) / 0.4, 0, 1);
        var intro_offset = (1 - ui_ease_out_back(intro, 1.8)) * 60;
        var draw_scale = button_scale * (1 + 0.06 * hover_amount);
        var row_y = button_y(i);
        var centre_x = x + centre_dx * button_scale;
        var centre_y = row_y + centre_dy * button_scale + intro_offset - 2 * hover_amount;
        var button_tint = merge_colour(c_white, make_color_rgb(255, 238, 200), hover_amount);
        draw_sprite_ext(button_sprite, i, centre_x - centre_dx * draw_scale, centre_y - centre_dy * draw_scale,
            draw_scale, draw_scale, 0, button_tint, ui_ease_out_cubic(intro));
        if (hover_amount > 0.02)
        {
            // 양옆 화살표는 안쪽으로 살랑살랑 움직입니다.
            var marker_width = sprite_w * draw_scale * 0.5 + 17;
            var sway = 4 * (ui_wave(0.8) * 0.5 + 0.5) + (1 - hover_amount) * 14;
            draw_set_alpha(hover_amount);
            draw_set_color(gold);
            draw_triangle(centre_x - marker_width - 11 - sway, centre_y - 8, centre_x - marker_width - 11 - sway, centre_y + 8,
                centre_x - marker_width - sway, centre_y, false);
            draw_triangle(centre_x + marker_width + 11 + sway, centre_y - 8, centre_x + marker_width + 11 + sway, centre_y + 8,
                centre_x + marker_width + sway, centre_y, false);
            draw_set_alpha(1);
        }
    }
    draw_set_color(c_white);
    gpu_set_texfilter(previous_filter);
    exit;
}
