enum HeroFacing { Down, Up, Right, Left }

// Each direction has 13 frames: 6 idle, 6 walk, then 1 attack pose.
// Directions are stored front, back, left, right (indexed here by HeroFacing).
walk_start_frames = [6, 19, 45, 32];
idle_frames = [0, 13, 39, 26];
attack_frames = [12, 25, 51, 38];
walk_frame_count = 6;
// Attack pose: shown for a moment while the hero stands still.
attack_timer = 0;
attack_seconds = 0.22;
start_attack = function()
{
    attack_timer = attack_seconds;
    image_index = attack_frames[facing];
};
// Advance the six-frame walk cycle at 10 frames per second.
walk_frames_per_step = 10 / game_get_speed(gamespeed_fps);
walk_phase = 0;
idle_frame = function(_direction)
{
    var start = idle_frames[_direction];
    var available = max(1, min(walk_frame_count, sprite_get_number(sprite_index) - start));
    return start + (floor(walk_phase) mod available);
};
walk_frame = function(_direction)
{
    var start = walk_start_frames[_direction];
    var available = max(1, min(walk_frame_count, sprite_get_number(sprite_index) - start));
    return start + (floor(walk_phase) mod available);
};
// 이동 속도 (초당 픽셀). 기본값은 60입니다.
move_speed = 60 / game_get_speed(gamespeed_fps);
developer_initialize();
if(global.developer.speed_override>=0)move_speed=global.developer.speed_override/game_get_speed(gamespeed_fps);
facing = HeroFacing.Down;

seat = noone;   // 앉아 있는 나무 의자 (scr_building seat_step)
tool_use_timer = 0;
// 몬스터에게 맞았을 때 (scr_monsters): 무적 시간, 넉백 속도.
hurt_timer = 0;
hurt_flash = 0;   // 맞은 순간 흰색 번쩍임 (1 -> 0)
global.player_death = undefined;   // 방에 새로 들어오면 쓰러짐 상태는 없습니다.
knock_x = 0;
knock_y = 0;
tool_use_duration = 1;
tool_use_item_id = "";
tool_cooldown_timer = 0;
self.fishing = fishing_new_state();   // 사운드 에셋 fishing과 이름이 같아 self. 로 씁니다
image_speed = 0;
image_index = idle_frames[facing];

if (variable_global_exists("windmill_return") && is_struct(global.windmill_return))
{
    var entrance = global.windmill_return;
    if (room == entrance.room_id)
    {
        x = entrance.x;
        y = entrance.y;
        global.windmill_return = undefined;
    }
}

if(variable_global_exists("restaurant_return")&&is_struct(global.restaurant_return)&&room==global.restaurant_return.room_id)
{
 x=global.restaurant_return.x;y=global.restaurant_return.y;global.restaurant_return=undefined;
}

terrain_tilemap = -1;
var terrain_layer = layer_get_id("Tiles");
if (terrain_layer != -1) terrain_tilemap = layer_tilemap_get_id(terrain_layer);
terrain_apply_changes(terrain_tilemap);
terrain_keep_on_land(id);

depth = -round(y + (sprite_get_bbox_bottom(sprite_index)
    - sprite_get_yoffset(sprite_index)) * image_yscale);

// Keep the camera and the drawn sprite on the same subpixel position.
// 카메라 따라가기 (식당에서 나와 보관해 둔 야생 방으로 돌아올 때도 다시 씁니다, scr_restaurant).
camera_follow_update = function()
{
    var width = camera_get_view_width(follow_camera);
    var height = camera_get_view_height(follow_camera);
    var camera_x = clamp(x - width * 0.5, 0, max(0, room_width - width));
    var camera_y = clamp(y - height * 0.5, 0, max(0, room_height - height));
    // 식당 안: 방(벽 포함)을 화면 가운데에 둡니다 (scr_restaurant).
    if (room == rm_restaurant_inside)
    {
        var inside_camera = restaurant_inside_camera(x, y, width, height);
        camera_x = inside_camera.x;
        camera_y = inside_camera.y;
    }
    // 피격 화면 흔들림 (scr_camera_zoom)
    var shake = screen_shake_offset();
    camera_set_view_pos(follow_camera, camera_x + shake.x, camera_y + shake.y);
};
follow_camera = -1;
previous_camera_update = -1;
if (room_is_field() && view_enabled && view_camera[0] != -1)
{
    follow_camera = view_camera[0];
    previous_camera_update = camera_get_update_script(follow_camera);
    camera_set_update_script(follow_camera, camera_follow_update);
}
camera_zoom_apply();
// 선택 테두리를 맨 앞에서 그리는 오브젝트 (scr_outline)
if (room_is_field() && !instance_exists(obj_outline_overlay)) instance_create_depth(0, 0, -10000, obj_outline_overlay);

inventory_initialize();
// 이 방에 설치된 건축 구역과 설계도 미리보기를 만듭니다 (scr_building).
building_spawn_room();
inventory_open = false;
inventory_held_stack = undefined;
inventory_held_source = -1;
inventory_drag_mode = "";
inventory_drag_slots = [];
inventory_drag_baseline = undefined;
inventory_drag_snapshots = [];
inventory_last_click_slot = -1;
inventory_last_click_id = "";
inventory_last_click_time = -1000;
inventory_columns = 9;
inventory_rows = array_length(global.inventory_slots) div inventory_columns;
inventory_selected_slot = 0;
inventory_surface = -1;
inventory_slot_size = 48;
inventory_slot_step = 52;
inventory_padding = 12;
inventory_row_gap = 8;
inventory_grid_top = inventory_padding; // 제목 줄 없이 바로 칸이 시작합니다.

inventory_close = function()
{
    if (inventory_open) sfx_play(snd_inventory_close);
    if (is_struct(inventory_drag_baseline)) inventory_drag_restore_preview(id);
    inventory_cancel_hold(id);
    inventory_drag_mode = "";
    inventory_drag_slots = [];
    inventory_drag_baseline = undefined;
    inventory_drag_snapshots = [];
    inventory_last_click_slot = -1;
    inventory_last_click_time = -1000;
    inventory_open = false;
    inventory_selected_slot = inventory_selected_slot mod inventory_columns;
};

inventory_row_top = function(_row, _first_top)
{
    return _first_top + _row * inventory_slot_step + (_row > 0 ? inventory_row_gap : 0);
};

inventory_layout = function()
{
    inventory_rows = array_length(global.inventory_slots) div inventory_columns;
    var gui_width = display_get_gui_width();
    var gui_height = display_get_gui_height();
    var scale = min(gui_width / 960, gui_height / 540) * inventory_scale;
    var rows = inventory_open ? inventory_rows : 1;
    var first_top = inventory_open ? inventory_grid_top : inventory_padding;
    var width = 2 * inventory_padding + (inventory_columns - 1) * inventory_slot_step + inventory_slot_size;
    var height = inventory_row_top(rows - 1, first_top) + inventory_slot_size + inventory_padding;
    var surface_height = inventory_row_top(inventory_rows - 1, inventory_grid_top)
        + inventory_slot_size + inventory_padding;
    scale = min(scale, gui_width / width, gui_height / height);
    var kitchen_hotbar_offset = room == rm_kitchen && !inventory_open ? 12 * scale : 0;
    return {
        x: round((gui_width - width * scale) * 0.5),
        y: round(gui_height - height * scale - kitchen_hotbar_offset),
        scale: scale,
        width: width,
        height: height,
        surface_height: surface_height,
        rows: rows,
        first_top: first_top
    };
};

ini_open("settings.ini");
var old_ui_size = clamp(round(ini_read_real("display", "ui_size", 1)), 0, 2);
inventory_scale = clamp(ini_read_real("display", "ui_scale_percent", 80 + old_ui_size * 20), 80, 120) / 100;
ini_close();

inventory_font = ui_font_add(11);
var previous_font_aa = font_add_get_enable_aa();
font_add_enable_aa(false);
// font_get_info copies the whole font; cache the F prompt metrics once, not per draw.
var interaction_font_info = font_get_info(inventory_font);
var interaction_glyph = interaction_font_info.glyphs[$ "F"];
interaction_key_size = 55;
interaction_key_scale = max(1, floor((interaction_key_size - 12) / interaction_glyph.h));
interaction_key_x = floor((interaction_key_size - interaction_glyph.w * interaction_key_scale) * 0.5)
    - interaction_glyph.offset * interaction_key_scale;
interaction_key_y = floor((interaction_key_size - interaction_glyph.h * interaction_key_scale) * 0.5)
    - interaction_glyph.yoffset * interaction_key_scale;
interaction_font_info = undefined;
interaction_glyph = undefined;
inventory_quantity_font = ui_font_add(7, false);
font_add_enable_aa(previous_font_aa);

inventory_colors = {
    shadow: make_color_rgb(29, 22, 18),
    wood: make_color_rgb(65, 44, 33),
    wood_highlight: make_color_rgb(95, 63, 43),
    bronze: make_color_rgb(153, 105, 58),
    gold: make_color_rgb(236, 188, 103),
    parchment: make_color_rgb(255, 232, 179),
    muted: make_color_rgb(190, 157, 119),
    well: make_color_rgb(44, 32, 26),
    selected_well: make_color_rgb(91, 98, 52)
};

if (!instance_exists(obj_title_menu)) instance_create_depth(0, 0, 0, obj_title_menu);
// Decorative grass/dirt/pebble details over the tiles (terrain_decor_draw in scr_terrain).
// rm_survival draws it from wild_draw_tile_cursor instead.
if (room == rm_main && layer_get_id("Tiles") != -1) layer_script_end(layer_get_id("Tiles"), terrain_decor_draw);

// ── UI 애니메이션 상태 (scr_ui_anim) ──
ui_inv_anim = 1;          // 인벤토리 열기 진행도 (0 -> 1)
ui_hotbar_anim = 1;       // 인벤토리를 닫고 핫바로 돌아올 때 진행도
ui_inv_was_open = false;
ui_select_last = inventory_selected_slot;
ui_select_time = 1;       // 선택 슬롯이 바뀐 뒤 지난 시간(초)
ui_label_text = "";
ui_label_time = 1;
