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
                            case "hoe": message = "괭이  ·  가까운 땅을 오른쪽 클릭해 밭을 일구세요"; break;
                            case "can": message = "물뿌리개  ·  밭을 오른쪽 클릭해 물을 주세요"; break;
                            case "shovel": message = ""; break; // 삽은 지금 기능이 없습니다.
                            case "sickle": message = "낫  ·  다 자란 작물을 오른쪽 클릭해 수확하세요"; break;
                            case "rod": message = "낚싯대  ·  가까운 물을 왼쪽 클릭해 낚시를 시작하세요"; break;
                            case "seed": message = "씨앗  ·  일군 밭을 오른쪽 클릭해 심어보세요"; break;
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

/// 화면 왼쪽의 단축키 안내: 지도(M)와 가방(Tab) 아이콘을 세로로 놓고, 아래 테두리에 키 모양 칸을 걸쳐 그립니다.
/// 아이콘은 16x16 스프라이트를 정수 배율로만 키워 픽셀이 깨지지 않게 합니다.
function controls_draw_shortcuts(_menu)
{
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero == noone || room == rm_title || room == rm_market || room == rm_kitchen) return;
    if (_menu.gameplay_input_blocked || _menu.item_book_open || global.minimap.expanded || global.developer.open) return;
    if (!sprite_exists(spr_map_UI) || !sprite_exists(spr_inventory_UI)) return;

    var gui_w = display_get_gui_width();
    var gui_h = display_get_gui_height();
    var scale = min(gui_w / 960, gui_h / 540);
    var icon_scale = max(3, floor(3 * scale));
    var text_scale = max(1, floor(scale));
    var pad = 3 * icon_scale;
    var box = 16 * icon_scale + pad * 2;
    var left = round(14 * scale);

    // 지도가 있는 방에서는 미니맵(과 야생의 지역 리본) 아래에서 시작합니다.
    var top = round(10 * scale);
    var show_map = minimap_room_supported();
    if (show_map)
    {
        var view = minimap_layout();
        var map_bottom = view.top + view.size;
        // 나무 틀 지도는 틀 두께와 아래 리본(지역 이름)만큼 더 내려갑니다.
        if (variable_struct_exists(view, "frame")) map_bottom += view.frame + round(30 * scale);
        top = map_bottom + round(6 * scale) - pad;
    }

    var sprites = [];
    var keys = [];
    if (show_map) { array_push(sprites, spr_map_UI); array_push(keys, "M"); }
    array_push(sprites, spr_inventory_UI);
    array_push(keys, "Tab");

    var old_font = draw_get_font(); var old_colour = draw_get_color(); var old_alpha = draw_get_alpha();
    var old_h = draw_get_halign(); var old_v = draw_get_valign(); var old_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    draw_set_font(_menu.panel_font);
    var pal = wild_map_palette();
    // 키 칸 높이를 기준으로, 한 글자 키(M)는 정사각형, 긴 키(Tab)는 가로로 늘립니다.
    var key_h = (string_height("M") + 6) * text_scale;
    // 이미지 사이 간격(키 칸 포함)은 예전의 절반 정도입니다.
    var row_step = 16 * icon_scale + (pad + key_h div 2 + round(16 * scale)) div 2;

    for (var i = 0; i < array_length(sprites); i++)
    {
        var bx1 = left;
        var by1 = top + i * row_step;

        // 아이콘 (원점이 가운데인 16x16 스프라이트)
        var cx = bx1 + box div 2;
        var cy = by1 + box div 2;
        draw_sprite_ext(sprites[i], 0, cx, cy, icon_scale, icon_scale, 0, c_white, 1);
        var icon_bottom = cy + 8 * icon_scale;

        // 아래쪽 키 칸: 가로 중심선이 아이콘 이미지의 아래 라인에 걸치도록 반쯤 겹칩니다.
        var key_w = max(key_h, (string_width(keys[i]) + 8) * text_scale);
        var kx1 = round(cx - key_w / 2);
        var ky1 = icon_bottom - key_h div 2;
        draw_set_color(pal.ink);
        draw_rectangle(kx1, ky1, kx1 + key_w, ky1 + key_h, false);
        draw_set_color(pal.wood_light);
        draw_rectangle(kx1 + text_scale, ky1 + text_scale, kx1 + key_w - text_scale, ky1 + key_h - text_scale * 2, false);
        draw_set_halign(fa_center);
        draw_set_valign(fa_middle);
        draw_set_color(pal.cream);
        draw_text_transformed(kx1 + key_w / 2, ky1 + (key_h - text_scale) / 2, keys[i], text_scale, text_scale, 0);
    }

    gpu_set_texfilter(old_filter); draw_set_font(old_font); draw_set_color(old_colour);
    draw_set_alpha(old_alpha); draw_set_halign(old_h); draw_set_valign(old_v);
}
