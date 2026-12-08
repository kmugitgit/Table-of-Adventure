/// Farming configuration: growth time and crop quality odds.
function farming_initialize()
{
    if (variable_global_exists("farming_rules")) return;
    var plant_entries = scr_plants();
    var crop_entries = [];
    for (var i = 0; i < array_length(plant_entries); i++)
    {
        var plant = plant_entries[i];
        var object_name = object_get_name(plant.id);
        var product_id = string_delete(object_name, 1, 4);
        array_push(crop_entries, {
            seed_id: object_name + "_seed",
            object_id: plant.id,
            product_id: product_id,
            name: plant.name,
            growth_sprite: spr_HeartBeet_crop,
            growth_minutes: 240
        });
    }
    global.farming_rules = {
        qualities: [
            { id: "normal", name: "일반", chance: 98 },
            { id: "high", name: "고품질", chance: 2 }
        ],
        crops: crop_entries
    };
}

function farming_definition(_seed)
{
    farming_initialize();
    var crops = global.farming_rules.crops;
    for (var i = 0; i < array_length(crops); i++) if (crops[i].seed_id == _seed) return crops[i];
    return crops[0];
}

function farming_register_items()
{
    farming_initialize();
    var crops = global.farming_rules.crops;
    var qualities = global.farming_rules.qualities;
    for (var i = 0; i < array_length(crops); i++)
    {
        var crop = crops[i];
        var plant = plants_find(crop.object_id);
        if (is_undefined(plant)) continue;
        for (var rank = 0; rank < array_length(qualities); rank++)
        {
            var quality = qualities[rank];
            var item_id = "crop_" + crop.product_id + "_" + quality.id;
            global.inventory_definitions[$ item_id] = {
                id: item_id, object_id: crop.object_id, kind: "crop", tab: "item", price: 0,
                name: plant.name,
                sprite_frame: rank, colour: c_white,
                description: quality.name + " 품질의 " + plant.name + "입니다.",
                base_crop_id: crop.product_id, seed_id: crop.seed_id,
                quality_id: quality.id,
                effects: plant.effects,
                levels: plant.levels
            };
        }
    }
}

function farming_cell_watered(_col, _row)
{
    var hero = instance_find(obj_main_chr_girl, 0);
    if (room == rm_main && hero != noone && variable_instance_exists(hero, "terrain_tilemap") && hero.terrain_tilemap != -1)
        return terrain_family(tile_get_index(tilemap_get(hero.terrain_tilemap, _col, _row))) == 5;
    if (variable_global_exists("terrain_changes"))
    {
        for (var i = 0; i < array_length(global.terrain_changes); i++)
        {
            var cell = global.terrain_changes[i];
            if (cell.column == _col && cell.row == _row) return terrain_family(cell.index) == 5;
        }
    }
    return false;
}

function farming_new_crop(_col, _row, _seed, _watered)
{
    if (!variable_global_exists("farming_randomized")) { randomize(); global.farming_randomized = true; }
    return { column: _col, row: _row, seed_id: _seed, growth_minutes: 0,
        watered: _watered, quality_roll: random(100) };
}

function farming_restore_crop(_saved, _col, _row, _seed)
{
    var definition = farming_definition(_seed);
    var growth = variable_struct_get(_saved, "growth_minutes");
    var watered = variable_struct_get(_saved, "watered");
    var roll = variable_struct_get(_saved, "quality_roll");
    return {
        column: _col, row: _row, seed_id: _seed,
        growth_minutes: is_numeric(growth) ? clamp(growth, 0, definition.growth_minutes) : 0,
        watered: is_bool(watered) ? watered : farming_cell_watered(_col, _row),
        // Stable legacy fallback prevents rerolling quality every time an old save loads.
        quality_roll: is_numeric(roll) && roll >= 0 && roll < 100 ? roll
            : (_col * 37 + _row * 61 + string_length(_seed) * 17) mod 100
    };
}

function farming_advance(_minutes)
{
    if (_minutes <= 0 || !variable_global_exists("planted_crops")) return;
    for (var i = 0; i < array_length(global.planted_crops); i++)
    {
        var crop = global.planted_crops[i];
        if (!crop.watered) continue;
        var definition = farming_definition(crop.seed_id);
        var was_ready = farming_ready(crop);
        crop.growth_minutes = min(definition.growth_minutes, crop.growth_minutes + _minutes);
        // 작물이 다 자란 순간에만 경작지가 마릅니다.
        if (!was_ready && farming_ready(crop)) farming_dry_cell(crop);
    }
}

/// 젖은 경작지(5번 계열)를 마른 경작지(4번 계열)로 되돌리고 작물을 "물 안 줌" 상태로 만듭니다.
/// 농장에 있으면 타일을 바로 바꾸고, 다른 방에 있으면 저장된 지형 변경만 고쳐 둡니다
/// (농장에 들어올 때 terrain_apply_changes가 주변 모양까지 다시 맞춥니다).
function farming_dry_cell(_crop)
{
    _crop.watered = false;
    var hero = instance_find(obj_main_chr_girl, 0);
    if (room == rm_main && hero != noone && variable_instance_exists(hero, "terrain_tilemap") && hero.terrain_tilemap != -1)
    {
        var map = hero.terrain_tilemap;
        var index = tile_get_index(tilemap_get(map, _crop.column, _crop.row));
        if (terrain_family(index) == 5) terrain_change_cell(map, _crop.column, _crop.row, index - 48);
        return;
    }
    if (!variable_global_exists("terrain_changes")) return;
    for (var i = 0; i < array_length(global.terrain_changes); i++)
    {
        var cell = global.terrain_changes[i];
        if (cell.column == _crop.column && cell.row == _crop.row)
        {
            if (terrain_family(cell.index) == 5) cell.index -= 48;
            return;
        }
    }
}

function farming_growth_frame(_crop)
{
    var definition = farming_definition(_crop.seed_id);
    var last_frame = max(0, sprite_get_number(definition.growth_sprite) - 1);
    return min(last_frame, floor(clamp(_crop.growth_minutes / definition.growth_minutes, 0, 1) * last_frame));
}

function farming_ready(_crop)
{
    return _crop.growth_minutes >= farming_definition(_crop.seed_id).growth_minutes;
}

function farming_cell_ready(_col, _row)
{
    var index = terrain_crop_index(_col, _row);
    return index != -1 && farming_ready(global.planted_crops[index]);
}

function farming_water_crop(_col, _row)
{
    var index = terrain_crop_index(_col, _row);
    if (index != -1) global.planted_crops[index].watered = true;
}

function farming_quality_rank(_roll)
{
    farming_initialize();
    var qualities = global.farming_rules.qualities;
    var total = 0;
    for (var i = 0; i < array_length(qualities); i++) total += qualities[i].chance;
    var point = clamp(_roll, 0, 99.999999) / 100 * total;
    var weight = 0;
    for (var i = 0; i < array_length(qualities); i++)
    {
        weight += qualities[i].chance;
        if (point < weight) return i;
    }
    return array_length(qualities) - 1;
}

function farming_harvest(_crop_index)
{
    if (_crop_index < 0 || _crop_index >= array_length(global.planted_crops)) return false;
    var crop = global.planted_crops[_crop_index];
    if (!farming_ready(crop)) return false;
    var definition = farming_definition(crop.seed_id);
    var quality = global.farming_rules.qualities[farming_quality_rank(crop.quality_roll)];
    var item_id = "crop_" + definition.product_id + "_" + quality.id;
    var hero=instance_find(obj_main_chr_girl,0);
    if(room!=rm_main||hero==noone||hero.terrain_tilemap==-1)return false;
    var map=hero.terrain_tilemap;
    var drop_x=tilemap_get_x(map)+(crop.column+0.5)*tilemap_get_tile_width(map);
    var drop_y=tilemap_get_y(map)+(crop.row+0.5)*tilemap_get_tile_height(map);
    if(!item_drop_create(item_id,1,drop_x,drop_y,room_get_name(room)))return false;
    array_delete(global.planted_crops, _crop_index, 1);
    sfx_play(snd_harvest_crop, 0.06);
    return true;
}

