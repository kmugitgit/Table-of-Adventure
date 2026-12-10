// 구역이 없어지거나(철거) 건물이 아니게 되면 같이 사라지고, 구역을 옮기면 따라갑니다.
if (!instance_exists(area_inst) || !building_area_has_structure(area_inst)) { instance_destroy(); exit; }
restaurant_structure_sync(id);
