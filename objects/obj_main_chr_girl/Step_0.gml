// Keep the field camera matched to the window (also fixes the first frames of a room).
camera_zoom_watch();
// 체력 0: 3초 쓰러짐 후 부활 (scr_monsters). 그동안 다른 조작은 막습니다.
if (player_death_step(id)) exit;
if (!(instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked)) hero_hurt_step(id);
if (room == rm_market || (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked)
    || (room == rm_survival && wild_world_loading()))
{
    walk_phase = 0;
    image_index = idle_frame(facing);
    exit;
}

if (tool_cooldown_timer > 0) tool_cooldown_timer--;

if (room != rm_kitchen && room != rm_restaurant_test && fishing_handle_input(id))
{
    walk_phase = (walk_phase + walk_frames_per_step) mod walk_frame_count;
    image_index = idle_frame(facing);
    exit;
}

// 야생 낚시(나무 낚싯대): 던지기·챔질·겨루기 중에는 제자리에 서 있습니다 (scr_wild_fishing).
if (wfish_blocks_hero(id))
{
    wfish_hero_pose(id);
    exit;
}

inventory_rows = array_length(global.inventory_slots) div inventory_columns;

if (keyboard_check_pressed(vk_tab))
{
    if (inventory_open) inventory_close();
    else
    {
        inventory_open = true;
        sfx_play(snd_inventory_open);
    }
    controls_complete("inventory");
}

// 식당 손님에게 주문한 음식을 들고 E: 건네기 (scr_restaurant_service). 건네면 이 E는 아래 작업대·상자·의자로 가지 않습니다.
restaurant_service_hero_step(id);
// 설치된 나무 작업대 근처에서 E: 작업대 제작 창 열기/닫기.
workbench_step(id);
// 설치된 나무 상자를 고르고 E: 27칸 상자 창 열기/닫기 (scr_inventory "나무 상자").
chest_step(id);
// 설치된 나무 도마를 고르고 E: 도마 창 열기/닫기, 우클릭 드래그로 자르기 (scr_inventory "나무 도마").
cutting_board_step(id);
// 설치된 조리대를 고르고 E: 조리대 창 열기/닫기 (scr_inventory "조리대").
cooking_table_step(id);
// 도마·조리대 창에서 R: 레시피북 열기/닫기 (scr_inventory "레시피북").
recipe_book_step(id);
// 설치한 나무 의자를 고르고 E: 앉기, 이동키 또는 E: 일어나기 (scr_building "나무 의자").
seat_step(id);

var wheel_direction = mouse_wheel_down() - mouse_wheel_up();
// 레시피북 위에서 휠을 굴리면 레시피북만 스크롤됩니다 (핫바가 바뀌지 않게).
if (recipe_book_wheel(id)) wheel_direction = 0;
// Ctrl + wheel zooms the camera instead of changing the hotbar slot.
if (wheel_direction != 0 && keyboard_check(vk_control))
{
    if (self.fishing.state == "idle") camera_zoom_step(-wheel_direction);
    wheel_direction = 0;
}
if (wheel_direction != 0)
{
    var wheel_slot = global.inventory_slots[inventory_selected_slot];
    var wheel_item = is_struct(wheel_slot) ? inventory_get_item(wheel_slot.id) : undefined;
    if (keyboard_check(vk_shift) && !is_undefined(wheel_item) && wheel_item.kind == "tool")
        inventory_adjust_tool_area(wheel_slot, -wheel_direction);
    else
    {
        var slot_count = inventory_columns * (inventory_open ? inventory_rows : 1);
        inventory_selected_slot = (inventory_selected_slot + wheel_direction + slot_count) mod slot_count;
    }
}
for (var slot_index = 0; slot_index < inventory_columns; slot_index++)
{
    if (keyboard_check_pressed(ord("1") + slot_index))
    {
        inventory_selected_slot = slot_index;
        break;
    }
}

if (inventory_open || room == rm_kitchen || room == rm_restaurant_test)
{
    var direction_x = keyboard_check_pressed(vk_right) - keyboard_check_pressed(vk_left);
    var direction_y = keyboard_check_pressed(vk_down) - keyboard_check_pressed(vk_up);
    var selected_row = inventory_selected_slot div inventory_columns;
    var selected_column = inventory_selected_slot mod inventory_columns;
    var last_visible_row=inventory_open?inventory_rows-1:0;
    selected_row = clamp(selected_row + direction_y, 0, last_visible_row);
    selected_column = clamp(selected_column + direction_x, 0, inventory_columns - 1);
    inventory_selected_slot = selected_row * inventory_columns + selected_column;

    var layout = inventory_layout();
    var mouse_in_grid_x = (device_mouse_x_to_gui(0) - layout.x) / layout.scale - inventory_padding;
    var mouse_in_panel_y = (device_mouse_y_to_gui(0) - layout.y) / layout.scale;
    var column = floor(mouse_in_grid_x / inventory_slot_step);
    var pointer_slot = -1;
    if (column >= 0 && column < inventory_columns
        && mouse_in_grid_x - column * inventory_slot_step < inventory_slot_size)
    {
        for (var row = 0; row < layout.rows; row++)
        {
            var top = inventory_row_top(row, layout.first_top);
            if (mouse_in_panel_y >= top && mouse_in_panel_y < top + inventory_slot_size)
            {
                pointer_slot = row * inventory_columns + column;
                break;
            }
        }
    }

    var left_pressed = mouse_check_button_pressed(mb_left);
    var right_pressed = mouse_check_button_pressed(mb_right);
    var left_released = mouse_check_button_released(mb_left);
    var right_released = mouse_check_button_released(mb_right);
    var has_held_item = is_struct(inventory_held_stack);
    var double_click = left_pressed && pointer_slot == inventory_last_click_slot
        && current_time - inventory_last_click_time <= 400
        && has_held_item && inventory_held_stack.id == inventory_last_click_id;
    // 기본 조합 패널(scr_inventory 아래쪽): 칸을 왼쪽 클릭하면 제작합니다.
    var pointer_over_crafting = crafting_handle_input(id, left_pressed);
    // 나무 상자 창(열려 있을 때만): 상자 칸을 클릭해 아이템을 넣고 뺍니다.
    var pointer_over_chest = chest_handle_input(id, left_pressed, right_pressed);
    // 끌기: 가방 칸이 아니면 상자 칸도 받습니다 (scr_inventory INVENTORY_CHEST_BASE).
    var drag_pointer = pointer_slot >= 0 ? pointer_slot : chest_drag_pointer(id);
    // 나무 도마 창(열려 있을 때만): 재료 올리기/꺼내기, 우클릭 드래그로 자르기.
    var pointer_over_board = cutting_board_handle_input(id, left_pressed, right_pressed, right_released);
    // 조리대 창(열려 있을 때만): 그릇·접시와 재료 올리기/꺼내기, 조리 버튼.
    var pointer_over_cooking = cooking_table_handle_input(id, left_pressed, right_pressed);
    // 레시피북(R): 만들 수 있는 레시피를 클릭하면 재료가 자동으로 올라갑니다.
    var pointer_over_recipe_book = recipe_book_handle_input(id, left_pressed);
    // 식당 메뉴판 창(식당 안에서 M): 음식을 칸에 넣어 메뉴 등록(음식은 줄지 않음), 영업 버튼 (scr_restaurant_service).
    var pointer_over_menu = restaurant_menu_handle_input(id, left_pressed, right_pressed);

    if (pointer_slot >= 0 && (left_pressed || right_pressed))
    {
        inventory_selected_slot = pointer_slot;
        var click_handled = false;
        if (double_click)
        {
            inventory_collect_matching(id, inventory_last_click_id);
            inventory_last_click_time = -1000;
            inventory_last_click_slot = -1;
            click_handled = true;
        }
        if (!click_handled && keyboard_check(vk_shift) && !has_held_item)
        {
            // 상자가 열려 있으면 Shift+클릭한 가방 칸을 상자로 옮깁니다.
            if (chest_open(id)) chest_store_from_bag(id, pointer_slot);
            // 도마가 열려 있으면 Shift+클릭한 가방 칸에서 하나를 도마에 올립니다.
            else if (cutting_board_open(id)) cutting_board_store_from_bag(id, pointer_slot);
            // 조리대가 열려 있으면 Shift+클릭한 가방 칸에서 하나를 조리대에 올립니다.
            else if (cooking_table_open(id)) cooking_table_store_from_bag(id, pointer_slot);
            // 메뉴판이 열려 있으면 Shift+클릭한 음식을 메뉴판에 등록합니다 (음식은 줄지 않음).
            else if (restaurant_menu_is_open()) restaurant_menu_store_from_bag(id, pointer_slot);
            else inventory_quick_move(pointer_slot);
            inventory_last_click_time = -1000;
            click_handled = true;
        }
        if (!click_handled && left_pressed)
        {
            if (has_held_item)
            {
                inventory_drag_mode = "left";
                inventory_drag_slots = [pointer_slot];
                inventory_drag_baseline = inventory_copy_stack(inventory_held_stack,inventory_held_stack.quantity);
                inventory_drag_snapshots = [inventory_drag_snapshot(pointer_slot)];
                inventory_last_click_time = -1000;
            }
            else
            {
                var clicked_stack = global.inventory_slots[pointer_slot];
                if (is_struct(clicked_stack))
                {
                    inventory_last_click_slot = pointer_slot;
                    inventory_last_click_id = clicked_stack.id;
                    inventory_last_click_time = current_time;
                    inventory_pickup(id, pointer_slot, false);
                }
                else inventory_last_click_time = -1000;
            }
        }
        else if (!click_handled && right_pressed)
        {
            inventory_last_click_time = -1000;
            inventory_last_click_slot = -1;
            if (has_held_item)
            {
                inventory_drag_mode = "right";
                inventory_drag_slots = [pointer_slot];
                inventory_hold_right(id, pointer_slot);
            }
            else if (inventory_pickup(id, pointer_slot, true))
            {
                inventory_drag_mode = "right";
                // The clicked stack was picked up; don't place back into that cell.
                inventory_drag_slots = [pointer_slot];
            }
        }
    }

    if (inventory_drag_mode != "" && drag_pointer >= 0)
        inventory_drag_add_slot(id, drag_pointer);

    // Discard only outside the whole inventory panel, never in padding or slot gaps.
    var outside_inventory=!point_in_rectangle(device_mouse_x_to_gui(0),device_mouse_y_to_gui(0),
        layout.x,layout.y,layout.x+layout.width*layout.scale,layout.y+layout.height*layout.scale);
    if(room_is_field()&&outside_inventory&&!pointer_over_crafting&&!pointer_over_chest&&!pointer_over_board&&!pointer_over_cooking&&!pointer_over_recipe_book&&!pointer_over_menu&&is_struct(inventory_held_stack)){
        // Press outside to discard a carried stack; releasing an actual drag works too.
        // Clearing drag_mode after a right-button press prevents a second drop on release.
        if(right_pressed||(right_released&&inventory_drag_mode=="right"))inventory_drop_held(id,1);
        else if(left_pressed||left_released)inventory_drop_held(id);
    }

    if (left_released && inventory_drag_mode == "left")
    {
        if (drag_pointer >= 0) inventory_drag_add_slot(id, drag_pointer);
        if (array_length(inventory_drag_slots) > 1)
        {
            var dragged_item = inventory_get_item(inventory_drag_baseline.id);
            if (!inventory_item_stackable(dragged_item))
                inventory_distribute_held(id, inventory_drag_slots);
        }
        else if (array_length(inventory_drag_slots) == 1)
            inventory_hold_left(id, inventory_drag_slots[0]);
        inventory_drag_mode = "";
        inventory_drag_slots = [];
        inventory_drag_baseline = undefined;
        inventory_drag_snapshots = [];
    }
    if (right_released && inventory_drag_mode == "right")
    {
        inventory_drag_mode = "";
        inventory_drag_slots = [];
    }

    walk_phase = 0;
    image_index = idle_frame(facing);
    exit;
}

// Kitchen and restaurant rooms keep the shared inventory controls and block world actions.
if (room == rm_kitchen || room == rm_restaurant_test)
{
    walk_phase = 0;
    image_index = idle_frame(facing);
    exit;
}

// 음식 먹기: 그림자베리·꿀사과 등을 들고 우클릭 (채우는 양은 scr_ui_anim 의 player_stats_food).
if (mouse_check_button_pressed(mb_right) && tool_cooldown_timer <= 0
    && !is_undefined(player_stats_food(is_struct(global.inventory_slots[inventory_selected_slot])
        ? global.inventory_slots[inventory_selected_slot].id : ""))
    && !(variable_global_exists("minimap") && global.minimap.expanded)
    && !(variable_global_exists("developer") && global.developer.open))
{
    var eat_layout = inventory_layout();
    var over_hotbar_eat = point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
        eat_layout.x, eat_layout.y, eat_layout.x + eat_layout.width * eat_layout.scale,
        eat_layout.y + eat_layout.height * eat_layout.scale);
    if (!over_hotbar_eat && player_stats_try_eat(id))
    {
        start_attack();   // 먹는 동안 잠깐 동작 포즈
        tool_cooldown_timer = max(1, round(game_get_speed(gamespeed_fps) * 0.4));
        cooldown_food_pending = true;   // Draw GUI: 이 대기시간은 음식 칸들에 그림자를 그립니다.
    }
}

if (tool_use_timer > 0) tool_use_timer--;
// 농장 클릭
// - 왼쪽 버튼: 야생(obj_wild_controller)과 같은 공격. 누르고 있으면 일정 간격으로 계속 휘두르고,
//   휘두를 때 마우스 쪽을 바라봅니다. 낚싯대만 왼쪽 클릭으로 던집니다.
// - 오른쪽 버튼: 농사 동작(괭이로 갈기·되돌리기·작물 뽑기, 물 주기·채우기, 씨앗 심기, 수확).
//   사용할 때는 야생의 공격과 같은 휘두르기 동작을 씁니다.
var selector = room == rm_main ? instance_find(obj_tile_select, 0) : noone;
if (selector != noone && !selector.pointer_over_hotbar(id))
{
    var active_action_slot = global.inventory_slots[inventory_selected_slot];
    var active_action_item = is_struct(active_action_slot)
        ? inventory_get_item(active_action_slot.id) : undefined;
    var holding_tool = !is_undefined(active_action_item) && active_action_item.kind == "tool";
    var holding_rod = holding_tool && active_action_item.tool_kind == "rod";
    var holding_can = holding_tool && active_action_item.tool_kind == "can";
    var farming_item = (holding_tool && !holding_rod)
        || (!is_undefined(active_action_item) && active_action_item.kind == "seed");

    // 휘두를 때 마우스 쪽을 바라봅니다 (wild_hero_attack과 같은 규칙).
    var face_pointer = false;
    if (holding_rod)
    {
        if (mouse_check_button_pressed(mb_left) && tool_cooldown_timer <= 0
            && terrain_use_tool(id, selector.pointer_target(id), false))
        {
            controls_complete("use_rod");
            tool_cooldown_timer = max(1, round(game_get_speed(gamespeed_fps) * 0.5));
        }
    }
    // 설계도를 들고 있으면 왼쪽 클릭은 건축(obj_blueprint_area)이 씁니다.
    else if (mouse_check_button(mb_left) && tool_cooldown_timer <= 0 && !building_blocks_attack(id))
    {
        face_pointer = true;
        start_attack();
        tool_cooldown_timer = max(1, round(game_get_speed(gamespeed_fps) * wild_harvest_rules().swing_seconds));
    }
    else if (farming_item && mouse_check_button_pressed(mb_right) && tool_cooldown_timer <= 0)
    {
        var farm_target = selector.pointer_target(id);
        // 물뿌리개: 물가를 가리키면 채우고, 아니면 밭에 물을 줍니다.
        var refilled = holding_can && terrain_use_tool(id, farm_target, true);
        var action_succeeded = refilled || terrain_use_tool(id, farm_target, false);
        if (action_succeeded)
        {
            if (!refilled) controls_complete("use_" + (holding_tool ? active_action_item.tool_kind : active_action_item.kind));
            face_pointer = true;
            start_attack();
            var cooldown_seconds = wild_harvest_rules().swing_seconds;
            if (holding_tool) cooldown_seconds = max(cooldown_seconds, 0.8 - clamp(floor(active_action_item.tier), 0, 4) * 0.1);
            tool_cooldown_timer = max(1, round(game_get_speed(gamespeed_fps) * cooldown_seconds));
        }
    }
    if (face_pointer)
    {
        var aim = selector.cursor_target(id);
        if (!is_undefined(aim))
        {
            var aim_dx = aim.point.x - x;
            var aim_dy = aim.point.y - y;
            if (abs(aim_dx) >= abs(aim_dy)) facing = aim_dx >= 0 ? HeroFacing.Right : HeroFacing.Left;
            else facing = aim_dy >= 0 ? HeroFacing.Down : HeroFacing.Up;
        }
    }
}

if (keyboard_check_pressed(ord("F")))
{
    // 야생 식당: 문 앞이면 들어가기, 식당 안 문 앞이면 나가기 (scr_restaurant).
    if (restaurant_try_door(id)) exit;
    var restaurant=instance_nearest(x,y,obj_restaurant_test);
    var restaurant_feet=y+(sprite_get_bbox_bottom(sprite_index)-sprite_get_yoffset(sprite_index))*image_yscale;
    if(restaurant!=noone&&restaurant.player_at_door(x,restaurant_feet))
    {
        cooking_try_enter(id,restaurant);exit;
    }
    var windmill = instance_nearest(x, y, obj_windmill);
    var player_feet_y = y + (sprite_get_bbox_bottom(sprite_index)
        - sprite_get_yoffset(sprite_index)) * image_yscale;
    if (windmill != noone && windmill.player_at_door(x, player_feet_y))
    {
        global.windmill_return = { room_id: room, x: x, y: y };
        room_goto(rm_market);
        exit;
    }
}

// Hold the attack pose in place for a moment.
if (attack_timer > 0)
{
    attack_timer = max(0, attack_timer - delta_time / 1000000);
    image_index = attack_frames[facing];
    exit;
}

var move_x = (keyboard_check(vk_right) || keyboard_check(ord("D")))
    - (keyboard_check(vk_left) || keyboard_check(ord("A")));
var move_y = (keyboard_check(vk_down) || keyboard_check(ord("S")))
    - (keyboard_check(vk_up) || keyboard_check(ord("W")));

// Normalize diagonal input so it doesn't move faster than a single direction.
var move_length = point_distance(0, 0, move_x, move_y);
if (move_length > 0)
{
    move_x /= move_length;
    move_y /= move_length;
}

// 설정 "바라보는 방향"
// - 마우스: 서 있을 때도 걸을 때도 마우스 쪽을 봅니다.
// - 이동 방향(기본): WASD로 가는 쪽을 봅니다. 대각선이면 좌우를 보고, 입력이 없으면 마지막 방향을 유지합니다.
//   휘두르기·농사·낚시는 마우스로 고른 대상 쪽으로 돌아서 하고, 그 방향이 다음 이동까지 유지됩니다.
if (!variable_global_exists("face_move_direction") || global.face_move_direction)
{
    if (move_x != 0) facing = move_x > 0 ? HeroFacing.Right : HeroFacing.Left;
    else if (move_y != 0) facing = move_y > 0 ? HeroFacing.Down : HeroFacing.Up;
}
else
{
    var pointer_dx = mouse_x - x;
    var pointer_dy = mouse_y - y;
    if (abs(pointer_dx) >= abs(pointer_dy))
        facing = pointer_dx >= 0 ? HeroFacing.Right : HeroFacing.Left;
    else
        facing = pointer_dy >= 0 ? HeroFacing.Down : HeroFacing.Up;
}

// 앉아 있는 동안은 걷지 않습니다. 이동키는 바라보는 방향만 바꿉니다 (위의 설정 "바라보는 방향").
if (seat == noone && (move_x != 0 || move_y != 0))
{

    // Keep the visible sprite inside the room, including its head and feet.
    var origin_x = sprite_get_xoffset(sprite_index);
    var origin_y = sprite_get_yoffset(sprite_index);
    var left_margin = (origin_x - sprite_get_bbox_left(sprite_index)) * image_xscale;
    var right_margin = (sprite_get_bbox_right(sprite_index) + 1 - origin_x) * image_xscale;
    var top_margin = (origin_y - sprite_get_bbox_top(sprite_index)) * image_yscale;
    var bottom_margin = (sprite_get_bbox_bottom(sprite_index) + 1 - origin_y) * image_yscale;
    // 프레임이 떨어져도 같은 속도로 걷도록 실제로 지난 시간만큼 움직입니다.
    // move_speed는 "프레임당 px"(60fps 기준)이라 초당 속도로 바꾼 뒤 지난 시간을 곱합니다.
    // 한 번에 0.05초까지만 반영해서 렉이 걸려도 벽을 뚫고 순간이동하지 않게 합니다.
    var move_step = move_speed * game_get_speed(gamespeed_fps) * min(delta_time / 1000000, 0.05);
    var next_x = clamp(x + move_x * move_step, left_margin, room_width - right_margin);
    var next_y = clamp(y + move_y * move_step, top_margin, room_height - bottom_margin);

    // 대각선으로 가다 벽에 막히면 멈추지 않고 벽을 따라 미끄러집니다 (먼저 둘 다, 안 되면 가로만, 세로만).
    var full_next_x = next_x;
    var full_next_y = next_y;
    var move_attempts = (move_x != 0 && move_y != 0) ? 3 : 1;
    for (var move_attempt = 0; move_attempt < move_attempts; move_attempt++)
    {
        if (move_attempt == 1) { next_x = full_next_x; next_y = y; }
        else if (move_attempt == 2) { next_x = x; next_y = full_next_y; }
        // Use only the hero's feet to test the solid tower, not the head or the rotor.
        var feet_y = next_y + (sprite_get_bbox_bottom(sprite_index) - origin_y) * image_yscale;
        var feet_half_width = 6 * abs(image_xscale);
        var current_feet_y = y + (sprite_get_bbox_bottom(sprite_index) - origin_y) * image_yscale;
        var crosses_water = terrain_water_rectangle(terrain_tilemap,
            min(x, next_x) - feet_half_width,
            min(current_feet_y, feet_y) - 4 * abs(image_yscale),
            max(x, next_x) + feet_half_width, max(current_feet_y, feet_y));
        if ((next_x != x || next_y != y) && (global.developer.noclip || (!crosses_water && collision_rectangle(
            next_x - feet_half_width, feet_y - 4 * abs(image_yscale),
            next_x + feet_half_width, feet_y, obj_windmill, false, true) == noone
            && !cooking_building_blocks(next_x-feet_half_width,feet_y-4*abs(image_yscale),next_x+feet_half_width,feet_y)
            && !wild_resource_blocks(next_x-feet_half_width,feet_y-4*abs(image_yscale),next_x+feet_half_width,feet_y)
            && !wild_wall_blocks(next_x-feet_half_width,feet_y-4*abs(image_yscale),next_x+feet_half_width,feet_y)
            && !building_blocks_rect(next_x-feet_half_width,feet_y-4*abs(image_yscale),next_x+feet_half_width,feet_y)
            && !restaurant_inside_blocks(next_x-feet_half_width,feet_y-4*abs(image_yscale),next_x+feet_half_width,feet_y))))
        {
            controls_complete("move");
            x = next_x;
            y = next_y;
            var feet_depth = -round(feet_y);
            // Beside a wall, also stay behind the wall cell diagonally behind (wild map only).
            feet_depth = wild_hero_wall_depth(id, feet_y, feet_depth);
            if (depth != feet_depth) depth = feet_depth;
            image_index = walk_frame(facing);
            var available_walk_frames = max(1, min(walk_frame_count,
                sprite_get_number(sprite_index) - walk_start_frames[facing]));
            // Keep the animation loop inside the frames available for this direction.
            walk_phase = (walk_phase + walk_frames_per_step) mod available_walk_frames;
            exit;
        }
    }
}

image_index = idle_frame(facing);
// Keep the gait phase moving while idle so quick taps don't restart on the same pose.
walk_phase = (walk_phase + walk_frames_per_step) mod walk_frame_count;
