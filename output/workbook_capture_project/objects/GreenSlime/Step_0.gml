if (room != rm_survival) { instance_destroy(); exit; }
if (wild_world_loading()) exit;
// 메뉴·일시정지 중에는 멈춥니다.
if (instance_exists(obj_title_menu) && obj_title_menu.gameplay_input_blocked) exit;

var dt = min(delta_time / 1000000, 0.05);
var rules = monster_rules(monster_kind);
var hero = instance_find(obj_main_chr_girl, 0);
if (hero == noone) exit;
if (monster_despawn_check(id, hero, dt)) exit;

flash = max(0, flash - dt / 0.18);
squash = max(0, squash - dt / 0.25);
if (hp_bar_timer > 0) hp_bar_timer = max(0, hp_bar_timer - dt);
if (attack_cooldown > 0) attack_cooldown = max(0, attack_cooldown - dt);
state_time += dt;

// 넉백: 빠르게 밀려났다가 멈춥니다.
var knocked = knock_x != 0 || knock_y != 0;
if (knocked)
{
    monster_move(id, knock_x * dt, knock_y * dt);
    var decay = power(0.002, dt);
    knock_x *= decay;
    knock_y *= decay;
    if (abs(knock_x) < 4 && abs(knock_y) < 4) { knock_x = 0; knock_y = 0; }
}

var feet = monster_feet(id);
var hero_feet = wild_hero_feet(hero);
var dist = point_distance(x, feet, hero.x, hero_feet);

// 15타일 넘게 멀어지거나 주인공이 쓰러지면 인식이 풀립니다.
if (angry && (player_is_dead() || dist > rules.forget_tiles * 16))
{
    angry = false;
    if (state == "chase") state = "idle";
}

if (state == "attack")
{
    // 7~12 프레임을 한 번 재생하고, 10번째 프레임에서 판정합니다.
    anim += rules.anim_fps * dt;
    var frame = floor(anim);
    if (!attack_hit_done && rules.attack_first + frame >= rules.attack_hit_frame)
    {
        attack_hit_done = true;
        if (point_distance(x, monster_feet(id), hero.x, wild_hero_feet(hero)) <= rules.attack_range + 4)
            monster_hit_player(hero, rules.damage, x, monster_feet(id));
    }
    if (frame >= rules.attack_count)
    {
        state = angry ? "chase" : "idle";
        anim = 0;
        attack_cooldown = rules.attack_cooldown;
        image_index = rules.idle_first;
    }
    else image_index = rules.attack_first + frame;
}
else
{
    // 1~6 프레임: 가만히 있을 때도 움직일 때도 통통 튑니다.
    anim = (anim + rules.anim_fps * dt) mod rules.idle_count;
    image_index = rules.idle_first + floor(anim);
    if (!knocked)
    {
        if (angry)
        {
            state = "chase";
            if (dist <= rules.attack_range)
            {
                if (attack_cooldown <= 0)
                {
                    state = "attack";
                    anim = 0;
                    attack_hit_done = false;
                    image_index = rules.attack_first;
                }
            }
            else
            {
                var chase_dir = point_direction(x, feet, hero.x, hero_feet);
                var chase_step = rules.chase_speed * dt;
                monster_move(id, lengthdir_x(chase_step, chase_dir), lengthdir_y(chase_step, chase_dir));
            }
        }
        else
        {
            // 중립: 잠깐 쉬었다가 아무 방향으로 조금 걷기를 반복합니다.
            state = "idle";
            wander_timer -= dt;
            if (wander_timer <= 0)
            {
                wander_moving = random(1) < 0.6;
                wander_dir = random(360);
                wander_timer = wander_moving ? random_range(1, 2.5) : random_range(1, 3);
            }
            if (wander_moving)
            {
                var wander_step = rules.wander_speed * dt;
                if (!monster_move(id, lengthdir_x(wander_step, wander_dir), lengthdir_y(wander_step, wander_dir)))
                    wander_timer = 0;   // 막히면 다른 방향을 고릅니다.
            }
        }
    }
}

depth = -round(monster_feet(id));
