/// 가림 투명 구멍 (동물의 숲 방식)
/// - 야생에서 주인공이 나무·벽·설치물 뒤에 거의 다 가려지면, 주인공 앞에 그려지는 것들을
///   주인공 둘레의 원 안에서만 투명하게 그립니다. 원 가장자리는 부드럽게 이어집니다.
/// - see_through_update: obj_wild_controller Step에서 가려진 정도를 재고 세기를 부드럽게 바꿉니다.
/// - see_through_begin / see_through_end: 앞에 그려지는 오브젝트의 Draw에서 그리기 앞뒤로 부릅니다.
/// - 야생 벽 층(sh_wild_wall)은 see_through_wall_uniform으로 같은 구멍을 적용합니다.

#macro SEE_THROUGH_COVER_RATIO 0.7   // 주인공 몸의 70% 이상이 가려지면 구멍이 열립니다
#macro SEE_THROUGH_FADE_IN 6         // 초당 세기 변화 (열릴 때)
#macro SEE_THROUGH_FADE_OUT 4        // 초당 세기 변화 (닫힐 때)

function see_through_state()
{
    if (!variable_global_exists("see_through") || !is_struct(global.see_through))
        global.see_through = { x: 0, y: 0, radius: 0, strength: 0, depth: 0, room_id: -1 };
    return global.see_through;
}

/// 주인공 그림의 방 좌표 사각형 { left, top, right, bottom }.
function see_through_hero_box(_hero)
{
    var spr = _hero.sprite_index;
    var a = (sprite_get_bbox_left(spr) - sprite_get_xoffset(spr)) * _hero.image_xscale;
    var b = (sprite_get_bbox_right(spr) + 1 - sprite_get_xoffset(spr)) * _hero.image_xscale;
    var ta = (sprite_get_bbox_top(spr) - sprite_get_yoffset(spr)) * _hero.image_yscale;
    var tb = (sprite_get_bbox_bottom(spr) + 1 - sprite_get_yoffset(spr)) * _hero.image_yscale;
    return { left: _hero.x + min(a, b), right: _hero.x + max(a, b), top: _hero.y + min(ta, tb), bottom: _hero.y + max(ta, tb) };
}

/// 오브젝트 그림의 방 좌표 사각형 (스프라이트 영역 기준).
function see_through_sprite_box(_inst)
{
    var spr = _inst.sprite_index;
    var a = (sprite_get_bbox_left(spr) - sprite_get_xoffset(spr)) * _inst.image_xscale;
    var b = (sprite_get_bbox_right(spr) + 1 - sprite_get_xoffset(spr)) * _inst.image_xscale;
    var ta = (sprite_get_bbox_top(spr) - sprite_get_yoffset(spr)) * _inst.image_yscale;
    var tb = (sprite_get_bbox_bottom(spr) + 1 - sprite_get_yoffset(spr)) * _inst.image_yscale;
    return { left: _inst.x + min(a, b), right: _inst.x + max(a, b), top: _inst.y + min(ta, tb), bottom: _inst.y + max(ta, tb) };
}

/// 방 좌표 (_px, _py)가 주인공보다 앞에 그려지는 야생 벽(윗면·옆면)에 덮여 있으면 true.
/// 벽 칸의 윗면은 한 줄 위에 그려지고, 아래쪽 끝 칸은 제 칸에 옆면을 그립니다 (scr_wild_walls).
function see_through_wall_covers(_world, _px, _py, _hero_row)
{
    var ts = _world.tile_size;
    var col = floor(_px / ts);
    var row = floor(_py / ts);
    if (col < 0 || col >= _world.columns || row < 0 || row >= _world.rows - 1) return false;
    var wall_mat = wild_family_wall_material();
    var fam = _world.family_map;
    var below = (row + 1) * _world.columns + col;
    if (wall_mat[fam[below]] != WILD_MAT_NONE && _world.cache_bottom[below] >= _hero_row) return true;
    var here = row * _world.columns + col;
    if (wall_mat[fam[here]] != WILD_MAT_NONE && wall_mat[fam[below]] == WILD_MAT_NONE && row >= _hero_row) return true;
    return false;
}

/// obj_wild_controller Step에서 부릅니다.
function see_through_update(_hero)
{
    var st = see_through_state();
    var dt = min(delta_time / 1000000, 0.05);
    if (st.room_id != room) { st.strength = 0; st.room_id = room; }
    var target = 0;
    if (_hero != noone && instance_exists(_hero) && room == rm_survival && _hero.visible)
    {
        var box = see_through_hero_box(_hero);
        var w = box.right - box.left;
        var h = box.bottom - box.top;
        st.x = (box.left + box.right) * 0.5;
        st.y = (box.top + box.bottom) * 0.5;
        st.radius = max(w, h) * 0.5 + 10;
        st.depth = _hero.depth;

        // 앞에 그려지는 오브젝트 사각형을 모읍니다 (주인공과 겹치는 것만).
        var boxes = [];
        var hero_depth = _hero.depth;
        with (obj_wild_resource)
        {
            if (!visible || sprite_index < 0 || depth >= hero_depth) continue;
            if (stump || removed) continue;   // 베어 낸 나무의 밑동은 낮아서 주인공을 가리지 않습니다
            var ob = see_through_sprite_box(id);
            if (ob.right <= box.left || ob.left >= box.right || ob.bottom <= box.top || ob.top >= box.bottom) continue;
            array_push(boxes, ob);
        }
        with (all)
        {
            if (!visible || sprite_index < 0 || depth >= hero_depth) continue;
            if (!variable_instance_exists(id, "placed_record")) continue;
            var pb = see_through_sprite_box(id);
            if (pb.right <= box.left || pb.left >= box.right || pb.bottom <= box.top || pb.top >= box.bottom) continue;
            array_push(boxes, pb);
        }
        // 야생 건물(식당 등)도 같은 방식으로 앞에 그려지는 것에 넣습니다.
        with (obj_restaurant)
        {
            if (depth >= hero_depth || !sprite_exists(spr_restaurant)) continue;
            var rl = x - sprite_get_width(spr_restaurant) * 0.5;
            var rt = y - sprite_get_height(spr_restaurant);
            var rb = { left: rl, right: rl + sprite_get_width(spr_restaurant), top: rt, bottom: y };
            if (rb.right <= box.left || rb.left >= box.right || rb.bottom <= box.top || rb.top >= box.bottom) continue;
            array_push(boxes, rb);
        }
        var world = (variable_global_exists("wild_world") && is_struct(global.wild_world)
            && variable_struct_exists(global.wild_world, "cache_bottom")
            && array_length(global.wild_world.family_map) > 0) ? global.wild_world : undefined;
        var hero_row = is_undefined(world) ? 0 : floor(wild_hero_feet(_hero) / world.tile_size);

        // 주인공 몸 위 5 x 6 점 중 가려진 점의 비율
        var covered = 0;
        var total = 0;
        for (var iy = 0; iy < 6; iy++)
        {
            var py = box.top + h * (iy + 0.5) / 6;
            for (var ix = 0; ix < 5; ix++)
            {
                var px = box.left + w * (ix + 0.5) / 5;
                total++;
                var hit = !is_undefined(world) && see_through_wall_covers(world, px, py, hero_row);
                for (var k = 0; k < array_length(boxes) && !hit; k++)
                {
                    var b = boxes[k];
                    if (px >= b.left && px < b.right && py >= b.top && py < b.bottom) hit = true;
                }
                if (hit) covered++;
            }
        }
        if (total > 0 && covered / total >= SEE_THROUGH_COVER_RATIO) target = 1;
    }
    if (target > st.strength) st.strength = min(target, st.strength + dt * SEE_THROUGH_FADE_IN);
    else st.strength = max(target, st.strength - dt * SEE_THROUGH_FADE_OUT);
}

/// 깊이 _depth로 그려지는 것에 구멍을 적용할지. 주인공보다 앞(깊이가 더 작음)일 때만 적용합니다.
function see_through_active_for(_depth)
{
    if (room != rm_survival) return false;
    var st = see_through_state();
    return st.strength > 0.01 && _depth < st.depth;
}

/// 그리기 앞에 부릅니다. 적용했으면 true를 돌려주며, 그때는 그린 뒤 see_through_end를 부르세요.
function see_through_begin(_depth)
{
    if (!see_through_active_for(_depth)) return false;
    if (shader_current() != -1) return false;   // 다른 셰이더를 쓰는 중이면 건드리지 않습니다
    static u_hole = shader_get_uniform(sh_see_through, "u_hole");
    var st = see_through_state();
    shader_set(sh_see_through);
    shader_set_uniform_f(u_hole, st.x, st.y, st.radius, ui_ease_in_out_sine(st.strength));
    return true;
}

function see_through_end(_active)
{
    if (_active && shader_current() == sh_see_through) shader_reset();
}

/// sh_wild_wall을 켠 직후 부릅니다. 깊이 _depth의 벽 층이 주인공 앞이면 구멍을, 아니면 0을 넣습니다.
/// (셰이더 상수는 다음 그리기까지 남으므로 매번 넣어야 합니다.)
function see_through_wall_uniform(_depth)
{
    static u_hole = shader_get_uniform(sh_wild_wall, "u_hole");
    var st = see_through_state();
    if (see_through_active_for(_depth))
        shader_set_uniform_f(u_hole, st.x, st.y, st.radius, ui_ease_in_out_sine(st.strength));
    else
        shader_set_uniform_f(u_hole, 0, 0, 0, 0);
}
