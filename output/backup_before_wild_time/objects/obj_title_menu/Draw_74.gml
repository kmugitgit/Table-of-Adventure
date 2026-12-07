/// Draw GUI Begin: 월드 위, 인벤토리·HUD 아래에 시간대 색감을 입힙니다.
if (room != rm_main) exit;
ui_draw_daylight(floor(game_minutes) mod 1440);
