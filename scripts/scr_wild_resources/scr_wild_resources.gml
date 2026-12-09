/// Harvestable resources of the wild (trees, stones): data, placement, hits, drops, particles.
/// obj_tree_object / obj_stone_object are children of obj_wild_resource.
/// obj_wild_controller (made by rm_survival's creation code) reads the mouse and draws
/// the Core Keeper style selection brackets, hp bars and particles.

// ---- Data -------------------------------------------------------------------

function wild_harvest_rules()
{
    static rules = {
        hand_damage: 5,        // bare hand; axes/pickaxes use chop_power/mine_power (wild_tool_damage)
        reach_half: 24,        // reach box: 1.5 tiles each way from the hero's centre and feet
        swing_seconds: 0.32,   // time between hits while the mouse button is held
        hp_bar_seconds: 2.5
    };
    return rules;
}

/// One entry per resource kind. Footprint is in tiles, from the cell the instance stands on.
/// family: "tree" (chopped down to a stump), "stone" (broken and removed) or "bush" (picked).
function wild_resource_kind(_kind)
{
    static tree_chips = [make_color_rgb(126, 84, 46), make_color_rgb(98, 64, 34), make_color_rgb(158, 112, 64)];
    static tree_leaves = [make_color_rgb(64, 140, 58), make_color_rgb(44, 108, 46), make_color_rgb(98, 170, 70)];
    static kinds = {
        tree: {
            family: "tree", object: obj_tree, hp: 60, footprint_w: 1, footprint_h: 1,
            drop_item: "obj_wood", drop_min: 4, drop_max: 6,
            bonus_item: "obj_wood_sapling", bonus_chance: 0.5,
            fruit_item: "", fruit_min: 0, fruit_max: 0, fruit_chance: 0,
            regen_delay: 10, regen_per_second: 4,   // 10 s after the last hit
            chunk_every: 0, chunk_item: "",
            stump_frame: 4, chip_colours: tree_chips, leaf_colours: tree_leaves,
            map_colour: make_color_rgb(30, 86, 38)
        },
        // Same as a tree, but has a always drops 1-2 honey apples when chopped down.
        apple_tree: {
            family: "tree", object: obj_apple_tree, hp: 60, footprint_w: 1, footprint_h: 1,
            drop_item: "obj_wood", drop_min: 4, drop_max: 6,
            bonus_item: "obj_wood_sapling", bonus_chance: 0.5,
            fruit_item: "obj_HoneyApple", fruit_min: 1, fruit_max: 2, fruit_chance: 1,
            regen_delay: 10, regen_per_second: 4,
            chunk_every: 0, chunk_item: "",
            stump_frame: 4, chip_colours: tree_chips, leaf_colours: tree_leaves,
            map_colour: make_color_rgb(30, 86, 38)
        },
        // Click to pick one shadow berry, three times. Frames 0-2 show what is left, frame 3 is empty.
        berry_bush: {
            family: "bush", object: obj_berry_bush, hp: 3, footprint_w: 2, footprint_h: 2,
            drop_item: "obj_ShadowBerry", drop_min: 1, drop_max: 1,
            bonus_item: "", bonus_chance: 0,
            fruit_item: "", fruit_min: 0, fruit_max: 0, fruit_chance: 0,
            regen_delay: 0, regen_per_second: 0,
            chunk_every: 0, chunk_item: "",
            stump_frame: -1, chip_colours: [], leaf_colours: [make_color_rgb(56, 120, 60), make_color_rgb(40, 96, 52)],
            map_colour: make_color_rgb(48, 104, 52)
        },
        // 하트비트: 흙·잔디에 2~4개씩 모여 자라는 작물. 클릭하면 하나 수확하고 사라집니다.
        // 수확하면 50% 확률로 하트비트 씨앗도 하나 나옵니다 (경작지에 심을 수 있음, scr_wild_farm).
        heartbeet: {
            family: "bush", object: obj_Heartbeet_crop, hp: 1, footprint_w: 1, footprint_h: 1,
            drop_item: "crop_HeartBeet_normal", drop_min: 1, drop_max: 1,
            bonus_item: "obj_HeartBeet_seed", bonus_chance: 0.5,
            fruit_item: "", fruit_min: 0, fruit_max: 0, fruit_chance: 0,
            regen_delay: 0, regen_per_second: 0,
            chunk_every: 0, chunk_item: "",
            remove_on_pick: true,
            stump_frame: -1, chip_colours: [], leaf_colours: [make_color_rgb(150, 56, 76), make_color_rgb(70, 130, 60)],
            map_colour: make_color_rgb(150, 56, 76)
        },
        stone: {
            family: "stone", object: obj_rock, hp: 100, footprint_w: 2, footprint_h: 2,
            drop_item: "obj_stone", drop_min: 2, drop_max: 3,
            bonus_item: "", bonus_chance: 0,
            fruit_item: "", fruit_min: 0, fruit_max: 0, fruit_chance: 0,
            regen_delay: 0, regen_per_second: 0,
            chunk_every: 20, chunk_item: "obj_stone",   // one stone at 80, 60, 40, 20 hp
            stump_frame: -1, chip_colours: [make_color_rgb(136, 136, 146), make_color_rgb(104, 104, 116), make_color_rgb(170, 170, 178)],
            leaf_colours: [],
            map_colour: make_color_rgb(128, 128, 136)
        },
        // 구리 광석: 체력 200, 20%(40 피해)마다 아이템 하나. 돌 30% / 구리 원석 70% (부서질 때 2~3개).
        // chunk_table: 한 번 떨어질 때마다 이 표에서 하나를 굴립니다 ("chunk_every"는 체력의 20%).
        copper_ore: {
            family: "stone", object: obj_copper_ore, hp: 200, footprint_w: 2, footprint_h: 2,
            drop_item: "", drop_min: 0, drop_max: 0,
            bonus_item: "", bonus_chance: 0,
            fruit_item: "", fruit_min: 0, fruit_max: 0, fruit_chance: 0,
            regen_delay: 0, regen_per_second: 0,
            chunk_every: 40, chunk_item: "",
            chunk_table: [{ item: "obj_stone", chance: 0.30 }, { item: "obj_raw_copper", chance: 0.70 }],
            stump_frame: -1, chip_colours: [make_color_rgb(190, 112, 62), make_color_rgb(150, 80, 44), make_color_rgb(136, 136, 146)],
            leaf_colours: [],
            map_colour: make_color_rgb(190, 112, 62)
        },
        // 철 광석: 체력 400, 20%(80 피해)마다 아이템 하나. 돌 40% / 철 원석 60%.
        iron_ore: {
            family: "stone", object: obj_iron_ore, hp: 400, footprint_w: 2, footprint_h: 2,
            drop_item: "", drop_min: 0, drop_max: 0,
            bonus_item: "", bonus_chance: 0,
            fruit_item: "", fruit_min: 0, fruit_max: 0, fruit_chance: 0,
            regen_delay: 0, regen_per_second: 0,
            chunk_every: 80, chunk_item: "",
            chunk_table: [{ item: "obj_stone", chance: 0.40 }, { item: "obj_raw_iron", chance: 0.60 }],
            stump_frame: -1, chip_colours: [make_color_rgb(176, 166, 160), make_color_rgb(120, 112, 112), make_color_rgb(136, 136, 146)],
            leaf_colours: [],
            map_colour: make_color_rgb(168, 150, 144)
        }
    };
    return variable_struct_get(kinds, _kind);
}

function wild_resource_family(_res)
{
    return wild_resource_kind(_res.resource_kind).family;
}

/// True for a bush that still has berries.
function wild_resource_pickable(_res)
{
    return wild_resource_family(_res) == "bush" && _res.hp > 0;
}

/// Drop items. Kept here so the wild works without touching the market data.
function wild_register_items()
{
    // Name the objects directly: with "remove unused assets" on, objects only reached through
    // asset_get_index are left out of the build and their sprites never show.
    var materials = [
        { id: "obj_wood", object: obj_wood, name: "나무", price: 2, description: "시작의 숲 나무를 베어 얻은 나무." },
        { id: "obj_stone", object: obj_stone, name: "돌", price: 2, description: "시작의 숲 바위를 깨서 얻은 돌." },
        { id: "obj_wood_sapling", object: obj_wood_sapling, name: "나무 묘목", price: 3, description: "나무를 베면 가끔 얻는 묘목.",
          // 들고 오른쪽 클릭하면 심습니다 (scr_building placeable). 설치 후 모습은 2번 프레임.
          place: { object: obj_wood_sapling, hits: 2, hit_reset: 1, outline: true, blocks: false,
                   anim_first: 1, anim_count: 1, anim_fps: 0, base_y: 23, base_inset: 4, shadow_dy: 0, shadow_w: 4, shadow_h: 1.5 } },
        { id: "obj_HoneyApple", object: obj_HoneyApple, name: "꿀사과", price: 4, description: "사과나무를 베면 얻는 달콤한 사과.", kind_label: "음식", quality: true },
        { id: "obj_ShadowBerry", object: obj_ShadowBerry, name: "그림자베리", price: 3, description: "베리 덤불에서 딴 열매.", kind_label: "음식", quality: true },
        // 조리대에서 그릇 + 꿀사과 + 그림자베리로 만듭니다 (cooking_table_recipes).
        { id: "obj_fruit_salad", object: obj_fruit_salad, name: "과일 샐러드", price: 100, description: "꿀사과와 그림자베리를 곁들인 과일 샐러드입니다.", kind_label: "음식", quality: true },
        // 그린 슬라임을 잡으면 1~3개 떨어집니다 (scr_monsters). 먹을 수 없는 재료.
        { id: "obj_GreenSlime_jelly", object: obj_GreenSlime_jelly, sprite: spr_GreenSlime_jelly, name: "그린 슬라임 젤리", price: 3,
          description: "그린 슬라임이 남긴 말랑한 젤리.", kind_label: "재료" },
        // 그린 슬라임을 잡으면 20% 확률로 떨어집니다 (scr_monsters).
        { id: "obj_GreenSLime_core", object: obj_GreenSLime_core, sprite: spr_GreenSlime_core, name: "그린 슬라임 핵", price: 20,
          description: "그린 슬라임의 몸속에서 나온 단단한 핵.", kind_label: "재료" },
        // 광석을 캐면 나오는 원석과, 화로에서 녹여 만드는 주괴 (scr_furnace). 1번 프레임 인벤토리, 2번 프레임 손·바닥.
        { id: "obj_raw_copper", object: obj_raw_copper, sprite: spr_raw_copper, name: "구리 원석", price: 4,
          description: "구리 광석에서 나온 원석. 화로에서 녹이세요.", kind_label: "재료" },
        { id: "obj_raw_iron", object: obj_raw_iron, sprite: spr_raw_iron, name: "철 원석", price: 6,
          description: "철 광석에서 나온 원석. 화로에서 녹이세요.", kind_label: "재료" },
        { id: "obj_copper_bar", object: obj_copper_bar, sprite: spr_copper_bar, name: "구리 주괴", price: 12,
          description: "구리 원석을 화로에서 녹여 만든 주괴입니다.", kind_label: "재료" },
        { id: "obj_iron_bar", object: obj_iron_bar, sprite: spr_iron_bar, name: "철 주괴", price: 18,
          description: "철 원석을 화로에서 녹여 만든 주괴입니다.", kind_label: "재료" }
    ];
    for (var i = 0; i < array_length(materials); i++)
    {
        var entry = materials[i];
        var object_asset = entry.object;
        var item_sprite = variable_struct_exists(entry, "sprite") ? entry.sprite
            : (object_exists(object_asset) ? object_get_sprite(object_asset) : noone);
        var definition = {
            id: entry.id, object_id: object_asset, kind: "item", tab: "item",
            material: entry.id == "obj_wood" || entry.id == "obj_stone",
            name: entry.name, sprite: item_sprite,
            sprite_frame: 0, colour: c_white, price: entry.price, description: entry.description,
            // Frame 0 is the inventory icon; frame 1 is drawn in the hand and on the ground.
            world_frame: 1
        };
        // inventory_bind_objects() resets sprites from objects; keep this one.
        if (variable_struct_exists(entry, "sprite")) definition.fixed_sprite = entry.sprite;
        // 툴팁의 분류 표시 (먹을 수 있는 열매는 "음식"). kind는 "item" 그대로 두어 요리 음식과 섞이지 않게 합니다.
        if (variable_struct_exists(entry, "kind_label")) definition.kind_label = entry.kind_label;
        if (variable_struct_exists(entry, "place")) definition.place = entry.place;
        // 품질이 있는 아이템: 하트비트처럼 가방·도감은 0/1번, 손·바닥은 3번 프레임 (quality_id 규칙).
        if (variable_struct_exists(entry, "quality"))
        {
            variable_struct_remove(definition, "world_frame");
            definition.quality_id = "normal";
        }
        global.inventory_definitions[$ entry.id] = definition;
        if (variable_struct_exists(entry, "quality"))
        {
            var high = {};
            var names = variable_struct_get_names(definition);
            for (var n = 0; n < array_length(names); n++) high[$ names[n]] = definition[$ names[n]];
            high.id = entry.id + "_quality_high";
            high.quality_id = "high";
            high.sprite_frame = 1;
            high.description = "고품질 " + entry.name + "입니다.";
            global.inventory_definitions[$ high.id] = high;
        }
    }
}

// ---- Geometry ----------------------------------------------------------------

function wild_resource_footprint(_res)
{
    return wild_resource_footprint_at(_res.resource_kind, _res.cell_col, _res.cell_row);
}

/// Same as wild_resource_footprint, from the kind and cell only (no instance needed, so it also
/// works for resources that are switched off outside the camera; see wild_resources_update_active).
function wild_resource_footprint_at(_kind, _col, _row)
{
    var ts = 16;
    var left = _col * ts;
    var top = _row * ts;
    var family = wild_resource_kind(_kind).family;
    // The sprite's bottom edge sits on the tile's bottom edge, so the trunk ends 4 px above it.
    if (family == "tree") return { x1: left + 3, y1: top + 5, x2: left + 13, y2: top + 11 };
    if (_kind == "heartbeet") return { x1: left + 2, y1: top + 6, x2: left + 14, y2: top + 15 };
    if (family == "bush") return { x1: left + 3, y1: top + 17, x2: left + 29, y2: top + 30 };
    return { x1: left + 2, y1: top + 14, x2: left + 30, y2: top + 29 };
}

// ---- Cell grid (performance) ---------------------------------------------------
// [최적화] 맵 칸마다 그 칸을 차지한 자원 기록 { kind, col, row, inst }을 둡니다.
// 예전에는 충돌·조준 검사 때마다 맵의 나무·돌 수천 개를 모두 돌았는데(슬라임 32마리면 프레임당
// 수십만 번), 이제는 검사 사각형이 걸친 몇 칸만 봅니다. 기록에 종류와 칸이 들어 있어서
// 화면 밖에서 꺼 둔(비활성) 나무도 계속 길을 막습니다.

/// Empties the grid for the current room (called whenever the room's resources are rebuilt).
function wild_resource_grid_reset()
{
    var columns = max(1, room_width div 16);
    var rows = max(1, room_height div 16);
    global.wild_resource_grid = { columns: columns, rows: rows, cells: array_create(columns * rows, undefined) };
    return global.wild_resource_grid;
}

function wild_resource_grid()
{
    if (!variable_global_exists("wild_resource_grid") || !is_struct(global.wild_resource_grid)
        || global.wild_resource_grid.columns != room_width div 16 || global.wild_resource_grid.rows != room_height div 16)
        return wild_resource_grid_reset();
    return global.wild_resource_grid;
}

/// obj_wild_resource Create: marks every footprint cell of the resource (wild map only).
function wild_resource_grid_add(_res)
{
    if (room != rm_survival) return;
    var grid = wild_resource_grid();
    var def = wild_resource_kind(_res.resource_kind);
    var rec = { kind: _res.resource_kind, col: _res.cell_col, row: _res.cell_row, inst: _res.id };
    for (var fy = 0; fy < def.footprint_h; fy++)
        for (var fx = 0; fx < def.footprint_w; fx++)
        {
            var c = _res.cell_col + fx;
            var r = _res.cell_row + fy;
            if (c >= 0 && r >= 0 && c < grid.columns && r < grid.rows) grid.cells[r * grid.columns + c] = rec;
        }
}

/// Call right before a resource is destroyed (broken stone, picked heartbeet).
function wild_resource_grid_remove(_res)
{
    if (room != rm_survival) return;
    var grid = wild_resource_grid();
    var def = wild_resource_kind(_res.resource_kind);
    for (var fy = 0; fy < def.footprint_h; fy++)
        for (var fx = 0; fx < def.footprint_w; fx++)
        {
            var c = _res.cell_col + fx;
            var r = _res.cell_row + fy;
            if (c < 0 || r < 0 || c >= grid.columns || r >= grid.rows) continue;
            var rec = grid.cells[r * grid.columns + c];
            if (is_struct(rec) && rec.inst == _res.id) grid.cells[r * grid.columns + c] = undefined;
        }
}

/// Record of the resource covering cell (_col, _row), or undefined.
function wild_resource_grid_get(_col, _row)
{
    var grid = wild_resource_grid();
    if (_col < 0 || _row < 0 || _col >= grid.columns || _row >= grid.rows) return undefined;
    return grid.cells[_row * grid.columns + _col];
}

/// [최적화] 카메라 주변(화면 + 여유 160px)의 나무·돌·덤불만 켜 두고 나머지는 끕니다
/// (instance_deactivate). 꺼진 것은 Step/Draw를 하지 않으니 수천 개가 매 프레임 돌던 비용이
/// 사라집니다. 길막기는 칸 기록(wild_resource_grid)으로 하므로 화면 밖 슬라임도 나무를 못 지나갑니다.
/// 카메라가 32px 넘게 움직였을 때만 다시 계산합니다 (여유가 160px라 가장자리에서 튀어나오지 않음).
function wild_resources_update_active(_controller)
{
    if (view_camera[0] == -1) return;
    var cam = view_camera[0];
    var vx = camera_get_view_x(cam);
    var vy = camera_get_view_y(cam);
    var vw = camera_get_view_width(cam);
    var vh = camera_get_view_height(cam);
    if (abs(vx - _controller.active_view_x) < 32 && abs(vy - _controller.active_view_y) < 32
        && vw == _controller.active_view_w && vh == _controller.active_view_h) return;
    _controller.active_view_x = vx;
    _controller.active_view_y = vy;
    _controller.active_view_w = vw;
    _controller.active_view_h = vh;
    var margin = 160;
    instance_deactivate_object(obj_wild_resource);
    instance_activate_region(vx - margin, vy - margin, vw + margin * 2, vh + margin * 2, true);
}

/// Ground point where chips fly from and drops land.
function wild_resource_base(_res)
{
    var area = wild_resource_footprint(_res);
    return { x: (area.x1 + area.x2) * 0.5, y: area.y2 };
}

function wild_resource_blocks(_x1, _y1, _x2, _y2)
{
    if (room != rm_survival) return false;
    // [최적화] 모든 자원을 도는 대신 사각형이 걸친 칸의 기록만 봅니다 (wild_resource_grid).
    // Footprints never leave their own cells, so only the cells the rectangle touches matter.
    var c1 = floor(_x1 / 16);
    var c2 = floor(_x2 / 16);
    var r1 = floor(_y1 / 16);
    var r2 = floor(_y2 / 16);
    for (var r = r1; r <= r2; r++)
        for (var c = c1; c <= c2; c++)
        {
            var rec = wild_resource_grid_get(c, r);
            if (!is_struct(rec)) continue;   // stumps stay in the grid: they keep blocking like the standing tree
            if (wild_resource_kind(rec.kind).family == "bush") continue;   // bushes can be walked through
            var area = wild_resource_footprint_at(rec.kind, rec.col, rec.row);
            if (_x2 > area.x1 && _x1 < area.x2 && _y2 > area.y1 && _y1 < area.y2) return true;
        }
    return false;
}

function wild_resource_refresh_frame(_res)
{
    var def = wild_resource_kind(_res.resource_kind);
    if (_res.stump && def.stump_frame >= 0) { _res.image_index = def.stump_frame; return; }
    var family = wild_resource_family(_res);
    if (_res.resource_kind == "heartbeet")
    {
        // 다 자란 모습(마지막 프레임)으로 고정합니다.
        _res.image_index = sprite_get_number(_res.sprite_index) - 1;
        return;
    }
    if (family == "bush")
    {
        // Frame 0 full, one frame further per berry picked, frame 3 empty.
        _res.image_index = clamp(_res.max_hp - _res.hp, 0, sprite_get_number(_res.sprite_index) - 1);
        return;
    }
    if (family == "tree")
    {
        // Frame 0 untouched, frames 1-3 while chopping, frame 4 the stump.
        _res.image_index = _res.hp >= _res.max_hp ? 0 : 1 + min(2, floor((1 - _res.hp / _res.max_hp) * 3));
        return;
    }
    _res.image_index = 0;
}

// ---- Session state (hp, stumps, removed stones) --------------------------------

function wild_resource_state(_seed)
{
    if (!variable_global_exists("wild_resource_states") || !is_struct(global.wild_resource_states)
        || global.wild_resource_states.seed != _seed)
        global.wild_resource_states = { seed: _seed, cells: {} };
    return global.wild_resource_states.cells;
}

function wild_resource_save(_res)
{
    // 야생을 나가거나 다시 만드는 중에는 월드가 없습니다. 그때는 저장할 것이 없습니다.
    if (!variable_global_exists("wild_world") || !is_struct(global.wild_world)) return;
    var cells = wild_resource_state(global.wild_world.seed);
    var state = { hp: _res.hp, stump: _res.stump, removed: _res.removed };
    if (variable_instance_exists(_res, "picked_at") && _res.picked_at >= 0) state.picked_at = _res.picked_at;
    cells[$ _res.cell_key] = state;
}

// ---- Placement -----------------------------------------------------------------

/// Places every biome's spawn rules. Same seed = same forest; chopped state survives re-entry.
function wild_world_spawn_resources(_world)
{
    var spawn = wild_resources_spawn_begin(_world);
    wild_resources_spawn_rows(_world, spawn, 1, _world.rows - 2);
    wild_resources_spawn_guarantee(_world, spawn);   // 9청크마다 광석 하나 이상 (scr_wild_veins)
}

/// Shared state for placing resources a few rows at a time (behind the loading screen).
function wild_resources_spawn_begin(_world)
{
    with (obj_wild_resource) instance_destroy();
    wild_resource_grid_reset();
    return {
        occupied: array_create(_world.columns * _world.rows, false),
        cells: wild_resource_state(_world.seed),
        cluster: wild_noise_create(_world, 9, 501),
        group_centres: [],  // 하트비트 무리의 중심 칸들 (서로 20타일 이상 떨어뜨리려고 기억합니다)
        group_counts: {}    // 9청크 구역별 돌·구리·철 광석 수 (wild_spawn_note_node)
    };
}

function wild_resources_spawn_rows(_world, _spawn, _row_from, _row_to)
{
    var columns = _world.columns;
    var rows = _world.rows;
    var occupied = _spawn.occupied;
    var cells = _spawn.cells;
    var cluster = _spawn.cluster;

    for (var row = max(1, _row_from); row < min(_row_to, rows - 2); row++)
    {
        // Seeded per row, so the same seed places the same forest however the rows are split.
        random_set_seed(_world.seed + 500 + row * 7919);
        for (var col = 1; col < columns - 2; col++)
        {
            var i = row * columns + col;
            var biome = global.wild_biomes[_world.biome_map[i]];
            if (!variable_struct_exists(biome, "spawns")) continue;
            var dist = point_distance(_world.center_col, _world.center_row, col + 0.5, row + 0.5);
            for (var r = 0; r < array_length(biome.spawns); r++)
            {
                var rule = biome.spawns[r];
                var chance = rule.density;
                // 광맥 안에서는 돌·구리·철 스폰 확률이 5배 (rule.boost, scr_wild_veins)
                if (variable_struct_exists(rule, "boost") && wild_vein_at(_world, col, row)) chance *= rule.boost;
                if (rule.cluster) chance *= 0.2 + 1.6 * wild_noise_sample(cluster, col, row);
                if (random(1) >= chance) continue;
                if (dist < rule.min_dist) continue;
                // A spawn may turn into a rarer variant (apple tree, berry bush) of the same spot.
                var kind = rule.kind;
                if (variable_struct_exists(rule, "variants"))
                {
                    var roll = random(1);
                    for (var v = 0; v < array_length(rule.variants); v++)
                    {
                        if (roll < rule.variants[v].chance) { kind = rule.variants[v].kind; break; }
                        roll -= rule.variants[v].chance;
                    }
                }
                var def = wild_resource_kind(kind);
                if (!wild_resource_fits(_world, occupied, col, row, def, rule, biome.index)) continue;
                // 무리 규칙(하트비트): 한 번 나오면 주변 2~4칸에 같이 자랍니다.
                if (variable_struct_exists(rule, "group"))
                {
                    // 다른 무리의 중심에서 20타일 안이면 이 무리는 만들지 않습니다.
                    var too_close = false;
                    for (var gi = 0; gi < array_length(_spawn.group_centres); gi++)
                    {
                        var centre = _spawn.group_centres[gi];
                        if (centre.kind == kind && point_distance(centre.col, centre.row, col, row) < 20) { too_close = true; break; }
                    }
                    if (too_close) continue;
                    var wanted = irandom_range(rule.group.min, rule.group.max);
                    var made = 0;
                    var tries = 0;
                    while (made < wanted && tries < 24)
                    {
                        // 앞쪽 시도는 바로 옆 칸(인접 8칸, 대각선 포함)을 먼저 노리고, 안 되면 2칸 밖까지 넓힙니다.
                        var reach = tries < 12 ? 1 : 2;
                        var gx = tries == 0 ? col : col + irandom_range(-reach, reach);
                        var gy = tries == 0 ? row : row + irandom_range(-reach, reach);
                        tries++;
                        if (gx < 1 || gy < 1 || gx >= columns - 2 || gy >= rows - 2) continue;
                        if (wild_resource_place(_world, _spawn, kind, gx, gy, rule, biome.index)) made++;
                    }
                    if (made > 0) array_push(_spawn.group_centres, { kind: kind, col: col, row: row });
                    break;
                }

                var key = string(col) + "_" + string(row);
                var saved = variable_struct_exists(cells, key) ? cells[$ key] : undefined;
                wild_spawn_note_node(_spawn, kind, col, row);   // 9청크 광석 보장용 (이미 캔 자리도 셉니다)
                if (is_struct(saved) && saved.removed) break;
                for (var fy = -rule.gap; fy < def.footprint_h + rule.gap; fy++)
                    for (var fx = -rule.gap; fx < def.footprint_w + rule.gap; fx++)
                    {
                        var cx = col + fx;
                        var cy = row + fy;
                        if (cx >= 0 && cy >= 0 && cx < columns && cy < rows) occupied[cy * columns + cx] = true;
                    }
                wild_resource_create(_world, kind, col, row, key, saved);
                break;
            }
        }
    }
}

/// Creates one resource at a cell and remembers it for re-entry (wild_resources_restore).
function wild_resource_create(_world, _kind, _col, _row, _key, _saved)
{
    var def = wild_resource_kind(_kind);
    var px = _col * 16 + def.footprint_w * 8;
    // Sprite origins are centred; the sprite's bottom edge sits on the bottom edge of
    // its (lowest) tile. Tree 48x64: origin 32 above the bottom. Bush 32x32: 16. Heartbeet 16x16: 8.
    var py = def.family == "tree" ? _row * 16 + 16 - 32 : (def.family == "bush" ? _row * 16 + def.footprint_h * 16 - def.footprint_h * 8 : _row * 16 + 16);
    // Draw order follows the bottom of the trunk / leaves, where the hero's feet pass.
    var base_depth = def.family == "tree" ? -(_row * 16 + 12)
        : (def.family == "bush" ? -(_row * 16 + def.footprint_h * 16 - 1) : -(_row + def.footprint_h) * 16);
    var inst = instance_create_depth(px, py, base_depth, def.object, {
        resource_kind: _kind, cell_col: _col, cell_row: _row, cell_key: _key,
        hp: is_struct(_saved) ? _saved.hp : def.hp, stump: is_struct(_saved) ? _saved.stump : false,
        picked_at: is_struct(_saved) && variable_struct_exists(_saved, "picked_at") ? _saved.picked_at : -1
    });
    wild_resource_paint_map(_world, inst);
    // Remembered so re-entering the room puts the same resource back without
    // rolling the whole forest again (wild_resources_restore).
    if (variable_struct_exists(_world, "spawn_records"))
        array_push(_world.spawn_records, { kind: _kind, object: def.object, col: _col, row: _row,
            key: _key, x: px, y: py, depth: base_depth });
    return inst;
}

/// Places one resource of a group if its cell is free and fits; returns true when it did.
function wild_resource_place(_world, _spawn, _kind, _col, _row, _rule, _biome_index)
{
    var def = wild_resource_kind(_kind);
    if (!wild_resource_fits(_world, _spawn.occupied, _col, _row, def, _rule, _biome_index)) return false;
    var key = string(_col) + "_" + string(_row);
    var saved = variable_struct_exists(_spawn.cells, key) ? _spawn.cells[$ key] : undefined;
    // 이미 수확한 칸은 비워 둡니다 (그 칸은 사용한 것으로 칩니다).
    for (var fy = -_rule.gap; fy < def.footprint_h + _rule.gap; fy++)
        for (var fx = -_rule.gap; fx < def.footprint_w + _rule.gap; fx++)
        {
            var cx = _col + fx;
            var cy = _row + fy;
            if (cx >= 0 && cy >= 0 && cx < _world.columns && cy < _world.rows) _spawn.occupied[cy * _world.columns + cx] = true;
        }
    if (is_struct(saved) && saved.removed) return true;
    wild_resource_create(_world, _kind, _col, _row, key, saved);
    return true;
}

/// Re-entry: creates the resources remembered by wild_resources_spawn_rows, from record _from,
/// at most _count of them, with their current hp / stump state. Removed ones stay gone.
/// Their minimap colours are still in world.map_colours. Returns the next record index.
function wild_resources_restore(_world, _from, _count)
{
    var records = _world.spawn_records;
    var cells = wild_resource_state(_world.seed);
    var last = min(array_length(records), _from + _count);
    for (var n = _from; n < last; n++)
    {
        var rec = records[n];
        var saved = variable_struct_exists(cells, rec.key) ? cells[$ rec.key] : undefined;
        if (is_struct(saved) && saved.removed) continue;
        var def = wild_resource_kind(rec.kind);
        instance_create_depth(rec.x, rec.y, rec.depth, rec.object, {
            resource_kind: rec.kind, cell_col: rec.col, cell_row: rec.row, cell_key: rec.key,
            hp: is_struct(saved) ? saved.hp : def.hp, stump: is_struct(saved) ? saved.stump : false,
            picked_at: is_struct(saved) && variable_struct_exists(saved, "picked_at") ? saved.picked_at : -1
        });
    }
    return last;
}

function wild_resource_fits(_world, _occupied, _col, _row, _def, _rule, _biome_index)
{
    for (var fy = 0; fy < _def.footprint_h; fy++)
        for (var fx = 0; fx < _def.footprint_w; fx++)
        {
            var cx = _col + fx;
            var cy = _row + fy;
            if (cx >= _world.columns || cy >= _world.rows) return false;
            var i = cy * _world.columns + cx;
            if (_occupied[i] || _world.biome_map[i] != _biome_index) return false;
            if (_world.wall_map[i] != WILD_EDGE_NONE) return false;   // nothing on walls, wall sides or floor sides
            if (!array_contains(_rule.on, _world.family_map[i])) return false;
        }
    return true;
}

/// Trees show as dark canopy and stones as grey on the map; stumps go back to ground colour.
function wild_resource_paint_map(_world, _res)
{
    if (!variable_struct_exists(_world, "map_colours") || array_length(_world.map_colours) == 0) return;
    var def = wild_resource_kind(_res.resource_kind);
    for (var fy = 0; fy < def.footprint_h; fy++)
        for (var fx = 0; fx < def.footprint_w; fx++)
        {
            var cx = _res.cell_col + fx;
            var cy = _res.cell_row + fy;
            if (_res.stump || _res.removed) wild_minimap_refresh_cell(_world, cx, cy);
            else _world.map_colours[cy * _world.columns + cx] = def.map_colour;
            minimap_tile_changed(_world.tilemap, cx, cy);
        }
}

// ---- Hitting -------------------------------------------------------------------

/// One swing at a resource. Returns true when the resource broke.
function wild_harvest_hit(_hero, _res, _controller)
{
    if (_res.stump) return wild_stump_hit(_hero, _res, _controller);
    var rules = wild_harvest_rules();
    var def = wild_resource_kind(_res.resource_kind);
    var base = wild_resource_base(_res);
    var old_hp = _res.hp;
    _res.hp = max(0, _res.hp - wild_tool_damage(_hero, wild_resource_family(_res)));
    _res.shake_time = 0.2;
    _res.flash = 1;
    _res.hp_bar_timer = rules.hp_bar_seconds;
    _res.since_hit = 0;   // trees start healing again 10 s after the last hit
    player_stats_on_attack_hit();   // 공격 성공 5번마다 허기 1 감소 (scr_ui_anim)

    // Hit sound by resource type: wood for trees, rock for stones.
    // The blow that fells a tree or breaks a stone plays the hit and the break sound together.
    var family = wild_resource_family(_res);
    if (family == "tree")
    {
        sfx_play(snd_attack_tree, 0.08);
        if (_res.hp <= 0) sfx_play(snd_break_tree, 0.05);
    }
    else if (family == "stone")
    {
        sfx_play(snd_attack_rock, 0.08);
        if (_res.hp <= 0) sfx_play(snd_break_rock, 0.05);
    }

    // Stones give a chunk every time hp passes a multiple of chunk_every.
    // 광석(chunk_table)은 매번 표에서 굴려 돌 또는 원석이 나옵니다.
    var has_table = variable_struct_exists(def, "chunk_table");
    if (def.chunk_every > 0)
    {
        for (var mark = _res.max_hp - def.chunk_every; mark > 0; mark -= def.chunk_every)
            if (old_hp > mark && _res.hp <= mark)
                wild_resource_drop(has_table ? wild_resource_roll_table(def.chunk_table) : def.chunk_item, 1, base);
    }

    if (_res.hp <= 0)
    {
        // 광석: 부서질 때는 돌처럼 2~3개를 (하나씩) 표에서 굴립니다.
        if (has_table)
            repeat (irandom_range(2, 3) + skill_mine_bonus()) wild_resource_drop(wild_resource_roll_table(def.chunk_table), 1, base);   // 채집 스킬 "채광"
        else
        {
            // 채집 스킬: 나무는 "벌목", 돌은 "채광"만큼 더 나옵니다.
            var skill_extra = family == "tree" ? skill_wood_bonus() : (family == "stone" ? skill_mine_bonus() : 0);
            wild_resource_drop(def.drop_item, irandom_range(def.drop_min, def.drop_max) + skill_extra, base);
        }
        if (def.bonus_item != "" && random(1) < skill_seed_chance(def.bonus_chance)) wild_resource_drop(def.bonus_item, 1, base);   // 농사 스킬 "씨앗 채집꾼"
        if (def.fruit_item != "" && random(1) < def.fruit_chance) wild_resource_drop(def.fruit_item, irandom_range(def.fruit_min, def.fruit_max), base);
        if (def.stump_frame >= 0) _res.stump = true;
        else _res.removed = true;
        // Particles stay on the resource's own layer; a removed stone hands them to the controller.
        wild_particles_break(_res.removed ? _controller : _res, _res, def, base);
        wild_resource_refresh_frame(_res);
        wild_resource_save(_res);
        wild_resource_paint_map(global.wild_world, _res);
        if (_res.removed)
        {
            wild_resource_grid_remove(_res);   // the cell no longer blocks (grid used for collision)
            instance_destroy(_res);
        }
        return true;
    }
    wild_particles_hit(_res, _res, def, base);
    wild_resource_refresh_frame(_res);
    wild_resource_save(_res);
    return false;
}

#macro WILD_STUMP_HITS 3   // 나무 밑동은 도끼로 이만큼 때리면 캐집니다

/// 도끼(chop_power가 있는 아이템)를 들고 있으면 true.
function wild_holding_axe(_hero)
{
    if (_hero == noone || !instance_exists(_hero) || !variable_global_exists("inventory_slots")) return false;
    if (_hero.inventory_selected_slot >= array_length(global.inventory_slots)) return false;
    var slot = global.inventory_slots[_hero.inventory_selected_slot];
    if (!is_struct(slot)) return false;
    var item = inventory_get_item(slot.id);
    return !is_undefined(item) && variable_struct_exists(item, "chop_power");
}

/// 나무 밑동 타격: 도끼로 WILD_STUMP_HITS번 때리면 없어지고 나무 하나가 나옵니다. 캐졌으면 true.
function wild_stump_hit(_hero, _res, _controller)
{
    if (!wild_holding_axe(_hero)) return false;
    var def = wild_resource_kind(_res.resource_kind);
    var base = wild_resource_base(_res);
    _res.stump_hits += 1;
    _res.shake_time = 0.2;
    _res.flash = 1;
    player_stats_on_attack_hit();
    sfx_play(snd_attack_tree, 0.08);
    if (_res.stump_hits < WILD_STUMP_HITS)
    {
        wild_particles_burst(_res, base.x, base.y, 4, def.chip_colours, 5, 38, "chip");
        return false;
    }
    sfx_play(snd_break_tree, 0.05);
    wild_resource_drop("obj_wood", 1, base);
    _res.removed = true;
    wild_particles_burst(_controller, base.x, base.y, 6, def.chip_colours, 12, 55, "chip");
    wild_resource_save(_res);
    wild_resource_paint_map(global.wild_world, _res);
    wild_resource_grid_remove(_res);
    // 묘목에서 자란 나무는 목록에서도 빼야 야생에 다시 들어왔을 때 되살아나지 않습니다 (scr_wild_time).
    var grown = wild_grown_trees();
    for (var i = array_length(grown) - 1; i >= 0; i--)
        if (grown[i].col == _res.cell_col && grown[i].row == _res.cell_row) array_delete(grown, i, 1);
    instance_destroy(_res);
    return true;
}

/// 확률표 [{ item, chance }, ...]에서 하나를 굴립니다 (chance 합이 1).
function wild_resource_roll_table(_table)
{
    var roll = random(1);
    for (var i = 0; i < array_length(_table); i++)
    {
        if (roll < _table[i].chance) return _table[i].item;
        roll -= _table[i].chance;
    }
    return _table[array_length(_table) - 1].item;
}

/// 한 번 칠 때의 피해: 맨손은 hand_damage, 손에 든 아이템에 벌목(chop_power)·채광(mine_power)이 있으면
/// 나무에는 벌목, 돌에는 채광 값을 씁니다 (나무 도끼·나무 곡괭이, scr_inventory crafting_item_entries).
function wild_tool_damage(_hero, _family)
{
    var damage = wild_harvest_rules().hand_damage;
    if (_hero == noone || !instance_exists(_hero) || !variable_global_exists("inventory_slots")) return damage;
    if (_hero.inventory_selected_slot >= array_length(global.inventory_slots)) return damage;
    var slot = global.inventory_slots[_hero.inventory_selected_slot];
    if (!is_struct(slot)) return damage;
    var item = inventory_get_item(slot.id);
    if (is_undefined(item)) return damage;
    if (_family == "tree" && variable_struct_exists(item, "chop_power")) damage = max(damage, item.chop_power);
    if (_family == "stone" && variable_struct_exists(item, "mine_power")) damage = max(damage, item.mine_power);
    return damage;
}

/// Picks one berry from a bush. Returns true when something was picked.
function wild_bush_pick(_hero, _res)
{
    if (!wild_resource_pickable(_res)) return false;
    var def = wild_resource_kind(_res.resource_kind);
    var base = wild_resource_base(_res);
    // 그림자베리: 가득 찬 덤불에서 처음 딴 시각을 기억합니다. 24시간 뒤 밤에 다시 가득 찹니다 (scr_wild_time).
    if (_res.hp >= _res.max_hp) _res.picked_at = wild_time_now();
    _res.hp -= 1;
    _res.shake_time = 0.15;
    // 한 번 따면 사라지는 작물(하트비트 등)은 작물 수확 소리, 열매는 열매 소리
    var crop_pick = variable_struct_exists(def, "remove_on_pick") && def.remove_on_pick;
    sfx_play(crop_pick ? snd_harvest_crop : snd_harvest_berry, 0.06);
    wild_resource_drop(def.drop_item, 1, base);
    if (random(1) < skill_forage_extra_chance()) wild_resource_drop(def.drop_item, 1, base);   // 채집 스킬 "풍성한 수확"
    if (def.bonus_item != "" && random(1) < skill_seed_chance(def.bonus_chance)) wild_resource_drop(def.bonus_item, 1, base);
    // 하트비트처럼 한 번 따면 사라지는 작물: 칸을 비우고 다시 나오지 않게 기록합니다.
    if (variable_struct_exists(def, "remove_on_pick") && def.remove_on_pick)
    {
        _res.removed = true;
        wild_resource_save(_res);
        wild_resource_paint_map(global.wild_world, _res);
        wild_resource_grid_remove(_res);
        instance_destroy(_res);
        return true;
    }
    wild_particles_leaves(_res, base, def.leaf_colours, 2, 6, 20);
    wild_resource_refresh_frame(_res);
    wild_resource_save(_res);
    return true;
}

/// Spreads drops one by one in front of (below) the base so they never land behind the
/// tree or stone that dropped them.
/// 수확물 하나가 고품질이 될 확률(%). 작물·꿀사과·그림자베리 모두 같습니다.
#macro HIGH_QUALITY_PERCENT 4

/// 고품질 버전이 있는 아이템이면 4% 확률로 고품질 id, 아니면 받은 id 그대로.
function wild_quality_roll_id(_item_id)
{
    var base = _item_id;
    var high_id = "";
    if (string_copy(_item_id, 1, 5) == "crop_" && string_length(_item_id) > 7
        && string_copy(_item_id, string_length(_item_id) - 6, 7) == "_normal")
        high_id = string_copy(_item_id, 1, string_length(_item_id) - 7) + "_high";
    else if (string_copy(_item_id, 1, 4) == "obj_") high_id = _item_id + "_quality_high";
    if (high_id != "" && !is_undefined(inventory_get_item(high_id)) && random(100) < skill_quality_percent(_item_id)) return high_id;
    return base;
}

function wild_resource_drop(_item_id, _quantity, _base)
{
    if (is_undefined(inventory_get_item(_item_id))) return;
    for (var i = 0; i < _quantity; i++)
    {
        item_drop_create(wild_quality_roll_id(_item_id), 1, _base.x + random_range(-11, 11),
            _base.y + random_range(6, 11), room_get_name(room));
    }
}

function wild_hero_feet(_hero)
{
    return _hero.y + (sprite_get_bbox_bottom(_hero.sprite_index) - sprite_get_yoffset(_hero.sprite_index)) * _hero.image_yscale;
}

// ---- Pointer and targeting -------------------------------------------------------

/// Mouse in room coordinates through the current camera.
function wild_pointer_room()
{
    if (view_camera[0] == -1) return undefined;
    var camera = view_camera[0];
    var rect = application_get_position();
    var wx = window_mouse_get_x();
    var wy = window_mouse_get_y();
    if (!point_in_rectangle(wx, wy, rect[0], rect[1], rect[2] - 1, rect[3] - 1)) return undefined;
    return {
        x: camera_get_view_x(camera) + (wx - rect[0]) * camera_get_view_width(camera) / (rect[2] - rect[0]),
        y: camera_get_view_y(camera) + (wy - rect[1]) * camera_get_view_height(camera) / (rect[3] - rect[1])
    };
}

function wild_hero_cell(_hero)
{
    return { col: floor(_hero.x / 16), row: floor(wild_hero_feet(_hero) / 16) };
}

/// Tiles the hero can touch: a box 1.5 tiles (24 px) each way from the hero's centre and feet,
/// plus _extra_tiles. Centred on a tile it covers 3x3; standing between two tiles it reaches
/// two tiles to each side. A tile must overlap the box by more than 4 px to count.
function hero_reach_box(_x, _feet_y, _extra_tiles = 0)
{
    var half = 24 + _extra_tiles * 16;
    var edge = 4;
    return {
        c1: floor((_x - half + edge) / 16), c2: floor((_x + half - edge) / 16),
        r1: floor((_feet_y - half + edge) / 16), r2: floor((_feet_y + half - edge) / 16)
    };
}

function wild_hero_reach(_hero)
{
    return hero_reach_box(_hero.x, wild_hero_feet(_hero));
}

/// True when any footprint tile of the resource lies in the reach box.
function wild_resource_in_reach(_res, _box)
{
    var def = wild_resource_kind(_res.resource_kind);
    return _res.cell_col <= _box.c2 && _res.cell_col + def.footprint_w - 1 >= _box.c1
        && _res.cell_row <= _box.r2 && _res.cell_row + def.footprint_h - 1 >= _box.r1;
}

function wild_resource_at_cell(_col, _row)
{
    // [최적화] 칸 기록으로 바로 찾습니다. 꺼져 있는(화면 밖) 자원은 instance_exists가 false라 noone.
    var rec = wild_resource_grid_get(_col, _row);
    if (!is_struct(rec) || !instance_exists(rec.inst)) return noone;
    if (rec.inst.removed) return noone;
    return rec.inst;
}

/// Aim like Core Keeper: the pointed tile is pinned inside the reach box.
/// Returns { col, row, x, y, inst } where inst is the resource to hit (or noone).
/// Trees are hit only through their trunk tile; a stone under the pointer wins when part of
/// it is in reach.
function wild_harvest_target(_hero, _point)
{
    if (is_undefined(_point)) return undefined;
    var box = wild_hero_reach(_hero);
    var world = global.wild_world;
    var col = clamp(floor(_point.x / 16), max(0, box.c1), min(world.columns - 1, box.c2));
    var row = clamp(floor(_point.y / 16), max(0, box.r1), min(world.rows - 1, box.r2));

    var pointed = noone;
    var best_depth = 100000000;
    // [최적화] 맵의 모든 자원 대신 마우스 주변 5x5칸의 돌만 봅니다. 돌 그림(32x32)은 자기 2x2칸
    // 안에 들어가므로 이 범위면 충분합니다 (돌 그림을 크게 바꾸면 범위를 넓히세요).
    var point_col = floor(_point.x / 16);
    var point_row = floor(_point.y / 16);
    for (var pr = point_row - 2; pr <= point_row + 2; pr++)
        for (var pc = point_col - 2; pc <= point_col + 2; pc++)
        {
            var rec = wild_resource_grid_get(pc, pr);
            if (!is_struct(rec) || wild_resource_kind(rec.kind).family != "stone") continue;
            var candidate = rec.inst;
            if (!instance_exists(candidate) || candidate.stump || candidate.removed) continue;
            if (!point_in_rectangle(_point.x, _point.y, candidate.bbox_left, candidate.bbox_top, candidate.bbox_right, candidate.bbox_bottom)) continue;
            if (candidate.depth < best_depth) { pointed = candidate; best_depth = candidate.depth; }
        }
    var inst = noone;
    if (pointed != noone && wild_resource_in_reach(pointed, box)) inst = pointed;
    else
    {
        var at_cell = wild_resource_at_cell(col, row);
        // 밑동은 도끼를 들었을 때만 대상이 됩니다.
        if (at_cell != noone && (!at_cell.stump || wild_holding_axe(_hero))
            && (wild_resource_family(at_cell) != "bush" || at_cell.hp > 0)) inst = at_cell;
    }
    return { col: col, row: row, x: col * 16, y: row * 16, inst: inst };
}

/// One attack swing: face the target (or the pointer), play the swing, and hit the resource
/// if there is one. The hero holds the attack pose in place for a moment.
function wild_hero_attack(_hero, _point, _hover, _controller)
{
    var target = is_undefined(_hover) ? noone : _hover.inst;
    // Face the mouse with the same rule as walking and standing, so a diagonal target
    // doesn't flip the hero from the side to the back at the moment of the hit.
    var dx = _point.x - _hero.x;
    var dy = _point.y - _hero.y;
    if (abs(dx) >= abs(dy)) _hero.facing = dx >= 0 ? HeroFacing.Right : HeroFacing.Left;
    else _hero.facing = dy >= 0 ? HeroFacing.Down : HeroFacing.Up;
    _hero.start_attack();
    sfx_play(snd_attack, 0.06);   // 평타 휘두르는 소리

    // 마우스가 가리키는 슬라임이 손 닿는 곳에 있으면 나무·돌보다 먼저 맞습니다 (scr_monsters).
    var monster = monster_attack_target(_hero, _point);
    if (monster != noone)
    {
        monster_take_hit(monster, _hero, monster_player_damage(_hero), _controller);
        return;
    }
    if (target != noone && instance_exists(target)) wild_harvest_hit(_hero, target, _controller);
}

/// Slowly heals a damaged tree once regen_delay seconds have passed since the last hit.
function wild_resource_regenerate(_res, _dt)
{
    _res.since_hit += _dt;
    if (_res.stump || _res.removed || _res.hp >= _res.max_hp) return;
    var def = wild_resource_kind(_res.resource_kind);
    if (def.regen_per_second <= 0 || _res.since_hit < def.regen_delay) return;
    // Only the time past regen_delay heals. _dt can be long after the tree was switched off
    // outside the camera (wild_resources_update_active), so it catches up correctly.
    var heal_time = min(_dt, _res.since_hit - def.regen_delay);
    _res.hp = min(_res.max_hp, _res.hp + def.regen_per_second * heal_time);
    wild_resource_refresh_frame(_res);
    wild_resource_save(_res);
}

// ---- Particles -------------------------------------------------------------------

function wild_particle_add(_controller, _p)
{
    if (array_length(_controller.particles) >= 500) array_delete(_controller.particles, 0, 1);
    array_push(_controller.particles, _p);
}

function wild_particles_burst(_controller, _x, _y, _z, _colours, _count, _speed, _kind)
{
    for (var i = 0; i < _count; i++)
    {
        var angle = random(360);
        var spd = random_range(_speed * 0.4, _speed);
        var life = _kind == "leaf" ? random_range(1.2, 1.9) : (_kind == "dust" ? random_range(0.35, 0.6) : random_range(0.7, 1.1));
        wild_particle_add(_controller, {
            kind: _kind, x: _x + random_range(-3, 3), y: _y + random_range(-2, 2), z: _z,
            vx: lengthdir_x(spd, angle), vy: lengthdir_y(spd * 0.55, angle),
            vz: _kind == "chip" ? random_range(40, 95) : (_kind == "dust" ? random_range(6, 14) : 0),
            life: life, max_life: life, age: random(2),
            colour: array_length(_colours) > 0 ? _colours[irandom(array_length(_colours) - 1)] : c_white,
            size: _kind == "dust" ? random_range(2, 3.5) : (_kind == "leaf" ? 2 : choose(1, 2, 2))
        });
    }
}

/// Leaves that come loose from the canopy and flutter down to the ground in front of the tree.
function wild_particles_leaves(_controller, _base, _colours, _count, _z_min = 28, _z_max = 54)
{
    if (array_length(_colours) == 0) return;
    for (var i = 0; i < _count; i++)
    {
        var height = random_range(_z_min, _z_max);
        var fall = random_range(11, 19);
        var life = height / fall + random_range(0.7, 1.2);
        wild_particle_add(_controller, {
            kind: "leaf", x: _base.x + random_range(-15, 15), y: _base.y + random_range(-3, 6), z: height,
            vx: random_range(-9, 9), vy: 0, vz: 0, fall: fall,
            life: life, max_life: life, age: random(2),
            colour: _colours[irandom(array_length(_colours) - 1)], size: 2
        });
    }
}

function wild_particles_hit(_controller, _res, _def, _base)
{
    if (_controller == noone) return;
    wild_particles_burst(_controller, _base.x, _base.y, 6, _def.chip_colours, 5, 38, "chip");
    if (array_length(_def.leaf_colours) > 0)
        wild_particles_leaves(_controller, _base, _def.leaf_colours, irandom_range(2, 3));
    else
        wild_particles_burst(_controller, _base.x, _base.y, 2, [make_color_rgb(190, 186, 176)], 2, 14, "dust");
}

function wild_particles_break(_controller, _res, _def, _base)
{
    if (_controller == noone) return;
    wild_particles_burst(_controller, _base.x, _base.y, 8, _def.chip_colours, 16, 60, "chip");
    wild_particles_burst(_controller, _base.x, _base.y, 2, [make_color_rgb(200, 194, 182), make_color_rgb(170, 164, 152)], 9, 26, "dust");
    if (array_length(_def.leaf_colours) > 0)
        wild_particles_leaves(_controller, _base, _def.leaf_colours, 16);
}

function wild_particles_update(_controller, _dt)
{
    var list = _controller.particles;
    for (var i = array_length(list) - 1; i >= 0; i--)
    {
        var p = list[i];
        p.life -= _dt;
        p.age += _dt;
        if (p.life <= 0) { array_delete(list, i, 1); continue; }
        if (p.kind == "chip")
        {
            p.vz -= 320 * _dt;
            p.z += p.vz * _dt;
            p.x += p.vx * _dt;
            p.y += p.vy * _dt;
            if (p.z <= 0)
            {
                // Bounce once or twice, then rest on the ground.
                p.z = 0;
                p.vz = abs(p.vz) > 30 ? -p.vz * 0.35 : 0;
                p.vx *= 0.5;
                p.vy *= 0.5;
            }
        }
        else if (p.kind == "leaf")
        {
            if (p.z > 0)
            {
                // Drift side to side while sinking; rest on the ground until it fades.
                p.z = max(0, p.z - p.fall * (0.75 + 0.5 * abs(sin(p.age * 3))) * _dt);
                p.x += (p.vx * 0.4 + sin(p.age * 4) * 12) * _dt;
            }
        }
        else
        {
            p.z += p.vz * _dt;
            p.x += p.vx * _dt;
            p.y += p.vy * _dt;
            p.vx *= 0.9;
            p.vy *= 0.9;
            p.size += 6 * _dt;
        }
    }
}

function wild_particles_draw(_controller)
{
    var list = _controller.particles;
    for (var i = 0; i < array_length(list); i++)
    {
        var p = list[i];
        var fade = clamp(p.life / min(0.35, p.max_life), 0, 1);
        var px = round(p.x);
        var py = round(p.y - p.z);
        if (p.kind == "dust")
        {
            draw_set_alpha(0.4 * fade);
            draw_set_color(p.colour);
            draw_circle(px, py, p.size, false);
            continue;
        }
        draw_set_alpha(fade);
        draw_set_color(p.colour);
        if (p.kind == "leaf")
        {
            // A small leaf with a darker edge that flips as it flutters (lies flat when landed).
            var flat = p.z <= 0 || sin(p.age * 6) > 0;
            if (flat)
            {
                draw_rectangle(px - 1, py, px + 1, py + 1, false);
                draw_set_color(merge_colour(p.colour, c_black, 0.3));
                draw_rectangle(px - 1, py + 1, px + 1, py + 1, false);
            }
            else
            {
                draw_rectangle(px, py - 1, px + 1, py + 1, false);
                draw_set_color(merge_colour(p.colour, c_black, 0.3));
                draw_rectangle(px + 1, py - 1, px + 1, py + 1, false);
            }
        }
        else draw_rectangle(px, py, px + p.size - 1, py + p.size - 1, false);
    }
    draw_set_alpha(1);
}

// ---- Tile cursor ------------------------------------------------------------------

/// Layer end script of the "Tiles" layer: draws the aimed tile on top of the ground but under
/// every object, so trees, stones and the hero are never covered by it.
function wild_draw_tile_cursor()
{
    if (event_type != ev_draw || event_number != 0) return;
    if (!instance_exists(obj_wild_controller)) return;
    terrain_decor_draw();   // grass/dirt/stone details (scr_terrain), under the cursor
    var hover = obj_wild_controller.hover;
    if (is_undefined(hover)) return;
    // 건축 구역을 고르면 커서 대신 구역에 흰 테두리가 생깁니다 (scr_building).
    if (building_hides_tile_cursor()) return;
    var previous_filter = gpu_get_texfilter();
    gpu_set_texfilter(false);
    // 나무 낚싯대를 들고 땅 칸을 가리키면 2번 프레임, 물 칸은 1번 프레임 (scr_wild_fishing)
    var cursor_frame = (wfish_rod_selected() && !wild_farm_is_water(hover.col, hover.row)) ? min(1, sprite_get_number(spr_tile_select) - 1) : 0;
    draw_sprite_stretched(spr_tile_select, cursor_frame, hover.x, hover.y, 16, 16);
    gpu_set_texfilter(previous_filter);
}

// ---- Selection brackets and hp bars ------------------------------------------------

/// Four corner brackets around a rectangle, with a dark outline for contrast.
function wild_draw_brackets(_x1, _y1, _x2, _y2, _length, _colour, _alpha)
{
    draw_set_alpha(_alpha * 0.8);
    draw_set_color(make_color_rgb(20, 15, 12));
    wild_draw_bracket_lines(_x1 + 1, _y1 + 1, _x2 + 1, _y2 + 1, _length);
    draw_set_alpha(_alpha);
    draw_set_color(_colour);
    wild_draw_bracket_lines(_x1, _y1, _x2, _y2, _length);
    draw_set_alpha(1);
}

function wild_draw_bracket_lines(_x1, _y1, _x2, _y2, _length)
{
    draw_rectangle(_x1, _y1, _x1 + _length, _y1, false);
    draw_rectangle(_x1, _y1, _x1, _y1 + _length, false);
    draw_rectangle(_x2 - _length, _y1, _x2, _y1, false);
    draw_rectangle(_x2, _y1, _x2, _y1 + _length, false);
    draw_rectangle(_x1, _y2, _x1 + _length, _y2, false);
    draw_rectangle(_x1, _y2 - _length, _x1, _y2, false);
    draw_rectangle(_x2 - _length, _y2, _x2, _y2, false);
    draw_rectangle(_x2, _y2 - _length, _x2, _y2, false);
}

function wild_draw_hp_bar(_res)
{
    if (_res.hp_bar_timer <= 0 || _res.hp >= _res.max_hp || _res.stump || wild_resource_family(_res) == "bush") return;
    var alpha = clamp(_res.hp_bar_timer / 0.4, 0, 1);
    var width = wild_resource_family(_res) == "tree" ? 16 : 20;
    var cx = round(wild_resource_base(_res).x);
    var top = _res.bbox_top - 5;
    var left = cx - width div 2;
    var fill = round((width - 2) * _res.hp / _res.max_hp);
    var ratio = _res.hp / _res.max_hp;
    var colour = ratio > 0.5 ? make_color_rgb(116, 206, 84) : (ratio > 0.25 ? make_color_rgb(236, 196, 70) : make_color_rgb(226, 82, 64));
    draw_set_alpha(alpha);
    draw_set_color(make_color_rgb(20, 15, 12));
    draw_rectangle(left, top, left + width, top + 3, false);
    draw_set_color(make_color_rgb(70, 54, 42));
    draw_rectangle(left + 1, top + 1, left + width - 1, top + 2, false);
    if (fill > 0)
    {
        draw_set_color(colour);
        draw_rectangle(left + 1, top + 1, left + fill, top + 2, false);
    }
    draw_set_alpha(1);
}
