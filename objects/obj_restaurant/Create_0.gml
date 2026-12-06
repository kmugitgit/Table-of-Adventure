/// 야생 식당 건물. 건설된 식당 구역(obj_blueprint_area)마다 하나씩 restaurant_spawn_structure()가 만듭니다 (scr_restaurant).
/// 생성 시 넘겨받는 값: area_inst (이 건물의 구역 인스턴스)
if (!variable_instance_exists(id, "area_inst")) area_inst = noone;
image_speed = 0;
