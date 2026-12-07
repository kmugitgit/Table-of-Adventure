/// Draw GUI Begin: 월드 위, 인벤토리·HUD 아래에 시간대 색감을 입힙니다.
// 야생: 같은 색감으로 어두워지고, 횃불 주변은 밝게 남깁니다 (scr_wild_time).
if (room == rm_survival) { wild_light_draw(id, floor(game_minutes) mod 1440); exit; }
if (room != rm_main) exit;
ui_draw_daylight(floor(game_minutes) mod 1440);
