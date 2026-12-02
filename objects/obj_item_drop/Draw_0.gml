if(!is_struct(drop_data))exit;
var item=inventory_get_item(drop_data.item_id);if(is_undefined(item)||!sprite_exists(item.sprite))exit;
var previous_colour=draw_get_color();var previous_alpha=draw_get_alpha();var previous_filter=gpu_get_texfilter();
gpu_set_texfilter(false);draw_set_color(c_black);draw_set_alpha(0.25);
if(drop_data.phase!="magnet")draw_ellipse(drop_data.home_x-4,drop_data.home_y-1,drop_data.home_x+4,drop_data.home_y+2,false);
// Whole-number scale only, the same 1x as the character, so the pixels never get uneven.
var draw_scale=1;var size=max(sprite_get_width(item.sprite),sprite_get_height(item.sprite));
// Items with a separate world frame (wild materials) show it on the ground.
var sprite_frame=variable_struct_exists(item,"world_frame")?item.world_frame:(variable_struct_exists(item,"sprite_frame")?item.sprite_frame:0);
sprite_frame=clamp(sprite_frame,0,sprite_get_number(item.sprite)-1);
var bob=drop_data.phase=="ground"?sin(drop_data.age*3)*0.8:0;
var centre_x=round(drop_data.x);var centre_y=round(drop_data.y-drop_data.z-size*0.5+2+bob);
draw_set_alpha(1);draw_set_color(c_white);
draw_sprite_ext(item.sprite,sprite_frame,centre_x+(sprite_get_xoffset(item.sprite)-sprite_get_width(item.sprite)/2)*draw_scale,
 centre_y+(sprite_get_yoffset(item.sprite)-sprite_get_height(item.sprite)/2)*draw_scale,draw_scale,draw_scale,0,item.colour,1);
if(drop_data.quantity>1){
 // Small pixel digits at the icon's lower right.
 item_drop_draw_small_number(round(centre_x+size/2+1),round(centre_y+size/2+1),drop_data.quantity,make_color_rgb(255,234,186),make_color_rgb(28,20,15));
}
gpu_set_texfilter(previous_filter);draw_set_color(previous_colour);draw_set_alpha(previous_alpha);
