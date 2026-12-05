/// rm_survival helper made by the room's creation code: builds the map behind a loading
/// screen, then handles harvesting input, selection, hp bars and particles.
particles = [];
swing_timer = 0;
monster_spawn_timer = 2;   // 그린 슬라임 자동 스폰 (scr_monsters)
hover = undefined;
hover_tile = undefined;
// Build the map a little every step behind the loading screen (Draw GUI End).
wild_job = wild_world_begin();

// Draw the tile cursor between the ground tiles and the objects: after the side layer
// (the topmost ground layer, made by wild_world_begin), or after "Tiles" without it.
var cursor_layer = layer_get_id("WildSide");
if (cursor_layer == -1) cursor_layer = layer_get_id("Tiles");
if (cursor_layer != -1) layer_script_end(cursor_layer, wild_draw_tile_cursor);
loading_fade = 1;          // overlay alpha; fades out once the map is ready
loading_started = current_time;
loading_wait = 2;          // draw the loading screen first, then start the heavy work
// [최적화] 카메라 주변 자원만 켜 두기 (wild_resources_update_active): 마지막으로 계산한 화면 위치.
active_view_x = -100000;
active_view_y = -100000;
active_view_w = 0;
active_view_h = 0;
