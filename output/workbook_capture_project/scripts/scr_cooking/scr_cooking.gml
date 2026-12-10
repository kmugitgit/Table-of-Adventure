/// 요리 레시피(scr_cooking_entries)와 조리 결과 아이템 정의입니다.
function cooking_initialize()
{
    if (!variable_global_exists("cooking_recipes")) global.cooking_recipes = scr_cooking_entries();
}


function cooking_reset()
{
    global.restaurant_return = undefined;
}

function cooking_recipe(_id)
{
    _id = cooking_recipe_object_id(_id);
    cooking_initialize();
    for (var i = 0; i < array_length(global.cooking_recipes); i++)
        if (global.cooking_recipes[i].id == _id) return global.cooking_recipes[i];
    return undefined;
}

function cooking_recipe_object_id(_id)
{
    if (is_numeric(_id)) return _id;
    switch (_id)
    {
        case "HeartBeet_chopped": case "heartbeet_chopped": case "prepared_HeartBeet_chopped": return obj_HeartBeet_chopped;
        case "HeartBeet_shredded": case "heartbeet_shredded": return obj_HeartBeet_shredded;
        case "HeartBeet_salad": case "heartbeet_salad": case "food_HeartBeet_salad": return obj_HeartBeet_salad;
        case "HeartBeet_pancake": case "heartbeet_pancake": return obj_HeartBeet_pancake;
        case "HeartBeet_soup": case "heartbeet_soup": return obj_HeartBeet_soup;
        case "hellapeno_sauce": return obj_hellapeno_sauce;
        case "cloudpotato_soup": return obj_cloudpotato_soup;
        case "magmato_soup": return obj_magmato_soup;
        case "icecarrot_shredded": case "prepared_icecarrot_shredded": return obj_icecarrot_shredded;
        case "icecarrot_pancake": return obj_icecarrot_pancake;
    }
    return asset_get_index(_id);
}

function cooking_recipe_is_ingredient(_recipe_id)
{
    for (var i = 0; i < array_length(global.cooking_recipes); i++)
        if (global.cooking_recipes[i].ingredient == _recipe_id) return true;
    return false;
}

function cooking_output_id(_recipe, _step, _quality_id = "normal")
{
    var output_id = object_get_name(_recipe.id);
    return _quality_id == "high" ? output_id + "_quality_high" : output_id;
}

function cooking_migrate_item_id(_id)
{
    if (string_copy(_id, 1, 5) != "food_" && string_copy(_id, 1, 9) != "prepared_") return _id;
    var last_underscore = string_last_pos("_", _id);
    if (last_underscore > 0)
    {
        var grade = string_delete(_id, 1, last_underscore);
        if (grade == "normal" || grade == "fine" || grade == "excellent" || grade == "premium")
            _id = string_copy(_id, 1, last_underscore - 1);
    }
    var suffix = string_copy(_id, string_length(_id) - 2, 3);
    if (suffix == "_s0" || suffix == "_s1") _id = string_delete(_id, string_length(_id) - 2, 3);
    if (_id == "prepared_heartbeet_salad") _id = "prepared_HeartBeet_chopped";
    if (_id == "prepared_icecarrot_pancake") _id = "prepared_icecarrot_shredded";
    var recipe_name = string_copy(_id, 1, 5) == "food_" ? string_delete(_id, 1, 5) : string_delete(_id, 1, 9);
    var recipe_object = cooking_recipe_object_id(recipe_name);
    return object_exists(recipe_object) ? object_get_name(recipe_object) : _id;
}

function cooking_recipe_ingredient_item_id(_recipe)
{
    farming_initialize();
    for (var i = 0; i < array_length(global.farming_rules.crops); i++)
        if (global.farming_rules.crops[i].object_id == _recipe.ingredient)
            return "crop_" + global.farming_rules.crops[i].product_id + "_normal";
    var source_recipe = cooking_recipe(_recipe.ingredient);
    return is_undefined(source_recipe) ? "" : cooking_output_id(source_recipe, 0);
}

function cooking_effect_levels(_recipe, _quality_id)
{
    var effects = variable_struct_exists(_recipe, "effects") && is_array(_recipe.effects)
        ? _recipe.effects : [];
    var source_levels = variable_struct_exists(_recipe, "levels") && is_array(_recipe.levels)
        ? _recipe.levels : [];
    var levels = [];
    for (var i = 0; i < min(3, array_length(effects)); i++)
    {
        var level = i < array_length(source_levels) && is_numeric(source_levels[i])
            ? max(1, floor(source_levels[i])) : 1;
        if (_quality_id == "high") level++;
        array_push(levels, level);
    }
    return levels;
}

function cooking_register_items()
{
    cooking_initialize();
    for (var i = 0; i < array_length(global.cooking_recipes); i++)
    {
        var recipe = global.cooking_recipes[i];
        var final_dish = !cooking_recipe_is_ingredient(recipe.id);
        var item_id = cooking_output_id(recipe, 0);
        var effects = variable_struct_exists(recipe, "effects") && is_array(recipe.effects)
            ? recipe.effects : [];
        global.inventory_definitions[$ item_id] = {
            id: item_id, object_id: recipe.id, kind: final_dish ? "food" : "prepared", tab: "item",
            name: recipe.name,
            sprite_frame: 0, quality_id: "normal", colour: c_white,
            recipe_id: recipe.id, price: final_dish ? recipe.price : 0,
            effects: effects, levels: cooking_effect_levels(recipe, "normal"),
            description: recipe.name
        };
        var high_item_id = cooking_output_id(recipe, 0, "high");
        global.inventory_definitions[$ high_item_id] = {
            id: high_item_id, object_id: recipe.id, kind: final_dish ? "food" : "prepared", tab: "item",
            name: recipe.name,
            sprite_frame: 1, quality_id: "high", colour: c_white,
            recipe_id: recipe.id, price: final_dish ? recipe.price : 0,
            effects: effects, levels: cooking_effect_levels(recipe, "high"),
            description: recipe.name
        };
    }
}


