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

if (!is_struct(pending_load)){item_drops_sync();exit;}

var data = pending_load;
pending_load = undefined;
game_clock_restore(variable_struct_get(data, "game_minutes"));
codex_restore_history(variable_struct_get(data, "codex_discovered"));
inventory_restore(variable_struct_get(data, "inventory"));
item_drops_restore(variable_struct_get(data,"ground_items"));
var saved_gold = variable_struct_get(data, "gold");
global.player_gold = is_numeric(saved_gold) && saved_gold >= 0 ? floor(saved_gold) : 100;
ui_hud_gold_shown = global.player_gold;
// 예전 저장에는 상태값이 없으므로 그때는 처음 값(가득 찬 상태)으로 시작합니다.
player_stats_restore(variable_struct_get(data, "player_stats"));
skill_tree_restore(variable_struct_get(data, "skill_tree"));   // 예전 저장은 레벨 - 1 만큼 포인트를 받습니다
tutorial_restore(variable_struct_get(data, "tutorial"));       // 예전 저장은 튜토리얼 없이 이어 합니다 (scr_tutorial)
var player = instance_find(obj_main_chr_girl, 0);
if (player == noone) exit;

player.x = clamp(data.x, 0, room_width - 1);
player.y = clamp(data.y, 0, room_height - 1);
// The wild map is still building: wild_world_place_player puts the hero here when it is done.
if (room == rm_survival) global.wild_place_at = { x: player.x, y: player.y };
player.facing = clamp(round(data.facing), 0, array_length(player.idle_frames) - 1);
player.image_index = player.idle_frame(player.facing);
player.inventory_selected_slot = clamp(round(data.selected_slot), 0, player.inventory_columns - 1);
terrain_keep_on_land(player);
player.depth = -round(player.y + (sprite_get_bbox_bottom(player.sprite_index)
    - sprite_get_yoffset(player.sprite_index)) * player.image_yscale);
