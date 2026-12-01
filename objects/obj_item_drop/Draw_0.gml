if(!is_struct(drop_data))exit;
var item=inventory_get_item(drop_data.item_id);if(is_undefined(item)||!sprite_exists(item.sprite))exit;
var previous_colour=draw_get_color();var previous_alpha=draw_get_alpha();var previous_filter=gpu_get_texfilter();
gpu_set_texfilter(false);draw_set_color(c_black);draw_set_alpha(0.25);
if(drop_data.phase!="magnet")draw_ellipse(drop_data.home_x-4,drop_data.home_y-1,drop_data.home_x+4,drop_data.home_y+2,false);
var size=global.item_drop_rules.icon_size;
var draw_scale=min(size/sprite_get_width(item.sprite),size/sprite_get_height(item.sprite));
var sprite_frame=variable_struct_exists(item,"sprite_frame")?item.sprite_frame:0;
var bob=drop_data.phase=="ground"?sin(drop_data.age*3)*0.8:0;
var centre_x=drop_data.x;var centre_y=drop_data.y-drop_data.z-5+bob;
draw_set_alpha(1);draw_set_color(c_white);
draw_sprite_ext(item.sprite,sprite_frame,centre_x+(sprite_get_xoffset(item.sprite)-sprite_get_width(item.sprite)/2)*draw_scale,
 centre_y+(sprite_get_yoffset(item.sprite)-sprite_get_height(item.sprite)/2)*draw_scale,draw_scale,draw_scale,0,item.colour,1);
gpu_set_texfilter(previous_filter);draw_set_color(previous_colour);draw_set_alpha(previous_alpha);
