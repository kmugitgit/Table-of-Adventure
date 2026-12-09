if (surface_exists(panel_surface)) surface_free(panel_surface);
if (variable_instance_exists(id, "skill_tree_surface") && surface_exists(skill_tree_surface)) surface_free(skill_tree_surface);
if (panel_font != -1) font_delete(panel_font);
if (variable_instance_exists(id, "hud_stat_font") && hud_stat_font != -1) font_delete(hud_stat_font);

if (variable_global_exists("developer") && surface_exists(global.developer.surface)) surface_free(global.developer.surface);

minimap_cleanup();

if(variable_instance_exists(id,"bgm_voice")&&bgm_voice!=-1)audio_stop_sound(bgm_voice);
// 야생 시계·빛 지도 (scr_wild_time)
if (variable_instance_exists(id, "wild_clock_surface") && surface_exists(wild_clock_surface)) surface_free(wild_clock_surface);
if (variable_instance_exists(id, "wild_light_surface") && surface_exists(wild_light_surface)) surface_free(wild_light_surface);
