if(!is_struct(drop_data)){instance_destroy();exit;}
if(instance_exists(obj_title_menu)&&obj_title_menu.gameplay_input_blocked)exit;
var hero=instance_find(obj_main_chr_girl,0);if(hero==noone)exit;
if(item_drop_advance(drop_data,hero,delta_time/1000000)){instance_destroy();exit;}
x=drop_data.x;y=drop_data.y;depth=-round(drop_data.phase=="magnet"?y:drop_data.home_y);
