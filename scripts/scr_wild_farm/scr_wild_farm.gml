/// 야생 경작 (나무 괭이·나무 물뿌리개·씨앗)
///
/// 바닥은 세 겹으로 그립니다: 맨 아래 원래 바닥(잔디·흙·돌) → 가운데 경작지(spr_farmland_tile, ts_farmland)
/// → 맨 위 젖은 땅(spr_wetland_tile, ts_wetland). 경작지와 젖은 땅은 야생 바닥과 같은 47칸 오토타일입니다
/// (첫 열은 비어 있고, 나머지 8열에 꽉 찬 칸부터 차례로).
///
/// - 나무 괭이를 들고 우클릭: 잔디·흙·돌 바닥을 경작지로 만듭니다. 이미 경작지면 원래 바닥으로 되돌리고,
///   작물이 있으면 뽑아서 씨앗을 돌려받습니다.
/// - 나무 물뿌리개를 들고 우클릭: 물 칸이면 물을 가득 채우고, 마른 경작지면 물 1을 써서 젖은 땅으로 만듭니다.
/// - 씨앗을 들고 우클릭: 경작지에 심습니다. 젖은 땅에 심거나 심은 뒤 물을 주면 2시간마다 한 단계씩 자랍니다.
///   다 자라면 땅이 마르고 수확할 수 있습니다 (좌클릭 또는 우클릭). 수확하면 작물 1개, 50% 확률로 씨앗 1개.
/// - 상태는 global.wild_farm(야생 시드별)에 있고 저장 파일의 wild.farm에 들어갑니다 (scr_wild_world).

#macro WILD_FARM_HOE "obj_wooden_hoe"
#macro WILD_FARM_CAN "obj_wooden_watering_can"
#macro WILD_CROP_STAGE_MINUTES 120      // 물을 준 작물은 2시간마다 한 단계
#macro WILD_CROP_SEED_CHANCE 0.5        // 수확할 때 씨앗이 나올 확률
#macro WILD_FARM_LAYER_DEPTH 92         // 경작지: 바닥·옆면·벽 그림자 바로 위
#macro WILD_WET_LAYER_DEPTH 91          // 젖은 땅: 경작지 바로 위

// ---- 상태 ----------------------------------------------------------------------

function wild_farm_state()
{
    var seed = variable_global_exists("wild_seed") ? global.wild_seed : undefined;
    if (!variable_global_exists("wild_farm") || !is_struct(global.wild_farm) || global.wild_farm.seed != seed)
        global.wild_farm = { seed: seed, tiles: {}, crops: {} };
    return global.wild_farm;
}

function wild_farm_key(_col, _row)
{
    return string(_col) + "_" + string(_row);
}

function wild_farm_tile(_col, _row)
{
    var st = wild_farm_state();
    var key = wild_farm_key(_col, _row);
    return variable_struct_exists(st.tiles, key) ? st.tiles[$ key] : undefined;
}

function wild_farm_has_tile(_col, _row)
{
    return is_struct(wild_farm_tile(_col, _row));
}

function wild_farm_is_wet(_col, _row)
{
    var tile = wild_farm_tile(_col, _row);
    return is_struct(tile) && tile.wet;
}

function wild_farm_crop(_col, _row)
{
    if (room != rm_survival || !variable_global_exists("wild_farm") || !is_struct(global.wild_farm)) return undefined;
    var st = wild_farm_state();
    var key = wild_farm_key(_col, _row);
    return variable_struct_exists(st.crops, key) ? st.crops[$ key] : undefined;
}

function wild_farm_has_crop(_col, _row)
{
    return is_struct(wild_farm_crop(_col, _row));
}

/// 작물 그림의 마지막 단계 (spr_HeartBeet_crop 4프레임이면 3).
function wild_crop_last_stage()
{
    return max(1, sprite_get_number(spr_HeartBeet_crop) - 1);
}

function wild_crop_total_minutes()
{
    return wild_crop_last_stage() * WILD_CROP_STAGE_MINUTES;
}

function wild_crop_stage(_crop)
{
    return clamp(floor(_crop.growth / WILD_CROP_STAGE_MINUTES), 0, wild_crop_last_stage());
}

function wild_crop_ready(_crop)
{
    return is_struct(_crop) && _crop.growth >= wild_crop_total_minutes();
}

// ---- 타일 레이어 -------------------------------------------------------------------

/// wild_wall_layers_begin에서 부릅니다: 경작지·젖은 땅 레이어를 만듭니다.
function wild_farm_layers_begin(_world)
{
    var farm_layer = layer_create(WILD_FARM_LAYER_DEPTH, "WildFarmland");
    var wet_layer = layer_create(WILD_WET_LAYER_DEPTH, "WildWetland");
    _world.farm_tilemap = layer_tilemap_create(farm_layer, 0, 0, ts_farmland, _world.columns, _world.rows);
    _world.wet_tilemap = layer_tilemap_create(wet_layer, 0, 0, ts_wetland, _world.columns, _world.rows);
}

/// 47칸 오토타일 마스크. _wet이면 젖은 칸끼리, 아니면 경작지끼리 잇습니다. 맵 밖은 이어지지 않습니다.
function wild_farm_mask(_col, _row, _wet)
{
    var n = _wet ? wild_farm_is_wet(_col, _row - 1) : wild_farm_has_tile(_col, _row - 1);
    var e = _wet ? wild_farm_is_wet(_col + 1, _row) : wild_farm_has_tile(_col + 1, _row);
    var so = _wet ? wild_farm_is_wet(_col, _row + 1) : wild_farm_has_tile(_col, _row + 1);
    var w = _wet ? wild_farm_is_wet(_col - 1, _row) : wild_farm_has_tile(_col - 1, _row);
    var mask = (n ? 1 : 0) | (e ? 4 : 0) | (so ? 16 : 0) | (w ? 64 : 0);
    if (n && e && (_wet ? wild_farm_is_wet(_col + 1, _row - 1) : wild_farm_has_tile(_col + 1, _row - 1))) mask |= 2;
    if (e && so && (_wet ? wild_farm_is_wet(_col + 1, _row + 1) : wild_farm_has_tile(_col + 1, _row + 1))) mask |= 8;
    if (so && w && (_wet ? wild_farm_is_wet(_col - 1, _row + 1) : wild_farm_has_tile(_col - 1, _row + 1))) mask |= 32;
    if (w && n && (_wet ? wild_farm_is_wet(_col - 1, _row - 1) : wild_farm_has_tile(_col - 1, _row - 1))) mask |= 128;
    return mask;
}

/// 한 칸의 경작지·젖은 땅 타일을 다시 씁니다.
function wild_farm_write_cell(_world, _col, _row)
{
    if (!variable_struct_exists(_world, "farm_tilemap") || _world.farm_tilemap == -1) return;
    if (_col < 0 || _row < 0 || _col >= _world.columns || _row >= _world.rows) return;
    terrain_autotile_initialize();
    var lookup = global.terrain_autotile_lookup;
    var tile = wild_farm_tile(_col, _row);
    tilemap_set(_world.farm_tilemap, is_struct(tile) ? wild_sheet_tile(lookup[wild_farm_mask(_col, _row, false)]) : 0, _col, _row);
    tilemap_set(_world.wet_tilemap, (is_struct(tile) && tile.wet) ? wild_sheet_tile(lookup[wild_farm_mask(_col, _row, true)]) : 0, _col, _row);
}

/// 칸과 이웃 8칸을 다시 씁니다 (오토타일 모양이 바뀌므로).
function wild_farm_refresh_around(_col, _row)
{
    if (room != rm_survival || !variable_global_exists("wild_world") || !is_struct(global.wild_world)) return;
    var world = global.wild_world;
    for (var r = _row - 1; r <= _row + 1; r++)
        for (var c = _col - 1; c <= _col + 1; c++) wild_farm_write_cell(world, c, r);
}

/// 지도를 다 만든 직후 (scr_wild_world stage 8): 경작지 타일과 작물을 되살립니다.
function wild_farm_spawn_room(_world)
{
    var st = wild_farm_state();
    var keys = variable_struct_get_names(st.tiles);
    for (var i = 0; i < array_length(keys); i++)
    {
        var parts = string_split(keys[i], "_");
        if (array_length(parts) != 2) continue;
        wild_farm_write_cell(_world, real(parts[0]), real(parts[1]));
    }
    with (obj_wild_crop) instance_destroy();
    var crop_keys = variable_struct_get_names(st.crops);
    for (var j = 0; j < array_length(crop_keys); j++) wild_farm_crop_instance(st.crops[$ crop_keys[j]]);
}

function wild_farm_crop_instance(_crop)
{
    return instance_create_depth(_crop.col * 16 + 8, _crop.row * 16 + 8, -(_crop.row * 16 + 14), obj_wild_crop,
        { crop_col: _crop.col, crop_row: _crop.row });
}

// ---- 경작 가능한 칸 ------------------------------------------------------------------

/// 잔디·흙·돌 바닥이고, 벽·물·자원·설치물이 없는 칸이면 true.
function wild_farm_tillable(_col, _row)
{
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return false;
    var world = global.wild_world;
    if (_col < 0 || _row < 0 || _col >= world.columns || _row >= world.rows) return false;
    var i = _row * world.columns + _col;
    var family = world.family_map[i];
    if (family != WILD_GRASS && family != WILD_DIRT && family != WILD_STONE) return false;
    if (world.wall_map[i] != WILD_EDGE_NONE) return false;
    if (is_struct(wild_resource_grid_get(_col, _row))) return false;
    if (placeable_at_cell(_col, _row) != noone) return false;
    if (wild_farm_cell_has_building(_col, _row)) return false;
    return true;
}

/// 건축 구역(설계도) 안이면 true.
function wild_farm_cell_has_building(_col, _row)
{
    var areas = building_areas();
    var room_name = building_room_key();
    for (var i = 0; i < array_length(areas); i++)
    {
        var a = areas[i];
        if (a.room_name != room_name) continue;
        if (_col >= a.col && _col < a.col + a.width && _row >= a.row && _row < a.row + a.height) return true;
    }
    return false;
}

function wild_farm_is_water(_col, _row)
{
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return false;
    var world = global.wild_world;
    if (_col < 0 || _row < 0 || _col >= world.columns || _row >= world.rows) return false;
    return wild_family_water()[world.family_map[_row * world.columns + _col]] == 1;
}

// ---- 시간 흐름 -------------------------------------------------------------------

/// obj_title_menu.game_clock_advance에서 부릅니다 (어느 방에 있든 시간이 흐르면 자랍니다).
function wild_farm_advance(_minutes)
{
    if (_minutes <= 0 || !variable_global_exists("wild_farm") || !is_struct(global.wild_farm)) return;
    var st = global.wild_farm;
    var total = wild_crop_total_minutes();
    var keys = variable_struct_get_names(st.crops);
    for (var i = 0; i < array_length(keys); i++)
    {
        var crop = st.crops[$ keys[i]];
        if (!crop.watered || crop.growth >= total) continue;
        crop.growth = min(total, crop.growth + _minutes * skill_crop_grow_multiplier());   // 농사 스킬 "단비"
        if (crop.growth >= total)
        {
            // 다 자라면 물이 마르고 수확할 수 있습니다.
            crop.watered = false;
            if (variable_struct_exists(st.tiles, keys[i])) st.tiles[$ keys[i]].wet = false;
            wild_farm_refresh_around(crop.col, crop.row);
        }
    }
}

// ---- 손에 든 것으로 하는 동작 ---------------------------------------------------------

function wild_farm_held(_hero)
{
    var slot = global.inventory_slots[_hero.inventory_selected_slot];
    if (!is_struct(slot)) return { slot: undefined, id: "", item: undefined };
    return { slot: slot, id: slot.id, item: inventory_get_item(slot.id) };
}

/// obj_wild_controller Step에서 부릅니다. 경작 동작을 했으면 true (그 클릭은 공격으로 쓰지 않습니다).
function wild_farm_step(_hero, _point, _hover, _controller)
{
    if (is_undefined(_hover) || _controller.swing_timer > 0) return false;
    var left = mouse_check_button_pressed(mb_left);
    var right = mouse_check_button_pressed(mb_right);
    if (!left && !right) return false;
    var col = _hover.col;
    var row = _hover.row;
    var resource_here = _hover.inst != noone && instance_exists(_hover.inst);

    // 다 자란 작물: 좌클릭·우클릭 모두 수확
    var crop = wild_farm_crop(col, row);
    if (!resource_here && wild_crop_ready(crop))
    {
        if (wild_farm_harvest(crop)) { wild_farm_act(_hero, _point, _controller); return true; }
        return false;
    }
    if (!right || resource_here) return false;

    var held = wild_farm_held(_hero);
    if (is_undefined(held.item)) return false;
    var done = false;
    if (held.id == WILD_FARM_HOE) done = wild_farm_use_hoe(col, row);
    else if (held.id == WILD_FARM_CAN) done = wild_farm_use_can(held.slot, col, row);
    else if (held.item.kind == "seed") done = wild_farm_plant(_hero, held.slot, col, row);
    if (done) wild_farm_act(_hero, _point, _controller);
    return done;
}

/// 동작 연출: 대상 쪽을 보고 휘두르는 자세, 다음 동작까지 잠깐 대기.
function wild_farm_act(_hero, _point, _controller)
{
    var dx = _point.x - _hero.x;
    var dy = _point.y - _hero.y;
    if (abs(dx) >= abs(dy)) _hero.facing = dx >= 0 ? HeroFacing.Right : HeroFacing.Left;
    else _hero.facing = dy >= 0 ? HeroFacing.Down : HeroFacing.Up;
    _hero.start_attack();
    _controller.swing_timer = wild_harvest_rules().swing_seconds;
}

function wild_farm_use_hoe(_col, _row)
{
    var st = wild_farm_state();
    var key = wild_farm_key(_col, _row);
    var crop = wild_farm_crop(_col, _row);
    if (is_struct(crop))
    {
        // 자라는 중인 작물은 뽑으면 씨앗이 바닥에 떨어집니다 (가방으로 바로 들어가지 않습니다).
        wild_resource_drop(crop.seed_id, 1, { x: _col * 16 + 8, y: _row * 16 + 10 });
        variable_struct_remove(st.crops, key);
        with (obj_wild_crop) if (crop_col == _col && crop_row == _row) instance_destroy();
        return true;
    }
    if (variable_struct_exists(st.tiles, key))
    {
        // 경작지를 원래 바닥으로 되돌립니다.
        variable_struct_remove(st.tiles, key);
        wild_farm_refresh_around(_col, _row);
        return true;
    }
    if (!wild_farm_tillable(_col, _row)) return false;
    st.tiles[$ key] = { wet: false };
    wild_farm_refresh_around(_col, _row);
    return true;
}

function wild_farm_use_can(_slot, _col, _row)
{
    if (wild_farm_is_water(_col, _row))
    {
        var capacity = inventory_water_capacity(_slot);
        if (inventory_water_amount(_slot) >= capacity) return false;
        _slot.water = capacity;
        return true;
    }
    var tile = wild_farm_tile(_col, _row);
    if (!is_struct(tile) || tile.wet) return false;
    var crop = wild_farm_crop(_col, _row);
    if (wild_crop_ready(crop)) return false;   // 다 자란 작물에는 물이 필요 없습니다.
    var water = inventory_water_amount(_slot);
    if (water < 1) return false;
    _slot.water = water - 1;
    tile.wet = true;
    if (is_struct(crop)) crop.watered = true;
    wild_farm_refresh_around(_col, _row);
    return true;
}

function wild_farm_plant(_hero, _slot, _col, _row)
{
    var tile = wild_farm_tile(_col, _row);
    if (!is_struct(tile) || wild_farm_has_crop(_col, _row)) return false;
    if (placeable_at_cell(_col, _row) != noone) return false;
    var crop = { seed_id: _slot.id, col: _col, row: _row, growth: 0, watered: tile.wet };
    wild_farm_state().crops[$ wild_farm_key(_col, _row)] = crop;
    wild_farm_crop_instance(crop);
    _slot.quantity -= 1;
    if (_slot.quantity <= 0) global.inventory_slots[_hero.inventory_selected_slot] = undefined;
    sfx_play(snd_pickup_item, 0.08);
    return true;
}

/// 다 자란 작물 수확: 작물 1개, 50% 확률로 씨앗 1개. 땅은 경작지로 남습니다.
function wild_farm_harvest(_crop)
{
    var definition = farming_definition(_crop.seed_id);
    var item_id = "crop_" + definition.product_id + "_normal";
    var base = { x: _crop.col * 16 + 8, y: _crop.row * 16 + 10 };
    if (is_undefined(inventory_get_item(item_id))) return false;
    wild_resource_drop(item_id, 1, base);
    if (random(1) < skill_crop_extra_chance()) wild_resource_drop(item_id, 1, base);   // 농사 스킬 "풍작"
    if (random(1) < skill_seed_chance(WILD_CROP_SEED_CHANCE)) wild_resource_drop(_crop.seed_id, 1, base);   // "씨앗 채집꾼"
    if (skill_crop_harvest_xp() > 0) player_stats_add_xp(skill_crop_harvest_xp());   // "농부의 보람"
    variable_struct_remove(wild_farm_state().crops, wild_farm_key(_crop.col, _crop.row));
    with (obj_wild_crop) if (crop_col == _crop.col && crop_row == _crop.row) instance_destroy();
    sfx_play(snd_harvest_crop, 0.06);
    return true;
}

// ---- 저장 -------------------------------------------------------------------------

function wild_farm_snapshot()
{
    var st = wild_farm_state();
    var tiles = {};
    var keys = variable_struct_get_names(st.tiles);
    for (var i = 0; i < array_length(keys); i++) tiles[$ keys[i]] = { wet: st.tiles[$ keys[i]].wet };
    var crops = {};
    var crop_keys = variable_struct_get_names(st.crops);
    for (var j = 0; j < array_length(crop_keys); j++)
    {
        var c = st.crops[$ crop_keys[j]];
        crops[$ crop_keys[j]] = { seed_id: c.seed_id, col: c.col, row: c.row, growth: c.growth, watered: c.watered };
    }
    return { tiles: tiles, crops: crops };
}

function wild_farm_restore(_saved, _seed)
{
    var tiles = {};
    var crops = {};
    if (is_struct(_saved))
    {
        var saved_tiles = variable_struct_get(_saved, "tiles");
        if (is_struct(saved_tiles))
        {
            var keys = variable_struct_get_names(saved_tiles);
            for (var i = 0; i < array_length(keys); i++)
            {
                var parts = string_split(keys[i], "_");
                if (array_length(parts) != 2 || string_digits(parts[0]) != parts[0] || string_digits(parts[1]) != parts[1]
                    || parts[0] == "" || parts[1] == "") continue;
                var t = saved_tiles[$ keys[i]];
                tiles[$ keys[i]] = { wet: is_struct(t) && variable_struct_get(t, "wet") == true };
            }
        }
        var saved_crops = variable_struct_get(_saved, "crops");
        if (is_struct(saved_crops))
        {
            var crop_keys = variable_struct_get_names(saved_crops);
            for (var j = 0; j < array_length(crop_keys); j++)
            {
                var c = saved_crops[$ crop_keys[j]];
                if (!is_struct(c)) continue;
                var seed_id = variable_struct_get(c, "seed_id");
                var col = variable_struct_get(c, "col");
                var row = variable_struct_get(c, "row");
                var growth = variable_struct_get(c, "growth");
                if (!is_string(seed_id) || is_undefined(inventory_get_item(seed_id)) || !is_numeric(col) || !is_numeric(row)) continue;
                if (!variable_struct_exists(tiles, crop_keys[j])) continue;
                crops[$ crop_keys[j]] = { seed_id: seed_id, col: floor(col), row: floor(row),
                    growth: is_numeric(growth) ? clamp(growth, 0, wild_crop_total_minutes()) : 0,
                    watered: variable_struct_get(c, "watered") == true };
            }
        }
    }
    global.wild_farm = { seed: _seed, tiles: tiles, crops: crops };
}
