// ─────────────────────────────────────────────
// 몬스터 (지금은 그린 슬라임 GreenSlime 하나)
// ─────────────────────────────────────────────
// - 스폰: 야생(rm_survival)의 시작의 숲에서만, 화면 밖 ~ 24타일 사이에 마인크래프트처럼 자동 스폰.
//   최대 수는 없고, 멀어지면 사라지는 규칙(despawn)으로 숫자가 자연스럽게 유지됩니다.
// - 중립: 먼저 맞아야 화가 나서 쫓아오고, 15타일 넘게 멀어지면 다시 중립.
// - 플레이어 사망: 3초 뒤 체력·허기·마나 절반으로 부활, 핫바를 뺀 가방 아이템은 죽은 자리에 떨어짐.
// 숫자는 모두 monster_rules() / monster_spawn_rules() 에서 바꾸면 됩니다.

/// 몬스터 종류별 수치. 새 몬스터는 여기에 한 칸 추가합니다.
function monster_rules(_kind = "green_slime")
{
    static kinds = {
        green_slime: {
            name: "그린 슬라임",
            hp: 50,
            damage: 20,
            wander_speed: 30,       // 평소 이동 속도 (초당 px, 주인공 기본은 60)
            chase_speed: 40,        // 화가 나서 쫓아올 때
            forget_tiles: 15,       // 이만큼 멀어지면 인식이 풀려 중립으로 돌아감
            attack_range: 18,       // 발끝 사이 거리(px)가 이 안이면 공격 시작/판정
            attack_cooldown: 1.5,   // 공격 후 다음 공격까지 (초)
            idle_first: 0, idle_count: 6,     // 1~6 프레임
            attack_first: 6, attack_count: 6, // 7~12 프레임
            attack_hit_frame: 9,              // 10번째 프레임에서 판정
            anim_fps: 10,
            knockback: 70,          // 맞았을 때 밀려나는 첫 속도 (초당 px)
            xp: 10,
            drop_item: "obj_GreenSlime_jelly", drop_min: 1, drop_max: 3,
            core_item: "obj_GreenSLime_core", core_chance: 0.2,   // 20% 확률로 슬라임 핵 하나
            particle_colours: [make_color_rgb(98, 196, 82), make_color_rgb(64, 150, 58), make_color_rgb(160, 230, 120)]
        }
    };
    return kinds[$ _kind];
}

/// 마인크래프트식 자동 스폰 규칙.
function monster_spawn_rules()
{
    static rules = {
        attempt_seconds: 2,     // 이 간격마다 스폰을 시도
        attempt_chance: 0.4,    // 시도 한 번이 성공할 확률
        max_monsters: 32,       // 맵 전체 몬스터 수 상한 (모든 종류 합계)
        min_tiles: 25,          // 플레이어에게서 이 거리 밖에서부터 생김
        max_tiles: 40,          // 이 거리 안까지만 생김
        screen_margin: 16,      // 화면 가장자리에서 이만큼(px) 더 바깥에 생김
        spacing_tiles: 3,       // 다른 슬라임과 이만큼은 떨어진 자리에만 생김 (겹침 방지, 수 제한 아님)
        camp_clear_tiles: 9,    // 시작 캠프(부활 지점) 주변에는 생기지 않음
        despawn_far_tiles: 70,  // 이보다 멀면 즉시 사라짐
        despawn_near_tiles: 45, // 45~70타일 사이에서는 서서히 사라짐 (스폰 구역 25~40타일보다 바깥)
        despawn_per_second: 1 / 30  // 그 구간에서 초당 사라질 확률 (화난 슬라임은 제외)
    };
    return rules;
}

/// 맵 전체 몬스터 오브젝트 목록. 새 몬스터를 만들면 여기에 추가합니다.
function monster_objects()
{
    return [GreenSlime];
}

/// 지금 맵에 있는 몬스터 수 (모든 종류 합계).
function monster_count()
{
    var objects = monster_objects();
    var total = 0;
    for (var i = 0; i < array_length(objects); i++) total += instance_number(objects[i]);
    return total;
}

/// 슬라임이 서 있는 발끝 y.
function monster_feet(_inst)
{
    return _inst.y + (sprite_get_bbox_bottom(_inst.sprite_index) - sprite_get_yoffset(_inst.sprite_index)) * _inst.image_yscale;
}

/// 발끝 사각형이 물·벽·나무/돌·건물에 걸리면 true (주인공 이동과 같은 검사).
function monster_blocked(_tilemap, _x, _feet_y)
{
    var x1 = _x - 5, y1 = _feet_y - 4, x2 = _x + 5, y2 = _feet_y;
    if (x1 < 0 || y1 < 0 || x2 >= room_width || y2 >= room_height) return true;
    if (_tilemap != -1 && terrain_water_rectangle(_tilemap, x1, y1, x2, y2)) return true;
    if (wild_resource_blocks(x1, y1, x2, y2)) return true;
    if (wild_wall_blocks(x1, y1, x2, y2)) return true;
    if (building_blocks_rect(x1, y1, x2, y2)) return true;
    return false;
}

/// _dx, _dy 만큼 움직입니다. 막히면 축마다 따로 시도해서 벽을 따라 미끄러집니다. 움직였으면 true.
function monster_move(_inst, _dx, _dy)
{
    var foot = monster_feet(_inst) - _inst.y;
    var moved = false;
    if (_dx != 0 && !monster_blocked(_inst.tilemap, _inst.x + _dx, _inst.y + foot))
    {
        _inst.x += _dx;
        moved = true;
    }
    if (_dy != 0 && !monster_blocked(_inst.tilemap, _inst.x, _inst.y + _dy + foot))
    {
        _inst.y += _dy;
        moved = true;
    }
    return moved;
}

// ---- 플레이어가 슬라임을 때릴 때 ------------------------------------------------

/// 들고 있는 장비의 "공격력"(툴팁 능력치), 없으면 맨손 피해.
function monster_player_damage(_hero)
{
    // 전투 스킬 "강타": 어떤 무기를 들어도 공격력 +N.
    var damage = wild_harvest_rules().hand_damage;
    if (_hero == noone || !instance_exists(_hero) || !variable_global_exists("inventory_slots")) return damage + skill_attack_bonus();
    if (_hero.inventory_selected_slot >= array_length(global.inventory_slots)) return damage + skill_attack_bonus();
    var slot = global.inventory_slots[_hero.inventory_selected_slot];
    if (!is_struct(slot)) return damage + skill_attack_bonus();
    var item = inventory_get_item(slot.id);
    if (is_undefined(item) || !variable_struct_exists(item, "stats")) return damage + skill_attack_bonus();
    for (var i = 0; i < array_length(item.stats); i++)
        if (item.stats[i].label == "공격력") damage = max(damage, item.stats[i].value);
    return damage + skill_attack_bonus();
}

/// 휘두르기 한 번에 맞을 슬라임: 마우스가 가리키는 슬라임 중 손이 닿는 것, 없으면 noone.
/// 손이 닿는 거리는 나무·돌과 같은 1.5타일(+슬라임 몸 반쪽).
function monster_attack_target(_hero, _point)
{
    if (is_undefined(_point)) return noone;
    var hero_feet = wild_hero_feet(_hero);
    var best = noone;
    var best_dist = 1000000;
    with (GreenSlime)
    {
        if (dying) continue;
        var feet = monster_feet(id);
        if (abs(x - _hero.x) > 34 || abs(feet - hero_feet) > 34) continue;
        // 마우스가 슬라임 근처(몸 + 6px)를 가리켜야 맞습니다.
        if (!point_in_rectangle(_point.x, _point.y, bbox_left - 6, bbox_top - 6, bbox_right + 6, bbox_bottom + 6)) continue;
        var d = point_distance(_point.x, _point.y, x, y);
        if (d < best_dist) { best = id; best_dist = d; }
    }
    return best;
}

/// 지금 마우스로 공격할 수 있는 슬라임 (흰 테두리용). 야생에서만, 쓰러졌거나 인벤토리가 열려 있으면 noone.
function monster_hover_target()
{
    if (room != rm_survival) return noone;
    var hero = instance_find(obj_main_chr_girl, 0);
    if (hero == noone || player_is_dead() || hero.inventory_open) return noone;
    return monster_attack_target(hero, wild_pointer_room());
}

/// 슬라임에게 피해를 줍니다: 흰색 플래시, 넉백, 머리 위 체력바, 화남. 죽으면 드롭·경험치.
function monster_take_hit(_monster, _hero, _damage, _controller)
{
    var rules = monster_rules(_monster.monster_kind);
    _monster.hp = max(0, _monster.hp - _damage);
    _monster.flash = 1;
    _monster.hp_bar_timer = wild_harvest_rules().hp_bar_seconds;
    _monster.angry = true;   // 중립 몬스터: 먼저 맞으면 공격하러 옵니다.
    var away = point_direction(_hero.x, wild_hero_feet(_hero), _monster.x, monster_feet(_monster));
    _monster.knock_x = lengthdir_x(rules.knockback, away);
    _monster.knock_y = lengthdir_y(rules.knockback, away);
    _monster.squash = 1;
    damage_popup_add(_monster.x, monster_feet(_monster) - 14, _damage, make_color_rgb(255, 226, 120));   // 몬스터가 받은 피해
    player_stats_on_attack_hit();
    if (_controller != noone && instance_exists(_controller))
        wild_particles_burst(_controller, _monster.x, monster_feet(_monster), 6, rules.particle_colours, 5, 40, "chip");

    // 맞으면 공격 소리, 쓰러뜨리면 죽는 소리 (monster_die)
    if (_monster.hp <= 0) monster_die(_monster, _controller);
    else sfx_play(snd_attack_slime, 0.06);
}

function monster_die(_monster, _controller)
{
    var rules = monster_rules(_monster.monster_kind);
    var feet = monster_feet(_monster);
    sfx_play(snd_death_slime, 0.04);
    if (_controller != noone && instance_exists(_controller))
    {
        wild_particles_burst(_controller, _monster.x, feet, 6, rules.particle_colours, 14, 60, "chip");
        wild_particles_burst(_controller, _monster.x, feet, 0, rules.particle_colours, 4, 20, "dust");
    }
    wild_resource_drop(rules.drop_item, irandom_range(rules.drop_min, rules.drop_max), { x: _monster.x, y: feet - 8 });
    if (variable_struct_exists(rules, "core_item") && random(1) < skill_core_chance(rules.core_chance))
        wild_resource_drop(rules.core_item, 1, { x: _monster.x, y: feet - 8 });
    player_stats_add_xp(rules.xp + skill_kill_xp_bonus());   // 전투 스킬 "전투 경험"
    instance_destroy(_monster);
}

// ---- 슬라임이 플레이어를 때릴 때 -------------------------------------------------

/// 주인공이 맞음: 체력 감소, 0.4초 무적.
function monster_hit_player(_hero, _damage, _from_x, _from_y)
{
    if (_hero == noone || !instance_exists(_hero)) return false;
    if (player_is_dead() || _hero.hurt_timer > 0) return false;
    if (variable_global_exists("developer") && variable_struct_exists(global.developer, "noclip") && global.developer.noclip) return false;
    player_stats_change("hp", -_damage);
    damage_popup_add(_hero.x, wild_hero_feet(_hero) - 28, _damage, make_color_rgb(255, 90, 80));   // 주인공이 받은 피해
    sfx_play(snd_hit, 0.05);   // 피격 소리
    screen_shake_start(0.25, 2);   // 맞으면 화면이 약간 흔들립니다 (scr_camera_zoom)
    _hero.hurt_timer = 0.4;   // 0.4초 무적 (넉백 없음)
    _hero.hurt_flash = 1;     // 흰색으로 한 번 번쩍 (주인공 Draw)
    return true;
}

/// 주인공 Step 맨 앞에서 부릅니다: 무적 시간과 넉백 이동.
function hero_hurt_step(_hero)
{
    var dt = min(delta_time / 1000000, 0.05);
    if (_hero.hurt_timer > 0) _hero.hurt_timer = max(0, _hero.hurt_timer - dt);
    if (_hero.hurt_flash > 0) _hero.hurt_flash = max(0, _hero.hurt_flash - dt / 0.15);
    if (_hero.knock_x == 0 && _hero.knock_y == 0) return;
    var foot = wild_hero_feet(_hero) - _hero.y;
    var nx = _hero.x + _hero.knock_x * dt;
    var ny = _hero.y + _hero.knock_y * dt;
    var tilemap = _hero.terrain_tilemap;
    if (!monster_blocked(tilemap, nx, _hero.y + foot)) _hero.x = nx;
    if (!monster_blocked(tilemap, _hero.x, ny + foot)) _hero.y = ny;
    _hero.depth = -round(wild_hero_feet(_hero));
    // 0.15초 정도에 멈추도록 빠르게 줄입니다.
    var decay = power(0.0005, dt);
    _hero.knock_x *= decay;
    _hero.knock_y *= decay;
    if (abs(_hero.knock_x) < 4 && abs(_hero.knock_y) < 4) { _hero.knock_x = 0; _hero.knock_y = 0; }
}

// ---- 자동 스폰 / 사라짐 ---------------------------------------------------------

/// obj_wild_controller Step 에서 부릅니다 (맵 로딩이 끝난 뒤).
function monster_spawn_step(_controller, _hero, _dt)
{
    if (room != rm_survival || _hero == noone || !instance_exists(_hero)) return;
    if (player_is_dead()) return;
    var rules = monster_spawn_rules();
    _controller.monster_spawn_timer -= _dt;
    if (_controller.monster_spawn_timer > 0) return;
    _controller.monster_spawn_timer += rules.attempt_seconds;
    if (random(1) >= rules.attempt_chance) return;
    if (monster_count() >= rules.max_monsters) return;

    var world = global.wild_world;
    if (!is_struct(world)) return;
    var ts = world.tile_size;
    var hero_feet = wild_hero_feet(_hero);
    // 화면 사각형 (+여유). 이 안에는 생기지 않습니다.
    var vx1 = 0, vy1 = 0, vx2 = 0, vy2 = 0;
    if (view_camera[0] != -1)
    {
        var cam = view_camera[0];
        vx1 = camera_get_view_x(cam) - rules.screen_margin;
        vy1 = camera_get_view_y(cam) - rules.screen_margin;
        vx2 = camera_get_view_x(cam) + camera_get_view_width(cam) + rules.screen_margin;
        vy2 = camera_get_view_y(cam) + camera_get_view_height(cam) + rules.screen_margin;
    }
    var max_dist = rules.max_tiles * ts;
    for (var attempt = 0; attempt < 8; attempt++)
    {
        var angle = random(360);
        var dist = random_range(rules.min_tiles * ts, max_dist);
        var fx = _hero.x + lengthdir_x(dist, angle);
        var fy = hero_feet + lengthdir_y(dist, angle);
        if (point_in_rectangle(fx, fy, vx1, vy1, vx2, vy2)) continue;
        if (fx < 16 || fy < 16 || fx > room_width - 16 || fy > room_height - 16) continue;
        var biome = wild_world_biome_at(fx, fy);
        if (is_undefined(biome) || biome.id != "start_forest") continue;
        if (point_distance(fx, fy, world.spawn_x, world.spawn_y) < rules.camp_clear_tiles * ts) continue;
        if (monster_blocked(_hero.terrain_tilemap, fx, fy)) continue;
        var crowded = false;
        with (GreenSlime) if (point_distance(x, monster_feet(id), fx, fy) < rules.spacing_tiles * ts) crowded = true;
        if (crowded) continue;
        var foot = sprite_get_bbox_bottom(spr_GreenSlime) - sprite_get_yoffset(spr_GreenSlime);
        instance_create_depth(fx, fy - foot, -round(fy), GreenSlime);
        return;
    }
}


/// 멀리 떨어진 슬라임을 치웁니다 (마인크래프트 despawn). 사라졌으면 true.
function monster_despawn_check(_monster, _hero, _dt)
{
    if (_monster.angry) return false;
    var rules = monster_spawn_rules();
    var ts = 16;
    var d = point_distance(_monster.x, monster_feet(_monster), _hero.x, wild_hero_feet(_hero));
    if (d > rules.despawn_far_tiles * ts || (d > rules.despawn_near_tiles * ts && random(1) < rules.despawn_per_second * _dt))
    {
        instance_destroy(_monster);
        return true;
    }
    return false;
}

// ---- 플레이어 사망과 부활 -------------------------------------------------------

function player_is_dead()
{
    return variable_global_exists("player_death") && is_struct(global.player_death);
}

/// 주인공 Step 맨 앞에서 부릅니다. 죽어 있는 동안(부활 대기 3초) true를 돌려주면 Step을 끝냅니다.
function player_death_step(_hero)
{
    if (room != rm_survival) return false;
    if (room == rm_survival && wild_world_loading()) return false;
    player_stats_initialize();

    if (!player_is_dead())
    {
        if (global.player_stats.hp > 0) return false;
        player_death_begin(_hero);
    }
    var death = global.player_death;
    // 메뉴로 멈춘 동안에는 시간이 흐르지 않습니다.
    if (!(instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked))
        death.timer += min(delta_time / 1000000, 0.05);
    _hero.knock_x = 0;
    _hero.knock_y = 0;
    _hero.attack_timer = 0;
    _hero.image_index = _hero.idle_frames[_hero.facing];
    if (death.timer >= death.seconds) player_respawn(_hero);
    return true;
}

/// 쓰러짐: 인벤토리를 닫고, 핫바(맨 윗줄 9칸)를 뺀 모든 칸의 아이템을 죽은 자리에 떨어뜨립니다.
function player_death_begin(_hero)
{
    global.player_death = { timer: 0, seconds: 3, room_id: room };
    with (_hero)
    {
        if (inventory_open) inventory_close();
        inventory_cancel_hold(id);
        // 들고 있던 칸이 돌아갈 자리가 없으면 그것도 떨어뜨립니다.
        if (is_struct(inventory_held_stack))
        {
            var feet0 = item_drop_hero_point(id);
            item_drop_create(inventory_held_stack.id, inventory_held_stack.quantity, feet0.x, feet0.y,
                room_get_name(room), inventory_held_stack, false);
            inventory_held_stack = undefined;
            inventory_held_source = -1;
        }
    }
    var feet = item_drop_hero_point(_hero);
    var hotbar = _hero.inventory_columns;
    for (var i = hotbar; i < array_length(global.inventory_slots); i++)
    {
        var slot = global.inventory_slots[i];
        if (!is_struct(slot)) continue;
        item_drop_create(slot.id, slot.quantity, feet.x + random_range(-14, 14), feet.y + random_range(-8, 8),
            room_get_name(room), slot, false);   // false: 직접 버린 것처럼, 한 번 멀어졌다 와야 주울 수 있음
        global.inventory_slots[i] = undefined;
    }
    // 화가 난 슬라임은 모두 중립으로 돌아갑니다.
    with (GreenSlime) { angry = false; state = "idle"; state_time = 0; }
}

/// 부활: 체력·허기·마나는 최대치의 절반. 야생이면 시작 캠프, 그 밖의 방이면 방 시작 위치.
function player_respawn(_hero)
{
    global.player_death = undefined;
    var s = global.player_stats;
    s.hp = s.hp_max * 0.5;
    s.hunger = s.hunger_max * 0.5;
    s.mana = s.mana_max * 0.5;
    var foot = wild_hero_feet(_hero) - _hero.y;
    if (room == rm_survival && variable_global_exists("wild_world") && is_struct(global.wild_world))
    {
        _hero.x = global.wild_world.spawn_x;
        _hero.y = global.wild_world.spawn_y - foot;
    }
    else
    {
        _hero.x = _hero.xstart;
        _hero.y = _hero.ystart;
    }
    _hero.depth = -round(_hero.y + foot);
    _hero.hurt_timer = 0.4;
    _hero.facing = HeroFacing.Down;
    _hero.walk_phase = 0;
    // 카메라도 바로 옮깁니다.
    if (view_enabled && view_camera[0] != -1)
    {
        var cam = view_camera[0];
        var w = camera_get_view_width(cam), h = camera_get_view_height(cam);
        camera_set_view_pos(cam, clamp(_hero.x - w * 0.5, 0, max(0, room_width - w)),
            clamp(_hero.y - h * 0.5, 0, max(0, room_height - h)));
    }
}

/// 죽어 있는 3초 동안 화면을 어둡게 하고 "쓰러졌습니다"를 보여 줍니다 (주인공 Draw GUI End).
function player_death_draw_gui(_hero)
{
    if (!player_is_dead()) return;
    var death = global.player_death;
    var t = clamp(death.timer / 0.6, 0, 1);
    var gw = display_get_gui_width(), gh = display_get_gui_height();
    var old_colour = draw_get_color(), old_alpha = draw_get_alpha();
    var old_font = draw_get_font(), old_h = draw_get_halign(), old_v = draw_get_valign();
    draw_set_alpha(0.65 * t);
    draw_set_color(make_color_rgb(40, 6, 6));
    draw_rectangle(0, 0, gw, gh, false);
    draw_set_alpha(t);
    draw_set_font(_hero.inventory_font);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    var scale = max(1, floor(min(gw / 960, gh / 540) * 2));
    var left = max(0, ceil(death.seconds - death.timer));
    draw_set_color(c_black);
    draw_text_transformed(gw * 0.5 + scale, gh * 0.45 + scale, "쓰러졌습니다", scale * 1.5, scale * 1.5, 0);
    draw_set_color(make_color_rgb(255, 232, 179));
    draw_text_transformed(gw * 0.5, gh * 0.45, "쓰러졌습니다", scale * 1.5, scale * 1.5, 0);
    draw_set_color(make_color_rgb(190, 157, 119));
    draw_text_transformed(gw * 0.5, gh * 0.45 + 30 * scale, string(left) + "초 후 부활합니다", scale * 0.8, scale * 0.8, 0);
    draw_set_color(old_colour); draw_set_alpha(old_alpha); draw_set_font(old_font);
    draw_set_halign(old_h); draw_set_valign(old_v);
}
