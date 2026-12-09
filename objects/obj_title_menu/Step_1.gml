// The farm has its own music; other rooms keep the original track.
// Remember each track's position so returning to a room does not restart its music.
var wanted_bgm=room==rm_main?snd_bgm_farm:snd_bgm_main;
if(audio_group_is_loaded(audiogroup_music)
    &&(bgm_active_sound!=wanted_bgm||bgm_voice==-1||!audio_is_playing(bgm_voice))){
    if(bgm_voice!=-1){
        if(bgm_active_sound!=-1&&audio_is_playing(bgm_voice))
            bgm_saved_positions[$ audio_get_name(bgm_active_sound)]=audio_sound_get_track_position(bgm_voice);
        audio_stop_sound(bgm_voice);
    }
    bgm_active_sound=wanted_bgm;
    bgm_voice=audio_play_sound(wanted_bgm,0,true);
    var resume_position=variable_struct_get(bgm_saved_positions,audio_get_name(wanted_bgm));
    if(is_numeric(resume_position)&&resume_position>0&&resume_position<audio_sound_length(wanted_bgm))
        audio_sound_set_track_position(bgm_voice,resume_position);
}

// 야생: 배경음과 별개로 낮밤 소리를 함께 겹쳐 재생합니다. 해가 떠 있는 동안 snd_bgm_day, 해가 진 뒤에는 snd_bgm_night (scr_wild_time).
// 방을 나가면 멈추고, 곡마다 재생 위치를 따로 기억합니다.
if(!variable_instance_exists(id,"ambient_voice")){ambient_voice=-1;ambient_sound=-1;}
var wanted_ambient=room==rm_survival?(wild_time_is_night(wild_time_now())?snd_bgm_night:snd_bgm_day):-1;
if(ambient_sound!=wanted_ambient||(wanted_ambient!=-1&&(ambient_voice==-1||!audio_is_playing(ambient_voice)))){
    if(ambient_voice!=-1){
        if(ambient_sound!=-1&&audio_is_playing(ambient_voice))
            bgm_saved_positions[$ audio_get_name(ambient_sound)]=audio_sound_get_track_position(ambient_voice);
        audio_stop_sound(ambient_voice);
        ambient_voice=-1;
    }
    ambient_sound=wanted_ambient;
    if(wanted_ambient!=-1){
        ambient_voice=audio_play_sound(wanted_ambient,0,true,ambient_gain());
        var ambient_resume=variable_struct_get(bgm_saved_positions,audio_get_name(wanted_ambient));
        if(is_numeric(ambient_resume)&&ambient_resume>0&&ambient_resume<audio_sound_length(wanted_ambient))
            audio_sound_set_track_position(ambient_voice,ambient_resume);
    }
}

// New game: the loading screen is on screen, now enter the wild.
if (wild_loading_goto > 0)
{
    gameplay_input_blocked = true;
    wild_loading_goto--;
    if (wild_loading_goto == 0) room_goto(rm_survival);
    exit;
}

// ESC로 닫을 수 있는 지도가 열려 있었는지 (minimap_step이 ESC에 지도를 닫기 때문에 먼저 기억해 둡니다).
var minimap_was_open = variable_global_exists("minimap") && global.minimap.expanded;
if (developer_step(id)) exit;
if (minimap_step(id)) exit;

var click = mouse_check_button_pressed(mb_left);
var escape_pressed = keyboard_check_pressed(vk_escape);
// The menu controller persists while the player visits the market. Never let a
// stale codex state or the R shortcut draw the codex over the shop.
if (room == rm_market) item_book_open = false;
// 열려 있는 창(지도, 가방·작업대·상자·도마·조리대·메뉴판, 건축 메뉴)이 있으면 ESC는 그 창만 닫고 일시정지 메뉴는 열지 않습니다.
var escape_closed_window = escape_pressed && menu_page == TitleMenuPage.Playing && !item_book_open
    && ui_escape_close_window(minimap_was_open);
var pause_pressed = escape_pressed && room != rm_market && !escape_closed_window;
// 도마·조리대 창이 열려 있을 때의 R은 도감이 아니라 레시피북입니다 (scr_inventory "레시피북").
var item_book_pressed = (room == rm_main || room == rm_kitchen || room == rm_survival) && keyboard_check_pressed(ord("R")) && !recipe_book_window_open();
var in_title = room == rm_title;
gameplay_input_blocked = !in_title && (menu_page != TitleMenuPage.Playing || pause_pressed || item_book_open || item_book_pressed);

switch (menu_page)
{
    case TitleMenuPage.Playing:
        if (item_book_open || item_book_pressed)
        {
            scr_item_book_step(id);
        }
        else if (pause_pressed)
        {
            with (obj_main_chr_girl) inventory_close();
            menu_page = TitleMenuPage.Pause;
        }
        else
        {
            play_time_ms += delta_time / 1000;
            game_clock_advance(delta_time / 1000000);
        }
        exit;

    case TitleMenuPage.Codex:
        if (escape_pressed || (click && over_control(back_bounds)))
        {
            menu_page = TitleMenuPage.Playing;
            exit;
        }
        var category_direction = keyboard_check_pressed(ord("E")) - keyboard_check_pressed(ord("Q"));
        if (category_direction != 0)
        {
            codex_set_category(codex_category + category_direction);
            exit;
        }
        if (click)
        {
            for (var tab = 0; tab < array_length(codex_tabs); tab++)
            {
                if (over_control(codex_tab_bounds(tab)))
                {
                    codex_set_category(tab);
                    exit;
                }
            }
        }
        var items = codex_catalog[codex_category];
        var direction_x = (keyboard_check_pressed(vk_right) || keyboard_check_pressed(ord("D")))
            - (keyboard_check_pressed(vk_left) || keyboard_check_pressed(ord("A")));
        var direction_y = (keyboard_check_pressed(vk_down) || keyboard_check_pressed(ord("S")))
            - (keyboard_check_pressed(vk_up) || keyboard_check_pressed(ord("W")));
        if (array_length(items) > 0 && (direction_x != 0 || direction_y != 0))
        {
            var columns = codex_columns();
            var row = codex_selected div columns;
            var column = codex_selected mod columns;
            column = clamp(column + direction_x, 0, columns - 1);
            row = clamp(row + direction_y, 0, (array_length(items) - 1) div columns);
            codex_select(min(row * columns + column, array_length(items) - 1));
            exit;
        }
        if (mouse_wheel_up() || (click && codex_page > 0 && over_control(load_previous_bounds)))
        {
            codex_set_page(codex_page - 1);
            exit;
        }
        if (mouse_wheel_down() || (click && codex_page < codex_last_page() && over_control(load_next_bounds)))
        {
            codex_set_page(codex_page + 1);
            exit;
        }
        if (click)
        {
            for (var slot = 0; slot < codex_page_size(); slot++)
            {
                var index = codex_page * codex_page_size() + slot;
                if (index >= array_length(items)) break;
                if (over_control(codex_slot_bounds(slot)))
                {
                    codex_select(index);
                    break;
                }
            }
        }
        exit;

    case TitleMenuPage.Controls:
        if (escape_pressed || (click && over_control(back_bounds)))
            menu_page = TitleMenuPage.Pause;
        exit;

    case TitleMenuPage.Pause:
        // W/S(방향키)로 고르고 Enter/Space로 결정할 수도 있습니다.
        var pause_move = (keyboard_check_pressed(vk_down) || keyboard_check_pressed(ord("S")))
            - (keyboard_check_pressed(vk_up) || keyboard_check_pressed(ord("W")));
        if (pause_move != 0) pause_focus = (pause_focus + pause_move + 4) mod 4;
        var pause_choice = -1;
        if (keyboard_check_pressed(vk_enter) || keyboard_check_pressed(vk_space)) pause_choice = pause_focus;
        if (click)
        {
            for (var b = 0; b < 4; b++)
            {
                if (over_control(pause_button_bounds(b))) { pause_choice = b; break; }
            }
        }
        if (escape_pressed) pause_choice = 0;
        switch (pause_choice)
        {
            case 0:
                pause_focus = 0;
                menu_page = TitleMenuPage.Playing;
                break;
            case 1: menu_page = TitleMenuPage.Controls; break;
            case 2: menu_page = TitleMenuPage.Settings; settings_tab = 0; break;
            case 3:
                menu_error = "";
                menu_page = TitleMenuPage.ExitConfirm;
                break;
        }
        exit;

    case TitleMenuPage.ExitConfirm:
        if (escape_pressed || (click && over_control(back_bounds)))
        {
            menu_page = TitleMenuPage.Pause;
        }
        else if (click && over_control(exit_save_bounds))
        {
            // A continued game goes straight back into its own save file.
            if (current_save_name != "")
            {
                var own_files = named_save_files(save_name_key(current_save_name));
                if (write_progress(current_save_name, own_files, latest_progress(own_files, 2)))
                    return_to_title();
                else
                    menu_error = "저장에 실패했습니다.";
                exit;
            }
            save_name = "";
            overwrite_name = "";
            menu_error = "";
            begin_save_name_input();
            menu_page = TitleMenuPage.SaveName;
        }
        else if (click && over_control(exit_discard_bounds))
        {
            return_to_title();
        }
        exit;

    case TitleMenuPage.SaveName:
        if (escape_pressed || (click && over_control(back_bounds)))
        {
            end_save_name_input();
            menu_error = "";
            menu_page = TitleMenuPage.ExitConfirm;
            exit;
        }

        var entered = keyboard_string;
        if (keyboard_check(vk_control) && keyboard_check_pressed(ord("V")) && clipboard_has_text())
        {
            entered += clipboard_get_text();
        }
        entered = clean_save_input(entered);
        if (entered != keyboard_string) keyboard_string = entered;
        if (entered != save_name)
        {
            save_name = entered;
            overwrite_name = "";
            menu_error = "";
        }

        if (keyboard_check_pressed(vk_enter) || (click && over_control(save_submit_bounds)))
        {
            var name_to_save = string_trim(save_name);
            if (name_to_save == "")
            {
                menu_error = "저장할 이름을 입력하세요.";
                exit;
            }
            var files = named_save_files(save_name_key(name_to_save));
            var previous = latest_progress(files, 2);
            if (is_struct(previous) && overwrite_name != name_to_save)
            {
                overwrite_name = name_to_save;
                menu_error = "같은 이름의 저장이 있습니다.";
                exit;
            }
            if (write_progress(name_to_save, files, previous))
            {
                end_save_name_input();
                return_to_title();
            }
            else
            {
                menu_error = "저장에 실패했습니다.";
            }
        }
        exit;

    case TitleMenuPage.DeleteSave:
        if (escape_pressed || (click && over_control(delete_cancel_bounds)))
        {
            delete_entry = undefined;
            menu_page = TitleMenuPage.Load;
        }
        else if (click && over_control(delete_submit_bounds))
        {
            if (delete_progress(delete_entry))
            {
                var previous_page = load_page;
                delete_entry = undefined;
                refresh_load_entries();
                load_page = min(previous_page, load_last_page());
                menu_page = TitleMenuPage.Load;
            }
            else
            {
                menu_error = "저장을 삭제하지 못했습니다.";
            }
        }
        exit;

    case TitleMenuPage.Load:
        if (escape_pressed || (click && over_control(back_bounds)))
        {
            hovered_button = -1;
            menu_page = TitleMenuPage.Title;
            exit;
        }

        if (keyboard_check_pressed(vk_left) || mouse_wheel_up()
            || (click && over_control(load_previous_bounds)))
        {
            load_page = max(0, load_page - 1);
            exit;
        }
        if (keyboard_check_pressed(vk_right) || mouse_wheel_down()
            || (click && over_control(load_next_bounds)))
        {
            load_page = min(load_last_page(), load_page + 1);
            exit;
        }
        if (click)
        {
            for (var i = 0; i < load_page_size; i++)
            {
                var index = load_page * load_page_size + i;
                if (index >= array_length(load_entries)) break;
                if (over_control(load_delete_bounds(i)))
                {
                    delete_entry = load_entries[index];
                    menu_error = "";
                    menu_page = TitleMenuPage.DeleteSave;
                    break;
                }
                if (over_control(load_row_bounds(i)))
                {
                    pending_load = load_entries[index].data;
                    // Legacy saves have no name: they ask for one the first time they are saved.
                    current_save_name = pending_load.version == 2 ? pending_load.name : "";
                    // Before entering the room: rm_survival builds its map from this seed at once.
                    wild_world_restore(variable_struct_get(pending_load, "wild"));
                    terrain_restore_changes(variable_struct_get(pending_load, "terrain_changes"));
                    global.planted_crops = [];
                    // 설치된 건축 구역: 방에 들어가면 주인공 Create에서 다시 만듭니다.
                    building_restore(variable_struct_get(pending_load, "build_areas"));
                    room_goto(asset_get_index(pending_load.room_name));
                    break;
                }
            }
        }
        exit;

    case TitleMenuPage.Title:
        var left = x + (sprite_get_bbox_left(button_sprite) - sprite_get_xoffset(button_sprite)) * button_scale;
        var right = x + (sprite_get_bbox_right(button_sprite) - sprite_get_xoffset(button_sprite)) * button_scale;
        var top = (sprite_get_bbox_top(button_sprite) - sprite_get_yoffset(button_sprite)) * button_scale;
        var bottom = (sprite_get_bbox_bottom(button_sprite) - sprite_get_yoffset(button_sprite)) * button_scale;
        hovered_button = -1;

        for (var i = 0; i < TitleMenuButton.Count; i++)
        {
            var row_y = button_y(i);
            if (point_in_rectangle(mouse_x, mouse_y, left, row_y + top, right, row_y + bottom))
            {
                hovered_button = i;
                break;
            }
        }

        if (click)
        {
            switch (hovered_button)
            {
                case TitleMenuButton.New:
                    current_save_name = "";
                    play_time_ms = 0;
                    game_minutes = 6 * 60;
                    player_stats_reset();
                    inventory_reset();
                    // A new game starts in the wild with an empty bag (no farm starter tools).
                    global.inventory_slots = array_create(array_length(global.inventory_slots), undefined);
                    // 새 게임 지급품: 식당 설계도 1장 (scr_building).
                    building_reset();
                    building_grant_starter_blueprints();
                    wild_world_reset();
                    global.windmill_return = undefined;
                    // Show the loading screen for a frame first; loading the big wild room takes a moment.
                    wild_loading_goto = 2;
                    break;
                case TitleMenuButton.Load:
                    refresh_load_entries();
                    menu_page = TitleMenuPage.Load;
                    break;
                case TitleMenuButton.Settings: menu_page = TitleMenuPage.Settings; settings_tab = 0; break;
                case TitleMenuButton.Exit: game_end(); break;
            }
        }
        exit;
}

if (escape_pressed || (click && over_control(back_bounds)))
{
    if (dragged_slider != -1) save_settings();
    dragged_slider = -1;
    hovered_button = -1;
    menu_page = in_title ? TitleMenuPage.Title : TitleMenuPage.Pause;
    exit;
}

if (menu_page != TitleMenuPage.Settings) exit;

if (click)
{
    // 소리 / 화면 탭
    for (var tab = 0; tab < array_length(settings_tab_labels); tab++)
        if (over_control(settings_tab_bounds(tab))) settings_tab = tab;
    var first_slider = settings_tab == 0 ? SettingsSlider.Master : SettingsSlider.InterfaceSize;
    var last_slider = settings_tab == 0 ? SettingsSlider.Ambient : SettingsSlider.InterfaceSize;
    for (var i = first_slider; i <= last_slider; i++)
    {
        if (over_slider(i))
        {
            drag_start_scale = panel_scale();
            dragged_slider = i;
            break;
        }
    }

    if (settings_tab == 1 && (over_control(daylight_on_bounds) || over_control(daylight_off_bounds)))
    {
        var daylight = over_control(daylight_on_bounds);
        if (global.ui_daylight_enabled != daylight)
        {
            global.ui_daylight_enabled = daylight;
            save_settings();
        }
    }

    if (settings_tab == 1 && (over_control(facing_mouse_bounds) || over_control(facing_move_bounds)))
    {
        var face_move = over_control(facing_move_bounds);
        if (global.face_move_direction != face_move)
        {
            global.face_move_direction = face_move;
            save_settings();
        }
    }

    if (settings_tab == 1 && (over_control(windowed_bounds) || over_control(fullscreen_bounds)))
    {
        var fullscreen = over_control(fullscreen_bounds);
        if (window_get_fullscreen() != fullscreen)
        {
            window_set_fullscreen(fullscreen);
            save_settings();
        }
    }
}

if (dragged_slider != -1)
{
    var holding = mouse_check_button(mb_left);
    if (click || holding || mouse_check_button_released(mb_left))
    {
        var position = clamp((panel_mouse_x() - slider_left) / (slider_right - slider_left), 0, 1);
        if (dragged_slider == SettingsSlider.InterfaceSize)
        {
            ui_percent = round(lerp(ui_scale_min, ui_scale_max, position));
        }
        else
        {
            var gain = round(position * 100) / 100;
            if (volumes[dragged_slider] != gain)
            {
                volumes[dragged_slider] = gain;
                apply_audio_volumes();   // 드래그 중에는 소리를 내지 않고 음량만 바꿉니다
            }
        }
    }
    if (!holding)
    {
        // 손을 뗄 때만 작물 수확 소리로 지금 음량을 한 번 들려줍니다.
        if (dragged_slider != SettingsSlider.InterfaceSize) play_volume_preview(dragged_slider, true);
        save_settings();
        dragged_slider = -1;
    }
}
