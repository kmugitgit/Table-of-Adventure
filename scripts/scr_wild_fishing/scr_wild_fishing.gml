/// 야생 낚시 (나무 낚싯대)
///
/// 예전 낚시(scr_fishing)는 물고기 아이템 등록만 남았고, 이 파일과 상태·함수·입력이 겹치지 않습니다.
/// 함수 이름은 모두 wfish_ 로 시작하고, 상태는 global.wfish 하나에만 들어 있습니다.
///
/// 진행 순서
///   1. 던지기   나무 낚싯대를 들면 주인공 둘레 5x5칸이 사거리가 되고, 커서가 물 칸에 오면 선택 그림이 2번 프레임이 됩니다.
///               물 칸을 우클릭하면 그 칸으로 찌가 날아갑니다. 던진 거리와 상관없이 물고기 확률은 같습니다.
///   2. 기다리기 찌가 물 위에 뜹니다. 가끔 가짜 입질(찌가 살짝 흔들림)이 오니 속지 말고 기다립니다.
///   3. 챔질     진짜 입질이면 찌가 푹 잠기고 "!"가 뜹니다. 제한 시간 안에 클릭(좌/우)하거나 스페이스를 누릅니다.
///               빠르게(0.25초 안) 누르면 "완벽한 챔질"이라 시작이 유리합니다.
///   4. 겨루기   화면이 확대됩니다. 장력 막대는 가운데(초록)에서 시작하고, 누르면 오른쪽으로, 떼면 왼쪽으로 움직입니다.
///               양옆은 노랑, 양 끝은 빨강이고, 왼쪽 끝이든 오른쪽 끝이든 닿으면 실패합니다.
///               가운데 초록일 때 가장 잘 감깁니다. 물고기가 날뛰기 전에 테두리가 노랗게 번쩍이고, 날뛰는 동안(붉게 번쩍임)에는
///               막대 옆의 화살표 쪽으로 장력이 끌려가니 반대로 조작해 가운데를 지킵니다. 감은 양이 0이 되면 놓칩니다.
///               물고기 등급(티어)이 높을수록(숫자가 작을수록) 날뛰는 횟수와 세기가 커집니다 (wfish_fight_profile).
///   5. 수확     잡으면 낚았다는 문구만 나옵니다. 그 밖의 안내 문구는 없습니다.
///
/// 낚시 중 취소: Tab, 인벤토리 열기, 마우스 휠·숫자키로 다른 칸 선택, 낚시터에서 멀어지기. ESC(일시정지)는 낚시를 멈출 뿐 끊지 않습니다.
///
/// 연결 위치
///   obj_wild_controller Step: wfish_update / wfish_aim / wfish_cast_step / wfish_active
///   scr_wild_resources wild_draw_tile_cursor: wfish_rod_selected
///   obj_main_chr_girl Step_0: wfish_blocks_hero / wfish_hero_pose, Draw_0: wfish_draw_world, Draw_64: wfish_draw_gui

#macro WFISH_ROD "obj_wooden_fishing_rod"
#macro WFISH_RANGE_TILES 2          // 주인공이 서 있는 칸에서 사방 2칸 = 5x5칸이 사거리
#macro WFISH_LEAVE_DISTANCE 96      // 기다리는 중에 이만큼 멀어지면 낚시가 끝납니다 (방 픽셀)
#macro WFISH_CAST_SECONDS 0.35
#macro WFISH_CATCH_SECONDS 0.5
#macro WFISH_JUNK_CHANCE 0.07       // 물고기 대신 나뭇가지가 걸릴 확률
#macro WFISH_TIP_X 21               // 낚싯대 스프라이트 4번 프레임에서 낚싯대 끝의 위치
#macro WFISH_TIP_Y 8

// ---- 물고기 목록 --------------------------------------------------------------------
// 아이템 id는 예전 낚시가 등록해 둔 물고기 아이템과 같습니다 (scr_fishing_entries).
// tier: 5가 가장 흔하고 1이 가장 귀합니다.
function wfish_catalog()
{
    static list = [
        { id: "obj_crucian",     name: "붕어",           tier: 5 },
        { id: "obj_minnow",      name: "피라미",         tier: 5 },
        { id: "obj_loach",       name: "미꾸라지",       tier: 5 },
        { id: "obj_smelt",       name: "빙어",           tier: 5 },
        { id: "obj_minifish",    name: "송사리",         tier: 5 },
        { id: "obj_anchovy",     name: "멸치",           tier: 5 },
        { id: "obj_goby",        name: "망둑어",         tier: 5 },
        { id: "obj_carp",        name: "잉어",           tier: 4 },
        { id: "obj_catfish",     name: "메기",           tier: 4 },
        { id: "obj_bass",        name: "배스",           tier: 4 },
        { id: "obj_bluegill",    name: "블루길",         tier: 4 },
        { id: "obj_mackerel",    name: "고등어",         tier: 4 },
        { id: "obj_flatfish",    name: "가자미",         tier: 4 },
        { id: "obj_perch",       name: "쏘가리",         tier: 3 },
        { id: "obj_snakehead",   name: "가물치",         tier: 3 },
        { id: "obj_bream",       name: "도미",           tier: 3 },
        { id: "obj_golden_carp", name: "황금잉어",       tier: 2 },
        { id: "obj_silver_smelt",name: "은빛빙어",       tier: 2 },
        { id: "obj_tuna",        name: "참치",           tier: 2 },
        { id: "obj_king",        name: "강의 왕",        tier: 1 },
        { id: "obj_guardian",    name: "호수의 수호자",  tier: 1 },
        { id: "obj_ancient",     name: "고대어",         tier: 1 }
    ];
    return list;
}

function wfish_tier_label(_tier)
{
    static labels = ["전설", "귀한", "희귀", "보통", "흔한"];
    return labels[clamp(_tier, 1, 5) - 1];
}

/// 낚싯대 성능. 낚싯대 종류를 늘릴 때는 _rod_id 별로 나누면 됩니다.
/// tier_weights 순서는 [1티어, 2티어, 3티어, 4티어, 5티어]입니다.
function wfish_rod_profile(_rod_id = WFISH_ROD)
{
    return { name: "나무 낚싯대", tier_weights: [0, 0, 6, 26, 68], wait_min: 1.2, wait_max: 3.2 };
}

/// 물고기 등급별 겨루기 난이도. 숫자를 바꿔 쉽게/어렵게 조정합니다.
///   bite: 챔질 제한 시간(초)        rate: 초록 구간에서 초당 감기는 양(100이 되면 낚음)
///   calm_min/calm_max: 날뛰기 사이의 잠잠한 시간   warn: 날뛰기 전 경고 시간   dash: 날뛰는 시간
///   drift: 날뛰는 동안 장력이 한쪽으로 끌려가는 초당 세기   wobble: 평소 장력이 흔들리는 세기
///   wander: 초록(알맞은) 구간이 좌우로 떠다니는 폭 (클수록 따라가기 어렵습니다)
///   decay: 우클릭(좌클릭·스페이스)을 누르고 있지 않을 때 초당 줄어드는 감은 양
function wfish_fight_profile(_tier)
{
    static profiles = [
        { bite: 0.65, rate: 24, calm_min: 0.8, calm_max: 1.3, warn: 0.35, dash: 1.1, drift: 50, wobble: 14, wander: 16, decay: 12 },   // 1티어 (전설)
        { bite: 0.75, rate: 28, calm_min: 1.0, calm_max: 1.5, warn: 0.40, dash: 1.0, drift: 44, wobble: 12, wander: 13, decay: 11 }, // 2티어
        { bite: 0.85, rate: 32, calm_min: 1.2, calm_max: 1.8, warn: 0.45, dash: 0.95, drift: 38, wobble: 10, wander: 10, decay: 10 }, // 3티어
        { bite: 1.00, rate: 36, calm_min: 1.4, calm_max: 2.1, warn: 0.50, dash: 0.9, drift: 32, wobble: 8, wander: 6, decay: 9 },  // 4티어
        { bite: 1.10, rate: 40, calm_min: 1.6, calm_max: 2.4, warn: 0.55, dash: 0.85, drift: 26, wobble: 6, wander: 3, decay: 8 }    // 5티어 (흔함)
    ];
    return profiles[clamp(_tier, 1, 5) - 1];
}

// ---- 상태 ---------------------------------------------------------------------------

function wfish_new_state()
{
    return {
        state: "idle",          // idle, cast, wait, bite, reel, catch
        t: 0,
        col: 0, row: 0, tx: 0, ty: 0,       // 던진 칸과 그 중심
        fx: 0, fy: 0,                       // 던지기 시작 위치 (낚싯대 끝)
        bx: 0, by: 0,                       // 찌 위치
        arc: 12,
        wait: 3, nibbles: [], nib_i: 0, nib_t: 0, nib_recent: 0,
        fish: undefined, tier: 5,
        bite_len: 1, perfect: false,
        progress: 0, tension: 0,
        mode: "calm", mode_t: 0, mode_len: 2, dir: 1,
        reeling: false,
        angle: 0, fish_x: 0, fish_y: 0, fish_off: 0, ripple_t: 0,
        px: 0, py: 0,                       // 잡은 물고기가 날아가는 위치
        notice: "", notice_sub: "", notice_good: true, notice_t: 0,
        swallow_t: 0, input_lock: 0, shake: 0,
        zoom: 1, zw: 0, zh: 0,
        zone: 50,
        ripples: [], splashes: []
    };
}

function wfish_state()
{
    if (!variable_global_exists("wfish") || !is_struct(global.wfish)) global.wfish = wfish_new_state();
    return global.wfish;
}

/// 낚시 중이거나 방금 끝난 클릭이면 true. 컨트롤러가 이 클릭을 공격·경작에 쓰지 않게 합니다.
function wfish_active()
{
    if (room != rm_survival) return false;
    var s = wfish_state();
    return s.state != "idle" || s.swallow_t > 0;
}

/// 낚싯줄을 던져 둔 상태이면 true. 낚싯대 그림이 줄 없는 프레임으로 바뀝니다.
function wfish_line_out()
{
    return room == rm_survival && wfish_state().state != "idle";
}

/// 던지기·챔질·겨루기·수확 중에는 주인공이 움직이지 않습니다 (기다리는 중에는 걸어도 됩니다).
function wfish_blocks_hero(_hero)
{
    if (room != rm_survival) return false;
    var state = wfish_state().state;
    if (state != "cast" && state != "bite" && state != "reel" && state != "catch") return false;
    // 마우스 휠·숫자키로 다른 칸을 고르면 낚시를 끝내고, 그 입력은 평소처럼 처리됩니다.
    if (wfish_slot_input()) { wfish_end(); return false; }
    return true;
}

/// 핫바 칸을 바꾸려는 입력이면 true (Ctrl + 휠은 카메라 확대라서 제외).
function wfish_slot_input()
{
    if (!keyboard_check(vk_control) && (mouse_wheel_up() || mouse_wheel_down())) return true;
    for (var i = 0; i < 9; i++) if (keyboard_check_pressed(ord("1") + i)) return true;
    return false;
}

function wfish_hero_pose(_hero)
{
    var s = wfish_state();
    _hero.walk_phase = 0;
    if (s.state == "cast" && s.t < 0.25) _hero.image_index = _hero.attack_frames[_hero.facing];
    else _hero.image_index = _hero.idle_frame(_hero.facing);
}

function wfish_holding_rod(_hero)
{
    var slot = global.inventory_slots[_hero.inventory_selected_slot];
    return is_struct(slot) && slot.id == WFISH_ROD;
}

function wfish_click_pressed()
{
    return mouse_check_button_pressed(mb_left) || mouse_check_button_pressed(mb_right) || keyboard_check_pressed(vk_space);
}

function wfish_hold()
{
    return mouse_check_button(mb_left) || mouse_check_button(mb_right) || keyboard_check(vk_space);
}

/// 낚았을 때만 쓰는 문구입니다.
function wfish_say(_text, _good, _sub = "")
{
    var s = wfish_state();
    s.notice = _text;
    s.notice_sub = _sub;
    s.notice_good = _good;
    s.notice_t = _sub == "" ? 1.9 : 3.2;
}

/// 낚시를 끝냅니다 (안내 문구 없음). 같은 클릭이 공격으로 새지 않도록 잠깐 클릭을 삼킵니다.
function wfish_end()
{
    var s = wfish_state();
    s.state = "idle";
    s.swallow_t = 0.2;
}

function wfish_particle_for(_name)
{
    var syllable = ord(string_char_at(_name, string_length(_name)));
    if (syllable >= 44032 && syllable <= 55203 && ((syllable - 44032) mod 28) != 0) return "을";
    return "를";
}

// ---- 연출 입자 ------------------------------------------------------------------------

/// 이 지점에서 가장 가까운 땅(물이 아닌 칸)까지의 거리(px). 물결·그림자를 물 위에만 그리려고 씁니다.
function wfish_water_margin(_x, _y)
{
    var col = floor(_x / 16);
    var row = floor(_y / 16);
    if (!wild_farm_is_water(col, row)) return 0;
    var lx = _x - col * 16;
    var ly = _y - row * 16;
    var w_left = wild_farm_is_water(col - 1, row);
    var w_right = wild_farm_is_water(col + 1, row);
    var w_up = wild_farm_is_water(col, row - 1);
    var w_down = wild_farm_is_water(col, row + 1);
    var edge = 24;
    if (!w_left) edge = min(edge, lx);
    if (!w_right) edge = min(edge, 16 - lx);
    if (!w_up) edge = min(edge, ly);
    if (!w_down) edge = min(edge, 16 - ly);
    if (w_left && w_up && !wild_farm_is_water(col - 1, row - 1)) edge = min(edge, point_distance(lx, ly, 0, 0));
    if (w_right && w_up && !wild_farm_is_water(col + 1, row - 1)) edge = min(edge, point_distance(lx, ly, 16, 0));
    if (w_left && w_down && !wild_farm_is_water(col - 1, row + 1)) edge = min(edge, point_distance(lx, ly, 0, 16));
    if (w_right && w_down && !wild_farm_is_water(col + 1, row + 1)) edge = min(edge, point_distance(lx, ly, 16, 16));
    return edge;
}

function wfish_ripple(_x, _y, _size = 1, _seconds = 1.1)
{
    array_push(wfish_state().ripples, { x: _x, y: _y, age: 0, max: _seconds, size: _size, lim: wfish_water_margin(_x, _y) });
}

function wfish_splash(_x, _y, _count)
{
    var list = wfish_state().splashes;
    for (var i = 0; i < _count; i++)
        array_push(list, { x: _x + random_range(-2, 2), y: _y, z: 0, vx: random_range(-26, 26), vz: random_range(34, 76), age: 0, max: random_range(0.35, 0.65) });
}

function wfish_fx_update(_s, _dt)
{
    for (var i = array_length(_s.ripples) - 1; i >= 0; i--)
    {
        _s.ripples[i].age += _dt;
        if (_s.ripples[i].age >= _s.ripples[i].max) array_delete(_s.ripples, i, 1);
    }
    for (var j = array_length(_s.splashes) - 1; j >= 0; j--)
    {
        var p = _s.splashes[j];
        p.age += _dt;
        p.x += p.vx * _dt;
        p.z += p.vz * _dt;
        p.vz -= 220 * _dt;
        if (p.age >= p.max || p.z < 0) array_delete(_s.splashes, j, 1);
    }
}

// ---- 낚싯대 끝 위치 -------------------------------------------------------------------

/// 손에 든 낚싯대(스프라이트 4번 프레임)의 끝을 방 좌표로 돌려줍니다. 손에 든 아이템 그리기와 같은 식입니다.
function wfish_rod_tip(_hero)
{
    var hand = terrain_held_hand(_hero);
    var scale = abs(_hero.image_yscale);
    var mirror = -hand.mirror;
    return { x: hand.x + (WFISH_TIP_X - 16) * scale * mirror,
             y: hand.y - 4 * scale + (WFISH_TIP_Y - 16) * scale };
}

// ---- 던지기 ---------------------------------------------------------------------------

/// 낚싯대를 들면 사거리는 주인공 둘레 5x5칸입니다. 마우스가 사거리 밖이면 가장자리 칸이 골라집니다.
function wfish_aim(_hero, _point)
{
    if (is_undefined(_point) || !variable_global_exists("wild_world") || !is_struct(global.wild_world)) return undefined;
    var world = global.wild_world;
    var cell = wild_hero_cell(_hero);
    var col = clamp(floor(_point.x / 16), max(0, cell.col - WFISH_RANGE_TILES), min(world.columns - 1, cell.col + WFISH_RANGE_TILES));
    var row = clamp(floor(_point.y / 16), max(0, cell.row - WFISH_RANGE_TILES), min(world.rows - 1, cell.row + WFISH_RANGE_TILES));
    return { col: col, row: row, x: col * 16, y: row * 16, inst: noone };
}

/// 지금 선택한 핫바 칸이 나무 낚싯대인지 (타일 커서 그림 고르기용).
function wfish_rod_selected()
{
    if (room != rm_survival) return false;
    var hero = instance_find(obj_main_chr_girl, 0);
    return hero != noone && wfish_holding_rod(hero);
}

/// obj_wild_controller Step에서 부릅니다. 낚싯대를 들고 커서가 가리키는 물 칸을 우클릭하면 그 칸으로 던지고 true를 돌려줍니다.
function wfish_cast_step(_hero, _hover, _controller)
{
    var s = wfish_state();
    if (s.state != "idle" || s.swallow_t > 0 || is_undefined(_hover)) return false;
    if (!mouse_check_button_pressed(mb_right) || !wfish_holding_rod(_hero)) return false;

    var col = _hover.col;
    var row = _hover.row;
    if (!wild_farm_is_water(col, row)) return false;
    var tx = col * 16 + 8;
    var ty = row * 16 + 8;
    var distance = point_distance(_hero.x, wild_hero_feet(_hero), tx, ty);

    // 던질 때마다 새로 정합니다 (물결·물방울·화면 확대 상태만 이어받습니다).
    var fresh = wfish_new_state();
    fresh.ripples = s.ripples;
    fresh.splashes = s.splashes;
    fresh.zoom = s.zoom; fresh.zw = s.zw; fresh.zh = s.zh;
    global.wfish = fresh;
    s = fresh;

    var dx = tx - _hero.x;
    var dy = ty - wild_hero_feet(_hero);
    if (abs(dx) >= abs(dy)) _hero.facing = dx >= 0 ? HeroFacing.Right : HeroFacing.Left;
    else _hero.facing = dy >= 0 ? HeroFacing.Down : HeroFacing.Up;
    _hero.start_attack();
    sfx_play(snd_fishing_casting, 0.04);   // 낚싯줄을 던지는 소리

    var tip = wfish_rod_tip(_hero);
    s.state = "cast";
    s.col = col; s.row = row; s.tx = tx; s.ty = ty;
    s.fx = tip.x; s.fy = tip.y; s.bx = tip.x; s.by = tip.y;
    s.arc = 10 + distance * 0.3;
    s.input_lock = 0.3;

    var profile = wfish_rod_profile();
    s.wait = random_range(profile.wait_min, profile.wait_max) * skill_fish_wait_multiplier();   // 낚시 스킬 "빠른 입질"
    // 가짜 입질: 0~2번, 진짜 입질 직전은 피합니다.
    var nibble_count = s.wait > 2.6 ? irandom(1) : 0;
    for (var i = 0; i < nibble_count; i++) array_push(s.nibbles, random_range(0.5, max(0.6, s.wait - 0.9)));
    array_sort(s.nibbles, true);
    return true;
}

// ---- 물고기 고르기 ----------------------------------------------------------------------

function wfish_pick(_s)
{
    if (random(1) < WFISH_JUNK_CHANCE && !is_undefined(inventory_get_item("obj_wood")))
        return { id: "obj_wood", name: "나뭇가지", tier: 5, junk: true, qty: irandom_range(1, 2) };

    var profile = wfish_rod_profile();
    // 던진 거리, 연속 성공, 시간대와 상관없이 낚싯대의 티어별 확률로만 정해집니다.

    var list = wfish_catalog();
    var counts = [0, 0, 0, 0, 0];
    for (var i = 0; i < array_length(list); i++)
        if (!is_undefined(inventory_get_item(list[i].id))) counts[list[i].tier - 1]++;

    var weights = [0, 0, 0, 0, 0];
    var total = 0;
    for (var t = 0; t < 5; t++)
    {
        if (counts[t] <= 0) continue;
        weights[t] = max(0, profile.tier_weights[t]) * (t <= 2 ? skill_fish_rare_multiplier() : 1);   // "대어의 예감": 1~3티어 확률 증가
        total += weights[t];
    }
    if (total <= 0) return undefined;
    var roll = random(total);
    var tier = 5;
    for (var t2 = 0; t2 < 5; t2++)
    {
        if (roll < weights[t2]) { tier = t2 + 1; break; }
        roll -= weights[t2];
    }
    var pool = [];
    for (var k = 0; k < array_length(list); k++)
        if (list[k].tier == tier && !is_undefined(inventory_get_item(list[k].id))) array_push(pool, list[k]);
    if (array_length(pool) == 0) return undefined;
    var entry = pool[irandom(array_length(pool) - 1)];
    return { id: entry.id, name: entry.name, tier: entry.tier, junk: false, qty: 1 };
}

// ---- 진행 -----------------------------------------------------------------------------

/// 겨루기 중에는 화면이 확대되고, 끝나면 원래 확대 단계로 돌아옵니다.
function wfish_zoom_update(_s, _dt)
{
    var goal = _s.state == "reel" ? 0.78 : 1;
    if (_s.zoom == 1 && goal == 1) return;
    var camera = view_camera[0];
    if (camera == -1) return;
    if (_s.zoom == 1 || _s.zw <= 0)
    {
        _s.zw = camera_get_view_width(camera) / max(0.01, _s.zoom);
        _s.zh = camera_get_view_height(camera) / max(0.01, _s.zoom);
    }
    _s.zoom = lerp(_s.zoom, goal, clamp(_dt * 6, 0, 1));
    if (abs(_s.zoom - goal) < 0.004) _s.zoom = goal;
    if (_s.zoom == 1)
    {
        _s.zw = 0; _s.zh = 0;
        camera_zoom_apply();
    }
    else camera_set_view_size(camera, _s.zw * _s.zoom, _s.zh * _s.zoom);
}

/// obj_wild_controller Step에서 매 프레임 부릅니다 (_dt는 초).
function wfish_update(_hero, _dt)
{
    var s = wfish_state();
    // 일시정지(ESC)·로딩 중에는 낚시를 그대로 멈춰 둡니다. 끊지 않습니다.
    if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) return;
    // 인벤토리 그림: 1번 프레임, 줄을 던진 동안은 2번 프레임
    var rod_item = inventory_get_item(WFISH_ROD);
    if (!is_undefined(rod_item)) rod_item.sprite_frame = s.state != "idle" ? 1 : 0;
    s.notice_t = max(0, s.notice_t - _dt);
    s.swallow_t = max(0, s.swallow_t - _dt);
    s.input_lock = max(0, s.input_lock - _dt);
    s.shake = max(0, s.shake - _dt);
    wfish_fx_update(s, _dt);

    // 낚시가 끝나는 경우
    if (s.state != "idle")
    {
        if (player_is_dead() || _hero.inventory_open || !wfish_holding_rod(_hero)
            || (variable_global_exists("developer") && global.developer.open)
            || keyboard_check_pressed(vk_tab) || wfish_slot_input()
            || point_distance(_hero.x, wild_hero_feet(_hero), s.tx, s.ty) > WFISH_LEAVE_DISTANCE)
        {
            wfish_end();
        }
    }
    wfish_zoom_update(s, _dt);
    if (s.state == "idle") return;

    s.t += _dt;
    var tip = wfish_rod_tip(_hero);
    var profile = wfish_rod_profile();
    switch (s.state)
    {
        case "cast":
        {
            var progress = clamp(s.t / WFISH_CAST_SECONDS, 0, 1);
            s.bx = lerp(s.fx, s.tx, progress);
            s.by = lerp(s.fy, s.ty, progress) - sin(progress * pi) * s.arc;
            if (progress >= 1)
            {
                s.state = "wait"; s.t = 0;
                s.bx = s.tx; s.by = s.ty;
                wfish_splash(s.tx, s.ty, 6);
                wfish_ripple(s.tx, s.ty, 1.2, 1.2);
                sfx_play(snd_fishing_water, 0.04);   // 찌가 물에 닿는 소리
            }
            break;
        }
        case "wait":
        {
            // 가짜 입질: 찌가 살짝 흔들리고 잔물결이 입니다.
            if (s.nib_i < array_length(s.nibbles) && s.t >= s.nibbles[s.nib_i])
            {
                s.nib_i++;
                s.nib_t = 0.4;
                wfish_ripple(s.tx, s.ty, 0.7, 0.7);
            }
            var dip = 0;
            if (s.nib_t > 0)
            {
                s.nib_t = max(0, s.nib_t - _dt);
                dip = sin((1 - s.nib_t / 0.4) * pi) * 2.2;
            }
            s.bx = s.tx;
            s.by = s.ty + sin(s.t * 3) * 0.4 + dip;
            s.ripple_t += _dt;
            if (s.ripple_t >= 1.6) { s.ripple_t = 0; wfish_ripple(s.tx, s.ty, 0.8, 1.4); }
            if (s.input_lock <= 0 && wfish_click_pressed())
            {
                wfish_end();   // 클릭하면 낚싯줄을 거둡니다
                break;
            }
            if (s.t >= s.wait)
            {
                var fish = wfish_pick(s);
                if (is_undefined(fish)) { wfish_end(); break; }
                s.fish = fish;
                s.tier = fish.tier;
                s.state = "bite"; s.t = 0;
                s.bite_len = wfish_fight_profile(fish.tier).bite + skill_fish_bite_bonus();   // "침착한 손"
                wfish_splash(s.tx, s.ty, 10);
                wfish_ripple(s.tx, s.ty, 1.4, 0.9);
                sfx_play(snd_fishing_water, 0.04);   // 입질 물소리
            }
            break;
        }
        case "bite":
        {
            s.bx = s.tx;
            s.by = s.ty + 3 + sin(s.t * 40) * 0.8;
            if (s.input_lock <= 0 && wfish_click_pressed())
            {
                s.perfect = s.t <= 0.25;
                wfish_splash(s.tx, s.ty, 8);
                if (s.fish.junk)
                {
                    s.state = "catch"; s.t = 0;
                    s.px = s.tx; s.py = s.ty;
                    sfx_play(snd_fishing, 0.04);   // 낚아 올리는 소리
                }
                else
                {
                    s.state = "reel"; s.t = 0;
                    var start_fight = wfish_fight_profile(s.fish.tier);
                    s.progress = s.perfect ? 40 : 25;
                    s.tension = 50;
                    s.zone = 50;
                    s.mode = "calm"; s.mode_t = 0;
                    s.mode_len = random_range(start_fight.calm_min, start_fight.calm_max);
                    s.angle = random(360);
                    s.fish_x = s.tx; s.fish_y = s.ty;
                    s.shake = 0.15;
                }
                break;
            }
            if (s.t >= s.bite_len) wfish_end();   // 놓치면 물고기가 도망칩니다
            break;
        }
        case "reel":
        {
            var fight = wfish_fight_profile(s.tier);
            s.reeling = wfish_hold();
            // 물고기 행동: 잠잠함 -> 경고(테두리 노랑) -> 날뜀(테두리 빨강) -> 잠잠함
            s.mode_t += _dt;
            if (s.mode == "calm" && s.mode_t >= s.mode_len)
            {
                s.mode = "warn"; s.mode_t = 0; s.mode_len = fight.warn;
                s.dir = choose(-1, 1);    // 날뛸 때 장력이 끌려갈 방향 (+1 오른쪽, -1 왼쪽)
                wfish_ripple(s.fish_x, s.fish_y, 1, 0.8);
            }
            else if (s.mode == "warn" && s.mode_t >= s.mode_len)
            {
                s.mode = "dash"; s.mode_t = 0; s.mode_len = fight.dash;
                wfish_splash(s.fish_x, s.fish_y, 8);
                s.shake = 0.2;
            }
            else if (s.mode == "dash" && s.mode_t >= s.mode_len)
            {
                s.mode = "calm"; s.mode_t = 0;
                s.mode_len = random_range(fight.calm_min, fight.calm_max);
            }

            // 장력: 누르면 오른쪽, 떼면 왼쪽으로 움직입니다. 평소에는 조금씩 흔들리고, 날뛰면 한쪽으로 끌려갑니다.
            var push = s.reeling ? 34 : -34;
            var drift = s.mode == "dash" ? s.dir * fight.drift : sin(s.t * 3.1) * fight.wobble;
            s.tension += (push + drift) * _dt;
            // 초록 구간(물고기가 노리는 자리)이 좌우로 떠다닙니다. 바늘을 그 안에 두면 가장 잘 감깁니다.
            s.zone = 50 + (sin(s.t * 1.4) * 0.6 + sin(s.t * 2.7 + 1.3) * 0.4) * fight.wander;
            var zone_gap = abs(s.tension - s.zone);
            var zone_rate = zone_gap <= 14 ? 1 : (zone_gap <= 32 ? 0.5 : 0.12);
            if (s.reeling) s.progress += fight.rate * zone_rate * _dt;
            else s.progress -= fight.decay * _dt;

            // 물고기 움직임 (그림용). 땅 위로 올라오지 않도록 물 가장자리에서 되돌립니다.
            s.angle += _dt * (110 + (s.mode == "dash" ? 260 : 0));
            var off_goal = s.mode == "dash" ? s.dir * 12 : 0;
            s.fish_off = lerp(s.fish_off, off_goal, clamp(_dt * 9, 0, 1));
            var radius = 8 - s.progress * 0.04;
            var goal_x = s.tx + dcos(s.angle) * radius * 0.6 + s.fish_off;
            var goal_y = s.ty + dsin(s.angle) * radius * 0.35;
            for (var guard = 0; guard < 4 && wfish_water_margin(goal_x, goal_y) < 4; guard++)
            {
                goal_x = lerp(goal_x, s.tx, 0.5);
                goal_y = lerp(goal_y, s.ty, 0.5);
            }
            s.fish_x = goal_x;
            s.fish_y = goal_y;
            var pull = clamp(s.progress / 100, 0, 1) * 0.3;
            s.bx = lerp(s.fish_x, tip.x, pull);
            s.by = lerp(s.fish_y, tip.y, pull);
            s.ripple_t += _dt;
            if (s.ripple_t >= (s.mode == "dash" ? 0.12 : 0.3))
            {
                s.ripple_t = 0;
                wfish_ripple(s.fish_x, s.fish_y, s.mode == "dash" ? 1.1 : 0.7, 0.8);
            }

            // 장력 막대의 왼쪽 끝·오른쪽 끝에 닿으면 줄이 끊어지고, 감은 양이 0이면 놓칩니다.
            if (s.tension <= 0 || s.tension >= 100 || s.progress <= 0) { wfish_end(); break; }
            if (s.progress >= 100)
            {
                s.state = "catch"; s.t = 0;
                s.px = s.bx; s.py = s.by;
                sfx_play(snd_fishing, 0.04);   // 낚아 올리는 소리
                s.progress = 100;
                wfish_splash(s.bx, s.by, 12);
            }
            break;
        }
        case "catch":
        {
            var flight = clamp(s.t / WFISH_CATCH_SECONDS, 0, 1);
            var head_y = _hero.y - sprite_get_yoffset(_hero.sprite_index) * abs(_hero.image_yscale) * 0.4;
            s.px = lerp(s.bx, _hero.x, flight);
            s.py = lerp(s.by, head_y, flight) - sin(flight * pi) * 26;
            if (flight >= 1) wfish_grant(_hero);
            break;
        }
    }
}

/// 잡은 것을 가방에 넣고 낚았다는 문구를 띄웁니다.
function wfish_grant(_hero)
{
    var s = wfish_state();
    var fish = s.fish;
    var quantity = fish.junk ? fish.qty : 1;
    if (!fish.junk && random(1) < skill_fish_double_chance()) quantity = 2;   // "겹낚시"
    if (!fish.junk && skill_fish_xp() > 0) player_stats_add_xp(skill_fish_xp());   // "낚시 수련"
    var left = inventory_stack_add(fish.id, quantity);
    // 가방이 가득 차면 발치에 떨어뜨립니다.
    if (left > 0) wild_resource_drop(fish.id, left, { x: _hero.x, y: wild_hero_feet(_hero) - 6 });
    inventory_notify_gain(fish.id, quantity - left);
    sfx_play(snd_pickup_item, 0.1);

    s.state = "idle";
    s.swallow_t = 0.2;
    if (fish.junk)
    {
        wfish_say("나뭇가지를 건졌습니다.", true);
        return;
    }
    var sub = wfish_tier_label(fish.tier);
    if (s.perfect) sub += " · 완벽한 챔질";
    wfish_say(fish.name + wfish_particle_for(fish.name) + " 낚았습니다.", true, sub);
}

// ---- 월드 그리기 (주인공 Draw 안에서 부릅니다) ---------------------------------------------

function wfish_draw_world(_hero)
{
    if (room != rm_survival) return;
    var s = wfish_state();
    var old_colour = draw_get_color();
    var old_alpha = draw_get_alpha();

    // 잔물결
    draw_set_color(make_color_rgb(205, 235, 240));
    for (var i = 0; i < array_length(s.ripples); i++)
    {
        var r = s.ripples[i];
        var p = r.age / r.max;
        var radius = min((2 + p * 9) * r.size, max(0, r.lim - 1));
        if (radius < 1) continue;
        draw_set_alpha((1 - p) * 0.75);
        draw_ellipse(r.x - radius, r.y - radius * 0.5, r.x + radius, r.y + radius * 0.5, true);
    }
    // 물방울
    draw_set_alpha(0.9);
    draw_set_color(make_color_rgb(225, 245, 250));
    for (var j = 0; j < array_length(s.splashes); j++)
    {
        var d = s.splashes[j];
        draw_rectangle(d.x, d.y - d.z, d.x + 1, d.y - d.z + 1, false);
    }
    draw_set_alpha(1);

    if (s.state == "idle")
    {
        draw_set_color(old_colour);
        draw_set_alpha(old_alpha);
        return;
    }
    var tip = wfish_rod_tip(_hero);

    // 물고기 그림자 (겨루기): 물 위에서만 보이도록 크기를 물 가장자리에 맞춰 줄입니다.
    if (s.state == "reel")
    {
        var body = min(4 + (5 - s.tier) * 1.4, wfish_water_margin(s.fish_x, s.fish_y) - 1);
        if (body >= 2)
        {
            draw_set_alpha(0.42);
            draw_set_color(make_color_rgb(18, 40, 58));
            draw_ellipse(s.fish_x - body, s.fish_y - body * 0.42, s.fish_x + body, s.fish_y + body * 0.42, false);
            var tail_x = s.fish_x - sign(s.dir) * body * 0.9;
            var tail_size = body * 0.4;
            if (wfish_water_margin(tail_x, s.fish_y) > tail_size + 1)
                draw_ellipse(tail_x - tail_size, s.fish_y - tail_size * 0.5, tail_x + tail_size, s.fish_y + tail_size * 0.5, false);
            draw_set_alpha(1);
        }
    }

    // 낚싯줄: 장력이 높을수록 팽팽하고 붉어집니다.
    var end_x = s.state == "catch" ? s.px : s.bx;
    var end_y = s.state == "catch" ? s.py : s.by;
    var tense = s.state == "reel" ? clamp(s.tension / 100, 0, 1) : 0;
    var sag = s.state == "reel" ? (1 - tense) * 5 : (s.state == "cast" ? 1 : 4);
    var line_colour = make_color_rgb(235, 228, 205);
    if (tense > 0.75) line_colour = merge_colour(make_color_rgb(235, 228, 205), make_color_rgb(230, 70, 55), (current_time mod 200) < 100 ? 1 : 0.4);
    draw_set_color(line_colour);
    draw_set_alpha(0.95);
    var previous_x = tip.x;
    var previous_y = tip.y;
    for (var n = 1; n <= 8; n++)
    {
        var u = n / 8;
        var lx = lerp(tip.x, end_x, u);
        var ly = lerp(tip.y, end_y, u) + sin(u * pi) * sag;
        draw_line(previous_x, previous_y, lx, ly);
        previous_x = lx;
        previous_y = ly;
    }
    draw_set_alpha(1);

    if (s.state == "catch")
    {
        // 낚은 물고기가 주인공 쪽으로 날아옵니다.
        var item = inventory_get_item(s.fish.id);
        if (!is_undefined(item) && sprite_exists(item.sprite))
        {
            var spin = sin(s.t * 18) * 14;
            draw_sprite_ext(item.sprite, 0, s.px, s.py, 0.7, 0.7, spin, c_white, 1);
        }
    }
    else
    {
        // 찌
        var bob_x = s.bx;
        var bob_y = s.by;
        draw_set_color(make_color_rgb(40, 30, 26));
        draw_rectangle(bob_x - 2, bob_y - 3, bob_x + 2, bob_y + 2, false);
        draw_set_color(make_color_rgb(216, 62, 52));
        draw_rectangle(bob_x - 1, bob_y - 3, bob_x + 1, bob_y - 1, false);
        draw_set_color(make_color_rgb(244, 238, 222));
        draw_rectangle(bob_x - 1, bob_y, bob_x + 1, bob_y + 1, false);
        draw_rectangle(bob_x, bob_y - 6, bob_x, bob_y - 4, false);
    }

    // 입질 느낌표
    if (s.state == "bite")
    {
        var mark_y = s.ty - 15 - abs(sin(s.t * 14)) * 2;
        draw_set_color(make_color_rgb(40, 24, 18));
        draw_rectangle(s.tx - 2, mark_y - 1, s.tx + 2, mark_y + 6, false);
        draw_rectangle(s.tx - 2, mark_y + 8, s.tx + 2, mark_y + 11, false);
        draw_set_color(make_color_rgb(255, 226, 92));
        draw_rectangle(s.tx - 1, mark_y, s.tx + 1, mark_y + 5, false);
        draw_rectangle(s.tx - 1, mark_y + 9, s.tx + 1, mark_y + 10, false);
    }

    draw_set_color(old_colour);
    draw_set_alpha(old_alpha);
}

// ---- 화면(GUI) 그리기 (주인공 Draw GUI 안에서 부릅니다) -----------------------------------

function wfish_draw_rect(_x1, _y1, _x2, _y2, _colour)
{
    draw_set_color(_colour);
    draw_rectangle(_x1, _y1, _x2, _y2, false);
}

/// 작은 물고기 그림 (오른쪽을 보고 있는 모양). _x,_y는 몸통 가운데입니다.
function wfish_draw_fish_icon(_x, _y, _scale, _colour)
{
    var ink = make_color_rgb(27, 24, 22);
    // 테두리
    wfish_draw_rect(_x - 5 * _scale, _y - 3 * _scale, _x + 4 * _scale, _y + 3 * _scale, ink);
    draw_set_color(ink);
    draw_triangle(_x - 4 * _scale, _y, _x - 8 * _scale, _y - 4 * _scale, _x - 8 * _scale, _y + 4 * _scale, false);
    // 몸통과 꼬리
    wfish_draw_rect(_x - 4 * _scale, _y - 2 * _scale, _x + 3 * _scale, _y + 2 * _scale, _colour);
    draw_set_color(_colour);
    draw_triangle(_x - 4 * _scale, _y, _x - 7 * _scale, _y - 3 * _scale, _x - 7 * _scale, _y + 3 * _scale, false);
    // 배와 눈
    draw_set_alpha(0.35);
    wfish_draw_rect(_x - 3 * _scale, _y + 1 * _scale, _x + 3 * _scale, _y + 2 * _scale, c_white);
    draw_set_alpha(1);
    wfish_draw_rect(_x + 1 * _scale, _y - 1 * _scale, _x + 2 * _scale, _y, ink);
}

function wfish_draw_gui(_hero)
{
    if (room != rm_survival || _hero.inventory_open || view_camera[0] == -1) return;
    var s = wfish_state();
    if (s.state == "idle" && s.notice_t <= 0) return;
    // 일시정지 중에는 낚시 화면을 숨깁니다.
    if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) return;

    var old_colour = draw_get_color(); var old_alpha = draw_get_alpha(); var old_font = draw_get_font();
    var old_halign = draw_get_halign(); var old_valign = draw_get_valign(); var old_filter = gpu_get_texfilter();
    gpu_set_texfilter(false); draw_set_alpha(1); draw_set_font(_hero.inventory_font);
    draw_set_halign(fa_center); draw_set_valign(fa_middle);

    var gui_width = display_get_gui_width();
    var gui_height = display_get_gui_height();
    var scale = max(1, floor(min(gui_width / 960, gui_height / 540)));
    var camera = view_camera[0];
    var centre_x = (_hero.x - camera_get_view_x(camera)) * gui_width / camera_get_view_width(camera);
    var head_y = _hero.y - sprite_get_yoffset(_hero.sprite_index) * abs(_hero.image_yscale);
    var top_y = (head_y - camera_get_view_y(camera)) * gui_height / camera_get_view_height(camera);
    var shake_x = s.shake > 0 ? random_range(-1, 1) * scale : 0;

    // 겨루기: 문구 없이 장식된 나무 틀 안에 장력 막대와 감은 양 막대만 보입니다. 테두리 빛이 물고기 상태를 알려 줍니다.
    if (s.state == "reel")
    {
        var panel_w = 136;
        var panel_h = 44;
        var left = round(clamp(centre_x - panel_w * scale / 2, 6, max(6, gui_width - panel_w * scale - 6))) + shake_x;
        var top = round(clamp(top_y - (panel_h + 14) * scale, 6, max(6, gui_height - panel_h * scale - 6)));
        var ink = make_color_rgb(27, 24, 22);
        // 겉 테두리 + 나무 틀 (위는 밝게, 아래는 어둡게)
        wfish_draw_rect(left - scale, top - scale, left + (panel_w + 1) * scale, top + (panel_h + 1) * scale, ink);
        wfish_draw_rect(left, top, left + panel_w * scale, top + panel_h * scale, make_color_rgb(158, 107, 59));
        wfish_draw_rect(left, top, left + panel_w * scale, top + 2 * scale, make_color_rgb(204, 150, 90));
        wfish_draw_rect(left, top + (panel_h - 2) * scale, left + panel_w * scale, top + panel_h * scale, make_color_rgb(110, 72, 40));
        wfish_draw_rect(left + 3 * scale, top + 3 * scale, left + (panel_w - 3) * scale, top + (panel_h - 3) * scale, ink);
        wfish_draw_rect(left + 4 * scale, top + 4 * scale, left + (panel_w - 4) * scale, top + (panel_h - 4) * scale, make_color_rgb(48, 33, 24));
        // 모서리 못
        var rivet = make_color_rgb(238, 188, 94);
        wfish_draw_rect(left + 1 * scale, top + 1 * scale, left + 3 * scale, top + 3 * scale, rivet);
        wfish_draw_rect(left + (panel_w - 3) * scale, top + 1 * scale, left + (panel_w - 1) * scale, top + 3 * scale, rivet);
        wfish_draw_rect(left + 1 * scale, top + (panel_h - 3) * scale, left + 3 * scale, top + (panel_h - 1) * scale, rivet);
        wfish_draw_rect(left + (panel_w - 3) * scale, top + (panel_h - 3) * scale, left + (panel_w - 1) * scale, top + (panel_h - 1) * scale, rivet);
        // 물고기 상태 빛: 경고는 노랑, 날뜀은 빨강으로 틀 안쪽이 번쩍입니다.
        if (s.mode == "warn" || s.mode == "dash")
        {
            var glow = s.mode == "warn" ? make_color_rgb(255, 214, 90) : make_color_rgb(235, 70, 55);
            draw_set_alpha(((current_time mod (s.mode == "warn" ? 220 : 150)) < (s.mode == "warn" ? 110 : 75)) ? 0.95 : 0.35);
            draw_set_color(glow);
            draw_rectangle(left + 3 * scale, top + 3 * scale, left + (panel_w - 3) * scale, top + (panel_h - 3) * scale, true);
            draw_rectangle(left + 4 * scale, top + 4 * scale, left + (panel_w - 4) * scale, top + (panel_h - 4) * scale, true);
            draw_set_alpha(1);
        }

        // 장력 막대: 초록 구간(떠다님) / 양옆 노랑 / 그 밖은 빨강. 왼쪽 끝·오른쪽 끝에 닿으면 실패입니다.
        var bar_l = left + 10 * scale;
        var bar_r = left + (panel_w - 10) * scale;
        var bar_w = bar_r - bar_l;
        var bar_t = top + 9 * scale;
        var bar_b = top + 20 * scale;
        wfish_draw_rect(bar_l - scale, bar_t - scale, bar_r + scale, bar_b + scale, ink);
        var zone_red = make_color_rgb(182, 62, 50);
        var zone_yellow = make_color_rgb(222, 184, 74);
        var zone_green = make_color_rgb(104, 184, 96);
        var in_green = abs(s.tension - s.zone) <= 14;
        if (in_green && (current_time mod 300) < 150) zone_green = make_color_rgb(140, 220, 128);
        var green_a = clamp(s.zone - 14, 0, 100) / 100;
        var green_b = clamp(s.zone + 14, 0, 100) / 100;
        var yellow_a = clamp(s.zone - 32, 0, 100) / 100;
        var yellow_b = clamp(s.zone + 32, 0, 100) / 100;
        wfish_draw_rect(bar_l, bar_t, bar_r, bar_b, zone_red);
        wfish_draw_rect(bar_l + bar_w * yellow_a, bar_t, bar_l + bar_w * yellow_b, bar_b, zone_yellow);
        wfish_draw_rect(bar_l + bar_w * green_a, bar_t, bar_l + bar_w * green_b, bar_b, zone_green);
        // 입체감: 위쪽 밝은 줄, 아래쪽 어두운 줄
        draw_set_alpha(0.28);
        wfish_draw_rect(bar_l, bar_t, bar_r, bar_t + 2 * scale, c_white);
        wfish_draw_rect(bar_l, bar_b - 2 * scale, bar_r, bar_b, c_black);
        draw_set_alpha(1);
        // 눈금 (25 / 50 / 75)
        for (var tick = 1; tick <= 3; tick++)
        {
            var tick_x = bar_l + bar_w * tick * 0.25;
            wfish_draw_rect(tick_x, bar_b, tick_x + scale * 0.6, bar_b + 2 * scale, make_color_rgb(190, 150, 100));
        }
        // 끝 표시: 양 끝에 닿으면 실패라는 뜻의 작은 가시 모양
        draw_set_color(make_color_rgb(235, 110, 90));
        draw_triangle(bar_l - 3 * scale, (bar_t + bar_b) * 0.5, bar_l - 1 * scale, bar_t, bar_l - 1 * scale, bar_b, false);
        draw_triangle(bar_r + 3 * scale, (bar_t + bar_b) * 0.5, bar_r + 1 * scale, bar_t, bar_r + 1 * scale, bar_b, false);
        // 바늘: 위아래 삼각형이 달린 흰 막대
        var tension_fraction = clamp(s.tension / 100, 0, 1);
        var needle = bar_l + bar_w * tension_fraction;
        wfish_draw_rect(needle - scale * 1.5, bar_t - 3 * scale, needle + scale * 1.5, bar_b + 3 * scale, ink);
        wfish_draw_rect(needle - scale * 0.5, bar_t - 3 * scale, needle + scale * 0.5, bar_b + 3 * scale, c_white);
        draw_set_color(c_white);
        draw_triangle(needle - 2.5 * scale, bar_t - 5 * scale, needle + 2.5 * scale, bar_t - 5 * scale, needle, bar_t - 2 * scale, false);
        draw_triangle(needle - 2.5 * scale, bar_b + 5 * scale, needle + 2.5 * scale, bar_b + 5 * scale, needle, bar_b + 2 * scale, false);
        // 날뛸 때 끌려갈 쪽 화살표
        if ((s.mode == "warn" || s.mode == "dash") && (current_time mod 240) < 150)
        {
            var arrow_y = (bar_t + bar_b) * 0.5;
            draw_set_color(make_color_rgb(255, 236, 170));
            if (s.dir > 0) draw_triangle(bar_r + 5 * scale, arrow_y - 3 * scale, bar_r + 5 * scale, arrow_y + 3 * scale, bar_r + 9 * scale, arrow_y, false);
            else draw_triangle(bar_l - 5 * scale, arrow_y - 3 * scale, bar_l - 5 * scale, arrow_y + 3 * scale, bar_l - 9 * scale, arrow_y, false);
        }

        // 감은 양 막대: 채워지는 끝에 물고기가 헤엄칩니다.
        var prog_t = top + 28 * scale;
        var prog_b = top + 36 * scale;
        wfish_draw_rect(bar_l - scale, prog_t - scale, bar_r + scale, prog_b + scale, ink);
        wfish_draw_rect(bar_l, prog_t, bar_r, prog_b, make_color_rgb(34, 52, 70));
        var progress_fraction = clamp(s.progress / 100, 0, 1);
        var fill_x = bar_l + bar_w * progress_fraction;
        if (progress_fraction > 0)
        {
            wfish_draw_rect(bar_l, prog_t, fill_x, prog_b, make_color_rgb(78, 148, 204));
            wfish_draw_rect(bar_l, prog_t, fill_x, prog_t + 2 * scale, make_color_rgb(150, 210, 240));
            // 물결 무늬
            draw_set_alpha(0.35);
            for (var wave = 0; wave < 8; wave++)
            {
                var wave_x = bar_l + ((wave * 17 + floor(current_time / 60)) mod max(1, floor(bar_w / scale))) * scale;
                if (wave_x < fill_x - 2 * scale) wfish_draw_rect(wave_x, prog_t + 4 * scale, wave_x + 3 * scale, prog_t + 5 * scale, c_white);
            }
            draw_set_alpha(1);
        }
        wfish_draw_fish_icon(clamp(fill_x, bar_l + 5 * scale, bar_r - 2 * scale), (prog_t + prog_b) * 0.5, scale, s.mode == "dash" ? make_color_rgb(255, 150, 120) : make_color_rgb(255, 214, 120));
    }
    // 입질: 남은 시간 막대만 보입니다 ("!"는 찌 위에 그려집니다).
    else if (s.state == "bite")
    {
        var window_w = 70;
        var window_left = centre_x - window_w * scale / 2;
        var window_top = top_y - 16 * scale;
        wfish_draw_rect(window_left - scale, window_top - scale, window_left + window_w * scale + scale, window_top + 5 * scale, make_color_rgb(27, 24, 22));
        var left_fraction = clamp(1 - s.t / s.bite_len, 0, 1);
        wfish_draw_rect(window_left, window_top, window_left + window_w * scale * left_fraction, window_top + 4 * scale,
            left_fraction > 0.4 ? make_color_rgb(109, 190, 100) : make_color_rgb(226, 84, 62));
    }
    // 낚았을 때만 문구가 나옵니다.
    else if (s.state == "idle" && s.notice_t > 0)
    {
        var fade = clamp(s.notice_t / 0.5, 0, 1);
        draw_set_alpha(fade);
        var text_x = clamp(centre_x, 120 * scale, max(120 * scale, gui_width - 120 * scale));
        draw_set_color(make_color_rgb(248, 223, 170));
        ui_draw_text_smooth(round(text_x), round(max(14 * scale, top_y - 17 * scale)), s.notice, scale, scale, 0);
        if (s.notice_sub != "")
        {
            draw_set_color(make_color_rgb(205, 226, 214));
            ui_draw_text_smooth(round(text_x), round(max(14 * scale, top_y - 6 * scale)), s.notice_sub, scale * 0.85, scale * 0.85, 0);
        }
        draw_set_alpha(1);
    }

    draw_set_color(old_colour); draw_set_alpha(old_alpha); draw_set_font(old_font);
    draw_set_halign(old_halign); draw_set_valign(old_valign); gpu_set_texfilter(old_filter);
}
