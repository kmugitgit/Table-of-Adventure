// While the map is being built, do ~30 ms of work per step and nothing else (the loading
// screen runs at a lower frame rate, but the map is ready sooner).
if (!is_undefined(wild_job))
{
    if (loading_wait > 0) { loading_wait--; exit; }
    // 다시 들어올 때(지도 재사용)는 한 번에 더 많이 해서 빨리 끝냅니다. 로딩 화면은 조금 덜 매끄럽게 움직입니다.
    if (wild_world_build_step(wild_job, wild_job.restore ? 120000 : 30000)) wild_job = undefined;
    exit;
}
if (loading_fade > 0) loading_fade = max(0, loading_fade - delta_time / 1000000 / 0.35);
// [최적화] 화면 밖 나무·돌·덤불은 꺼 둡니다 (Step/Draw 생략). 카메라가 움직이면 다시 켭니다.
wild_resources_update_active(id);

var dt = min(delta_time / 1000000, 0.05);
wild_particles_update(id, dt);
if (swing_timer > 0) swing_timer = max(0, swing_timer - dt);
hover = undefined;
hover_tile = undefined;

var hero = instance_find(obj_main_chr_girl, 0);
// 심은 지 48시간이 지난 나무 묘목은 나무가 됩니다 (scr_wild_time).
wild_saplings_step(hero);
// 주인공이 오브젝트·벽에 가려지면 그 둘레를 투명하게 (scr_see_through).
see_through_update(hero);
if (hero == noone) exit;
// 낚시(나무 낚싯대) 진행: 던지기·입질·겨루기를 갱신합니다 (scr_wild_fishing).
wfish_update(hero, dt);
if (!(instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked)) monster_spawn_step(id, hero, dt);
if (player_is_dead() || hero.inventory_open) exit;
if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) exit;
if (variable_global_exists("developer") && global.developer.open) exit;
if (variable_global_exists("minimap") && global.minimap.expanded) exit;
// 설계도를 들고 있으면 왼쪽 클릭은 건축(obj_blueprint_area)이 쓰고, 타일 커서도 숨깁니다.
if (building_blocks_attack(hero)) exit;

// Ignore the pointer while it is over the hotbar.
var over_hotbar = false;
with (hero)
{
    var layout = inventory_layout();
    over_hotbar = point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0),
        layout.x, layout.y, layout.x + layout.width * layout.scale, layout.y + layout.height * layout.scale);
}
if (over_hotbar) exit;

var point = wild_pointer_room();
if (is_undefined(point)) exit;
hover = wild_harvest_target(hero, point);

// 나무 낚싯대: 물 칸 우클릭으로 던집니다. 낚시 중에는 좌클릭 공격·경작을 하지 않습니다 (scr_wild_fishing).
// 나무 낚싯대를 들면 사거리가 주인공 둘레 5x5칸이 되고 커서도 그 안에서 고릅니다.
if (wfish_holding_rod(hero)) hover = wfish_aim(hero, point);
if (wfish_cast_step(hero, hover, id)) exit;
if (wfish_active()) exit;

// A fishing rod keeps its own click; everything else (or an empty hand) harvests.
var slot = global.inventory_slots[hero.inventory_selected_slot];
var holding_rod = false;
if (is_struct(slot))
{
    var item = inventory_get_item(slot.id);
    holding_rod = !is_undefined(item) && item.kind == "tool" && item.tool_kind == "rod";
}
// 경작: 나무 괭이·나무 물뿌리개·씨앗 우클릭, 다 자란 작물 수확 (scr_wild_farm). 했으면 이 클릭은 공격하지 않습니다.
if (!holding_rod && wild_farm_step(hero, point, hover, id)) exit;

// Holding the button keeps swinging; a swing at empty ground still plays the attack.
// Berry bushes are picked with a click (one berry each), not swung at.
var on_bush = !is_undefined(hover) && hover.inst != noone && instance_exists(hover.inst)
    && wild_resource_family(hover.inst) == "bush";
if (on_bush)
{
    if (!holding_rod && mouse_check_button_pressed(mb_left) && swing_timer <= 0)
    {
        // 수확도 공격처럼 베리 쪽을 보고 손을 휘두르며 잠깐 멈춥니다.
        var bush_dx = point.x - hero.x;
        var bush_dy = point.y - hero.y;
        if (abs(bush_dx) >= abs(bush_dy)) hero.facing = bush_dx >= 0 ? HeroFacing.Right : HeroFacing.Left;
        else hero.facing = bush_dy >= 0 ? HeroFacing.Down : HeroFacing.Up;
        if (wild_bush_pick(hero, hover.inst))
        {
            hero.start_attack();
            swing_timer = wild_harvest_rules().swing_seconds;
        }
    }
}
else if (!holding_rod && mouse_check_button(mb_left) && swing_timer <= 0)
{
    wild_hero_attack(hero, point, hover, id);
    swing_timer = wild_harvest_rules().swing_seconds;
    if (!is_undefined(hover) && hover.inst != noone && !instance_exists(hover.inst)) hover.inst = noone;
}
