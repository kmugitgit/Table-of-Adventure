// 야생 식당에서 나와 보관해 둔 야생 방으로 돌아온 경우 (scr_restaurant). true면 방을 새로 다시 엽니다.
if (restaurant_survival_room_start()) exit;
menu_page = room == rm_title ? TitleMenuPage.Title : TitleMenuPage.Playing;
ui_title_intro = 0;
ui_panel_last_page = menu_page;
ui_book_anim = 0;
global.minimap.expanded=false;
minimap_invalidate();
global.developer.open = false;
global.developer.edit = "";
gameplay_input_blocked = false;
dragged_slider = -1;
hovered_button = -1;
menu_error = "";

if (room == rm_title) global.windmill_return = undefined;
if (!is_struct(pending_load)){item_drops_sync();exit;}

var data = pending_load;
pending_load = undefined;
game_clock_restore(variable_struct_get(data, "game_minutes"));
codex_restore_history(variable_struct_get(data, "codex_discovered"));
// Modern saves can intentionally have starter tools on the ground.
inventory_restore(variable_struct_get(data, "inventory"),!is_array(variable_struct_get(data,"ground_items")));
cooking_restore(variable_struct_get(data,"cooking_state"));
terrain_restore_changes(variable_struct_get(data, "terrain_changes"));
terrain_restore_crops(variable_struct_get(data, "planted_crops"));
item_drops_restore(variable_struct_get(data,"ground_items"));
with (obj_market)
{
    market_catalog = market_stock_catalog();
    market_select(0);
}
var saved_gold = variable_struct_get(data, "gold");
global.player_gold = is_numeric(saved_gold) && saved_gold >= 0 ? floor(saved_gold) : 100;
ui_hud_gold_shown = global.player_gold;
// 예전 저장에는 상태값이 없으므로 그때는 처음 값(가득 찬 상태)으로 시작합니다.
player_stats_restore(variable_struct_get(data, "player_stats"));
var player = instance_find(obj_main_chr_girl, 0);
if (player == noone) exit;

player.x = clamp(data.x, 0, room_width - 1);
player.y = clamp(data.y, 0, room_height - 1);
// The wild map is still building: wild_world_place_player puts the hero here when it is done.
if (room == rm_survival) global.wild_place_at = { x: player.x, y: player.y };
player.facing = clamp(round(data.facing), 0, array_length(player.idle_frames) - 1);
player.image_index = player.idle_frame(player.facing);
player.inventory_selected_slot = clamp(round(data.selected_slot), 0, player.inventory_columns - 1);
terrain_apply_changes(player.terrain_tilemap);
terrain_keep_on_land(player);
player.depth = -round(player.y + (sprite_get_bbox_bottom(player.sprite_index)
    - sprite_get_yoffset(player.sprite_index)) * player.image_yscale);

global.windmill_return = undefined;
var entrance = variable_struct_get(data, "entrance");
if (!is_struct(entrance)) exit;

var outside_name = variable_struct_get(entrance, "room_name");
var outside_x = variable_struct_get(entrance, "x");
var outside_y = variable_struct_get(entrance, "y");
if (!is_string(outside_name) || !is_numeric(outside_x) || !is_numeric(outside_y)) exit;

var outside_room = asset_get_index(outside_name);
if (room_exists(outside_room) && outside_room != rm_title && outside_room != rm_market
    && outside_x >= 0 && outside_x < 1000000 && outside_y >= 0 && outside_y < 1000000)
{
    global.windmill_return = { room_id: outside_room, x: outside_x, y: outside_y };
}
