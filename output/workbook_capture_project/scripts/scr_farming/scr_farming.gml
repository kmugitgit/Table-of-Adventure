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
            { id: "normal", name: "일반", chance: 96 },
            { id: "high", name: "고품질", chance: 4 }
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
