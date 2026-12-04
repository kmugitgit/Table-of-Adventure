/// 건축 구역. building_create_area()가 만듭니다 (scr_building).
/// placed = true: 설치된 구역 (1번 프레임). false: 설계도를 들었을 때 마우스를 따라오는 미리보기.
/// 생성 시 넘겨받는 값: placed, area(저장 기록), blueprint_id, cell_col, cell_row, cell_w, cell_h, build_state, preview_shown
if (!variable_instance_exists(id, "placed")) placed = false;
if (!variable_instance_exists(id, "area")) area = undefined;
if (!variable_instance_exists(id, "blueprint_id")) blueprint_id = "";
if (!variable_instance_exists(id, "cell_col")) cell_col = floor(x / BUILD_TILE);
if (!variable_instance_exists(id, "cell_row")) cell_row = floor(y / BUILD_TILE);
if (!variable_instance_exists(id, "cell_w")) cell_w = 1;
if (!variable_instance_exists(id, "cell_h")) cell_h = 1;
sprite_index = spr_blueprint_area;
image_speed = 0;
// 미리보기 인스턴스도 늘 visible이어야 Draw GUI(메뉴)가 돌아갑니다. 미리보기는 preview_shown일 때만 그립니다.
visible = true;
if (!variable_instance_exists(id, "preview_shown")) preview_shown = false;
if (!variable_instance_exists(id, "build_state")) build_state = BUILD_FRAME_BLOCKED;
if (placed) build_state = BUILD_FRAME_PLACED;
image_index = 0;
