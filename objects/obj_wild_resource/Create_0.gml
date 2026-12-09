/// Parent of obj_tree_object and obj_stone_object. The generator passes resource_kind,
/// cell_col, cell_row, cell_key, hp and stump when it creates the instance.
if (!variable_instance_exists(id, "resource_kind"))
{
    resource_kind = "tree";
    if (object_index == obj_rock) resource_kind = "stone";
    else if (object_index == obj_copper_ore) resource_kind = "copper_ore";
    else if (object_index == obj_iron_ore) resource_kind = "iron_ore";
    else if (object_index == obj_apple_tree) resource_kind = "apple_tree";
    else if (object_index == obj_berry_bush) resource_kind = "berry_bush";
    else if (object_index == obj_Heartbeet_crop) resource_kind = "heartbeet";
}
var def = wild_resource_kind(resource_kind);
max_hp = def.hp;
if (!variable_instance_exists(id, "hp")) hp = max_hp;
if (!variable_instance_exists(id, "stump")) stump = false;
// 그림자베리 덤불을 처음 딴 인게임 시각 (-1: 따지 않음). 24시간 뒤 밤에 다시 자랍니다 (scr_wild_time).
if (!variable_instance_exists(id, "picked_at")) picked_at = -1;
if (!variable_instance_exists(id, "cell_col")) cell_col = floor(x / 16);
if (!variable_instance_exists(id, "cell_row")) cell_row = floor(y / 16);
if (!variable_instance_exists(id, "cell_key")) cell_key = string(cell_col) + "_" + string(cell_row);
removed = false;
stump_hits = 0;   // 밑동을 도끼로 때린 횟수 (scr_wild_resources wild_stump_hit)
shake_time = 0;
flash = 0;
hp_bar_timer = 0;
since_hit = 0;
particles = [];   // chips and leaves drawn on this resource's own layer   // seconds since the last hit (trees heal after 10 s)
image_speed = 0;
wild_resource_refresh_frame(id);
// [최적화] Step은 실제로 흐른 시간으로 계산합니다: 화면 밖에서 꺼져 있던 동안도 나무가 회복됩니다.
last_step_time = current_time;
// [최적화] 칸 기록에 올려서 충돌·조준이 전체 자원을 돌지 않게 합니다 (scr_wild_resources).
wild_resource_grid_add(id);
