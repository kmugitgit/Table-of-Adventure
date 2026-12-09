/// Canonical crop information shared by farming, the catalogue, and item tooltips.
function scr_plants()
{
    if (!variable_global_exists("plant_entries"))
    {
        global.plant_entries = [
            {
                id: obj_HeartBeet,
                name: "하트비트",
                effects: ["heal_speed"],
                levels: [1],
                farmland: "dirt"
            },
            {
                id: obj_Hellapeno,
                name: "헬라피뇨",
                effects: ["fire_resistance"],
                levels: [1],
                farmland: "dirt"
            },
            {
                id: obj_CloudPotato,
                name: "구름감자",
                effects: [],
                levels: [],
                farmland: "dirt"
            },
            {
                id: obj_IceCarrot,
                name: "얼음당근",
                effects: [],
                levels: [],
                farmland: "dirt"
            },
            {
                id: obj_Magmato,
                name: "마그마토",
                effects: ["fire_resistance"],
                levels: [1],
                farmland: "dirt"
            }
        ];
    }
    return global.plant_entries;
}

function plants_find(_id)
{
    var entries = scr_plants();
    for (var i = 0; i < array_length(entries); i++)
        if (entries[i].id == _id) return entries[i];
    return undefined;
}
