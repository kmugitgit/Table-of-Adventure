/// 식당 손님 / 테이블 위 음식 (scr_restaurant_service). kind: "customer" 또는 "dish".
/// 필요한 값은 만든 쪽(restaurant_customer_spawn, restaurant_customer_serve)이 바로 채웁니다.
if (!variable_instance_exists(id, "kind")) kind = "customer";
image_speed = 0;
