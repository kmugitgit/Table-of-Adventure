/// Ctrl + mouse wheel camera zoom.
/// Zoom levels keep whole-pixel scaling: each level shows the world at a whole number of
/// window pixels per world pixel. Tiles, objects, the character and items are all drawn at 1x,
/// so the dots never break.

function camera_zoom_state()
{
    if (!variable_global_exists("camera_zoom") || !is_struct(global.camera_zoom))
        global.camera_zoom = { steps: 0, base_w: 0, base_h: 0, surface_w: 0, surface_h: 0, window_w: 0, window_h: 0 };
    return global.camera_zoom;
}

/// Window pixels per world pixel at the default zoom. The room view fits the window at
/// 1080 / 216 = 5; the default is one step closer to the widest view, i.e. 4 at 1080p.
function camera_zoom_base_factor(_state)
{
    return max(1, round(window_get_height() / max(1, _state.base_h)) - 1);
}

/// Applies the saved zoom to the current room's camera. Called from the hero's Create and
/// after Ctrl + wheel. In the field rooms the game renders at the window's own resolution so
/// every zoom level is an exact integer scale; other rooms keep their original setup.
function camera_zoom_apply()
{
    var state = camera_zoom_state();
    if (!view_enabled || view_camera[0] == -1) return;
    if (room != rm_main && room != rm_survival) { camera_zoom_restore(); return; }
    var camera = view_camera[0];
    if (state.base_w <= 0)
    {
        state.base_w = camera_get_view_width(camera);
        state.base_h = camera_get_view_height(camera);
        state.surface_w = surface_get_width(application_surface);
        state.surface_h = surface_get_height(application_surface);
        // Keep the GUI layer at its original size while the game surface follows the window.
        display_set_gui_size(state.surface_w, state.surface_h);
    }
    var window_w = max(1, window_get_width());
    var window_h = max(1, window_get_height());
    state.window_w = window_w;
    state.window_h = window_h;
    var factor = max(1, camera_zoom_base_factor(state) + state.steps);
    if (surface_get_width(application_surface) != window_w || surface_get_height(application_surface) != window_h)
        surface_resize(application_surface, window_w, window_h);
    view_set_wport(0, window_w);
    view_set_hport(0, window_h);
    camera_set_view_size(camera, min(room_width, window_w / factor), min(room_height, window_h / factor));
}

/// Puts the game surface back to its original size (rooms without the field camera).
function camera_zoom_restore()
{
    var state = camera_zoom_state();
    if (state.surface_w <= 0) return;
    if (surface_get_width(application_surface) != state.surface_w || surface_get_height(application_surface) != state.surface_h)
        surface_resize(application_surface, state.surface_w, state.surface_h);
}

/// Re-applies the zoom when the window size changes (fullscreen toggle, resize).
function camera_zoom_watch()
{
    if (room != rm_main && room != rm_survival) return;
    var state = camera_zoom_state();
    if (state.base_w <= 0) return;
    // GameMaker can reset the game surface or the view port when a room starts (after the
    // hero's Create), which squashes the picture until something re-applies the zoom.
    // Check every step and re-apply whenever anything no longer matches the window.
    var window_w = window_get_width();
    var window_h = window_get_height();
    if (window_w <= 0 || window_h <= 0) return;
    if (window_w != state.window_w || window_h != state.window_h
        || surface_get_width(application_surface) != window_w || surface_get_height(application_surface) != window_h
        || view_get_wport(0) != window_w || view_get_hport(0) != window_h)
        camera_zoom_apply();
}

/// _direction: +1 zooms in, -1 zooms out.
function camera_zoom_step(_direction)
{
    if (room != rm_main && room != rm_survival) return;
    var state = camera_zoom_state();
    if (state.base_w <= 0) camera_zoom_apply();
    var base = camera_zoom_base_factor(state);
    // Two levels in and two levels out from the default, never below 1 window pixel per world pixel.
    var lowest = max(1, base - 2) - base;
    state.steps = clamp(state.steps + sign(_direction), lowest, 2);
    camera_zoom_apply();
}
