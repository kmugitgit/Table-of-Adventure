/// 물고기 아이템 등록·도감 항목. 물고기 목록은 scr_fishing_entries, 야생 낚시는 scr_wild_fishing입니다.
function fishing_initialize()
{
    if (variable_global_exists("fishing_entries")) return;
    global.fishing_entries = scr_fishing_entries();
    global.fishing_rods = scr_fishing_rod_profiles();
    global.fishing_time_limits = scr_fishing_time_limits();
    if (!variable_global_exists("fishing_randomized")) { randomize(); global.fishing_randomized = true; }
}

function fishing_migrate_item_id(_id)
{
    if (!is_string(_id)) return _id;
    var old_prefixes = ["fish_river_", "fish_lake_", "fish_sea_"];
    for (var i = 0; i < array_length(old_prefixes); i++)
    {
        var prefix = old_prefixes[i];
        if (string_copy(_id, 1, string_length(prefix)) == prefix)
            return "obj_" + string_delete(_id, 1, string_length(prefix));
    }
    if (string_copy(_id, 1, 5) == "fish_") return "obj_" + string_delete(_id, 1, 5);
    if (string_copy(_id, 1, 9) == "obj_fish_") return "obj_" + string_delete(_id, 1, 9);
    return _id;
}

function fishing_habitat_name(_habitat)
{
    if (is_array(_habitat))
    {
        var label = "";
        for (var i = 0; i < array_length(_habitat); i++) label += (i > 0 ? ", " : "") + fishing_habitat_name(_habitat[i]);
        return label;
    }
    if (_habitat == "water") return "물";
    return string(_habitat);
}

function fishing_register_items()
{
    fishing_initialize();
    for (var i = 0; i < array_length(global.fishing_entries); i++)
    {
        var entry = global.fishing_entries[i];
        var item_id = object_get_name(entry.id);
        global.inventory_definitions[$ item_id] = {
            id: item_id, object_id: entry.id, kind: "fish", tab: "item", name: entry.name,
            sprite_frame: 0, colour: c_white, price: 0,
            habitat: entry.habitat, fish_tier: entry.tier,
            description: "서식지: " + fishing_habitat_name(entry.habitat) + " / " + string(entry.tier) + "티어"
        };
    }
}

function fishing_book_entries(_base)
{
    var entries = scr_fishing_entries();
    for (var i = 0; i < array_length(entries); i++)
    {
        var entry = entries[i];
        array_push(_base, { id: entry.id, name: entry.name,
            tag: "fish",
            description: "서식지: " + fishing_habitat_name(entry.habitat) + " / " + string(entry.tier) + "티어" });
    }
    return _base;
}


function fishing_new_state()
{
    return { state: "idle", elapsed: 0, bobber_x: 0, bobber_y: 0, target_x: 0, target_y: 0,
        from_x: 0, from_y: 0, rod_id: "", rod_tier: 0, entry: undefined,
        sequence: [], key_index: 0, time_limit: 0, remaining: 0,
        wait_remaining: 0, reward_granted: false, message: "", success: false,
        origin_x: 0, origin_y: 0, camera: -1, camera_width: 0, camera_height: 0, camera_zoom: 1, camera_zoom_target: 1 };
}

function fishing_busy(_player)
{
    if (!variable_instance_exists(_player, "fishing")) return false;
    var state = _player.fishing.state;
    return state == "casting" || state == "waiting" || state == "challenge" || state == "reeling";
}


