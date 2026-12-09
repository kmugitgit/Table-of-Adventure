// New game: cover the title with the loading screen until the wild room takes over.
if (wild_loading_goto > 0) { wild_loading_draw(0, 1); exit; }
// While the wild map builds, show its progress here (this menu is always drawn) and hide the HUD.
if (room == rm_survival && wild_world_loading())
{
    var wild_progress = 0;
    with (obj_wild_controller) if (!is_undefined(wild_job)) wild_progress = wild_job.progress;
    wild_loading_draw(wild_progress, 1);
    exit;
}

// 메뉴 페이지가 바뀌면 패널 등장 애니메이션을 다시 시작합니다.
if (menu_page != ui_panel_last_page)
{
    var from_closed = ui_panel_last_page == TitleMenuPage.Title || ui_panel_last_page == TitleMenuPage.Playing;
    ui_panel_from = from_closed ? 0.82 : 0.95;
    ui_panel_anim = from_closed ? 0 : 0.35;
    ui_panel_last_page = menu_page;
}
ui_panel_anim = ui_tween_toward(ui_panel_anim, 1, 0.24);

if (global.developer.open) { developer_draw(); exit; }
draw_game_hud();
wild_time_draw_hud(id);   // 야생 전용 시계: 화면 위 가운데 (scr_wild_time)
player_stats_draw_hud(id);
minimap_draw(id);
if(global.minimap.expanded)exit;
if (room != rm_market && item_book_open)
{
    // 도감: 아래에서 살짝 튀어 올라오며 펼쳐집니다.
    if (ui_book_anim <= 0) ui_book_grid_key = "";
    ui_book_anim = ui_tween_toward(ui_book_anim, 1, 0.26);
    ui_draw_dim(0.52 * ui_ease_out_cubic(ui_book_anim));
    if (ui_book_anim < 1)
    {
        var book_pop = ui_ease_out_back(ui_book_anim, 1.4);
        ui_transform_begin(display_get_gui_width() * 0.5, display_get_gui_height() * 0.5,
            lerp(0.8, 1, book_pop), 0, (1 - ui_ease_out_cubic(ui_book_anim)) * display_get_gui_height() * 0.12);
        scr_item_book_draw(id);
        ui_transform_end();
    }
    else scr_item_book_draw(id);
    exit;
}
ui_book_anim = 0;
if (menu_page == TitleMenuPage.Playing)
{
    controls_draw(id);
    controls_draw_shortcuts(id);
}
if (menu_page == TitleMenuPage.Title || menu_page == TitleMenuPage.Playing) exit;

var previous_filter = gpu_get_texfilter();
var previous_colour = draw_get_color();
var previous_alpha = draw_get_alpha();
var previous_font = draw_get_font();
var previous_halign = draw_get_halign();
var previous_valign = draw_get_valign();
gpu_set_texfilter(false);
draw_set_alpha(1);

if (!surface_exists(panel_surface)) panel_surface = surface_create(panel_width, panel_height);
if (surface_exists(panel_surface) && surface_set_target(panel_surface))
{
    draw_clear_alpha(c_black, 0);

    draw_set_font(panel_font);
    draw_set_valign(fa_middle);

    // 야생 지도와 같은 나무 틀 + 이중 금테 + 모서리 징, 제목은 빨간 리본에 올립니다.
    draw_panel_frame();
    var heading;
    switch (menu_page)
    {
        case TitleMenuPage.Codex: heading = "도감"; break;
        case TitleMenuPage.Settings: heading = "설정"; break;
        case TitleMenuPage.Controls: heading = "모험가 수첩"; break;
        case TitleMenuPage.Pause: heading = "일시정지"; break;
        case TitleMenuPage.ExitConfirm: heading = "나가기"; break;
        case TitleMenuPage.SaveName: heading = "저장 이름"; break;
        case TitleMenuPage.DeleteSave: heading = "저장 삭제"; break;
        default: heading = "불러오기"; break;
    }
    draw_panel_ribbon(212, 26, heading);
    draw_set_valign(fa_middle);

    if (menu_page == TitleMenuPage.Codex)
    {
        for (var tab = 0; tab < array_length(codex_tabs); tab++)
            draw_control(codex_tab_bounds(tab), codex_tabs[tab], codex_category == tab);
        draw_bevel(25, 81, 399, 207, 3, make_color_rgb(64, 44, 31));

        if (codex_category == 1)
        {
            draw_set_color(parchment);
            draw_set_halign(fa_center);
            for (var tier = 0; tier < array_length(codex_tiers); tier++)
                draw_text(140 + tier * 54, 92, codex_tiers[tier]);
            draw_set_halign(fa_left);
            for (var tool = 0; tool < array_length(codex_tool_names); tool++)
                draw_text(34, 121 + tool * 34, codex_tool_names[tool]);
        }

        var items = codex_catalog[codex_category];
        var hover_entry = undefined;
        for (var slot = 0; slot < codex_page_size(); slot++)
        {
            var index = codex_page * codex_page_size() + slot;
            var bounds = codex_slot_bounds(slot);
            var has_entry = index < array_length(items);
            var found = has_entry && codex_was_found(items[index].id);
            var hover = has_entry && over_control(bounds);
            var selected = has_entry && codex_selected == index;
            draw_bevel(bounds[0], bounds[1], bounds[2], bounds[3], 2,
                hover && found ? gold : (selected ? moss : bronze));
            draw_bevel(bounds[0] + 2, bounds[1] + 2, bounds[2] - 2, bounds[3] - 2, 1, shadow);
            if (!has_entry) continue;
            codex_draw_item(items[index], bounds, found);
            if (hover && found) hover_entry = items[index];
        }

        if (codex_last_page() > 0)
        {
            draw_set_color(parchment);
            draw_set_halign(fa_center);
            draw_text(212, 207, string(codex_page + 1) + " / " + string(codex_last_page() + 1));
            if (codex_page > 0) draw_control(load_previous_bounds, "이전 목록", false);
            if (codex_page < codex_last_page()) draw_control(load_next_bounds, "다음 목록", false);
        }

        if (!is_undefined(hover_entry))
        {
            var popup_width = 190;
            var text_width = popup_width - 18;
            var title_height = string_height_ext(hover_entry.name, 20, text_width);
            var desc_height = string_height_ext(hover_entry.description, 20, text_width);
            var popup_height = min(188, title_height + desc_height + 28);
            var popup_x = clamp(round(panel_mouse_x()) + 9, 15, panel_width - popup_width - 15);
            var popup_y = clamp(round(panel_mouse_y()) + 9, 49, panel_height - popup_height - 10);
            draw_bevel(popup_x + 2, popup_y + 3, popup_x + popup_width + 2, popup_y + popup_height + 3, 3, shadow);
            draw_bevel(popup_x, popup_y, popup_x + popup_width, popup_y + popup_height, 3, gold);
            draw_bevel(popup_x + 2, popup_y + 2, popup_x + popup_width - 2, popup_y + popup_height - 2, 2,
                make_color_rgb(226, 200, 149));
            var previous_scissor = gpu_get_scissor();
            gpu_set_scissor(popup_x + 8, popup_y + 8, text_width, popup_height - 16);
            draw_set_color(make_color_rgb(63, 43, 29));
            draw_set_halign(fa_left);
            draw_set_valign(fa_top);
            draw_text_ext(popup_x + 9, popup_y + 8, hover_entry.name, 20, text_width);
            draw_set_color(bronze);
            draw_line(popup_x + 9, popup_y + title_height + 13, popup_x + popup_width - 9, popup_y + title_height + 13);
            draw_set_color(make_color_rgb(63, 43, 29));
            draw_text_ext(popup_x + 9, popup_y + title_height + 19, hover_entry.description, 20, text_width);
            draw_set_valign(fa_middle);
            gpu_set_scissor(previous_scissor);
        }
    }
    else if (menu_page == TitleMenuPage.Settings)
    {
        // 소리 / 화면 탭
        for (var tab = 0; tab < array_length(settings_tab_labels); tab++)
            draw_control(settings_tab_bounds(tab), settings_tab_labels[tab], settings_tab == tab);
        if (settings_tab == 0)
        {
            for (var i = SettingsSlider.Master; i <= SettingsSlider.Ambient; i++)
            {
                draw_settings_slider(i, volumes[i], round(volumes[i] * 100));
            }
        }
        else
        {
            var size_position = (ui_percent - ui_scale_min) / (ui_scale_max - ui_scale_min);
            draw_settings_slider(SettingsSlider.InterfaceSize, size_position, ui_percent);

            draw_set_color(parchment);
            draw_set_halign(fa_left);
            draw_set_valign(fa_middle);
            draw_text(40, 133 + panel_text_offset_y, "화면 모드");
            draw_text(40, 157 + panel_text_offset_y, "시간대 연출");
            draw_text(40, 181 + panel_text_offset_y, "바라보는 방향");

            var fullscreen = window_get_fullscreen();
            draw_control(windowed_bounds, "창 모드", !fullscreen);
            draw_control(fullscreen_bounds, "전체 화면", fullscreen);
            draw_control(daylight_on_bounds, "켜기", global.ui_daylight_enabled);
            draw_control(daylight_off_bounds, "끄기", !global.ui_daylight_enabled);
            draw_control(facing_mouse_bounds, "마우스", !global.face_move_direction);
            draw_control(facing_move_bounds, "이동 방향", global.face_move_direction);
        }
    }
    else if (menu_page == TitleMenuPage.Controls)
    {
        var keys = ["WASD / 방향키", "F", "왼 / 오른 클릭", "1~9 / 휠", "Tab", "Shift + 휠", "R / M", "요리"];
        var actions = ["이동", "문 앞에서 들어가기", "공격 / 농사 (갈기·물·심기·수확)", "퀵슬롯 선택", "가방 열기 / 닫기", "선택한 농기구의 작업 범위 조절", "도감 / 지도 열기", "재료를 작업대나 조리기구로 드래그"];
        draw_set_halign(fa_left);
        for (var row = 0; row < array_length(keys); row++)
        {
            draw_set_color(gold);
            draw_text(30, 63 + row * 17, keys[row]);
            draw_set_color(parchment);
            draw_text(149, 63 + row * 17, actions[row]);
        }
        draw_set_color(make_color_rgb(190, 157, 119));
        draw_set_halign(fa_center);
        draw_text(212, 202, "낚시 · 표시된 WASD 입력 / 우클릭 또는 F로 취소");
    }
    else if (menu_page == TitleMenuPage.Pause)
    {
        draw_pause_summary();
        // 마우스가 움직였을 때만 마우스 위치로 선택을 옮겨, 키보드 선택을 덮어쓰지 않습니다.
        var pointer_x = device_mouse_x_to_gui(0);
        var pointer_y = device_mouse_y_to_gui(0);
        if (pointer_x != pause_pointer_last_x || pointer_y != pause_pointer_last_y)
        {
            pause_pointer_last_x = pointer_x;
            pause_pointer_last_y = pointer_y;
            for (var b = 0; b < 4; b++)
            {
                if (over_control(pause_button_bounds(b))) pause_focus = b;
            }
        }
        for (var b = 0; b < 4; b++)
        {
            ui_pause_hover[b] = ui_approach(ui_pause_hover[b], pause_focus == b ? 1 : 0, 16);
            draw_pause_button(b, ui_pause_hover[b]);
        }
        draw_set_halign(fa_center);
        draw_set_valign(fa_middle);
        draw_set_color(muted);
        draw_text(212, 233 + panel_text_offset_y, "ESC 계속하기 · W/S 선택 · Enter 결정");
    }
    else if (menu_page == TitleMenuPage.ExitConfirm)
    {
        draw_control(exit_save_bounds, "저장하고 나가기", false);
        draw_control(exit_discard_bounds, "저장하지 않고 나가기", false);
        if (menu_error != "")
        {
            draw_set_color(parchment);
            draw_text(212, 187, menu_error);
        }
    }
    else if (menu_page == TitleMenuPage.SaveName)
    {
        draw_set_color(parchment);
        draw_set_halign(fa_left);
        draw_text(35, 70, "저장 이름을 입력하세요.");
        draw_set_halign(fa_right);
        draw_text(389, 70, string(string_length(save_name)) + " / " + string(save_name_limit));

        draw_bevel(save_name_bounds[0], save_name_bounds[1], save_name_bounds[2],
            save_name_bounds[3], 3, gold);
        draw_bevel(35, 88, 389, 122, 2, shadow);
        var caret = (current_time mod 900 < 450) ? "_" : "";
        var input_text = save_name + caret;
        // Keep the caret visible when the typed name exceeds the field width.
        while (string_width(input_text) > 334)
        {
            input_text = string_delete(input_text, 1, 1);
        }
        draw_set_color(parchment);
        draw_set_halign(fa_left);
        draw_text(43, 107, input_text);

        draw_set_halign(fa_center);
        if (menu_error != "") draw_text(212, 145, menu_error);
        var label = overwrite_name == "" ? "저장하고 나가기" : "덮어쓰기";
        draw_control(save_submit_bounds, label, overwrite_name != "");
    }
    else if (menu_page == TitleMenuPage.DeleteSave)
    {
        draw_set_color(parchment);
        draw_text(212, 75, "이 저장을 삭제하시겠습니까?");

        var confirm_name = delete_entry.name;
        if (string_width(confirm_name) > 360)
        {
            confirm_name = string_insert("\n", confirm_name, (string_length(confirm_name) div 2) + 1);
        }
        draw_set_color(gold);
        draw_set_valign(fa_top);
        draw_text(212, 103, confirm_name);
        draw_set_valign(fa_middle);

        draw_control(delete_cancel_bounds, "취소", false);
        draw_control(delete_submit_bounds, "삭제", false);
        if (menu_error != "")
        {
            draw_set_color(parchment);
            draw_text(212, 221, menu_error);
        }
    }
    else if (array_length(load_entries) > 0)
    {
        for (var i = 0; i < load_page_size; i++)
        {
            var index = load_page * load_page_size + i;
            if (index >= array_length(load_entries)) break;
            var entry = load_entries[index];
            var bounds = load_row_bounds(i);
            draw_control(bounds, "", false);
            draw_control(load_delete_bounds(i), "삭제", false);

            draw_set_color(parchment);
            draw_set_halign(fa_left);
            var display_name = entry.name;
            var name_width = bounds[2] - 57;
            if (string_width(display_name) > name_width)
            {
                while (string_width(display_name + "...") > name_width)
                {
                    display_name = string_delete(display_name, string_length(display_name), 1);
                }
                display_name += "...";
            }
            var name_y = bounds[1] + (entry.saved_at > 0 ? 9 : 18);
            draw_text(46, name_y, display_name);
            if (entry.saved_at > 0)
            {
                draw_set_color(gold);
                var date_label = date_date_string(entry.saved_at) + "  " + date_time_string(entry.saved_at);
                draw_text(46, bounds[1] + 25, date_label);
            }
        }
        if (load_last_page() > 0)
        {
            draw_set_color(parchment);
            draw_set_halign(fa_center);
            draw_text(212, 207, string(load_page + 1) + " / " + string(load_last_page() + 1));
            if (load_page > 0) draw_control(load_previous_bounds, "이전 목록", false);
            if (load_page < load_last_page()) draw_control(load_next_bounds, "다음 목록", false);
        }
    }
    else
    {
        draw_text(212, 123 + panel_text_offset_y, menu_error);
    }

    if (menu_page != TitleMenuPage.Pause && menu_page != TitleMenuPage.DeleteSave)
        draw_control(back_bounds, menu_page == TitleMenuPage.Codex ? "닫기 [R]" : "뒤로", false);
    surface_reset_target();
}

// 배경은 서서히 어두워지고, 패널은 살짝 튀며 커집니다.
var panel_fade = ui_ease_out_cubic(ui_panel_anim / 0.6);
ui_draw_dim(0.58 * (ui_panel_from < 0.9 ? panel_fade : 1));
draw_set_alpha(1);
draw_set_color(c_white);
if (surface_exists(panel_surface))
{
    var scale = panel_scale();
    var pop = lerp(ui_panel_from, 1, ui_ease_out_back(ui_panel_anim, 1.6));
    var centre_x = panel_left() + panel_width * scale * 0.5;
    var centre_y = panel_top() + panel_height * scale * 0.5;
    var draw_scale = scale * pop;
    var smooth_state = ui_smooth_begin(draw_scale);
    draw_surface_ext(panel_surface,
        centre_x - panel_width * draw_scale * 0.5,
        centre_y - panel_height * draw_scale * 0.5 + (1 - panel_fade) * 10 * scale,
        draw_scale, draw_scale, 0, c_white, panel_fade);
    ui_smooth_end(smooth_state);
}

draw_set_font(previous_font);
draw_set_halign(previous_halign);
draw_set_valign(previous_valign);
draw_set_color(previous_colour);
draw_set_alpha(previous_alpha);
gpu_set_texfilter(previous_filter);
