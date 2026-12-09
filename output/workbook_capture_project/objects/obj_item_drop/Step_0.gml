if(!is_struct(drop_data)){instance_destroy();exit;}
if(instance_exists(obj_title_menu)&&obj_title_menu.gameplay_input_blocked)exit;
var hero=instance_find(obj_main_chr_girl,0);if(hero==noone)exit;
if(item_drop_advance(drop_data,hero,delta_time/1000000)){instance_destroy();exit;}
x=drop_data.x;y=drop_data.y;
// Flying to the hero: draw in front of trees and stones so the pickup is always visible.
depth=drop_data.phase=="magnet"?-19000:-round(drop_data.home_y);
