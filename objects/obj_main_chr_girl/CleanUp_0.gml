// 방을 나갈 때 나무 도마 위에 남은 재료는 가방으로 돌려놓습니다 (scr_inventory "나무 도마").
// 방을 다시 시작하거나 게임이 끝날 때는 이 인스턴스가 이미 정리 중이라 도마 정보를 새로 만들 수 없습니다.
try { if (variable_instance_exists(id, "board_ui")) cutting_board_close(id); } catch (_e) {}
try { if (variable_instance_exists(id, "cook_ui")) cooking_table_close(id); } catch (_e) {}

if (surface_exists(inventory_surface)) surface_free(inventory_surface);
if (inventory_font != -1) font_delete(inventory_font);
if (inventory_quantity_font != -1) font_delete(inventory_quantity_font);

if (follow_camera != -1)
{
    camera_set_update_script(follow_camera, previous_camera_update);
}

// Field rooms render at window resolution for crisp zoom; put the surface back.
camera_zoom_restore();
