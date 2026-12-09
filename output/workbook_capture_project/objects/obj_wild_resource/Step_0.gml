// [최적화] 화면 밖에서 꺼져 있던(instance_deactivate) 시간까지 포함한 실제 경과 시간.
// 평소에는 delta_time과 같고, 다시 켜진 첫 프레임에는 꺼져 있던 시간만큼 한 번에 진행합니다.
var dt = max(0, current_time - last_step_time) / 1000;
last_step_time = current_time;
if (shake_time > 0) shake_time = max(0, shake_time - dt);
if (flash > 0) flash = max(0, flash - dt * 7);
if (hp_bar_timer > 0) hp_bar_timer = max(0, hp_bar_timer - dt);
wild_resource_regenerate(id, dt);
// 그림자베리: 딴 지 24시간이 지나고 밤이 되면 다시 가득 찹니다 (scr_wild_time).
if (resource_kind == "berry_bush" && hp < max_hp) wild_berry_regrow_check(id);
// 오래 꺼져 있다 돌아오면 멈춰 있던 부스러기는 이미 사라졌어야 하므로 비웁니다.
if (dt > 0.5 && array_length(particles) > 0) particles = [];
if (array_length(particles) > 0) wild_particles_update(id, min(dt, 0.1));
