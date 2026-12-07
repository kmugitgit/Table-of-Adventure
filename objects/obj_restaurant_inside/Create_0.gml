/// 식당 안(rm_restaurant_inside) 관리자: 바닥·벽·문을 그리고, 야생 컨트롤러처럼 손 닿는 칸 고르기와 휘두르기를 맡습니다 (scr_restaurant).
/// 방에서 주인공보다 나중에 만들어져서, 주인공을 문 앞에 세웁니다.
swing_timer = 0;
// 들어올 때마다 영업은 꺼진 상태로 시작합니다 (scr_restaurant_service).
restaurant_service_room_start();
hover = undefined;
depth = 150;   // 배경(200) 위, 건축 구역(40)·설치 아이템·주인공 아래
// 배경 색 레이어가 바닥·벽을 덮지 않도록 항상 맨 뒤(200)에 둡니다.
var background_layer = layer_get_id("Background");
if (background_layer != -1) layer_depth(background_layer, 200);
var door = restaurant_inside_door_point();
with (obj_main_chr_girl)
{
    var foot = wild_hero_feet(id) - y;
    x = door.x;
    y = door.y - foot;
    facing = HeroFacing.Up;
    image_index = idle_frame(facing);
    depth = -round(door.y);
}
