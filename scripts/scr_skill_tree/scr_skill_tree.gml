// ─────────────────────────────────────────────
// 스킬 트리 (T키): 레벨이 오를 때마다 스킬 포인트 1을 받고, 별 모양으로 퍼진 5개 계열에 씁니다.
// ─────────────────────────────────────────────
// 위: 농사 / 오른쪽 위: 낚시 / 오른쪽 아래: 전투 / 왼쪽 아래: 요리 / 왼쪽 위: 채집
// 상태는 전역 global.skill_tree = { points, levels: { 스킬id: 레벨 } } 에 두고 저장 파일(skill_tree)에 함께 저장합니다.
// 열려 있는 동안에는 게임이 멈춥니다 (obj_title_menu 의 gameplay_input_blocked + 시계 정지, 도감과 같은 방식).
// 새 스킬은 skill_tree_nodes() 에 한 줄, 효과 문구는 skill_effect_text() 에 한 줄, 실제 효과는 해당 시스템에서 skill_level("id") 로 읽어 적용합니다.

#macro SKILL_MAX_LEVEL 5

/// 계열 정보. angle: 별에서 뻗는 방향(도, 위쪽이 90).
function skill_branches()
{
    static list = [
        { id: "farm",   name: "농사", angle: 90,  colour: make_color_rgb(126, 200, 84) },
        { id: "fish",   name: "낚시", angle: 18,  colour: make_color_rgb(90, 170, 236) },
        { id: "combat", name: "전투", angle: 306, colour: make_color_rgb(226, 96, 84) },
        { id: "cook",   name: "요리", angle: 234, colour: make_color_rgb(240, 170, 70) },
        { id: "gather", name: "채집", angle: 162, colour: make_color_rgb(176, 130, 86) }
    ];
    return list;
}

function skill_branch(_id)
{
    var list = skill_branches();
    for (var i = 0; i < array_length(list); i++) if (list[i].id == _id) return list[i];
    return list[0];
}

/// 스킬 목록. r: 중심에서 바깥쪽 거리, s: 옆으로 벌어진 정도(단위 칸). pre: [[선행 스킬 id, 필요 레벨], ...]
function skill_tree_nodes()
{
    static nodes = [
        // 농사
        { id: "farm_seed",    branch: "farm", name: "씨앗 채집꾼", max: 5, r: 1, s: 0,    pre: [] },
        { id: "farm_yield",   branch: "farm", name: "풍작",        max: 5, r: 2, s: -0.8, pre: [["farm_seed", 1]] },
        { id: "farm_quality", branch: "farm", name: "좋은 흙",     max: 5, r: 2, s: 0.8,  pre: [["farm_seed", 1]] },
        { id: "farm_grow",    branch: "farm", name: "단비",        max: 5, r: 3, s: -0.8, pre: [["farm_yield", 2]] },
        { id: "farm_xp",      branch: "farm", name: "농부의 보람", max: 5, r: 3, s: 0.8,  pre: [["farm_quality", 2]] },
        // 낚시
        { id: "fish_bite",    branch: "fish", name: "빠른 입질",   max: 5, r: 1, s: 0,    pre: [] },
        { id: "fish_focus",   branch: "fish", name: "침착한 손",   max: 5, r: 2, s: -0.8, pre: [["fish_bite", 1]] },
        { id: "fish_rare",    branch: "fish", name: "대어의 예감", max: 5, r: 2, s: 0.8,  pre: [["fish_bite", 1]] },
        { id: "fish_double",  branch: "fish", name: "겹낚시",      max: 5, r: 3, s: -0.8, pre: [["fish_focus", 2]] },
        { id: "fish_xp",      branch: "fish", name: "낚시 수련",   max: 5, r: 3, s: 0.8,  pre: [["fish_rare", 2]] },
        // 전투
        { id: "atk_power",    branch: "combat", name: "강타",        max: 5, r: 1, s: 0,    pre: [] },
        { id: "atk_hp",       branch: "combat", name: "단련된 몸",   max: 5, r: 2, s: -0.8, pre: [["atk_power", 1]] },
        { id: "atk_xp",       branch: "combat", name: "전투 경험",   max: 5, r: 2, s: 0.8,  pre: [["atk_power", 1]] },
        { id: "atk_regen",    branch: "combat", name: "빠른 회복",   max: 5, r: 3, s: -0.8, pre: [["atk_hp", 2]] },
        { id: "atk_loot",     branch: "combat", name: "전리품 감각", max: 5, r: 3, s: 0.8,  pre: [["atk_xp", 2]] },
        // 요리
        { id: "cook_quality", branch: "cook", name: "섬세한 손맛", max: 5, r: 1, s: 0,    pre: [] },
        { id: "cook_portion", branch: "cook", name: "넉넉한 인심", max: 5, r: 2, s: -0.8, pre: [["cook_quality", 1]] },
        { id: "cook_taste",   branch: "cook", name: "깊은 맛",     max: 5, r: 2, s: 0.8,  pre: [["cook_quality", 1]] },
        { id: "cook_tip",     branch: "cook", name: "단골 손님",   max: 5, r: 3, s: -0.8, pre: [["cook_portion", 2]] },
        { id: "cook_hunger",  branch: "cook", name: "든든한 한 끼", max: 5, r: 3, s: 0.8, pre: [["cook_taste", 2]] },
        // 채집
        { id: "gather_wood",  branch: "gather", name: "벌목",        max: 5, r: 1, s: 0,    pre: [] },
        { id: "gather_mine",  branch: "gather", name: "채광",        max: 5, r: 2, s: -0.8, pre: [["gather_wood", 1]] },
        { id: "gather_forage", branch: "gather", name: "풍성한 수확", max: 5, r: 2, s: 0.8, pre: [["gather_wood", 1]] },
        { id: "gather_smelt", branch: "gather", name: "제련 숙련",   max: 5, r: 3, s: -0.8, pre: [["gather_mine", 2]] },
        { id: "gather_fruit", branch: "gather", name: "신선한 열매", max: 5, r: 3, s: 0.8,  pre: [["gather_forage", 2]] }
    ];
    return nodes;
}

function skill_node(_id)
{
    var nodes = skill_tree_nodes();
    for (var i = 0; i < array_length(nodes); i++) if (nodes[i].id == _id) return nodes[i];
    return undefined;
}

// ---- 상태·저장 ------------------------------------------------------------------

function skill_tree_initialize()
{
    if (!variable_global_exists("skill_tree") || !is_struct(global.skill_tree))
        global.skill_tree = { points: 0, levels: {} };
}

function skill_tree_reset()
{
    global.skill_tree = { points: 0, levels: {} };
}

function skill_level(_id)
{
    if (!variable_global_exists("skill_tree") || !is_struct(global.skill_tree)) return 0;
    var levels = global.skill_tree.levels;
    return variable_struct_exists(levels, _id) ? levels[$ _id] : 0;
}

function skill_points()
{
    skill_tree_initialize();
    return global.skill_tree.points;
}

/// 레벨이 오를 때마다 부릅니다 (player_stats_add_xp).
function skill_tree_add_points(_amount)
{
    if (_amount <= 0) return;
    skill_tree_initialize();
    global.skill_tree.points += _amount;
}

function skill_tree_snapshot()
{
    skill_tree_initialize();
    var levels = {};
    var keys = variable_struct_get_names(global.skill_tree.levels);
    for (var i = 0; i < array_length(keys); i++) levels[$ keys[i]] = global.skill_tree.levels[$ keys[i]];
    return { points: global.skill_tree.points, levels: levels };
}

/// 예전 저장(skill_tree 없음)은 레벨 - 1 만큼의 포인트를 한꺼번에 받습니다.
function skill_tree_restore(_data)
{
    var tree = { points: 0, levels: {} };
    var spent = 0;
    if (is_struct(_data))
    {
        var levels = variable_struct_get(_data, "levels");
        var nodes = skill_tree_nodes();
        if (is_struct(levels))
        {
            for (var i = 0; i < array_length(nodes); i++)
            {
                var value = variable_struct_get(levels, nodes[i].id);
                if (!is_numeric(value) || is_nan(value)) continue;
                value = clamp(floor(value), 0, nodes[i].max);
                if (value > 0) { tree.levels[$ nodes[i].id] = value; spent += value; }
            }
        }
        var points = variable_struct_get(_data, "points");
        tree.points = is_numeric(points) && !is_nan(points) ? clamp(floor(points), 0, 9999) : 0;
    }
    else
    {
        player_stats_initialize();
        tree.points = max(0, global.player_stats.level - 1);
    }
    global.skill_tree = tree;
}

// ---- 배우기 ----------------------------------------------------------------------

/// 선행 스킬 조건을 모두 채웠는지.
function skill_prereqs_met(_node)
{
    for (var i = 0; i < array_length(_node.pre); i++)
        if (skill_level(_node.pre[i][0]) < _node.pre[i][1]) return false;
    return true;
}

function skill_can_learn(_node)
{
    return skill_points() > 0 && skill_level(_node.id) < _node.max && skill_prereqs_met(_node);
}

/// 포인트 1을 써서 한 단계 올립니다. 올렸으면 true.
function skill_learn(_id)
{
    var node = skill_node(_id);
    if (is_undefined(node) || !skill_can_learn(node)) return false;
    global.skill_tree.points--;
    global.skill_tree.levels[$ _id] = skill_level(_id) + 1;
    // 최대 체력·마나는 올리는 순간 한 번만 더합니다 (저장된 최대치에 이미 반영되어 있습니다).
    if (_id == "atk_hp") { player_stats_initialize(); global.player_stats.hp_max += 10; player_stats_change("hp", 10); }
    return true;
}

// ---- 효과 문구 ---------------------------------------------------------------------

/// 해당 레벨에서의 효과 한 줄 (0이면 아직 안 배운 상태의 기본값).
function skill_effect_text(_id, _lv)
{
    switch (_id)
    {
        case "farm_seed": return "씨앗·묘목 획득 확률 " + string(50 + _lv * 10) + "%";
        case "farm_yield": return "작물 수확 시 1개 더 얻을 확률 " + string(_lv * 6) + "%";
        case "farm_quality": return "작물 고품질 확률 " + string(HIGH_QUALITY_PERCENT + _lv) + "%";
        case "farm_grow": return "작물 성장 속도 +" + string(_lv * 10) + "%";
        case "farm_xp": return "작물 수확 시 경험치 +" + string(_lv * 2);
        case "fish_bite": return "입질 대기 시간 -" + string(_lv * 8) + "%";
        case "fish_focus": return "챔질 제한 시간 +" + string_format(_lv * 0.12, 1, 2) + "초";
        case "fish_rare": return "희귀 물고기 확률 +" + string(_lv * 20) + "%";
        case "fish_double": return "물고기를 하나 더 낚을 확률 " + string(_lv * 4) + "%";
        case "fish_xp": return "물고기를 낚을 때 경험치 +" + string(_lv * 2);
        case "atk_power": return "공격력 +" + string(_lv);
        case "atk_hp": return "최대 체력 +" + string(_lv * 10);
        case "atk_xp": return "처치 경험치 +" + string(_lv * 2);
        case "atk_regen": return "체력 회복 초당 +" + string_format(_lv * 0.3, 1, 1);
        case "atk_loot": return "슬라임 핵 획득 확률 " + string(20 + _lv * 4) + "%";
        case "cook_quality": return "일반 재료 요리 시 고품질 확률 " + string(_lv) + "%";
        case "cook_portion": return "요리 결과물 1개 추가 확률 " + string(_lv * 8) + "%";
        case "cook_taste": return "음식 회복량 +" + string(_lv * 10) + "%";
        case "cook_tip": return "식당 손님 지불 금액 +" + string(_lv * 5) + "%";
        case "cook_hunger": return "허기 감소 속도 -" + string(_lv * 8) + "%";
        case "gather_wood": return "벌목 시 목재 +" + string(_lv);
        case "gather_mine": return "채광 시 돌·광석 +" + string(_lv);
        case "gather_forage": return "열매·채소 수확 시 1개 더 얻을 확률 " + string(_lv * 10) + "%";
        case "gather_smelt": return "화로 제련 시간 " + string_format(max(1, 5 - _lv * 0.5), 1, 1) + "초";
        case "gather_fruit": return "열매 고품질 확률 " + string(HIGH_QUALITY_PERCENT + _lv) + "%";
    }
    return "";
}

// ---- 실제 효과 (각 시스템이 부릅니다) -----------------------------------------------------

/// 씨앗·묘목이 나올 확률 (기본값에 농사 스킬 +10%p씩).
function skill_seed_chance(_base) { return min(1, _base + 0.10 * skill_level("farm_seed")); }
function skill_crop_extra_chance() { return 0.06 * skill_level("farm_yield"); }
function skill_crop_grow_multiplier() { return 1 + 0.10 * skill_level("farm_grow"); }
function skill_crop_harvest_xp() { return 2 * skill_level("farm_xp"); }
/// 아이템 종류별 고품질 확률(%): 작물은 농사, 열매는 채집 스킬.
function skill_quality_percent(_item_id)
{
    if (string_copy(_item_id, 1, 5) == "crop_") return HIGH_QUALITY_PERCENT + skill_level("farm_quality");
    return HIGH_QUALITY_PERCENT + skill_level("gather_fruit");
}
function skill_fish_wait_multiplier() { return 1 - 0.08 * skill_level("fish_bite"); }
function skill_fish_bite_bonus() { return 0.12 * skill_level("fish_focus"); }
function skill_fish_rare_multiplier() { return 1 + 0.20 * skill_level("fish_rare"); }
function skill_fish_double_chance() { return 0.04 * skill_level("fish_double"); }
function skill_fish_xp() { return 2 * skill_level("fish_xp"); }
function skill_attack_bonus() { return skill_level("atk_power"); }
function skill_kill_xp_bonus() { return 2 * skill_level("atk_xp"); }
function skill_hp_regen() { return 0.3 * skill_level("atk_regen"); }
function skill_core_chance(_base) { return min(1, _base + 0.04 * skill_level("atk_loot")); }
function skill_cook_quality_chance() { return 0.01 * skill_level("cook_quality"); }
function skill_cook_extra_chance() { return 0.08 * skill_level("cook_portion"); }
function skill_food_multiplier() { return 1 + 0.10 * skill_level("cook_taste"); }
function skill_customer_pay_multiplier() { return 1 + 0.05 * skill_level("cook_tip"); }
function skill_hunger_multiplier() { return 1 - 0.08 * skill_level("cook_hunger"); }
function skill_wood_bonus() { return skill_level("gather_wood"); }
function skill_mine_bonus() { return skill_level("gather_mine"); }
function skill_forage_extra_chance() { return 0.10 * skill_level("gather_forage"); }
function skill_smelt_seconds() { return max(1, 5 - 0.5 * skill_level("gather_smelt")); }

// ---- 열기·입력 ---------------------------------------------------------------------

/// 화면 배치: 960x540 기준 좌표를 화면에 맞춥니다.
function skill_tree_layout()
{
    var gw = display_get_gui_width();
    var gh = display_get_gui_height();
    var scale = min(gw / 960, gh / 540);
    return { scale: scale, left: (gw - 960 * scale) * 0.5, top: (gh - 540 * scale) * 0.5 };
}

/// 스킬 칸 중심 (960x540 기준).
function skill_node_pos(_node)
{
    var branch = skill_branch(_node.branch);
    var unit = 66;
    var along = _node.r * unit + 22;
    var cx = 480;
    var cy = 292;
    var dx = lengthdir_x(along, branch.angle) + lengthdir_x(_node.s * unit, branch.angle + 90);
    var dy = lengthdir_y(along, branch.angle) + lengthdir_y(_node.s * unit, branch.angle + 90);
    return { x: cx + dx, y: cy + dy };
}

#macro SKILL_NODE_RADIUS 19

// 트리가 보이는 창(960x540 기준)과 확대 범위. 휠로 확대·축소하고 빈 곳을 끌어 옮깁니다.
#macro SKILL_VIEW_LEFT 26
#macro SKILL_VIEW_TOP 58
#macro SKILL_VIEW_RIGHT 934
#macro SKILL_VIEW_BOTTOM 502
#macro SKILL_ZOOM_DEFAULT 0.9
#macro SKILL_ZOOM_MIN 0.5
#macro SKILL_ZOOM_MAX 1.8
#macro SKILL_PAN_LIMIT 420

/// 마우스 위치 (960x540 기준).
function skill_tree_mouse()
{
    var lay = skill_tree_layout();
    return { x: (device_mouse_x_to_gui(0) - lay.left) / lay.scale, y: (device_mouse_y_to_gui(0) - lay.top) / lay.scale };
}

function skill_tree_mouse_in_view(_mouse)
{
    return point_in_rectangle(_mouse.x, _mouse.y, SKILL_VIEW_LEFT, SKILL_VIEW_TOP, SKILL_VIEW_RIGHT, SKILL_VIEW_BOTTOM);
}

/// 트리 좌표(skill_node_pos)를 확대·이동이 반영된 화면 좌표(960x540 기준)로 바꿉니다.
function skill_tree_to_view(_menu, _x, _y)
{
    return { x: 480 + _menu.skill_tree_pan_x + (_x - 480) * _menu.skill_tree_zoom,
             y: 282 + _menu.skill_tree_pan_y + (_y - 292) * _menu.skill_tree_zoom };
}

/// 마우스가 가리키는 스킬 id, 없으면 "".
function skill_tree_hover(_menu)
{
    var mouse = skill_tree_mouse();
    if (!skill_tree_mouse_in_view(mouse)) return "";
    var nodes = skill_tree_nodes();
    for (var i = 0; i < array_length(nodes); i++)
    {
        var p = skill_node_pos(nodes[i]);
        var v = skill_tree_to_view(_menu, p.x, p.y);
        if (point_distance(mouse.x, mouse.y, v.x, v.y) <= (SKILL_NODE_RADIUS + 3) * _menu.skill_tree_zoom) return nodes[i].id;
    }
    return "";
}

/// 매 프레임(열려 있을 때) 부릅니다: T·ESC로 닫기, 휠 확대·축소, 클릭으로 배우기, 빈 곳 끌기.
function skill_tree_step(_menu)
{
    var toggle = keyboard_check_pressed(ord("T"));
    var close = keyboard_check_pressed(vk_escape);
    if (!_menu.skill_tree_open && toggle)
    {
        with (obj_main_chr_girl) inventory_close();
        _menu.skill_tree_open = true;
        _menu.skill_tree_message = "";
        _menu.skill_tree_flash = {};
        _menu.skill_tree_zoom = SKILL_ZOOM_DEFAULT;
        _menu.skill_tree_pan_x = 0;
        _menu.skill_tree_pan_y = 0;
        _menu.skill_tree_dragging = false;
    }
    else if (_menu.skill_tree_open && (toggle || close))
    {
        _menu.skill_tree_open = false;
    }
    _menu.gameplay_input_blocked = _menu.skill_tree_open || toggle;
    if (!_menu.skill_tree_open) return;

    skill_tree_initialize();
    var mouse = skill_tree_mouse();
    var inside = skill_tree_mouse_in_view(mouse);

    // 휠: 마우스가 가리키는 지점을 고정한 채 확대·축소
    var wheel = mouse_wheel_up() - mouse_wheel_down();
    if (wheel != 0 && inside)
    {
        var old_zoom = _menu.skill_tree_zoom;
        var new_zoom = clamp(old_zoom * power(1.12, wheel), SKILL_ZOOM_MIN, SKILL_ZOOM_MAX);
        var ratio = new_zoom / old_zoom;
        _menu.skill_tree_pan_x = mouse.x - 480 - (mouse.x - 480 - _menu.skill_tree_pan_x) * ratio;
        _menu.skill_tree_pan_y = mouse.y - 282 - (mouse.y - 282 - _menu.skill_tree_pan_y) * ratio;
        _menu.skill_tree_zoom = new_zoom;
    }

    if (mouse_check_button_pressed(mb_left) && inside)
    {
        var id_hover = skill_tree_hover(_menu);
        if (id_hover == "")
        {
            _menu.skill_tree_dragging = true;
            _menu.skill_tree_drag_x = mouse.x;
            _menu.skill_tree_drag_y = mouse.y;
        }
        else
        {
            var node = skill_node(id_hover);
            if (skill_learn(id_hover))
            {
                _menu.skill_tree_message = node.name + " 스킬을 배웠습니다.";
                _menu.skill_tree_flash[$ id_hover] = 1;
                sfx_play(snd_pickup_item, 0.05);
            }
            else if (skill_level(id_hover) >= node.max) _menu.skill_tree_message = "이미 최대 레벨입니다.";
            else if (!skill_prereqs_met(node)) _menu.skill_tree_message = "선행 스킬이 필요합니다.";
            else _menu.skill_tree_message = "스킬 포인트가 부족합니다.";
        }
    }

    if (!mouse_check_button(mb_left)) _menu.skill_tree_dragging = false;
    if (_menu.skill_tree_dragging)
    {
        _menu.skill_tree_pan_x += mouse.x - _menu.skill_tree_drag_x;
        _menu.skill_tree_pan_y += mouse.y - _menu.skill_tree_drag_y;
        _menu.skill_tree_drag_x = mouse.x;
        _menu.skill_tree_drag_y = mouse.y;
    }
    var limit = SKILL_PAN_LIMIT * _menu.skill_tree_zoom;
    _menu.skill_tree_pan_x = clamp(_menu.skill_tree_pan_x, -limit, limit);
    _menu.skill_tree_pan_y = clamp(_menu.skill_tree_pan_y, -limit, limit);
}

// ---- 그리기 ------------------------------------------------------------------------

function skill_tree_draw(_menu)
{
    skill_tree_initialize();
    var lay = skill_tree_layout();
    var sc = lay.scale;
    var nodes = skill_tree_nodes();
    var branches = skill_branches();
    var hover = _menu.skill_tree_dragging ? "" : skill_tree_hover(_menu);
    var old_font = draw_get_font();
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();
    var old_halign = draw_get_halign();
    var old_valign = draw_get_valign();
    var old_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    draw_set_font(_menu.panel_font);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    draw_set_alpha(1);

    var gold = make_color_rgb(238, 200, 110);
    var cream = make_color_rgb(244, 232, 200);

    // 바탕 판
    draw_set_color(make_color_rgb(34, 26, 24));
    draw_rectangle(lay.left + 20 * sc, lay.top + 14 * sc, lay.left + 940 * sc, lay.top + 526 * sc, false);
    draw_set_color(gold);
    draw_rectangle(lay.left + 20 * sc, lay.top + 14 * sc, lay.left + 940 * sc, lay.top + 526 * sc, true);
    draw_rectangle(lay.left + 23 * sc, lay.top + 17 * sc, lay.left + 937 * sc, lay.top + 523 * sc, true);

    draw_set_color(gold);
    ui_draw_text_smooth(lay.left + 480 * sc, lay.top + 38 * sc, "스킬 트리", sc * 1.5, sc * 1.5);
    draw_set_color(cream);
    ui_draw_text_smooth(lay.left + 780 * sc, lay.top + 38 * sc, "스킬 포인트 " + string(global.skill_tree.points), sc * 1.2, sc * 1.2);
    draw_set_color(make_color_rgb(170, 150, 120));
    ui_draw_text_smooth(lay.left + 150 * sc, lay.top + 38 * sc, "T / ESC: 닫기", sc, sc);

    // 트리는 보이는 창 크기의 서피스에 그려, 확대하거나 옮겨도 창 밖으로 넘치지 않습니다.
    var view_w = max(1, ceil((SKILL_VIEW_RIGHT - SKILL_VIEW_LEFT) * sc));
    var view_h = max(1, ceil((SKILL_VIEW_BOTTOM - SKILL_VIEW_TOP) * sc));
    if (surface_exists(_menu.skill_tree_surface)
        && (surface_get_width(_menu.skill_tree_surface) != view_w || surface_get_height(_menu.skill_tree_surface) != view_h))
        surface_free(_menu.skill_tree_surface);
    if (!surface_exists(_menu.skill_tree_surface)) _menu.skill_tree_surface = surface_create(view_w, view_h);
    surface_set_target(_menu.skill_tree_surface);
    draw_clear_alpha(make_color_rgb(34, 26, 24), 1);

    // zs: 트리 한 칸의 화면 크기. (cx, cy): 서피스 안에서 트리 중심.
    var zs = sc * _menu.skill_tree_zoom;
    var centre = skill_tree_to_view(_menu, 480, 292);
    var cx = (centre.x - SKILL_VIEW_LEFT) * sc;
    var cy = (centre.y - SKILL_VIEW_TOP) * sc;

    // 중심에서 뿌리 스킬까지, 선행 스킬 사이의 선
    for (var i = 0; i < array_length(nodes); i++)
    {
        var node = nodes[i];
        var colour = skill_branch(node.branch).colour;
        var p = skill_node_pos(node);
        var from = [];
        if (array_length(node.pre) == 0) array_push(from, { x: 480, y: 292, ok: true });
        for (var k = 0; k < array_length(node.pre); k++)
        {
            var parent = skill_node(node.pre[k][0]);
            var pp = skill_node_pos(parent);
            array_push(from, { x: pp.x, y: pp.y, ok: skill_level(parent.id) >= node.pre[k][1] });
        }
        for (var f = 0; f < array_length(from); f++)
        {
            draw_set_color(from[f].ok ? colour : make_color_rgb(72, 62, 58));
            draw_set_alpha(from[f].ok ? 0.9 : 0.8);
            draw_line_width(cx + (from[f].x - 480) * zs, cy + (from[f].y - 292) * zs,
                cx + (p.x - 480) * zs, cy + (p.y - 292) * zs, max(2, 3 * zs));
        }
    }
    draw_set_alpha(1);

    // 중심: 현재 레벨
    draw_set_color(make_color_rgb(56, 42, 34));
    draw_circle(cx, cy, 26 * zs, false);
    draw_set_color(gold);
    draw_circle(cx, cy, 26 * zs, true);
    draw_set_color(cream);
    ui_draw_text_smooth(cx, cy - 6 * zs, "레벨", zs, zs);
    ui_draw_text_smooth(cx, cy + 8 * zs, string(global.player_stats.level), zs * 1.3, zs * 1.3);

    // 계열 이름표
    for (var b = 0; b < array_length(branches); b++)
    {
        // 바깥 두 스킬 사이에 계열 이름을 둡니다.
        var bx = 480 + lengthdir_x(3 * 66 + 22, branches[b].angle);
        var by = 292 + lengthdir_y(3 * 66 + 22, branches[b].angle);
        draw_set_color(branches[b].colour);
        ui_draw_text_smooth(cx + (bx - 480) * zs, cy + (by - 292) * zs, branches[b].name, zs * 1.3, zs * 1.3);
    }

    // 스킬 칸
    for (var n = 0; n < array_length(nodes); n++)
    {
        var node2 = nodes[n];
        var colour2 = skill_branch(node2.branch).colour;
        var pos = skill_node_pos(node2);
        var nx = cx + (pos.x - 480) * zs;
        var ny = cy + (pos.y - 292) * zs;
        var radius = SKILL_NODE_RADIUS * zs;
        var lv = skill_level(node2.id);
        var open = skill_prereqs_met(node2);
        var learnable = skill_can_learn(node2);
        var pulse = learnable ? 0.5 + 0.5 * sin(current_time / 220) : 0;
        var flash = variable_struct_exists(_menu.skill_tree_flash, node2.id) ? _menu.skill_tree_flash[$ node2.id] : 0;
        if (flash > 0) _menu.skill_tree_flash[$ node2.id] = max(0, flash - ui_dt() * 2.5);

        draw_set_color(open ? merge_colour(make_color_rgb(40, 32, 30), colour2, lv > 0 ? 0.55 : 0.18) : make_color_rgb(46, 42, 42));
        draw_circle(nx, ny, radius + flash * 4 * zs, false);
        draw_set_color(lv >= node2.max ? gold : (open ? merge_colour(colour2, c_white, pulse * 0.6) : make_color_rgb(90, 84, 84)));
        draw_circle(nx, ny, radius + flash * 4 * zs, true);
        draw_circle(nx, ny, radius - 1, true);
        if (hover == node2.id) { draw_set_color(c_white); draw_circle(nx, ny, radius + 3 * zs, true); }

        draw_set_color(open ? cream : make_color_rgb(120, 112, 108));
        ui_draw_text_smooth(nx, ny, string(lv) + "/" + string(node2.max), zs, zs);
        draw_set_color(open ? cream : make_color_rgb(120, 112, 108));
        ui_draw_text_smooth(nx, ny + radius + 9 * zs, node2.name, zs, zs);
    }

    surface_reset_target();
    draw_surface(_menu.skill_tree_surface, lay.left + SKILL_VIEW_LEFT * sc, lay.top + SKILL_VIEW_TOP * sc);

    // 아래 조작 안내와 알림
    draw_set_halign(fa_left);
    draw_set_color(make_color_rgb(170, 150, 120));
    ui_draw_text_smooth(lay.left + 40 * sc, lay.top + 512 * sc,
        "클릭: 스킬 올리기   휠: 확대·축소   빈 곳 드래그: 이동", sc, sc);
    if (_menu.skill_tree_message != "")
    {
        draw_set_halign(fa_right);
        draw_set_color(gold);
        ui_draw_text_smooth(lay.left + 920 * sc, lay.top + 512 * sc, _menu.skill_tree_message, sc, sc);
    }

    if (hover != "") skill_tree_draw_tooltip(hover, sc);

    draw_set_font(old_font);
    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
    draw_set_halign(old_halign);
    draw_set_valign(old_valign);
    gpu_set_texfilter(old_filter);
}

/// 인벤토리 아이템 설명창과 같은 모양의 설명창을 마우스 옆에 띄웁니다.
function skill_tree_draw_tooltip(_id, _scale)
{
    var node = skill_node(_id);
    var lv = skill_level(_id);
    var branch = skill_branch(node.branch);
    var ink = make_color_rgb(20, 15, 12);
    var wood = make_color_rgb(65, 44, 33);
    var gold = make_color_rgb(236, 188, 103);
    var gold_dark = make_color_rgb(132, 93, 47);
    var parchment = make_color_rgb(255, 232, 179);
    var muted = make_color_rgb(190, 157, 119);

    var rows = [];
    array_push(rows, { text: "현재 효과", colour: muted });
    array_push(rows, { text: skill_effect_text(_id, lv), colour: parchment });
    if (lv < node.max)
    {
        array_push(rows, { text: "다음 레벨", colour: muted });
        array_push(rows, { text: skill_effect_text(_id, lv + 1), colour: gold });
    }
    else array_push(rows, { text: "최대 레벨입니다.", colour: gold });
    if (!skill_prereqs_met(node))
    {
        var red = make_color_rgb(236, 128, 106);
        array_push(rows, { text: "선행 스킬", colour: red });
        for (var q = 0; q < array_length(node.pre); q++)
            array_push(rows, { text: skill_node(node.pre[q][0]).name + " Lv." + string(node.pre[q][1]), colour: red });
    }

    var title = node.name;
    var kind = branch.name + " 스킬  Lv." + string(lv) + "/" + string(node.max);
    var body_w = max(112, string_width(title), string_width(kind));
    for (var i = 0; i < array_length(rows); i++) body_w = max(body_w, string_width(rows[i].text));
    var pad = 9;
    var line_h = 16;
    var s = _scale * 1.1;
    var width = (body_w + pad * 2) * s;
    var height = (pad * 2 + 34 + 8 + array_length(rows) * line_h) * s;
    var mx = device_mouse_x_to_gui(0);
    var my = device_mouse_y_to_gui(0);
    var left = mx + 16 * s;
    if (left + width > display_get_gui_width() - 4) left = mx - width - 12 * s;
    left = round(clamp(left, 4, max(4, display_get_gui_width() - width - 4)));
    var top = round(clamp(my + 8 * s, 4, max(4, display_get_gui_height() - height - 4)));

    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
    draw_set_alpha(0.45);
    draw_set_color(c_black);
    draw_rectangle(left + 3 * s, top + 3 * s, left + width + 3 * s, top + height + 3 * s, false);
    draw_set_alpha(1);
    draw_set_color(ink);
    draw_rectangle(left, top, left + width, top + height, false);
    draw_set_color(wood);
    draw_rectangle(left + s, top + s, left + width - s, top + height - s, false);
    draw_set_color(gold);
    draw_rectangle(left + 3 * s, top + 3 * s, left + width - 3 * s, top + height - 3 * s, true);

    var tx = left + pad * s;
    var ty = top + pad * s;
    draw_set_color(parchment);
    ui_draw_text_smooth(tx, ty, title, s, s);
    draw_set_color(branch.colour);
    ui_draw_text_smooth(tx, ty + 17 * s, kind, s, s);
    ty += 36 * s;
    draw_set_color(gold_dark);
    draw_rectangle(tx, ty, left + width - pad * s, ty + max(1, floor(s)) - 1, false);
    ty += 6 * s;
    for (var r = 0; r < array_length(rows); r++)
    {
        draw_set_color(rows[r].colour);
        ui_draw_text_smooth(tx, ty, rows[r].text, s, s);
        ty += line_h * s;
    }
}
