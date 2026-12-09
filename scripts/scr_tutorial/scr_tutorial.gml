/// 야생 튜토리얼: 첫 식당을 열기까지의 과정을 단계별로 안내합니다.
///
/// - 새 게임을 고르면 먼저 "튜토리얼 진행 / 건너뛰기" 창이 뜹니다 (tutorial_choice_*, obj_title_menu Step·Draw GUI).
/// - 진행 중에는 오른쪽 위 지도 아래(식당 안은 오른쪽 위)에 발전과제 창 같은 직사각형 패널이 현재 단계를 보여 줍니다.
///   단계의 지시를 실제로 수행해야(가방·설치 기록·식당 영업 상태를 매 프레임 확인) 다음 단계로 넘어갑니다.
/// - 연출: 오른쪽에서 미끄러져 들어오고, 완료하면 체크 표시가 찍히며 반짝인 뒤 오른쪽으로 빠져나가고 다음 단계가 들어옵니다.
///   아래 진행 바는 전체 진행도를 부드럽게 채웁니다. 마지막 단계(영업 종료)를 마치면 "튜토리얼 완료" 패널이 잠시 보입니다.
/// - 저장: write_progress의 tutorial (enabled, step, finished). 예전 저장(값 없음)은 튜토리얼 없이 이어 합니다.
/// - 단계를 바꾸려면 tutorial_steps()에 항목을, tutorial_check()에 완료 조건을 더하면 됩니다.

#macro TUTORIAL_MOVE_PIXELS 64      // 이동 단계: 이만큼(px) 걸으면 완료 (4칸)
#macro TUTORIAL_BAG_SECONDS 0.8     // 가방 단계: 가방을 이만큼(초) 열어 두면 완료
#macro TUTORIAL_IN_SECONDS 0.45     // 패널이 들어오는 시간
#macro TUTORIAL_DONE_SECONDS 1.35   // 완료 표시를 보여 주는 시간
#macro TUTORIAL_OUT_SECONDS 0.32    // 패널이 빠져나가는 시간
#macro TUTORIAL_FINAL_SECONDS 5.5   // 튜토리얼 완료 패널을 보여 주는 시간

// ---- 단계 ------------------------------------------------------------------------

/// icon: { key: "글자" } 키 모양 / { item: "아이템 id" } 아이템 아이콘(인벤토리 프레임) / { sprite: 스프라이트 } / { coin: true } 골드.
function tutorial_steps()
{
    static steps = [
        { id: "move", title: "주변 둘러보기", icon: { key: "WASD" },
          desc: "WASD 또는 방향키로 이동하세요." },
        { id: "wood", title: "나무 베기", icon: { item: "obj_wood" },
          desc: "나무를 왼쪽 클릭으로 베어 쓰러뜨리고, 떨어진 목재를 주우세요." },
        { id: "bag", title: "가방과 제작 목록", icon: { key: "Tab" },
          desc: "Tab키로 가방을 열고, 가방 왼쪽의 제작 목록을 확인하세요." },
        { id: "stone", title: "돌 캐기", icon: { item: "obj_stone" },
          desc: "바위를 왼쪽 클릭으로 부수어 석재를 얻으세요." },
        { id: "bench_craft", title: "나무 작업대 제작", icon: { item: "obj_wood_crafting_table" },
          desc: "가방의 제작 목록에서 나무 작업대를 만드세요." },
        { id: "bench_place", title: "나무 작업대 설치", icon: { item: "obj_wood_crafting_table" },
          desc: "핫바에서 나무 작업대를 고르고, 놓을 자리를 오른쪽 클릭하세요." },
        { id: "bench_use", title: "나무 작업대 사용", icon: { key: "E" },
          desc: "작업대를 가리키고 E키를 눌러 작업대 제작 목록을 여세요." },
        { id: "berry", title: "그림자베리 채집", icon: { item: "obj_ShadowBerry" },
          desc: "그림자베리 덤불을 왼쪽 클릭해 그림자베리를 채집하세요." },
        { id: "heartbeet", title: "하트비트 수확", icon: { item: "crop_HeartBeet_normal" },
          desc: "흙이나 잔디에 무리 지어 자라는 하트비트를 왼쪽 클릭해 수확하세요." },
        { id: "bowl", title: "나무 그릇 제작", icon: { item: "obj_wooden_bowl" },
          desc: "작업대에서 나무 그릇을 만드세요. 샐러드를 담는 데 씁니다." },
        { id: "blueprint", title: "식당 자리 정하기", icon: { item: "blueprint_restaurant" },
          desc: "핫바에서 식당 설계도를 고르고, 지을 자리를 오른쪽 클릭하세요." },
        { id: "build", title: "식당 건설", icon: { sprite: spr_restaurant },
          desc: "재료를 모은 뒤 건설 구역을 가리키고 E키를 두 번 누르세요. 도마와 조리대는 작업대에서 만듭니다." },
        { id: "enter", title: "식당 입장", icon: { key: "F" },
          desc: "식당 문 앞에서 F키를 눌러 들어가세요." },
        { id: "furnish", title: "손님 자리 마련", icon: { item: "obj_wooden_table" },
          desc: "작업대에서 나무 의자와 나무 테이블을 만들어 식당 안에 설치하세요." },
        { id: "chop", title: "도마에서 자르기", icon: { item: "obj_HeartBeet_chopped" },
          desc: "도마를 가리키고 E키로 연 뒤, 하트비트를 올리고 오른쪽 버튼을 끌어 3번 자르세요." },
        { id: "salad", title: "하트비트 샐러드 조리", icon: { item: "obj_HeartBeet_salad" },
          desc: "조리대를 E키로 열고 나무 그릇과 잘린 하트비트를 올린 뒤 조리 버튼을 누르세요." },
        { id: "menu", title: "메뉴 등록", icon: { sprite: spr_restaurant_UI },
          desc: "M키로 메뉴판을 열고, 그림자베리와 하트비트 샐러드를 메뉴판 칸에 넣어 등록하세요." },
        { id: "open", title: "영업 시작", icon: { sprite: spr_restaurant_door },
          desc: "메뉴판 아래의 영업 시작 버튼을 누르세요." },
        { id: "order", title: "주문 확인", icon: { item: "obj_ShadowBerry" },
          desc: "손님이 자리에 앉으면 머리 위 말풍선에서 주문한 음식을 확인하세요." },
        { id: "serve", title: "음식 전달", icon: { key: "E" },
          desc: "주문한 음식을 핫바에서 골라 든 채 손님 가까이에서 E키를 누르세요." },
        { id: "gold", title: "판매 대금 받기", icon: { coin: true },
          desc: "손님이 식사를 마치면 판매가만큼 골드를 받습니다. 잠시 기다리세요." },
        { id: "close", title: "영업 종료", icon: { sprite: spr_restaurant_UI },
          desc: "M키로 메뉴판을 열고 영업 종료 버튼을 눌러 영업을 마치세요." }
    ];
    return steps;
}

// ---- 상태 ------------------------------------------------------------------------

function tutorial_make(_enabled)
{
    return {
        enabled: _enabled, step: 0, finished: !_enabled,
        // 아래는 저장하지 않는 연출 상태
        phase: "in", t: 0, bar: 0, moved: 0, hold: 0, last_x: undefined, last_y: undefined,
        sub: [], sub_done: 0, sub_pulse: 0, sparks: []
    };
}

function tutorial_state()
{
    if (!variable_global_exists("tutorial") || !is_struct(global.tutorial)) global.tutorial = tutorial_make(false);
    return global.tutorial;
}

/// 새 게임: 튜토리얼을 켜거나(true) 끈 채(false) 처음부터 시작합니다.
function tutorial_reset(_enabled)
{
    global.tutorial = tutorial_make(_enabled);
}

function tutorial_snapshot()
{
    var s = tutorial_state();
    var steps = tutorial_steps();
    // 단계 id도 함께 저장해, 단계가 추가·삭제되어도 같은 단계에서 이어 합니다.
    var step_id = s.step < array_length(steps) ? steps[s.step].id : "";
    return { enabled: s.enabled, step: s.step, step_id: step_id, finished: s.finished };
}

/// 불러오기. 값이 없는 예전 저장은 튜토리얼 없이 이어 합니다.
function tutorial_restore(_saved)
{
    if (!is_struct(_saved)) { tutorial_reset(false); return; }
    var enabled = variable_struct_get(_saved, "enabled") == true;
    var finished = variable_struct_get(_saved, "finished") == true;
    var s = tutorial_make(enabled);
    var step = variable_struct_get(_saved, "step");
    s.step = is_numeric(step) ? clamp(floor(step), 0, array_length(tutorial_steps())) : 0;
    var step_id = variable_struct_get(_saved, "step_id");
    if (is_string(step_id))
    {
        var steps = tutorial_steps();
        for (var i = 0; i < array_length(steps); i++) if (steps[i].id == step_id) { s.step = i; break; }
    }
    s.finished = finished || !enabled || s.step >= array_length(tutorial_steps());
    // 이미 끝난 튜토리얼은 불러올 때 완료 패널을 다시 보여 주지 않습니다.
    s.phase = s.finished ? "gone" : "in";
    s.bar = s.step / array_length(tutorial_steps());
    global.tutorial = s;
}

// ---- 완료 조건 -------------------------------------------------------------------

/// 가방(핫바 포함)과 마우스로 집은 아이템에 있는 개수.
function tutorial_count(_hero, _id)
{
    var total = crafting_count(_id);
    if (_hero != noone && variable_instance_exists(_hero, "inventory_held_stack") && is_struct(_hero.inventory_held_stack)
        && _hero.inventory_held_stack.id == _id) total += _hero.inventory_held_stack.quantity;
    return total;
}

/// 설치된 아이템 기록 수. _inside이면 식당 안에 놓인 것만 셉니다.
function tutorial_placed_count(_item_id, _inside)
{
    var records = placeable_records();
    var total = 0;
    for (var i = 0; i < array_length(records); i++)
    {
        var r = records[i];
        if (!is_struct(r) || r.item_id != _item_id) continue;
        if (_inside && string_pos("rm_restaurant_inside", r.room_name) != 1) continue;
        total++;
    }
    return total;
}

/// 식당 설계도 구역: _built이면 건설까지 마친 것만.
function tutorial_restaurant_area(_built)
{
    var areas = building_areas();
    for (var i = 0; i < array_length(areas); i++)
    {
        var a = areas[i];
        if (!is_struct(a) || a.blueprint_id != "restaurant") continue;
        if (!_built || (variable_struct_exists(a, "built") && a.built)) return true;
    }
    return false;
}

/// 어느 식당이든 메뉴판에 이 메뉴가 올라 있으면 true.
function tutorial_menu_registered(_menu_id)
{
    var areas = building_areas();
    for (var i = 0; i < array_length(areas); i++)
    {
        var a = areas[i];
        if (!is_struct(a) || !variable_struct_exists(a, "menu") || !is_array(a.menu)) continue;
        for (var k = 0; k < array_length(a.menu); k++) if (a.menu[k] == _menu_id) return true;
    }
    if (variable_global_exists("restaurant_menu_loose") && is_array(global.restaurant_menu_loose))
        for (var k = 0; k < array_length(global.restaurant_menu_loose); k++)
            if (global.restaurant_menu_loose[k] == _menu_id) return true;
    return false;
}

/// 손님 중 이 상태인 사람이 있으면 true.
function tutorial_customer_in(_states)
{
    if (!instance_exists(obj_restaurant_customer)) return false;
    var found = false;
    with (obj_restaurant_customer)
    {
        if (kind != "customer") continue;
        for (var i = 0; i < array_length(_states); i++) if (state == _states[i]) found = true;
    }
    return found;
}

/// 잘린 하트비트 이후 단계까지 온 개수 (잘린 하트비트 + 하트비트 샐러드, 메뉴에 등록했으면 1 이상).
function tutorial_salad_progress(_hero)
{
    var total = tutorial_count(_hero, "obj_HeartBeet_chopped") + tutorial_count(_hero, "obj_HeartBeet_chopped_quality_high")
        + tutorial_count(_hero, "obj_HeartBeet_salad") + tutorial_count(_hero, "obj_HeartBeet_salad_quality_high");
    if (tutorial_menu_registered("obj_HeartBeet_salad")) total += 1;
    return total;
}

function tutorial_sub(_label, _have, _need)
{
    return { label: _label, have: min(_have, _need), need: _need };
}

/// 단계 완료 여부와 보조 진행도(sub: 재료 개수 등)를 돌려줍니다.
function tutorial_check(_id, _hero, _s, _dt)
{
    var done = false;
    var sub = [];
    var service = restaurant_service();
    switch (_id)
    {
        case "move":
            sub = [tutorial_sub("이동", floor(_s.moved / BUILD_TILE), TUTORIAL_MOVE_PIXELS div BUILD_TILE)];
            done = _s.moved >= TUTORIAL_MOVE_PIXELS;
            break;
        case "wood":
            done = tutorial_count(_hero, "obj_wood") >= 1;
            break;
        case "bag":
            if (_hero.inventory_open && !crafting_station_open(_hero)) _s.hold += _dt;
            done = _s.hold >= TUTORIAL_BAG_SECONDS;
            break;
        case "stone":
            done = tutorial_count(_hero, "obj_stone") >= 1;
            break;
        case "bench_craft":
            var bench_have = tutorial_count(_hero, "obj_wood_crafting_table") + tutorial_placed_count("obj_wood_crafting_table", false);
            done = bench_have >= 1;
            if (!done) sub = [tutorial_sub("목재", tutorial_count(_hero, "obj_wood"), 15), tutorial_sub("석재", tutorial_count(_hero, "obj_stone"), 5)];
            break;
        case "bench_place":
            done = tutorial_placed_count("obj_wood_crafting_table", false) >= 1;
            break;
        case "bench_use":
            done = crafting_station_open(_hero);
            break;
        case "berry":
            done = tutorial_count(_hero, "obj_ShadowBerry") + tutorial_count(_hero, "obj_ShadowBerry_quality_high") >= 1;
            break;
        case "blueprint":
            done = tutorial_restaurant_area(false);
            break;
        case "build":
            done = tutorial_restaurant_area(true);
            if (!done)
            {
                // 설계도 재료 (scr_building building_blueprints)를 그대로 보여 줍니다.
                var blueprint = building_blueprint("restaurant");
                var names = { obj_wood: "목재", obj_stone: "석재", obj_wood_board: "나무 도마", obj_cooking_table: "조리대" };
                if (!is_undefined(blueprint))
                    for (var i = 0; i < array_length(blueprint.materials); i++)
                    {
                        var m = blueprint.materials[i];
                        var label = variable_struct_exists(names, m.id) ? names[$ m.id] : m.id;
                        array_push(sub, tutorial_sub(label, tutorial_count(_hero, m.id), m.count));
                    }
            }
            break;
        case "enter":
            done = restaurant_inside_room();
            break;
        case "furnish":
            var chairs = tutorial_placed_count("obj_wooden_chair", true);
            var tables = tutorial_placed_count("obj_wooden_table", true);
            sub = [tutorial_sub("의자", chairs, 1), tutorial_sub("테이블", tables, 1)];
            done = chairs >= 1 && tables >= 1;
            break;
        case "heartbeet":
            done = tutorial_count(_hero, "crop_HeartBeet_normal") + tutorial_count(_hero, "crop_HeartBeet_high")
                + tutorial_salad_progress(_hero) >= 1;
            break;
        case "bowl":
            done = tutorial_count(_hero, "obj_wooden_bowl") + tutorial_count(_hero, "obj_wooden_dish")
                + tutorial_salad_progress(_hero) >= 1;
            break;
        case "chop":
            done = tutorial_salad_progress(_hero) >= 1;
            break;
        case "salad":
            done = tutorial_count(_hero, "obj_HeartBeet_salad") + tutorial_count(_hero, "obj_HeartBeet_salad_quality_high") >= 1
                || tutorial_menu_registered("obj_HeartBeet_salad");
            break;
        case "menu":
            var berry_on = tutorial_menu_registered("obj_ShadowBerry");
            var salad_on = tutorial_menu_registered("obj_HeartBeet_salad");
            sub = [tutorial_sub("그림자베리", berry_on ? 1 : 0, 1), tutorial_sub("하트비트 샐러드", salad_on ? 1 : 0, 1)];
            done = berry_on && salad_on;
            break;
        case "open":
            done = restaurant_inside_room() && service.open;
            break;
        case "order":
            done = tutorial_customer_in(["wait", "eat"]) || service.stats.sold >= 1;
            break;
        case "serve":
            done = tutorial_customer_in(["eat"]) || service.stats.sold >= 1;
            break;
        case "gold":
            done = service.stats.sold >= 1;
            break;
        case "close":
            done = !service.open;
            break;
    }
    return { done: done, sub: sub };
}

// ---- 진행 (obj_title_menu Step, 게임이 진행 중일 때만) ------------------------------

function tutorial_step(_menu)
{
    var s = tutorial_state();
    if (!s.enabled || s.phase == "gone" || room == rm_title) return;
    if (room == rm_survival && wild_world_loading()) return;
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero == noone) return;
    var dt = ui_dt();

    // 걸은 거리: 방을 옮기거나 순간 이동한 큰 차이는 빼고 셉니다.
    if (is_undefined(s.last_x)) { s.last_x = hero.x; s.last_y = hero.y; }
    var moved = point_distance(s.last_x, s.last_y, hero.x, hero.y);
    if (moved < 24) s.moved += moved;
    s.last_x = hero.x;
    s.last_y = hero.y;

    if (s.finished)
    {
        if (s.phase == "final")
        {
            s.t += dt;
            if (s.t >= TUTORIAL_FINAL_SECONDS) { s.phase = "final_out"; s.t = 0; }
        }
        else if (s.phase == "final_out")
        {
            s.t += dt / TUTORIAL_OUT_SECONDS;
            if (s.t >= 1) s.phase = "gone";
        }
        return;
    }

    var steps = tutorial_steps();
    var def = steps[s.step];
    var info = tutorial_check(def.id, hero, s, dt);
    // 보조 진행도가 늘면 살짝 튀게 합니다.
    var sub_total = 0;
    for (var i = 0; i < array_length(info.sub); i++) sub_total += info.sub[i].have;
    if (sub_total > s.sub_done && s.phase == "show") s.sub_pulse = 1;
    s.sub_done = sub_total;
    s.sub = info.sub;

    switch (s.phase)
    {
        case "in":
            s.t += dt / TUTORIAL_IN_SECONDS;
            if (s.t >= 1) { s.phase = "show"; s.t = 0; }
            break;
        case "show":
            if (info.done)
            {
                s.phase = "done";
                s.t = 0;
                s.sub = [];
                sfx_play(snd_pickup_item, 0.04);
                tutorial_spawn_sparks(s, 14);
            }
            break;
        case "done":
            s.t += dt;
            if (s.t >= TUTORIAL_DONE_SECONDS) { s.phase = "out"; s.t = 0; }
            break;
        case "out":
            s.t += dt / TUTORIAL_OUT_SECONDS;
            if (s.t >= 1)
            {
                s.step += 1;
                s.t = 0;
                s.moved = 0;
                s.hold = 0;
                s.sub = [];
                s.sub_done = 0;
                if (s.step >= array_length(steps))
                {
                    s.finished = true;
                    s.phase = "final";
                    sfx_play(snd_build, 0.02);
                    tutorial_spawn_sparks(s, 28);
                }
                else s.phase = "in";
            }
            break;
    }
}

/// 패널 둘레에서 튀어나오는 금빛 반짝이 (패널 왼쪽 위 기준 비율 좌표).
function tutorial_spawn_sparks(_s, _count)
{
    var colours = [make_color_rgb(255, 226, 120), make_color_rgb(255, 248, 210), make_color_rgb(150, 230, 120)];
    for (var i = 0; i < _count; i++)
    {
        var angle = random(360);
        var speed_px = random_range(30, 90);
        array_push(_s.sparks, {
            u: random_range(0.05, 0.4), v: random_range(0.1, 0.9),
            x: 0, y: 0, vx: lengthdir_x(speed_px, angle), vy: lengthdir_y(speed_px, angle) - 20,
            life: random_range(0.5, 0.95), max_life: 0.95, colour: colours[irandom(array_length(colours) - 1)]
        });
    }
}

// ---- 그리기 (obj_title_menu Draw GUI End) -----------------------------------------

/// 패널 오른쪽 끝과 위쪽: 야생은 지도(와 지역 리본) 바로 아래, 그 밖(식당 안)은 오른쪽 위.
function tutorial_anchor(_menu, _hero, _scale)
{
    var gui_w = display_get_gui_width();
    var right = gui_w - round(14 * _scale);
    var top = round(14 * _scale);
    if (minimap_room_supported() && !global.minimap.expanded)
    {
        var view = wild_map_layout();
        var text_scale = max(1, floor(view.scale));
        var ribbon_h = round(string_height("가") * text_scale / 2 + 3 * text_scale);
        top = view.top + view.h + view.frame + round(10 * view.scale) + ribbon_h + round(10 * view.scale);
        right = view.left + view.w + view.frame;
        // F3 좌표 표시가 켜져 있으면 그 아래로 (scr_wild_veins)
        if (wild_debug_state().coords)
        {
            var lines = wild_debug_lines(_hero);
            top += array_length(lines) * (string_height("가") * text_scale + round(6 * view.scale) + round(3 * view.scale));
        }
    }
    return { right: right, top: top };
}

/// 키 모양 칸 (글자 가운데 정렬).
function tutorial_draw_key(_cx, _cy, _text, _ts, _pal, _alpha)
{
    var w = max(string_height("M") + 6, string_width(_text) + 8) * _ts;
    var h = (string_height("M") + 6) * _ts;
    var x1 = round(_cx - w / 2);
    var y1 = round(_cy - h / 2);
    draw_set_alpha(_alpha);
    draw_set_color(_pal.ink);
    draw_rectangle(x1, y1, x1 + w, y1 + h, false);
    draw_set_color(_pal.wood_light);
    draw_rectangle(x1 + _ts, y1 + _ts, x1 + w - _ts, y1 + h - _ts * 2, false);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    draw_set_color(_pal.cream);
    draw_text_transformed(x1 + w / 2, y1 + (h - _ts) / 2, _text, _ts, _ts, 0);
    draw_set_alpha(1);
}

/// 단계 아이콘을 (_cx,_cy) 가운데 _size 칸 안에 그립니다.
function tutorial_draw_icon(_icon, _cx, _cy, _size, _ts, _pal, _alpha)
{
    if (variable_struct_exists(_icon, "key"))
    {
        var key_ts = _ts;
        if ((string_width(_icon.key) + 8) * key_ts > _size * 1.15) key_ts = max(1, key_ts - 1);
        tutorial_draw_key(_cx, _cy, _icon.key, key_ts, _pal, _alpha);
        return;
    }
    if (variable_struct_exists(_icon, "item"))
    {
        ui_draw_item_icon(inventory_get_item(_icon.item), _cx, _cy, _size, _alpha);
        return;
    }
    if (variable_struct_exists(_icon, "sprite") && sprite_exists(_icon.sprite))
    {
        var spr = _icon.sprite;
        var source = max(sprite_get_width(spr), sprite_get_height(spr));
        var k = _size / max(1, source);
        if (k >= 1) k = floor(k);
        var w = sprite_get_width(spr) * k;
        var h = sprite_get_height(spr) * k;
        var previous = ui_smooth_begin(k);
        draw_sprite_stretched_ext(spr, 0, round(_cx - w / 2), round(_cy - h / 2), w, h, c_white, _alpha);
        ui_smooth_end(previous);
        return;
    }
    if (variable_struct_exists(_icon, "coin"))
    {
        // 골드: 금화 두 닢
        var r = _size * 0.3;
        for (var i = 0; i < 2; i++)
        {
            var ox = _cx + (i == 0 ? -r * 0.45 : r * 0.45);
            var oy = _cy + (i == 0 ? r * 0.3 : -r * 0.3);
            draw_set_alpha(_alpha);
            draw_set_color(_pal.ink);
            draw_circle(ox, oy, r + _ts, false);
            draw_set_color(_pal.gold_dark);
            draw_circle(ox, oy, r, false);
            draw_set_color(_pal.gold);
            draw_circle(ox - _ts * 0.5, oy - _ts * 0.5, r - _ts, false);
            draw_set_color(make_color_rgb(255, 238, 170));
            draw_rectangle(ox - _ts, oy - r * 0.5, ox, oy + r * 0.3, false);
        }
        draw_set_alpha(1);
    }
}

/// 체크 표시 (굵은 선, 테두리 포함). _k: 0..1+ 크기.
function tutorial_draw_check(_cx, _cy, _size, _k, _alpha)
{
    if (_k <= 0) return;
    var s = _size * _k;
    var ax = _cx - s * 0.42, ay = _cy + s * 0.02;
    var bx = _cx - s * 0.12, by = _cy + s * 0.32;
    var cx2 = _cx + s * 0.44, cy2 = _cy - s * 0.36;
    var w = max(2, s * 0.2);
    draw_set_alpha(_alpha);
    draw_set_color(make_color_rgb(20, 15, 12));
    draw_line_width(ax, ay, bx, by, w + 4);
    draw_line_width(bx, by, cx2, cy2, w + 4);
    draw_circle(bx, by, (w + 4) / 2, false);
    draw_set_color(make_color_rgb(126, 222, 110));
    draw_line_width(ax, ay, bx, by, w);
    draw_line_width(bx, by, cx2, cy2, w);
    draw_circle(bx, by, w / 2, false);
    draw_set_alpha(1);
}

function tutorial_draw(_menu)
{
    var s = tutorial_state();
    if (!s.enabled || s.phase == "gone" || room == rm_title) return;
    if (_menu.menu_page != TitleMenuPage.Playing || global.minimap.expanded) return;
    if (room == rm_survival && wild_world_loading()) return;
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero == noone) return;
    var steps = tutorial_steps();
    var count = array_length(steps);
    var final_panel = s.finished;
    if (!final_panel && s.step >= count) return;

    var old_font = draw_get_font(); var old_colour = draw_get_color(); var old_alpha = draw_get_alpha();
    var old_h = draw_get_halign(); var old_v = draw_get_valign(); var old_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    draw_set_font(_menu.panel_font);

    var pal = wild_map_palette();
    var sc = min(display_get_gui_width() / 960, display_get_gui_height() / 540);
    var ts = max(1, floor(sc));
    var px = max(1, round(sc));
    var anchor = tutorial_anchor(_menu, hero, sc);
    var dt = ui_dt();

    // ---- 내용 ----
    var def = final_panel ? undefined : steps[s.step];
    var header = final_panel ? "튜토리얼 완료!" : "튜토리얼  " + string(s.step + 1) + " / " + string(count);
    var title = final_panel ? "첫 영업을 마쳤습니다" : def.title;
    var desc = final_panel ? "모든 튜토리얼을 마쳤습니다. 이제 자유롭게 모험을 이어 가세요." : def.desc;
    var done_state = !final_panel && (s.phase == "done" || s.phase == "out");

    // ---- 크기 ----
    var W = round(232 * sc);
    var pad = round(7 * sc);
    var icon_box = round(30 * sc);
    var line_h = string_height("가") * ts;
    var text_x_off = pad * 2 + icon_box;
    var desc_h = string_height_ext(desc, -1, (W - pad * 2) / ts) * ts;
    var head_h = line_h * 2 + round(3 * sc);
    var top_block = max(icon_box, head_h);
    // 보조 진행도 칩 (줄 바꿈)
    var chips = [];
    var chip_h = line_h + round(4 * sc);
    var chip_gap = round(4 * sc);
    var chip_rows = 0;
    if (!final_panel && array_length(s.sub) > 0)
    {
        var cx_run = 0;
        chip_rows = 1;
        for (var i = 0; i < array_length(s.sub); i++)
        {
            var sub = s.sub[i];
            var complete = sub.have >= sub.need;
            var label = sub.label + " " + string(sub.have) + "/" + string(sub.need);
            var cw = string_width(label) * ts + round(10 * sc) + (complete ? round(9 * sc) : 0);
            if (cx_run > 0 && cx_run + cw > W - pad * 2) { cx_run = 0; chip_rows++; }
            array_push(chips, { label: label, w: cw, ox: cx_run, row: chip_rows - 1, complete: complete });
            cx_run += cw + chip_gap;
        }
    }
    var chips_h = chip_rows > 0 ? chip_rows * chip_h + (chip_rows - 1) * chip_gap + round(5 * sc) : 0;
    var bar_h = max(3, round(4 * sc));
    var H = pad + top_block + round(4 * sc) + desc_h + chips_h + round(7 * sc) + bar_h + pad;

    // ---- 들어오기 / 빠져나가기 ----
    var slide = 0;
    var alpha = 1;
    var travel = W + round(24 * sc);
    if (s.phase == "in")
    {
        slide = (1 - ui_ease_out_back(s.t, 1.1)) * travel;
        alpha = clamp(s.t * 2.5, 0, 1);
    }
    else if (s.phase == "out" || s.phase == "final_out")
    {
        slide = power(clamp(s.t, 0, 1), 2) * travel;
        alpha = 1 - clamp(s.t, 0, 1) * 0.6;
    }
    else if (s.phase == "final")
    {
        var k_in = clamp(s.t / TUTORIAL_IN_SECONDS, 0, 1);
        slide = (1 - ui_ease_out_back(k_in, 1.1)) * travel;
        alpha = clamp(k_in * 2.5, 0, 1);
    }
    var x1 = round(anchor.right - W + slide);
    var y1 = anchor.top;
    var x2 = x1 + W;
    var y2 = y1 + H;

    // ---- 판 ----
    draw_set_alpha(0.4 * alpha);
    draw_set_color(c_black);
    draw_rectangle(x1 + px * 2, y1 + px * 3, x2 + px * 2, y2 + px * 3, false);
    draw_set_alpha(alpha);
    draw_set_color(pal.ink);
    draw_rectangle(x1 - px, y1 - px, x2 + px, y2 + px, false);
    draw_set_color(pal.wood_dark);
    draw_rectangle(x1, y1, x2, y2, false);
    draw_set_color(pal.wood);
    draw_rectangle(x1 + px, y1 + px, x2 - px, y2 - px, false);
    draw_set_color(pal.wood_light);
    draw_rectangle(x1 + px, y1 + px, x2 - px, y1 + px * 2, false);
    // 테두리: 진행 중에는 금테가 은은하게 숨쉬고, 완료하면 연두빛으로 밝아집니다.
    var glow = 0.5 + 0.5 * ui_wave(2.2);
    var border = done_state || final_panel ? merge_colour(pal.gold, make_color_rgb(150, 230, 120), 0.55)
        : merge_colour(pal.gold_dark, pal.gold, glow);
    draw_set_color(border);
    draw_rectangle(x1 + px * 3, y1 + px * 3, x2 - px * 3, y2 - px * 3, true);

    // 완료 순간의 번쩍임
    var flash = 0;
    if (done_state && s.phase == "done") flash = 1 - clamp(s.t / 0.45, 0, 1);
    if (s.phase == "final") flash = 1 - clamp((s.t - TUTORIAL_IN_SECONDS * 0.6) / 0.5, 0, 1);
    if (flash > 0)
    {
        gpu_set_blendmode(bm_add);
        draw_set_alpha(alpha * flash * 0.45);
        draw_set_color(make_color_rgb(255, 220, 140));
        draw_rectangle(x1, y1, x2, y2, false);
        gpu_set_blendmode(bm_normal);
        draw_set_alpha(alpha);
    }

    // ---- 아이콘 칸 ----
    var ix1 = x1 + pad;
    var iy1 = y1 + pad + max(0, (top_block - icon_box) div 2);
    draw_set_color(pal.ink);
    draw_rectangle(ix1 - px, iy1 - px, ix1 + icon_box + px, iy1 + icon_box + px, false);
    draw_set_color(make_color_rgb(52, 36, 26));
    draw_rectangle(ix1, iy1, ix1 + icon_box, iy1 + icon_box, false);
    draw_set_color(done_state || final_panel ? make_color_rgb(110, 170, 90) : pal.gold_dark);
    draw_rectangle(ix1 + px, iy1 + px, ix1 + icon_box - px, iy1 + icon_box - px, true);
    var icx = ix1 + icon_box / 2;
    var icy = iy1 + icon_box / 2;
    var bob = (s.phase == "show") ? round(ui_wave(1.6) * sc * 0.8) : 0;
    if (final_panel)
    {
        // 완료 패널: 큰 체크
        var fk = ui_ease_out_back(clamp((s.t - 0.15) / 0.4, 0, 1), 2.4);
        tutorial_draw_check(icx, icy, icon_box * 0.85, fk, alpha);
    }
    else
    {
        var icon_alpha = done_state ? alpha * 0.55 : alpha;
        tutorial_draw_icon(def.icon, icx, icy + bob, round(icon_box * 0.72), ts, pal, icon_alpha);
        if (done_state)
        {
            var ck = s.phase == "done" ? ui_ease_out_back(clamp(s.t / 0.32, 0, 1), 2.6) : 1;
            tutorial_draw_check(icx, icy, icon_box * 0.8, ck, alpha);
        }
    }

    // ---- 글자 ----
    var tx = x1 + text_x_off;
    var ty = y1 + pad + max(0, (top_block - head_h) div 2);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    var header_colour = final_panel ? make_color_rgb(255, 226, 120) : pal.gold;
    var header_text = header;
    if (done_state) { header_text = "과제 완료!"; header_colour = make_color_rgb(150, 230, 120); }
    tutorial_text(tx, ty, header_text, ts, header_colour, alpha);
    // 오른쪽 위: 남은 단계 점 (완료한 단계는 채움)
    if (!final_panel)
    {
        var dot = max(2, round(2 * sc));
        var dot_gap = dot * 2 + max(1, round(sc));
        var dots_right = x2 - pad;
        var shown_steps = min(count, 6);
        var first = clamp(s.step - 2, 0, count - shown_steps);
        for (var d = 0; d < shown_steps; d++)
        {
            var index = first + d;
            var dx = dots_right - (shown_steps - 1 - d) * dot_gap - dot;
            var dy = ty + line_h / 2;
            var filled = index < s.step || (index == s.step && done_state);
            draw_set_alpha(alpha);
            draw_set_color(pal.ink);
            draw_rectangle(dx - dot - px, dy - dot - px, dx + dot + px, dy + dot + px, false);
            draw_set_color(filled ? make_color_rgb(150, 230, 120) : (index == s.step ? pal.gold : pal.wood_light));
            draw_rectangle(dx - dot, dy - dot, dx + dot, dy + dot, false);
        }
    }
    var title_colour = done_state ? make_color_rgb(205, 240, 190) : pal.cream;
    tutorial_text(tx, ty + line_h + round(3 * sc), title, ts, title_colour, alpha);

    var dy_text = y1 + pad + top_block + round(4 * sc);
    draw_set_alpha(alpha * (done_state ? 0.65 : 1));
    draw_set_color(make_color_rgb(214, 194, 158));
    draw_text_ext_transformed(x1 + pad, dy_text, desc, -1, (W - pad * 2) / ts, ts, ts, 0);
    draw_set_alpha(1);

    // ---- 보조 진행도 칩 ----
    if (array_length(chips) > 0)
    {
        s.sub_pulse = max(0, s.sub_pulse - dt * 3);
        var cy0 = dy_text + desc_h + round(5 * sc);
        for (var i = 0; i < array_length(chips); i++)
        {
            var chip = chips[i];
            var cx1 = x1 + pad + chip.ox;
            var cy1 = cy0 + chip.row * (chip_h + chip_gap);
            draw_set_alpha(alpha);
            draw_set_color(pal.ink);
            draw_rectangle(cx1, cy1, cx1 + chip.w, cy1 + chip_h, false);
            draw_set_color(chip.complete ? make_color_rgb(46, 74, 40) : make_color_rgb(58, 40, 28));
            draw_rectangle(cx1 + px, cy1 + px, cx1 + chip.w - px, cy1 + chip_h - px, false);
            var label_x = cx1 + round(5 * sc);
            if (chip.complete)
            {
                tutorial_draw_check(label_x + round(3 * sc), cy1 + chip_h / 2, round(8 * sc), 1, alpha);
                label_x += round(9 * sc);
            }
            var chip_colour = chip.complete ? make_color_rgb(170, 235, 150) : pal.cream;
            if (!chip.complete && s.sub_pulse > 0) chip_colour = merge_colour(pal.cream, make_color_rgb(255, 226, 120), s.sub_pulse);
            tutorial_text(label_x, cy1 + round(2 * sc), chip.label, ts, chip_colour, alpha);
        }
    }

    // ---- 전체 진행 바 ----
    var target = final_panel ? 1 : (s.step + (done_state ? 1 : 0)) / count;
    s.bar = ui_approach(s.bar, target, 6);
    var bx1 = x1 + pad;
    var bx2 = x2 - pad;
    var by2 = y2 - pad;
    var by1 = by2 - bar_h;
    draw_set_alpha(alpha);
    draw_set_color(pal.ink);
    draw_rectangle(bx1 - px, by1 - px, bx2 + px, by2 + px, false);
    draw_set_color(make_color_rgb(44, 30, 22));
    draw_rectangle(bx1, by1, bx2, by2, false);
    var fill_x = bx1 + (bx2 - bx1) * clamp(s.bar, 0, 1);
    if (fill_x > bx1 + 1)
    {
        draw_set_color(done_state || final_panel ? make_color_rgb(120, 200, 100) : pal.gold);
        draw_rectangle(bx1, by1, fill_x, by2, false);
        draw_set_color(make_color_rgb(255, 240, 190));
        draw_rectangle(bx1, by1, fill_x, by1 + max(0, bar_h div 3 - 1), false);
        // 바 위를 지나가는 반짝임
        var sweep = (current_time / 1400) mod 1;
        var sx = bx1 + (fill_x - bx1) * sweep;
        draw_set_alpha(alpha * 0.55 * (1 - abs(sweep - 0.5) * 2));
        draw_set_color(c_white);
        draw_rectangle(sx - round(3 * sc), by1, sx + round(3 * sc), by2, false);
        draw_set_alpha(alpha);
    }

    // ---- 반짝이 ----
    for (var i = array_length(s.sparks) - 1; i >= 0; i--)
    {
        var p = s.sparks[i];
        p.life -= dt;
        if (p.life <= 0) { array_delete(s.sparks, i, 1); continue; }
        p.x += p.vx * dt * sc;
        p.y += p.vy * dt * sc;
        p.vy += 120 * dt;
        var size = max(1, round(1.5 * sc * clamp(p.life / 0.4, 0, 1)));
        var spx = x1 + W * p.u + p.x;
        var spy = y1 + H * p.v + p.y;
        draw_set_alpha(alpha * clamp(p.life / 0.35, 0, 1));
        draw_set_color(p.colour);
        draw_rectangle(spx - size, spy - size, spx + size, spy + size, false);
    }

    gpu_set_texfilter(old_filter); draw_set_font(old_font); draw_set_color(old_colour);
    draw_set_alpha(old_alpha); draw_set_halign(old_h); draw_set_valign(old_v);
}

/// 그림자 있는 글자 한 줄.
function tutorial_text(_x, _y, _text, _ts, _colour, _alpha)
{
    draw_set_alpha(_alpha);
    draw_set_color(make_color_rgb(20, 15, 12));
    draw_text_transformed(_x + _ts, _y + _ts, _text, _ts, _ts, 0);
    draw_set_color(_colour);
    draw_text_transformed(_x, _y, _text, _ts, _ts, 0);
    draw_set_alpha(1);
}

// ---- 새 게임: 튜토리얼 진행 / 건너뛰기 선택 창 ------------------------------------

function tutorial_choice()
{
    if (!variable_global_exists("tutorial_choice_state") || !is_struct(global.tutorial_choice_state))
        global.tutorial_choice_state = { open: false, anim: 0, focus: 0, hover: [0, 0], mouse_x: -1, mouse_y: -1 };
    return global.tutorial_choice_state;
}

function tutorial_choice_open(_menu)
{
    var c = tutorial_choice();
    c.open = true;
    c.anim = 0;
    c.focus = 0;
    c.hover = [0, 0];
    c.mouse_x = device_mouse_x_to_gui(0);
    c.mouse_y = device_mouse_y_to_gui(0);
    _menu.hovered_button = -1;
    sfx_play(snd_inventory_open);
}

/// 창과 버튼 위치 (GUI 좌표, 애니메이션 없이). 그리기와 클릭 판정이 같은 값을 씁니다.
function tutorial_choice_layout()
{
    var sc = min(display_get_gui_width() / 960, display_get_gui_height() / 540);
    var w = round(330 * sc);
    var h = round(162 * sc);
    var x1 = round((display_get_gui_width() - w) / 2);
    var y1 = round((display_get_gui_height() - h) / 2);
    var bw = round(128 * sc);
    var bh = round(26 * sc);
    var gap = round(14 * sc);
    var by = y1 + h - round(46 * sc);
    var bx = round(display_get_gui_width() / 2 - bw - gap / 2);
    return {
        sc: sc, x1: x1, y1: y1, x2: x1 + w, y2: y1 + h, w: w, h: h,
        buttons: [[bx, by, bx + bw, by + bh], [bx + bw + gap, by, bx + bw * 2 + gap, by + bh]]
    };
}

/// 새 게임 시작 (원래 타이틀 메뉴 "새 게임" 버튼이 하던 일 + 튜토리얼 설정).
function tutorial_start_new_game(_menu, _tutorial)
{
    with (_menu)
    {
        current_save_name = "";
        play_time_ms = 0;
        game_minutes = 6 * 60;
        player_stats_reset();
        inventory_reset();
        // A new game starts in the wild with an empty bag (no farm starter tools).
        global.inventory_slots = array_create(array_length(global.inventory_slots), undefined);
        // 새 게임 지급품: 식당 설계도 1장 (scr_building).
        building_reset();
        building_grant_starter_blueprints();
        wild_world_reset();
        tutorial_reset(_tutorial);
        // Show the loading screen for a frame first; loading the big wild room takes a moment.
        wild_loading_goto = 2;
    }
}

/// obj_title_menu Step: 창이 열려 있으면 입력을 받고 true (타이틀 버튼은 쉬게 합니다).
function tutorial_choice_step(_menu)
{
    var c = tutorial_choice();
    if (!c.open) return false;
    if (room != rm_title || _menu.menu_page != TitleMenuPage.Title) { c.open = false; return false; }
    var layout = tutorial_choice_layout();
    var mx = device_mouse_x_to_gui(0);
    var my = device_mouse_y_to_gui(0);
    var mouse_moved = mx != c.mouse_x || my != c.mouse_y;
    c.mouse_x = mx;
    c.mouse_y = my;
    var over = -1;
    for (var b = 0; b < 2; b++)
    {
        var r = layout.buttons[b];
        if (point_in_rectangle(mx, my, r[0], r[1], r[2], r[3])) over = b;
    }
    if (over != -1 && mouse_moved) c.focus = over;
    var move = (keyboard_check_pressed(vk_right) || keyboard_check_pressed(ord("D")))
        - (keyboard_check_pressed(vk_left) || keyboard_check_pressed(ord("A")));
    if (move != 0) c.focus = clamp(c.focus + move, 0, 1);

    if (keyboard_check_pressed(vk_escape))
    {
        c.open = false;
        sfx_play(snd_inventory_close);
        return true;
    }
    // 창이 떠오르는 동안의 클릭은 받지 않습니다.
    if (c.anim < 0.5) return true;
    var choice = -1;
    if (keyboard_check_pressed(vk_enter) || keyboard_check_pressed(vk_space)) choice = c.focus;
    if (mouse_check_button_pressed(mb_left) && over != -1) choice = over;
    if (choice == -1) return true;
    c.open = false;
    sfx_play(snd_pickup_item, 0.03);
    tutorial_start_new_game(_menu, choice == 0);
    return true;
}

/// obj_title_menu Draw GUI End (타이틀에서만).
function tutorial_choice_draw(_menu)
{
    var c = tutorial_choice();
    if (!c.open || room != rm_title) return;
    c.anim = ui_tween_toward(c.anim, 1, 0.3);
    var layout = tutorial_choice_layout();
    var sc = layout.sc;
    var ts = max(1, floor(sc));
    var pal = wild_map_palette();

    var old_font = draw_get_font(); var old_colour = draw_get_color(); var old_alpha = draw_get_alpha();
    var old_h = draw_get_halign(); var old_v = draw_get_valign(); var old_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    draw_set_font(_menu.panel_font);

    ui_draw_dim(0.6 * ui_ease_out_cubic(c.anim));
    var pop = ui_ease_out_back(c.anim, 1.6);
    ui_transform_begin(display_get_gui_width() / 2, display_get_gui_height() / 2, lerp(0.82, 1, pop), 0,
        (1 - ui_ease_out_cubic(c.anim)) * 24 * sc);
    draw_set_alpha(1);

    var frame = max(4, round(7 * sc));
    wild_map_draw_frame(layout.x1, layout.y1, layout.x2, layout.y2, frame);
    draw_set_color(pal.wood_dark);
    draw_rectangle(layout.x1, layout.y1, layout.x2, layout.y2, false);
    draw_set_color(pal.ink);
    draw_rectangle(layout.x1 - 1, layout.y1 - 1, layout.x2 + 1, layout.y2 + 1, true);
    wild_map_draw_ribbon((layout.x1 + layout.x2) / 2, layout.y1 - frame, "튜토리얼", ts);

    var cx = (layout.x1 + layout.x2) / 2;
    draw_set_halign(fa_center);
    draw_set_valign(fa_top);
    var question = "튜토리얼을 진행하시겠습니까?";
    var q_scale = ts * ui_fit_scale(question, layout.w - 24 * sc, 1);
    var line_h = string_height("가") * ts;
    var qy = layout.y1 + round(22 * sc);
    draw_set_color(pal.ink);
    ui_draw_text_smooth(cx + ts, qy + ts, question, q_scale, q_scale, 0);
    draw_set_color(pal.cream);
    ui_draw_text_smooth(cx, qy, question, q_scale, q_scale, 0);
    var info = "야생에서 첫 식당을 열기까지의 과정을 단계별로 안내합니다. 지시를 수행하면 다음 단계로 넘어갑니다.";
    draw_set_color(make_color_rgb(214, 194, 158));
    draw_text_ext_transformed(cx, qy + line_h + round(9 * sc), info, -1, (layout.w - 40 * sc) / ts, ts, ts, 0);

    var labels = ["튜토리얼 진행", "건너뛰기"];
    for (var b = 0; b < 2; b++)
    {
        c.hover[b] = ui_approach(c.hover[b], c.focus == b ? 1 : 0, 16);
        var r = layout.buttons[b];
        var lift = round(2 * sc * c.hover[b]);
        var bx1 = r[0], by1 = r[1] - lift, bx2 = r[2], by2 = r[3] - lift;
        draw_set_color(pal.ink);
        draw_rectangle(bx1 - 1, by1 - 1, bx2 + 1, by2 + 1 + lift, false);
        draw_set_color(merge_colour(pal.wood, pal.wood_light, c.hover[b]));
        draw_rectangle(bx1, by1, bx2, by2, false);
        draw_set_color(merge_colour(pal.gold_dark, pal.gold, c.hover[b]));
        draw_rectangle(bx1 + 2, by1 + 2, bx2 - 2, by2 - 2, true);
        draw_set_halign(fa_center);
        draw_set_valign(fa_middle);
        draw_set_color(pal.ink);
        draw_text_transformed((bx1 + bx2) / 2 + ts, (by1 + by2) / 2 + ts, labels[b], ts, ts, 0);
        draw_set_color(merge_colour(make_color_rgb(214, 194, 158), pal.cream, c.hover[b]));
        draw_text_transformed((bx1 + bx2) / 2, (by1 + by2) / 2, labels[b], ts, ts, 0);
        // 고른 버튼 양옆의 금빛 화살표
        if (c.hover[b] > 0.05)
        {
            var sway = round((2 + 2 * (ui_wave(0.8) * 0.5 + 0.5)) * sc);
            var ay = (by1 + by2) / 2;
            var ah = round(5 * sc);
            draw_set_alpha(c.hover[b]);
            draw_set_color(pal.gold);
            draw_triangle(bx1 - sway - ah, ay - ah, bx1 - sway - ah, ay + ah, bx1 - sway, ay, false);
            draw_triangle(bx2 + sway + ah, ay - ah, bx2 + sway + ah, ay + ah, bx2 + sway, ay, false);
            draw_set_alpha(1);
        }
    }
    draw_set_halign(fa_center);
    draw_set_valign(fa_top);
    draw_set_color(make_color_rgb(150, 120, 90));
    var hint = "A/D 선택 · Enter 결정 · ESC 취소";
    draw_text_transformed(cx, layout.buttons[0][3] + round(6 * sc), hint, ts, ts, 0);

    ui_transform_end();
    gpu_set_texfilter(old_filter); draw_set_font(old_font); draw_set_color(old_colour);
    draw_set_alpha(old_alpha); draw_set_halign(old_h); draw_set_valign(old_v);
}
