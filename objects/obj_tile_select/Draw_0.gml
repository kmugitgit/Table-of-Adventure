selection_active = false;
selection_in_range = false;
var player = instance_find(obj_main_chr_girl, 0);

// 야생과 같은 타일 커서: 손이 닿는 범위 안에 고정된 한 칸에 spr_tile_select를 그립니다.
// 커서를 먼저 그리고 작물을 그 위에 그려서, 야생처럼 작물·건물·주인공이 커서를 덮습니다.
// 설계도를 들고 있으면 건축 구역 미리보기(obj_blueprint_area)가 커서를 대신합니다.
if (room == rm_main && view_camera[view_current] != -1 && player != noone && !pointer_over_hotbar(player)
    && is_undefined(building_held_blueprint(player)) && !building_hides_tile_cursor())
{
    var aim = cursor_target(player);
    if (!is_undefined(aim))
    {
        selection_active = true;
        selection_in_range = true;
        x = aim.x;
        y = aim.y;
        var previous_filter = gpu_get_texfilter();
        gpu_set_texfilter(false);
        var slot = global.inventory_slots[player.inventory_selected_slot];
        var item = is_struct(slot) ? inventory_get_item(slot.id) : undefined;
        var cells = [];
        if (!is_undefined(item) && (item.kind == "tool" || item.kind == "seed"))
        {
            // 농기구는 작업 범위(Shift + 휠) 칸을 모두 같은 커서로 보여 줍니다.
            var target = pointer_target(player);
            if (!is_undefined(target))
            {
                if (item.kind == "tool" && item.tool_kind == "rod") { if (target.within_reach) cells = [target]; }
                else cells = terrain_tool_targets(player, target, false);
            }
        }
        if (array_length(cells) == 0) cells = [aim];
        for (var i = 0; i < array_length(cells); i++)
        {
            var cell = cells[i];
            if (!cell.within_reach) continue;
            draw_sprite_stretched(spr_tile_select, 0, cell.x, cell.y, cell.width, cell.height);
        }
        gpu_set_texfilter(previous_filter);
    }
}
terrain_draw_crops();
