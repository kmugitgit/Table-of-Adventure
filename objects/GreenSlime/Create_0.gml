/// 그린 슬라임: 중립 몬스터. 수치는 scr_monsters 의 monster_rules("green_slime").
monster_kind = "green_slime";
var rules = monster_rules(monster_kind);
hp = rules.hp;
hp_max = rules.hp;
angry = false;          // 먼저 맞으면 true: 쫓아와서 공격
state = "idle";         // "idle"(배회) / "chase" / "attack"
state_time = 0;
anim = random(rules.idle_count);
attack_cooldown = 0;
attack_hit_done = false;
dying = false;
// 맞았을 때 효과
flash = 0;              // 흰색 플래시 (1 -> 0)
squash = 0;             // 찌그러짐 (1 -> 0)
hp_bar_timer = 0;
knock_x = 0;
knock_y = 0;
// 배회
wander_moving = false;
wander_dir = random(360);
wander_timer = random_range(0.5, 2);

image_speed = 0;
image_index = rules.idle_first;
tilemap = -1;
var tiles_layer = layer_get_id("Tiles");
if (tiles_layer != -1) tilemap = layer_tilemap_get_id(tiles_layer);
depth = -round(monster_feet(id));
