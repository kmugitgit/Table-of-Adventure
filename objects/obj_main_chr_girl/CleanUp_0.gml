if (surface_exists(inventory_surface)) surface_free(inventory_surface);
if (inventory_font != -1) font_delete(inventory_font);
if (inventory_quantity_font != -1) font_delete(inventory_quantity_font);

if (follow_camera != -1)
{
    camera_set_update_script(follow_camera, previous_camera_update);
}

// Field rooms render at window resolution for crisp zoom; put the surface back.
camera_zoom_restore();
