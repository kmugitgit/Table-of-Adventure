/// Wild biome data for rm_survival.
/// To add a biome, add one wild_biome_define({...}) call in wild_biomes_initialize()
/// with ring 1 (inner ring) or ring 2 (outer ring) and its own prepare/paint functions.
/// The generator in scr_wild_world places it on a random wedge of that ring by itself.

// Terrain families of ts_all (see terrain_family in scr_terrain).
// WILD_STONE and the walls (WILD_WALL_STONE, WILD_WALL_DIRT, WILD_WALL_GRASS) are in scr_wild_walls.
#macro WILD_GRASS 0
#macro WILD_DIRT 1
#macro WILD_WATER 3

function wild_biomes_initialize()
{
    if (variable_global_exists("wild_biomes")) return;
    global.wild_biomes = [];

    // Fills ring wedges that no biome claims yet, and the world edge. Water blocks the hero,
    // so the start forest is an island until the next biomes are registered.
    wild_biome_define({
        id: "uncharted",
        name: "미개척 지역",
        ring: -1,
        weight: 1,
        minimap_colour: make_color_rgb(46, 92, 140),
        prepare: function(_world) { return {}; },
        paint: function(_world, _data, _col, _row, _dist, _edge) { return WILD_WATER; },
        spawns: [],
        boss: undefined
    });

    // Ring 0 holds exactly one biome: the start area at the map centre.
    wild_biome_define({
        id: "start_forest",
        name: "시작의 숲",
        ring: 0,
        weight: 1,
        minimap_colour: make_color_rgb(92, 150, 72),
        prepare: wild_prepare_start_forest,
        paint: wild_paint_start_forest,
        // Harvestables placed by wild_world_spawn_resources (scr_wild_resources).
        // density: chance per tile, cluster: thicker groves where noise is high,
        // gap: free tiles kept around each one, min_dist: tiles kept clear around the camp.
        spawns: [
            // 광석·돌 (잔디·흙 바닥 / 돌 바닥), 광맥 밖: 철 0.15% / 0.75%, 구리 0.25% / 1%, 돌 0.5% / 2% (처음 값의 절반).
            // 앞 규칙이 먼저 굴러서 드문 것부터 적었습니다. boost: 광맥 안에서는 10배 = 처음 값의 5배 (scr_wild_veins).
            { kind: "iron_ore", density: 0.0015, cluster: false, on: [WILD_GRASS, WILD_DIRT], gap: 1, min_dist: 9, boost: 10 },
            { kind: "iron_ore", density: 0.0075, cluster: false, on: [WILD_STONE], gap: 1, min_dist: 9, boost: 10 },
            { kind: "copper_ore", density: 0.0025, cluster: false, on: [WILD_GRASS, WILD_DIRT], gap: 1, min_dist: 9, boost: 10 },
            { kind: "copper_ore", density: 0.010, cluster: false, on: [WILD_STONE], gap: 1, min_dist: 9, boost: 10 },
            { kind: "stone", density: 0.005, cluster: false, on: [WILD_GRASS, WILD_DIRT], gap: 1, min_dist: 9, boost: 10 },
            // Loose stones gather on the stone floor around the stone walls.
            { kind: "stone", density: 0.020, cluster: false, on: [WILD_STONE], gap: 1, min_dist: 9, boost: 10 },
            // 나무는 보통 나무와 사과나무 둘로만 나뉩니다 (사과나무 5%).
            // 예전에 베리 덤불이 나무 자리의 10%였던 만큼 나무 밀도를 0.085 -> 0.0765로 낮춰 숲 모양은 그대로 둡니다.
            { kind: "tree", density: 0.0765, cluster: true, on: [WILD_GRASS], gap: 1, min_dist: 9,
              variants: [{ kind: "apple_tree", chance: 0.0556 }] },
            // 그림자베리 덤불: 나무와 따로 굴리는 자기만의 확률입니다 (칸당 0.85%, 예전과 같은 값).
            { kind: "berry_bush", density: 0.0085, cluster: true, on: [WILD_GRASS], gap: 1, min_dist: 9 },
            // 하트비트: 나무·베리 덤불 규칙과 상관없이 따로 굴리는 자기만의 확률입니다 (칸당 0.2125%).
            // 처음(0.425%)이 너무 자주 나와서 절반으로 줄였습니다.
            // 흙·잔디에서만 나오고, 한 번 나오면 주변에 2~4개가 함께 자랍니다.
            { kind: "heartbeet", density: 0.002125, cluster: false, on: [WILD_GRASS, WILD_DIRT],
              gap: 0, min_dist: 9, group: { min: 2, max: 4 } }
        ],
        boss: undefined
    });

    // Next biomes go here, for example:
    // wild_biome_define({ id: "ember_canyon", name: "잿불 협곡", ring: 1, weight: 1, ... });
}

function wild_biome_define(_biome)
{
    _biome.index = array_length(global.wild_biomes);
    array_push(global.wild_biomes, _biome);
    return _biome;
}

function wild_biome_find(_id)
{
    wild_biomes_initialize();
    for (var i = 0; i < array_length(global.wild_biomes); i++)
        if (global.wild_biomes[i].id == _id) return global.wild_biomes[i];
    return undefined;
}

function wild_biomes_in_ring(_ring)
{
    wild_biomes_initialize();
    var result = [];
    for (var i = 0; i < array_length(global.wild_biomes); i++)
        if (global.wild_biomes[i].ring == _ring) array_push(result, global.wild_biomes[i]);
    return result;
}

// ---- 시작의 숲 -------------------------------------------------------------

function wild_prepare_start_forest(_world)
{
    var data = {
        camp_radius: 3.2,      // dirt camp square where the hero starts
        clearing_radius: 7,    // open grass around the camp, kept free of ponds
        shore_width: 5,        // grass band inside the forest border, kept free of ponds
        ponds: wild_noise_create(_world, 13, 101),
        pond_detail: wild_noise_create(_world, 5, 102),
        dirt: wild_noise_create(_world, 7, 103),
        dirt_detail: wild_noise_create(_world, 3, 105),   // ragged edges on the dirt patches
        // Rock outcrops: stone walls where the rock noise is high, stone floor around them.
        rocks: wild_noise_create(_world, 11, 106),
        rock_detail: wild_noise_create(_world, 4, 107),
        wall_level: 0.76,      // rock noise above this: stone wall
        stone_level: 0.70,     // rock noise above this: stone floor
        rock_clearance: 6,     // tiles kept free of rock around the camp clearing
        trail_clearance: 3.5,  // tiles kept free of walls on each side of a trail
        trail_angles: [],
        trail_phases: [],
        // 광맥: 돌바닥·돌 벽 지역 (지도에 이름 없음, scr_wild_veins). world.vein_map도 여기서 만듭니다.
        veins: wild_veins_plan(_world)
    };
    // Three winding dirt trails lead from the camp towards the outer rings.
    random_set_seed(_world.seed + 104);
    var start_angle = random(360);
    for (var i = 0; i < 3; i++)
    {
        array_push(data.trail_angles, start_angle + i * 120 + random_range(-25, 25));
        array_push(data.trail_phases, random(2 * pi));
    }
    return data;
}

function wild_paint_start_forest(_world, _data, _col, _row, _dist, _edge)
{
    if (_dist < _data.camp_radius) return WILD_DIRT;
    if (_dist < _data.clearing_radius) return WILD_GRASS;

    var angle = point_direction(_world.center_col, _world.center_row, _col + 0.5, _row + 0.5);
    var nearest_trail = 999;
    for (var i = 0; i < array_length(_data.trail_angles); i++)
    {
        var trail = _data.trail_angles[i] + sin(_dist * 0.09 + _data.trail_phases[i]) * 14;
        var arc = abs(angle_difference(angle, trail)) * pi / 180 * _dist;
        if (arc < 1.1) return WILD_DIRT;
        nearest_trail = min(nearest_trail, arc);
    }

    // 광맥 (길 다음, 바위·연못보다 먼저): 돌바닥과 돌 벽으로 채웁니다.
    var vein_family = wild_vein_paint(_world, _data, _col, _row);
    if (vein_family != -1) return vein_family;

    // Rock outcrops stay off the camp clearing and the forest border. Trails cut through them
    // with stone floor on both sides, so the way out of the camp is never walled off.
    if (_dist > _data.clearing_radius + _data.rock_clearance && _edge > _data.shore_width + 2)
    {
        var rock = wild_noise_sample(_data.rocks, _col, _row) * 0.78
            + wild_noise_sample(_data.rock_detail, _col, _row) * 0.22;
        if (rock > _data.wall_level && nearest_trail > _data.trail_clearance) return WILD_WALL_STONE;
        if (rock > _data.stone_level) return WILD_STONE;
    }

    var pond = wild_noise_sample(_data.ponds, _col, _row) * 0.8
        + wild_noise_sample(_data.pond_detail, _col, _row) * 0.2;
    // Ponds stay away from the camp and from the ring border, so they never join the outside water.
    if (_dist > _data.clearing_radius + 4 && _edge > _data.shore_width && pond > 0.72) return WILD_WATER;
    var dirt = wild_noise_sample(_data.dirt, _col, _row) * 0.85
        + wild_noise_sample(_data.dirt_detail, _col, _row) * 0.15;
    if (dirt > 0.72) return WILD_DIRT;
    return WILD_GRASS;
}
