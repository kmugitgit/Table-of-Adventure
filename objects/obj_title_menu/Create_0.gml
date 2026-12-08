enum TitleMenuPage { Title, Settings, Load, Playing, Pause, ExitConfirm, SaveName, DeleteSave, Codex, Controls }
enum TitleMenuButton { New, Load, Settings, Exit, Count }
enum SettingsSlider { Master, Effects, Music, Ambient, InterfaceSize }

panel_surface = -1;
game_hud_surface = -1;
panel_font = -1;
if (instance_number(obj_title_menu) > 1)
{
    var controller = instance_find(obj_title_menu, 0);
    if (controller == id) controller = instance_find(obj_title_menu, 1);
    controller.x = x;
    controller.y = y;
    instance_destroy();
    exit;
}

persistent = true;
developer_initialize();
minimap_initialize();
controls_initialize();
menu_page = room == rm_title ? TitleMenuPage.Title : TitleMenuPage.Playing;
gameplay_input_blocked = false;
item_book_open = false;
item_book_entries = scr_item_book_entries();
item_book_tags = ["plant", "condiment", "meat", "fish", "food"];
item_book_tag_index = 0;
item_book_found_only = false;
item_book_scroll_row = 0;
item_book_selected_index = 0;
item_book_dragging_scrollbar = false;
item_book_scroll_drag_offset = 0;
play_time_ms = 0;
game_minutes = 6 * 60;
game_minutes_per_second = 1;
pending_load = undefined;
menu_error = "";
legacy_save_files = ["progress_a.json", "progress_b.json"];
named_save_prefix = "progress_named_";
save_name_limit = 24;
restore_fullscreen_after_save_name = false;
save_name = "";
overwrite_name = "";
// Name of the save this game came from (or was first saved as). Empty for a new game:
// only then does "저장하고 나가기" ask for a name; otherwise it overwrites that save.
current_save_name = "";
load_entries = [];
load_page = 0;
load_page_size = 4;
delete_entry = undefined;
inventory_initialize();
codex_catalog = scr_item_book_catalog();
codex_tabs = ["씨앗", "농기구"];
codex_tiers = ["나무", "구리", "철", "금", "티타늄"];
codex_tool_names = ["괭이", "물뿌리개", "삽"];
codex_category = 0;
codex_selected = 0;
codex_page = 0;
if (!variable_global_exists("codex_discovered")) global.codex_discovered = [];

codex_columns = function() { return codex_category == 0 ? 9 : 5; };
codex_page_size = function() { return codex_columns() * 3; };
codex_tab_bounds = function(_index)
{
    var left = 73 + _index * 146;
    return [left, 52, left + 132, 77];
};
codex_slot_bounds = function(_slot)
{
    var columns = codex_columns();
    var col = _slot mod columns;
    var row = _slot div columns;
    if (codex_category == 0)
    {
        var left = 34 + col * 40;
        var top = 86 + row * 40;
        return [left, top, left + 36, top + 36];
    }
    var left = 124 + col * 54;
    var top = 105 + row * 34;
    return [left, top, left + 32, top + 32];
};
codex_last_page = function()
{
    return max(0, ceil(array_length(codex_catalog[codex_category]) / codex_page_size()) - 1);
};
codex_select = function(_index)
{
    codex_selected = _index;
    codex_page = _index div codex_page_size();
};
codex_set_category = function(_category)
{
    codex_category = (_category + array_length(codex_tabs)) mod array_length(codex_tabs);
    codex_select(0);
};
codex_set_page = function(_page)
{
    codex_select(clamp(_page, 0, codex_last_page()) * codex_page_size());
};

if (!variable_global_exists("windmill_return")) global.windmill_return = undefined;
if (!variable_global_exists("player_gold")) global.player_gold = 100;
// 체력·허기·마나·경험치 (scr_ui_anim 아래쪽)
player_stats_initialize();
hovered_button = -1;
dragged_slider = -1;

// 소리 설정: volumes = [전체 볼륨, 효과음, 음악, 배경음]. 슬라이더 100%일 때 원본 대비 이 비율로 재생합니다 (원본이 너무 커서).
//  - 전체 볼륨: audio_master_gain (모든 소리)
//  - 효과음: audiogroup_sfx 그룹 (60%)
//  - 음악: audiogroup_music 그룹 = snd_bgm_main, snd_bgm_farm (30%)
//  - 배경음: 야생 낮밤 소리 snd_bgm_day, snd_bgm_night (50%, 재생 중인 소리 하나하나의 음량으로 조절)
volume_output_scale = [1, 0.6, 0.3, 0.5];
volume_preview_time = -100000;
volume_preview_pending = false;
settings_tab = 0;   // 설정 창 탭: 0 소리, 1 화면
// New game: frames left showing the loading screen before going to the wild.
wild_loading_goto = 0;
ui_scale_min = 80;
ui_scale_max = 120;
settings_file = "settings.ini";

ini_open(settings_file);
volumes = [
    clamp(ini_read_real("audio", "master", 1), 0, 1),
    clamp(ini_read_real("audio", "sfx", 1), 0, 1),
    clamp(ini_read_real("audio", "music", 1), 0, 1),
    clamp(ini_read_real("audio", "ambient", 1), 0, 1)
];
// Older settings stored the index of the 80%, 100%, and 120% presets.
var old_size = clamp(round(ini_read_real("display", "ui_size", 1)), 0, 2);
ui_percent = clamp(round(ini_read_real("display", "ui_scale_percent", 80 + old_size * 20)),
    ui_scale_min, ui_scale_max);
var start_fullscreen = ini_read_real("display", "fullscreen", 0) != 0;
global.ui_daylight_enabled = ini_read_real("display", "daylight", 1) != 0;
// 캐릭터가 바라보는 방향: 기본은 WASD 이동 방향, "face_mouse" = 1 이면 마우스 쪽.
// (예전 키 face_move_direction은 기본값이 마우스였을 때 저장된 값이라 읽지 않습니다.)
global.face_move_direction = ini_read_real("controls", "face_mouse", 0) == 0;
ini_close();

// A single voice belongs to this persistent controller and survives room changes.
bgm_voice=-1;
bgm_active_sound=-1;
// 야생 낮밤 소리용 두 번째 소리 (Step_1)
ambient_voice=-1;
ambient_sound=-1;

/// 지금 소리 설정을 모든 소리에 적용합니다 (슬라이더를 움직일 때, 시작할 때).
apply_audio_volumes = function()
{
    audio_master_gain(volumes[SettingsSlider.Master]);
    audio_group_set_gain(audiogroup_sfx, volumes[SettingsSlider.Effects] * volume_output_scale[SettingsSlider.Effects], 0);
    audio_group_set_gain(audiogroup_music, volumes[SettingsSlider.Music] * volume_output_scale[SettingsSlider.Music], 0);
    if (ambient_voice != -1 && audio_is_playing(ambient_voice))
        audio_sound_gain(ambient_voice, ambient_gain(), 0);
};

/// 낮밤 소리 한 목소리에 줄 음량 (재생을 시작할 때와 설정을 바꿀 때 씁니다).
ambient_gain = function()
{
    return volumes[SettingsSlider.Ambient] * volume_output_scale[SettingsSlider.Ambient];
};

/// 소리 슬라이더에서 손을 뗄 때 작물 수확 소리로 그 슬라이더의 실제 음량을 한 번 들려줍니다.
/// 미리듣기 소리는 효과음 그룹(audiogroup_sfx)을 거치므로, 효과음 슬라이더 값으로 나눠서
/// 효과음 설정과 상관없이 각 슬라이더가 정하는 크기로 들리게 합니다.
///  - 전체 볼륨: 기준 크기(효과음 100%일 때의 크기)에 전체 볼륨이 곱해져 들립니다.
///  - 효과음: 효과음 슬라이더 값 그대로.
///  - 음악 / 배경음: 실제 음악·낮밤 소리가 나는 크기와 같게.
play_volume_preview = function(_slider, _force)
{
    if (!audio_group_is_loaded(audiogroup_sfx)) return;
    var sfx_level = max(0.01, volumes[SettingsSlider.Effects] * volume_output_scale[SettingsSlider.Effects]);
    var target = volume_output_scale[SettingsSlider.Effects];
    if (_slider == SettingsSlider.Effects) target = sfx_level;
    else if (_slider == SettingsSlider.Music) target = volumes[SettingsSlider.Music] * volume_output_scale[SettingsSlider.Music];
    else if (_slider == SettingsSlider.Ambient) target = ambient_gain();
    var voice = audio_play_sound(snd_harvest_crop, 1, false, clamp(target / sfx_level, 0, 1));
    volume_preview_time = current_time;
};
apply_audio_volumes();
bgm_saved_positions={};
audio_group_load(audiogroup_music);
// Sound effects live in their own group so the settings slider controls them.
audio_group_load(audiogroup_sfx);
if (os_type == os_windows) window_enable_borderless_fullscreen(true);
if (window_get_fullscreen() != start_fullscreen)
{
    window_set_fullscreen(start_fullscreen);
}

save_settings = function()
{
    ini_open(settings_file);
    ini_write_real("audio", "master", volumes[SettingsSlider.Master]);
    ini_write_real("audio", "sfx", volumes[SettingsSlider.Effects]);
    ini_write_real("audio", "music", volumes[SettingsSlider.Music]);
    ini_write_real("audio", "ambient", volumes[SettingsSlider.Ambient]);
    ini_write_real("display", "ui_scale_percent", ui_percent);
    ini_write_real("display", "fullscreen", window_get_fullscreen());
    ini_write_real("display", "daylight", global.ui_daylight_enabled ? 1 : 0);
    ini_write_real("controls", "face_mouse", global.face_move_direction ? 0 : 1);
    ini_close();

    var scale = ui_percent / 100;
    with (obj_main_chr_girl) inventory_scale = scale;
};

button_sprite = spr_title_menu_buttons;
button_scale = 0.375;
button_spacing = 96;
button_y = function(_index)
{
    return y + _index * button_spacing;
};

panel_font = ui_font_add(11);
// 오른쪽 위 상태 바의 숫자용 작은 픽셀 글꼴 (핫바 수량 글꼴과 같은 크기)
hud_stat_font = ui_font_add(7, false);

// Panel controls are drawn and hit-tested in the same low-resolution coordinates.
panel_width = 424;
panel_height = 260;
panel_text_offset_y = 3;
drag_start_scale = 1;
panel_scale = function()
{
    // Keep the track under the pointer until the user releases it.
    if (menu_page == TitleMenuPage.Settings && dragged_slider == SettingsSlider.InterfaceSize) return drag_start_scale;
    var base = min(display_get_gui_width() / 768, display_get_gui_height() / 432);
    return base * ui_percent / 100;
};
slider_left = 192;
slider_right = 345;
// 설정 화면: "소리"와 "화면" 두 탭으로 나눕니다. 슬라이더는 SettingsSlider 순서 (소리 탭 4줄, 화면 탭 1줄).
slider_y = [96, 122, 148, 174, 96];
slider_labels = ["전체 볼륨", "효과음", "음악 (메인·농장)", "배경음 (낮·밤)", "인터페이스 크기"];
settings_tab_labels = ["소리", "화면"];
settings_tab_bounds = function(_index)
{
    var left = 73 + _index * 146;
    return [left, 52, left + 132, 77];
};
// 화면 탭: 슬라이더 아래에 버튼 줄 셋 (높이 18, 간격 24)
windowed_bounds = [192, 124, 266, 142];
fullscreen_bounds = [272, 124, 346, 142];
daylight_on_bounds = [192, 148, 266, 166];
daylight_off_bounds = [272, 148, 346, 166];
facing_mouse_bounds = [192, 172, 266, 190];
facing_move_bounds = [272, 172, 346, 190];
back_bounds = [166, 216, 258, 242];
// 일시정지: 왼쪽은 오늘의 기록 카드, 오른쪽은 메뉴 버튼입니다.
pause_continue_bounds = [186, 58, 400, 92];
pause_controls_bounds = [186, 100, 400, 134];
pause_settings_bounds = [186, 142, 400, 176];
pause_exit_bounds = [186, 184, 400, 218];
pause_button_labels = ["계속하기", "모험가 수첩", "설정", "나가기"];
pause_button_hints = ["게임으로 돌아가기", "조작법 다시 보기", "소리와 화면", "저장하고 타이틀로"];
pause_focus = 0;
pause_button_bounds = function(_index)
{
    switch (_index)
    {
        case 0: return pause_continue_bounds;
        case 1: return pause_controls_bounds;
        case 2: return pause_settings_bounds;
    }
    return pause_exit_bounds;
};
exit_save_bounds = [96, 70, 328, 108];
exit_discard_bounds = [96, 122, 328, 160];
save_name_bounds = [33, 86, 391, 124];
save_submit_bounds = [111, 165, 313, 201];
load_previous_bounds = [33, 216, 129, 242];
load_next_bounds = [295, 216, 391, 242];
delete_cancel_bounds = [67, 162, 197, 198];
delete_submit_bounds = [227, 162, 357, 198];

load_row_bounds = function(_row)
{
    var top = 52 + _row * 39;
    return [33, top, 313, top + 34];
};

load_delete_bounds = function(_row)
{
    var bounds = load_row_bounds(_row);
    return [bounds[2] + 9, bounds[1], 391, bounds[3]];
};

load_last_page = function()
{
    return max(0, ceil(array_length(load_entries) / load_page_size) - 1);
};

panel_left = function()
{
    return round((display_get_gui_width() - panel_width * panel_scale()) * 0.5);
};
panel_top = function()
{
    return round((display_get_gui_height() - panel_height * panel_scale()) * 0.5);
};

panel_mouse_x = function()
{
    return (device_mouse_x_to_gui(0) - panel_left()) / panel_scale();
};
panel_mouse_y = function()
{
    return (device_mouse_y_to_gui(0) - panel_top()) / panel_scale();
};
over_control = function(_bounds)
{
    return point_in_rectangle(panel_mouse_x(), panel_mouse_y(),
        _bounds[0], _bounds[1], _bounds[2], _bounds[3]);
};
over_slider = function(_index)
{
    var row_y = slider_y[_index];
    return point_in_rectangle(panel_mouse_x(), panel_mouse_y(),
        slider_left - 7, row_y - 9, slider_right + 7, row_y + 9);
};

wood = make_color_rgb(47, 34, 26);
shadow = make_color_rgb(28, 21, 18);
bronze = make_color_rgb(159, 106, 57);
gold = make_color_rgb(231, 185, 111);
parchment = make_color_rgb(249, 222, 168);
moss = make_color_rgb(94, 109, 52);
// 야생 지도(scr_wild_minimap)의 나무 틀 · 금색 테두리 · 리본과 같은 색입니다.
ink = make_color_rgb(20, 15, 12);
wood_dark = make_color_rgb(38, 26, 19);
wood_mid = make_color_rgb(70, 48, 33);
wood_light = make_color_rgb(102, 72, 47);
gold_dark = make_color_rgb(132, 93, 47);
ribbon = make_color_rgb(132, 50, 40);
ribbon_dark = make_color_rgb(82, 28, 24);
cream = make_color_rgb(255, 238, 200);
muted = make_color_rgb(190, 157, 119);

// Stepped corners match the edges of the title button sprites.
draw_bevel = function(_left, _top, _right, _bottom, _step, _colour)
{
    draw_set_color(_colour);
    draw_rectangle(_left + _step, _top, _right - _step, _bottom, false);
    draw_rectangle(_left, _top + _step, _right, _bottom - _step, false);
};

draw_control = function(_bounds, _label, _selected)
{
    var left = _bounds[0];
    var top = _bounds[1];
    var right = _bounds[2];
    var bottom = _bounds[3];
    var hover = over_control(_bounds);

    // 마우스를 올리면 버튼이 1픽셀 떠오르고 그림자가 길어집니다.
    var lift = hover && !_selected ? 1 : 0;
    draw_bevel(left, top + 2, right, bottom + 2, 3, ink);
    draw_bevel(left, top - lift, right, bottom - lift, 3, hover || _selected ? gold : bronze);
    var fill = make_color_rgb(66, 46, 32);
    if (_selected) fill = moss;
    else if (hover) fill = make_color_rgb(99, 65, 39);
    draw_bevel(left + 2, top + 2 - lift, right - 2, bottom - 2 - lift, 2, fill);
    // 윗면 하이라이트와 아랫면 그늘로 나무판 입체감을 줍니다.
    draw_set_color(merge_colour(fill, parchment, 0.18));
    draw_rectangle(left + 4, top + 2 - lift, right - 4, top + 2 - lift, false);
    draw_set_color(merge_colour(fill, ink, 0.35));
    draw_rectangle(left + 4, bottom - 2 - lift, right - 4, bottom - 2 - lift, false);
    draw_set_color(_selected || hover ? cream : parchment);
    draw_set_halign(fa_center);
    draw_text((left + right) * 0.5, (top + bottom) * 0.5 + panel_text_offset_y - lift, _label);
};

/// 패널 전체 틀: 야생 지도와 같은 나무판 + 이중 금테 + 모서리 징.
draw_panel_frame = function()
{
    var w = panel_width - 1;
    var h = panel_height - 6;
    draw_bevel(2, 5, w, h + 5, 12, ink);
    draw_bevel(0, 0, w, h, 12, ink);
    draw_bevel(1, 1, w - 1, h - 1, 11, wood_dark);
    draw_bevel(2, 2, w - 2, h - 2, 10, wood_mid);
    draw_set_color(wood_light);
    draw_rectangle(12, 3, w - 12, 4, false);
    // 금테 두 줄
    draw_set_color(gold_dark);
    draw_rectangle(6, 6, w - 6, h - 6, true);
    draw_set_color(gold);
    draw_rectangle(7, 7, w - 7, h - 7, true);
    draw_set_color(ink);
    draw_rectangle(9, 9, w - 9, h - 9, true);
    // 안쪽 나무판과 은은한 나뭇결
    draw_set_color(wood);
    draw_rectangle(10, 10, w - 10, h - 10, false);
    draw_set_alpha(0.22);
    draw_set_color(wood_mid);
    for (var grain_y = 22; grain_y < h - 12; grain_y += 19)
    {
        var grain_shift = (grain_y * 37) mod 60;
        draw_rectangle(14 + grain_shift, grain_y, w - 74 + grain_shift div 2, grain_y, false);
    }
    draw_set_alpha(1);
    // 모서리 징
    var stud_x = [7, w - 7, 7, w - 7];
    var stud_y = [7, 7, h - 7, h - 7];
    for (var s = 0; s < 4; s++)
    {
        draw_set_color(ink);
        draw_rectangle(stud_x[s] - 4, stud_y[s] - 4, stud_x[s] + 4, stud_y[s] + 4, false);
        draw_set_color(gold);
        draw_rectangle(stud_x[s] - 3, stud_y[s] - 3, stud_x[s] + 3, stud_y[s] + 3, false);
        draw_set_color(gold_dark);
        draw_rectangle(stud_x[s] - 1, stud_y[s] - 1, stud_x[s] + 1, stud_y[s] + 1, false);
    }
    // 제목 아래 구분선
    draw_set_color(gold_dark);
    draw_rectangle(24, 47, w - 24, 47, false);
    draw_set_color(wood_dark);
    draw_rectangle(24, 48, w - 24, 48, false);
};

/// 빨간 리본 제목. 글자는 정수 배율(2배)로만 그립니다.
draw_panel_ribbon = function(_cx, _cy, _text)
{
    var text_w = string_width(_text) * 2;
    var text_h = string_height(_text) * 2;
    var half_w = round(text_w * 0.5 + 18);
    var half_h = min(17, round(text_h * 0.5));
    var tail = 13;
    draw_set_color(ribbon_dark);
    draw_rectangle(_cx - half_w - tail, _cy - half_h + 4, _cx - half_w + 2, _cy + half_h + 4, false);
    draw_rectangle(_cx + half_w - 2, _cy - half_h + 4, _cx + half_w + tail, _cy + half_h + 4, false);
    draw_set_color(wood);
    draw_triangle(_cx - half_w - tail - 1, _cy - half_h + 4, _cx - half_w - tail - 1, _cy + half_h + 4,
        _cx - half_w - tail + 7, _cy + 4, false);
    draw_triangle(_cx + half_w + tail + 1, _cy - half_h + 4, _cx + half_w + tail + 1, _cy + half_h + 4,
        _cx + half_w + tail - 7, _cy + 4, false);
    draw_set_color(ink);
    draw_rectangle(_cx - half_w - 1, _cy - half_h - 1, _cx + half_w + 1, _cy + half_h + 1, false);
    draw_set_color(ribbon);
    draw_rectangle(_cx - half_w, _cy - half_h, _cx + half_w, _cy + half_h, false);
    draw_set_color(gold);
    draw_rectangle(_cx - half_w + 2, _cy - half_h + 2, _cx + half_w - 2, _cy - half_h + 2, false);
    draw_rectangle(_cx - half_w + 2, _cy + half_h - 2, _cx + half_w - 2, _cy + half_h - 2, false);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    draw_set_color(ink);
    draw_text_transformed(_cx + 2, _cy + 2 + panel_text_offset_y, _text, 2, 2, 0);
    draw_set_color(cream);
    draw_text_transformed(_cx, _cy + panel_text_offset_y, _text, 2, 2, 0);
};

/// 금색 작은 제목과 그 오른쪽으로 이어지는 선 (설정 화면의 묶음 제목).
draw_section_title = function(_x, _y, _text, _right)
{
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    draw_set_color(gold);
    draw_rectangle(_x, _y - 2, _x + 3, _y + 1, false);
    draw_text(_x + 9, _y + panel_text_offset_y, _text);
    var line_left = _x + 17 + string_width(_text);
    draw_set_color(gold_dark);
    draw_rectangle(line_left, _y, _right, _y, false);
};

/// 일시정지 버튼 아이콘 (16x16 안에 픽셀로 그림).
draw_pause_icon = function(_index, _cx, _cy, _colour)
{
    draw_set_color(_colour);
    switch (_index)
    {
        case 0: // 재생
            draw_triangle(_cx - 4, _cy - 6, _cx - 4, _cy + 6, _cx + 6, _cy, false);
            break;
        case 1: // 수첩
            draw_rectangle(_cx - 6, _cy - 7, _cx + 5, _cy + 7, false);
            draw_set_color(wood);
            draw_rectangle(_cx - 3, _cy - 4, _cx + 3, _cy - 4, false);
            draw_rectangle(_cx - 3, _cy - 1, _cx + 3, _cy - 1, false);
            draw_rectangle(_cx - 3, _cy + 2, _cx + 1, _cy + 2, false);
            draw_set_color(ribbon);
            draw_rectangle(_cx + 2, _cy - 7, _cx + 3, _cy + 5, false);
            break;
        case 2: // 톱니바퀴
            draw_rectangle(_cx - 1, _cy - 7, _cx + 1, _cy + 7, false);
            draw_rectangle(_cx - 7, _cy - 1, _cx + 7, _cy + 1, false);
            draw_rectangle(_cx - 5, _cy - 5, _cx + 5, _cy + 5, false);
            draw_set_color(wood);
            draw_rectangle(_cx - 2, _cy - 2, _cx + 2, _cy + 2, false);
            break;
        default: // 문
            draw_rectangle(_cx - 5, _cy - 7, _cx + 4, _cy + 7, true);
            draw_rectangle(_cx - 4, _cy - 6, _cx + 3, _cy + 6, true);
            draw_rectangle(_cx + 1, _cy, _cx + 2, _cy + 1, false);
            break;
    }
};

/// 일시정지 메뉴 버튼: 아이콘 칸 + 제목 + 작은 설명, 마우스를 올리면 오른쪽으로 살짝 밀립니다.
draw_pause_button = function(_index, _amount)
{
    var bounds = pause_button_bounds(_index);
    var left = bounds[0];
    var top = bounds[1];
    var right = bounds[2];
    var bottom = bounds[3];
    var exit_button = _index == 3;
    var accent = exit_button ? make_color_rgb(214, 96, 74) : gold;
    var slide = round(4 * _amount);
    draw_bevel(left, top + 2, right, bottom + 2, 3, ink);
    draw_bevel(left, top, right, bottom, 3, merge_colour(bronze, accent, _amount));
    var fill = merge_colour(make_color_rgb(66, 46, 32),
        exit_button ? make_color_rgb(104, 46, 36) : make_color_rgb(99, 65, 39), _amount);
    draw_bevel(left + 2, top + 2, right - 2, bottom - 2, 2, fill);
    draw_set_color(merge_colour(fill, parchment, 0.18));
    draw_rectangle(left + 4, top + 2, right - 4, top + 2, false);
    // 왼쪽 아이콘 칸
    var box_left = left + 5;
    var box_right = box_left + 24;
    draw_bevel(box_left, top + 5, box_right, bottom - 5, 2, ink);
    draw_bevel(box_left + 1, top + 6, box_right - 1, bottom - 6, 2, wood_dark);
    draw_pause_icon(_index, (box_left + box_right) div 2, (top + bottom) div 2,
        merge_colour(muted, accent, _amount));
    // 글자
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    draw_set_color(merge_colour(parchment, cream, _amount));
    draw_text(box_right + 9 + slide, top + 11 + panel_text_offset_y, pause_button_labels[_index]);
    draw_set_color(merge_colour(muted, accent, _amount * 0.5));
    draw_text(box_right + 9 + slide, top + 24 + panel_text_offset_y, pause_button_hints[_index]);
    // 오른쪽 화살표
    if (_amount > 0.05)
    {
        draw_set_alpha(_amount);
        draw_set_color(accent);
        var arrow_x = right - 14 + slide;
        var mid_y = (top + bottom) div 2;
        draw_triangle(arrow_x - 3, mid_y - 5, arrow_x - 3, mid_y + 5, arrow_x + 3, mid_y, false);
        draw_set_alpha(1);
    }
};

/// 일시정지 왼쪽의 "오늘의 기록" 카드.
draw_pause_summary = function()
{
    var left = 24;
    var top = 58;
    var right = 172;
    var bottom = 218;
    draw_bevel(left, top + 2, right, bottom + 2, 3, ink);
    draw_bevel(left, top, right, bottom, 3, gold_dark);
    draw_bevel(left + 2, top + 2, right - 2, bottom - 2, 2, wood_dark);
    var clock = game_clock_read();
    var hour = clock.hours;
    var phase = hour < 5 ? "밤" : (hour < 9 ? "아침" : (hour < 17 ? "낮" : (hour < 20 ? "저녁" : "밤")));
    var cx = (left + right) div 2;
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    draw_set_color(muted);
    draw_text(cx, top + 14 + panel_text_offset_y, "오늘의 기록");
    draw_set_color(ink);
    draw_text_transformed(cx + 2, top + 40 + panel_text_offset_y, string(clock.day) + "일차", 2, 2, 0);
    draw_set_color(cream);
    draw_text_transformed(cx, top + 38 + panel_text_offset_y, string(clock.day) + "일차", 2, 2, 0);
    draw_set_color(gold_dark);
    draw_rectangle(left + 12, top + 58, right - 12, top + 58, false);

    var total_minutes = floor(play_time_ms / 60000);
    var play_text = total_minutes >= 60
        ? string(total_minutes div 60) + "시간 " + string(total_minutes mod 60) + "분"
        : string(total_minutes) + "분";
    var place = "모험 중";
    switch (room_get_name(room))
    {
        case "rm_main": place = "농장"; break;
        case "rm_survival": place = "야생"; break;
        case "rm_restaurant_test": place = "식당"; break;
        case "rm_restaurant_inside": place = "식당"; break;
        case "rm_kitchen": place = "주방"; break;
        case "rm_market": place = "상점"; break;
    }
    var labels = ["시각", "골드", "장소", "플레이"];
    var values = [phase + " " + clock.time_text, string(global.player_gold) + " G", place, play_text];
    for (var r = 0; r < array_length(labels); r++)
    {
        var row_y = top + 74 + r * 21;
        draw_set_halign(fa_left);
        draw_set_color(muted);
        draw_text(left + 11, row_y + panel_text_offset_y, labels[r]);
        draw_set_halign(fa_right);
        draw_set_color(r == 1 ? gold : parchment);
        var value_text = values[r];
        var value_scale = min(1, 82 / max(1, string_width(value_text)));
        if (value_scale < 1) draw_text_transformed(right - 11, row_y + panel_text_offset_y, value_text, value_scale, 1, 0);
        else draw_text(right - 11, row_y + panel_text_offset_y, value_text);
    }
};

/// 설정 슬라이더 한 줄.
draw_settings_slider = function(_index, _position, _percent)
{
    var row_y = slider_y[_index];
    var active = over_slider(_index) || dragged_slider == _index;
    var knob = round(lerp(slider_left, slider_right, _position));
    draw_set_color(active ? cream : parchment);
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    draw_text(40, row_y + panel_text_offset_y, slider_labels[_index]);
    // 홈과 눈금
    draw_bevel(slider_left - 3, row_y - 5, slider_right + 3, row_y + 5, 2, active ? gold_dark : bronze);
    draw_bevel(slider_left - 2, row_y - 4, slider_right + 2, row_y + 4, 2, ink);
    draw_set_color(wood_dark);
    for (var tick = 1; tick < 4; tick++)
    {
        var tick_x = round(lerp(slider_left, slider_right, tick / 4));
        draw_rectangle(tick_x, row_y - 2, tick_x, row_y + 2, false);
    }
    // 채워진 부분: 아래는 이끼색, 윗줄은 밝게
    if (knob > slider_left)
    {
        draw_set_color(moss);
        draw_rectangle(slider_left, row_y - 3, knob, row_y + 3, false);
        draw_set_color(merge_colour(moss, parchment, 0.35));
        draw_rectangle(slider_left, row_y - 3, knob, row_y - 2, false);
    }
    // 손잡이: 마우스를 올리거나 끌면 커지고 밝아집니다.
    var grow = active ? 1 : 0;
    draw_bevel(knob - 5 - grow, row_y - 8 - grow + 2, knob + 5 + grow, row_y + 8 + grow + 2, 2, ink);
    draw_bevel(knob - 5 - grow, row_y - 8 - grow, knob + 5 + grow, row_y + 8 + grow, 2, gold);
    draw_bevel(knob - 3, row_y - 6, knob + 3, row_y + 6, 1, active ? cream : bronze);
    // 오른쪽 수치 배지
    var badge_left = 356;
    var badge_right = 398;
    draw_bevel(badge_left, row_y - 8, badge_right, row_y + 8, 2, ink);
    draw_bevel(badge_left + 1, row_y - 7, badge_right - 1, row_y + 7, 2, wood_dark);
    draw_set_halign(fa_center);
    draw_set_color(active ? cream : gold);
    draw_text((badge_left + badge_right) div 2, row_y + panel_text_offset_y, string(_percent) + "%");
};
read_progress_file = function(_filename)
{
    if (!file_exists(_filename)) return undefined;

    var handle = -1;
    try
    {
        handle = file_text_open_read(_filename);
        if (handle == -1) return undefined;
        var contents = file_text_read_string(handle);
        file_text_close(handle);
        handle = -1;
        var data = json_parse(contents, undefined, true);
        if (!is_struct(data) || (data.version != 1 && data.version != 2) || !is_numeric(data.revision)
            || data.revision < 1 || data.revision != floor(data.revision)
            || !is_string(data.room_name) || !is_numeric(data.x) || !is_numeric(data.y)
            || !is_numeric(data.facing) || !is_numeric(data.selected_slot))
        {
            return undefined;
        }

        if (data.version == 2 && (!is_string(data.name)
            || string_length(data.name) < 1 || string_length(data.name) > save_name_limit
            || !is_numeric(data.saved_at) || !(data.saved_at > 0 && data.saved_at < 3000000)))
        {
            return undefined;
        }

        var saved_room = asset_get_index(data.room_name);
        if (!room_exists(saved_room) || saved_room == rm_title
            || !(data.x >= 0 && data.x < 1000000 && data.y >= 0 && data.y < 1000000))
        {
            return undefined;
        }
        return data;
    }
    catch (_error)
    {
        if (handle != -1) file_text_close(handle);
        return undefined;
    }
};

save_name_key = function(_name)
{
    return md5_string_utf8(string_lower(_name));
};

named_save_files = function(_key)
{
    var base = named_save_prefix + _key;
    return [base + "_a.json", base + "_b.json"];
};

latest_progress = function(_files, _version)
{
    var latest = undefined;
    for (var i = 0; i < array_length(_files); i++)
    {
        var data = read_progress_file(_files[i]);
        if (is_struct(data) && data.version == _version
            && (is_undefined(latest) || data.revision > latest.data.revision))
        {
            latest = { slot: i, data: data };
        }
    }
    return latest;
};

delete_progress = function(_entry)
{
    var version = _entry.data.version;
    var files = version == 1 ? legacy_save_files : named_save_files(save_name_key(_entry.name));
    var latest = latest_progress(files, version);
    // Remove the older copy first so it cannot reappear as the latest save.
    var first = is_undefined(latest) ? 0 : 1 - latest.slot;
    try
    {
        for (var i = 0; i < array_length(files); i++)
        {
            var filename = files[(first + i) mod array_length(files)];
            if (!file_exists(filename)) continue;
            file_delete(filename);
            if (file_exists(filename)) return false;
        }
    }
    catch (_error)
    {
        return false;
    }
    return true;
};

refresh_load_entries = function()
{
    load_entries = [];
    load_page = 0;
    var keys = {};
    var saw_file = false;
    var filename = file_find_first(named_save_prefix + "*.json", fa_none);
    while (filename != "")
    {
        saw_file = true;
        var data = read_progress_file(filename);
        if (is_struct(data) && data.version == 2)
        {
            var key = save_name_key(data.name);
            var files = named_save_files(key);
            if (filename == files[0] || filename == files[1])
            {
                var index = variable_struct_get(keys, key);
                if (is_undefined(index))
                {
                    variable_struct_set(keys, key, array_length(load_entries));
                    array_push(load_entries, { name: data.name, saved_at: data.saved_at, data: data });
                }
                else if (data.revision > load_entries[index].data.revision)
                {
                    load_entries[index] = { name: data.name, saved_at: data.saved_at, data: data };
                }
            }
        }
        filename = file_find_next();
    }
    file_find_close();

    var legacy = latest_progress(legacy_save_files, 1);
    if (is_struct(legacy))
    {
        array_push(load_entries, { name: "이전 저장", saved_at: 0, data: legacy.data });
    }
    array_sort(load_entries, function(_a, _b) { return sign(_b.saved_at - _a.saved_at); });
    saw_file = saw_file || file_exists(legacy_save_files[0]) || file_exists(legacy_save_files[1]);
    menu_error = saw_file ? "저장 파일을 읽을 수 없습니다." : "저장된 게임이 없습니다.";
};

begin_save_name_input = function()
{
    // The Windows runtime leaves fullscreen when an IME starts composing.
    restore_fullscreen_after_save_name = os_type == os_windows && window_get_fullscreen()
        && !window_get_borderless_fullscreen();
    if (restore_fullscreen_after_save_name) window_set_fullscreen(false);
    keyboard_string = "";
};

end_save_name_input = function()
{
    keyboard_string = "";
    if (!restore_fullscreen_after_save_name) return;

    restore_fullscreen_after_save_name = false;
    window_set_fullscreen(true);
};

clean_save_input = function(_input)
{
    var clean = "";
    for (var i = 1; i <= string_length(_input) && string_length(clean) < save_name_limit; i++)
    {
        var codepoint = string_ord_at(_input, i);
        if (codepoint == 9 || codepoint == 10 || codepoint == 13) clean += " ";
        else if (codepoint >= 32 && codepoint != 127) clean += string_char_at(_input, i);
    }
    return clean;
};

write_progress = function(_name, _files, _previous)
{
    var player = instance_find(obj_main_chr_girl, 0);
    if (player == noone) return false;

    var previous = _previous;
    var slot = is_undefined(previous) ? 0 : 1 - previous.slot;
    var revision = is_undefined(previous) ? 1 : previous.data.revision + 1;
    var entrance = undefined;
    if (is_struct(global.windmill_return))
    {
        var point = global.windmill_return;
        entrance = { room_name: room_get_name(point.room_id), x: point.x, y: point.y };
    }
    if (!variable_global_exists("terrain_changes")) global.terrain_changes = [];
    if (!variable_global_exists("planted_crops")) global.planted_crops = [];
    var data = {
        version: 2, revision: revision, name: _name, saved_at: date_current_datetime(), room_name: room_get_name(room),
        x: player.x, y: player.y, facing: player.facing,
        game_minutes: game_minutes,
        selected_slot: player.inventory_selected_slot, gold: global.player_gold, entrance: entrance,
        player_stats: player_stats_snapshot(),
        codex_discovered: global.codex_discovered,
        inventory: inventory_snapshot(),
        terrain_changes: global.terrain_changes,
        planted_crops: global.planted_crops,
        ground_items: item_drops_snapshot(),
        cooking_state: cooking_snapshot(),
        build_areas: building_snapshot(),
        wild: wild_world_snapshot()
    };

    // 야생 식당 안에서 저장하면 바깥 문 앞에서 이어 합니다 (scr_restaurant).
    var restaurant_outside = restaurant_save_position();
    if (is_struct(restaurant_outside))
    {
        data.room_name = restaurant_outside.room_name;
        data.x = restaurant_outside.x;
        data.y = restaurant_outside.y;
    }

    // Write to the other slot so a failed write leaves the last valid save intact.
    var filename = _files[slot];
    var handle = -1;
    try
    {
        var contents = json_stringify(data);
        handle = file_text_open_write(filename);
        if (handle == -1) return false;
        file_text_write_string(handle, contents);
        file_text_close(handle);
        handle = -1;
    }
    catch (_error)
    {
        if (handle != -1) file_text_close(handle);
        return false;
    }

    var written = read_progress_file(filename);
    return is_struct(written) && written.revision == revision && written.name == _name
        && variable_struct_get(written, "gold") == data.gold;
};

return_to_title = function()
{
    current_save_name = "";
    global.windmill_return = undefined;
    room_goto(rm_title);
};


// One real second advances one game minute. Days roll over at midnight.
game_clock_advance = function(_seconds)
{
    if (room == rm_title || menu_page != TitleMenuPage.Playing || gameplay_input_blocked || item_book_open) return;
    // 허기는 실제 플레이 시간 기준으로 줄어듭니다 (개발자 시계 배속과 무관).
    player_stats_tick(max(0, _seconds));
    _seconds *= global.developer.clock_rate;
    game_minutes += max(0, _seconds) * game_minutes_per_second;
    farming_advance(max(0, _seconds) * game_minutes_per_second);
    wild_farm_advance(max(0, _seconds) * game_minutes_per_second);   // 야생 경작지 작물 (scr_wild_farm)
    cooking_advance(max(0,_seconds));
};

game_clock_restore = function(_saved)
{
    game_minutes = is_numeric(_saved) && _saved >= 0 && _saved < 1440 * 999999 ? _saved : 6 * 60;
};

game_clock_read = function()
{
    var whole_minutes = floor(game_minutes);
    var minute_of_day = whole_minutes mod 1440;
    var hours = minute_of_day div 60;
    var minutes = minute_of_day mod 60;
    return {
        day: whole_minutes div 1440 + 1,
        hours: hours, minutes: minutes,
        time_text: (hours < 10 ? "0" : "") + string(hours) + ":"
            + (minutes < 10 ? "0" : "") + string(minutes)
    };
};

draw_game_hud = function()
{
    if (room != rm_main && room != rm_restaurant_test && room != rm_kitchen) return;
    if (!surface_exists(game_hud_surface)) game_hud_surface = surface_create(216, 84);
    if (!surface_exists(game_hud_surface)) return;
    var old_filter = gpu_get_texfilter();
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_font = draw_get_font();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    gpu_set_texfilter(false);
    draw_set_alpha(1);
    if (surface_set_target(game_hud_surface))
    {
        var kitchen_hud = room == rm_kitchen;
        var hud_bottom = kitchen_hud ? 48 : 80;
        draw_clear_alpha(c_black, 0);
        draw_set_color(make_color_rgb(31, 22, 18));
        draw_rectangle(2, 3, 215, hud_bottom + 3, false);
        draw_set_color(make_color_rgb(163, 112, 61));
        draw_rectangle(0, 0, 212, hud_bottom, false);
        draw_set_color(make_color_rgb(76, 47, 29));
        draw_rectangle(2, 2, 210, hud_bottom - 2, false);
        draw_set_color(make_color_rgb(98, 65, 39));
        draw_rectangle(5, 5, 207, hud_bottom - 5, false);
        if (!kitchen_hud)
        {
            draw_set_color(make_color_rgb(119, 81, 46));
            draw_line(7, 49, 205, 49);
            draw_line(10, 72, 47, 72);
            draw_line(154, 72, 202, 72);
        }
        draw_set_color(make_color_rgb(42, 56, 34));
        draw_rectangle(7, 7, 205, 44, false);
        draw_set_font(panel_font);
        draw_set_valign(fa_middle);
        draw_set_halign(fa_left);
        draw_set_color(make_color_rgb(248, 224, 177));
        var clock = game_clock_read();
        draw_text(14, 26, string(clock.day) + "일차");
        draw_set_halign(fa_right);
        ui_draw_text_smooth(199, 30, clock.time_text, 2, 2, 0);
        if (!kitchen_hud)
        {
            // 골드 변화 중에는 동전이 통통 튑니다.
            var coin_y = 62 - round(abs(sin(current_time / 90)) * 2 * ui_hud_gold_flash);
            draw_set_color(make_color_rgb(236, 188, 103));
            draw_circle(17, coin_y, 5, false);
            draw_set_color(make_color_rgb(255, 221, 131));
            draw_line(16, coin_y - 3, 16, coin_y + 2);
            draw_set_halign(fa_left);
            draw_set_color(make_color_rgb(238, 214, 174));
            draw_text(28, 63, "보유 골드");
            draw_set_halign(fa_right);
            // 골드가 바뀌면 숫자가 굴러가듯 따라가고, 잠깐 반짝입니다.
            if (abs(global.player_gold - ui_hud_gold_shown) >= 0.5)
            {
                if (ui_hud_gold_flash <= 0.05) ui_hud_gold_rise = global.player_gold > ui_hud_gold_shown;
                ui_hud_gold_flash = 1;
                ui_hud_gold_shown = ui_approach(ui_hud_gold_shown, global.player_gold, 9);
                if (abs(global.player_gold - ui_hud_gold_shown) < 0.5) ui_hud_gold_shown = global.player_gold;
            }
            else ui_hud_gold_flash = max(0, ui_hud_gold_flash - ui_dt() * 2.5);
            var flash_colour = ui_hud_gold_rise ? make_color_rgb(255, 250, 214) : make_color_rgb(255, 140, 110);
            draw_set_color(merge_colour(make_color_rgb(255, 220, 133), flash_colour, ui_hud_gold_flash));
            var gold_label = string(round(ui_hud_gold_shown)) + " G";
            var gold_scale = min(1, 111 / max(1, string_width(gold_label)));
            var gold_pop = 1 + 0.12 * ui_hud_gold_flash;
            ui_draw_text_smooth(199, 63, gold_label, gold_scale * gold_pop, gold_scale * gold_pop, 0);
        }
        surface_reset_target();
        var gui_width = display_get_gui_width();
        var gui_height = display_get_gui_height();
        var scale = min(gui_width / 960, gui_height / 540) * ui_percent / 100;
        scale = min(scale, gui_width / 240, gui_height / 108);
        var margin = max(6, round(12 * scale));
        var smooth_state = ui_smooth_begin(scale);
        draw_surface_ext(game_hud_surface, round(gui_width - margin - 216 * scale), margin,
            scale, scale, 0, c_white, 1);
        ui_smooth_end(smooth_state);
    }
    gpu_set_texfilter(old_filter);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_font(old_font);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
};

// ── UI 애니메이션 상태 (scr_ui_anim) ──
ui_panel_anim = 1;
ui_panel_from = 1;
ui_panel_last_page = menu_page;
ui_book_anim = 0;
ui_title_intro = 0;
ui_title_hover = array_create(TitleMenuButton.Count, 0);
ui_hud_gold_shown = global.player_gold;
ui_hud_gold_flash = 0;
ui_hud_gold_rise = true;
// 상태 바 애니메이션 (scr_ui_anim 아래쪽): 표시 비율, 줄어든 부분 잔상, 레벨업 반짝임
ui_stats_shown = undefined;
ui_stats_ghost = undefined;
ui_stats_hold = undefined;
ui_stats_level = 1;
ui_stats_level_flash = 0;
if (!variable_global_exists("ui_daylight_enabled")) global.ui_daylight_enabled = true;
if (!variable_global_exists("face_move_direction")) global.face_move_direction = true;
ui_book_grid_key = "";
ui_book_grid_time = 0;
ui_book_last_selected = -1;
ui_book_select_time = 0;
ui_pause_hover = array_create(4, 0);
pause_pointer_last_x = -1;
pause_pointer_last_y = -1;
