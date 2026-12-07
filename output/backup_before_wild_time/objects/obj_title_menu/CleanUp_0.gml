if (surface_exists(panel_surface)) surface_free(panel_surface);
if (panel_font != -1) font_delete(panel_font);
if (variable_instance_exists(id, "hud_stat_font") && hud_stat_font != -1) font_delete(hud_stat_font);

if (surface_exists(game_hud_surface)) surface_free(game_hud_surface);

if (variable_global_exists("developer") && surface_exists(global.developer.surface)) surface_free(global.developer.surface);

minimap_cleanup();

if(variable_instance_exists(id,"bgm_voice")&&bgm_voice!=-1)audio_stop_sound(bgm_voice);
