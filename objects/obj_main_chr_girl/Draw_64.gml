if (room == rm_market) exit;

var layout = inventory_layout();
var frame_width = layout.width;
var frame_height = layout.height;
var hover_enabled = !instance_exists(obj_title_menu) || !obj_title_menu.gameplay_input_blocked;
var local_mouse_x = (device_mouse_x_to_gui(0) - layout.x) / layout.scale;
var local_mouse_y = (device_mouse_y_to_gui(0) - layout.y) / layout.scale;

// UI 애니메이션 진행도 갱신 (그리기 전용, 클릭 판정에는 영향 없음)
if (inventory_open != ui_inv_was_open)
{
    if (inventory_open) ui_inv_anim = 0;
    else ui_hotbar_anim = 0;
    ui_inv_was_open = inventory_open;
}
ui_inv_anim = ui_tween_toward(ui_inv_anim, 1, 0.22);
ui_hotbar_anim = ui_tween_toward(ui_hotbar_anim, 1, 0.26);
if (inventory_selected_slot != ui_select_last)
{
    ui_select_last = inventory_selected_slot;
    ui_select_time = 0;
}
ui_select_time += ui_dt();
var select_lift = round(4 * ui_bump(ui_select_time / 0.24));
var select_glow = 0.5 + 0.5 * ui_wave(1.6);

if (surface_exists(inventory_surface)
    && (surface_get_width(inventory_surface) != frame_width
        || surface_get_height(inventory_surface) != layout.surface_height))
    surface_free(inventory_surface);
if (!surface_exists(inventory_surface))
    inventory_surface = surface_create(frame_width, layout.surface_height);
if (!surface_exists(inventory_surface) || !surface_set_target(inventory_surface)) exit;

var previous_colour = draw_get_color();
var previous_alpha = draw_get_alpha();
var previous_font = draw_get_font();
var previous_halign = draw_get_halign();
var previous_valign = draw_get_valign();
var previous_filter = gpu_get_texfilter();
var palette = inventory_colors;
gpu_set_texfilter(false);
draw_set_alpha(1);
draw_set_font(inventory_font);
draw_clear_alpha(c_black, 0);

// 야생 지도와 같은 나무 틀: 진한 테두리, 밝은 윗면, 이중 금테, 모서리 징.
var frame_ink = make_color_rgb(20, 15, 12);
var frame_gold_dark = make_color_rgb(132, 93, 47);
var frame_bottom = frame_height - 4;
draw_set_color(frame_ink);
draw_rectangle(4, 3, frame_width - 5, frame_height - 1, false);
draw_rectangle(0, 7, frame_width - 1, frame_height - 5, false);
draw_rectangle(3, 0, frame_width - 4, frame_bottom, false);
draw_rectangle(0, 3, frame_width - 1, frame_bottom - 3, false);
draw_set_color(palette.wood);
draw_rectangle(3, 1, frame_width - 4, frame_bottom - 1, false);
draw_rectangle(1, 3, frame_width - 2, frame_bottom - 3, false);
draw_set_color(palette.wood_highlight);
draw_rectangle(7, 1, frame_width - 8, 2, false);
draw_set_color(frame_gold_dark);
draw_rectangle(4, 4, frame_width - 5, frame_bottom - 4, true);
draw_set_color(palette.gold);
draw_rectangle(5, 5, frame_width - 6, frame_bottom - 5, true);
draw_set_color(palette.shadow);
draw_rectangle(6, 6, frame_width - 7, frame_bottom - 6, true);
var stud_xs = [5, frame_width - 6, 5, frame_width - 6];
var stud_ys = [5, 5, frame_bottom - 5, frame_bottom - 5];
for (var stud_i = 0; stud_i < 4; stud_i++)
{
    var stud_x = stud_xs[stud_i];
    var stud_y = stud_ys[stud_i];
    draw_set_color(frame_ink);
    draw_rectangle(stud_x - 3, stud_y - 3, stud_x + 3, stud_y + 3, false);
    draw_set_color(palette.gold);
    draw_rectangle(stud_x - 2, stud_y - 2, stud_x + 2, stud_y + 2, false);
    draw_set_color(frame_gold_dark);
    draw_rectangle(stud_x, stud_y, stud_x, stud_y, false);
}

if (inventory_open)
{
    // 핫바와 가방 사이엔 가운데 마름모가 있는 구분선
    var divider_y = layout.first_top + inventory_slot_size + 6;
    var divider_mid = frame_width div 2;
    draw_set_color(frame_gold_dark);
    draw_line(inventory_padding, divider_y, divider_mid - 8, divider_y);
    draw_line(divider_mid + 8, divider_y, frame_width - inventory_padding, divider_y);
    draw_set_color(palette.gold);
    draw_triangle(divider_mid - 4, divider_y, divider_mid, divider_y - 4, divider_mid + 4, divider_y, false);
    draw_triangle(divider_mid - 4, divider_y, divider_mid, divider_y + 4, divider_mid + 4, divider_y, false);
}

draw_set_halign(fa_left);
draw_set_valign(fa_top);
var hovered_item = undefined;
// Outside the kitchen, item icons are drawn after the panel straight onto the screen at a
// whole-number scale, so every sprite pixel stays a square (the panel itself is scaled by a
// fractional factor). The kitchen composites the surface itself, so it keeps icons inside it.
var icons_on_screen = room != rm_kitchen;
var slot_icons = [];
for (var row = 0; row < layout.rows; row++)
{
    var top = inventory_row_top(row, layout.first_top);
    var bottom = top + inventory_slot_size - 1;
    for (var column = 0; column < inventory_columns; column++)
    {
        var left = inventory_padding + column * inventory_slot_step;
        var right = left + inventory_slot_size - 1;
        var slot_index = row * inventory_columns + column;
        var selected = slot_index == inventory_selected_slot;
        var hovered = hover_enabled && point_in_rectangle(local_mouse_x, local_mouse_y,
            left, top, right, bottom);

        // 선택된 슬롯은 바뀌는 순간 통통 튀고, 테두리가 은은하게 빛납니다.
        var slot_lift = selected ? select_lift : 0;
        var slot_top = top - slot_lift;
        var slot_bottom = bottom - slot_lift;
        if (selected && slot_lift > 0)
        {
            draw_set_color(palette.shadow);
            draw_rectangle(left + 2, bottom - 1, right - 2, bottom, false);
        }
        draw_set_color(selected ? merge_colour(palette.gold, palette.parchment, select_glow * 0.55)
            : (hovered ? palette.bronze : palette.wood_highlight));
        draw_rectangle(left + 1, slot_top, right - 1, slot_bottom, false);
        draw_rectangle(left, slot_top + 1, right, slot_bottom - 1, false);
        draw_set_color(palette.shadow);
        draw_rectangle(left + 2, slot_top + 2, right - 2, slot_bottom - 2, false);
        draw_set_color(hovered ? palette.selected_well : palette.well);
        draw_rectangle(left + 3, slot_top + 4, right - 3, slot_bottom - 3, false);
        // 칸 안쪽 윗면에 얇은 하이라이트를 넣어 입체감을 줍니다.
        draw_set_color(merge_colour(hovered ? palette.selected_well : palette.well, palette.parchment, 0.12));
        draw_rectangle(left + 4, slot_top + 4, right - 4, slot_top + 4, false);
        var icon_lift = slot_lift + (hovered ? 1 : 0);
        var top_saved = top;
        var bottom_saved = bottom;
        top = top - icon_lift;
        bottom = bottom - icon_lift;

        var slot = global.inventory_slots[slot_index];
        if (is_struct(slot))
        {
            var item = inventory_get_item(slot.id);
            if (hovered) hovered_item = item;
            if (icons_on_screen)
                array_push(slot_icons, { item: item, slot: slot, left: left, top: top, right: right, bottom: bottom });
            else
            {
                codex_draw_item(item, [left + 3, top + 3, right - 3, bottom - 3], true, true);
                if (inventory_holds_water(item))
                {
                    var amount = inventory_water_amount(slot);
                    var gauge_left = left + 5;
                    var gauge_right = right - 5;
                    draw_set_color(palette.shadow);
                    draw_rectangle(gauge_left - 1, bottom - 7, gauge_right + 1, bottom - 2, false);
                    draw_set_color(make_color_rgb(29, 58, 83));
                    draw_rectangle(gauge_left, bottom - 6, gauge_right, bottom - 3, false);
                    if (amount > 0)
                    {
                        draw_set_color(make_color_rgb(65, 165, 225));
                        draw_rectangle(gauge_left, bottom - 6,
                            gauge_left + (gauge_right - gauge_left) * amount / inventory_water_capacity(slot), bottom - 3, false);
                    }
                }
                if (inventory_item_stackable(item) && slot.quantity > 1)
                {
                    draw_set_font(inventory_quantity_font);
                    draw_set_halign(fa_right);
                    draw_set_valign(fa_bottom);
                    draw_set_color(palette.shadow);
                    draw_text(right - 2, bottom - 1, string(slot.quantity));
                    draw_set_color(palette.parchment);
                    draw_text(right - 3, bottom - 2, string(slot.quantity));
                    draw_set_font(inventory_font);
                    draw_set_halign(fa_left);
                    draw_set_valign(fa_top);
                }
            }
        }
        if (row == 0)
        {
            // 핫바 번호는 배경 없이 테두리 글자로만 그려 아이템을 가리지 않습니다.
            var number_text = string(column + 1);
            draw_set_font(inventory_quantity_font);
            draw_set_alpha(1);
            draw_set_color(palette.shadow);
            draw_text(left + 4, top + 2, number_text);
            draw_text(left + 6, top + 2, number_text);
            draw_text(left + 5, top + 1, number_text);
            draw_text(left + 5, top + 3, number_text);
            draw_set_color(selected ? palette.gold : palette.parchment);
            draw_text(left + 5, top + 2, number_text);
            draw_set_font(inventory_font);
        }
        top = top_saved;
        bottom = bottom_saved;
    }
}

surface_reset_target();

// The kitchen controller composites this shared surface with its scene and cursor layer.
// Avoid drawing a second inventory panel here, which could cover the held-item preview.
if (room == rm_kitchen)
{
    gpu_set_texfilter(previous_filter);
    draw_set_valign(previous_valign);
    draw_set_halign(previous_halign);
    draw_set_font(previous_font);
    draw_set_alpha(previous_alpha);
    draw_set_color(previous_colour);
    exit;
}

// 획득 알림은 인벤토리를 열었을 때 어두워지는 화면 뒤에 보이도록 어둡게 덮기 전에 그립니다.
// Gain notices stack from the lower-left. Older fourth-and-beyond lines fade immediately.
if (variable_global_exists("inventory_gain_notices"))
{
    var notices = global.inventory_gain_notices;
    var notice_delta = delta_time / 1000000;
    for (var n = array_length(notices) - 1; n >= 0; n--)
    {
        notices[n].age += notice_delta;
        if (notices[n].overflow_age >= 0) notices[n].overflow_age += notice_delta;
        if (notices[n].age >= 2.5) array_delete(notices, n, 1);
    }
    var notice_scale = 3;
    var notice_spacing = 24 * notice_scale;
    // 맨 아래 알림은 (닫힌) 핫바 위쪽에 놓아 핫바를 가리지 않게 합니다.
    var notice_hotbar_top = display_get_gui_height()
        - (inventory_slot_size + 2 * inventory_padding) * layout.scale;
    var notice_bottom = min(display_get_gui_height() - 66, notice_hotbar_top - 10 * notice_scale);
    for (var n = 0; n < array_length(notices); n++)
    {
        var notice = notices[n];
        var alpha = notice.age <= 1 ? 1 : 1 - clamp((notice.age - 1) / 1.5, 0, 1);
        var notice_y = notice_bottom
            - (array_length(notices) - 1 - n) * notice_spacing;
        // During the fade, drift the line upward as it disappears.
        if (notice.age > 1)
            notice_y -= clamp((notice.age - 1) / 1.5, 0, 1) * 18 * notice_scale;
        if (notice.overflow_age >= 0)
        {
            alpha = min(alpha, 1 - clamp(notice.overflow_age / 0.4, 0, 1));
            notice_y -= notice.overflow_age * 18 * notice_scale;
        }
        if (alpha <= 0) continue;
        // 새 알림은 왼쪽에서 미끄러져 들어오고, 수량이 늘면 숫자가 톡 커집니다.
        if (!variable_struct_exists(notice, "ui_enter"))
        {
            notice.ui_enter = 0;
            notice.ui_last_quantity = notice.quantity;
            notice.ui_pop = 0;
        }
        notice.ui_enter += notice_delta;
        if (notice.quantity != notice.ui_last_quantity)
        {
            notice.ui_last_quantity = notice.quantity;
            notice.ui_pop = 1;
        }
        notice.ui_pop = max(0, notice.ui_pop - notice_delta * 4);
        var slide_x = (1 - ui_ease_out_back(notice.ui_enter / 0.32, 1.6)) * -90;
        alpha = min(alpha, ui_ease_out_cubic(notice.ui_enter / 0.18));
        var text_scale = notice_scale * (1 + 0.15 * ui_bump(1 - notice.ui_pop));
        var notice_item = inventory_get_item(notice.id);
        var icon_size = 10 * notice_scale;
        var text_x = 16 + slide_x;
        if (!is_undefined(notice_item))
        {
            ui_draw_item_icon(notice_item, text_x + icon_size * 0.5, notice_y, icon_size, alpha);
            text_x += icon_size + 2 * notice_scale;
        }
        var label = notice.name + " x " + string(notice.quantity);
        draw_set_font(inventory_font);
        draw_set_halign(fa_left);
        draw_set_valign(fa_middle);
        draw_set_alpha(alpha);
        draw_set_color(palette.shadow);
        ui_draw_text_smooth(text_x + 1 + notice_scale, notice_y + notice_scale,
            label, text_scale, text_scale, 0);
        draw_set_color(palette.parchment);
        ui_draw_text_smooth(text_x, notice_y, label, text_scale, text_scale, 0);
    }
    draw_set_alpha(1);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}

// 열 때는 배경이 서서히 어두워지고 패널이 아래에서 튀어 오르며,
// 닫을 때는 핫바가 살짝 눌렸다가 제자리로 돌아옵니다.
if (inventory_open && room != rm_kitchen)
    ui_draw_dim(0.52 * ui_ease_out_cubic(ui_inv_anim));
var panel_anim = inventory_open ? ui_inv_anim : ui_hotbar_anim;
var panel_pop = lerp(inventory_open ? 0.9 : 0.95, 1, ui_ease_out_back(panel_anim, 1.5));
var panel_scale = layout.scale * panel_pop;
var panel_x = layout.x + frame_width * (layout.scale - panel_scale) * 0.5;
var panel_y = layout.y + frame_height * (layout.scale - panel_scale)
    + (1 - ui_ease_out_cubic(panel_anim)) * 14 * layout.scale;
var panel_alpha = inventory_open ? ui_ease_out_cubic(ui_inv_anim / 0.6) : 1;
var smooth_state = ui_smooth_begin(panel_scale);
draw_surface_part_ext(inventory_surface, 0, 0, frame_width, frame_height,
    panel_x, panel_y, panel_scale, panel_scale, c_white, panel_alpha);
ui_smooth_end(smooth_state);

// Item icons, water gauges and stack counts on top of the panel, at a whole-number pixel scale.
gpu_set_texfilter(false);
var icon_pop = panel_scale / layout.scale;
for (var i = 0; i < array_length(slot_icons); i++)
{
    var icon = slot_icons[i];
    var icon_item = icon.item;
    var sx1 = panel_x + (icon.left + 3) * panel_scale;
    var sy1 = panel_y + (icon.top + 3) * panel_scale;
    var sx2 = panel_x + (icon.right - 3) * panel_scale;
    var sy2 = panel_y + (icon.bottom - 3) * panel_scale;
    var box = (inventory_slot_size - 6) * layout.scale;
    if (sprite_exists(icon_item.sprite))
    {
        var source = max(sprite_get_width(icon_item.sprite), sprite_get_height(icon_item.sprite));
        var whole = max(1, floor((box - 2) / source));
        // While the panel pops in, follow its size; at rest the scale is a whole number.
        var size = source * whole * icon_pop;
        var icx = (sx1 + sx2) * 0.5;
        var icy = (sy1 + sy2) * 0.5;
        codex_draw_item(icon_item, [icx - size * 0.5 - 1, icy - size * 0.5 - 1, icx + size * 0.5 + 1, icy + size * 0.5 + 1],
            true, true, abs(icon_pop - 1) < 0.001, panel_alpha);
    }
    if (inventory_holds_water(icon_item))
    {
        var amount = inventory_water_amount(icon.slot);
        var gx1 = panel_x + (icon.left + 5) * panel_scale;
        var gx2 = panel_x + (icon.right - 5) * panel_scale;
        var gy1 = panel_y + (icon.bottom - 6) * panel_scale;
        var gy2 = panel_y + (icon.bottom - 3) * panel_scale;
        draw_set_alpha(panel_alpha);
        draw_set_color(palette.shadow);
        draw_rectangle(gx1 - panel_scale, gy1 - panel_scale, gx2 + panel_scale, gy2 + panel_scale, false);
        draw_set_color(make_color_rgb(29, 58, 83));
        draw_rectangle(gx1, gy1, gx2, gy2, false);
        if (amount > 0)
        {
            draw_set_color(make_color_rgb(65, 165, 225));
            draw_rectangle(gx1, gy1, gx1 + (gx2 - gx1) * amount / inventory_water_capacity(icon.slot), gy2, false);
        }
        draw_set_alpha(1);
    }
    if (inventory_item_stackable(icon_item) && icon.slot.quantity > 1)
    {
        var qx = panel_x + (icon.right - 3) * panel_scale;
        var qy = panel_y + (icon.bottom - 2) * panel_scale;
        draw_set_font(inventory_quantity_font);
        draw_set_halign(fa_right);
        draw_set_valign(fa_bottom);
        draw_set_alpha(panel_alpha);
        draw_set_color(palette.shadow);
        ui_draw_text_smooth(qx + panel_scale, qy + panel_scale, string(icon.slot.quantity), panel_scale, panel_scale, 0);
        draw_set_color(palette.parchment);
        ui_draw_text_smooth(qx, qy, string(icon.slot.quantity), panel_scale, panel_scale, 0);
        draw_set_alpha(1);
        draw_set_font(inventory_font);
        draw_set_halign(fa_left);
        draw_set_valign(fa_top);
    }
}

// 재사용 대기시간: 공격하면 가방 전체의 도구(괭이·도끼·곡괭이 등) 칸에, 음식을 먹으면 모든 음식 칸에
// 그림자가 가득 찼다가 위에서부터 걷히며 내려갑니다 (코어키퍼·마인크래프트처럼). 맨손·다른 아이템 칸에는 없습니다.
// 농장의 도구·음식은 tool_cooldown_timer(프레임), 야생의 휘두르기는 obj_wild_controller.swing_timer(초)를 씁니다.
// 음식을 먹으면 Step에서 cooldown_food_pending을 켭니다.
if (!variable_instance_exists(id, "ui_cd_last")) { ui_cd_last = 0; ui_cd_max = 1; ui_cd_food = false; }
if (!variable_instance_exists(id, "cooldown_food_pending")) cooldown_food_pending = false;
if (tool_cooldown_timer > ui_cd_last)
{
    // 새 대기시간이 시작됨: 음식인지 공격·도구인지 기억합니다.
    ui_cd_max = tool_cooldown_timer;
    ui_cd_food = cooldown_food_pending;
}
cooldown_food_pending = false;
ui_cd_last = tool_cooldown_timer;
var timer_left = tool_cooldown_timer > 0 ? clamp(tool_cooldown_timer / max(1, ui_cd_max), 0, 1) : 0;
var food_cooldown_left = ui_cd_food ? timer_left : 0;
var tool_cooldown_left = ui_cd_food ? 0 : timer_left;
if (instance_exists(obj_wild_controller) && obj_wild_controller.swing_timer > 0)
    tool_cooldown_left = max(tool_cooldown_left, clamp(obj_wild_controller.swing_timer / wild_harvest_rules().swing_seconds, 0, 1));
if (tool_cooldown_left > 0 || food_cooldown_left > 0)
{
    draw_set_color(c_black);
    for (var cd_slot = 0; cd_slot < min(array_length(global.inventory_slots), layout.rows * inventory_columns); cd_slot++)
    {
        var cd_stack = global.inventory_slots[cd_slot];
        if (!is_struct(cd_stack)) continue;
        var cd_item = inventory_get_item(cd_stack.id);
        if (is_undefined(cd_item)) continue;
        var cd_amount = 0;
        if (cd_item.kind == "tool" || cd_item.kind == "gear") cd_amount = tool_cooldown_left;
        else if (!is_undefined(player_stats_food(cd_stack.id))) cd_amount = food_cooldown_left;
        if (cd_amount <= 0) continue;
        var cd_row = cd_slot div inventory_columns;
        var cd_column = cd_slot mod inventory_columns;
        var cd_lift = cd_slot == inventory_selected_slot ? select_lift : 0;
        var cd_left = inventory_padding + cd_column * inventory_slot_step + 3;
        var cd_right = inventory_padding + cd_column * inventory_slot_step + inventory_slot_size - 1 - 3;
        var cd_top = inventory_row_top(cd_row, layout.first_top) - cd_lift + 4;
        var cd_bottom = inventory_row_top(cd_row, layout.first_top) - cd_lift + inventory_slot_size - 1 - 3;
        // 남은 비율만큼 아래쪽에 그림자를 남깁니다 (윗변이 점점 내려감).
        var cd_shadow_top = cd_bottom - (cd_bottom - cd_top) * cd_amount;
        draw_set_alpha(0.35 * panel_alpha);
        draw_rectangle(panel_x + cd_left * panel_scale, panel_y + cd_shadow_top * panel_scale,
            panel_x + (cd_right + 1) * panel_scale, panel_y + (cd_bottom + 1) * panel_scale, false);
    }
    draw_set_alpha(1);
}

// Show the selected inventory item's name without adding tool-specific stats.
if (!instance_exists(obj_title_menu) || !obj_title_menu.gameplay_input_blocked)
{
    var active_item = hovered_item;
    if (is_undefined(active_item))
    {
        var active_slot = global.inventory_slots[inventory_selected_slot];
        if (is_struct(active_slot)) active_item = inventory_get_item(active_slot.id);
    }
    if (!is_undefined(active_item) && variable_struct_exists(active_item, "name"))
    {
        var status = active_item.name;
        // 이름이 바뀌면 살짝 떠오르며 나타납니다.
        if (status != ui_label_text)
        {
            ui_label_text = status;
            ui_label_time = 0;
        }
        ui_label_time += ui_dt();
        var label_rise = (1 - ui_ease_out_back(ui_label_time / 0.25, 2)) * 6 * layout.scale;
        draw_set_alpha(ui_ease_out_cubic(ui_label_time / 0.15));
        draw_set_font(inventory_font);
        draw_set_halign(fa_center);
        draw_set_valign(fa_bottom);
        draw_set_color(palette.shadow);
        ui_draw_text_smooth(display_get_gui_width() * 0.5 + layout.scale,
            layout.y - 5 * layout.scale + label_rise, status, layout.scale, layout.scale, 0);
        draw_set_color(palette.parchment);
        ui_draw_text_smooth(display_get_gui_width() * 0.5,
            layout.y - 6 * layout.scale + label_rise, status, layout.scale, layout.scale, 0);
        draw_set_alpha(1);
    }
}

// 나무 상자 창과 상자 칸 툴팁 (열려 있을 때만, scr_inventory "나무 상자")
chest_draw(id, hover_enabled);
// 식당 메뉴판 창 (식당 안에서 M, scr_restaurant_service)
restaurant_menu_draw(id, hover_enabled);
// 나무 도마 창 (열려 있을 때만, scr_inventory "나무 도마")
cutting_board_draw(id, hover_enabled);
// 조리대 창 (열려 있을 때만, scr_inventory "조리대")
cooking_table_draw(id, hover_enabled);
recipe_book_draw(id, hover_enabled);
// 아이템 설명창(툴팁)과 기본 조합 패널은 핫바 위 아이템 이름보다 나중에 그려서 이름이 설명창을 가리지 않게 합니다.
if (inventory_open && hover_enabled && ui_inv_anim >= 1)
    inventory_draw_hover_tooltip(inventory_hovered_item_data(id));
// 인벤토리 왼쪽의 기본 조합 패널과 재료 툴팁 (scr_inventory 아래쪽)
crafting_draw(id, hover_enabled);

// Draw the picked-up item just above and to the right of the pointer.
if ((inventory_open || room == rm_restaurant_test) && is_struct(inventory_held_stack))
{
    var dragged_item = inventory_get_item(inventory_held_stack.id);
    if (!is_undefined(dragged_item))
    {
        // Keep the carried sprite at a 32x32 source-pixel size, like slot icons.
        var drag_size = 32 * layout.scale + 8;
        var drag_left = device_mouse_x_to_gui(0) + 8 * layout.scale;
        var drag_top = device_mouse_y_to_gui(0) - 38 * layout.scale;
        codex_draw_item(dragged_item,
            [drag_left, drag_top, drag_left + drag_size, drag_top + drag_size], true, false, true);
        if (inventory_held_stack.quantity > 1)
        {
            var count_x = drag_left + 4 + 32 * layout.scale;
            var count_y = drag_top + 4 + 32 * layout.scale;
            var count_text = string(inventory_held_stack.quantity);
            draw_set_font(inventory_quantity_font);
            draw_set_halign(fa_right);
            draw_set_valign(fa_bottom);
            draw_set_color(palette.shadow);
            ui_draw_text_smooth(count_x + layout.scale, count_y + layout.scale,
                count_text, layout.scale, layout.scale, 0);
            draw_set_color(palette.parchment);
            ui_draw_text_smooth(count_x, count_y, count_text,
                layout.scale, layout.scale, 0);
        }
    }
}

gpu_set_texfilter(previous_filter);
draw_set_valign(previous_valign);
draw_set_halign(previous_halign);
draw_set_font(previous_font);
draw_set_alpha(previous_alpha);
draw_set_color(previous_colour);


// Anchor the screen-sized prompt to the windmill doorway.
var windmill = instance_nearest(x, y, obj_windmill);
var feet_y = y + (sprite_get_bbox_bottom(sprite_index) - sprite_get_yoffset(sprite_index)) * image_yscale;
var input_blocked = instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked;
if (!inventory_open && !input_blocked && windmill != noone && windmill.player_at_door(x, feet_y))
{
    var camera = view_camera[0];
    var application_rect = application_get_position();
    var screen_width = application_rect[2] - application_rect[0];
    var screen_height = application_rect[3] - application_rect[1];
    var gui_per_pixel_x = display_get_gui_width() / screen_width;
    var gui_per_pixel_y = display_get_gui_height() / screen_height;
    var doorway_hint = windmill.windmill_point(28, 13);
    var screen_x = round((doorway_hint.x - camera_get_view_x(camera)) * screen_width / camera_get_view_width(camera));
    var screen_y = round((doorway_hint.y - camera_get_view_y(camera)) * screen_height / camera_get_view_height(camera));

    gpu_set_texfilter(false);
    draw_set_alpha(1);
    draw_set_font(inventory_font);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    var key_pixels = interaction_key_size;
    var glyph_scale = interaction_key_scale;
    var glyph_x = interaction_key_x;
    var glyph_y = interaction_key_y;
    var hint_left = screen_x * gui_per_pixel_x;
    var hint_top = screen_y * gui_per_pixel_y;
    var hint_right = (screen_x + key_pixels) * gui_per_pixel_x;
    var hint_bottom = (screen_y + key_pixels) * gui_per_pixel_y;
    draw_set_color(make_color_rgb(49, 35, 24));
    draw_rectangle(hint_left, hint_top, hint_right, hint_bottom, false);
    draw_set_color(make_color_rgb(250, 222, 163));
    draw_rectangle(hint_left, hint_top, hint_right, hint_bottom, true);
    ui_draw_text_smooth((screen_x + glyph_x) * gui_per_pixel_x,
        (screen_y + glyph_y) * gui_per_pixel_y,
        "F", gui_per_pixel_x * glyph_scale, gui_per_pixel_y * glyph_scale, 0);

    gpu_set_texfilter(previous_filter);
    draw_set_valign(previous_valign);
    draw_set_halign(previous_halign);
    draw_set_font(previous_font);
    draw_set_alpha(previous_alpha);
    draw_set_color(previous_colour);
}

// 야생 식당 문 앞 F 안내 (scr_restaurant)
restaurant_draw_door_hint(id);
// 식당 손님 말풍선, E 건네기 안내, +G 표시 (scr_restaurant_service)
restaurant_service_draw_gui(id);

fishing_draw_gui(id);
wfish_draw_gui(id);

cooking_draw_exterior_hint(id);

// 허기 20% 이하: 캐릭터 위 "배고파.." 문구, 데미지 숫자 (scr_ui_anim)
hunger_warning_draw(id);
// 새 레시피를 떠올렸을 때 캐릭터 위 문구 (scr_inventory "레시피북")
recipe_hint_draw(id);
damage_popups_draw(id);
