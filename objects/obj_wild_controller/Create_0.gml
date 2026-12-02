/// rm_survival helper made by the room's creation code: builds the map behind a loading
/// screen, then handles harvesting input, selection, hp bars and particles.
particles = [];
swing_timer = 0;
hover = undefined;
hover_tile = undefined;
// Draw the tile cursor between the ground tiles and the objects.
var tiles_layer = layer_get_id("Tiles");
if (tiles_layer != -1) layer_script_end(tiles_layer, wild_draw_tile_cursor);

// Build the map a little every step behind the loading screen (Draw GUI End).
wild_job = wild_world_begin();
loading_fade = 1;          // overlay alpha; fades out once the map is ready
loading_started = current_time;
loading_wait = 2;          // draw the loading screen first, then start the heavy work
