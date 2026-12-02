var dt = delta_time / 1000000;
if (shake_time > 0) shake_time = max(0, shake_time - dt);
if (flash > 0) flash = max(0, flash - dt * 7);
if (hp_bar_timer > 0) hp_bar_timer = max(0, hp_bar_timer - dt);
wild_resource_regenerate(id, min(dt, 0.1));
if (array_length(particles) > 0) wild_particles_update(id, min(dt, 0.1));
