/// Small, non-blocking lessons. Learned actions belong to the local player,
/// like display preferences, and are retained across saves and room changes.
function controls_initialize()
{
    if (variable_global_exists("controls")) return;
    var learned = {};
    var lessons = ["move", "inventory", "use_hoe", "use_can", "use_shovel",
        "use_sickle", "use_rod", "use_seed", "kitchen_place", "kitchen_cook"];
    ini_open("settings.ini");
    for (var i = 0; i < array_length(lessons); i++)
        learned[$ lessons[i]] = ini_read_real("controls_learned", lessons[i], 0) == 1;
    ini_close();
    global.controls = { learned: learned, candidate: "", dwell: 0,
        text: "", alpha: 0, last_room: -1 };
}

function controls_complete(_lesson)
{
    controls_initialize();
    // Unknown item types do not create preference keys.
    if (!variable_struct_exists(global.controls.learned, _lesson)) return;
    if (global.controls.learned[$ _lesson]) return;
    global.controls.learned[$ _lesson] = true;
    ini_open("settings.ini");
    ini_write_real("controls_learned", _lesson, 1);
    ini_close();
}

function controls_draw(_menu)
{
    controls_initialize();
    var hint = global.controls;
    var hero = instance_find(obj_main_chr_girl, 0);
    // Never place a lesson over a modal UI or fishing's own timing prompts.
    var allowed = hero != noone && !_menu.gameplay_input_blocked
        && room != rm_title && room != rm_market && !global.minimap.expanded
        && !global.developer.open && !_menu.item_book_open;
    var message = "";
    if (hint.last_room != room)
    {
        hint.last_room = room;
        hint.text = ""; hint.candidate = ""; hint.alpha = 0; hint.dwell = 0;
    }
    if (allowed && !hero.inventory_open && hero.fishing.state == "idle")
    {
        var learned = hint.learned;
        if (room == rm_kitchen)
        {
            if (!learned.kitchen_place)
                message = "첫 요리  ·  가방의 재료를 작업대나 조리기구에 끌어다 놓으세요";
            else if (!learned.kitchen_cook)
                message = "요리 시작  ·  작업대의 재료를 알맞은 조리기구로 끌어다 놓으세요";
        }
        else if (room == rm_main)
        {
            if (!learned.move) message = "첫걸음  ·  WASD / 방향키로 걸어보세요";
            else
            {
                var slot = global.inventory_slots[hero.inventory_selected_slot];
                var item = is_struct(slot) ? inventory_get_item(slot.id) : undefined;
                if (!is_undefined(item))
                {
                    var lesson = item.kind == "tool" ? item.tool_kind : item.kind;
                    var key = "use_" + lesson;
                    if (variable_struct_exists(learned, key) && !learned[$ key])
                    {
                        switch (lesson)
                        {
                            case "hoe": message = "괭이  ·  가까운 땅을 왼쪽 클릭해 밭을 일구세요"; break;
                            case "can": message = "물뿌리개  ·  밭을 왼쪽 클릭해 물을 주세요"; break;
                            case "shovel": message = "삽  ·  가까운 땅을 왼쪽 클릭해 사용하세요"; break;
                            case "sickle": message = "낫  ·  다 자란 작물을 왼쪽 클릭해 수확하세요"; break;
                            case "rod": message = "낚싯대  ·  가까운 물을 왼쪽 클릭해 낚시를 시작하세요"; break;
                            case "seed": message = "씨앗  ·  일군 밭을 왼쪽 클릭해 심어보세요"; break;
                        }
                    }
                }
                if (message == "" && !learned.inventory)
                    message = "가방 살펴보기  ·  Tab으로 열 수 있어요";
            }
            // Doorways already have persistent world-anchored F prompts.
            var feet = hero.y + (sprite_get_bbox_bottom(hero.sprite_index)
                - sprite_get_yoffset(hero.sprite_index)) * hero.image_yscale;
            var mill = instance_nearest(hero.x, hero.y, obj_windmill);
            var restaurant = instance_nearest(hero.x, hero.y, obj_restaurant);
            if ((mill != noone && mill.player_at_door(hero.x, feet))
                || (restaurant != noone && restaurant.player_at_door(hero.x, feet))) message = "";
        }
    }
    // Modal screens suppress immediately; no fading text on top of their controls.
    if (!allowed || (hero != noone && (hero.inventory_open || hero.fishing.state != "idle")))
    {
        hint.text = ""; hint.alpha = 0; hint.candidate = ""; hint.dwell = 0;
        return;
    }
    if (message != hint.candidate) { hint.candidate = message; hint.dwell = 0; }
    hint.dwell += ui_dt();
    var ready = message != "" && hint.dwell >= 1.2;
    if (hint.text != message || !ready)
    {
        hint.alpha = ui_tween_toward(hint.alpha, 0, 0.25);
        if (hint.alpha <= 0) hint.text = ready ? message : "";
    }
    else hint.alpha = ui_tween_toward(hint.alpha, 1, 0.3);
    if (hint.text == "" || hint.alpha <= 0) return;

    var old_font = draw_get_font(); var old_color = draw_get_color();
    var old_alpha = draw_get_alpha(); var old_h = draw_get_halign();
    var old_v = draw_get_valign(); var old_filter = gpu_get_texfilter();
    draw_set_font(hero.inventory_font); draw_set_halign(fa_center); draw_set_valign(fa_middle);
    gpu_set_texfilter(false);
    var layout = hero.inventory_layout();
    var scale = min(layout.scale, display_get_gui_width() / (string_width(hint.text) + 32));
    var width = (string_width(hint.text) + 28) * scale;
    var height = 32 * scale;
    var left = round((display_get_gui_width() - width) * 0.5);
    // Kitchen hints stay between the navigation header and cooking stations.
    var top = room == rm_kitchen ? 62 * min(display_get_gui_width()/960, display_get_gui_height()/540)
        : layout.y - height - 12 * scale;
    top += (1 - hint.alpha) * 4 * scale;
    var palette = hero.inventory_colors;
    draw_set_alpha(hint.alpha * 0.94);
    draw_set_color(palette.shadow);
    draw_rectangle(left + 2*scale, top + 3*scale, left + width + 2*scale, top + height + 3*scale, false);
    draw_set_color(palette.bronze);
    draw_rectangle(left, top, left + width, top + height, false);
    draw_set_color(palette.wood);
    draw_rectangle(left + scale, top + scale, left + width - scale, top + height - scale, false);
    draw_set_alpha(hint.alpha); draw_set_color(palette.parchment);
    draw_text_transformed(left + width*0.5, top + height*0.5, hint.text, scale, scale, 0);
    gpu_set_texfilter(old_filter); draw_set_font(old_font); draw_set_color(old_color);
    draw_set_alpha(old_alpha); draw_set_halign(old_h); draw_set_valign(old_v);
}

/// Replay first-use lessons without touching game progress or display settings.
function controls_reset()
{
    controls_initialize();
    var lessons = variable_struct_get_names(global.controls.learned);
    ini_open("settings.ini");
    for (var i = 0; i < array_length(lessons); i++)
    {
        global.controls.learned[$ lessons[i]] = false;
        ini_write_real("controls_learned", lessons[i], 0);
    }
    ini_close();
    global.controls.text = ""; global.controls.candidate = "";
    global.controls.alpha = 0; global.controls.dwell = 0;
}
