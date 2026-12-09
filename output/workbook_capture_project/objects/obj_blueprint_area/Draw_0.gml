// 9조각 스프라이트를 칸 수만큼 늘려 그립니다. 미리보기는 살짝 비쳐 보이게 합니다.
// 타일 커서로 고른 구역(또는 메뉴가 열린 구역)은 흰 테두리를 그립니다.
// 횃불·작업대를 들고 있으면 설치 미리보기를 그립니다 (scr_building 아래쪽).
if (!placed) placeable_draw_preview();
// 건설된 식당 구역은 건물(obj_restaurant)이 그립니다. 옮기는 중에만 놓을 자리(빨강/초록)를 보여 줍니다.
if (placed && building_area_has_structure(id))
{
    if (building_ui().moving == id)
        building_draw_overlay(build_state == BUILD_FRAME_OK ? BUILD_OVERLAY_OK : BUILD_OVERLAY_BLOCKED, x, y, cell_w, cell_h, 0.85);
    exit;
}
if (!placed && !preview_shown) exit;
building_draw_area(build_state, x, y, cell_w, cell_h, placed ? 1 : 0.85);
// 테두리는 구역 위에 그립니다: 테두리 자리의 반투명 픽셀은 흰색으로 덮입니다.
if (placed)
{
    var ui = building_ui();
    if (ui.moving != id && (ui.selected == id || ui.menu == id)) building_draw_outline(id);
}
